extends "res://tests/meccaniche.gd"
## Zaino a griglia, costruzione, schiuma, rampino, piccozza, borsa, mucchi, protezioni.
func total(b):
	var d = {}
	for s in b.st: d[s.k] = d.get(s.k, 0) + s.n
	return d
func overlaps(b):
	var t = {}
	for s in b.st:
		var z = Bag.size_of(s.k, s.r)
		for x in z.x * z.y:
			var c = Vector2i(s.x + x % z.x, s.y + x / z.x)
			if t.has(c) or not b.cells.has(c): return true
			t[c] = 1
	return false
func things(kind): return Net.objs.keys().filter(func(i): return Net.objs[i].kind == kind)
func _ready():
	await get_tree().process_frame; Bag.pockets = 0; main.profile.up = {}
	ok("la dotazione entra nello zaino", main.kit_fits())
	main._do_host(); Net.start_expedition(int(dev.a.get("seed","1000")), 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; g.enemies.zombies.set_physics_process(false); g.enemies.set_physics_process(false); g.enemies.raiders.set_physics_process(false); g.enemies.director.set_physics_process(false); await w(1)
	var G = g.gen; p.bot = {"x": 1}
	main.profile.know = Bal.SCHEMAS.duplicate()
	ok("dotazione caricata", p.count("piton") == Bal.ITEMS.piton.kit and p.count("machete") == 0 and p.item() == "fist" and p.bag.kind == 0 and p.count("pistol") + p.count("shotgun") + p.count("foam") + p.count("bullets") == 0 and not overlaps(p.bag), total(p.bag))
	# costruzione: ogni ricetta
	p.bag = Bag.new(3); p.sack = Bag.new(10)
	for i in Bal.RECIPES.size():
		var r = Bal.RECIPES[i]; p.bag = Bag.new(1); p.sack = Bag.new(10)
		var no = p.can_craft(i)
		var half = true
		var cup = r.need.has("water")
		if cup: p.bag.add("flask", 1)      # i sorsi stanno nella borraccia
		for k in r.need: if k != "water": (p.bag if half else p.sack).add(k, r.need[k]); half = not half
		p.craft(i)
		var good = p.bag.kind == 2 if r.out == "pack" else p.count(r.out) == r.get("n", 1) + int(r.out == "slimebag")
		ok("costruisce " + r.out, not no and good and (r.out in ["pack", "slimebag"] or p.bag.st.size() + p.sack.st.size() == 1 + int(cup) + int(not Bal.vialed(r.out) and r.need.keys().any(func(k): return k.begins_with("l_")))), total(p.bag))
	# smontare
	for k in Bal.SCRAP:
		p.bag = Bag.new(1); p.bag.add(k, 1); p.scrap(p.bag, p.bag.st[0]); ok("smonta " + k, total(p.bag) == Bal.SCRAP[k], total(p.bag))
	# troppo pieno: finisce a terra, e si riprende
	p.bag = Bag.new(0); p.sack = null; p.quicks.fill("wood"); p.bag.add("wood", Bal.info("wood").stack * 2); p.add_item("rope", 20); p.add_item("rope", 2); await w(0.3)
	ok("cio' che non entra resta a terra", p.count("rope") == 20 and things("drop").size() == 1 and not overlaps(p.bag), total(p.bag))
	p.bag.grow(1); Net.take(things("drop")[0]); await w(0.3); ok("si riprende", p.count("rope") == 22 and things("drop").is_empty())
	p.bag = Bag.new(1); p.bag.add("club", 1, 3); p.toss("club", 1, 3); p.bag.remove("club"); await w(0.3); Net.take(things("drop")[0]); await w(0.3); ok("l'usura resta", p.bag.uses("club") == 3)
	# senza zaino: si costruisce, si toglie, si rimette
	p.bag = Bag.new(0); p.bag.add("machete", 1); p.bag.add("cloth", 3); p.bag.add("wood", 1); var ri = Bal.RECIPES.find_custom(func(r): return r.out == "pack"); ok("zaino facile", p.can_craft(ri)); p.craft(ri)
	ok("zaino costruito", p.bag.kind == 1 and total(p.bag) == {"machete": 1}, p.bag.data()); p.bag.add("club", 1); p.bag.add("wood", 900); var full = total(p.bag); p.doff(); await w(0.3)
	ok("zaino a terra, tasche mie", p.bag.kind == 0 and p.count("machete") == 1 and p.count("wood") < full.wood and things("bag").size() == 1 and not overlaps(p.bag), total(p.bag))
	await aim(Net.objs[things("bag")[0]].data.pos + Vector3.UP * 0.2); await w(0.2); ok("si puo' mettere", p.target.get("text", "").contains("spalla"), p.target); await tap("interact"); await w(0.3); ok("di nuovo in spalla, tutto dentro", p.bag.kind == 1 and total(p.bag) == full and p.sack == null and things("bag").is_empty() and not overlaps(p.bag))
	var cl0 = Net.cloud; Net.cloud = Bal.CLOUD_OFF; Net._elapsed = 1e6; ok("nube spenta", g.toxic_y() > 1000); Net._elapsed = 60.0; Net.cloud = cl0
	p.bag = Bag.new(1)
	# borsa
	p.bag.add("sack", 1); p.use_from(p.bag, p.bag.st.filter(func(s): return s.k == "sack")[0], g.hud.ui); p.sack.add("metal", 4); var wg = p.weight()
	p.put_down(); await w(0.3); ok("borsa a terra", p.sack == null and things("bag").size() == 1)
	await aim(Net.objs[things("bag")[0]].data.pos + Vector3.UP * 0.2); await w(0.2); print("  mira ", p.target); await tap("interact"); await w(0.3)
	ok("borsa ripresa col contenuto", p.sack != null and p.sack.count("metal") == 4 and absf(p.weight() - wg) < 0.01)
	p.sack = null
	# finestra
	g.hud.ui.toggle(); ok("zaino aperto e grande quanto lo schermo", g.hud.ui.visible and g.menu_open and g.hud.ui.size.x > 600, g.hud.ui.size); await w(0.3); g.hud.ui.toggle(); ok("zaino chiuso", not g.menu_open)
	# mouse: trascina, gira, getta, costruisce
	var U = g.hud.ui; p.bag = Bag.new(1); p.bag.add("pistol", 1); p.bag.add("cloth", 4); p.sack = Bag.new(10); U.toggle(); await get_tree().process_frame
	var cell = func(o, x, y): return U._o + (o + Vector2(x + 0.5, y + 0.5) * U.Z) * U._k
	var click = func(at, down, b = MOUSE_BUTTON_LEFT, shift = false):
		var e = InputEventMouseButton.new(); e.position = at; e.pressed = down; e.button_index = b; e.shift_pressed = shift; U._gui_input(e)
	click.call(cell.call(U.GRID, 0, 0), true); ok("solleva", not U._drag.is_empty() and p.bag.count("pistol") == 0)
	click.call(cell.call(U.GRID, 3, 3), true, MOUSE_BUTTON_RIGHT); click.call(cell.call(U.GRID, 3, 3.5), false); ok("posa girata", p.bag.at(Vector2i(3, 3)).get("k", "") == "pistol" and p.bag.at(Vector2i(3, 4)).get("k", "") == "pistol", p.bag.data())
	click.call(cell.call(U.GRID, 3, 3), true); click.call(cell.call(U.GRID, 5.0, 5.0), false); ok("fuori griglia torna al suo posto", p.bag.at(Vector2i(3, 3)).get("k", "") == "pistol")
	click.call(cell.call(U.GRID, 3, 3), true, MOUSE_BUTTON_LEFT, true); ok("maiuscolo: passa nella borsa", p.sack.count("pistol") == 1 and p.bag.count("pistol") == 0)
	click.call(U._o + (U._row(0).get_center()) * U._k, true); ok("clic su una ricetta", p.have("bandage") == 1 and p.have("cloth") == 2)
	var c0 = p.bag.st.filter(func(s): return s.k == "cloth")[0]; click.call(cell.call(U.GRID, c0.x, c0.y), true); click.call(Vector2(2, 2), false); await w(0.3); ok("fuori dal riquadro va a terra", p.have("cloth") == 0 and things("drop").size() == 1)
	U.toggle(); p.sack = null; for id in things("drop"): Net._remove.rpc(id, "old")
	await w(0.2)
	# zaino ampliato
	p.bag = Bag.new(1); p.bag.add("oldpack", 1); p.use_from(p.bag, p.bag.st[0], g.hud.ui); ok("zaino ampliato", p.bag.kind == 2 and p.bag.st.is_empty())
	# protezioni
	p.bag.add("armor", 1); p.use_from(p.bag, p.bag.st[0], g.hud.ui); p.hp = 100; p.struck(20, p.chest() + Vector3.FORWARD, 0, false, "prova"); ok("protezioni", is_equal_approx(p.hp, 95.0) and p.armor == 45.0, [p.hp, p.armor]); p.hp = 100
	# mucchi
	print("  mucchi ", G.piles.size(), " casse ", G.caches.size()); ok("ci sono mucchi", G.piles.size() >= 8)
	var rare = 0; var mats = {}
	for i in 400:
		for k in g.heap_loot(i): mats[k] = mats.get(k, 0) + 1
	print("  frugando 400 mucchi: ", mats)
	var fr = 0
	for i in mini(5, G.piles.size()):
		await put(G.piles[i] + Vector3(0.5, 0.3, 0)); p.bag = Bag.new(3); await aim(G.piles[i] + Vector3.UP * 0.2); await w(0.2)
		if p.target.get("type", "") == "heap": for j in 6: await tap("melee"); await w(0.75)
		if Net.opened.has(Bal.HEAP + i): fr += int(not p.bag.st.is_empty())
	ok("si fruga", fr >= 4, fr)
	# schiuma: chiude una galleria
	p.bag = Bag.new(3); p.bag.add("foam", 1); p.bag.add("foamcan", 1); p._select(Bal.HAND_ITEMS.find("foam"))
	var done = false
	for l in G.links:
		if done: break
		for i in range(2, l.pts.size() - 2):
			var a = l.pts[i]; var b = l.pts[i + 1]
			if a.distance_to(G.start_pos) < 80 or not g.enemies.light_on(a).is_empty() or absf(a.y - b.y) > 1.0 or G.sdf(a) < -3.0 or G.sdf(b) < -3.0 or a.distance_to(b) < 3: continue
			await put(G.drop(a) + Vector3.UP * 0.2); var d = (b - a).normalized(); d.y = 0; d = d.normalized()
			var far = p.chest() + d * 13
			if G.march(p.chest(), d, 15.0) >= 0 or G.sdf(p.chest() + d * 5.5) < -2.6: continue
			var side = d.cross(Vector3.UP); p.mags["foam"] = 8; var before = things("foam").size()
			for q in [Vector2(-1.4, -0.6), Vector2(0, -0.6), Vector2(1.4, -0.6), Vector2(-1.4, 1.4), Vector2(0, 1.4), Vector2(1.4, 1.4), Vector2(0, 2.6), Vector2(0, 0.4)]:
				await aim(p.chest() + d * 5.5 + side * q.x + Vector3.UP * q.y); await tap("use"); await w(0.4)
			# il tiro e' quello vero; poi si completa il tappo, come farebbe chi guarda dove manca
			ok("i colpi fanno schiuma", things("foam").size() - before >= 2, things("foam").size() - before)
			for uv in 42:
				var u = uv % 7 - 3; var v = uv / 7 - 2; var c = p.chest() + d * 5.5 + side * u * 1.6 + Vector3.UP * v * 1.6
				if G.sdf(c) < 0.2: Net.place("foam", {"pos": c}); await w(0.05)
			await w(1); var n = things("foam").size() - before
			var see = G.march(p.chest(), d, 9.0); ok("la schiuma sbarra la vista", n >= 5 and see > 0, "grumi %d, a %.1f m, galleria %.1f" % [n, see, -G.sdf(b)])
			var st0 = p.global_position; p.yaw = atan2(-d.x, -d.z); p.bot = {"fwd": true}; await w(5); p.bot = {"x": 1}
			ok("non ci si passa", (p.global_position - st0).dot(d) < maxf(see + 1.5, 5.5), (p.global_position - st0).dot(d))
			# un ragno dietro rosicchia e passa
			var sp = {"pos": far, "n": Vector3.UP, "sp": [], "max": 1, "grow": 0.0, "mad": 0.0, "f": 0.5, "hall": -1, "alert": 9.0, "wild": true}
			var hp = 0.0; for id in things("foam"): hp += Net.objs[id].data.hp
			g.enemies.nests.append(sp); g.enemies._spawn(sp, true); g.enemies.set_physics_process(true)
			var t = 0.0; var s = sp.sp[0]
			while t < 90 and s.pos.distance_to(p.chest()) > 2.5: await w(1); t += 1; p.hp = 100
			var hp2 = 0.0; for id in things("foam"): hp2 += Net.objs[id].data.hp
			g.enemies.zombies.set_physics_process(false); g.enemies.set_physics_process(false); print("  ragno: st %d vede %s quit %.1f a %.1f m, schiuma vicina %d, wp %s, chew %s, su %s" % [s.st, s.see, s.quit, s.pos.distance_to(p.chest()), G.foam_near(s.pos + (p.chest() - s.pos).limit_length(1.0), 1.2), (s.get("wp", s.pos) - s.pos).snapped(Vector3.ONE * 0.1), s.get("chew", -1), s.up.snapped(Vector3.ONE * 0.1)]); print("  il ragno arriva in %d s, schiuma da %d a %d" % [t, hp, hp2]); ok("trattiene almeno 12 s", t >= 12, t); ok("ma lo rosicchia", hp2 < hp)
			g.enemies.nests.erase(sp); g.enemies.sims.erase(s.id)
			for id in things("foam"): for z in 4: Net.hit_foam(id, 200)
			await w(0.3); ok("si sfonda", things("foam").is_empty() and G.foams.is_empty()); done = true; break
	ok("provata una galleria", done)
	# mirando lontano si ammucchia a circa 7 m; mirando a terra si forma ai piedi, senza murare chi spara
	var K = G.halls[1]; for H in G.halls: if G.halls.find(H) > 0 and not G.statue_near(G.drop(H.pos) + Vector3.UP * 1.5, 6.0): K = H; break      # non ai piedi di un colosso
	await put(G.drop(K.pos) + Vector3.UP * 0.2); p.bag = Bag.new(3); p.bag.add("foam", 1); p._select(Bal.HAND_ITEMS.find("foam")); p.mags["foam"] = 8
	var dv = Vector3.RIGHT; var free = 0.0      # la direzione piu' libera: davanti puo' esserci una roccia
	for a in 16:
		var e = Vector3.RIGHT.rotated(Vector3.UP, a * TAU / 16); var l = G.march(p.cam.global_position, (e * 20 + Vector3.UP).normalized(), 14.0); l = 14.0 if l < 0 else l
		if l > free: free = l; dv = e
	await aim(p.cam.global_position + dv * 20 + Vector3.UP)
	for z in 3:
		await tap("use"); await w(0.4)
	var ds = things("foam").map(func(i): return Vector2(Net.objs[i].data.pos.x - p.global_position.x, Net.objs[i].data.pos.z - p.global_position.z).length()); print("  mirando lontano: ", ds); ok("a circa 7 metri", ds.size() == 3 and ds.max() < 9.5 and ds[0] > 4.0)      # se il primo resta a mezz'aria davanti, gli altri si ammucchiano verso chi spara
	await aim(p.cam.global_position - dv * 0.3 - Vector3.UP); await tap("use"); await w(0.4); var f4 = Net.objs[things("foam")[-1]].data.pos; ok("ai piedi", things("foam").size() == 4 and f4.distance_to(p.chest()) < 2.6, f4 - p.global_position)
	var g0 = p.global_position; p.yaw = 0; p.bot = {"fwd": true}; await w(1.5); p.bot = {"x": 1}; ok("non resta murato", p.global_position.distance_to(g0) > 1.5, p.global_position.distance_to(g0))
	for id in things("foam"): Net._remove.rpc(id, "break")
	await w(0.2)
	ok("ricarica con la bombola", await _reload_foam())
	Net.place("foam", {"pos": p.chest() + Vector3.UP * 9}); await w(0.2); var fid = things("foam"); if not fid.is_empty(): Net.objs[fid[0]].data.t0 = -999.0
	await w(3); ok("si scioglie da sola", fid.size() == 1 and things("foam").is_empty())
	print("  vivo ", p.alive, " vita ", int(p.hp), " ", g.hud.final_sub)
	# lampada
	p.bag.add("lamp", 1); p._select(Bal.HAND_ITEMS.find("lamp")); await tap("use"); await w(0.3); ok("lampada posata, i ragni la evitano", things("lamp").size() == 1 and not g.enemies.light_on(p.chest()).is_empty())
	# rampino
	var H = G.halls[1]; await put(G.drop(H.pos + Vector3.RIGHT.rotated(Vector3.UP, H.h) * H.r * 0.65) + Vector3.UP * 0.2); p.bag.add("hook", 1); p._select(Bal.HAND_ITEMS.find("hook"))
	for k in 16:
		if things("rope").size() > 0: break
		await aim(p.cam.global_position + Vector3(sin(k * 0.8), 1.1, cos(k * 0.8))); await tap("use"); await w(0.3)
		if k < 4: print("  rampino: ", p.item(), " ", p.count("hook"), " ", g.hud._msgs.map(func(m): return m[0]), " soffitto ", G.march(p.chest(), Vector3.UP, 60))
	ok("rampino con corda", things("rope").size() == 1 and p.count("hook") == 0)
	if things("rope").size() == 1:
		var r = things("rope")[0]; var path = g.rope_paths[r]; print("  corda da ", path[0], " a ", path[path.size() - 1], " io ", p.global_position)
		var hk = Net.objs[Net.objs[r].data.piton].data.pos; p.set_physics_process(false); p.global_position = hk - Vector3.UP * 2.2; await w(0.4); Net.take(r); await w(0.3); p.set_physics_process(true); ok("rampino perso", things("rope").is_empty() and things("piton").is_empty() and p.count("rope") == 0)
	# piccozza
	var okp = false
	for h in G.halls:
		if okp: break
		for k in 12:
			var c = h.pos; var n0 = Vector3.RIGHT.rotated(Vector3.UP, k * TAU / 12); var t = G.march(c, n0, 40); if t < 0: continue
			var at = c + n0 * (t - 0.6)
			if absf(G.normal(at, 0.8).y) > 0.4: continue
			await put(at - Vector3.UP * 1.1); await aim(at + n0 * 2); await tap("grab")
			if p.mode != 1: continue
			p.bag = Bag.new(3); p.bag.add("pick", 1); p._select(Bal.HAND_ITEMS.find("pick")); p.stamina = 100; var y = p.global_position.y; await tap("use"); await w(0.8)
			if p.global_position.y - y < 1.0: continue
			ok("la piccozza tira su senza fiato", p.stamina > 95, "+%.1f m, stamina %.0f" % [p.global_position.y - y, p.stamina])
			# metri fatti di lato e in giu', finche' si spezza: mai stamina, e circa 50 metri
			var m = 0.0; var low = 100.0; var u0 = p.bag.uses("pick"); var last = p.global_position; var tt = 0; p.hp = 1e6
			while p.count("pick") > 0 and tt < 60 * 90:
				p.bot = {"x": 1, ("left" if tt / 180 % 2 else "right"): true}; await get_tree().physics_frame; tt += 1
				if p.mode == 1: m += p.global_position.distance_to(last); low = minf(low, p.stamina)
				elif tt % 60 == 0: await put(at - Vector3.UP * 1.1); await aim(at + n0 * 2); await tap("grab")
				last = p.global_position
			ok("si spezza dopo circa %d m di parete" % u0, p.count("pick") == 0 and absf(m - u0) < 8.0, "%.1f m" % m); ok("senza consumare stamina", low > 95, low)
			if p.mode == 1: var s0 = p.stamina; await w(1.5); ok("senza piccozza la stamina torna a calare", p.stamina < s0 or p.mode != 1, p.stamina)
			p.hp = 100; p.bot = {"x": 1}
			okp = true; break
	ok("provata la piccozza", okp)
	# mischia
	await put(G.start_pos + Vector3.UP * 0.3); p.bag = Bag.new(1); p.bag.add("club", 1, 1)
	var ns = {"pos": p.chest(), "n": Vector3.UP, "sp": [], "max": 1, "grow": 0.0, "mad": 0.0, "f": 0.5, "hall": -1, "alert": 0.0}; g.enemies._spawn(ns, true); var S1 = ns.sp[0]
	S1.hp = 500; S1.pos = p.cam.global_position + Vector3.FORWARD * 1.5; g.enemies.nests.append(ns); g.enemies._broadcast(); await w(0.1); g.enemies._broadcast(); await aim(S1.pos); g.enemies._broadcast(); await tap("melee"); await w(0.3)
	ok("mazza: male e si rompe", S1.hp == 500 - Bal.MELEE.club.dmg and p.count("club") == 0, S1.hp)
	# morte: lo zaino resta
	p.bag.add("metal", 3); p.damage(999, "prova"); await w(0.3); ok("lo zaino del morto resta a terra, le tasche a lui", things("bag").size() == 1 and p.bag.kind == 0)
	print("FALLITI ", fails); get_tree().quit()
func _reload_foam():
	p.bag = Bag.new(3); p.bag.add("foam", 1); p.bag.add("foamcan", 2); p._select(Bal.HAND_ITEMS.find("foam")); p.mags["foam"] = 0; await tap("reload"); await w(2.2)
	return p.mags["foam"] == 8 and p.count("foamcan") == 1
