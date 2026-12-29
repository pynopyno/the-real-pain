extends "res://tests/meccaniche.gd"
## Compagni e nemici nella grotta, al buio, e quanto costano sette corpi (con finestra). Finiscono in user://
func media(n):
	var a = []; for i in n: await get_tree().process_frame; a.append(get_process_delta_time() * 1000.0)
	a.sort(); return "media %.2f ms, 1%% peggiore %.2f" % [a.reduce(func(x, y): return x + y) / a.size(), a[int(a.size() * 0.99)]]
func _ready():
	await get_tree().process_frame; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
	main._do_host(); Net.start_expedition(int(dev.a.get("seed","1001"))); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; g.hud._intro = 0.0; g.enemies.zombies.set_physics_process(false); g.enemies.set_physics_process(false)
	var H = g.gen.halls[0]; await put(H.pos + Vector3.UP); await w(1.0); p.frozen = true; p.torch_on = true; p.pitch = -0.05
	# verso libero e in piano
	var o = p.global_position; var best = -1.0
	for i in 32:
		var d = Vector3(cos(i*TAU/32), 0, sin(i*TAU/32)); var far = g.gen.march(o + Vector3.UP*1.2, d, 12); if far < 0: far = 12.0
		var gy = g.gen.drop(o + d*5.0 + Vector3.UP*1.5, 6.0).y; var sc = far - absf(gy - o.y)*4.0
		if sc > best: best = sc; p.yaw = atan2(-d.x, -d.z)
	var f = Vector3(-sin(p.yaw), 0, -cos(p.yaw)); var r = Vector3(cos(p.yaw), 0, -sin(p.yaw)); await w(0.5); print("senza corpi: ", await media(400))
	var all = []
	for i in 7:
		var a = Avatar.new(); var q = g.gen.drop(o + f*(3.2 + 1.3*(i%3)) + r*(i-3)*0.75 + Vector3.UP*1.5, 6.0)
		var s = [q, p.yaw + PI + (i-3)*0.35, 0.0, 20 if i == 5 else 0, i % 3 == 1, ["","pistol","shotgun"][i%3], 100.0, 0, PackedVector3Array(), 0.0, Vector3.BACK]
		if i == 4: a.ext = s
		g.add_child(a); a.setup(900 + i, main.COLORS[i % 6], "Compagno %d" % i if i != 4 else "", [7,6,8,9,12,10,4][i]); a.ext = s; a.apply(s); all.append(a)
	await w(0.8); print("con sette corpi: ", await media(400)); await dev.shot("comp_0")
	var l = OmniLight3D.new(); l.omni_range = 14; l.light_energy = 1.2; l.position = o + Vector3.UP*2.6 + f*1.5; g.add_child(l); await w(0.3); await dev.shot("comp_1"); l.queue_free()
	for a in all: a.ext[3] = 0; a.ext[4] = true
	p.torch_on = false; await w(0.4); await dev.shot("comp_2"); get_tree().quit()
