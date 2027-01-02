extends "res://tests/meccaniche.gd"
## Dove finiscono i mercanti (0.51): solo hall grandi, mai vicino a un vuoto, piu' di prima. --livello=1..5, tre caverne da --seed.
func _ready():
	await get_tree().process_frame; var s0 = int(dev.a.get("seed", "1000")); var L = int(dev.a.get("parte", "1"))
	for s in range(s0, s0 + int(dev.a.get("quante", "1"))):
		var G = CaveGen.new(s, L, Bal.size_of_level(L)); var t = Time.get_ticks_msec(); var B = Bottega.find(G); t = Time.get_ticks_msec() - t; var want = clampi(ceili(G.halls.size() * Bal.SHOPS.x), int(Bal.SHOPS.y), int(Bal.SHOPS.z)) + G.tops.size(); var T = G.tops.size()
		var deep = 0.0; var way = 1e9;
		for b in B:
			for r in [1.0, 2.0, 3.0, 4.0, 5.0, 6.0]: for a in 24:
				var q = b.pos + Vector3.FORWARD.rotated(Vector3.UP, a * TAU / 24) * r + Vector3.UP * (1.0 + r * 0.15)
				if G.sdf(q) < -0.2: deep = maxf(deep, b.pos.y - G.drop(q, 30.0).y)
			way = minf(way, CaveGen._way_off(b.pos + Vector3.UP * 1.5, G._through(G.halls[b.hall], b.hall)))
		print("  seme ", s, " liv ", L, " hall ", G.halls.size(), " mercanti ", B.size(), "/", want, " raggi ", B.map(func(b): return int(G.halls[b.hall].r)), " vuoto piu' fondo entro 6 m %.1f, dal passaggio %.1f, ms %d" % [deep, way, t])
		ok("ce ne sono", B.size() >= mini(2, want) and B.size() >= want - 1, [B.size(), want]); ok("uno a ogni entrata", range(T).all(func(k): return B[k].hall == k and B[k].pos.distance_to(G.rests[k].pos) < 8.0)); ok("nessun vuoto vicino", deep < 2.6, deep); ok("hall grandi", B.slice(T).all(func(b): return G.halls[b.hall].r >= Bal.SHOP_LEAST and b.hall >= T and b.hall < G.fin0())); ok("fuori dai passaggi", way > 1.8, way)
		ok("uguale per tutti", s > s0 or B.map(func(b): return b.pos) == Bottega.find(CaveGen.new(s, L, Bal.size_of_level(L))).map(func(b): return b.pos))
	print("FALLITI ", fails); get_tree().quit()
