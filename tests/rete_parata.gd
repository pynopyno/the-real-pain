extends "res://tests/meccaniche.gd"
## Due processi (--ruolo=host | ospite): l'ospite para uno zombie dell'host; l'host vede lo scudo e lo zombie scoperto.
func until(f, s = 14.0):
	while s > 0 and not f.call(): await get_tree().physics_frame; s -= 1.0/60
	return f.call()
func _ready():
	var H = dev.a.get("ruolo", "host") == "host"; await get_tree().process_frame; var seen = []
	Net.effect.connect(func(k, d): seen.append([k, d]))
	if H: main._do_host(); Net.cloud = 3; Net.start_expedition(1001, 0.3)
	else: await get_tree().create_timer(1.5).timeout; main._do_join("127.0.0.1")
	while main.game == null: await get_tree().process_frame
	g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; var E = g.enemies; E.director.set_physics_process(false); E.nests.clear(); E.sims.clear(); E.zones.clear(); E.zombies.men.clear(); E.raiders.groups.clear(); E.critters.all.clear()
	while Net.players.size() < 2 or Net.states.size() < 2: await get_tree().process_frame
	await w(3); var n = "H " if H else "C "
	if H:
		var o = Net.players.keys().filter(func(i): return i != 1)[0]
		await until(func(): return Net.states[o].size() > 12 and Net.states[o][12] == 11); ok("H vede lo scudo alzato", Net.states[o][12] == 11, Net.states[o]); await w(0.3)
		var av = g.find_children("*", "", true, false).filter(func(x): return x is Avatar and x.pid == o); ok("H scudo sul corpo", not av.is_empty() and av[0]._plates.has("buckler") and av[0]._plates.buckler.visible)
		var op = Net.states[o][0]; var at = Vector3.INF
		for k in 12: if at == Vector3.INF: at = E.raiders.ground(op + Vector3(cos(k * TAU / 12) * 1.3, 0.5, sin(k * TAU / 12) * 1.3))      # dal lato dove c'e' pavimento
		var z = E.zombies._rise(at, 0.0); await w(0.3); z = E.zombies.men.values()[0]; z.stun = 0.0; z.hp = 300.0; Net.send_effect("test_zed", [z.id, z.pos])
		await until(func(): return seen.any(func(x): return x[0] == "test_su")); z.stun = 0.0; z.wind = 0.0; z.cool = 5.0; Net.hit_player(o, "zombie", 11.0, z.pos + Vector3.UP * 1.2)
		ok("H zombie scoperto dalla parata dell'ospite", await until(func(): return z.stun > 1.0, 6.0), z.stun); ok("H sente la parata", seen.any(func(x): return x[0] == "parry" and x[1][2]))
	else:
		p.equip("handl", "buckler", float(Bal.info("buckler").uses)); p.bot["grab"] = true; await until(func(): return seen.any(func(x): return x[0] == "test_zed"))
		var at = seen.filter(func(x): return x[0] == "test_zed")[0][1][1]; await aim(at + Vector3.UP * 1.2); p.bot.erase("grab"); await w(1.0); p._safe = 0; p.hp = p.max_hp()
		# la rete ha il suo ritardo: qui interessa il giro dei messaggi, si tiene fresca l'alzata finche' il colpo arriva
		p.bot["grab"] = true; await w(0.25); Net.send_effect("test_su", [])
		await until(func(): p._guard_t = 0.0; p._guard_ok = true; return p.guard_fx > 0.0, 6.0); ok("C parata perfetta, vita intatta", p.guard_fx > 0.0 and p.hp >= p.max_hp() - 0.1, [p.guard_fx, p.hp])
	print(n, "FALLITI ", fails); await w(3); get_tree().quit()
