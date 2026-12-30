extends "res://tests/meccaniche.gd"
## Due processi (--ruolo=host / ospite): porta, trappola e villaggio ripulito sono gli stessi per tutti; paga solo chi lo fa.
func until(f, s = 15.0):
	var t = 0.0
	while not f.call() and t < s: await w(0.1); t += 0.1
	return f.call()
func near(at, off):
	p.frozen = true; p.global_position = at + off + Vector3.UP * 0.15; g.world.focus = at; var t = 0
	while (not g.world.area_loaded(at) or g.world.homes.is_empty()) and t < 1500: await get_tree().process_frame; t += 1
	await w(0.4); p.frozen = false; p.velocity = Vector3.ZERO; await w(0.4)
func _ready():
	var H = dev.a.get("ruolo", "host") == "host"; var n = "H" if H else "C"; await get_tree().process_frame
	if H: main._do_host(); while Net.players.size() < 2: await get_tree().process_frame
	else: main._do_join("127.0.0.1")
	if H: Net.cloud = 3; Net.start_expedition(1003, 0.35)
	while main.game == null or main.game.loading() or main.game.player == null: await get_tree().process_frame
	g = main.game; p = g.player; p.bot = {"x": 1}; var G = g.gen; var E = g.enemies; var sum = 0
	for v in G.vaults: sum = hash([sum, Vector3i(v.pos * 100)])
	for t in G.traps: sum = hash([sum, Vector3i(t.pos * 100)])
	for c in G.caches: sum = hash([sum, c.items])
	print(n, " FIRMA ", sum, " porte ", G.vaults.size(), " trappole ", G.traps.size(), " casse ", G.caches.size())
	var bi = -1; var chief = -1
	for i in G.borghi.size(): if bi < 0 and G.borghi[i].has("guardiano"): bi = i
	if H:
		E.director.set_physics_process(false)
		for s in [E.zombies, E.raiders]: s.set_physics_process(false)
		p.bag.add("key", 1); ok("H la porta si apre per l'ospite", await until(func(): return Net.opened.has(Bal.VAULT), 40.0)); await w(0.3); ok("H tengo la mia chiave", p.have("key") == 1); ok("H lastra abbassata", g.segreti._doors[0] == null)
		ok("H scatta la trappola", await until(func(): return Net.opened.has(Bal.TRAP), 30.0)); ok("H io sono illeso", p.hp > 95 and p.bleed == 0.0, [p.hp, p.bleed])
		for z in E.zombies.men.values(): if z.get("borgo", -1) == bi: E.zombies.hurt(z.id, 9999, z.pos + Vector3.UP)
		ok("H ripulito", await until(func(): return Net.opened.has(Bal.CLEAR + bi), 4.0)); await w(6)
	else:
		var V = G.vaults[0]; var out = Vector3(sin(V.yaw), 0, cos(V.yaw)); p.bag = Bag.new(3); p.bag.add("key", 1); await near(V.pos, out * 1.2); await aim(V.pos + Vector3.UP * 1.1); await w(0.2); await tap("interact"); ok("C aperta", await until(func(): return Net.opened.has(Bal.VAULT), 4.0)); await w(0.3); ok("C chiave spesa", p.have("key") == 0)
		p.hp = 100; p.armor = 0; p._safe = 0; await near(G.traps[0].pos, Vector3.ZERO); ok("C ferito", await until(func(): return p.bleed > 3 and p.hp < 92, 3.0), [p.hp, p.bleed])
		ok("C sa che e' ripulito", await until(func(): return Net.opened.has(Bal.CLEAR + bi), 15.0)); await w(0.3); ok("C vede il fuoco", g.fires.has(Bal.CLEAR + bi)); ok("C chiave del guardiano in terra", Net.objs.values().any(func(o): return o.kind == "drop" and o.data.items.has("key")))
	print(n, " FALLITI ", fails); get_tree().quit()
