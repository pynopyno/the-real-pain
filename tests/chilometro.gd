extends "res://tests/passaggio.gd"
## Un tratto intero da un chilometro, in finestra (--async=1 --campo=1): scavo dal campo, fluidita' in cima, a meta' e in fondo, memoria, e lo scatto del cambio.
func giro_lento(nome, at):
	p.frozen = true; p.global_position = g.gen.drop(at, 30.0) + Vector3.UP * 0.3; await w(4.0); p.frozen = false; await w(1.0)
	var n = 0; var peggio = 0; var t = Time.get_ticks_usec(); var t0 = t
	while t - t0 < 4000000: p.yaw += 0.02; await get_tree().process_frame; var x = Time.get_ticks_usec(); peggio = maxi(peggio, x - t); t = x; n += 1
	print("  %s: %d fotogrammi/s, il piu' lungo %d ms, disegni %d, memoria %d MB, video %d MB" % [nome, n * 1000000 / (t - t0), peggio / 1000, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), OS.get_static_memory_usage() / 1048576, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576])
func _ready():
	await get_tree().process_frame; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	main._set_hero(Hero.create("Prova", "guerriero")); main.profile.cave_scale = 1; main._do_host()
	var t = Time.get_ticks_msec(); main._seed1 = int(dev.a.get("seed", "1000")); main._wanted = []; main._ahead = {}
	while main._dig: await get_tree().process_frame
	main._lobby(); await until(func(): return main._ahead.get("key", [0])[0] == main._seed1, 90.0); print("  scavo dal campo %.1f s" % ((Time.get_ticks_msec() - t) / 1000.0))
	t = Time.get_ticks_msec(); main._go(0.0); await until(func(): return main.game != null and not main.game.loading(), 90.0); print("  dal tasto alla grotta %.1f s" % ((Time.get_ticks_msec() - t) / 1000.0))
	g = main.game; p = g.player; Net.cloud = 3; calm(); ok("un chilometro", absf(g.gen.depth - 1000.0) < 1.0, g.gen.depth); ok("mercante al campo", not g.bottega.spots.is_empty())
	await giro_lento("in cima", g.gen.start_pos + Vector3.UP); await giro_lento("a meta'", g.gen.halls[g.gen.halls.size() / 2].pos); await giro_lento("in fondo", g.gen.fins[0] + Vector3.UP)
	await until(func(): return int(Net.players[1].map) == 2, 120.0); print("  seconda pronta dopo %.1f s" % ((Time.get_ticks_msec() - t) / 1000.0))
	var giu = g.gen.gates.filter(func(x): return not x.up); var G = giu[-1]; p.frozen = true; p.global_position = G.o + Vector3.UP * 0.2; await w(0.3); p.frozen = false
	var old = g; var k = Time.get_ticks_msec(); var hitch = 0
	while Net.level == 1 or main.game == old or main.game == null or main.game.loading(): await get_tree().process_frame; hitch = maxi(hitch, Time.get_ticks_msec() - k); k = Time.get_ticks_msec()
	print("  scatto del cambio %d ms" % hitch); g = main.game; p = g.player; calm(); ok("giu' dall'entrata giusta", Net.via == G.n); ok("intorno ai mille metri", absi(g.depth_now() - 1000) < 110, g.depth_now())
	await w(2.0); await snap("km_stanza"); await giro_lento("nella seconda, al campo", g.gen.start_pos + Vector3.UP); await snap("km_campo"); ok("tutte le entrate col mercante", g.bottega.spots.size() >= g.gen.tops.size(), [g.bottega.spots.size(), g.gen.tops.size()])
	print("FALLITI ", fails); get_tree().quit()
