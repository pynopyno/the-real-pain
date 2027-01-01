extends "res://tests/meccaniche.gd"
## Il giocatore vero percorre le vie a piedi con W premuto: dove si ferma, qualcosa lo blocca. --da=0 --quante=6
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1000")), float(dev.a.get("taglia", "0.2"))); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p._safe = 1e6; var G = g.gen; g.enemies.zombies.set_physics_process(false); g.enemies.set_physics_process(false); g.enemies.director.set_physics_process(false); g.enemies.raiders.set_physics_process(false)
	var L = G.links.filter(func(l): return l.kind == "galleria"); var tot = 0.0; var stuck = 0; var jumps = 0; var where = []
	if dev.a.has("settore"):
		L = L.filter(func(l): return l.get("settore","")==dev.a.settore)
		if L.is_empty(): printerr("Settore assente"); get_tree().quit(2); return
	if dev.a.get("carico","0")=="1":
		p.bag.grow(Bag.MAX_PACK)
		for turno in 4:
			p.bag.add("piton",maxi(0,floori((p.carry_limit()-p.weight())/0.2+0.001)))
		print("CARICO %.2f / %.2f kg" % [p.weight(),p.carry_limit()])
		if p.load_f()<0.99: get_tree().quit(2); return
	var from = int(dev.a.get("da", "0"))
	for l in L.slice(from, from + int(dev.a.get("quante", "6"))):
		await put(G.drop(l.pts[0]) + Vector3.UP*0.2); var i = 1; var best = 1e9; var still = 0.0; var hop = false; var t = 0.0; var last = p.global_position
		var off = float(dev.a.get("lato", "0"))
		while i < l.pts.size() and t < 200:
			var to = l.pts[i]; var sv = to - l.pts[i-1]; to += Vector3(-sv.z, 0, sv.x).normalized() * off; var d = to - p.global_position; d.y = 0
			if d.length() < 1.6: i += 1; best = 1e9; still = 0.0; continue
			p.yaw = atan2(-d.x, -d.z); p.pitch = 0; p.bot = {"fwd": true}; p.stamina = 100; p.hp = 100; p.fatigue = 0
			if hop: p.bot["tap_jump"] = true; hop = false
			await get_tree().physics_frame; t += 1.0/60; tot += last.distance_to(p.global_position) if last.distance_to(p.global_position) < 2 else 0.0; last = p.global_position
			if d.length() < best - 0.15: best = d.length(); still = 0.0
			else: still += 1.0/60
			if still > 0.5 and fmod(still, 0.8) < 1.0/60: hop = true; jumps += 1
			if still > 5.0:
				stuck += 1; var c = p.chest(); where.append([p.global_position.round(), "sdf avanti %.1f" % G.sdf(c + d.normalized()*0.8), "senza solidi %.1f" % G.sdf_with(c + d.normalized()*0.8, G.prims_of(CaveGen.cell(c)), PackedInt32Array()), "dist %.0f" % d.length()])
				await put(G.drop(to) + Vector3.UP*0.2); i += 1; best = 1e9; still = 0.0; last = p.global_position
	print("CAMMINO metri %d, bloccato %d volte, salti %d %s" % [tot, stuck, jumps, where]); get_tree().quit()
