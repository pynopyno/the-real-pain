extends "res://tests/insenature.gd"
## Foto (con finestra): pozzo nel pavimento, sala vista dalla volta, imbocco alto, rifugio; e i fotogrammi al secondo.
func shot(n, at, to, l = 60.0):
	var c = Camera3D.new(); g.add_child(c); c.global_position = at; if (to - at).normalized().abs().y > 0.98: to += Vector3(0.5, 0, 0)
	c.look_at(to); c.current = true; c.far = 400; var o = OmniLight3D.new(); o.omni_range = l; o.light_energy = 2.2; c.add_child(o); p.global_position = g.gen.drop(at, 60.0) + Vector3.UP * 0.4; await w(4.0)
	var t = Time.get_ticks_usec(); for i in 60: await get_tree().process_frame
	print("FPS ", n, " ", roundi(60e6 / (Time.get_ticks_usec() - t))); get_viewport().get_texture().get_image().save_png("user://abissi_%s.png" % n); c.queue_free()
func _ready():
	await get_tree().process_frame; dev.a["async"] = "1"; main._do_host(); await w(0.5); main._cave_ui(); await w(0.5); get_viewport().get_texture().get_image().save_png("user://abissi_menu.png")
	Net.cloud = 3; Net.start_expedition(1006, 0.35); while main.game == null: await get_tree().process_frame
	g = main.game; while g.loading(): await get_tree().process_frame
	p = g.player; p._safe = 1e6; p.bot = {"x": 1}; g.hud.visible = false; var G = g.gen; Engine.max_fps = 0; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); var done = {}
	for l in G.links:
		if l.get("inlet", "") == "pavimento" and not done.has("pozzo"): done.pozzo = 1; await shot("pozzo", l.pts[0] + Vector3(7, 5, 0), l.pts[0])
		if l.get("outlet", "") == "volta" and not done.has("volta"): done.volta = 1; await shot("volta", l.pts[-2] + Vector3.UP * 0.5, l.pts[-1] + Vector3(3, -20, 0), 90.0)
		if l.get("outlet", "") == "parete" and not done.has("parete"): done.parete = 1; var H = G.halls[l.b]; await shot("parete", H.pos, l.pts[-1], 80.0)
	if G.shelters.size() > 0: var e = G.ends.filter(func(x): return x.kind == "riparo")[0]; await shot("rifugio", e.pts[-2], e.pos, 25.0)
	get_tree().quit()
