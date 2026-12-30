extends SceneTree
## Case e rientranze: quante, mai sulle vie, celle vuote d'aria, soglie raggiungibili. godot --headless --path . -s res://tests/case.gd -- 1000 1003 0.35
func _init():
	var a = OS.get_cmdline_user_args(); var bad = 0
	for s in range(int(a[0]), int(a[1]) + 1):
		var t0 = Time.get_ticks_msec(); var g = load("res://scripts/cave_gen.gd").new(s, 1, float(a[2])); t0 = Time.get_ticks_msec() - t0; var near = 1e9; var shut = 0; var cells = 0; var kinds = {"rientranza": 0, "gruppo": 0}; var tall = 0
		for h in g.homes:
			if h.has("style"): kinds[h.style] = kinds.get(h.style, 0) + 1; continue
			kinds["rientranza" if h.wings else "gruppo"] += 1; cells += h.up.size(); tall += int(h.up.values().max() > 1)
			var inv = h.inv; var ar = Homes.area(h, h.drop)
			for l in g.links: for i in range(1, l.pts.size()): for k in 9:
				var q = inv * (l.pts[i-1].lerp(l.pts[i], k / 8.0) - h.pos)
				if q.y < -4 or q.y > Homes.tall(h) + 2: continue
				near = minf(near, Vector2(maxf(maxf(ar.position.x - q.x, q.x - ar.end.x), 0), maxf(maxf(ar.position.y - q.z, q.z - ar.end.y), 0)).length())
			for q in h.spots: if g.sdf(h.pos + inv.inverse() * (q + Vector3.UP * 1.1)) > -0.3: shut += 1; print("  cella piena ", q, " ", h.up, " ", h.wings)
			if h.has("borgo"): continue      # i villaggi hanno tests/borghi.gd
			# dalla porta della prima cella si esce camminando
			var out = false
			for c in h.up: 
				var o = Homes.at(c)
				if c.y == 0 or not h.up.has(c - Vector2i(0, 1)): out = out or range(12).all(func(k): return g.sdf(h.pos + inv.inverse() * Vector3(o.x, 1.2, o.z + k * 0.3)) < -0.25)
			if not out: shut += 1; print("  senza uscita ", h.up, " ", h.wings, " ", h.pos)
		if near < 1.3 or shut > 0: bad += 1
		print("seed %d: rientranze %d, case %s, celle %d, a due piani %d, dalle vie %.1f m, chiuse %d, statue %d, generata in %d ms" % [s, g.recesses.size(), kinds, cells, tall, near, shut, g.statues.size(), t0])
	print("FALLITI ", bad); quit()
