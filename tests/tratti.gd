extends SceneTree
## Quanto si cammina in tunnel tra una sala e l'altra, lungo la via sicura piu' corta e su tutte le gallerie.
## godot --headless --path . -s res://tests/tratti.gd -- 1000 1007 0.2
func _init():
	var a = OS.get_cmdline_user_args(); var size = float(a[2]) if a.size() > 2 else 1.0
	for s in range(int(a[0]), int(a[1]) + 1):
		var g = load("res://scripts/cave_gen.gd").new(s, 1, size)
		var runs = []; var open = 0.0; var tot = 0.0; var R = [0, 0, 0]
		runs = measure(g, g.path); for r in runs: tot += r
		var len = g.length_of(g.path); var all = []
		for l in g.links: if l.kind == "galleria": all.append_array(measure(g, l.pts))
		runs.sort(); all.sort()
		if "rooms" in g: for q in g.rooms: R[0 if q.r < 7.5 else (1 if q.r < 11.5 else 2)] += 1
		print("seed %d: via %d m, in tunnel %d%%, tratto medio %.0f m, massimo %.0f | tutte le gallerie: medio %.0f, 9 su 10 sotto %.0f, massimo %.0f | sale nei tunnel: piccole %d medie %d grandi %d, hall %d" % [s, len, 100*tot/len, tot/max(1,runs.size()), runs[-1], sum(all)/all.size(), all[int(all.size()*0.9)], all[-1], R[0], R[1], R[2], g.halls.size()])
	quit()
func sum(x):
	var t = 0.0
	for v in x: t += v
	return t
func measure(g, pts):
	var out = []; var run = 0.0
	for i in range(1, pts.size()):
		var L = pts[i].distance_to(pts[i-1]); var d = (pts[i]-pts[i-1])/max(L, 0.01); var side = d.cross(Vector3.UP).normalized(); if side == Vector3.ZERO: continue
		for j in int(L/2.0):
			var p = pts[i-1] + d*j*2.0 + Vector3.UP*0.5; var w = 0.0
			for q in [side, -side]: var t = g.march(p, q, 20.0); w += t if t >= 0 else 20.0
			if w < 12.0: run += 2.0
			elif run > 0: out.append(run); run = 0.0
	if run > 0: out.append(run)
	return out
