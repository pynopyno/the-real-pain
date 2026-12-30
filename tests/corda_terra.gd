extends "res://tests/magia.gd"
## La corda si scala da terra, lontano da ogni parete; e le martellate valgono per cio' che si vede, anche col clic in ritardo.
func pic(n):
	if dev.a.has("foto"): await super(n)
func open_spot():
	for h in g.gen.halls:
		for i in 40:
			var o = h.pos + Vector3(randf_range(-0.6, 0.6), 0.3, randf_range(-0.6, 0.6)) * h.r; if g.gen.sdf(o) > -2.5: continue
			var q = g.gen.drop(o, 40.0); if g.gen.normal(q, 0.8).y < 0.93: continue
			if [2.0, 4.0, 6.0, 8.0].all(func(y): return g.gen.sdf(q + Vector3.UP * y) < -1.8): return q
	return Vector3.INF
func _ready():
	await get_tree().process_frame; seed(7); main.hero = Hero.new({}); main._do_host(); await w(0.2); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1001")), 0.6); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; p._safe = 1e6; for s in [g.enemies, g.enemies.zombies, g.enemies.raiders, g.enemies.director]: s.set_physics_process(false)
	var q = open_spot(); ok("posto aperto", q != Vector3.INF); if q == Vector3.INF: print("FALLITI ", fails); get_tree().quit(); return
	p.frozen = true; p.global_position = q + Vector3.UP * 0.2; var t0 = Time.get_ticks_msec(); await w(1.0); while not g.world.area_loaded(p.global_position) and Time.get_ticks_msec() - t0 < 20000: await get_tree().process_frame
	p.frozen = false; await w(1.0); q = p.global_position; ok("a terra, lontano dalle pareti", p.is_on_floor() and g.gen.sdf(q + Vector3.UP * 2.5) < -1.5, g.gen.sdf(q + Vector3.UP * 2.5))
	Net.place("piton", {"pos": q + Vector3(0.5, 8.0, 0), "n": Vector3.LEFT, "q": 1.0}); await w(0.3); var pid = Net.objs.keys().filter(func(i): return Net.objs[i].kind == "piton")[-1]; Net.place("rope", {"piton": pid}); await w(0.6); var rid = Net.rope_on(pid); ok("corda appesa", rid != 0 and g.rope_paths.has(rid))
	await aim(q + Vector3(0.38, 1.4, 0)); await w(0.2); if p.target.get("type", "") != "rope": p.yaw = -PI / 2; p.pitch = 0.0; await w(0.2)
	ok("corda mirata", p.target.get("type", "") == "rope", p.target); await tap("interact"); await w(0.4); ok("agganciato stando a terra", p.tie.get("kind", "") == "rope" and p.is_on_floor(), p.tie.get("kind", ""))
	p.pitch = 0.6; p.stamina = 100; p.bot = {"fwd": true}; await w(2.5); var up = p.global_position.y - q.y; ok("guardando in su, avanti e si sale senza saltare", up > 2.2 and p.hang(), up); await pic("corda_su")
	p.bot = {"x": 1}; await w(1.0); ok("fermi si resta appesi", p.hang() and p.global_position.y - q.y > up - 0.6, p.global_position.y - q.y)
	p.stamina = 100; p.bot = {"back": true}; await w(3.0); ok("indietro e si scende fino a terra", p.is_on_floor()); p.bot = {"x": 1}; await w(0.4); var a = p.global_position
	p.pitch = 0.0; p.bot = {"fwd": true}; await w(0.8); ok("appena scesi, avanti cammina", p.is_on_floor() and p.global_position.distance_to(a) > 0.8, p.global_position.distance_to(a))
	p.bot = {"x": 1}; p.global_position = a; p.velocity = Vector3.ZERO; await w(0.4); p.pitch = 0.9; p.stamina = 100; p.bot = {"fwd": true}; await w(2.5); ok("guardando in su si risale", p.hang() and p.global_position.y > a.y + 1.5, p.global_position.y - a.y); p.bot = {"x": 1}; p.untie(); await w(2.0)
	# martellate: clic giusto ma in ritardo, su ogni roccia
	for kind in [0, 2, 3]: for late in [0.0, 0.05, 0.1]:
		p.bag.add("piton", 1); p.hammer = {"pos": p.cam.global_position + Vector3(0.6, 0, 0), "n": Vector3.LEFT, "kind": kind, "hits": 0, "score": 0.0, "t": 0.0, "marks": []}; p._select(Bal.HAND_ITEMS.find("piton")); p.hammer = {"pos": p.cam.global_position + Vector3(0.6, 0, 0), "n": Vector3.LEFT, "kind": kind, "hits": 0, "score": 0.0, "t": 0.0, "marks": []}
		await hammer_late(late); await w(0.2); var l = Net.objs.values().filter(func(o): return o.kind == "piton")[-1]; ok("roccia %d, clic in ritardo di %d ms: solido" % [kind, late * 1000], l.data.q > 0.75, l.data.q)
	p.hammer = {"pos": p.cam.global_position + Vector3(0.6, 0, 0), "n": Vector3.LEFT, "kind": 2, "hits": 0, "score": 0.0, "t": 0.0, "marks": []}; for i in 2: await tap("use"); await w(0.33)
	await pic("martello"); if not p.hammer.is_empty(): await tap("use")
	await w(0.3); ok("a casaccio resta precario", Net.objs.values().filter(func(o): return o.kind == "piton")[-1].data.q <= 0.5); print("FALLITI ", fails); get_tree().quit()
