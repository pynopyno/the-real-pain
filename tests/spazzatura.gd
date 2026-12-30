extends "res://tests/meccaniche.gd"
## Spazzatura: ogni pezzo che si vede si puo' colpire, il contorno grigio c'e' su tutto cio' che contiene qualcosa e solo li', si parte con posto libero.
func _ready():
	await get_tree().process_frame; var mine = main.profile.hero; Bag.pockets = 0
	ok("niente televisori", not Junk.KINDS.has("tv") and not Junk.ALONE.has("tv")); ok("niente taniche ne' coni", not Junk.KINDS.has("jerry") and not Junk.KINDS.has("cone") and not Junk.ALONE.has("jerry") and not Junk.ALONE.has("cone"))
	for t in Junk.THEMES: for k in t: if not Junk.KINDS.has(k): ok("tipo " + k, false)
	var least := 99
	for r in Hero.RACES: for j in Hero.JOBS:
		main._set_hero(Hero.create("Prova", j, {}, r)); main.profile.kit = {}
		for k in Bal.ITEMS: main.profile.kit[k] = Bal.ITEMS[k].kit
		var pk = main.packed(); var free: int = pk[0].cells.size()
		for c in pk[0].cells: if not pk[0].at(c).is_empty() or pk[0].cells[c] == Bag.BELT: free -= 1
		least = mini(least, free); if free < 1 or not pk[1].is_empty() or pk[0].count("ration") > 0: ok("tasche di %s %s" % [r, j], false, [free, pk[1]])
	print("    caselle libere alla partenza, almeno: ", least)
	ok("si parte con posto", least >= 1); ok("picchetti a dozzine", Bal.ITEMS.piton.stack == 12)
	main._set_hero(Hero.create("Prova", "guerriero")); main._do_host(); await w(0.2); Net.cloud = 3; Net.start_expedition(1001, 0.2)
	g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}
	for s in [g.enemies, g.enemies.zombies, g.enemies.raiders, g.enemies.director]: s.set_physics_process(false)
	await w(1.0)
	var W = g.world; var all := []
	for k in W.digs: all += W.digs[k]
	var pieces := 0; var miss := 0; var wide := 0.0; var empty := 0; var outl := 0; var shown := 0
	for D in all:
		if D.kind == "heap":
			for q in D.pts: wide = maxf(wide, Vector2(q.x - D.pos.x, q.z - D.pos.z).length())
		if D.loot != (not Junk.loot(D).is_empty()) and D.loot: empty += 1
		var o: Vector3 = D.pos + Vector3(0.9, 1.4, 0.4)
		if D.loot and D.pile < 0:
			outl += 1
			for z in g.outline.near(D.pos + Vector3.UP): if z == "d%d" % D.id: shown += 1
		if D.pile >= 0 or D.kind in Junk.PICK: continue
		for q in D.pts:
			pieces += 1; var t = g.find_target(q + (o - q).normalized() * 1.7, -(o - q).normalized(), p)
			if not t.has("dig") and not t.get("type", "") in ["stone", "herb", "heap", "rest", "cache", "drop", "bag"]: miss += 1
	print("    %d oggetti, %d pezzi, mucchio piu' largo %.2f m" % [all.size(), pieces, wide])
	ok("ogni pezzo si colpisce", miss == 0, miss); ok("mucchi raccolti", wide < 1.1, wide)
	ok("cio' che ha il contorno da' qualcosa", empty == 0, empty); ok("tutto cio' che contiene ha il contorno", outl > 0 and shown == outl, [shown, outl])
	main._set_hero(mine); print("FALLITI ", fails); get_tree().quit()
