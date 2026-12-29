extends "res://tests/meccaniche.gd"
## Le statue sono solide, si scalano, e dai nemici si vedono come roccia.
func _ready():
	await get_tree().process_frame; main._do_host(); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1001")), 0.35); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; for n in [g.enemies, g.enemies.zombies, g.enemies.raiders, g.enemies.director, g.enemies.critters]: n.set_physics_process(false)
	var G = g.gen; var st = G.statues.duplicate(); st.sort_custom(func(a, b): return a.h > b.h); var n = 0; var far = []; var up = []
	for x in st:
		if x.kind in Statues.PLAIN or n >= 5: continue
		var q = Vector3.INF; var dir = Vector3.ZERO
		for k in 12:
			dir = Vector3(cos(k * TAU / 12), 0, sin(k * TAU / 12)); var c = G.drop(x.pos + dir * (x.r + 1.5) + Vector3.UP * 1.5, 5)
			if absf(c.y - x.pos.y) < 0.9 and G.sdf(c + Vector3.UP) < -0.7 and G.march(c + Vector3.UP * 1.2, -dir, x.r + 1.0) > 0.0: q = c; break
		if q == Vector3.INF: continue
		n += 1; await put(q + Vector3.UP * 0.2); await aim(x.pos + Vector3.UP * minf(1.3, x.h * 0.4)); await w(0.4)
		var hit = p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p.chest(), Vector3(x.pos.x, p.chest().y, x.pos.z), 1)); var body = g.world.statues.get(G.statues.find(x)); ok("statua %s %.1f: corpo solido" % [x.kind, x.h], body != null and not hit.is_empty() and hit.collider == body)
		p.bot = {"fwd": true}; await w(2.0); p.bot = {"x": 1}; far.append(Vector2(p.global_position.x - x.pos.x, p.global_position.z - x.pos.z).length()); ok("  non si attraversa", far[-1] > 0.25, far[-1])
		if x.h > 3.0:
			var y0 = p.global_position.y; p.stamina = 100; await tap("grab"); await w(0.3); var m = p.mode; p.bot = {"fwd": true}; await w(1.5); p.bot = {"x": 1}; up.append([m, p.global_position.y - y0])
	print("  scalate ", up); ok("ci si arrampica", up.any(func(u): return u[1] > 0.8), up); ok("ne ho provate", n >= 3, n)
	print("FALLITI ", fails); get_tree().quit()
