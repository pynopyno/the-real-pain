extends "res://tests/meccaniche.gd"
## Due processi (--ruolo=host | ospite): la borsa porta melma in mano al compagno e il sasso esplosivo dell'ospite, visti e contati dall'host.
func until(f, s = 14.0):
	while s > 0 and not f.call(): await get_tree().physics_frame; s -= 1.0/60
	return f.call()
func _ready():
	var H = dev.a.get("ruolo", "host") == "host"; await get_tree().process_frame; var seen = []
	Net.effect.connect(func(k, d): seen.append([k, d]))
	if H: main._do_host(); Net.loot = 2; Net.cloud = 3; Net.start_expedition(1001, 0.3)
	else: await get_tree().create_timer(1.5).timeout; Net.loot = 0; main._do_join("127.0.0.1")
	while main.game == null: await get_tree().process_frame
	g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; var E = g.enemies; E.director.set_physics_process(false); E.nests.clear(); E.sims.clear(); E.zones.clear(); E.zombies.men.clear(); E.raiders.groups.clear()
	while Net.players.size() < 2 or Net.states.size() < 2: await get_tree().process_frame
	await w(3); var n = "H " if H else "C "; var hp = p.hp
	if H:
		var o = Net.players.keys().filter(func(i): return i != 1)[0]; var op = Net.states[o][0]
		var z = E.zombies._rise(E.raiders.ground(op + Vector3(1.5, 0.5, 0)), 0.0); if z.is_empty() or z.pos == Vector3.INF: z = E.zombies._rise(op, 0.0)
		E.zombies.set_physics_process(false); z.hp = 300.0; z.stun = 1e6; Net.send_effect("test_zed", [z.id])
		ok("H vede la borsa in mano al compagno", await until(func(): return g._avatars.has(o) and g._avatars[o]._pouch != null and g._avatars[o]._pouch.visible))
		ok("H vede volare il sasso esplosivo", await until(func(): return seen.any(func(x): return x[0] == "boom"))); ok("H lo scoppio", await until(func(): return seen.any(func(x): return x[0] == "blast")))
		ok("H lo scoppio ferisce il mostro", await until(func(): return z.hp < 300.0, 3.0), z.hp); await w(1); ok("H uno solo, e il sasso non resta", seen.filter(func(x): return x[0] == "blast").size() == 1 and g._rocks.is_empty(), g._rocks.size()); ok("H illeso", p.hp >= hp, [hp, p.hp])
	else:
		await until(func(): return seen.any(func(x): return x[0] == "test_zed")); await until(func(): return not E.zombies.vis.is_empty()); await w(0.5)
		p.gear.on.sling1.d = Sling.code("boom", 2); await tap("slime"); await w(1.5); ok("C borsa in mano", p.item() == "slimebag")
		var v = E.zombies.vis.values()[0]; await aim(v.position + Vector3.UP * 0.9); hp = p.hp; await tap("use"); await w(2); ok("C uno di meno", Sling.pieces(p.pouch()) == 1); ok("C scoppia", seen.any(func(x): return x[0] == "blast")); ok("C illeso", p.hp >= hp, [hp, p.hp])
	print(n, "FALLITI ", fails); await w(4); get_tree().quit()
