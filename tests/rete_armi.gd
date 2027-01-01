extends "res://tests/rete_zaino.gd"
## Due processi: l'ospite tira frecce e mena d'ascia, l'host tiene la vita dei mostri; lo sciamano dell'host colpisce l'ospite.
func _ready():
	var H = dev.a.get("ruolo","host") == "host"
	if H:
		await get_tree().process_frame; main.hero = Hero.new({}); main._do_host(); Net.start_expedition(1001, 0.2); g = main.game
		while g.loading(): await get_tree().process_frame
		p = g.player; quiet(); while Net.players.size() < 2: await get_tree().process_frame
		p._safe = 1e6; p.global_position = g.gen.start_pos + Vector3(0, 0.3, 3.0); g.enemies.set_physics_process(true); g.enemies.zombies.set_physics_process(true); g.enemies.zombies.men.clear()
		var z = g.enemies.zombies._rise(g.gen.drop(g.gen.start_pos + Vector3(4, 1.5, 0)), 0.0); z.stun = 1e6; z.hp = 900.0
		ok("H la freccia dell'ospite fa male", await until(func(): return z.hp < 860, 50), z.hp); var h0 = z.hp
		var o = Net.states.keys().filter(func(i): return i != 1)[0]; ok("H vede l'arco in mano", await until(func(): return Net.states[o][5] == "bow" or Net.states[o][5] == "axe"), Net.states[o][5]); ok("H nessuna freccia sospesa", await until(func(): return g._arrows.is_empty()))
		await until(func(): return Net.states[o][5] == "axe", 40); h0 = z.hp; z.stun = 1e6
		ok("H l'ascia dell'ospite", await until(func(): return z.hp < h0 - 40, 40), [z.hp, h0]); ok("H disegna l'ascia", await until(func(): return g._avatars[o]._guns.has("axe") and g._avatars[o]._guns.axe.visible)); g.enemies.zombies.men.clear()
		var R = g.enemies.raiders; R.set_physics_process(true); var gr = {"men": [], "social": "hostile", "rival": -1, "gid": 0, "original": 1, "mood": Raiders.HUNT, "quiet": 9.0, "awake": true, "lost": 0.0, "nest": {"pos": g.gen.start_pos, "sp": [], "max": 0, "hall": 0, "f": 0.0, "mad": 0.0}}
		R._man_at(gr, R.ground(g.gen.drop(g.gen.start_pos + Vector3(4, 1.5, 0)) + Vector3.UP * 0.3), 0.0, "staff"); gr.men[0].hp = 1e6; R.groups.append(gr)
		await w(16); print("H FALLITI ", fails); await w(6); get_tree().quit(); return
	await get_tree().create_timer(1.0).timeout; main.hero = Hero.new({}); main._do_join("127.0.0.1")
	while main.game == null: await get_tree().process_frame
	g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p._safe = 1e6; await w(1); p.bag.grow(5); for x in [["bow", 1], ["arrow", 12], ["axe", 1]]: p.add_item(x[0], x[1])
	p.global_position = g.gen.start_pos + Vector3(-1, 0.3, 0); await w(1); ok("C vede lo zombie", await until(func(): return not g.enemies.zombies.vis.is_empty(), 40)); var v = g.enemies.zombies.vis.values()[0]
	var aim = func(q): var d = (q - p.cam.global_position).normalized(); p.yaw = atan2(-d.x, -d.z); p.pitch = asin(d.y)
	p._select(Bal.HAND_ITEMS.find("bow")); await w(0.6)
	for i in 3: p.bot = {"x": 1, "tap_use": true, "use": true}; await w(0.9); aim.call(v.position + Vector3.UP * 1.0); await w(0.1); p.bot = {"x": 1}; await w(0.5)
	ok("C frecce consumate", p.count("arrow") == 9, p.count("arrow")); await w(1); p.global_position = v.position + Vector3(-1.8, 0.2, 0); p._select(Bal.HAND_ITEMS.find("axe")); await w(1.5); aim.call(v.position + Vector3.UP * 1.0); await w(0.1); p._blow_t = 0; p.stamina = 100; p.bot = {"x": 1, "tap_use": true}; await w(0.3); p.bot = {"x": 1}
	ok("C vede lo sciamano col bastone", await until(func(): return g.enemies.raiders.vis.values().any(func(a): return a.ext[5] == "staff"), 40)); p.torch_on = true; p.hp = 1e5; var hp0 = p.hp; p._safe = 0.0
	p.global_position = g.gen.start_pos + Vector3(-2, 0.3, 0); ok("C colpito dall'incantesimo", await until(func(): return p.hp < hp0 - 5, 22), hp0 - p.hp)
	print("C FALLITI ", fails); await w(0.5); get_tree().quit()
