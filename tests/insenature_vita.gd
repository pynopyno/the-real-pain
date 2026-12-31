extends "res://tests/insenature.gd"
## Chi vive nelle insenature: bestiole, ragni piccoli, il verme. I grandi restano fuori; le pozze si raggiungono sdraiati.
func _ready():
	await get_tree().process_frame
	main = get_node("/root/Main"); dev = main.get_node_or_null("Dev") if dev == null else dev
	main._do_host(); Net.start_expedition(int(dev.a.get("seed", "1000")), 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.torch_fuel = 999.0
	var E = g.enemies; var G = g.gen
	for x in [E.raiders, E.zombies, E.director]: x.set_physics_process(false)
	var tiny = E.nests.filter(func(n): return n.has("tiny"))
	var worms = E.zones.filter(func(z): return z.has("cove"))
	var pets = E.critters.all.values().filter(func(z): return G.in_cove(z.pos + Vector3.UP * 0.25) >= 0)
	print("  percorribili ", G.coves.filter(func(c): return not c.crack).size(), ", con ragni ", tiny.size(), ", col verme ", worms.size(), ", bestiole ", pets.size(), ", pozze ", G.liquids.filter(func(l): return G.in_cove(l.pos + Vector3.UP * 0.3) >= 0).size())
	ok("ragni solo piccoli", tiny.all(func(n): return n.sp.all(func(s): return s.size == 0 and s.get("species", 0) == 0)))
	ok("nessun mostro grande dentro", E.sims.values().all(func(s): return G.in_cove(s.pos) < 0 or s.size == 0 and s.get("species", 0) == 0))
	ok("bestiole nelle insenature", pets.size() > 0)
	# le bestiole camminano e restano sul fondo
	if pets.size() > 0:
		var z = pets[0]; z.kind = 2; z.hp = 99; var i: int = G.in_cove(z.pos + Vector3.UP * 0.25); var from: Vector3 = z.pos; var far := 0.0; var out := 0
		var j := 0
		for u in G.coves[i].pts.size(): if G.coves[i].pts[u].distance_to(from) < G.coves[i].pts[j].distance_to(from): j = u
		await lay(G.coves[i].pts, clampi(j + 3, 0, G.coves[i].pts.size() - 1))
		for k in 60 * 12:
			await get_tree().physics_frame
			far = maxf(far, z.pos.distance_to(from))
			var c = G.cove_at(z.pos + Vector3.UP * 0.2)
			if not c.is_empty() and absf(c[3] - z.pos.y) > 0.15: out += 1
		ok("la bestiola si muove sul fondo", far > 0.8 and out == 0, [far, out])
	E.nests.clear(); E.sims.clear(); E.critters.all.clear()
	# un ragno piccolo dentro arriva a mordere chi striscia, uno grande no
	var dry = range(G.coves.size()).filter(func(i): return not G.coves[i].crack and not G.coves[i].wet and G.coves[i].pts.size() > 13 and E.light_on(G.coves[i].pts[G.coves[i].pts.size() / 2] + Vector3.UP * 0.4).is_empty() and not worms.any(func(z): return z.cove == i))
	for size in [0, 2]:
		var c = G.coves[dry[0]]; var q = c.pts; var n = q.size()
		await lay(q, n / 2)
		var nest = {"pos": q[1] + Vector3.UP * 0.25, "n": Vector3.UP, "sp": [], "max": 1, "grow": 0.0, "mad": 0.0, "f": 0.5, "hall": -1, "alert": 0.0, "tiny": true}
		E._spawn(nest); E.nests.append(nest); var s = nest.sp[0]
		if size == 2: s.size = 2; s.hov = E.HOVER * Bal.SPIDER_SIZES[2].scale; s.hp = Bal.SPIDER_SIZES[2].hp; s.pos = G.drop(q[0] - CaveGen._flat(q[1] - q[0]).normalized() * 2.5 + Vector3.UP, 4.0) + Vector3.UP * s.hov
		E._provoke(s, p.chest()); p.hp = 100.0; var near := 99.0; var deep := 0
		for k in 60 * 14:
			await get_tree().physics_frame
			p.bot = {"x": 1}
			if not E.sims.has(s.id): break
			near = minf(near, s.pos.distance_to(p.chest()))
			if G.in_cove(s.pos) >= 0: deep += 1
			if size == 0 and p.hp < 100.0: break
		if size == 0: ok("il ragno piccolo arriva e morde", p.hp < 100.0, [near, p.hp])
		else: ok("quello grande resta fuori", deep == 0, [near, p.hp, deep])
		E.sims.erase(s.id); E.nests.erase(nest)
	# il verme: si annuncia, colpisce chi resta sotto il buco, manca chi si sposta
	for stay in [true, false]:
		var i: int = dry[0]; var c = G.coves[i]; var q = c.pts; var m: int = q.size() / 2
		var h = [q[m] + Vector3.UP * G.Insenature.size_at(c, m).y, Vector3.DOWN]
		var z = {"holes": [h, [q[1] + Vector3.UP * 0.8, Vector3.DOWN]], "ag": 0.5, "cool": 0.0, "warned": false, "hp": Bal.WORM_HP, "cove": i}
		E.zones.append(z); await lay(q, m); p.hp = 100.0; z.ag = 0.5
		var seen := false; var hit := false
		for k in 60 * 22:
			p.bot = {"x": 1} if stay or E._worms.is_empty() else {"fwd": true}
			await get_tree().physics_frame
			seen = seen or z.warned
			if E._worms.any(func(x): return x.hit): hit = true; break
		await w(0.3)
		ok("il verme avverte ed esce", seen and hit, [z.ag])
		ok("colpisce chi resta" if stay else "manca chi striscia via", (p.hp < 100.0) == stay, p.hp)
		E.zones.erase(z); E._worms.clear()
	# le pozze si usano da sdraiati
	for i in G.liquids.size():
		if G.in_cove(G.liquids[i].pos + Vector3.UP * 0.3) < 0: continue
		var c = G.coves[G.in_cove(G.liquids[i].pos + Vector3.UP * 0.3)]
		var j := 0
		for u in c.pts.size(): if c.pts[u].distance_to(G.liquids[i].pos) < c.pts[j].distance_to(G.liquids[i].pos): j = u
		await lay(c.pts, maxi(j - 1, 0)); var o: Vector3 = G.liquids[i].pos - p.global_position
		p.yaw = atan2(-o.x, -o.z); p.pitch = -0.35; await w(0.6)
		var had = g.liquids.left(i); print("  mira ", p.target)
		ok("la pozza si mira da sdraiati", p.target.get("type", "") == "liquid", had)
		break
	print("FALLITI: ", fails); get_tree().quit()
