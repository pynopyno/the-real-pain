extends SceneTree
## Fin dove si scende camminando soltanto, senza parete ne' paletti: passi su di 1,2 m e giu' di 4 (oltre ci si fa male).
## Deve restare lontano dalla botola. godot --headless --path . -s res://tests/a_piedi.gd -- 1000 1003 0.2
func _init():
	var a = OS.get_cmdline_user_args(); var bad = 0; var C = 0.8
	for s in range(int(a[0]), int(a[1]) + 1):
		var g = load("res://scripts/cave_gen.gd").new(s, 1, float(a[2]))
		var f0 = g.drop(g.start_pos + Vector3.UP, 6.0); var st = [f0]; var seen = {}; var low = f0; var n = 0; var out = false
		while st.size() > 0 and n < 60000:
			var p = st.pop_back(); n += 1
			if p.y < low.y: low = p
			if p.distance_to(g.exit_pos) < 4.0: out = true; break
			for o in [Vector3(C,0,0), Vector3(-C,0,0), Vector3(0,0,C), Vector3(0,0,-C)]:
				var q = p + o + Vector3.UP * 1.3
				if g.sdf(q) > -0.3: continue
				var f = g.drop(q, 5.3)
				if q.y - f.y > 5.2 or g.sdf(f + Vector3.UP * 1.1) > -0.25: continue
				var k = Vector3i((f / Vector3(C, 1.5, C)).round())
				if seen.has(k): continue
				seen[k] = 1; st.append(f)
		var dr = 0; var steep = 0.0; var tot = g.length_of(g.path)
		for i in range(1, g.path.size()):
			var v = g.path[i-1].y - g.path[i].y
			if absf(v) > 5.0 and absf(v) > g.path[i].distance_to(g.path[i-1]) * 0.8: steep += absf(v); dr += 1
		var fail = out or -low.y > g.depth * 0.5; bad += int(fail)
		print("seed %d: a piedi fino a %d m su %d%s%s | via principale %d m, di cui %d in verticale, %d fra salti e pareti" % [s, low.y, -g.depth, " BOTOLA A PIEDI" if out else "", " (limite)" if n >= 60000 else "", tot, steep, dr])
	print("FALLITI ", bad); quit()
