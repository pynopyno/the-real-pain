extends "res://tests/magia.gd"
## La moneta sugli oggetti chiesti da contratti e storia: mirino, raccolto, zaino, deposito, vendita. --foto=1 (in finestra)
func _ready():
	await get_tree().process_frame; var foto = dev.a.has("foto")
	main._set_hero(Hero.create("Prova", "guerriero")); main.profile.credits = 200; main.profile.story = 1; main.profile.jobs = [{"id": "x", "who": "Casa Vermeil", "text": "", "kind": "bring", "what": "meat", "n": 2, "have": 0, "cr": 30, "gift": {}}, {"id": "y", "who": "Casa Vermeil", "text": "", "kind": "kill", "what": "spider", "n": 5, "have": 0, "cr": 30, "gift": {}}]
	ok("storia e contratto", Camp.asked("cloth") and Camp.asked("meat")); ok("il resto no", not Camp.asked("wood") and not Camp.asked("spider") and not Camp.asked("L3"))
	main.profile.stash = [["cloth", 4, -1.0], ["wood", 5, -1.0], ["meat", 1, -1.0], ["L2", 1, -1.0]]; main._do_host(); await w(0.4)
	for k in ["stash", "shop"]:
		main.camp_ui.open(k); await w(0.3); var T = main.ui.find_children("*", "", true, false).filter(func(x): return x is CampUi.Tile and x.k == "cloth"); ok("casella: " + k, not T.is_empty())
		T[0].mouse_entered.emit(); ok("lo dice anche a parole", main.camp_ui._info.text.contains("Chiesto da una missione"), main.camp_ui._info.text); if foto: await pic("moneta_" + k)
	Net.cloud = 3; Net.start_expedition(1001, 0.4); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; p._safe = 1e6; g.hud._intro = 0.0; for x in [g.enemies, g.enemies.director, g.enemies.zombies, g.enemies.raiders]: x.set_physics_process(false)
	await w(1); p.bag.grow(1); p.add_item("cloth", 3); p.add_item("wood", 3); g.hud.got({"cloth": 3, "wood": 3})
	var at = g.gen.drop(p.global_position + p.global_basis * Vector3(0, 1, -1.4), 5.0); Net.place("drop", {"pos": at, "items": {"meat": 2}, "dur": {}}); await w(0.3); await aim(at + Vector3.UP * 0.1); await w(0.3)
	ok("mirata", p.target.get("type", "") == "drop", p.target); if foto: await pic("moneta_mira")
	g.hud.ui.toggle(); await w(0.4); ok("zaino aperto", g.menu_open); if foto: await pic("moneta_zaino")
	main.profile.jobs = []; ok("consegnato: niente moneta", not Camp.asked("meat") and Camp.asked("cloth"))
	print("FALLITI ", fails); get_tree().quit()
