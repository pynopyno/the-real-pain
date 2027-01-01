extends SceneTree
## Lo stesso seme deve dare sempre la stessa mappa: gli ospiti la rifanno da soli. -- primo ultimo taglia
func prints_of(g) -> Dictionary:
	var o := {}
	for k in ["halls", "links", "ends", "rooms", "coves", "homes", "statues", "boulders", "caches", "marks", "piles", "pools", "borghi", "lakes", "rivers", "braziers", "altars", "shelters", "nests", "traps", "vaults", "_pa", "_ab", "_ra", "_sc", "_sr"]:
		if k in g: o[k] = hash(var_to_str(g.get(k)))
	var r := RandomNumberGenerator.new(); r.seed = 5; var s := PackedFloat32Array()
	for i in 4000: var p: Vector3 = g.halls[r.randi() % g.halls.size()].pos + Vector3(r.randf() - .5, r.randf() - .5, r.randf() - .5) * 60.0; s.append(g.sdf(p))
	o.sdf = hash(s); return o
func _init():
	var a = OS.get_cmdline_user_args(); var bad = 0
	for s in range(int(a[0]), int(a[1]) + 1):
		var A = prints_of(CaveGen.new(s, 1, float(a[2]))); var B = prints_of(CaveGen.new(s, 1, float(a[2]))); var d = A.keys().filter(func(k): return A[k] != B[k]); bad += int(not d.is_empty()); print("seme ", s, " campi ", A.size(), " diversi ", d)
	print("FALLITI ", bad); quit()
