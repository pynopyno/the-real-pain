extends "res://tests/meccaniche.gd"
## Villaggi abitati: zombie nelle stanze e non sulle vie, casse raggiungibili e apribili, gli zombie sanno uscire a caccia.
func _ready():
	await get_tree().process_frame; main._do_host(); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1002")), 0.35); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; g.hud._intro = 0.0; var E = g.enemies; for s in [E, E.zombies, E.raiders, E.director]: s.set_physics_process(false)
	var G = g.gen; var men = E.zombies.men.values(); var big = 0; var lived = 0; var inside = 0; var worst = 0; var crates = 0; var bad = 0; var open_ = 0
	for v in G.borghi:
		var n = 0
		for i in v.ali: n += men.filter(func(z): return Homes.inside(G.homes[i], z.pos, 0.0)).size()
		if v.posti > 0 and v.centro.distance_to(G.start_pos) > 70: big += 1; lived += int(n > 0)
		inside += n; worst = maxi(worst, n)
		for t in v.vie: for j in range(0, int(t.l)):
			var q = t.a + t.b.z * j + Vector3.UP * t.dy * clampf((j - t.p) / (t.fine - t.p), 0, 1); if men.any(func(z): return z.has("lair") and z.pos.distance_to(q) < 0.8): bad += 1
	print("    villaggi ", G.borghi.size(), " grandi ", big, " abitati ", lived, " zombie dentro ", inside, " su ", men.size(), " al massimo ", worst)
	ok("villaggi abitati", big > 0 and lived >= big * 0.8, [lived, big]); ok("nessuno in agguato sulle vie", bad == 0, bad); ok("mai una folla ingestibile", worst <= 16, worst)
	var stuck = men.filter(func(z): return z.has("lair") and G.sdf(z.pos + Vector3.UP * 0.9) > -0.25).size(); ok("nessuno dentro i mobili", stuck == 0, stuck)
	# le casse: aria sopra, e si aprono dal centro della stanza
	for c in G.caches.size():
		var C = G.caches[c]; var H = null; if C.kind != "crate" or C.has("vault"): continue      # scorte e forzieri: tests/segreti
		for h in G.homes: if h.has("borgo") and Homes.inside(h, C.pos, -0.1): H = h
		if H == null: continue
		crates += 1; if G.sdf(C.pos + Vector3.UP * 1.0) > -0.2 or G.sdf(C.pos - Vector3.UP * 0.12) < 0.0: bad += 1; print("    cassa male ", C.pos, " ", G.sdf(C.pos + Vector3.UP), " ", G.sdf(C.pos - Vector3.UP * 0.12))
		if open_ >= 3: continue
		var cell = null; var best = 9.0
		for k in H.up: var q = H.pos + H.inv.inverse() * Homes.at(k); if q.distance_to(C.pos) < best: best = q.distance_to(C.pos); cell = q
		p.frozen = true; p.global_position = cell + Vector3.UP * 0.3; g.world.focus = cell; var t = 0
		while (not g.world.area_loaded(cell) or g.world.homes.get(G.homes.find(H)) == null) and t < 1500: await get_tree().process_frame; t += 1
		p.frozen = false; p.velocity = Vector3.ZERO; await w(0.4); await aim(C.pos + Vector3.UP * 0.25); await w(0.1); await tap("interact"); await w(0.3)
		ok("cassa aperta", Net.opened.has(c), [p.target, p.global_position - C.pos]); open_ += 1
	print("    casse nei villaggi ", crates); ok("casse al loro posto", bad == 0, [crates, bad])
	# uno zombie in una stanza sente e raggiunge chi sta in piazza
	E.director.set_physics_process(false); var done = 0; var tried = 0
	for v in G.borghi:
		if v.posti == 0 or tried >= 3: continue
		var Z = []
		for i in v.ali: Z += men.filter(func(z): return z.has("lair") and E.zombies.men.has(z.id) and Homes.inside(G.homes[i], z.pos, 0.0))
		if Z.is_empty(): continue
		tried += 1; var z = Z[0]; E.zombies.men = {z.id: z}
		var at = G.drop(v.centro + v.base * Vector3(3.4, 1.4, 1.0), 5.0); p.frozen = true; p.global_position = at + Vector3.UP * 0.2; g.world.focus = at; var t = 0
		while not g.world.area_loaded(at) and t < 1500: await get_tree().process_frame; t += 1
		p.frozen = false; p.torch_on = true; p.torch_fuel = 100; z.home = z.pos; E.set_physics_process(true); E.zombies.set_physics_process(true); var d0 = z.pos.distance_to(p.global_position); var d1 = d0
		for f in 60 * 14:
			p.hp = 100; p.stamina = 100
			if f % 60 == 0: z.mood = 1; z.who = 1; z.last = p.global_position; z.lost = 0.0
			await get_tree().physics_frame; d1 = minf(d1, z.pos.distance_to(p.global_position)); if d1 < 2.2: break
		print("    caccia: da ", snappedf(d0, 0.1), " a ", snappedf(d1, 0.1), " capo ", z.has("chief"), " fermo a ", G.borghi[G.borghi.find(v)].base.inverse() * (z.pos - v.centro), " forma ", v.forma, " casa ", z.home - v.centro, " via ", E.zombies._way_out(z.pos, z.last) - z.pos, " verso ", z.last - z.pos); done += int(d1 < 2.6)
		E.zombies.men = {}; for m in men: E.zombies.men[m.id] = m
		E.set_physics_process(false); E.zombies.set_physics_process(false)
	ok("escono dalle stanze", tried > 0 and done >= tried - 1, [done, tried]); print("FALLITI ", fails); get_tree().quit()
