extends "res://tests/rete_zaino.gd"
## Due processi, --ruolo=host|ospite: ognuno vede la razza dell'altro, anche dopo un cambio al campo.
func _ready():
	var H = dev.a.get("ruolo","host") == "host"
	if H:
		await get_tree().process_frame; main._set_hero(Hero.create("Uno", "medico", "troll")); main._do_host(); while Net.players.size() < 2: await get_tree().process_frame
		var o = Net.players.keys().filter(func(i): return i != 1)[0]; ok("H vede il goblino", Net.race(o).name == "Goblino"); ok("H poi l'uomo talpa", await until(func(): return Net.race(o).name == "Uomo talpa", 20)); Net.start_expedition(1001, 0.2); g = main.game
		while g.loading(): await get_tree().process_frame
		p = g.player; quiet(); ok("H avatar basso", await until(func(): return g._avatars.has(o) and is_equal_approx(g._avatars[o]._man.size, Hero.RACES.talpa.size), 40)); print("H FALLITI ", fails); await w(6); get_tree().quit(); return
	await get_tree().create_timer(1.0).timeout; main._set_hero(Hero.create("Due", "bardo", "goblino")); main._do_join("127.0.0.1")
	ok("C dentro", await until(func(): return Net.players.size() == 2, 20)); ok("C vede il troll", Net.race(1).name == "Troll"); await w(2); main._set_hero(Hero.create("Tre", "bardo", "talpa")); main._new_ready()
	while main.game == null: await get_tree().process_frame
	g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; ok("C avatar grande", await until(func(): return g._avatars.has(1) and g._avatars[1]._man.size > 1.05, 20)); print("C FALLITI ", fails); await w(2); get_tree().quit()
