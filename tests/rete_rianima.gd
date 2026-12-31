extends "res://tests/meccaniche.gd"
## Due processi, --ruolo=host|ospite: muore l'ospite e l'host lo rialza con E, poi al contrario.
func until(f, s = 25.0):
	var t = 0.0
	while t < s and not f.call(): await get_tree().physics_frame; t += 1.0/60
	return f.call()
func total(b): return b.st.reduce(func(n, s): return n + s.n, 0)
func bags(): return Net.objs.keys().filter(func(k): return Net.objs[k].kind == "bag")
func help(n, who, steal = false):
	ok(n + " vede il corpo", await until(func(): return Net.body_of(who) != 0 and Net.players[who].status == "dead"))
	var o = Net.objs[Net.body_of(who)].data; await put(o.pos + Vector3(0, 0.3, 1.3)); await aim(o.pos + Vector3.UP * 0.3)
	if steal: ok(n + " vede lo zaino", await until(func(): return bags().size() == 1)); Net.take(bags()[0]); ok(n + " prende lo zaino e se lo mette", await until(func(): return p.bag.kind == 1 and bags().is_empty(), 5)); await aim(o.pos + Vector3.UP * 0.3)
	ok(n + " lo mira", p.target.get("type", "") == "body", p.target); p.bot = {"interact": true}; await w(2); ok(n + " ci vuole tempo", Net.players[who].status == "dead")
	ok(n + " lo rialza", await until(func(): return Net.players[who].status == "cave", 8)); p.bot = {"x": 1}
	ok(n + " non c'e' piu' il corpo", Net.body_of(who) == 0); await w(1.5); ok(n + " lo rivede in piedi", g._avatars.has(who) and g._avatars[who].position.distance_to(o.pos) < 3)
func fall(n, taken):
	p.bag.grow(1); p.bag.add("wood", 60); var b0 = total(p.bag); var c0 = p.count("piton"); p.damage(9999, "prova"); ok(n + " morto", not p.alive)
	ok(n + " rialzato", await until(func(): return p.alive, 40)); await w(0.3); 
	ok(n + " vita", p.hp == Bal.REVIVE_HP, p.hp)
	if taken:
		ok(n + " rialzato senza zaino, con le tasche", p.bag.kind == 0 and not p.bag.st.is_empty() and total(p.bag) <= b0, total(p.bag))
		ok(n + " gli ridanno lo zaino", await until(func(): return bags().size() == 1)); await put(Net.objs[bags()[0]].data.pos + Vector3(0, 0.3, 1.0)); await aim(Net.objs[bags()[0]].data.pos + Vector3.UP * 0.2); await tap("interact"); ok(n + " se lo rimette", await until(func(): return p.bag.kind == 1, 5) and total(p.bag) == b0, [total(p.bag), b0])
	else: ok(n + " zaino", p.bag.kind == 1 and total(p.bag) == b0 and p.count("piton") == c0, [p.count("piton"), c0])
	ok(n + " vista", p.cam.current)
func _ready():
	var H = dev.a.get("ruolo","host") == "host"
	if H:
		await get_tree().process_frame; main._do_host(); Net.start_expedition(1001, 0.2)
	else:
		await get_tree().create_timer(1.0).timeout; main._do_join("127.0.0.1")
	while main.game == null: await get_tree().process_frame
	g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; g.enemies.zombies.set_physics_process(false); g.enemies.set_physics_process(false); g.enemies.director.set_physics_process(false); g.enemies.raiders.set_physics_process(false)
	while Net.players.size() < 2 or Net.states.size() < 2: await get_tree().process_frame
	p.bot = {"x": 1}; await w(2); var other = Net.players.keys().filter(func(i): return i != Net.me())[0]
	# spazzatura: l'ospite scava, l'host vede sparire lo stesso cumulo e non prende niente
	var ids = []; for k in g.world.digs: ids += g.world.digs[k].map(func(d): return d.id)
	if H:
		var b0 = p.bag.data(); ok("H vede scavato lo stesso cumulo", await until(func(): return Net.opened.keys().any(func(i): return i >= Bal.DIG and i in ids))); ok("H non riceve il materiale", p.bag.data() == b0)
	else:
		var d = []; for k in g.world.digs: d += g.world.digs[k].filter(func(x): return x.loot and x.kind != "stone")
		d.sort_custom(func(x, y): return x.pos.distance_to(g.gen.start_pos) < y.pos.distance_to(g.gen.start_pos)); var w0 = p.weight(); Net.open_cache(d[0].id); ok("C scava", await until(func(): return p.weight() > w0))
	await w(2)
	if H: await help("H", other, true); var mine = total(p.bag); p.doff(); ok("H si toglie lo zaino", p.bag.kind == 0 and total(p.bag) <= mine); await w(12); await fall("H", false)
	else: await fall("C", true); await help("C", 1)
	print("H" if H else "C", " FALLITI ", fails); await w(3); get_tree().quit()
