extends "res://tests/passaggio.gd"
## Mappa nel gioco (M): si prepara senza fermare il gioco, mostra chi gioca e i rifugi dove sono, si chiude. --foto=1 in finestra; --taglia= (0.667 = vera).
func _ready():
	await get_tree().process_frame; main._do_host(); Net.start_expedition(int(dev.a.get("seed", "1000")), float(dev.a.get("taglia", "0.3")))
	while main.game == null: await get_tree().process_frame
	g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; calm(); await w(2); var M = g.hud.map
	ok("tasto M", InputMap.has_action("map")); M.toggle(); ok("aperta, comandi fermi", M.visible and not g.input_ok())
	var t = Time.get_ticks_usec(); var peggio = 0.0; var u = t
	while not M.ready_() and Time.get_ticks_usec() - t < 20000000:
		await get_tree().process_frame; var x = Time.get_ticks_usec(); peggio = maxf(peggio, (x - u) / 1000.0); u = x
	ok("pronta", M.ready_(), "%.0f ms, fotogramma peggiore %.1f ms" % [(Time.get_ticks_usec() - t) / 1000.0, peggio]); await w(0.3)
	for v in 2:
		var R = M._pane(v).grow(12); var T = M._place(v)
		ok("tutto dentro la vista %d" % v, R.has_point(T * MappaUi.flat(p.global_position, v, M._ax, M._ay)) and Array(g.gen.fins).all(func(f): return R.has_point(T * MappaUi.flat(f, v, M._ax, M._ay))))
	ok("rifugi piu' in basso", Array(g.gen.fins).all(func(f): return (M._place(0) * MappaUi.flat(f, 0, M._ax, M._ay)).y > (M._place(0) * MappaUi.flat(p.global_position, 0, M._ax, M._ay)).y))
	if dev.a.has("foto"):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
		await w(0.5); var n = Engine.get_frames_drawn(); t = Time.get_ticks_usec(); await w(1.5); print("  con la mappa aperta %.2f ms a fotogramma" % ((Time.get_ticks_usec() - t) / 1000.0 / (Engine.get_frames_drawn() - n)))
		await snap("m_intera"); p.frozen = true; p.global_position = g.gen.path[g.gen.path.size() / 2] + Vector3.UP; await w(3); M._zoom = 3.0; await w(0.4); await snap("m_zoom")
	M._zoom = 3.0; await w(0.2); ok("ingrandita resta su chi gioca", (M._place(0) * MappaUi.flat(p.global_position, 0, M._ax, M._ay)).distance_to(M._pane(0).get_center()) < 3.0)
	M.close(); ok("chiusa", not M.visible and not g.menu_open)
	print("FALLITI ", fails); get_tree().quit()
