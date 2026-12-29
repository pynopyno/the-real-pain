extends "res://tests/meccaniche.gd"
## Tempi veri in una sparatoria, con finestra: medio e 1% peggiore.
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.start_expedition(1001); g = main.game; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
	while g.loading(): await get_tree().process_frame
	p = g.player; var R = g.enemies.raiders
	for q in [["bivacco", g.gen.start_pos], ["sparatoria", R.groups[0].men[0].pos], ["sparatoria2", R.groups[2].men[0].pos]]:
		await put(q[1] + Vector3.UP*0.4); await w(2); var ts = []; var last = Time.get_ticks_usec(); p.bot = {"x":1}
		while ts.size() < 1500:
			await get_tree().process_frame; p.hp = 100; p.yaw += 0.004; var n = Time.get_ticks_usec(); ts.append((n - last)/1000.0); last = n
		ts.sort(); print("  %s: medio %.2f ms, 1%% peggiore %.2f, massimo %.2f, ragni %d esploratori %d" % [q[0], ts.reduce(func(a,b): return a+b)/ts.size(), ts[int(ts.size()*0.99)], ts[-1], g.enemies._vis.size(), R.vis.size()])
	get_tree().quit()
