extends SceneTree
## Massi di copertura: quanti, dove, mai sulle vie, un giro libero attorno, uguali a ogni generazione, e quanto riparano.
## godot --headless --path . -s res://tests/massi.gd -- 1000 1002 0.2
func _init():
	var a = OS.get_cmdline_user_args(); var s0 = int(a[0]); var bad = 0
	for s in range(s0, int(a[1]) + 1):
		var size = float(a[2]) if a.size() > 2 else 0.2; var t0 = Time.get_ticks_msec(); var g = load("res://scripts/cave_gen.gd").new(s, 1, size); t0 = Time.get_ticks_msec() - t0
		var t1 = Time.get_ticks_msec(); var n0 = g.boulders.size(); var B = g.boulders
		var wide = (g.halls + g.rooms).slice(1).filter(func(h): return h.r >= Bal.BOULDER_HALL); var with = 0; var per = []
		for h in wide: var n = B.filter(func(b): return b.pos.distance_to(h.pos) < h.r * 1.4).size(); per.append(n); with += int(n > 0)
		var near = 1e9; var shut = 0; var open = 0; var low = [0, 0, 0]
		for b in B:
			for l in g.links + g.ends:
				for i in range(1, l.pts.size()):
					var q = Geometry3D.get_closest_point_to_segment(b.pos + Vector3.UP * 1.4, l.pts[i-1], l.pts[i]); if absf(q.y - b.pos.y) < 5: near = minf(near, Vector2(q.x - b.pos.x, q.z - b.pos.z).length() - b.r)
			for k in 16:
				var d = Vector3(cos(k * TAU / 16), 0, sin(k * TAU / 16)); var q = b.pos + d * (b.r + 0.9) + Vector3.UP * 1.2; if g.sdf(q) > -0.35: shut += 1
				# chi sta a ridosso, e uno che guarda da 9 metri dall'altra parte
				var e = b.pos - d * (b.r + 7.0) + Vector3.UP * 1.5; if g.bare(e) > -0.3 or k % 4: continue
				open += 1; var me = b.pos + d * (b.r + 0.5)
				for j in 3: var to = me + Vector3.UP * [0.65, 1.0, 1.6][j]; low[j] += int(g.march(e, (to - e).normalized(), e.distance_to(to) - 0.3) >= 0.0)
		if near < 1.5 or shut > 0 or with < wide.size() * 0.6 or low[0] < open * 0.9: bad += 1
		print("seed %d: %d massi (%d alti) in %d sale su %d %s, dalle vie %.1f m, giri chiusi %d, coperti accovacciati %d, in piedi al petto %d, del tutto %d su %d, generata in %d ms" % [s, n0, B.filter(func(b): return b.tall).size(), with, wide.size(), per, near, shut, low[0], low[1], low[2], open, t0])
		if s == s0: var h = load("res://scripts/cave_gen.gd").new(s, 1, size); var same = str(h.boulders) == str(B); print("  uguali ", same); bad += int(not same)
	print("FALLITI ", bad); quit()
