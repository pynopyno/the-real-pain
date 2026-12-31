extends "res://tests/meccaniche.gd"
## Cibo e liquidi (0.42): pozze da raccogliere, menu del fuoco, pentola a terra, porzioni. --foto=1 con finestra: cu_*.
func rec(k): return Bal.RECIPES.find_custom(func(r): return r.out == k)
func look(q): var d = q - p.cam.global_position; p.yaw = atan2(-d.x, -d.z); p.pitch = clampf(asin(d.normalized().y), -1.4, 1.4)
func near(q, r = 1.3):      # in piedi accanto a un punto
	for i in 12:
		var s = g.gen.drop(q + Vector3(cos(i * 0.52), 0, sin(i * 0.52)) * r + Vector3.UP, 20.0)
		if absf(s.y - q.y) < 0.6 and g.gen.sdf(s + Vector3.UP * 0.9) < -0.5: p.global_position = s + Vector3.UP * 0.1; p.velocity = Vector3.ZERO; return
func slot(r): return r.get_center()
func _ready():
	await get_tree().process_frame; var mine = main.profile.hero; var foto = dev.a.has("foto"); var stash0 = main.profile.stash.duplicate(true)
	# il numero che descrive un piatto
	var l = ["meat", "fungus", "l_blood", "water", "root", "l_sap"]; var d = Cook.pack("pot", l, 37)
	ok("andata e ritorno", Cook.list(d) == l and Cook.level(d) == 37 and Cook.portions(d) == 4 and Cook.vessel(d) == "pot" and Cook.vessel(Cook.pack("pan", ["leg"], 0)) == "pan")
	ok("dal profilo torna uguale", float(JSON.parse_string(JSON.stringify({"d": Cook.pack("pan", ["l_sap", "l_sap", "l_sap", "l_sap", "l_sap", "l_sap"], 100)})).d) == Cook.pack("pan", ["l_sap", "l_sap", "l_sap", "l_sap", "l_sap", "l_sap"], 100))
	var two = Cook.food(Cook.pack("pan", ["fungus", "meat"], 0)); ok("fungo piu' carne: tutti e due i bonus", two.fx.has("regrow") and two.fx.has("hp"), two.fx)
	ok("il foraging conta l'uno per cento a livello", is_equal_approx(Cook.food(Cook.pack("pan", ["fungus", "meat"], 20)).fx.hp, two.fx.hp * 1.2)); ok("cinque minuti", two.time == 300.0)
	for k in Cook.ING: ok("ingrediente " + k, Bal.THINGS.has(k) and Cook.bonus(Cook.ING[k].fx).size() == 1 and not Cook.bonus(Cook.ING[k].fx)[0].contains("%d") and Cook.ING[k].fx.keys().all(func(e): return e in ["hp", "stamina"] or Gear.FX.has(e)), Cook.bonus(Cook.ING[k].fx))
	ok("pentola e padella non accettano le stesse cose", Cook.fits("leg", "pan") and not Cook.fits("leg", "pot") and Cook.fits("water", "pot") and not Cook.fits("water", "pan"))
	for x in [["pan", ["meat", "meat"]], ["pan", ["meat", "fungus"]], ["pot", ["meat", "root"]], ["pot", ["fungus", "water"]], ["pot", ["root", "water"]], ["pot", ["l_blood", "moss"]], ["pan", ["l_oil", "l_oil"]]]: print("  ", x, " -> ", Cook.title(Cook.pack(x[0], x[1], 0)))
	for k in Cook.OLD: var m = Cook.modern(k, -1.0); ok("un vecchio piatto diventa una porzione: " + k, m[0] == "dish" and Cook.portions(m[1]) == 1 and Cook.list(m[1]).size() == Cook.OLD[k][1].size(), Cook.title(m[1]))
	var B = Bag.from([1, ["soup", 1, 0, 0, false, -1.0], ["cloth", 2, 1, 0, false, -1.0]]); ok("anche nello zaino salvato", B.count("dish") == 1 and B.count("cloth") == 2)
	B = Bag.new(1); B.add("fungus", 2, 10.0); B.add("fungus", 2, 30.0); ok("mani diverse, pile diverse", B.count("fungus") == 4 and B.st.size() == 2, B.st); B.add("fungus", 3, 30.0); ok("mani uguali, stessa pila", B.count("fungus") == 7 and B.st.size() == 2, B.st)
	main.hero = Hero.new({}); main._do_host(); await w(0.2); Net.start_expedition(int(dev.a.get("seed", "1001")), 0.3); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; p._safe = 1e6; g.hud._intro = 0.0; for s in [g.enemies, g.enemies.zombies, g.enemies.raiders, g.enemies.director]: s.set_physics_process(false)
	await w(0.6); var U = g.hud.cook; var L = g.liquids; p.bag.grow(5)
	# pozze
	var kinds = {}; for x in g.gen.liquids: kinds[x.k] = kinds.get(x.k, 0) + 1
	print("  pozze: ", kinds, " su ", g.gen.halls.size(), " hall"); ok("ci sono pozze", g.gen.liquids.size() >= 2 and g.gen.liquids.all(func(x): return x.full in [2, 3, 4]), g.gen.liquids.size())
	var i = 0; for j in g.gen.liquids.size(): if g.gen.liquids[j].full > g.gen.liquids[i].full: i = j
	var Q = g.gen.liquids[i]; near(Q.pos); await w(1.6); look(Q.pos); await w(0.4)
	ok("si mira la pozza", p.target.get("type", "") == "liquid" and p.target.id == i, p.target); for z in 20: if not L.nodes.has(i): await w(0.2)
	ok("si vede", L.nodes.has(i) and L.nodes[i].left == Q.full)
	p._interact(); await w(0.3); ok("senza ampolla niente", L.left(i) == Q.full and p.count(Q.k) == 0)
	p.add_item("vial", 4); await w(0.2); p._interact(); await w(0.6); ok("un quarto nell'ampolla", L.left(i) == Q.full - 1 and p.count(Q.k) == 1 and p.count("vial") == 3, [L.left(i), p.count(Q.k), p.count("vial")])
	if foto: await w(3.0); look(Q.pos); await w(0.4); await dev.shot("cu_pozza")
	for j in 12: if L.left(i) > 0: p._interact(); await w(0.3)
	ok("finita", L.left(i) == 0 and p.count(Q.k) == Q.full and p.count("vial") == 4 - Q.full, [L.left(i), p.count(Q.k)]); await w(0.7); ok("e sparisce", not L.nodes.has(i) and p.target.get("type", "") != "liquid", p.target)
	if foto:
		var shown = {}
		for j in g.gen.liquids.size():
			var x = g.gen.liquids[j]
			if shown.has(x.k) or L.left(j) == 0: continue
			shown[x.k] = 1; near(x.pos, 1.7); await w(1.8); look(x.pos); p.torch_on = true; p.torch_fuel = 100; await w(0.5); await dev.shot("cu_" + x.k)
	# al fuoco
	for k in ["l_piss", "l_blood", "l_oil", "l_sap"]: p.add_item(k, 1)
	p.fill_flask(); p.global_position = g.gen.rests[0].pos + Vector3(0, 0.4, 1.4); await w(0.6); look(g.gen.rests[0].pos + Vector3.UP * 0.3); await w(0.3)
	ok("si mira il fuoco", p.target.get("type", "") == "rest", p.target); p._interact(); await w(0.3); ok("seduti, si apre il menu", p.sitting and U.visible and g.menu_open); ok("senza pentola", U.v == ""); if foto: await dev.shot("cu_vuoto")
	U.close(); ok("si chiude", not U.visible and not g.menu_open)
	p.add_item("metal", 6); p.add_item("wood", 6); p.add_item("rubber", 2)
	for k in ["pot", "pan", "bowl", "vial"]: ok("si costruisce " + k, p.can_craft(rec(k))) ; p.craft(rec(k)); ok("fatto " + k, p.count(k) >= 1)
	p.hero = p.hero if false else p.hero
	p.add_item("meat", 4, 0.0); p.add_item("fungus", 4, 30.0); p.add_item("root", 2, 0.0); p.add_item("leg", 2, 0.0); p.add_item("moss", 2, 0.0); p.add_item("sea_meat", 1, 0.0)
	U.open(); await w(0.2); ok("con la pentola", U.v == "pot"); ok("la griglia mostra solo ingredienti", U.shelf().map(func(x): return x[0]).all(func(k): return Cook.ING.has(k)) and U.shelf().size() == Cook.ING.size() - 0 , U.shelf())
	var cell = func(k): return U._cell(U.shelf().find_custom(func(x): return x[0] == k)).get_center()
	U.press(cell.call("leg")); ok("le zampe non vanno in pentola", U.put.is_empty()); U.press(cell.call("meat")); ok("uno solo non basta", not U.ready_to()); U.press(cell.call("fungus")); U.press(cell.call("fungus")); U.press(cell.call("water")); ok("scelti", U.put == ["meat", "fungus", "fungus", "water"] and U.ready_to(), U.put)
	U.press(U._slot(3).get_center()); ok("uno si toglie", U.put.size() == 3); U.press(cell.call("water")); ok("finche' non cuoce non manca niente", p.count("meat") == 4 and p.count("fungus") == 4)
	if foto: await w(0.2); await dev.shot("cu_scelta")
	var sips = p.sips(); U.press(U._go().get_center()); await w(1.5); ok("sta cuocendo", U.heat > 0.5 and p.count("potful") == 0); if foto: await dev.shot("cu_cuoce")
	await w(2.2); ok("pentola piena", p.count("potful") == 1 and p.count("pot") == 0, p.count("potful")); ok("ingredienti spesi", p.count("meat") == 3 and p.count("fungus") == 2 and p.sips() == sips - 1); var D = p.bag.first("potful").d
	ok("quattro porzioni, media del foraging", Cook.portions(D) == 4 and Cook.level(D) == 15 and Cook.tally(Cook.list(D)) == {"fungus": 2, "meat": 1, "water": 1}, [Cook.level(D), Cook.list(D)]); if foto: await w(0.2); await dev.shot("cu_pronto")
	U.press(U.PART.get_center()); ok("una porzione", p.count("dish") == 1 and Cook.portions(p.bag.first("potful").d) == 3 and p.count("bowl") == 1, [p.count("dish"), p.count("bowl")])
	# padella
	U.press(U._chip(1).get_center()); ok("ora la padella", U.v == "pan"); U.press(cell.call("root")); ok("le radici no", U.put.is_empty()); U.press(cell.call("leg")); U.press(cell.call("l_oil")); var vials = p.count("vial"); var oil = p.count("l_oil"); U.boil(); await w(3.4); ok("padella piena, l'ampolla torna", p.count("panful") == 1 and p.count("vial") == vials + 1 and p.count("l_oil") == oil - 1)
	U.close()
	# mangiare
	p.hunger = 40; p.thirst = 40; p.temp = -60; var h0 = p.max_hp(); p._select(Bal.HAND_ITEMS.find("dish")); await w(0.5); p.bot = {"x": 1, "use": true}; await w(3.2); p.bot = {"x": 1}; await w(0.3)
	ok("mangiata", p.count("dish") == 0 and p.meal == "dish" and p.fed > 280 and p.fed <= 300, [p.count("dish"), p.meal, p.fed]); ok("la ciotola resta", p.count("bowl") == 2, p.count("bowl")); ok("piu' vita massima, e le ferite si chiudono", p.max_hp() > h0 + 2.9 and p.hero.v("regrow") > 0.06, [p.max_hp() - h0, p.hero.v("regrow")]); ok("sazia, disseta, scalda", p.hunger > 50 and p.thirst > 50 and p.temp > -15, [p.hunger, p.thirst, p.temp])
	U.open(); U._last = "panful"; ok("dalla padella", U.portion()); U.close(); p.consume("dish"); ok("un altro piatto sostituisce il primo", p.hero.v("crit") > 0.0 and p.hero.v("regrow") == 0.0 and p.max_hp() == h0, p.meal_fx); if foto: g.hud.ui.toggle(); g.hud.ui.tab = 2; await w(0.4); await dev.shot("cu_borsa"); g.hud.ui.close(); U.open(); await w(0.2); U.tip.set_process(false); U.tip.tell({"k": "potful", "d": p.bag.first("potful").d, "acts": ["[Clic] prendi in mano, per posarla a terra"]}, Vector2(1160, 200)); await w(0.1); await dev.shot("cu_tip"); U.tip.tell({"k": "fungus", "n": 2, "d": 30.0}, Vector2(1160, 200)); await dev.shot("cu_tip2"); U.close()
	p.fed = 0.1; await w(0.4); ok("poi finisce", p.meal == "" and p.hero.v("crit") == 0.0)
	# a terra
	p._select(Bal.HAND_ITEMS.find("potful")); await w(0.6); ok("in mano", p.item() == "potful"); if foto: p.pitch = -0.2; await w(0.5); await dev.shot("cu_mano")
	p.sitting = false; p.yaw += PI; p.pitch = -0.9; await w(0.3); p.bot = {"x": 1, "tap_use": true, "use": true}; await w(0.5); p.bot = {"x": 1}; await w(0.5); var ids = Net.objs.keys().filter(func(k): return Net.objs[k].kind == "pot"); ok("posata", ids.size() == 1 and p.count("potful") == 0, ids.size())
	var id = ids[0]; near(Net.objs[id].data.pos, 1.0); await w(0.4); look(Net.objs[id].data.pos + Vector3.UP * 0.1); await w(0.4); ok("si mira", p.target.get("type", "") == "pot", p.target); if foto: await dev.shot("cu_terra")
	p._interact(); await w(0.4); ok("ci si serve", p.count("dish") == 1 and Cook.portions(Net.objs[id].data.d) == 2 and p.count("bowl") == 1, [p.count("dish"), Net.objs[id].data])
	p.bot = {"x": 1, "recover": true}; look(Net.objs[id].data.pos + Vector3.UP * 0.1); await w(1.9); p.bot = {"x": 1}; await w(0.3); ok("ripresa con dentro il resto", not Net.objs.has(id) and Cook.portions(p.bag.first("potful").get("d", -1.0)) == 2, Net.objs.keys())
	p._select(Bal.HAND_ITEMS.find("potful")); await w(0.5); p.pitch = -0.9; p.add_item("bowl", 2); await w(0.2); p.bot = {"x": 1, "tap_use": true, "use": true}; await w(0.5); p.bot = {"x": 1}; id = Net.objs.keys().filter(func(k): return Net.objs[k].kind == "pot")[0]
	for j in 3: g.liquids.serve(id); await w(0.3)
	ok("vuota resta una pentola", p.count("dish") == 3 and Net.objs[id].data.k == "pot", [p.count("dish"), Net.objs[id].data]); Net.take(id); await w(0.3); ok("e si riprende", p.count("pot") == 1)
	var n0 = p.count("bowl"); p.scrap(p.bag, p.bag.first("dish")); ok("svuotare una porzione rende la ciotola", p.count("bowl") == n0 + 1 and p.count("dish") == 2)
	# alchimia coi liquidi
	p.global_position = g.gen.rests[0].pos + Vector3(0, 0.4, 1.4); await w(0.4); for x in [["root", 2], ["powder", 2], ["fungus", 3], ["leg", 2], ["l_blood", 1]]: p.add_item(x[0], x[1])
	var v0 = p.count("vial"); var b0 = p.count("l_blood"); p.craft(rec("p_life")); ok("il sangue fa la pozione, l'ampolla resta sua", p.count("p_life") >= 1 and p.count("l_blood") == b0 - 1 and p.count("vial") == v0); p.drink("p_life"); ok("bevuta, l'ampolla torna", p.count("vial") == v0 + 1)
	p.add_item("l_piss", 1); p.add_item("wood", 1); v0 = p.count("vial"); var po = p.count("powder"); p.craft(rec("powder")); ok("salnitro dall'urina", p.count("powder") == po + 3 and p.count("vial") == v0 + 1)
	# livello dopo e campo: il numero viaggia
	main.hero.d = Hero.create("Prova", "bardo"); main.bank(0, 1) if main.has_method("bank") and false else null
	var c = main.camp; main.profile.stash = []; for x in [["pot", 1], ["bowl", 2], ["meat", 3], ["fungus", 2]]: c.put(x[0], x[1])
	var K = CookUi.new(); K.camp = c; add_child(K); K.open(); ok("al campo si cucina dal deposito", K.v == "pot" and K.shelf().size() == 3, K.shelf()); for k in ["meat", "meat", "fungus", "water"]: K.add(k)
	K.boil(); await w(3.4); ok("fatto al campo", c.count("potful") == 1 and c.count("meat") == 1 and c.count("fungus") == 1, main.profile.stash); K.portion(); ok("porzione nel deposito", c.count("dish") == 1 and c.count("bowl") == 1, main.profile.stash); K.queue_free()
	c.sort(); ok("riordinare non perde il piatto", main.profile.stash.any(func(s): return s[0] == "dish" and Cook.portions(float(s[2])) == 1), main.profile.stash)
	main.profile.stash = stash0; main._set_hero(mine); print("FALLITI ", fails); get_tree().quit()
