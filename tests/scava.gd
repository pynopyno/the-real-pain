extends "res://tests/meccaniche.gd"
## Scavare la spazzatura (solo a colpi, col click) e cadaveri che cadono distesi.
func tot(): return p.bag.st.reduce(func(n, s): return n + (s.n if s.k in Bal.JUNK else 0), 0)
func _ready():
	await get_tree().process_frame; main._do_host(); Net.start_expedition(int(dev.a.get("seed","1001")), 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; var W = g.world; g.enemies.zombies.set_physics_process(false); g.enemies.set_physics_process(false); g.enemies.raiders.set_physics_process(false); g.enemies.director.set_physics_process(false); await w(2)
	var all = []; for k in W.digs: all += W.digs[k]
	var ids = {}; for d in all: ids[d.id] = 1
	print("  cumuli attorno ", all.size(), " firma ", hash(ids.keys().map(func(x): return x).reduce(func(a, b): return a ^ b))); ok("numeri tutti diversi", ids.size() == all.size() and all.size() > 4)
	all = all.filter(func(d): return d.pile < 0 and g.gen.sdf(d.pos + Vector3.UP * 1.4) < -0.6); all.sort_custom(func(a, b): return a.pos.distance_to(p.global_position) < b.pos.distance_to(p.global_position))
	var held = 0; var hit = 0; var seen = 0; var one = true; var got = {}
	for d in all.slice(0, 24):
		if Net.opened.has(d.id): continue
		await put(g.gen.drop(d.pos + Vector3(0.9, 1.0, 0)) + Vector3.UP * 0.2); p.bag = Bag.new(3); p.bag.add("pipe", 1); p._select(Bal.HAND_ITEMS.find("pipe")); await aim(d.pos + Vector3.UP * 0.1); await w(0.2)
		if p.target.get("type", "") != "dig": continue
		seen += 1; var id = p.target.id
		if seen % 2:
			p.bot = {"interact": true}; await w(2.9); p.bot = {"x": 1}; one = one and not Net.opened.has(id)
			for i in 3: await tap("use"); await w(0.7)
			held += int(Net.opened.has(id))
		else:
			for i in 3: await tap("melee"); await w(0.7)
			hit += int(Net.opened.has(id))
		one = one and tot() == 1; for s in p.bag.st: got[s.k] = got.get(s.k, 0) + s.n
		await w(0.2); one = one and p.target.get("id", 0) != id
	ok("cumuli mirati", seen >= 3, seen); ok("E non basta, col click e con V si'", held + hit == seen and held > 0 and hit > 0, [held, hit]); ok("sempre un materiale solo, una volta sola", one, got)
	# mucchio grande: tre colpi danno il frugato piu' uno
	for i in g.gen.piles.size():
		var q = g.gen.piles[i]; await put(q + Vector3(0.6, 0.3, 0)); p.bag = Bag.new(3); p.bag.add("pipe", 1); p._select(Bal.HAND_ITEMS.find("pipe")); await aim(q + Vector3.UP * 0.2); await w(0.2)
		if p.target.get("type", "") != "heap": continue
		var n = 0; for k in g.heap_loot(i): if k in Bal.JUNK: n += g.heap_loot(i)[k]
		var id = p.target.dig; await tap("interact"); ok("E non fruga piu'", tot() == 0); for j in 3: await tap("use"); await w(0.7)
		ok("mucchio a colpi: frugato e scavato", id != 0 and Net.opened.has(id) and Net.opened.has(Bal.HEAP + i) and tot() == n + 1, [tot(), n]); break
	# un blocco che si ricarica resta pulito
	var id0 = Net.opened.keys().filter(func(x): return x >= Bal.DIG)[0]; ok("resta in rete", Net.opened.has(id0))
	var n0 = g.get_children(); Net.send_effect("corpse", [g.gen.drop(p.global_position + Vector3.UP), Raiders.COAT, 1, 0.5]); await get_tree().process_frame
	var b = g.get_children().filter(func(x): return not x in n0 and x.get_child_count() > 0 and x.get_child(0) is Body)[0].get_child(0)
	var head = func(): return (b._to.affine_inverse() * b._at("Head")).y
	var h0 = head.call(); await w(2); var hip = b.get_child(0).position + b._to.affine_inverse() * b._at("Hips"); ok("il cadavere cade e resta steso", h0 > 1.0 and head.call() < 0.4, [h0, head.call()]); ok("steso dove e' morto", Vector2(hip.x, hip.z).length() < 0.15, hip)
	print("FALLITI ", fails); get_tree().quit()
