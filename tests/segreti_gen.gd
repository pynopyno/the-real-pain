extends SceneTree
## Stanze sigillate, trappole e scorte: quante, dove, sempre uguali. godot --headless --path . -s res://tests/segreti_gen.gd -- 1000 1005 0.35
func _init():
	var a = OS.get_cmdline_user_args(); var bad = 0; var T = {"villaggi": 0, "porte": 0, "chiave_cassa": 0, "guardiano": 0, "senza": 0, "trappole": 0, "scorte": 0, "fuochi": 0}
	for s in range(int(a[0]), int(a[1]) + 1):
		var g = load("res://scripts/cave_gen.gd").new(s, 1, float(a[2])); T.villaggi += g.borghi.filter(func(b): return b.posti > 0).size(); T.fuochi += g.borghi.filter(func(b): return b.get("fuoco", Vector3.INF) != Vector3.INF).size()
		T.trappole += g.traps.size(); T.porte += g.vaults.size(); T.scorte += g.caches.filter(func(c): return c.kind == "stash").size()
		for v in g.vaults:
			var h = g.homes[v.home]; var n = h.passaggi.filter(func(e): return e[0] == v.cella or e[1] == v.cella).size(); if n != 1: bad += 1; print("  porte ", n)
			var B = g.borghi[v.borgo]; var key = false
			for i in B.ali: for c in g.caches: key = key or c.items.has("key") and Homes.inside(g.homes[i], c.pos, 0.0)
			T.chiave_cassa += int(key); T.guardiano += int(B.has("guardiano")); T.senza += int(not key and not B.has("guardiano"))
			# la soglia e' vuota e sta fra due muri
			var side = Vector3(cos(v.yaw), 0, -sin(v.yaw)); if g.sdf(v.pos + Vector3.UP * 1.1) > -0.4 or g.sdf(v.pos + side * 1.0 + Vector3.UP) < 0.0 or g.sdf(v.pos - side * 1.0 + Vector3.UP) < 0.0: bad += 1; print("  soglia male ", v.pos, " ", g.sdf(v.pos + Vector3.UP * 1.1), " ", g.sdf(v.pos + side + Vector3.UP), " ", g.sdf(v.pos - side + Vector3.UP))
			for l in g.links: for p in l.pts: if p.distance_to(v.pos) < 1.5: bad += 1; print("  sulla via")
		for t in g.traps:
			if absf(g.sdf(t.pos)) > 0.25 or g.sdf(t.pos + Vector3.UP) > -0.5: bad += 1; print("  trappola male ", g.sdf(t.pos), " ", g.sdf(t.pos + Vector3.UP))
			for B in g.borghi: for w in B.vie: for j in int(w.l): if (w.a + w.b.z * j).distance_to(t.pos) < 0.8: bad += 1; print("  trappola sulla via")
		for c in g.caches: if c.kind == "stash" and (g.sdf(c.pos - Vector3.UP * 0.14) < -0.12 or g.sdf(c.pos + Vector3.UP * 0.3) > -0.05): bad += 1; print("  scorte male ", c.tema, " ", g.sdf(c.pos - Vector3.UP * 0.14), " ", g.sdf(c.pos + Vector3.UP * 0.3))
	print(T, " FALLITI ", bad); quit()
