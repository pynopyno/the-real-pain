extends "res://tests/meccaniche.gd"
## Tre pistole e tre pompe a livelli, mira col destro, rinculo e riordino dello zaino (0.43).
func pro(m, lv, job = "cuoco"):
	var d = Hero.create("Prova", job); d.m[m] = [lv, 0.0]; return Hero.new(d)
func take(k):
	p._select(Bal.HAND_ITEMS.find(k)); p.reloading = 0.0; p._gun_t = 0.0; p.mags[k] = Bal.WEAPONS[k].mag; await w(0.6)
func _ready():
	await get_tree().process_frame
	var A = Bal.WEAPONS; var old = Bal.FOE_GUNS
	# numeri chiesti
	ok("prima pistola: 7 colpi, meta' danno, ricarica quadrupla", A.pistol.mag == 7 and A.pistol.dmg == old.pistol.dmg / 2 and is_equal_approx(A.pistol.reload, 1.3 * 4)); ok("la seconda: 5 colpi in piu', piu' svelta", A.pistol2.mag == 12 and A.pistol2.reload < A.pistol.reload)
	for f in ["pistol", "shotgun"]:
		var g = [A[f], A[f + "2"], A[f + "3"]]
		for i in 2: ok("%s %d migliore" % [f, i + 2], g[i + 1].lv > g[i].lv and g[i + 1].dmg > g[i].dmg and g[i + 1].mag > g[i].mag and g[i + 1].reload < g[i].reload)
		ok("%s: le prime due sotto quella di prima" % f, g[0].dmg < old[f].dmg and g[1].dmg < old[f].dmg)
	for k in ["pistol2", "pistol3", "shotgun2", "shotgun3"]: ok("arma " + k, Bal.THINGS.has(k) and k in Bal.HAND_ITEMS and k in Bal.QUICK and k in Bag.HANGS and Camp.PRICE.has(k) and Bal.SCRAP.has(k) and Bal.RECIPES.any(func(r): return r.out == k) and (Bal.kin(k) == "pistol") != (k in Bal.TWO))
	var n = {}; for deep in [[1, 0.0], [6, 1.0]]:
		var c = 0; for i in 4000: c += int(Bal.better("pistol", randf(), deep[0], deep[1]) != "pistol")
		n[deep[0]] = c / 4000.0
	ok("in fondo si trovano armi migliori", n[1] < 0.1 and n[6] > 0.4, n)
	main._set_hero(Hero.create("Prova", "cuoco")); main._do_host(); Net.start_expedition(int(dev.a.get("seed", "1001")), 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p._safe = 1e6; p.set_process_input(false); p.set_process_unhandled_input(false); var E = g.enemies; for x in [E, E.director, E.zombies, E.raiders]: x.set_physics_process(false)
	p.bag = Bag.new(5); for k in ["pistol", "pistol2", "pistol3", "shotgun", "shotgun2", "shotgun3"]: p.bag.add(k, 1)
	p.bag.add("bullets", 60); p.bag.add("shells", 30); p.bot = {"x": 1}; await w(0.8); p.pitch = 0.2
	# livello richiesto
	for k in ["pistol", "pistol2", "pistol3", "shotgun", "shotgun2", "shotgun3"]:
		for lv in [maxi(0, A[k].lv - 1), A[k].lv]:
			main.hero = pro("fuoco", lv); await take(k); await tap("use"); await w(0.1); var shot = p.mags[k] < A[k].mag; ok("%s al livello %d" % [k, lv], shot == (lv >= A[k].lv), p.mags[k])
	main.hero = pro("fuoco", 0); await take("pistol3"); p.mags.pistol3 = 2; await tap("reload"); await w(0.2); ok("non si carica nemmeno", p.reloading <= 0.0); p.bot = {"x": 1, "grab": true}; await w(0.6); ok("ne' si mira", not p.aiming and p.zoom == 0.0); p.bot = {"x": 1}
	p.mode = Player.M.LADDER; p.set_physics_process(false); main.hero = pro("fuoco", 12); ok("in parete la migliore che si sa usare", p.sidearm() == "pistol2", p.sidearm()); p.mode = Player.M.WALK; p.set_physics_process(true)
	# mira
	var t = {}; var hip = {}; var fine = {}
	for lv in [1, 30]:
		main.hero = pro("fuoco", lv); await take("pistol"); await w(0.8); hip[lv] = p.spread(A.pistol); p.bot = {"x": 1, "grab": true}; var s = 0.0
		while p.focus < 1.0 and s < 5.0: await get_tree().physics_frame; s += 1.0 / 60
		t[lv] = s; fine[lv] = p.spread(A.pistol); await w(0.3); ok("lo schermo si avvicina un poco, livello %d" % lv, p.cam.fov < 65 and p.cam.fov > 55 and p.aiming and not p.guarding, p.cam.fov)
		var x = p.mags.pistol; await tap("use"); ok("lo sparo azzera la mira, livello %d" % lv, p.mags.pistol == x - 1 and p.spread(A.pistol) > hip[lv] * 0.7, [p.spread(A.pistol), hip[lv]])
		if lv == 30: await w(0.55); ok("il maestro la ritrova subito", p.spread(A.pistol) < hip[lv] * 0.35, p.spread(A.pistol))
		else: await w(0.55); ok("l'inesperto no", p.spread(A.pistol) > hip[lv] * 0.6, p.spread(A.pistol))
		p.bot = {"x": 1}; await w(0.4); ok("lasciando torna normale", p.cam.fov == Player.FOV and not p.aiming)
	print("    tempi ", t, "  senza mirare ", hip, "  mirando ", fine)
	ok("senza mirare si spara a caso", hip[1] > 0.17 and hip[30] > 0.1); ok("mirando si e' precisi", fine[30] < 0.008 and fine[1] < hip[1] / 5); ok("con poca mira ci vuole molto di piu'", t[1] > t[30] * 3, t)
	# con la balestra si mira, con l'arco no; lo scudo resta
	p.bag.remove("shotgun3"); p.bag.remove("shotgun2"); p.bag.add("crossbow", 1); p.bag.add("arrow", 5); await take("crossbow"); p.bot = {"x": 1, "grab": true}; await w(0.5); ok("anche con la balestra", p.aiming); p.bot = {"x": 1}; ok("danno di arco e balestra intatto", A.bow.dmg == 78 and A.crossbow.dmg == 125)
	await take("pistol"); p.gear.on["handl"] = {"k": "shield", "d": 340.0}; p.geared(); p.bot = {"x": 1, "grab": true}; await w(0.6); ok("con lo scudo si mira e si para", p.aiming and p.guarding); p.bot = {"x": 1}; await w(0.3)
	# riordino
	var U = g.hud.ui; p.bag = Bag.new(5); p.sack = Bag.new(10); var put_ = func(b, k, c, x, y): b.st.append({"k": k, "n": c, "x": x, "y": y, "r": false, "d": -1})
	put_.call(p.bag, "cloth", 2, 0, 0); put_.call(p.bag, "metal", 1, 5, 7); put_.call(p.bag, "cloth", 3, 3, 4); put_.call(p.bag, "metal", 2, 1, 6); put_.call(p.bag, "wood", 1, 4, 2); put_.call(p.sack, "wood", 1, 3, 3); put_.call(p.sack, "wood", 1, 0, 2)
	var kg = p.weight(); U.toggle(); await w(0.1); if dev.a.has("foto"): await dev.shot("ri_prima")
	U._m = BagUi.TIDY.get_center(); U._press(false); var top = p.bag.st.all(func(s): return s.y <= 1)
	ok("il pulsante unisce e avvicina", p.bag.st.size() == 3 and p.bag.count("cloth") == 5 and top and p.sack.st.size() == 1 and is_equal_approx(p.weight(), kg), [p.bag.st, p.sack.st]); await w(0.1); if dev.a.has("foto"): await dev.shot("ri_dopo")
	var lost = 0; var keep = 0; var ks = Bal.THINGS.keys().filter(func(k): return not k in ["charm", "water"])
	for i in 60:
		var b = Bag.new(i % 6); for j in 40: b.add(ks[randi() % ks.size()], 1 + randi() % 3)
		var had = {}; for s in b.st: had[s.k] = had.get(s.k, 0) + s.n
		keep += int(b.sort()); var now = {}; for s in b.st: now[s.k] = now.get(s.k, 0) + s.n
		lost += int(had != now)
	ok("riordinando non si perde niente", lost == 0, lost); print("    riordinati ", keep, " su 60"); U.close()
	print("FALLITI ", fails); get_tree().quit()
