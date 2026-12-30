extends "res://tests/rete_zaino.gd"
## Due processi, --ruolo=host|ospite: la pozza cala per tutti, la pentola posata da uno serve l'altro, e l'ultima porzione e' di uno solo.
func pots(): return things("pot")
func _ready():
	var H = dev.a.get("ruolo","host") == "host"
	if H:
		await get_tree().process_frame; main.hero = Hero.new({}); main._do_host(); Net.start_expedition(1001, 0.3); g = main.game
		while g.loading(): await get_tree().process_frame
		p = g.player; quiet(); p.bag.grow(4); p.add_item("vial", 1); g.liquids.dip(0); await w(0.4); ok("H un quarto prima che arrivi l'altro", p.count(g.gen.liquids[0].k) == 1)
		while Net.players.size() < 2: await get_tree().process_frame
		var d = Cook.pack("pot", ["meat", "fungus", "water"], 12); Net.place("pot", {"pos": p.global_position + Vector3(0.6, 0.1, 0), "k": "potful", "d": d})
		ok("H l'ospite si e' servito", await until(func(): return pots().size() == 1 and Cook.portions(Net.objs[pots()[0]].data.d) == 2, 40), Net.objs)
		p.add_item("bowl", 2); g.liquids.serve(pots()[0]); ok("H anche l'host", await until(func(): return p.count("dish") == 1)); 
		ok("H finita, resta la pentola", await until(func(): return Net.objs[pots()[0]].data.k == "pot", 20)); g.liquids.serve(pots()[0]); await w(0.5); ok("H dalla vuota niente, e la ciotola resta", p.count("dish") == 1 and p.count("bowl") == 1)
		ok("H l'ospite la riprende", await until(func(): return pots().is_empty(), 20)); ok("H vede la pozza calata", g.liquids.left(0) == g.gen.liquids[0].full - 2, g.liquids.left(0))
		print("H FALLITI ", fails); await w(2); get_tree().quit(); return
	await get_tree().create_timer(1.0).timeout; main.hero = Hero.new({}); main._do_join("127.0.0.1")
	while main.game == null: await get_tree().process_frame
	g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; await w(1); p.bag.grow(4); ok("C la pozza e' gia' a meno uno", g.liquids.left(0) == g.gen.liquids[0].full - 1, g.liquids.left(0))
	p.add_item("vial", 1); g.liquids.dip(0); ok("C il suo quarto", await until(func(): return p.count(g.gen.liquids[0].k) == 1) and p.count("vial") == 0)
	ok("C vede la pentola", await until(func(): return pots().size() == 1, 20)); var id = pots()[0]; ok("C sa cosa c'e' dentro", Cook.list(Net.objs[id].data.d) == ["meat", "fungus", "water"] and Cook.level(Net.objs[id].data.d) == 12, Net.objs[id].data)
	p.add_item("bowl", 3); g.liquids.serve(id); await w(0.5); g.liquids.serve(id); ok("C due porzioni", await until(func(): return p.count("dish") == 2) and p.count("bowl") == 1 and Cook.level(p.bag.first("dish").d) == 12)
	ok("C l'host ha preso la sua", await until(func(): return Cook.portions(Net.objs[id].data.d) == 1, 20)); g.liquids.serve(id); Net.serve(id); await w(0.8); ok("C l'ultima una volta sola: la seconda ciotola torna", p.count("dish") == 3 and p.count("bowl") == 1, [p.count("dish"), p.count("bowl")])
	await w(1.5); Net.take(id); ok("C ripresa vuota", await until(func(): return p.count("pot") == 1)); print("C FALLITI ", fails); await w(1.5); get_tree().quit()
