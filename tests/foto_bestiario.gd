extends "res://tests/meccaniche.gd"
## Le nove specie in grotta, una foto ciascuna: be_*. E la presa di Monster.
func pic(n): await get_tree().process_frame; await get_tree().process_frame; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("user://be_%s.png" % n)
func _ready():
	await get_tree().process_frame; main.hero = Hero.new({}); main._do_host(); await w(0.2); Net.cloud = 3; Net.start_expedition(1001, 0.3); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; p._safe = 1e6; var E = g.enemies; var G = g.gen; await w(1.0); g.hud._intro = 0.0
	for n in [E, E.director, E.zombies, E.raiders]: n.set_physics_process(false)
	E.nests.clear(); E.sims.clear(); E.zones.clear(); E.critters.all.clear(); var B = Bottega.find(G)[1]; await put(B.pos + Vector3(sin(B.yaw), 0, cos(B.yaw)) * -4.0 + Vector3.UP * 0.3); await w(1.5); p.torch_on = true; var f = Vector3(-sin(p.yaw), 0, -cos(p.yaw)); p.pitch = -0.12
	for i in 16:
		var d = Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 16); if G.march(p.cam.global_position, d, 30.0) < 0.0 or G.march(p.cam.global_position, d, 30.0) > G.march(p.cam.global_position, f, 30.0): f = d
	p.yaw = atan2(-f.x, -f.z)
	for k in 9:
		var at = G.drop(p.global_position + f * 3.2 + Vector3.UP * 1.5) + Vector3.UP * (E.Fauna.HEIGHT[k] if k > 0 else 0.4) + (Vector3.UP * 0.9 if k == 4 else Vector3.ZERO)
		var a = PackedFloat32Array([900 + k, at.x, at.y, at.z, 0, 1, 0, 100 + 1000 * k + (10000 if k == 7 else 0)])
		E._on_foes(a); E.set_physics_process(true); for i in 40: E._on_foes(a); await get_tree().physics_frame
		await pic(str(k)); E.set_physics_process(false); E._vis[900 + k].n.queue_free(); E._vis.erase(900 + k)
	p.hug_time = 5.5; await pic("presa"); print("fatte"); get_tree().quit()
