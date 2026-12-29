extends "res://tests/meccaniche.gd"
## Due processi (--ruolo=host / ospite): l'ospite viene avvelenato da un serpente simulato dall'host, lo uccide e raccoglie la carne.
func _ready():
	var H = dev.a.get("ruolo", "host") == "host"; var n = "H" if H else "C"; await get_tree().process_frame
	if H: main._do_host(); while Net.players.size() < 2: await get_tree().process_frame
	else: main._do_join("127.0.0.1")
	if H: Net.cloud = 3; Net.start_expedition(1001, 0.5)
	while main.game == null or main.game.loading(): await get_tree().process_frame
	g = main.game; p = g.player; p.bot = {"x": 1}; var C = g.enemies.critters; var G = g.gen; var at = Vector3.INF
	for i in 300:
		var q = Critters.floor_at(G, G.drop(G.start_pos + Vector3(cos(i * 2.4), 0.6, sin(i * 2.4)) * Vector3(6 + i * 0.02, 1, 6 + i * 0.02), 5)); if q == Vector3.INF: continue
		var flat = true
		for a in 8:
			var f = Critters.floor_at(G, q + Vector3(cos(a * PI / 4), 0, sin(a * PI / 4)) * 1.4); if f == Vector3.INF or absf(f.y - q.y) > 0.35: flat = false
		if flat: at = q; break
	ok(n + " asino", g.has_node("Asino"))
	if H:
		g.enemies.director.set_physics_process(false); g.enemies.nests.clear(); g.enemies.sims.clear(); g.enemies.raiders.groups.clear(); g.enemies.zombies.men.clear(); C.all.clear(); C.spawn(at, 1)
		var t = 0.0
		while not C.all.is_empty() and t < 40: await w(0.2); t += 0.2
		ok("H il serpente e' morto", C.all.is_empty()); await w(4)
	else:
		ok("C bestiole solo dall'host", C.all.is_empty()); await put(at + Vector3(1.0, 0.2, 0)); var t = 0.0
		while p.venom <= 0 and t < 15: await w(0.1); t += 0.1
		ok("C lo vede", C.vis.size() == 1, C.vis.size()); ok("C avvelenato", p.venom > 5, p.venom); var id = C.vis.keys()[0]; t = 0.0
		while C.vis.has(id) and t < 12: await aim(C.ball(id)[0]); await tap("melee"); await w(0.8); t += 0.8
		ok("C lo uccide", C._gone.has(id)); await w(0.6)
		for o in Net.objs.keys():
			if Net.objs[o].kind == "drop" and Net.objs[o].data.items.has("meat"): Net.take(o)
		await w(0.6); ok("C carne", p.count("meat") == 1, p.count("meat"))
	print(n, " FALLITI ", fails); get_tree().quit()
