extends SceneTree
## Statue: quante, quanto alte, mai sulle vie ne' nella roccia. godot --headless --path . -s res://tests/statue.gd -- 1000 1004 0.35
func _init():
	var a = OS.get_cmdline_user_args(); var s0 = int(a[0]); var s1 = int(a[1]); var bad = 0; var none = 0
	for s in range(s0, s1 + 1):
		var t0 = Time.get_ticks_msec(); var g = load("res://scripts/cave_gen.gd").new(s, 1, float(a[2])); t0 = Time.get_ticks_msec() - t0; var t1 = Time.get_ticks_usec(); g.statues.clear(); g._si.clear(); g._statues(); t1 = Time.get_ticks_usec() - t1
		var hs = g.statues.map(func(x): return snappedf(x.h, 0.1)); hs.sort(); hs.reverse(); var kinds = {}; var near = 1e9; var deep = 0
		for x in g.statues:
			kinds[x.kind] = 1; var low = 0.0      # ingombro all'altezza di chi passa: le braccia in alto non contano
			for i in clampi(ceili(3.5 / x.h * 12.0), 1, 12): var sh = Statues.SHAPE[x.kind][i]; low = maxf(low, (Vector2(sh.x, sh.y).length() + sh.z) * x.h)
			for l in g.links:
				for i in range(1, l.pts.size()):
					var q = Geometry3D.get_closest_point_to_segment(x.pos + Vector3.UP * 1.5, l.pts[i-1], l.pts[i]); if absf(q.y - x.pos.y) < x.h + 3: near = minf(near, Vector2(q.x - x.pos.x, q.z - x.pos.z).length() - low)
			if g.bare(x.pos + Vector3.UP * x.h * 0.6) > -0.2: deep += 1
			if g.sdf(x.pos + Vector3.UP * x.h * 0.25) < 0.0: deep += 1
		var giants = hs.filter(func(v): return v >= 9.0).size(); if giants < 1: none += 1
		if near < 1.5 or deep > 0: bad += 1
		print("seed %d: hall %d, statue %d %s, tipi %d, dalle vie %.1f m, dentro la roccia %d, generata in %d ms (statue %.0f)" % [s, g.halls.size(), hs.size(), hs, kinds.size(), near, deep, t0, t1 / 1000.0])
	if none * 3 > s1 - s0 + 1: bad += 1; print("  FAIL troppe mappe senza colossi  ", none)
	print("FALLITI ", bad); quit()
