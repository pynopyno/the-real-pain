extends "res://tests/foto_varieta.gd"
## Con finestra: case, rientranze e facciate, da fuori e da dentro. --luce=1 aggiunge una luce d'insieme.
func lamp(at, e = 3.0):
	var l = OmniLight3D.new(); l.omni_range = 40; l.light_energy = e; g.add_child(l); l.global_position = at; return l
func _ready():
	await get_tree().process_frame; main._do_host(); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1001")), float(dev.a.get("size", "0.35"))); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; still(); g.enemies.zombies.set_physics_process(true); g.hud._intro = 0; p.torch_on = true; await w(0.5); var G = g.gen
	var pick = {}
	for h in G.homes:
		var k = h.get("style", "rientranza" if h.wings else ("piani" if h.up.values().max() > 1 else "gruppo%d" % h.up.size())); if not pick.has(k) or (h.r > pick[k].r and k == "tempio"): pick[k] = h
	var cam = Camera3D.new(); cam.fov = 70; g.add_child(cam)
	for c in p.cam.get_children(): if c is Node3D and not c is Light3D: c.visible = false
	var only = str(dev.a.get("parte", "")).split(",", false)
	for k in pick:
		if not only.is_empty() and not k in only: continue
		var h = pick[k]; var b = h.inv.inverse(); var top = Homes.tall(h); var far = clampf(h.r * 1.5 + 2.0, 5.0, 12.0)
		var eye = h.mid + b * Vector3(far * 0.35, top * 0.25, far + h.nz * 1.7)
		for i in 12: if G.march(h.mid + b * Vector3(0, 0, h.nz * 1.7 + 0.6), (eye - h.mid).normalized(), far) >= 0: eye = eye.lerp(h.mid + b * Vector3(0, 0.3, h.nz * 1.7 + 1.0), 0.2)
		p.frozen = true; p.bot = {"x": 1}; p.global_position = eye - Vector3.UP * 1.5; g.world.focus = eye
		var t = 0
		while (not g.world.area_loaded(eye) or g.world.homes.get(G.homes.find(h)) == null) and t < 1500: await get_tree().process_frame; t += 1
		cam.global_position = eye; cam.look_at(h.mid + Vector3.UP * 0.2); cam.make_current(); g.hud.visible = false
		var l = lamp(eye + Vector3.UP * 1.5, 2.2) if dev.a.has("luce") else null
		await w(0.5); await dev.shot("casa_%s" % k)
		if not h.spots.is_empty():
			var q = h.pos + b * (h.spots[0] + Vector3(0.9, 1.5, 1.05)); cam.global_position = q; cam.look_at(h.pos + b * (h.spots[0] + Vector3(-0.6, 0.7, -1.2))); await w(0.3); await dev.shot("casa_%s_dentro" % k)
		if l: l.queue_free()
		print("  ", k, " ", h.pos, " epoca ", h.epoch, " scatole ", h.boxes.size())
	get_tree().quit()
