extends "res://tests/meccaniche.gd"
## Scalata su un muro finto a mezz'aria: sporgenze da 25 cm a un metro, una finestra, scalini. Si sale dritti, senza entrare e senza fermarsi.
## godot --headless --fixed-fps 60 --path . -- --seed=1000 --script=res://tests/sporgenze.gd   (con finestra: --foto=1)
func rig(boxes, at):
	var G = g.gen; var P = {"boxes": [], "pos": at, "inv": Basis(), "mid": at + Vector3.UP * 8, "r": 9.0, "drop": 0.0, "nx": 1, "nz": 1, "up": {Vector2i(0, 0): 5}, "stair": 0, "wings": false, "spots": [], "doors": [], "rect": Rect2(-3, -1, 6, 2), "top": 16.0, "epoch": 0}
	var s = StaticBody3D.new(); var mt = StandardMaterial3D.new(); mt.albedo_color = Color(0.42, 0.36, 0.28)
	for b in boxes:
		P.boxes.append([b[0], b[1], 1.0, false]); var c = CollisionShape3D.new(); c.shape = BoxShape3D.new(); c.shape.size = b[1] - b[0]; c.position = (b[0] + b[1]) * 0.5; s.add_child(c)
		var m = MeshInstance3D.new(); m.mesh = BoxMesh.new(); m.mesh.size = b[1] - b[0]; m.position = c.position; m.material_override = mt; s.add_child(m)
	Homes._grid(P); G.homes.append(P); var i = G.homes.size() - 1; g.world.homes[i] = s; g.add_child(s); s.global_position = at; G._insert(G._hi, i, AABB(at - Vector3(4, 1, 2), Vector3(8, 18, 4)))
func _ready():
	await get_tree().process_frame; main._do_host(); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1000")), 0.5); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; g.hud._intro = 0; for x in [g.enemies, g.enemies.director, g.enemies.raiders, g.enemies.zombies, g.enemies.bosses]: x.set_physics_process(false)
	var G = g.gen; var H = G.halls[1]
	for h in G.halls.slice(1): if (h.r > H.r or H == G.halls[1]) and not h.lake and not G.statue_near(h.pos, 5.0) and not G.statue_near(G.drop(h.pos) + Vector3.UP * 2, 5.0): H = h
	var at = H.pos - Vector3.UP * minf(7, H.pos.y - H.floor - 1); print("  hall r ", H.r); var top = 13.0
	var W = [[Vector3(-3, 0, -0.5), Vector3(3, 4, 0)], [Vector3(-3, 4, -0.5), Vector3(-0.42, 4.9, 0)], [Vector3(0.42, 4, -0.5), Vector3(3, 4.9, 0)], [Vector3(-3, 4.9, -0.5), Vector3(3, 14, 0)],
		[Vector3(-3, 2.2, 0), Vector3(3, 2.45, 0.25)], [Vector3(-3, 7, 0), Vector3(3, 7.3, 0.55)], [Vector3(-3, 10, 0), Vector3(3, 10.25, 0.95)]]
	rig(W, at); if dev.a.has("foto"): var l = OmniLight3D.new(); l.omni_range = 30; l.light_energy = 1.6; g.add_child(l); l.global_position = at + Vector3(3, 9, 8)
	g.world.focus = at; p.frozen = true; p.global_position = at + Vector3(0, 2, 3); var t = 0
	while not g.world.area_loaded(at) and t < 2000: await get_tree().process_frame; t += 1
	for x in [0.0, 0.3, -0.45, 1.6]:
		p.velocity = Vector3.ZERO; p.mode = 0; p._lip = {}; p.global_position = at + Vector3(x, 0.05, 0.6); p.yaw = 0; p.pitch = 0; p.stamina = 100; p.bot = {"x": 1}; p.frozen = false; await tap("grab"); p.bot = {"fwd": true}
		var lips = 0; var was = false; var deep = 9.0; var drift = 0.0; var still = 0; var worst = 0; var y = 0.0; var hole = 0; var lost = 0; var f = 0; var cost = 0.0; var how = ""; var m0 = 1
		while f < 60 * 26 and p.global_position.y - at.y < top - 1.4:
			var s0 = p.stamina; await get_tree().physics_frame; f += 1; var on = not p._lip.is_empty(); cost += maxf(0, s0 - p.stamina); p.stamina = 100; p.hp = 100; p.shake = 0; p.fatigue = 0
			if p.mode != m0: how += " m%d@%.1f" % [p.mode, p.global_position.y - at.y]; m0 = p.mode
			if on and not was: how += " S%.1f" % (p.global_position.y - at.y); lips += 1; if dev.a.has("foto"): photo(x, lips)
			was = on; var q = p.global_position - at; deep = minf(deep, q.z); drift = maxf(drift, absf(q.x - x)); hole += int(p.in_hole)
			still = still + 1 if q.y < y + 0.002 else 0; y = maxf(y, q.y); worst = maxi(worst, still)
			if p.mode == 0:
				lost += 1
				if p.is_on_floor() or lost % 10 == 5: await tap("grab"); p.bot["fwd"] = true
				if q.y < y - 3: break
		print("    x %.2f: quota %.1f in %.1f s, sporgenze %d, davanti alla finestra %d fotogrammi, z min %.2f, deriva %.2f, fermo al massimo %.1f s, staccato %d, stamina %d %s" % [x, y, f / 60.0, lips, hole, deep, drift, worst / 60.0, lost, cost, how])
		ok("arriva in cima", y > top - 1.6); ok("supera le sporgenze staccandosi", lips >= 2, lips); ok("mai dentro la finestra", deep > 0.2, deep); ok("tira dritto", drift < 0.5, drift)
	# in discesa
	p.bot = {"x": 1}; p.velocity = Vector3.ZERO; p.mode = 0; p.global_position = at + Vector3(1.6, 11.2, 0.6); p.stamina = 100; await tap("grab"); p.bot = {"back": true}; var y1 = 99.0
	for f in 60 * 20:
		await get_tree().physics_frame; p.stamina = 100; if f % 60 == 0: print("      scende ", snappedf(p.global_position.y - at.y, 0.1), " modo ", p.mode, " z ", snappedf(p.global_position.z - at.z, 0.01), " sporgenza ", not p._lip.is_empty())
		if p.global_position.y - at.y < 1.0: break
		y1 = minf(y1, p.global_position.y - at.y) if p.mode == 1 else y1
	ok("scende oltre le sporgenze", y1 < 2.0, y1)
	print("FALLITI ", fails); get_tree().quit()
func photo(x, n):
	if x != 0.3 and x != 1.6: return
	p.torch_on = true; g.hud.visible = false; p.pitch = 0.35; while not p._lip.is_empty() and p._lip.t < 0.55: await get_tree().process_frame
	await dev.shot("sporgenza_%d_%d" % [int(x * 10), n])
