extends "res://tests/meccaniche.gd"
## Con finestra: zombie da vicino, funghi rossi, tubo in mano, equipaggiamento al campo. --dove=cartella
func snap(n): await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(dev.a.dove + "/" + n + ".png")
func _ready():
	await get_tree().process_frame; main._do_host(); await w(0.5); await snap("zo_campo"); Net.start_expedition(int(dev.a.get("seed", "1001")), 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; var E = g.enemies; E.set_physics_process(false); E.director.set_physics_process(false); E.raiders.set_physics_process(false); E.zombies.set_physics_process(false); await w(7)
	var f = -p.cam.global_basis.z; f.y = 0; f = f.normalized(); var r = f.cross(Vector3.UP); var S = [E.raiders.ground(g.gen.drop(p.global_position + f * 2.3 + Vector3.UP) + Vector3.UP * 0.3)]
	for i in 5:
		var q = g.gen.drop(p.global_position + f * (2.4 + (i % 2) * 0.8) + r * (i - 2) * 0.85 + Vector3.UP * 1.2, 5)
		E.zombies.see(PackedFloat32Array([30000 + i * 7, q.x, q.y, q.z, atan2(q.x - p.global_position.x, q.z - p.global_position.z), 0.0, 0.0, 70.0]))
	for k in 60: for id in E.zombies._seen: E.zombies._seen[id] = 0.0
	for k in 50: await get_tree().process_frame; for id in E.zombies._seen: E.zombies._seen[id] = 0.0
	p.torch_on = true; p.pitch = -0.1; for k in 20: await get_tree().process_frame; for id in E.zombies._seen: E.zombies._seen[id] = 0.0
	await snap("zo_vicino"); p.torch_on = false
	for id in E.zombies.vis: E.zombies.vis[id].ext[5] = "lunge"
	for k in 25: await get_tree().process_frame; for id in E.zombies._seen: E.zombies._seen[id] = 0.0
	await snap("zo_buio"); await w(1.5)
	# funghi rossi: dove il bioma e' il quarto
	for H in g.gen.rooms + g.gen.halls:
		if g.gen.biome_at(H.pos.y) == 3:
			await put(g.gen.drop(H.pos, 60) + Vector3.UP * 0.2); p.torch_on = true; p.pitch = -0.35; await w(1.0); await snap("zo_funghi"); break
	get_tree().quit()
