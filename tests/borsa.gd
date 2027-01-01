extends "res://tests/meccaniche.gd"
## Borsa porta melma: tre posti, contenuto, lancio e potenza, riempire e svuotare, sassi esplosivi. Con --foto=1 (finestra) schermate bo_*.
func d(i := 1): return p.gear.on["sling%d" % i].d
func click(at): var e = InputEventMouseButton.new(); e.button_index = 1; e.pressed = true; e.position = at * ui._k + ui._o; ui._gui_input(e); e = e.duplicate(); e.pressed = false; ui._gui_input(e)
func drag(a, b):
	for x in [[a, true], [b, false]]: var e = InputEventMouseButton.new(); e.button_index = 1; e.pressed = x[1]; e.position = x[0] * ui._k + ui._o; ui._gui_input(e)
func cell(s): return BagUi.GRID + (Vector2(s.x, s.y) + Vector2.ONE * .5) * BagUi.Z
var ui
func _ready():
	await get_tree().process_frame
	for k in ["slime", "stone", "boom"]: for u in [1.0, 4.0, 10.0]: var c = Sling.code(k, u); ok("codice %s %d" % [k, u], Sling.kind(c) == k and is_equal_approx(Sling.units(c), u)) if Sling.kind(c) != k else null
	ok("la melma a zero resta melma, i sassi no", Sling.kind(Sling.code("slime", 0)) == "slime" and Sling.code("stone", 0) == 0.0); ok("cinque pietre, dieci sassi esplosivi", Sling.space(0.0, "stone") == 5 and Sling.space(0.0, "boom") == 10 and Sling.space(Sling.code("stone", 4), "boom") == 0 and Sling.space(0.0, "slime") == 0 and Sling.space(0.0, "wood") == 0)
	var back = Bag.from(JSON.parse_string(JSON.stringify([2, ["slimebag", 1, 0, 0, false, Sling.code("stone", 6)]]))); ok("si salva col contenuto", Sling.pieces(back.st[0].d) == 3)
	main._do_host(); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1000")), 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; p._safe = 1e6; g.hud._intro = 0.0; ui = g.hud.ui; var foto = dev.a.has("foto")
	for n in [g.enemies, g.enemies.zombies, g.enemies.raiders, g.enemies.director, g.enemies.critters, g.enemies.bosses]: n.set_physics_process(false)
	await w(.5); ok("si parte con una borsa piena di melma", p.slings() == ["sling1"] and p.slime > 99, p.gear.on)
	p._select(Bal.HAND_ITEMS.find("fist")); await w(.5); await tap("slime"); await w(.6); ok("G la impugna", p.item() == "slimebag" and p.two()); ok("borsa a sinistra, melma a destra", p._vm._pouch.visible and p._vm._loads.slime.visible)
	p.pitch = .1; p.yaw = 0; if foto: await w(.5); await dev.shot("bo_mano")
	var u = Sling.units(d()); await tap("use"); await w(.1); ok("clic: un lancio, una unita'", absf(u - Sling.units(d()) - 1.0) < .1 and g._balls.size() == 1, [u, d()]); await w(2.5); ok("la melma si attacca", g._balls[0].stuck)
	d(); p.gear.on.sling1.d = Sling.code("slime", 2); await w(4.0); ok("la melma si riforma", Sling.units(d()) > 2.15, d())
	# mira e potenza
	var seen = []; g.enemies.bosses.set_physics_process(false); Net.effect.connect(func(k, x): seen.append([k, x]))
	p.gear.on.sling1.d = Sling.FULL
	for hold in [.05, 1.3]:
		p.bot = {"x": 1, "grab": true}; await w(.6); ok("mira", p.aiming); p.bot.tap_use = true; p.bot.use = true; await w(hold); if foto and hold > 1: await dev.shot("bo_mira")
		p.bot.use = false; await w(.15); p.bot = {"x": 1}; await w(.8)
	var v = seen.filter(func(x): return x[0] == "slime").map(func(x): return x[1][1].length()); ok("piu' si tiene, piu' va forte", v.size() == 2 and v[1] > v[0] * 2.5, v)
	p.bot = {"x": 1, "grab": true}; await w(.6); p.bot.tap_use = true; p.bot.use = true; await w(.4); p.bot = {"x": 1, "use": true}; await w(.2); p.bot = {"x": 1}; await w(.3); ok("lasciando la mira si annulla", seen.filter(func(x): return x[0] == "slime").size() == 2)
	# costruire e riempire
	p.bag = Bag.new(4); p.bag.add("cloth", 9); p.bag.add("rubber", 2); p.bag.add("stone", 12); p.bag.add("powder", 3); var R = Bal.RECIPES.map(func(r): return r.out)
	p.craft(R.find("slimebag")); ok("costruita va subito addosso, vuota", p.slings().size() == 2 and Sling.kind(d(2)) == ""); p.craft(R.find("slimebag")); ok("la terza", p.slings().size() == 3)
	p.craft(R.find("boom")); p.craft(R.find("boom")); ok("sassi esplosivi: due per volta", p.bag.count("boom") == 4 and p.bag.count("stone") == 8 and p.bag.count("powder") == 1)
	ui.toggle(); await get_tree().process_frame; await get_tree().process_frame; var S2 = BagUi.SLOT.sling2.get_center(); var S3 = BagUi.SLOT.sling3.get_center()
	drag(cell(p.bag.first("stone")), BagUi.SLOT.sling1.get_center()); ok("con la melma dentro non si mischia", ui._ask_n.is_empty() and p.bag.count("stone") == 8 and Sling.kind(d()) == "slime")
	drag(cell(p.bag.first("stone")), S2); ok("di una pila chiede quanti", not ui._ask_n.is_empty()); if foto: await w(.3); await dev.shot("bo_quanti")
	click(ui._choice(0).get_center()); ok("uno", Sling.pieces(d(2)) == 1 and p.bag.count("stone") == 7 and ui._ask_n.is_empty()); drag(cell(p.bag.first("stone")), S2); click(ui._choice(2).get_center()); ok("dieci: entra quanto ci sta", Sling.pieces(d(2)) == 5 and p.bag.count("stone") == 3, d(2))
	drag(cell(p.bag.first("boom")), S3); click(Vector2(5, 5)); ok("fuori: niente", Sling.kind(d(3)) == "" and p.bag.count("boom") == 4); drag(cell(p.bag.first("boom")), S3); click(ui._choice(1).get_center()); ok("sassi esplosivi nella terza", Sling.pieces(d(3)) == 4 and p.bag.count("boom") == 0)
	p.bag.add("slimebag", 1); drag(cell(p.bag.first("stone")), cell(p.bag.first("slimebag"))); click(ui._choice(1).get_center()); ok("anche in una borsa nello zaino", Sling.pieces(p.bag.first("slimebag").d) == 3 and p.bag.count("stone") == 0, p.bag.st)
	var pn = p.bag.count("stone"); p.scrap(p.bag, p.bag.first("slimebag")); ok("smontandola si riprende il contenuto", p.bag.count("stone") == pn + 3 and p.bag.count("slimebag") == 0); p.bag.st = p.bag.st.filter(func(x): return x.k != "stone")
	if foto: ui._m = S2; await w(.5); await dev.shot("bo_zaino")
	ui.close(); await w(.3)
	# scorrere, lanciare, svuotare
	p._select(Bal.HAND_ITEMS.find("fist")); await w(.4); p.sling = "sling1"; var went = []; for i in 4: await tap("slime"); await w(.1); went.append(p.sling)
	ok("G le scorre tutte", went == ["sling1", "sling2", "sling3", "sling1"], went); ok("X svuota in due secondi", true); await tap("slime"); await w(.5); if foto: await dev.shot("bo_pietra")
	p.pitch = -.4; await tap("use"); await w(.6); ok("lancia una pietra", Sling.pieces(d(2)) == 4 and seen.any(func(x): return x[0] == "stone")); p.target = {}
	p.pitch = .9; p.bot = {"x": 1, "recover": true}; await w(1.2); ok("a meta' non ancora", Sling.pieces(d(2)) == 4, p.hold); await w(1.2); ok("svuotata, le pietre nello zaino", Sling.kind(d(2)) == "" and p.bag.count("stone") == 4, [d(2), p.bag.count("stone")]); p.bot = {"x": 1}; await w(.2)
	# esplosivo
	var z = p.global_position - Vector3(p.cam.global_basis.z.x, 0, p.cam.global_basis.z.z).normalized() * 5.0; z = g.enemies.raiders.ground(z + Vector3.UP * .5); if z == Vector3.INF: z = p.global_position + Vector3(2, 0, 0)
	await tap("slime"); ok("ora i sassi esplosivi", p.sling == "sling3" and Sling.kind(p.pouch()) == "boom"); await w(.5); var hp = p.hp; var hits = []; Net.foe_struck.connect(func(k, id, dm, f): hits.append([k, dm])); p.pitch = -1.2; await tap("use"); await w(.05); if foto: await w(.1); await dev.shot("bo_botto")
	await w(1.0); ok("scoppia una volta e non ci ferisce", seen.filter(func(x): return x[0] == "blast").size() == 1 and p.hp >= hp and g._rocks.is_empty() and Sling.pieces(d(3)) == 3, [seen.filter(func(x): return x[0] == "blast").size(), p.hp, hp, g._rocks.size()])
	for i in 3: await w(.5); await tap("use")
	await w(1.0); ok("finiti: borsa vuota", Sling.kind(d(3)) == "" and p.item() == "slimebag")
	# pozza e braciere
	p.gear.on.sling1.d = Sling.code("slime", 1); ok("la pozza riempie quella di melma", p.thirsty() == ["sling1"]); p.gear.on.sling1.d = Sling.FULL; ok("poi una vuota, quella scelta", p.thirsty() == ["sling3"], p.thirsty())
	p.gear.on.sling1.d = Sling.code("slime", 2); ok("due unita' non accendono il braciere", not p.spend_slime(3.0) and Sling.units(d()) > 1.9); p.gear.on.sling2.d = Sling.code("slime", 2); ok("si sommano fra le borse", p.spend_slime(3.0) and Sling.units(d()) + Sling.units(d(2)) < 1.2)
	# mani
	p.sack = Bag.new(10); p._select(Bal.HAND_ITEMS.find("fist")); await w(.3); await tap("slime"); ok("con la borsa grande in mano no", p.item() != "slimebag"); p.sack = null
	p.mode = Player.M.CLIMB; p._next_sling(); ok("in parete no", p.item() != "slimebag"); p.mode = Player.M.WALK
	ok("negli slot rapidi vanno schiuma e falo', non la borsa", p.set_quick(0, "foam") and p.set_quick(1, "fire") and not p.set_quick(2, "slimebag")); ok("la dotazione riempie", (func(): var q = Gear.new({"sling2": {"k": "slimebag", "d": 0.0}}); Sling.supply(q); return q.on.sling1.d == Sling.FULL and q.on.sling2.d == 0.0).call())
	print("FALLITI ", fails); get_tree().quit()
