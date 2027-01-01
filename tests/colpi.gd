extends "res://tests/meccaniche.gd"
## 0.24: colpi in mischia e da fuoco con la reazione di ogni mostro, pietre da lancio, pozze, quota di materiali, funghi ai lati, niente dentro la roccia.
func _ready():
	await get_tree().process_frame; main._do_host(); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1001")), 0.3); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; var E = g.enemies; var G = g.gen; var W = g.world
	E.director.set_physics_process(false); E.nests.clear(); E.sims.clear(); E.zones.clear(); E.zombies.men.clear(); E.raiders.groups.clear(); E.critters.all.clear()
	await w(1); p.hp = 100
	ok("si parte a mani nude", p.item() == "fist" and p.count("machete") == 0); p.bag.add("machete", 1); p._select(Bal.HAND_ITEMS.find("machete")); p.fill_quick()
	var at = G.drop(p.global_position + Vector3(-sin(p.yaw), 0.5, -cos(p.yaw)) * 1.7) 
	# zombie
	var send = func(): await get_tree().physics_frame
	E.zombies._rise(at, 0.0).stun = 1e6
	for i in 20: await send.call()
	if not E.zombies.men.is_empty():
		var z = E.zombies.men.values()[0]; z.hp = 200.0; await w(0.5)
		var v = E.zombies.vis[z.id]; await aim(z.pos + Vector3.UP * 1.2); var h0 = z.hp
		p.bot["tap_use"] = true; await get_tree().process_frame; await get_tree().physics_frame; p.bot.erase("tap_use")
		ok("la lama non arriva subito", z.hp == h0); var top = 0.0; var stop = false
		for i in 20: await get_tree().physics_frame; top = maxf(top, v._fl); stop = stop or p._vm._stick > 0.0
		ok("arriva e lo zombie si piega", z.hp < h0 and z.stun < 1.0 and top > 0.5 and v._man._hit > 0.0, [z.hp, top]); ok("la lama resta piantata un istante", stop); z.stun = 1e6; await w(1); ok("poi si raddrizza", v._fl == 0.0 and v._body.position.length() < 0.01)
		z.stun = 1e6; h0 = z.hp; p.bag.add("pistol", 1); p.mags["pistol"] = 5; p._select(Bal.HAND_ITEMS.find("pistol")); await w(0.8); await aim(z.pos + Vector3.UP * 1.1); await tap("use"); var f = v._fl; ok("anche da fuoco", z.hp < h0 and f > 0.2, [z.hp, f]); z.stun = 1e6
		# pietra
		await w(0.8); p.gear.on.sling1.d = Sling.code("stone", 4); p._select(Bal.HAND_ITEMS.find("slimebag")); await w(0.4); h0 = z.hp; await aim(z.pos + Vector3.UP * 1.25); await tap("use"); await w(0.6); ok("la pietra vola anche da vicino e ferisce", z.hp < h0 and Sling.pieces(p.pouch()) == 1, [h0, z.hp])
		ok("e resta a terra", Net.objs.values().any(func(o): return o.kind == "drop" and o.data.items.has("stone")))
		E.zombies.men.clear(); await w(1.5); p.pitch = 0.2; await tap("use"); await w(3.0); ok("lanciata a vuoto si posa", g._rocks.is_empty() and Sling.kind(p.pouch()) == ""); ok("finite, borsa vuota", p.item() == "slimebag", p.item())
	for k in ["spider", "raider", "critter", "worm", "boss"]: E.felt([k, 999999, p.chest(), Vector3.FORWARD, 1.0])
	ok("colpi a chi non c'e' piu': niente errori", true)
	# pozze
	print("  pozze ", G.pools.size(), " mucchi ", G.piles.size()); var used = false
	for i in G.pools.size():
		await put(G.pools[i] + Vector3(0.8, 0.4, 0)); await aim(G.pools[i] + Vector3.UP * 0.1); await w(0.2)
		if p.target.get("type", "") != "pool": continue
		p.gear.on.sling1.d = Sling.code("slime", 0.5); await tap("interact"); ok("pozza: borsa piena", p.slime > 99); p.slime = 5; await tap("interact"); ok("poi deve riformarsi", p.slime < 10); used = true; break
	ok("una pozza raggiunta", used or G.pools.is_empty())
	# geometria
	var ks = G._ip.keys() if G.get("_ip") is Dictionary else W.chunks.keys(); var caps = 0; var mid = 0; var deep = 0; var pieces = 0; var lk = 0; var all = 0; var tt = 0; var blocks = 0; var worst = 0; var vert = 0
	for i in mini(ks.size(), 260):
		var k = ks[(i * 7919) % ks.size()]; if not G.has_cell(k): continue
		var t0 = Time.get_ticks_usec(); var r = CaveWorld.build(G, k); var dt = Time.get_ticks_usec() - t0
		if r.empty: continue
		tt += dt; worst = maxi(worst, dt); blocks += 1; if not r.parr.is_empty(): vert = maxi(vert, r.parr[0].size())
		var fv = PackedVector3Array(); var fn = PackedVector3Array(); var ix = r.arr[Mesh.ARRAY_INDEX]
		for j in range(0, ix.size(), 3):
			var a = r.arr[0][ix[j]]; var b = r.arr[0][ix[j + 1]]; var c = r.arr[0][ix[j + 2]]; var nn = (c - a).cross(b - a).normalized()
			fv.append_array([a, b, c]); fn.append_array([nn, nn, nn])
		var gr = CaveWorld.Ground.new(fv, fn)
		for D in r.digs:
			if D.kind in ["heap", "grass", "moss", "bush", "stone"]: continue
			all += 1; lk += int(D.loot); var hi = 0.0
			for t in D.v: for x in r.parr[0].slice(t.x, t.y): var s = gr.at(x, 0.5); hi = maxf(hi, s[0].y - x.y if not s.is_empty() else 0.0)
			pieces += 1; if hi > 0.13: deep += 1; print("    ", D.kind, " ", hi)
		var off = Vector3(k) * 16.0
		for l in r.lights:
			if l.size() < 3: continue
			caps += 1; var best = 99.0
			for y in 2: for q in G.trail_of(k + Vector3i(0, y, 0)): var e = l[0] + off - q; best = minf(best, Vector2(e.x, e.z).length())
			if best < 1.2: mid += 1
	print("  blocchi %d, %.1f ms l'uno, peggiore %.0f, vertici max %d" % [blocks, tt / 1000.0 / maxi(blocks, 1), worst / 1000.0, vert]); ok("oggetti mai dentro la roccia", deep <= pieces * 0.02, [deep, pieces]); ok("quota di materiali", absf(float(lk) / maxi(all, 1) - 0.25) < maxf(0.06, 3.0 * sqrt(0.1875 / maxi(all, 1))), [lk, all]); ok("funghi ai lati, non sulla linea", caps > 0 and mid == 0, [mid, caps])
	Net.loot = 3; var full = true; for D in W.digs.values().reduce(func(a, b): return a + b, []): full = full and (Junk.lucky(G, D.id, D.kind) or D.kind in ["grass", "moss"] or D.kind == "heap" and D.pile >= 0)
	ok("con 'dappertutto' danno tutti", full); print("FALLITI ", fails); get_tree().quit()
