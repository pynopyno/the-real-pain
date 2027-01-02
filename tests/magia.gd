extends "res://tests/meccaniche.gd"
## Magia (0.30): mana, sei rune, bastone, altari, ventaglio di B. --foto=1 con finestra: ma_*.
func pic(n):
	await get_tree().process_frame; await get_tree().process_frame; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("user://ma_%s.png" % n); for i in 10: await get_tree().process_frame
func hold_rune(k): p._select(Bal.HAND_ITEMS.find(k)); p._blow_t = 0.0; await w(0.4)
func steps(n): for i in n: await get_tree().process_frame; await get_tree().physics_frame      # i comandi si leggono a ogni immagine: dopo una foto i passi fisici corrono da soli
func spell():      # tiene premuto finche' e' pronta, poi lascia
	p.bot["use"] = true; var t = 0.0
	while p.charge < 1.0 and t < 2.5: await get_tree().physics_frame; t += 1.0 / 60
	p.bot.erase("use"); await get_tree().physics_frame; await get_tree().physics_frame
	return t
func _ready():
	await get_tree().process_frame; var foto = dev.a.has("foto")
	# regole
	var s = Hero.new(Hero.create("Prova", "sciamano")); ok("sciamano: 130 di mana", Bal.MANA + s.v("mana") == 130, s.v("mana")); ok("rune piu' forti, mana piu' svelto", s.v("spell_dmg") > 0.19 and s.v("mana_regen") > 0.2)
	var old = Hero.create("Prova", "medico"); old.m.erase("rune"); var o = Hero.new(old); o.gain("rune", 12.0); ok("esploratore vecchio impara le rune", o.level("rune") == 1)
	ok("righe della scheda", s.sheet().any(func(r): return r[0] == "Mana massimo" and r[1] == "130"))
	for k in Bal.RUNES: ok("runa " + k, Bal.THINGS.has(k) and k in Bal.HAND_ITEMS and Magic.GLYPH.has(k) and Camp.PRICE.has(k) and Bal.THINGS[k].text.begins_with("%d mana" % int(Bal.RUNES[k].mana)))
	if foto: main._new.job = "sciamano"; main._create(func(): pass); await w(0.5); await pic("crea")
	main.hero = Hero.new(Hero.create("Prova", "sciamano")); main._do_host(); await w(0.2); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1001")), 0.3); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; p._safe = 1e6;      # gli zombie bersaglio picchiano: qui si provano le rune
	g.hud._intro = 0.0; var E = g.enemies; var G = g.gen; var M = g.magic
	E.director.set_physics_process(false); E.nests.clear(); E.sims.clear(); E.zones.clear(); E.zombies.men.clear(); E.raiders.groups.clear(); E.critters.all.clear(); await w(1)
	ok("parte con bastone, runa e mana", p.count("staff") == 1 and p.count("r_fire") == 1 and p.mana == 130 and Net.objs.is_empty(), [p.mana, p.quicks, Net.objs.size()])
	p.bag.grow(4); for k in Bal.RUNES: if p.count(k) == 0: p.add_item(k, 1)
	ok("ci stanno tutte", Bal.RUNES.keys().all(func(k): return p.count(k) == 1))
	# brace su due zombie vicini
	var f = Vector3(-sin(p.yaw), 0, -cos(p.yaw)); var at = G.drop(p.global_position + f * 5 + Vector3.UP)
	for x in [at, at + f.cross(Vector3.UP) * 1.1]: E.zombies._rise(G.drop(x + Vector3.UP), 0.0)
	for z in E.zombies.men.values(): z.stun = 1e6; z.hp = 500.0
	await w(1); var Z = E.zombies.men.values(); await hold_rune("r_fire"); await aim(Z[0].pos + Vector3.UP * 1.1); if foto: await pic("brace")
	await spell(); ok("lancia e consuma 10", p.mana <= 120.5 and p.mana > 119 and M.bolts.size() == 1, p.mana); ok("la runa resta", p.count("r_fire") == 1); await w(0.12); if foto: await pic("volo")
	await w(0.8); ok("brucia il primo e scotta il secondo", Z[0].hp < 470 and Z[1].hp < 485 and Z[0].hp < Z[1].hp and M.bolts.is_empty(), [Z[0].hp, Z[1].hp])
	var m0 = p.mana; await w(2); ok("il mana aspetta", p.mana == m0); await w(5); ok("poi risale", p.mana > m0 + 0.8, p.mana - m0)
	# caricare: quanto ci mette, lasciare prima, rinunciare, il bastone
	p._mana_wait = 1e6; p.mana = 130; await w(0.8); await aim(p.cam.global_position + f * 3 + Vector3.UP * 5); var tf = await spell(); await w(1.2); await hold_rune("r_slide"); var ts = await spell(); ok("piu' danno, piu' carica", absf(tf - 0.9) < 0.12 and absf(ts - 1.6) < 0.12, [tf, ts]); ok("pagate entrambe", is_equal_approx(p.mana, 96), p.mana)
	await w(1.2); await hold_rune("r_fire"); p.bot["use"] = true; await w(0.5); print("  modo ", p.mode, " fiato ", p.stamina, "/", p.max_stamina()); ok("a meta'", p.charge > 0.3 and p.charge < 0.8, p.charge); if foto: await pic("carica")
	p.bot["grab"] = true; await steps(5); p.bot.erase("grab"); await steps(5); p.bot.erase("use"); await w(0.2); ok("rinunciata a meta' non parte", M.bolts.is_empty() and p.charge == 0 and is_equal_approx(p.mana, 96), p.mana)
	p.bot["use"] = true; await w(1.3); ok("pronta aspetta", p.charge == 1.0 and is_equal_approx(p.mana, 96)); if foto: await pic("pronta")
	p.bot["grab"] = true; await steps(5); p.bot.erase("grab"); await steps(5); p.bot.erase("use"); await steps(10); ok("il destro rinuncia", is_equal_approx(p.mana, 96) and p.charge == 0, p.mana)
	await hold_rune("staff"); p._rune = "r_fire"; var s0 = p.stamina; p.bot["use"] = true; await w(0.08); p.bot.erase("use"); await w(0.1); ok("bastone, clic: non colpisce", p._blow_t <= 0 and p._swing.is_empty() and is_equal_approx(p.mana, 96), [p._blow_t, p.mana, s0])
	await w(1.0); p.bot["use"] = true; await w(1.3); ok("bastone, tenuto: carica", p.charge == 1.0, p.charge); if foto: await pic("bastone")
	p.mana = 96; p._mana_wait = 1e6; p.bot.erase("use"); await steps(5); ok("bastone: parte la brace", is_equal_approx(p.mana, 86) and p.item() == "staff", p.mana); await w(1.0); await hold_rune("r_fire"); p._mana_wait = 0; p.mana = 50; await w(4); ok("un ventesimo del fiato, piu' lo Spirito", absf((p.mana - 50) / 4.0 - 17.0 / 20.0 * (1.0 + p.hero.v("mana_regen"))) < 0.1 and p.hero.v("mana_regen") > 0.5, [(p.mana - 50) / 4.0, p.hero.v("mana_regen")])
	# da vicinissimo la runa parte lo stesso
	for z in Z: z.stun = 1e6
	p.global_position = Z[0].pos - f * 1.6 + Vector3.UP * 0.1; await w(0.4); await aim(Z[0].pos + Vector3.UP * 1.1); var h0 = Z[0].hp; m0 = p.mana; p._blow_t = 0; await spell(); await w(0.5); ok("anche a un passo", Z[0].hp < h0 and p.mana < m0 and p.item() == "r_fire", [h0, Z[0].hp, p.item()])
	# frana
	for z in Z: z.stun = 1e6
	h0 = [Z[0].hp, Z[1].hp]; p.global_position = Z[0].pos - f * 3.5 + Vector3.UP * 0.2; await hold_rune("r_slide"); await aim((Z[0].pos + Z[1].pos) * 0.5 + Vector3.UP); print("  frana: modo ", p.mode, " mana ", p.mana, " dist ", p.global_position.distance_to(Z[0].pos)); await spell(); if foto: await pic("frana")
	await w(0.5); ok("la frana li prende tutti e due", Z[0].hp < h0[0] - 25 and Z[1].hp < h0[1] - 25, [h0, Z[0].hp, Z[1].hp])
	h0 = Z[0].hp; await w(0.6); await aim(p.cam.global_position - f * 3); p.mana = 100; await spell(); await w(0.4); ok("non chi sta dietro", Z[0].hp == h0); E.zombies.men.clear(); await w(1)
	# senza mana
	p.mana = 5; p._blow_t = 0; await spell(); await w(0.2); ok("senza mana niente", p.mana < 6 and p.mana >= 5, p.mana)
	# lumi
	await hold_rune("r_light"); p.mana = 125; await aim(p.cam.global_position + f * 6 + Vector3.UP * 0.6)
	for i in 4: p._blow_t = 0; p.mana = 125; await spell(); await w(0.5)
	ok("tre lumi al massimo", M.orbs.size() == 3, M.orbs.size()); await w(1.0); var q = M.orbs[-1].pos; ok("fanno luce e tengono lontani i ragni", g.light_at(q) == 1.0 and not E.light_on(q).is_empty() and G.sdf(q) < 0.0, G.sdf(q)); if foto: await pic("lume")
	for b in M.orbs: b.t = 0.05
	await w(0.3); ok("poi si spengono", M.orbs.is_empty())
	# soffio, scorza, piuma
	await hold_rune("r_heal"); p.mana = 125; p.hp = 40; await spell(); await w(0.2); ok("cura", p.hp > 57 and p.mana < 82, p.hp); if foto: await pic("soffio")
	await hold_rune("r_bark"); p.mana = 125; await spell(); await w(0.2); var wd = p.ward; ok("scorza", wd > 18, wd); p._safe = 0; p.hp = 90; p.struck(20, p.chest() + f, 0, false, "prova"); ok("assorbe", p.hp == 90 and p.ward < wd and p.ward > 0, [p.hp, p.ward]); if foto: await pic("scorza")
	p.ward_t = 0.0; await w(0.1); ok("e scade", p.ward == 0.0)
	await hold_rune("r_feather"); var hall = G.halls[1]; var up = hall.pos
	var fell = []
	for t in 2:
		p.set_physics_process(true); p.hp = p.max_hp(); p.feather = 0; p.mana = 125; p.untie(); p.mode = 0; p.global_position = p.global_position
		var a = G.drop(G.start_pos + Vector3.UP); var roof = G.march(a + Vector3.UP, Vector3.UP, 30.0); p.global_position = a + Vector3.UP * (minf(roof if roof > 0 else 11.0, 11.0) - 1.5); p.velocity = Vector3.ZERO; p._air_speed = 0
		if t == 1: p._blow_t = 0; p.feather = 14.0
		await w(3.5); print("  caduta da ", snappedf(p.global_position.y - a.y, 0.1), " vita ", p.hp)
		fell.append(p.max_hp() - p.hp); p.alive = true
	ok("con la piuma ci si fa meno male, ma ci si fa male", fell[0] > 15 and fell[1] > 3 and fell[1] < fell[0] * 0.8, fell)
	p.feather = 0; p._blow_t = 0; p.mana = 125; await spell(); await w(0.1); ok("la piuma si lancia", p.feather > 13, p.feather)
	# ventaglio di B
	p._select(0); p._rune = "r_heal"; p.bot["rune"] = true; await tap("rune"); p.bot.erase("rune"); await w(0.2); ok("tocco: l'ultima runa", p.item() == "r_heal", p.item())
	p.bot["rune"] = true; await tap("rune"); await w(0.4); p._point(Vector2.from_angle(Player.wheel_angle(2, 6)) * 90); if foto: await pic("ventaglio")
	p.bot.erase("rune"); await w(0.2); ok("ventaglio: il lume", p.item() == "r_light", p.item())
	# altari su piu' semi
	print("  altari ", G.altars.size()); ok("almeno un altare", G.altars.size() >= 1 and G.altars.size() <= 4)
	for i in G.altars.size():
		var A = G.altars[i]; ok("a terra, asciutto e libero", G.sdf(A + Vector3.UP * 1.3) < -0.9 and G.water_at(A).x <= 0.05 and G.normal(A, 0.6).y > 0.85, A)
	var A = G.altars[0]; var side = Vector3.RIGHT
	for i in 8:
		var v = Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8); if G.sdf(A + v * 2.2 + Vector3.UP) < -0.6 and absf(G.drop(A + v * 2.2 + Vector3.UP).y - A.y) < 0.8: side = v; if v.dot(Vector3(sin(M._altars[0].n.rotation.y), 0, cos(M._altars[0].n.rotation.y))) > 0.6: break
	await put(G.drop(A + side * 2.2 + Vector3.UP) + Vector3.UP * 0.1); await aim(A + Vector3.UP * 1.1); await w(0.4); ok("lo si mira", p.target.get("type", "") == "altar", p.target); if foto: await pic("altare")
	p.mana = 1; var k = M.altar_rune(0); var n0 = p.count(k); p.bot["interact"] = true; await w(1.0); ok("serve tempo", p.count(k) == n0 and not Net.opened.has(Bal.ALTAR)); await w(1.6); p.bot.erase("interact")
	ok("una runa e tutto il mana", p.count(k) == n0 + 1 and p.mana > 124 and Net.opened.has(Bal.ALTAR), [p.count(k), p.mana]); await w(0.3); await aim(A + Vector3.UP * 1.1); ok("poi e' spento", p.target.get("type", "") != "altar"); if foto: await w(0.6); await pic("spento")
	# bastone in mischia, scheda
	if foto:
		p.torch_on = true; p.pitch = -0.2; p._select(Bal.HAND_ITEMS.find("staff")); p.hero.d.pend = []; await w(1.0); await pic("bastone"); g.hud.sheet.toggle(); await w(0.3); await pic("scheda"); g.hud.sheet.close(); g.hud.ui.toggle(); await w(0.3); await pic("zaino"); g.hud.ui.close()
	print("FALLITI ", fails); get_tree().quit()
