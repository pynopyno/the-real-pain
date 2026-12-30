extends "res://tests/meccaniche.gd"
## Crediti, migliorie, schemi, ventaglio di G e Q; con --semi=n conta tane di boss e schemi su piu' caverne.
func hold(k, s): p.bot = {"x": 1, "tap_" + k: true, k: true}; await w(s)
func _ready():
	await get_tree().process_frame; main.save(); main.profile.up = {}; main.profile.know = []; main.profile.trophies = [0, 0, 0]; main.profile.credits = 0; main.profile.kit = {"piton": 18, "rope": 1, "ration": 2, "bandage": 1}; Bag.pockets = 0
	ok("senza crediti non si compra", not main.can_buy("points")); main.profile.credits = 5000; main.buy("points"); ok("punti", main.points() == 80 and main.profile.credits == 4850, main.profile.credits)
	for i in 5: main.buy("points")
	ok("l'ultimo livello vuole il trofeo", main.up("points") == 3); main.profile.trophies[1] = 1; main.buy("points"); ok("col trofeo si", main.up("points") == 4 and main.profile.trophies[1] == 0 and not main.can_buy("points"))
	var c0 = Bag.new(0).cells.size(); main.buy("pockets"); ok("tasche piu' grandi", c0 == 12 and Bag.new(0).cells.size() == 15 and Bag.new(3).cells.size() == Bag.new(3).cells.keys().size() and Bag.new(10).cells.size() == 16)
	main.buy("stock"); main.buy("torch"); ok("materiali in partenza", main.kit_fits() and main._kit_list(true).any(func(x): return x.k == "cloth" and x.n == 3))
	var js = JSON.parse_string(JSON.stringify(main.profile)); main.profile.merge(js, true); ok("si rilegge dal file", main.up("points") == 4 and main.up("torch") == 1 and not main.can_buy("points"))
	main._do_host(); main._workshop(); await get_tree().process_frame; ok("officina", main.ui.name == "Officina"); main._lobby(); Net.start_expedition(int(dev.a.get("seed","1001")), 0.5); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; for x in [g.enemies, g.enemies.director, g.enemies.raiders, g.enemies.zombies, g.enemies.bosses]: x.set_physics_process(false)
	await w(1); ok("equipaggiato", p.count("cloth") == 3 and p.count("wood") == 1, p.bag.data()); ok("torcia", is_equal_approx(p.torch_max, maxf(Bal.TORCH_MIN, g.gen.length_of(g.gen.path) * Bal.TORCH_PATH / Bal.TRAVEL_SPEED) * 1.2))
	var ri = func(o): return Bal.RECIPES.find_custom(func(r): return r.out == o)
	p.craft(ri.call("pack")); ok("zaino con tasche larghe", p.bag.kind == 1 and p.bag.cells.size() == 37); p.bag.grow(3); p.bag.add("metal", 12); p.bag.add("cloth", 8); p.bag.add("rubber", 6)
	ok("rampino ignoto", not p.can_craft(ri.call("hook"))); p.craft(ri.call("hook")); ok("non si costruisce", p.count("hook") == 0)
	var ks = range(g.gen.caches.size()).filter(func(i): return g.gen.caches[i].has("schema")); ok("casse con schema", ks.size() >= 1, ks.size()); Net.open_cache(ks[0]); await w(0.2); ok("schema imparato", main.profile.know.size() == 1, main.profile.know)
	for i in Bal.SCHEMAS.size() - 1: main.learn(i * 7)
	ok("li sa tutti", main.profile.know.size() == Bal.SCHEMAS.size() and p.can_craft(ri.call("hook"))); var cr = main.profile.credits; main.learn(3); ok("doppione in crediti", main.profile.credits == cr + Bal.SCHEMA_PAID)
	# ventaglio
	p.bag = Bag.new(3); p.bag.add("machete", 1); p.bag.add("piton", 6); p.bag.add("rope", 1); p.bag.add("ladder", 1); p._select(Bal.HAND_ITEMS.find("machete")); p.slime = 100.0
	await tap("piton"); await w(0.1); ok("Q: picchetti", p.item() == "piton"); await tap("slime"); await w(0.1); ok("G: melma in mano, non lanciata", p.item() == "slime" and p.slime > 99, p.item())
	await tap("use"); await w(0.1); ok("clic: melma lanciata", p.slime < 90, p.slime); p.bag.add("foam", 1); await tap("slime"); await w(0.1); ok("G ancora: schiuma", p.item() == "foam", p.item())
	await hold("piton", 0.4); ok("ventaglio aperto", p.wheel_open()); var y0 = p.yaw; var o = Bal.WHEELS.piton; p.look(Vector2.from_angle(Player.wheel_angle(1, 5)) * 60); ok("punta la corda", p.wheel.pick == "rope" and p.yaw == y0, p.wheel); p.bot = {"x": 1}; await w(0.1); ok("rilascio: corda", p.item() == "rope" and not p.wheel_open())
	await hold("piton", 0.4); p.look(Vector2.from_angle(Player.wheel_angle(3, 5)) * 60); p.bot = {"x": 1}; await w(0.1); ok("cio' che manca non si prende", p.item() == "rope", p.item())
	await hold("slime", 0.4); p.look(Vector2.LEFT.rotated(0.9) * 60); ok("a sinistra la melma", p.wheel.pick == "slime"); p.look(Vector2.from_angle(PI / 2) * 200); ok("in basso annulla", p.wheel.pick == ""); p.bot = {"x": 1}; await w(0.1); ok("annullato", p.item() == "rope")
	for i in o.size(): await hold("piton", 0.3); p.look(Vector2.from_angle(Player.wheel_angle(i, 5)) * 60); ok("opzione " + o[i], p.wheel.pick == o[i]); p.bot = {"x": 1}; await w(0.1)
	print("FALLITI ", fails); get_tree().quit()
