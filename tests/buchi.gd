extends SceneTree
## Buchi e nicchie: quanti sono, se si passa davvero, quanta strada fanno risparmiare.
## godot --headless --path . -s res://tests/buchi.gd -- 1000 1007 0.2
func _init():
	var a = OS.get_cmdline_user_args(); var size = float(a[2]) if a.size() > 2 else 1.0
	for s in range(int(a[0]), int(a[1]) + 1):
		var t = Time.get_ticks_msec(); var g = load("res://scripts/cave_gen.gd").new(s, 1, size); t = Time.get_ticks_msec() - t
		var n = 0; var shut = []; var deep = 0.0; var drops = 0; var onpath = 0; var falls = 0
		for l in g.links:
			if l.kind != "buco": continue
			n += 1; drops += l.drops
			for i in l.drops:
				var A = l.pts[i*2]; var B = l.pts[i*2+1]; deep += A.y - B.y
				for j in int(A.distance_to(B)/0.5): if g.sdf(A.lerp(B, j*0.5/A.distance_to(B))) > -0.8: shut.append(["pozzo", A.lerp(B, j*0.5/A.distance_to(B))]); break
				var r = 99.0; for q in range(1, g.path.size()): r = minf(r, Geometry3D.get_closest_point_to_segment(A, g.path[q-1], g.path[q]).distance_to(A))
				if r < 18: onpath += 1
				if r < 3.5: falls += 1
			for i in range(l.drops*2+1, l.pts.size()):
				var A = l.pts[i-1]; var B = l.pts[i]
				for j in int(A.distance_to(B)/0.5):
					var p = A.lerp(B, j*0.5/A.distance_to(B)); var best = 9.0
					for y in [0.0, 0.7, 1.4, -0.6]: best = minf(best, g.sdf(p + Vector3.UP*y))
					if best > -0.45: shut.append(["uscita", p]); break
		var bad = 0; var rich = 0
		for q in g.niches:
			var lost = g.sdf(q.lip + Vector3.UP*0.3) > -0.4; bad += int(lost)
		for c in g.caches: rich += int(c.has("rich"))
		var kinds = {}; for l in g.links: kinds[l.kind] = kinds.get(l.kind, 0) + 1
		print("seed %d | buchi %d (salti %d, media %.0f m), chiusi %d, lungo la via sicura %d, sulla via %d | nicchie %d, imbocco chiuso %d, tesori %d | casse %d, sale %d, pozzi %d camini %d | via %d m | %d ms" % [s, n, drops, deep/max(1,drops), shut.size(), onpath, falls, g.niches.size(), bad, rich, g.caches.size(), g.rooms.size(), kinds.get("pozzo",0), kinds.get("camino",0), g.length_of(g.path), t])
		for q in shut.slice(0, 4): print("   CHIUSO ", q)
	quit()
