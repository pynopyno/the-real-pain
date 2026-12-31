extends "res://tests/magia.gd"
## Si parte a mani nude; le vene di minerale si aprono solo col piccone. --foto=1 salva le immagini.
func pic(n):
	if dev.a.has("foto"): await super(n)
func find_vein(kind := ""):
	for k in g.world.digs: for D in g.world.digs[k]:
		if Bal.VEIN_KINDS.has(D.kind) and (kind == "" or D.kind == kind) and not Net.opened.has(D.id) and D.v.size() > 3: return D
	return {}
func stand(D):
	for a in 12:
		var f = Vector3(cos(a * 0.52), 0, sin(a * 0.52)); var q = g.gen.drop(D.pos + f * 1.5 + Vector3.UP * 0.8, 6.0)
		if absf(q.y - D.pos.y) > 0.7 or g.gen.march(q + Vector3.UP * 1.5, (D.pos + Vector3.UP * 0.3 - q - Vector3.UP * 1.5).normalized(), 1.5) >= 0.0: continue
		p.global_position = q + Vector3.UP * 0.1; p.velocity = Vector3.ZERO; await w(0.5); await aim(D.pos + Vector3.UP * 0.25); await w(0.15)
		if p.target.get("id", 0) == D.id: return true
	return false
func _ready():
	await get_tree().process_frame; main.hero = Hero.new({}); main._do_host(); await w(0.2); Net.cloud = 3; Net.start_expedition(1001, 0.6); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; p._safe = 1e6; await w(1.0); g.enemies.director.set_physics_process(false); g.enemies.sims.clear(); g.enemies.nests.clear(); g.enemies.zombies.men.clear(); p.torch_on = true; await w(4.0 if dev.a.has("foto") else 0.1)
	ok("si parte a mani nude", p.item() == "fist" and p.count("machete") == 0 and p.gun() == "" and p.melee() == "fist", p.item()); ok("le mani non stanno nello zaino", p.bag.st.all(func(s): return s.k != "fist"))
	await pic("pugni"); var f = Vector3(-sin(p.yaw), 0, -cos(p.yaw))
	var z = g.enemies.zombies._rise(g.enemies.raiders.ground(p.global_position + f * 1.5 + Vector3.UP * 0.5), 0.0); z.stun = 1e6; z.hp = 35.0; await w(0.4); await aim(z.pos + Vector3.UP * 1.1); print("bersaglio ", z.pos.distance_to(p.global_position), " ", g.enemies.aimed(p.cam.global_position, -p.cam.global_basis.z, 2.2)); var n = 0
	while g.enemies.zombies.men.has(z.id) and n < 8: n += 1; await tap("use"); await w(0.06 if n == 1 else 0.6); if n == 1: await pic("pugno"); await w(0.5)
	ok("due pugni al piu' debole", n == 2, n); g.enemies.zombies.men.clear(); await w(0.3)
	# cerca una vena spostandosi nella grotta
	var D = find_vein(); var tot = 0; var i = 0
	while (D.is_empty() or not await stand(D)) and i < 40:
		if not D.is_empty(): Net.opened[D.id] = true
		var U = g.gen.rooms + g.gen.halls; var u = U[(i * 7 + 3) % U.size()]
		p.global_position = g.gen.drop((u.pos if u is Dictionary else u) + Vector3.UP, 30.0) + Vector3.UP * 0.2; p.velocity = Vector3.ZERO; i += 1; g.world.focus = p.global_position; var wt = 0
		while not g.world.area_loaded(p.global_position) and wt < 2000: await get_tree().process_frame; wt += 1
		await w(0.9); D = find_vein()
	ok("ci sono vene", not D.is_empty() and p.target.get("vein", false), [i, D.get("kind", "")]); if D.is_empty(): print("FALLITI ", fails); get_tree().quit(); return
	print("vene caricate: ", g.world.digs.values().map(func(l): return l.filter(func(x): return Bal.VEIN_KINDS.has(x.kind)).size()).reduce(func(a, b): return a + b, 0), " su ", g.world.digs.size(), " blocchi")
	ok("dice che serve il piccone", p.target.text == "Serve il piccone", p.target.text); await pic("vena")
	for j in 5: await tap("use"); await w(0.55)
	ok("a pugni la vena resiste", not Net.opened.has(D.id) and not p._dug.has(D.id)); p.bag.add("machete", 1); p._select(Bal.HAND_ITEMS.find("machete")); await w(0.5); for j in 3: await tap("use"); await w(0.7)
	ok("anche al machete", not Net.opened.has(D.id))
	p.bag = Bag.new(3); p.bag.add("wood", 2); p.bag.add("metal", 3); var ri = Bal.RECIPES.find_custom(func(r): return r.out == "pickaxe"); ok("ricetta senza schema", ri >= 0 and not "pickaxe" in Bal.SCHEMAS); p.craft(ri); await w(0.3)
	ok("piccone costruito", p.count("pickaxe") == 1 and p.count("metal") == 0 and p.count("wood") == 0, p.bag.data()); p._select(Bal.HAND_ITEMS.find("fist")); await w(0.4); p.stamina = 100; await aim(D.pos + Vector3.UP * 0.25)
	var xp0 = main.hero.d.get("xp", {}).duplicate(); var hit = 0
	while not Net.opened.has(D.id) and hit < 8:
		hit += 1; p.stamina = 100; await aim(D.pts[mini(D.pts.size() - 1, ceili(D.pts.size() * D.get("gone", 0.0)) + 1)]); await tap("use"); await w(1.1)
		if hit == 1: ok("il piccone esce da solo", p.item() == "pickaxe", p.item()); await pic("scavo")
	await w(0.6); var got = {}; for s in p.bag.st: if s.k != "pickaxe": got[s.k] = s.n
	ok("la vena si apre in 3-4 colpi", hit == D.hp, [hit, D.hp]); ok("e da' il suo minerale", got.size() == 1 and got.keys()[0] == {"v_iron": "metal", "v_salt": "powder", "v_gem": "exotic"}[D.kind], [D.kind, got]); ok("il piccone si consuma", p.bag.uses("pickaxe") == 60 - hit, p.bag.uses("pickaxe"))
	print("FALLITI ", fails); get_tree().quit()
