extends SceneTree
## Abissi insieme al resto: niente insenature, statue o case dove si apre un pozzo o in un vicolo cieco; tana del boss e colossi al loro posto; rifugi lontani dalla via sicura.
## godot --headless --path . -s res://tests/abissi_misto.gd -- primo ultimo taglia variabilita'
func _init():
	var a = OS.get_cmdline_user_args(); var bad = 0
	for s in range(int(a[0]), int(a[1]) + 1): bad += check(s, float(a[2]), int(a[3]))
	print("FALLITI ", bad); quit()
func check(s, size, va):
	var t = Time.get_ticks_msec(); var g = load("res://scripts/cave_gen.gd").new(s, 1, size, Bal.BORGHI, Bal.BORGHI_MAX, Vector3i(va, 1, 1)); t = Time.get_ticks_msec() - t; var no = []
	var ways = []; var taps = {}
	for e in g.ends: ways.append([e.pts, e.kind])
	for l in g.links:
		for x in ["inlet", "outlet"]: taps[l.get(x, "?")] = taps.get(l.get(x, "?"), 0) + 1
		if l.get("inlet", "") == "pavimento": ways.append([PackedVector3Array([l.pts[0], l.pts[1]]), "pozzo"])
		if l.get("outlet", "") == "volta": ways.append([PackedVector3Array([l.pts[-2], l.pts[-1]]), "volta"])
	for w in ways:
		for i in range(1, w[0].size()):
			var A = w[0][i - 1]; var B = w[0][i]
			for k in int(A.distance_to(B)) + 1:
				var p = A.lerp(B, minf(1.0, k / maxf(A.distance_to(B), 0.01)))
				if g.sdf(p) > -0.4: no.append("chiuso %s %s" % [w[1], p.round()]); break
				if g.statue_near(p, 0.5): no.append("statua %s %s" % [w[1], p.round()]); break
	for c in g.coves:
		if c.crack: continue
		for k in 2: if c.ends[k] and c.into[k] < 0 and g.near_opening(c.pts[0 if k == 0 else -1]): no.append("insenatura su un'apertura")
	for h in g.shelters:
		for i in range(1, g.path.size()): if Geometry3D.get_closest_point_to_segment(h, g.path[i - 1], g.path[i]).distance_to(h) < 13.0: no.append("rifugio sulla via"); break
	var big = 0.0; for h in g.halls: big = maxf(big, h.r)
	print("seed %d taglia %.2f ×%d: %d ms, sale %d (max r %.0f), vicoli %d, insenature %d, statue %d, tana %d, laghi %d, %s" % [s, size, va, t, g.halls.size(), big, g.ends.size(), g.coves.size(), g.statues.size() if "statues" in g else -1, g.lair(), g.lakes.size(), taps])
	for x in no.slice(0, 6): print("  FAIL ", x)
	return no.size()
