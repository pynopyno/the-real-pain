extends "res://tests/meccaniche.gd"
## Con finestra: un ciuffo di funghi rossi da vicino. --dove=cartella
func _ready():
	await get_tree().process_frame; main._do_host(); Net.start_expedition(1004, 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; var E = g.enemies; E.set_physics_process(false); E.director.set_physics_process(false); E.raiders.set_physics_process(false); E.zombies.set_physics_process(false); g.hud._intro = 0
	for H in g.gen.rooms + g.gen.halls:
		if g.gen.biome_at(H.pos.y) != 3: continue
		await put(g.gen.drop(H.pos, 60) + Vector3.UP * 0.2); await w(1.0); var best = null
		for l in g.world.find_children("*", "OmniLight3D", true, false):
			if l.light_color.r > 0.7 and l.light_color.g < 0.2 and (best == null or l.global_position.distance_to(p.chest()) < best.distance_to(p.chest())): best = l.global_position
		if best == null: continue
		for k in 8:
			var q = g.gen.drop(best + Vector3(cos(k * 0.8), 0.3, sin(k * 0.8)) * 2.5, 6)
			if g.gen.sdf(q + Vector3.UP) < -0.6: await put(q + Vector3.UP * 0.1); break
		await aim(best - Vector3.UP * 0.4); p.torch_on = true; await w(0.6); print("fungo a ", best.distance_to(p.chest()))
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(dev.a.dove + "/funghi.png"); break
	get_tree().quit()
