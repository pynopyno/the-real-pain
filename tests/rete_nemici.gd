extends "res://tests/meccaniche.gd"
## Due processi: --ruolo=host e --ruolo=ospite. L'ospite va da solo a una tana, viene morso, uccide un ragno, subisce il verme.
func _ready():
	var H = dev.a.get("ruolo","host") == "host"
	if H:
		await get_tree().process_frame
		main._do_host(); Net.bots = 2; Net.mob = 1.3; Net.cloud = 0; Net.start_expedition(int(dev.a.get("seed", "1001")), 0.3); g = main.game
		while g.loading(): await get_tree().process_frame
		while Net.players.size() < 2: await get_tree().process_frame
		var n0 = g.enemies.sims.size(); var best = 99.0
		print("  OK   " if Net.players.values().any(func(x): return x.body == Body.NAMES.size() - 1) else "  FALLITO   ", "H conosce il corpo scelto dall'ospite")
		print("H firma ", g.enemies.nests.map(func(n): return n.pos).hash(), " ", g.enemies.zones.map(func(z): return z.holes).hash())
		g.enemies.zombies.men.clear()
		for m in g.enemies.raiders.men.values(): if m.wpn == "staff": m.wpn = "pistol"; m.mag = 7
		var R = g.enemies.raiders; for s in 500:      # un bottino su sei e' vuoto: qui no
			R.drops.seed = s; var full = range(4).all(func(_i): return not R.Rules.loot(R.men.values()[0], R.drops).is_empty()); R.drops.seed = s
			if full: break
		# i mostri ora girano: quando tocca agli zombie si tolgono, o Monster stringe l'ospite mentre deve colpire
		Net.effect.connect(func(k, _d): if k == "test_zombie": for q in g.enemies.sims.values(): g.enemies.fauna.release(q); g.enemies.sims.erase(q.id); q.nest.sp.erase(q))
		Net.effect.connect(func(k, d): if k == "test_zombie": for i in 3: var q = g.gen.drop(d[0] + Vector3(i * 0.4, 0.8, 0), 20.0); print("H zombie a ", q, " bersagli ", g.enemies._targets().map(func(x): return x[1])); g.enemies.zombies._rise(q, 0.0).hp = 35.0)
		Net.effect.connect(func(k, _d): if k == "test_dove":
			var m = g.enemies.raiders.men.values().filter(func(x): return x.wpn != "staff")[0]; Net.send_effect("test_qui", [m.pos]))
		var beat = 0
		while Net.players.size() > 1:
			await get_tree().process_frame; beat += 1
			# ogni tanto una ragnatela sull'ospite, dal ragno che ha piu' vicino
			if beat % 200 == 0:
				var who = Net.players.keys().filter(func(i): return i != 1); var near = null
				if who.is_empty() or not Net.states.has(who[0]): continue
				var at = Net.states[who[0]][0] + Vector3.UP
				for s in g.enemies.sims.values(): if near == null or s.pos.distance_to(at) < near.pos.distance_to(at): near = s
				if near and near.pos.distance_to(at) < 15: Net.send_effect("web", [near.id, near.pos, at]); Net.send_effect("spit", [near.size, near.pos, at])
			best = min(best, g.enemies.sims.size())
		ok("H un ragno e' morto per mano dell'ospite", best < n0, "%d -> %d" % [n0, best]); ok("H io illeso, lontano", g.player.hp >= 100)
		print("H FALLITI ", fails); get_tree().quit(); return
	await get_tree().create_timer(1.5).timeout
	main.hero.d.race = Hero.RACES.keys()[Body.NAMES.size() - 1]; Net.my_body = Body.NAMES.size() - 1; main._do_join("127.0.0.1")
	while main.game == null: await get_tree().process_frame
	g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; var E = g.enemies
	print("C firma ", E.nests.map(func(n): return n.pos).hash(), " ", E.zones.map(func(z): return z.holes).hash())
	ok("C conosce la difficolta' e la nube", is_equal_approx(Net.swarm, 1.3 * 1.4) and Net.cloud == 0, [Net.swarm, Net.cloud])
	# una tana con un punto d'appoggio vicino, senza esploratori attorno
	var N = null; var at = null
	for n in E.nests:
		if n.hall < 0: continue
		var K = g.gen.halls[n.hall]; at = g.gen.drop(Vector3(K.pos.x, K.floor+2, K.pos.z) + Vector3(cos(K.h),0,sin(K.h))*K.r*0.5) + Vector3.UP*0.2
		if at.distance_to(n.pos) < 20 and E.raiders.groups.all(func(x): return x.nest.pos.distance_to(n.pos) > 100): N = n; break
	var bots = [0]; get_tree().physics_frame.connect(func(): if is_instance_valid(E): bots[0] = maxi(bots[0], E.mates.vis.size()))
	await put(at)
	var got = {}; Net.effect.connect(func(k, _d): got[k] = got.get(k, 0) + 1); get_tree().physics_frame.connect(func(): if is_instance_valid(E) and E.shots.held(): got["tenuto"] = got.get("tenuto", 0) + 1)
	p.torch_on = false; p.hp = 100; var t = 0.0; var bitten = false; var dead = false; var hits = 0
	while t < 30 and not (bitten and dead):
		await get_tree().physics_frame; t += 1.0/60
		if p.hp < 100: bitten = true; p.hp = 100
		dead = not E._dead.is_empty()
		if bitten and p._blow_t <= 0.0:
			for id in E._vis:
				if E._vis[id].n.position.distance_to(p.cam.global_position) < 2.4:
					var v = (E._vis[id].n.position - p.cam.global_position).normalized(); p.yaw = atan2(-v.x,-v.z); p.pitch = asin(clampf(v.y,-1,1)); await tap("melee"); hits += 1; break
	ok("C vede e viene morso", bitten, "%.1f s" % t); ok("C uccide un ragno", dead, hits)
	p.torch_on = true
	for z in E.zones.slice(0, 6):
		for h in z.holes:
			if absf(h[1].y) > 0.35: continue
			await put(h[0] + h[1]*0.65 - Vector3.UP*1.1); await aim(h[0]); p.bot["grab"] = true; await w(0.08); p.bot.erase("grab"); await w(0.1)      # tasto tenuto un attimo: "tap" vale due pressioni e farebbe mollare
			if p.mode == 1: break
		if p.mode == 1: break
	ok("C in parete", p.mode == 1); p.hp = 100
	var came = false      # puo' arrivare gia' durante le martellate, se la via passa vicino a piu' tane
	for k in 8:
		if came: break
		Net.send_effect("snd", ["hammer1", p.chest(), 1.0]); await w(0.3); p.stamina = 100; came = not E._worms.is_empty()
	t = 0.0
	while not came and t < 12: await get_tree().physics_frame; t += 1.0/60; p.stamina = 100; came = not E._worms.is_empty()
	ok("C le martellate chiamano il verme", came); await w(Bal.WORM_WARN + 0.2); ok("C verme fa cadere", p.mode != 1 and p.hp < 100, p.hp)
	# esploratori: li vede sparare, ne uccide uno, raccoglie lo zaino
	# i gruppi ora girano: dove sono lo sa solo l'host
	var here = [null]; Net.effect.connect(func(k, d): if k == "test_qui": here[0] = d[0])
	Net.send_effect("test_dove", []); t = 0.0
	while here[0] == null and t < 5: await get_tree().physics_frame; t += 1.0/60
	var shots = [0]; await put(here[0] + Vector3.UP*0.3)
	Net.effect.connect(func(k, d): if k == "shot" and d[3] == 0 or k == "hex": shots[0] += 1); await w(5); p.hp = 100
	ok("C vede gli esploratori sparare", E.raiders.vis.size() > 0 and shots[0] > 0, "%d corpi, %d spari" % [E.raiders.vis.size(), shots[0]])
	var id = E.raiders.vis.keys()[0]; var o0 = Net.objs.size(); Net.strike("raider", id, 200, p.chest()); await w(0.5); ok("C ne uccide uno", not E.raiders.vis.has(id) and Net.objs.size() > o0)
	p.bag = Bag.new(3)      # le tasche di partenza sono gia' piene
	var ammo = func(): return Net.objs.keys().filter(func(k): return Net.objs[k].kind == "drop" and not Net.objs[k].data.items.is_empty() and k > 0)
	for i in 180: if ammo.call().is_empty(): await get_tree().physics_frame
	var bag = ammo.call(); if bag.is_empty(): ok("C il nemico lascia munizioni", false, [id, o0, Net.objs.values().slice(-3)]); bag = [0]; Net.objs[0] = {"kind": "x", "data": {"items": {}}}
	var all_of = func(): return p.bag.st.reduce(func(a, x): return a + x.n, 0)
	var am = all_of.call(); var what = Net.objs[bag[0]].data.items; Net.take(bag[0]); await w(1.5); print("  sacco ", what, " vivo ", p.alive, " tolto ", not Net.objs.has(bag[0]), " ho ", p.bag.st); ok("C prende le munizioni", all_of.call() > am, "%d -> %d" % [am, all_of.call()])
	print("  stato prima: ", Net.players[multiplayer.get_unique_id()].status, " vita ", p.hp); get_tree().physics_frame.connect(func(): if is_instance_valid(p): p.hp = maxf(p.hp, 90.0))
	E.raiders.set_process(true); await w(3); ok("C vede i compagni bot", bots[0] >= 1, bots[0])
	ok("C arrivano ragnatele e sputi", got.get("web", 0) > 0 and got.get("spit", 0) > 0 and got.get("tenuto", 0) > 0, got)
	print("  stato dopo: ", Net.players[multiplayer.get_unique_id()].status, " vita ", p.hp)
	# zombie: l'ospite li vede arrivare, viene colpito e ne uccide uno col tubo
	var Z = E.zombies; var zh = [0]; Net.foe_hit.connect(func(k, _d, _f): if k == "zombie": zh[0] += 1); p.hp = 100; await put(at); await w(1); Net.send_effect("test_zombie", [p.global_position + Vector3(1, 0, 0)]); await w(1); var zn = Z.vis.size(); t = 0.0
	while zh[0] == 0 and t < 10: await get_tree().physics_frame; t += 1.0/60; p.hp = 100
	ok("C vede gli zombie e viene colpito", zn > 0 and zh[0] > 0, [zn, zh[0]]); var zk = [0]; Net.effect.connect(func(k, _d): if k == "zombie_die": zk[0] += 1); t = 0.0
	while zk[0] == 0 and t < 10:
		if not Z.vis.is_empty(): await aim(Z.vis.values()[0].position + Vector3.UP * 1.2); await tap("melee")
		await w(0.6); t += 0.7; p.hp = 100; p.stamina = 100
	ok("C ne uccide uno", zk[0] > 0)
	print("C FALLITI ", fails); get_tree().quit()
