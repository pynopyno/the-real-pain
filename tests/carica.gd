extends "res://tests/magia.gd"
## Rune lanciate prima del pieno (0.51): forza, area, costo e arco secondo la carica. Con --foto=1 anche le immagini.
## Tiene premuto fino alla carica c, poi lascia; torna la carica raggiunta.
func upto(c):
	p.bot["use"] = true; var t = 0.0
	while p.charge < c and t < 3.0: await get_tree().process_frame; await get_tree().physics_frame; t += 1.0 / 60
	var got = p.charge; p.bot.erase("use"); await get_tree().process_frame; await get_tree().physics_frame; await get_tree().process_frame; await get_tree().physics_frame
	return got
func _ready():
	await get_tree().process_frame; main.hero = Hero.new({}); main._do_host(); await w(0.2); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1001")), 0.3); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; p._safe = 1e6; await w(1.0); g.hud._intro = 0.0; var E = g.enemies; E.director.set_physics_process(false); E.nests.clear(); E.sims.clear(); E.zones.clear(); E.zombies.men.clear(); E.raiders.groups.clear(); E.raiders.men.clear(); E.critters.all.clear()
	var foto = dev.a.has("foto"); var G = g.gen; var M = g.magic; p.torch_on = true; p.bag = Bag.new(5); p.brews["prova"] = {"t": 1e6, "fx": {"mana": 60.0}}; p._mix()
	# la curva
	var W = [0.1, 0.3, 0.5, 0.8, 0.99, 1.0].map(func(c): return Magic.worth(c)); print("  resa ", W)
	ok("al pieno tutto", W[5] == 1.0); ok("al 99% circa il 70%", absf(W[4] - 0.7) < 0.02, W[4]); ok("all'80% meno dell'80%", W[3] < 0.55, W[3]); ok("in fondo quasi niente", W[0] < 0.03, W[0])
	# l'arco, senza grotta: quanto si e' scesi a 10, 20, 40 e 60 metri tirando dritto
	var low = func(c, x):
		var t = 0.0
		while -Magic.along(Vector3.ZERO, Vector3.FORWARD, c, t).z < x: t += 0.002
		return -Magic.along(Vector3.ZERO, Vector3.FORWARD, c, t).y
	for c in [0.2, 0.5, 0.8, 0.99, 1.0]: print("  carica %.2f  sceso a 10 m %.1f, 20 m %.1f, 40 m %.1f, 60 m %.1f" % [c, low.call(c, 10), low.call(c, 20), low.call(c, 40), low.call(c, 60)])
	ok("pieno: dritto fino a 40 m", low.call(1.0, 39.9) < 0.01); ok("poi scende", low.call(1.0, 60) > 1.5, low.call(1.0, 60)); ok("a meta' arco ben piu' accentuato", low.call(0.5, 20) > 5.0, low.call(0.5, 20)); ok("meno carica, piu' arco", low.call(0.2, 10) > low.call(0.5, 10) and low.call(0.5, 10) > low.call(0.99, 10))
	# in gioco: forza della brace e mana
	for k in ["r_fire", "r_light", "r_heal", "r_bark", "r_feather", "r_slide"]: if p.count(k) == 0: p.bag.add(k, 1)
	var f = Vector3(-sin(p.yaw), 0, -cos(p.yaw)); var hard = {}; var paid = {}; var drop = {}
	for c in [0.05, 0.5, 1.0]:
		p._select(Bal.HAND_ITEMS.find("r_fire")); await w(1.0); p._blow_t = 0.0; p.mana = 60; p._mana_wait = 1e6; await aim(p.cam.global_position + f * 5 + Vector3.UP * 5); var n0 = M.bolts.size(); var got = await upto(c)
		if c < 0.1: await w(0.1); ok("un clic scappato non parte", M.bolts.size() == n0 and p.mana == 60, [got, p.mana]); continue
		ok("parte a %.2f" % got, M.bolts.size() == 1, M.bolts.size()); if M.bolts.is_empty(): continue
		var b = M.bolts[0]; hard[c] = b.dmg; paid[c] = 60 - p.mana; var a0 = b.v.normalized().y; if foto: await pic("carica_%d" % int(c * 100))
		await w(0.25); drop[c] = a0 - b.v.normalized().y if not M.bolts.is_empty() else -1.0; ok("costa quanto si e' caricato", absf(paid[c] - 10.0 * minf(got, 1.0)) < 0.2, [paid[c], got]); await w(1.5)
	print("  danno ", hard, " mana ", paid, " piega ", drop); ok("a meta' un quarto scarso, critici a parte", hard[0.5] < hard[1.0] * 0.45, hard); ok("la piena non piega subito", absf(drop[1.0]) < 0.001, drop); ok("la mezza si'", drop[0.5] > 0.05, drop)
	# un colpo vero contro uno zombie, a mezza e piena carica
	var at = G.drop(p.global_position + f * 3.5 + Vector3.UP); E.zombies._rise(at, 0.0); await w(0.6); var Z = E.zombies.men.values()[-1]; var took = {}
	for c in [0.5, 1.0]:
		var sum = 0.0
		for i in 4: Z.stun = 1e6; Z.hp = 900.0; p._blow_t = 0.0; p.mana = 60; await aim(Z.pos + Vector3.UP * 1.1); M.cast(p, "r_fire", c); await w(0.7); sum += 900.0 - Z.hp
		took[c] = sum / 4
	print("  danni veri ", took); ok("colpisce anche a meta'", took[0.5] > 1.0); ok("ma molto meno", took[0.5] < took[1.0] * 0.45, took)
	# frana corta: a meta' non arriva dove arriva la piena
	E.zombies._rise(G.drop(p.global_position + f * 5.0 + Vector3.UP), 0.0); await w(0.5); var Y = E.zombies.men.values()[-1]; Y.stun = 1e6; Y.hp = 900.0; Z.hp = 900.0; p._blow_t = 0.0; p.mana = 60; await aim(Y.pos + Vector3.UP * 1.1); var dist = p.cam.global_position.distance_to(Y.pos + Vector3.UP * 1.1); M.cast(p, "r_slide", 0.5); await w(0.4); var weak = 900.0 - Y.hp; p._blow_t = 0.0; p.mana = 60; M.cast(p, "r_slide", 1.0); await w(0.4); ok("la frana a meta' e' piu' corta", dist < 3.6 or weak == 0.0 and Y.hp < 880, [dist, weak, Y.hp]); E.zombies.men.clear()
	# cura, scorza, piuma e lume: in proporzione, e a pezzetti non si aggira il riposo
	var heal = func(c): p.hp = 20.0; p._blow_t = 0.0; p.mana = 60; M.cast(p, "r_heal", c); return p.hp - 20.0
	p.soothed = 0.0; var h1 = heal.call(1.0); p.soothed = 0.0; var h5 = heal.call(0.5); ok("cura in proporzione", absf(h5 / h1 - Magic.worth(0.5)) < 0.03 and h1 > 5, [h1, h5]); ok("riposo in proporzione", absf(p.soothed - 60 * Magic.worth(0.5)) < 0.5, p.soothed)
	p.soothed = 0.0; var tot = 0.0; for i in 12: tot += heal.call(0.5)
	ok("dodici soffi piccoli non valgono il doppio di uno pieno", tot < h1 * 2.0, [tot, h1])
	p.barked = 0.0; p.ward = 0.0; p.ward_t = 0.0; p._blow_t = 0.0; p.mana = 60; M.cast(p, "r_bark", 0.99); var w9 = [p.ward, p.ward_t]; p.barked = 0.0; p.ward = 0.0; p.ward_t = 0.0; p._blow_t = 0.0; p.mana = 60; M.cast(p, "r_bark"); ok("scorza al 99% il 70%", absf(w9[0] / p.ward - 0.69) < 0.03 and absf(w9[1] / p.ward_t - 0.69) < 0.03, [w9, p.ward, p.ward_t]); var full = p.ward; p._blow_t = 0.0; p.mana = 60; M.cast(p, "r_bark", 0.3); ok("una scorza debole non toglie quella buona", p.ward == full and p.ward_t > 5)
	p.feather = 0.0; p._blow_t = 0.0; p.mana = 60; M.cast(p, "r_feather", 0.5); var f5 = p.feather; p._blow_t = 0.0; p.mana = 60; M.cast(p, "r_feather"); ok("piuma in proporzione", absf(f5 / p.feather - Magic.worth(0.5)) < 0.03, [f5, p.feather])
	M.orbs.clear(); await aim(p.cam.global_position + f * 5 + Vector3.UP * 1.5)
	for c in [0.5, 1.0]: p._blow_t = 0.0; p.mana = 60; M.cast(p, "r_light", c)
	await w(4.0); var A = M.orbs[0]; var B = M.orbs[1]; ok("lume piu' breve e piu' piccolo", A.t < B.t * 0.4 and A.l.omni_range < B.l.omni_range * 0.6, [A.t, B.t, A.k]); ok("sospeso nel vuoto, non nella roccia", G.sdf(A.n.position) < -0.05 and G.sdf(B.n.position) < -0.05 and A.n.position.distance_to(A.pos) < 0.1 and B.n.position.distance_to(B.pos) < 0.5, [G.sdf(A.pos), G.sdf(B.pos)])
	print("FALLITI ", fails); get_tree().quit()
