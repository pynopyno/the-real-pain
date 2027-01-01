extends "res://tests/meccaniche.gd"
## Nemici svegli: niente spigoli, giu' dalle sporgenze, armi diverse, cure, ripari.
func _ready():
	await get_tree().process_frame; main._do_host(); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1001")), 0.4); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; p._safe = 1e6; g.hud._intro = 0.0; var E = g.enemies; var Z = E.zombies; var R = E.raiders; var G = g.gen
	for s in [E, Z, R, E.director, E.bosses]: s.set_physics_process(false)
	var all = Z.men.values() + R.men.values(); all.shuffle(); var few = 6 if dev.a.get("parte", "") == "lotta" else 40; E.nests.clear(); E.sims.clear(); E.zones.clear(); E.critters.all.clear(); await w(0.5)
	# strade: chi ha una via a piedi ci arriva
	var N = R.nav; var tried = 0; var arr = 0; var hop = 0; var lost = []; var t0 = Time.get_ticks_msec(); var worst = 0
	for z in all:
		if tried >= few or Time.get_ticks_msec() - t0 > 30000: break
		var a = z.pos; var q = Vector3.INF
		for k in 12:
			var c = a + Vector3(randf_range(-22, 22), randf_range(-3, 3), randf_range(-22, 22))
			if G.sdf(c) < -1.0: c = R.ground(G.drop(c, 12.0) + Vector3.UP * 0.3); if c != Vector3.INF and c.distance_to(a) > 9 and absf(c.y - a.y) < 6: q = c; break
		if q == Vector3.INF: continue
		var id = N.ask(a, q); var r = {}
		while r.is_empty(): await get_tree().process_frame; r = N.take(id)
		if not r.ok: continue
		tried += 1; hop += int(r.way.any(func(x): return x[1])); var m = {"pos": a, "side": 1.0, "sp": 0.0}
		for i in 350:
			var u = Time.get_ticks_usec(); R.go(m, q, 3.0, 0.1); worst = maxi(worst, Time.get_ticks_usec() - u)
			if m.has("n_ask"): await get_tree().process_frame
			if m.pos.distance_to(q) < 1.4: break
		if m.pos.distance_to(q) < 1.5: arr += 1
		else: lost.append([a, m.pos, q, m.get("n_i"), m.get("n_way", []).slice(0, 30), m.get("n_cd"), m.has("n_ask")])
	ok("chi ha una strada arriva", tried >= mini(few, 15) and arr >= tried - 1, "%d su %d, con salti %d, passo peggiore %.1f ms %s" % [arr, tried, hop, worst / 1000.0, lost])
	# nati dove non si esce: scendono o spariscono
	var bad = 0; var seen = 0; var moved = 0; var gone = 0; t0 = Time.get_ticks_msec()
	if few < 40: all = all.slice(0, 60)
	for z in all: z.vet = N.check(z.pos); z.vet_at = z.pos
	for z in all:
		while Time.get_ticks_msec() - t0 < 25000:
			var r = R.vet(z); if not r: gone += 1; z.erase("vetted"); break
			if z.has("vetted"): break
			await get_tree().process_frame
		if not z.has("vetted"): continue
		seen += 1
		if z.has("fall"): moved += 1; for i in 60: if not R.falling(z, 0.1): break
		if z.has("fall") or R.ground(z.pos) == Vector3.INF and N.here(z.pos) == Vector3i.MAX: bad += 1; print("    fuori ", z.pos, " ", z.has("lair"), z.has("fall"), " ", G.sdf(z.pos + Vector3.UP * 1.1), " da ", z.vet_at)
	ok("nessuno resta su una sporgenza", seen > 50 and bad == 0, "visti %d, scesi %d, tolti %d" % [seen, moved, gone])
	if dev.a.get("parte", "") == "strade": print("FALLITI ", fails); get_tree().quit(); return
	# armi
	var cnt = {}; for i in 2000: var k = R.Rules.weapon(R.Rules.JOBS[i % 6], R.roll); cnt[k] = cnt.get(k, 0) + 1
	ok("armi diverse", cnt.size() == 9 and cnt.values().min() > 30, cnt)
	Z.men.clear(); R.groups.clear(); R.men.clear(); var H = G.halls[0]
	for i in G.halls.size(): if i != E.lair and not G.statue_near(G.drop(G.halls[i].pos) + Vector3.UP * 1.5, 5.0) and (G.halls[i].r > H.r or H == G.halls[E.lair] or H == G.halls[0]): H = G.halls[i]      # non ai piedi di un colosso
	await put(G.drop(H.pos) + Vector3.UP * 0.2); await w(1.0); p.torch_on = true; var f = Vector3.INF
	for i in 200:
		var a = randf() * TAU; var c = R.ground(G.drop(p.global_position + Vector3(cos(a), 0.3, sin(a)) * randf_range(9, 13) + Vector3.UP, 6) + Vector3.UP * 0.3)
		if c != Vector3.INF and R.sees(c + Vector3.UP * 1.5, p.chest()): f = c; break
	ok("posto per la prova", f != Vector3.INF)
	var fx = {}; Net.effect.connect(func(k, d): fx[k if k != "hex" else "hex%d" % d[2]] = fx.get(k if k != "hex" else "hex%d" % d[2], 0) + 1)
	var nest = {"pos": f, "n": Vector3.UP, "sp": [], "max": 0, "grow": 0.0, "mad": 0.0, "f": 0.5, "hall": -1, "alert": 0.0}; E.nests.append(nest)
	E.set_physics_process(true); R.set_physics_process(true)
	var foe = func(wpn, hp):
		R.groups.clear(); R.men.clear(); var gr = {"men": [], "social": "hostile", "rival": -1, "gid": 0, "original": 1, "mood": R.FIGHT, "quiet": 9.0, "awake": true, "lost": 0.0, "nest": nest}; R._man_at(gr, f, 0.0, wpn); R.groups.append(gr); var m = gr.men[0]; m.hp = hp; m.last = p.chest(); m.who = 1; return m
	for k in ["bow", "crossbow", "pistol", "shotgun", "staff"]:
		fx.clear(); p.hp = 100; p._safe = 0.0; var m = foe.call(k, 100.0); var t = 0.0; var low = 100.0
		while t < 12 and (low >= 100 or t < 5): await w(0.2); t += 0.2; low = minf(low, p.hp); p.hp = 100.0
		p._safe = 1e6; var did = fx.get("hex2", 0) if k in ["bow", "crossbow"] else fx.get("shot", 0) if k != "staff" else fx.get("hex0", 0) + fx.get("hex1", 0) + fx.get("landslide", 0)
		ok("attacca con " + k, did > 0 and R.vis.size() > 0, [fx, low, R.men.has(m.id), m.get("prey"), m.aim, m.gun, m.load, m.pos.distance_to(p.chest()), p.mode, p.alive, m.foe, E.bosses.get("on"), R.groups.map(func(x): return [x.mood, x.awake, x.men.size()])]); if dev.a.has("foto") and R.vis.has(m.id): await aim(R.vis[m.id].position + Vector3.UP); await w(0.3); await dev.shot("sv_" + k)
	# si cura
	fx.clear(); var m = foe.call("pistol", 45.0); m.bands = 1; var t = 0.0
	while t < 16 and m.hp < 60: await w(0.2); t += 0.2
	ok("ferito si ripara e si fascia", m.hp > 80 and m.bands == 0 and fx.has("patch"), [m.hp, t, m.has("hide")])
	m = foe.call("pistol", 45.0); m.bands = 1; m.patch = 2.0; R.hurt(m.id, 5.0, 1, p.chest()); ok("un colpo lo interrompe", m.patch == 0.0 and m.bands == 1)
	m.mag = 1; R._spend(m, 1.0); ok("finiti i colpi ricarica", m.load > 1.0 and m.mag == 0)
	# lo sciamano copre i suoi
	fx.clear(); m = foe.call("pistol", 90.0); var sh = R.groups[0]; R._man_at(sh, f, 0.0, "staff"); t = 0.0
	while t < 14 and not fx.has("shell"): await w(0.2); t += 0.2
	ok("lo sciamano mette la scorza", fx.has("shell"), [t, fx]); m.ward = 30.0; var hp = m.hp; R.hurt(m.id, 20.0, 0); ok("la scorza assorbe", m.hp == hp and m.ward == 10.0)
	fx.clear(); m.hp = 40; t = 0.0
	while t < 14 and not fx.has("mend"): m.hp = minf(m.hp, 40.0); await w(0.2); t += 0.2
	ok("e li cura", fx.has("mend"), t)
	print("FALLITI ", fails); get_tree().quit()
