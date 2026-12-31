extends "res://tests/meccaniche.gd"
## Scavare la spazzatura (solo a colpi, col click) e cadaveri che cadono distesi.
func tot(): return p.bag.st.reduce(func(n, s): return n + (s.n if s.k in Bal.JUNK else 0), 0)
func _ready():
	await get_tree().process_frame; main._do_host(); Net.start_expedition(int(dev.a.get("seed","1001")), 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; var W = g.world; g.enemies.zombies.set_physics_process(false); g.enemies.set_physics_process(false); g.enemies.raiders.set_physics_process(false); g.enemies.director.set_physics_process(false); await w(2)
	var all = []; for k in W.digs: all += W.digs[k]
	var ids = {}; var kinds = {}; for d in all: ids[d.id] = 1; kinds[d.kind] = kinds.get(d.kind, 0) + 1
	print("  attorno ", all.size(), " utili ", all.filter(func(d): return d.loot and d.kind != "stone").size(), " firma ", hash(ids.keys().reduce(func(a, b): return a ^ b)), " ", kinds); ok("numeri tutti diversi", ids.size() == all.size() and all.size() > 20); ok("molta varieta'", kinds.size() > 12, kinds.size()); ok("mai piu' di due colpi", all.all(func(d): return d.hp <= 2 or Bal.VEIN_KINDS.has(d.kind)))
	for k in W.digs: for d in W.digs[k]: ok("numero e blocco", W.dig(d.id) == d) if W.dig(d.id) != d else null
	all = all.filter(func(d): return d.pile < 0 and not d.rest and g.gen.sdf(d.pos + Vector3.UP * 1.4) < -0.6); all.sort_custom(func(a, b): return a.pos.distance_to(p.global_position) < b.pos.distance_to(p.global_position))
	var seen = 0; var broke = 0; var right = 0; var stones = 0; var got = {}; var many = {}
	for d in all:
		if Net.opened.has(d.id) or Bal.VEIN_KINDS.has(d.kind) or many.get(d.kind, 0) >= 3 or seen > 34: continue
		await put(g.gen.drop(d.pos + Vector3(0.9, 1.0, 0)) + Vector3.UP * 0.2); p.bag = Bag.new(3); p.bag.add("machete", 1); p._select(Bal.HAND_ITEMS.find("machete")); await aim(d.pos + Vector3.UP * 0.1); await w(0.2)
		if p.target.get("id", 0) != d.id or not p.target.type in ["dig", "stone"]: continue
		many[d.kind] = many.get(d.kind, 0) + 1
		if d.kind == "stone": await tap("interact"); await w(0.2); stones += int(p.count("stone") == 1 and Net.opened.has(d.id)); continue
		seen += 1
		for i in d.hp: await tap("use" if seen % 2 else "melee"); await w(0.7)
		broke += int(Net.opened.has(d.id)); var n = 0; for s in p.bag.st: if s.k != "machete": n += 1; got[s.k] = got.get(s.k, 0) + s.n
		n *= int(not d.kind in ["grass", "moss"] or not (p.count("fiber") or p.count("moss"))); right += int((n > 0) == d.loot)      # dall'erba, ogni tanto, esce una fibra
		if (n > 0) != d.loot: print("   ? ", d.kind, " ", d.loot, " ", p.bag.st)
	ok("rotti nei colpi previsti", seen > 12 and broke == seen, [broke, seen, many]); ok("solo i fortunati danno qualcosa", right == seen, [right, got]); ok("pietre raccolte", stones == many.get("stone", 0), stones)
	for i in g.gen.piles.size():
		var q = g.gen.piles[i]; await put(q + Vector3(0.6, 0.3, 0)); p.bag = Bag.new(3); p.bag.add("machete", 1); p._select(Bal.HAND_ITEMS.find("machete")); await aim(q + Vector3.UP * 0.2); await w(0.2)
		if p.target.get("type", "") != "heap" or p.target.dig == 0: continue
		var id = p.target.dig; await tap("interact"); ok("E non fruga piu'", tot() == 0); for j in 2: await tap("use"); await w(0.7)
		ok("mucchio in due colpi: frugato e scavato", Net.opened.has(id) and Net.opened.has(Bal.HEAP + i) and tot() > 0, tot()); break
	# un blocco che si ricarica resta pulito
	var id0 = Net.opened.keys().filter(func(x): return x >= Bal.DIG)[0]; ok("resta in rete", Net.opened.has(id0))
	var n0 = g.get_children(); Net.send_effect("corpse", [g.gen.drop(p.global_position + Vector3.UP), Raiders.COAT, 1, 0.5]); await get_tree().process_frame
	var b = g.get_children().filter(func(x): return not x in n0 and x.get_child_count() > 0 and x.get_child(0) is Body)[0].get_child(0)
	var head = func(): return (b._to.affine_inverse() * b._at("Head")).y
	var h0 = head.call(); await w(2); var hip = b.get_child(0).position + b._to.affine_inverse() * b._at("Hips"); ok("il cadavere cade e resta steso", h0 > 1.0 and head.call() < 0.4, [h0, head.call()]); ok("steso dove e' morto", Vector2(hip.x, hip.z).length() < 0.15, hip)
	print("FALLITI ", fails); get_tree().quit()
