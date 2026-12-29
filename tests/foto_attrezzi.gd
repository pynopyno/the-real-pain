extends "res://tests/meccaniche.gd"
## Schermate (con finestra): oggetti in mano, schiuma, borsa e lampada a terra, mucchio, voragine.
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.start_expedition(1001, 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; var G = g.gen; g.hud._intro = 0; g.enemies.zombies.set_physics_process(false); g.enemies.set_physics_process(false); g.enemies.director.set_physics_process(false); g.enemies.raiders.set_physics_process(false); await w(0.5)
	p.bag = Bag.new(3); for k in ["foam", "lamp", "hook", "pick", "club", "blade", "serum"]: p.bag.add(k, 1)
	p.sack = Bag.new(10); p.torch_on = true; p.pitch = -0.1; g.hud.visible = false
	for k in ["foam", "lamp", "hook", "pick", "club", "blade", "serum"]: p._select(Bal.HAND_ITEMS.find(k)); await w(0.7); await dev.shot("a_" + k)
	g.hud.visible = true; p.sack = null
	for l in G.links:
		if l.gaps.is_empty() or not l.safe: continue
		var q = l.gaps[0]; var i = 0
		for k in l.pts.size() - 1: if ((l.pts[k] + l.pts[k+1]) * 0.5).distance_to(q) < 1.0: i = k
		var f = l.pts[i+1] - l.pts[i]; f.y = 0; f = f.normalized()
		await put(G.drop(l.pts[i] - f * 3.0) + Vector3.UP * 0.2); await aim(q + Vector3.DOWN * 2); await w(1); await dev.shot("a_voragine")
		var b = l.pts[maxi(i - 1, 0)]; var c = p.chest() - f * 6
		for u in 20: 
			var z = c + f.cross(Vector3.UP) * ((u % 5) - 2) * 1.5 + Vector3.UP * ((u / 5) - 1) * 1.5
			if G.sdf(z) < 0.1: Net.place("foam", {"pos": z}); await w(0.03)
		await aim(c); await w(1.2); await dev.shot("a_schiuma"); break
	await put(G.piles[2] + Vector3(1.6, 0.3, 0)); await aim(G.piles[2] + Vector3.UP * 0.2); Net.place("bag", {"pos": G.drop(G.piles[2] + Vector3(0.2, 1, 1.4)), "bag": Bag.new(10).data(), "name": "Zaino di Prova"}); Net.place("lamp", {"pos": G.drop(G.piles[2] + Vector3(-0.6, 1, -1.2))}); await w(0.8); await dev.shot("a_mucchio")
	get_tree().quit()
