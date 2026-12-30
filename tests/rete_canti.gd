extends "res://tests/rete_zaino.gd"
## Due processi: lo zaino di partenza degli altri si vede al campo, il canto del Bardo arriva al compagno vicino e non a quello lontano.
func _ready():
	var H = dev.a.get("ruolo","host") == "host"
	if H:
		await get_tree().process_frame; main.hero = Hero.new(Hero.create("Uno", "medico")); main._do_host(); while Net.players.size() < 2: await get_tree().process_frame
		var o = Net.players.keys().filter(func(i): return i != 1)[0]; ok("H vede lo zaino del bardo", await until(func(): return Bag.from(Net.players[o].get("pack", {}).get("bag", [0])).count("lute") == 1)); await w(1.5)
		Net.cloud = 3; Net.start_expedition(1001, 0.2); g = main.game
		while g.loading(): await get_tree().process_frame
		p = g.player; quiet(); p.global_position = g.gen.start_pos + Vector3(0, 0.3, 1.5); var d0 = p.hero.v("gun_dmg")
		ok("H sente il canto", await until(func(): return p.songs.has("s_war"), 50), p.songs); ok("H spara piu' forte", p.hero.v("gun_dmg") > d0 + 0.16, p.hero.v("gun_dmg") - d0)
		p.global_position = g.gen.start_pos + Vector3(0, 60, 0); p.set_physics_process(false); p.songs = g.magic.heard(p); ok("H lontano non lo sente", p.songs.is_empty(), p.songs)
		print("H FALLITI ", fails); await w(3); get_tree().quit(); return
	await get_tree().create_timer(1.0).timeout; main.hero = Hero.new(Hero.create("Due", "bardo")); main._do_join("127.0.0.1")
	ok("C vede lo zaino del medico", await until(func(): return Net.players.has(1) and Bag.from(Net.players[1].get("pack", {}).get("bag", [0])).count("serum") == 1, 30))
	while main.game == null: await get_tree().process_frame
	g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; await w(3); p.global_position = g.gen.start_pos + Vector3(0, 0.3, -1.0); await w(1); p._select(Bal.HAND_ITEMS.find("s_war")); await w(0.3); p._blow_t = 0; var x0 = p.hero.d.m.canto[1]; g.magic.sing(p, "s_war"); await w(0.5)
	ok("C canta, e in compagnia impara di piu'", p.songs.has("s_war") and p.hero.d.m.canto[1] - x0 >= 11, p.hero.d.m.canto)
	print("C FALLITI ", fails); await w(6); get_tree().quit()
