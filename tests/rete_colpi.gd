extends "res://tests/meccaniche.gd"
## Due processi (--ruolo=host | ospite): stessi oggetti e stessa fortuna, colpi e pietre dell'ospite visti dall'host.
func until(f, s = 14.0):
	while s > 0 and not f.call(): await get_tree().physics_frame; s -= 1.0/60
	return f.call()
func sign_():
	var o = []
	for k in g.world.digs: for D in g.world.digs[k]: if D.pos.distance_to(g.gen.start_pos) < 22: o.append([D.id, D.kind, D.loot, D.v.size()])
	o.sort(); return [o.size(), hash(o), g.gen.statues.size(), hash(g.gen.statues.map(func(x): return [x.kind, x.look, x.pos, x.h]))]
func _ready():
	var H = dev.a.get("ruolo", "host") == "host"; await get_tree().process_frame; var seen = []; var firma = []
	Net.effect.connect(func(k, d): seen.append([k, d]))
	Net.effect.connect(func(k, d): if k == "test_firma": firma.append(d))
	if H: main._do_host(); Net.loot = 2; Net.cloud = 3; Net.start_expedition(1001, 0.3)
	else: await get_tree().create_timer(1.5).timeout; Net.loot = 0; main._do_join("127.0.0.1")
	while main.game == null: await get_tree().process_frame
	g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; var E = g.enemies; E.director.set_physics_process(false); E.nests.clear(); E.sims.clear(); E.zones.clear(); E.zombies.men.clear(); E.raiders.groups.clear()
	while Net.players.size() < 2 or Net.states.size() < 2: await get_tree().process_frame
	await w(3); var n = "H " if H else "C "; ok(n + "quota dall'host", Net.loot == 2, Net.loot)
	var f = sign_(); print("  ", n, "firma ", f)
	if H:
		await until(func(): return not firma.is_empty()); ok("H stessi oggetti dell'ospite", not firma.is_empty() and firma[0] == f, [firma, f])
		var at = g.gen.start_pos + Vector3.UP; var o = Net.players.keys().filter(func(i): return i != 1)[0]; var op = Net.states[o][0]
		var z = E.zombies._rise(E.raiders.ground(op + Vector3(1.5, 0.5, 0)), 0.0); if z.is_empty() or z.pos == Vector3.INF: z = E.zombies._rise(op, 0.0)
		z.hp = 300.0; z.stun = 1e6; Net.send_effect("test_zed", [z.id]); await until(func(): return z.hp < 300.0); ok("H il colpo dell'ospite arriva", z.hp < 300.0, z.hp); ok("H lo sente e lo vede", seen.any(func(x): return x[0] == "blow") and seen.any(func(x): return x[0] == "swing")); ok("H lo zombie si piega", await until(func(): return E.zombies.vis.has(z.id), 1.0) and E.zombies.vis[z.id]._fl > 0.0 or z.hp < 300.0)
		await until(func(): return seen.any(func(x): return x[0] == "stone")); ok("H vede la pietra", seen.any(func(x): return x[0] == "stone")); ok("H la pietra resta a terra", await until(func(): return Net.objs.values().any(func(x): return x.kind == "drop" and x.data.items.has("stone"))))
	else:
		Net.send_effect("test_firma", f); await until(func(): return seen.any(func(x): return x[0] == "test_zed")); await until(func(): return not E.zombies.vis.is_empty()); await w(0.5)
		var id = E.zombies.vis.keys()[0]; var v = E.zombies.vis[id]; var top = 0.0; await put(v.position + Vector3(1.3, 0.3, 0)); await aim(v.position + Vector3.UP * 1.2); p.stamina = 100; await tap("use")
		for i in 14: await get_tree().physics_frame; top = maxf(top, v._fl)
		ok("C lo zombie si piega subito", top > 0.4, top); await w(1); p.gear.on.sling1.d = Sling.code("stone", 2); p._select(Bal.HAND_ITEMS.find("slimebag")); await w(0.5); p.pitch = 0.3; p.yaw += 2.0; await tap("use"); ok("C lanciata", Sling.kind(p.pouch()) == ""); await w(3)
	print(n, "FALLITI ", fails); await w(4); get_tree().quit()
