extends "res://tests/meccaniche.gd"
## Quante rocce e crateri, e tre viste d'insieme illuminate (con finestra).
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.start_expedition(int(dev.a.get("seed","1001")), 0.3); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; var G = g.gen; g.enemies.zombies.set_physics_process(false); g.enemies.set_physics_process(false); g.enemies.raiders.set_physics_process(false); g.hud.visible = false
	var per = {}; for x in G.hides: per[x.hall] = per.get(x.hall, 0) + 1
	print("  nascondigli %d in %d hall su %d" % [G.hides.size(), per.size(), G.halls.size()])
	var ord = range(1, G.halls.size() - 1); ord.sort_custom(func(a, b): return per.get(a, 0) > per.get(b, 0))
	for i in 3:
		var H = G.halls[ord[mini(i * 3, ord.size() - 1)]]; var c = G.drop(H.pos, 80) + Vector3.UP * 2.0
		await put(c); p.frozen = true; p.global_position = c; p.torch_on = false; p.pitch = -0.12; p.yaw = i * 2.0
		for k in 5:
			var l = OmniLight3D.new(); l.omni_range = 60; l.light_energy = 4; l.shadow_enabled = k == 0; l.position = H.pos + Vector3(cos(k*1.26), 0.1, sin(k*1.26)) * H.r * (0.5 if k else 0.0); g.add_child(l)
		var far = 0.0
		for k in 24:
			var y = k * TAU / 24; var t = G.march(c + Vector3.UP, Vector3(-sin(y), 0, -cos(y)), 60); t = 60.0 if t < 0 else t
			if t > far: far = t; p.yaw = y
		await w(0.8); await dev.shot("rocce%d" % i)
	get_tree().quit()
