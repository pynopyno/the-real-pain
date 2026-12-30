extends "res://tests/meccaniche.gd"
## Bestiole: quante e dove, fughe, avvertimento e veleno, carne e razione, asino al bivacco.
func _ready():
	await get_tree().process_frame; main._do_host(); Net.start_expedition(int(dev.a.get("seed","1001")), float(dev.a.get("taglia","0.5"))); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; var E = g.enemies; var C = E.critters; var G = g.gen
	for x in [E, E.director, E.raiders, E.zombies, E.bosses]: x.set_physics_process(false)
	var by = [0, 0, 0, 0]; var bad = 0
	for id in C.all:
		var z = C.all[id]; by[z.kind] += 1
		if G.sdf(z.pos + Vector3.UP * 0.3) > 0 or absf(G.sdf(z.pos)) > 0.3: bad += 1
		if z.kind < 2 and z.pos.distance_to(G.start_pos) < Bal.PET_SAFE: bad += 1
	ok("bestiole sparse", C.all.size() > 20 and C.all.size() < 130 and by.min() > 0, by); ok("tutte a terra", bad == 0, bad)
	var m = g.get_node_or_null("Asino"); ok("asino al bivacco", m != null, "" if m == null else "a %.1f m dalla partenza" % m.position.distance_to(G.start_pos))
	# un posto piano vicino alla partenza
	C.all.clear(); var at = Vector3.INF
	for i in 300:
		var q = Critters.floor_at(G, G.drop(G.start_pos + Vector3(cos(i * 2.4), 0.6, sin(i * 2.4)) * Vector3(1, 1, 1) * (3.0 + i * 0.02), 5)); if q == Vector3.INF: continue
		var flat = true
		for a in 8:
			var f = Critters.floor_at(G, q + Vector3(cos(a * PI / 4), 0, sin(a * PI / 4)) * 1.4); if f == Vector3.INF or absf(f.y - q.y) > 0.3: flat = false
		if flat and (m == null or m.position.distance_to(q) > 2.5): at = q; break
	ok("posto piano", at != Vector3.INF)
	for k in [0, 1]:
		await put(at + Vector3(1.0, 0.2, 0)); var z = C.spawn(at, k); p.venom = 0.0; var t = 0.0; var warned = -1.0; E.set_physics_process(true)
		while t < 6 and p.venom <= 0: await w(0.1); t += 0.1; if z.st == Critters.WARN and warned < 0: warned = t
		ok(["scorpione", "serpente"][k] + " avverte e poi avvelena", p.venom > 5 and warned >= 0 and t - warned > 0.7, [snappedf(t, 0.1), snappedf(warned, 0.1), p.venom, p.hp])
		C.all.erase(z.id); var h = p.hp; await w(5); ok("la vita cala piano", h - p.hp > 4 and h - p.hp < 6, h - p.hp)
		p.bag.add("bandage", 1); p._hold_done("bandage"); h = p.hp; await w(2); ok("la benda ferma il veleno", p.venom == 0 and p.hp >= h)
	p.hp = 3.0; p.poison(1.5); await w(3); ok("poco veleno non uccide", p.alive and p.hp > 1.4, p.hp); p.hp = 100
	# chi si allontana la scampa
	await put(at + Vector3(1.0, 0.2, 0)); var s = C.spawn(at, 1); await w(0.6); p.global_position = at + Vector3(0, 0.2, 0) + (G.start_pos - at).normalized() * 4.5; await w(3); ok("chi si allontana la scampa", p.venom == 0); C.all.erase(s.id)
	# fughe
	for k in [2, 3]:
		await put(at + Vector3(2.6, 0.2, 0)); var z = C.spawn(at, k); var d0 = z.pos.distance_to(p.global_position); await w(1.5); ok(["salamandra", "armadillo"][k - 2] + " scappa", z.pos.distance_to(p.global_position) > d0 + 0.5 or z.st == Critters.WARN, [d0, z.pos.distance_to(p.global_position), z.st]); ok("innocua", p.venom == 0 and p.hp == 100); C.all.erase(z.id)
	# colpita col tubo, carne, razione
	var got = 0
	C.set_physics_process(false)
	for k in [0, 1, 2, 3]:
		await put(at + Vector3(1.2, 0.2, 0)); var z = C.spawn(at, k); await w(0.4); await aim(C.ball(z.id)[0]); var hits = 0
		var tr = E.trace(p.cam.global_position, -p.cam.global_basis.z, 20.0); ok("mira", tr.get("kind", "") == "critter", tr.get("kind", ""))
		while C.all.has(z.id) and hits < 5: await tap("melee"); await w(0.9); hits += 1
		ok("si uccide col tubo", not C.all.has(z.id), hits); await w(0.3); ok("resta il corpo", C._dead.size() > 0 and not C.vis.has(z.id))
		for id in Net.objs.keys():
			if Net.objs[id].kind == "drop" and Net.objs[id].data.items.has("meat"): Net.take(id)
		await w(0.3); got += Bal.PET_MEAT[k]
	ok("carne raccolta", p.count("meat") == got, p.count("meat")); var r0 = p.count("ration"); var i = Bal.RECIPES.find_custom(func(r): return r.out == "ration"); g.fires[-1] = p.global_position; ok("razione possibile", p.can_craft(i)); p.craft(i); ok("razione fatta", p.count("ration") == r0 + 1 and p.count("meat") == got - 3); g.fires.erase(-1)
	print("FALLITI ", fails); get_tree().quit()
