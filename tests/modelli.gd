extends "res://tests/magia.gd"
## Ogni oggetto ha il suo modello: base a terra, misure sensate, facce rivolte in fuori. --foto=1 li mostra tutti (ma_mo_N).
func _ready():
	await get_tree().process_frame; var all = Bal.ITEMS.keys() + Bal.THINGS.keys() + range(Bal.LOOT.size()).map(func(i): return "L%d" % i); all.erase("water")
	var t0 = Time.get_ticks_msec(); var no = []; var bad = []; var inside = []; var same = {}; var boxes = []
	for k in all:
		if not ItemModel.known(k): no.append(k); continue
		var m = ItemModel.mesh(k); var b = m.get_aabb(); var big = maxf(b.size.x, maxf(b.size.y, b.size.z))
		if absf(b.position.y) > 0.002 or big < 0.07 or big > 2.0 or absf(b.get_center().x) > 0.002: bad.append([k, b])
		var tri = 0; var vol = 0.0
		for s in m.get_surface_count():
			var v = m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]; tri += v.size() / 3
			for i in range(0, v.size(), 3): vol -= v[i].dot(v[i + 1].cross(v[i + 2])) / 6.0
		if vol < 1e-6 and k != "machete": inside.append([k, vol])
		if tri <= 24: boxes.append([k, tri])
		if not k.begins_with("s_"): same[[tri, b.size]] = same.get([tri, b.size], []) + [k]
	ok("tutti hanno un modello", no.is_empty(), no); ok("appoggiati e di misura giusta", bad.is_empty(), bad); ok("facce rivolte in fuori", inside.is_empty(), inside); ok("nessuno e' una scatola", boxes.is_empty(), boxes)
	var tw = same.values().filter(func(x): return x.size() > 1 and not x[0].begins_with("r_")); ok("nessun doppione", tw.is_empty(), tw); print("  %d modelli in %d ms" % [all.size(), Time.get_ticks_msec() - t0])
	var pl = ItemModel.pile({"metal": 5, "cloth": 2, "pistol": 1, "bullets": 12}, 4); ok("mucchio: ognuno al suo posto", pl.get_child_count() == 7, pl.get_child_count()); pl.free()
	if dev.a.has("foto"):
		var W = Node3D.new(); add_child(W); var E = WorldEnvironment.new(); E.environment = Environment.new(); E.environment.background_mode = Environment.BG_COLOR; E.environment.background_color = Color(0.10, 0.11, 0.11); E.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; E.environment.ambient_light_color = Color(0.6, 0.62, 0.6); E.environment.ambient_light_energy = 0.55; W.add_child(E)
		var L = DirectionalLight3D.new(); L.rotation = Vector3(-0.9, 0.6, 0); L.light_energy = 1.3; W.add_child(L); var C = Camera3D.new(); W.add_child(C); C.projection = Camera3D.PROJECTION_ORTHOGONAL; C.size = 4.2; C.look_at_from_position(Vector3(0, 6, 4.2), Vector3.ZERO); C.make_current(); main.ui.visible = false
		for pg in ceili(all.size() / 28.0):
			var R = Node3D.new(); W.add_child(R)
			for i in 28:
				if pg * 28 + i >= all.size(): break
				var k = all[pg * 28 + i]; var n = ItemModel.make(k); var z = n.mesh.get_aabb().size; n.scale = Vector3.ONE * minf(0.72 / maxf(z.x, maxf(z.y, z.z)), 3.6); n.position = Vector3((i % 7 - 3) * 1.03, 0, (i / 7 - 1.5) * 1.18); n.rotation.y = 0.4; R.add_child(n)
				var T = Label3D.new(); T.text = k; T.font_size = 22; T.pixel_size = 0.005; T.billboard = BaseMaterial3D.BILLBOARD_ENABLED; T.position = n.position + Vector3(0, 0, 0.55); T.no_depth_test = true; R.add_child(T)
			await w(0.4); await pic("mo_%d" % pg); R.queue_free()
	print("FALLITI ", fails); get_tree().quit()
