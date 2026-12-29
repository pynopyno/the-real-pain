extends "res://tests/meccaniche.gd"
## Con finestra: il corpo di un compagno da vicino e il segno da lontano. --dove=cartella
func _ready():
	await get_tree().process_frame; main._do_host(); Net.start_expedition(1001, 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; g.enemies.zombies.set_physics_process(false); g.enemies.set_physics_process(false); g.enemies.director.set_physics_process(false); g.enemies.raiders.set_physics_process(false); await w(7)
	Net.players[77] = Net._new_player("Compagno", Color(0.1, 0.42, 0.45), 2); Net.players[77].status = "dead"
	var a = p.global_position; var f = -p.cam.global_basis.z; f.y = 0; var at = g.gen.drop(a + f.normalized() * 2.0 + Vector3.UP)
	Net._add(900, "body", {"pos": at, "color": Color(0.1, 0.42, 0.45), "look": 2, "name": "Compagno", "by": 77, "yaw": 0.0, "from": at}); await aim(at + Vector3.UP * 0.3); p.bot = {"interact": true}; await w(2.5)
	get_viewport().get_texture().get_image().save_png(dev.a.dove + "/ri_vicino.png"); p.bot = {"back": true}; await w(1.6); p.bot = {"x": 1}; await w(0.5); await aim(at + Vector3.UP)
	await w(0.3); get_viewport().get_texture().get_image().save_png(dev.a.dove + "/ri_lontano.png"); 
	# spazzatura: prima, dopo un colpo, dopo tre; poi un esploratore che cade
	var D = null
	for k in g.world.digs:
		for x in g.world.digs[k]: if x.v.size() > 8 and (D == null or x.pos.distance_to(a) < D.pos.distance_to(a)): D = x
	await put(D.pos + (a - D.pos).normalized() * 1.4 * Vector3(1, 0, 1) + Vector3.UP * 0.4); await aim(D.pos); await w(0.4); get_viewport().get_texture().get_image().save_png(dev.a.dove + "/sc_0.png")
	await tap("melee"); await w(0.7); get_viewport().get_texture().get_image().save_png(dev.a.dove + "/sc_1.png")
	for i in 2: await tap("melee"); await w(0.8)
	get_viewport().get_texture().get_image().save_png(dev.a.dove + "/sc_3.png")
	await put(a); await aim(at + Vector3.UP); at = g.gen.drop(at + p.cam.global_basis.x * 1.5 + Vector3.UP); Net._remove(900, "old"); Net.send_effect("corpse", [at, Raiders.COAT, 3, 0.5])
	await w(0.35); get_viewport().get_texture().get_image().save_png(dev.a.dove + "/ca_0.png"); await w(1.5); get_viewport().get_texture().get_image().save_png(dev.a.dove + "/ca_1.png"); get_tree().quit()
