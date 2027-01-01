extends "res://tests/insenature.gd"
## Gli imbocchi delle insenature visti da fuori, in piedi e di tre quarti. Con finestra; finiscono in user://
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.start_expedition(int(dev.a.get("seed", "1000")), 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.torch_fuel = 999.0; p.torch_on = true; p._safe = 1e6
	for x in [g.enemies, g.enemies.zombies, g.enemies.raiders, g.enemies.director]: x.set_physics_process(false)
	var n := 0
	var L = range(g.gen.coves.size()); L.sort_custom(func(a, b): return g.gen.coves[a].gape[0][0] > g.gen.coves[b].gape[0][0] if dev.a.has("larghi") else a < b)
	print("  larghi %d su %d" % [L.filter(func(i): return not g.gen.coves[i].crack and g.gen.coves[i].gape[0][0] > 1.1).size(), L.filter(func(i): return not g.gen.coves[i].crack).size()])
	for i in L:
		var c = g.gen.coves[i]
		if c.crack or c.into[0] >= 0 or n >= int(dev.a.get("quante", "6")): continue
		var q = c.pts; var d = CaveGen._flat(q[1] - q[0]).normalized()
		p._lie = false; await put(g.gen.drop(q[0] - d * 2.4 + Vector3.UP * 0.8, 4.0) + Vector3.UP * 0.2); await w(0.4)
		var v = (q[0] + d * 0.5 + Vector3.UP * 0.5 - p.cam.global_position).normalized(); p.yaw = atan2(-v.x, -v.z); p.pitch = asin(clampf(v.y, -1, 1)); await w(0.4)
		p.hp = 100; g.hud._intro = 0.0; await dev.shot("%s_%d" % [dev.a.get("nome", "imb"), n]); n += 1
	get_tree().quit()
