extends SceneTree
## Passaggi a piedi ostruiti: ogni metro di ogni via a piedi deve avere un varco. Dice se la colpa e' di un solido (colonna, lastra, masso).
## godot --headless --path . -s res://tests/passaggi.gd -- 1000 1004 0.35
func _init():
	var a = OS.get_cmdline_user_args(); var s0 = int(a[0]); var s1 = int(a[1]) if a.size() > 1 else s0; var bad = 0
	for s in range(s0, s1 + 1): bad += check(s, float(a[2]) if a.size() > 2 else 0.2)
	print("FALLITI ", bad); quit()
func check(s, size):
	var t0 = Time.get_ticks_msec(); var g = load("res://scripts/cave_gen.gd").new(s, 1, size); t0 = Time.get_ticks_msec() - t0
	var none = PackedInt32Array(); var st = 0; var by = {}; var shut = {}; var rock = 0; var nar = {}; var ex = []
	for l in g.links:
		var P = l.pts
		for i in range(1, P.size()):
			var v = P[i] - P[i-1]; var h = Vector2(v.x, v.z).length()
			if h < 1.0 or absf(v.y) > h * 1.0: continue
			var sd = Vector3(-v.z, 0, v.x).normalized()
			for k in int(v.length()):
				var c = P[i-1] + v * (k / v.length()); var base = g.prims_of(CaveGen.cell(c))
				# pavimento senza solidi
				if g.sdf_with(c, base, none) > -0.5: continue
				var f = c
				for q in 60:
					if g.sdf_with(f, g.prims_of(CaveGen.cell(f)), none) > -0.05: break
					f.y -= 0.2
				st += 1; var free = 0; var was = 0
				for o in [-1.2, -0.6, 0.0, 0.6, 1.2]:
					var w = true; var n = true
					for y in [0.55, 1.1, 1.6]:
						var p = f + sd*o + Vector3.UP*y; var ce = CaveGen.cell(p)
						if g.sdf_with(p, g.prims_of(ce), none) > -0.32: w = false
						if g.sdf(p) > -0.32: n = false
					was += int(w); free += int(n)
				if was > free: by[l.kind] = by.get(l.kind, 0) + 1
				if was > 0 and free == 0: shut[l.kind] = shut.get(l.kind, 0) + 1; if ex.size() < 3: ex.append(f.round())
				if was == 0: rock += 1; nar[l.kind] = nar.get(l.kind, 0) + 1
	var tot = 0; for k in shut: tot += shut[k]
	print("seed %d: %d m di vie a piedi, ristretti da solidi %s, chiusi da solidi %s %s, stretti di loro %s, generata in %d ms" % [s, st, by, shut, ex, nar, t0]); return tot
