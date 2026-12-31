extends "res://tests/rete_zaino.gd"
## Due processi: l'ospite impugna un'ascia posata dall'host e si mette in spalla il suo zaino, l'host lo vede.
func press(): p.bot = {"x": 1, "tap_interact": true, "interact": true}; await w(1.0); p.bot = {"x": 1}; await w(0.6)
func look(id): await aim(Net.objs[id].data.pos + Vector3.UP * 0.1); await w(0.4)
func _ready():
	var H = dev.a.get("ruolo","host") == "host"
	if H:
		await get_tree().process_frame; main.hero = Hero.new({}); main._do_host(); Net.start_expedition(1001, 0.2); g = main.game
		while g.loading(): await get_tree().process_frame
		p = g.player; quiet(); p._safe = 1e6; while Net.players.size() < 2: await get_tree().process_frame
		p.global_position = g.gen.start_pos + Vector3(0, 0.3, 4.0); await w(2)
		var at = g.gen.drop(g.gen.start_pos + Vector3(1.2, 1.0, 0)); Net.place("drop", {"pos": at + Vector3.UP * 0.03, "items": {"axe2": 1}, "dur": {"axe2": 17}})
		while Net.states.keys().filter(func(i): return i != 1).is_empty(): await get_tree().process_frame      # l'ospite puo' metterci di piu' a caricare
		var o = Net.states.keys().filter(func(i): return i != 1)[0]
		ok("H gli vede l'ascia in mano", await until(func(): return Net.states[o][5] == "axe2", 40), Net.states[o][5]); ok("H non e' piu' a terra", things("drop").is_empty())
		var b = Bag.new(3); b.add("rope", 1); Net.place("bag", {"pos": at + Vector3.UP * 0.02, "bag": b.data(), "name": "Zaino di prova"})
		ok("H resta a terra lo zaino dell'ospite", await until(func(): return things("bag").size() == 1 and int(Net.objs[things("bag")[0]].data.bag[0]) == 1, 40), things("bag").size())
		print("H FALLITI ", fails); await w(3); get_tree().quit(); return
	await get_tree().create_timer(1.0).timeout; main.hero = Hero.new({}); main._do_join("127.0.0.1")
	while main.game == null: await get_tree().process_frame
	g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; p._safe = 1e6; await w(1); p.bag = Bag.new(1, p.gear.belts()); while p.bag.add("metal", 6) == 0: pass
	p.global_position = g.gen.start_pos + Vector3(0, 0.3, 0)
	ok("C vede l'ascia a terra", await until(func(): return things("drop").size() == 1, 40)); await look(things("drop")[0]); await press()
	ok("C impugnata a zaino pieno, con la sua usura", p.item() == "axe2" and p.bag.held().get("k", "") == "axe2" and p.bag.uses("axe2") == 17, [p.item(), p.bag.held()])
	ok("C vede lo zaino", await until(func(): return things("bag").size() == 1, 40)); await look(things("bag")[0]); await press()
	ok("C in spalla quello nuovo, l'ascia resta in mano", p.bag.kind == 3 and p.count("rope") == 1 and p.item() == "axe2" and p.count("axe2") == 1, [p.bag.kind, p.item(), p.bag.data()])
	print("C FALLITI ", fails); await w(1); get_tree().quit()
