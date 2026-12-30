extends "res://tests/rete_zaino.gd"
## Due processi, --ruolo=host|ospite: il falo' dell'ospite scalda tutti e due, la zampa del ragno cade, il fuoco si spegne ovunque.
func _ready():
	var H = dev.a.get("ruolo","host") == "host"
	if H:
		await get_tree().process_frame; main.hero = Hero.new({}); main._do_host(); Net.start_expedition(1001, 0.2); g = main.game
		while g.loading(): await get_tree().process_frame
		p = g.player; quiet(); while Net.players.size() < 2: await get_tree().process_frame
		ok("H vede il falo' dell'ospite", await until(func(): return g.fires.size() == 1 and things("fire").size() == 1, 40))
		p.global_position = g.fires.values()[0] + Vector3(1.2, 0.2, 0); p.bag.grow(2); p.add_item("meat", 2); ok("H ci cucina", p.can_cook()); p.add_item("pan", 1); p.add_item("bowl", 1); var U = g.hud.cook; U.open(); U.add("meat"); U.add("meat"); U.boil(); await w(3.5); ok("H arrosto", p.count("panful") == 1 and U.portion() and p.count("dish") == 1); U.close()
		Net.drop_items(p.global_position + Vector3(4, 0, 0), {"leg": 2}); await w(3.0)
		Net.objs[things("fire")[0]].data.t0 -= Bal.FIRE_LIFE + 5; ok("H si spegne", await until(func(): return g.fires.is_empty())); print("H FALLITI ", fails); await w(3); get_tree().quit(); return
	await get_tree().create_timer(1.0).timeout; main.hero = Hero.new({}); main._do_join("127.0.0.1")
	while main.game == null: await get_tree().process_frame
	g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; await w(1); ok("C borraccia piena", p.sips() == 4 and p.hunger > 95)
	p.add_item("fire", 1); p._select(Bal.HAND_ITEMS.find("fire")); await w(0.5); p._use(); ok("C falo' posato", await until(func(): return g.fires.size() == 1) and p.count("fire") == 0)
	ok("C zampe a terra", await until(func(): return things("drop").any(func(k): return Net.objs[k].data.items.has("leg"))), Net.objs); p.global_position = Net.objs[things("drop")[0]].data.pos + Vector3.UP * 0.2; ok("C le prende passandoci sopra", await until(func(): return p.count("leg") == 2))
	ok("C si spegne", await until(func(): return g.fires.is_empty() and g.lamps.is_empty())); print("C FALLITI ", fails); await w(0.5); get_tree().quit()
