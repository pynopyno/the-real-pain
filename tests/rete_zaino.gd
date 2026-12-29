extends "res://tests/meccaniche.gd"
## Due processi, --ruolo=host|ospite: schiuma, borsa, oggetti a terra, mucchi, lampada, rampino e zaino del morto passano in rete.
func things(kind): return Net.objs.keys().filter(func(i): return Net.objs[i].kind == kind)
func until(f, s = 12.0):
	var t = 0.0
	while t < s and not f.call(): await get_tree().physics_frame; t += 1.0/60
	return f.call()
func quiet():
	g.enemies.zombies.set_physics_process(false); g.enemies.set_physics_process(false); g.enemies.director.set_physics_process(false); g.enemies.raiders.set_physics_process(false)
func _ready():
	var H = dev.a.get("ruolo","host") == "host"
	if H:
		await get_tree().process_frame; main._do_host(); Net.start_expedition(1001, 0.2); g = main.game
		while g.loading(): await get_tree().process_frame
		p = g.player; quiet(); while Net.players.size() < 2: await get_tree().process_frame
		ok("H vede la schiuma dell'ospite", await until(func(): return things("foam").size() == 1 and g.gen.foams.size() == 1, 40))
		if not things("foam").is_empty():
			Net.hit_foam(things("foam")[0], 60); await w(0.3); for i in 4: Net.hit_foam(things("foam")[0] if not things("foam").is_empty() else 0, 200)
		ok("H vede la borsa", await until(func(): return things("bag").size() == 1)); await w(0.5); Net.take(things("bag")[0])
		ok("H prende la borsa piena", await until(func(): return p.sack != null and p.sack.count("metal") == 5 and p.sack.uses("club") == 4), p.sack.data() if p.sack else "")
		ok("H vede il mucchio frugato", await until(func(): return Net.opened.has(Bal.HEAP + 1)))
		ok("H vede rampino e corda", await until(func(): return things("rope").size() == 1 and things("piton").size() == 1)); ok("H vede la lampada", await until(func(): return g.lamps.size() == 1))
		ok("H trova lo zaino del morto", await until(func(): return things("bag").size() >= 1)); print("H FALLITI ", fails); await w(1); get_tree().quit(); return
	await get_tree().create_timer(1.0).timeout; main._do_join("127.0.0.1")
	while main.game == null: await get_tree().process_frame
	g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; await w(1); print("C mucchi ", g.gen.piles.size(), " firma ", hash(g.gen.piles))
	Net.place("foam", {"pos": p.chest() + Vector3.UP * 3.5}); ok("C schiuma", await until(func(): return g.gen.foams.size() == 1)); ok("C la schiuma sfondata dall'host sparisce", await until(func(): return g.gen.foams.is_empty()))
	p.sack = Bag.new(10); p.sack.add("metal", 5); p.sack.add("club", 1, 4); p.put_down(); ok("C borsa a terra", await until(func(): return things("bag").size() == 1)); ok("C borsa presa dall'host", await until(func(): return things("bag").is_empty()))
	p.toss("cloth", 3); ok("C oggetto a terra", await until(func(): return things("drop").size() == 1)); var c0 = p.count("cloth"); Net.take(things("drop")[0]); ok("C lo riprende", await until(func(): return p.count("cloth") == c0 + 3))
	Net.open_cache(Bal.HEAP + 1); ok("C fruga", await until(func(): return Net.opened.has(Bal.HEAP + 1)))
	Net.place("hook", {"pos": p.chest() + Vector3.UP * 6, "n": Vector3.DOWN}); Net.place("lamp", {"pos": p.global_position}); await w(2)
	p.bag.grow(1); p.damage(9999, "prova"); await w(2); print("C FALLITI ", fails); await w(3); get_tree().quit()
