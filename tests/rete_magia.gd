extends "res://tests/rete_zaino.gd"
## Due processi, --ruolo=host|ospite: rune, altare e danni passano dall'ospite all'host.
func _ready():
	var H = dev.a.get("ruolo","host") == "host"
	if H:
		await get_tree().process_frame; main.hero = Hero.new({}); main._do_host(); Net.start_expedition(1001, 0.2); g = main.game
		while g.loading(): await get_tree().process_frame
		p = g.player; quiet(); while Net.players.size() < 2: await get_tree().process_frame
		p._safe = 0; p.hp = 50; p.global_position = g.gen.start_pos + Vector3(0, 0.3, 1.5); var f = Vector3(1, 0, 0)
		ok("H curato dall'ospite", await until(func(): return p.hp > 60, 50), p.hp); ok("H ha la scorza", await until(func(): return p.ward > 12), p.ward); ok("H ha la piuma", await until(func(): return p.feather > 8), p.feather)
		ok("H vede il lume", await until(func(): return g.magic.orbs.size() == 1))
		g.enemies.set_physics_process(true); g.enemies.zombies.set_physics_process(true); g.enemies.zombies.men.clear(); var z = g.enemies.zombies._rise(g.gen.drop(g.gen.start_pos + Vector3(4, 1.5, 0)), 0.0); z.stun = 1e6; z.hp = 400.0
		ok("H lo zombie brucia", await until(func(): return z.hp < 380, 30), z.hp); ok("H niente braci sospese", await until(func(): return g.magic.bolts.is_empty()))
		p.global_position = g.gen.altars[0] + Vector3(1.4, 0.4, 0); p.mana = 3; p._mana_wait = 1e6; ok("H mana dall'altare", await until(func(): return Net.opened.has(Bal.ALTAR) and p.mana > 39.5, 30), p.mana); ok("H altare spento, runa all'altro", Net.opened.has(Bal.ALTAR) and p.count(g.magic.altar_rune(0)) == 0)
		print("H FALLITI ", fails); await w(3); get_tree().quit(); return
	await get_tree().create_timer(1.0).timeout; main.hero = Hero.new({}); main._do_join("127.0.0.1")
	while main.game == null: await get_tree().process_frame
	g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; await w(1); p.bag.grow(4); for k in Bal.RUNES: p.add_item(k, 1)
	p.brews["prova"] = {"t": 1e6, "fx": {"mana": 60.0}}; p._mix()      # senza esploratore il mana non basta per il soffio
	var cast = func(k): p.mana = 50; p._blow_t = 0; p._select(Bal.HAND_ITEMS.find(k)); await w(0.3); p._blow_t = 0; g.magic.cast(p, k); await w(0.8)
	p.global_position = g.gen.start_pos + Vector3(0, 0.3, -1.0); await w(1); await cast.call("r_heal"); ok("C mana speso", p.mana < 10, p.mana); await cast.call("r_bark"); await cast.call("r_feather"); await cast.call("r_light")
	ok("C vede lo zombie", await until(func(): return not g.enemies.zombies.vis.is_empty(), 30)); var v = g.enemies.zombies.vis.values()[0]
	for i in 3:
		var d = (v.position + Vector3.UP * 1.1 - p.cam.global_position).normalized(); p.yaw = atan2(-d.x, -d.z); p.pitch = asin(d.y); await w(0.2); await cast.call("r_fire")
	p.global_position = g.gen.altars[0] + Vector3(-1.4, 0.4, 0); await w(3.0); p.mana = 2; Net.open_cache(Bal.ALTAR); ok("C runa e mana", await until(func(): return p.mana > 39 and p.count(g.magic.altar_rune(0)) == 2), [p.mana, p.count(g.magic.altar_rune(0))])
	print("C FALLITI ", fails); await w(0.5); get_tree().quit()
