extends "res://tests/rete_zaino.gd"
## Due processi, --ruolo=host|ospite: le uccisioni contano per tutti, si torna insieme e ognuno ha il suo deposito.
func job(): return [{"id": "x", "who": "", "text": "", "kind": "kill", "what": "zombie", "n": 2, "have": 0, "cr": 50, "gift": {}}]
func _ready():
	var H = dev.a.get("ruolo", "host") == "host"; var n = "H" if H else "C"
	await get_tree().process_frame; main.profile.stash = []; main.profile.jobs = job(); main.profile.day = 5; main.profile.taken = []; main._set_hero(Hero.create("Prova", "medico"))
	if H: main._do_host(); Net.start_expedition(1001, 0.2)
	else: await get_tree().create_timer(3.0).timeout; main._do_join("127.0.0.1")
	while main.game == null: await get_tree().process_frame
	g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; quiet(); while Net.players.size() < 2: await get_tree().process_frame
	if H:
		await w(5.0); Net.send_effect("zombie_die", [-3]); Net.send_effect("zombie_die", [-4])
	ok(n + " i due zombie contano", await until(func(): return int(main.profile.jobs[0].have) == 2, 40))
	p.add_item("L0" if H else "L3", 1); await w(1.0); g.teleport_home(); await w(0.3); ok(n + " il suo tesoro", main.camp.count("L0" if H else "L3") == 1 and main.camp.count("L3" if H else "L0") == 0)
	ok(n + " di nuovo al campo, bacheca nuova", await until(func(): return main.ui != null and main.ui.name == "Lobby" and int(main.profile.day) == 6, 14)); main.camp_ui.open("stash"); await w(1.0)
	if H: await w(2.0); Net.start_expedition(1002, 0.2)
	ok(n + " dal deposito alla spedizione", await until(func(): return main.game != null and main.game != g, 12)); print(n + " FALLITI ", fails); await w(2); get_tree().quit()
