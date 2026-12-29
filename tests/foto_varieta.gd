extends "res://tests/meccaniche.gd"
## Con finestra: catalogo dei modelli, cumuli, piante, fiori, pozza, funghi della traccia, fendente e contraccolpo.
func still(): for n in [g.enemies, g.enemies.zombies, g.enemies.raiders, g.enemies.director, g.enemies.critters]: n.set_physics_process(false)
func look(at, d = 2.4):
	for k in 10:
		var q = g.gen.drop(at + Vector3(cos(k * 0.7), 0.5, sin(k * 0.7)) * d, 5)
		if absf(q.y - at.y) < 1.0 and g.gen.sdf(q + Vector3.UP * 1.2) < -0.6 and g.gen.sdf((q + at) * 0.5 + Vector3.UP * 0.9) < -0.3: await put(q + Vector3.UP * 0.15); break
	await aim(at + Vector3.UP * 0.15); await w(0.6)
func _ready():
	await get_tree().process_frame; main._do_host(); await w(0.4); await dev.shot("v_campo"); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1001")), 0.3); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; still(); g.hud._intro = 0; p.torch_on = true; await w(1)
	if dev.a.has("solo"): await colpo(); get_tree().quit(); return
	# catalogo su un tavolo nero
	var t = Node3D.new(); add_child(t); t.global_position = Vector3(0, 500, 0); var c = Camera3D.new(); t.add_child(c); c.position = Vector3(0, 4.6, 4.4); c.rotation.x = -0.85; c.fov = 50; var sun = DirectionalLight3D.new(); sun.rotation = Vector3(-0.9, 0.5, 0); sun.light_energy = 1.6; t.add_child(sun); var i = 0
	for k in Junk.PD:
		var a = []; a.resize(Mesh.ARRAY_MAX); a[0] = Junk.PD[k][0]; a[1] = Junk.PD[k][1]; a[3] = Junk.PD[k][2][0]; var m = ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); var n = MeshInstance3D.new(); n.mesh = m; n.material_override = g.world.prop_mat; t.add_child(n); n.position = Vector3((i % 9) * 0.72 - 2.9, 0, (i / 9) * 0.85 - 1.9); n.rotation.y = 0.5; i += 1
	g.hud.visible = false; c.current = true; await w(0.2); await dev.shot("v_catalogo"); p.cam.current = true; t.queue_free(); g.hud.visible = true
	var G = g.gen; var W = g.world
	await look(G.piles[0], 2.6); await dev.shot("v_mucchio")
	if not G.pools.is_empty(): await look(G.pools[0], 2.6); await dev.shot("v_pozza")
	var done = {}
	for H in G.halls + G.rooms:
		if done.size() >= 5: break
		await put(G.drop(H.pos, 60) + Vector3.UP * 0.2)
		if not done.has("hall"): p.pitch = -0.25; await w(0.4); await dev.shot("v_sala"); done.hall = 1
		for k in W.digs:
			for D in W.digs[k]:
				if D.kind in ["bush", "grass"] and not done.has(D.kind) and G.sdf(D.pos + Vector3.UP) < -0.8: done[D.kind] = 1; await look(D.pos, 2.2); await dev.shot("v_" + D.kind)
				if done.has("grass") and done.has("bush"): break
		if not done.has("fiori"):
			for x in W.find_children("*", "MeshInstance3D", true, false):
				if x.mesh == CaveWorld._bugs and not done.has("fiori"): done.fiori = 1; await look(x.global_position, 2.8); await dev.shot("v_fiori"); p.torch_on = false; await w(0.2); await dev.shot("v_fiori_buio"); p.torch_on = true
	get_tree().quit()
func colpo():
	var G = g.gen
	# il sentiero coi funghi
	for l in G.links:
		if not l.safe or l.pts.size() < 4: continue
		await put(G.drop(l.pts[1], 20) + Vector3.UP * 0.2); await aim(l.pts[2]); await w(0.5); await dev.shot("v_sentiero"); p.torch_on = false; await w(0.2); await dev.shot("v_sentiero_buio"); p.torch_on = true; break
	# il colpo
	await put(G.start_pos + Vector3.UP * 0.3); var f = -p.cam.global_basis.z; f.y = 0; f = f.normalized(); var q = G.drop(p.global_position + f * 1.7 + Vector3.UP)
	var E = g.enemies; E.zombies.see(PackedFloat32Array([30000, q.x, q.y, q.z, atan2(f.x, f.z) , 0.0, 0.0, 70.0]))
	var keep = func(): for id in E.zombies._seen: E.zombies._seen[id] = 0.0
	for k in 40: keep.call(); await get_tree().process_frame
	await aim(q + Vector3.UP * 1.2); p.bot["tap_use"] = true
	for k in 16:
		keep.call(); await get_tree().process_frame
		if k in [3, 5, 7, 9, 12]: await dev.shot("v_colpo%d" % k)
