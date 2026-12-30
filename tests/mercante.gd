extends "res://tests/magia.gd"
## Partenza uguale per tutti e mercante nella grotta (0.37).
func _ready():
	await get_tree().process_frame; var foto = dev.a.has("foto")
	var h = Hero.create("A", "medico", "troll"); ok("stesso preset, stessi attributi", h.at == Hero.create("B", "medico", "umano").at and h.at.values().reduce(func(a, b): return a + b) == Hero.BASE * Hero.ATTR.size() + 8, h.at)
	main._new.job = "bardo"; main._create(main._to_menu); await w(0.4); ok("niente piu' e meno", not main.ui.find_children("*", "Button", true, false).any(func(b): return b.text in ["+", "−"])); if foto: await pic("crea")
	main._set_hero(Hero.create("Prova", "bardo")); main.profile.credits = 500; main.profile.up = {}; main._do_host(); await w(0.4)
	var v = main.ui.find_children("*", "", true, false).filter(func(x): return x is PackView); ok("si vede lo zaino", v.size() == 1 and v[0].bag.count("lute") == 1 and v[0].bag.count("piton") == 18, v.size()); if foto: await pic("campo1")
	for i in 7:
		Net.players[50 + i] = Net._new_player("Compagno %d" % i, main.COLORS[i % 6], i % 4); Net.players[50 + i].pack = {"job": "Troll guerriero", "lv": 12, "belts": 3 if i % 2 else 1, "bag": v[0].bag.data() if i % 2 == 0 else Bag.new(5).data()}
	main._lobby(); await w(0.4); if foto: await pic("campo8")
	ok("in otto ci sta", main.ui.find_children("*", "", true, false).filter(func(x): return x is PackView).all(func(x): return x.get_global_rect().end.y <= main.ui.size.y), main.ui.find_children("*", "", true, false).filter(func(x): return x is PackView).map(func(x): return x.get_global_rect().end.y).max())
	for i in 7: Net.players.erase(50 + i)
	Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1001")), 0.5); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; p._safe = 1e6; g.hud._intro = 0.0; for x in [g.enemies, g.enemies.director, g.enemies.zombies, g.enemies.raiders]: x.set_physics_process(false)
	await w(1); var B = g.bottega; ok("mercanti", B.spots.size() >= 1, B.spots); if B.spots.is_empty(): get_tree().quit(); return
	var s = B.spots[0]; var f = Vector3(-sin(s.yaw), 0, -cos(s.yaw)); await put(g.gen.drop(s.pos + f * 2.2 + Vector3.UP) + Vector3.UP * 0.1); await aim(s.pos + Vector3.UP * 1.0); await w(0.3); ok("si vede e si parla", p.target.get("type", "") == "shop", p.target); if foto: await pic("mercante")
	await tap("interact"); await w(0.4); var U = main.camp_ui; ok("banco aperto", U.stall != null and g.menu_open); if foto: await pic("banco")
	var c0 = int(main.profile.credits); var n0 = p.count("bandage"); U._take(p, "bandage", 1); ok("compra nello zaino", p.count("bandage") == n0 + 1 and main.profile.credits < c0, main.profile.credits)
	p.bag.grow(5); p.add_item("L2", 1); var S = p.bag.st.filter(func(x): return x.k == "L2")[0]; var pay = main.camp.cave_worth("L2"); c0 = int(main.profile.credits); U._give(p.bag, S, pay); ok("vende a meno che al campo", p.count("L2") == 0 and int(main.profile.credits) == c0 + pay and pay < main.camp.worth("L2") and pay > 0, [pay, main.camp.worth("L2")])
	p.add_item("odd_relic", 1); U._ask(p, p.bag, p.bag.st.filter(func(x): return x.k == "odd_relic")[0]); ok("dice cos'e'", p.count("odd_relic") == 0)
	U.cave(0); await w(0.3); ok("riaperto", U.stall != null); U.leave(); await w(0.2); ok("chiuso", U.stall == null and not g.menu_open); U.cave(0); p._safe = 0.0; p.damage(9999, "prova"); await w(0.3); ok("da morto si chiude", U.stall == null)
	print("FALLITI ", fails); get_tree().quit()
