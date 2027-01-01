extends "res://tests/insenature.gd"
## Due processi, --ruolo=host|ospite: l'ospite striscia in un'insenatura, l'host lo vede steso, lo raggiunge e lo rianima li' dentro.
func until(f, s = 30.0):
	var t := 0.0
	while t < s and not f.call(): await get_tree().physics_frame; t += 1.0 / 60
	return f.call()
func _ready():
	var H: bool = dev.a.get("ruolo", "host") == "host"
	if H:
		await get_tree().process_frame; main._do_host(); Net.start_expedition(7, 0.2)
	else:
		await get_tree().create_timer(1.0).timeout; main._do_join("127.0.0.1")
	while main.game == null: await get_tree().process_frame
	g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player
	for x in [g.enemies, g.enemies.zombies, g.enemies.raiders, g.enemies.director]: x.set_physics_process(false)
	while Net.players.size() < 2 or Net.states.size() < 2: await get_tree().process_frame
	p.bot = {"x": 1}
	var o: int = Net.players.keys().filter(func(i): return i != Net.me())[0]
	var c: Dictionary = g.gen.coves.filter(func(x): return not x.crack and x.into.max() < 0 and x.h < 1.0)[0]
	var q: PackedVector3Array = c.pts
	if H:
		ok("H lo vede sdraiato", await until(func(): return int(Net.states[o][3]) == 40 and Net.states[o][0].distance_to(q[5]) < 1.5))
		await w(1.0); ok("H corpo steso", g._avatars[o]._flat > 0.95 and g._avatars[o]._man.global_basis.y.normalized().y < 0.2, g._avatars[o]._flat)
		ok("H vede il corpo morto", await until(func(): return Net.body_of(o) != 0 and Net.players[o].status == "dead"))
		await lay(q, 3)
		var b: Vector3 = Net.objs[Net.body_of(o)].data.pos
		ok("H corpo dentro l'insenatura", b.distance_to(q[5]) < 1.6, b - q[5])
		p.pitch = -0.2; await w(0.3)
		ok("H lo mira", p.target.get("type", "") == "body", p.target)
		p.bot = {"interact": true}
		ok("H lo rianima", await until(func(): return Net.players[o].status == "cave", 12.0)); p.bot = {"x": 1}
		await w(4)
	else:
		await w(1.0); await lay(q, 5); ok("C sdraiato", p.prone and p.global_position.distance_to(q[5]) < 0.8, p.global_position - q[5])
		await w(4.0); p.damage(9999, "prova"); ok("C morto", not p.alive)
		ok("C rianimato", await until(func(): return p.alive, 40.0)); await w(1.5)
		ok("C resta sdraiato, dentro", p.prone and p.global_position.distance_to(q[5]) < 2.0, [p.prone, p.cap.height, p.global_position - q[5]])
		var r: Array = await crawl(c, 6, 8, 12.0); ok("C riparte", r[0], r)
	print("FALLITI ", fails); get_tree().quit()
