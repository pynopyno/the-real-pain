extends "res://tests/meccaniche.gd"
## Inventario del concept (0.27): zone, cintura, ninnoli, vestiti, slot rapidi, ritorno al campo. --foto=1 con finestra: eq_*.
func holes(b):      # sovrapposizioni o oggetti fuori dalle caselle giuste
	for s in b.st: if not b.fits(s.k, s.x, s.y, s.r, s): return s
	return {}
func only(l, k): return l.filter(func(s): return s.k == k)
func _ready():
	await get_tree().process_frame; var mine = main.profile.hero; Bag.pockets = 0
	# griglia: le stesse caselle del disegno
	var n = []; for k in 6: n.append(Bag.new(k, 3).cells.size())
	ok("caselle: 20, 38, 56, 72, 88, 100", n == [20, 38, 56, 72, 88, 100], n)
	var b = Bag.new(5, 3); ok("in cintura entra tutto, a mano", b.fits("ration", -2, 0, false) and b.fits("rope", -2, 0, false) and b.fits("ration", 0, 0, false))
	ok("viola chiuso senza ninnolo", not b.fits("metal", 6, 8, false)); b.add("charm", 2); ok("ninnoli nelle gialle", b.charms() == 2 and b.fits("metal", 6, 8, false) and b.fits("metal", -2, 8, false), b.data())
	b.st.append({"k": "metal", "n": 1, "x": -2, "y": 8, "r": false, "d": -1}); ok("ninnolo bloccato se il viola e' pieno", b.charm_stuck()); b.st.pop_back(); ok("libero se e' vuoto", not b.charm_stuck())
	b = Bag.new(5, 3); b.add("charm", 2); for i in 200: b.add(["metal", "rope", "pistol", "club", "L2", "ration", "boots"][i % 7], 1)
	var many = func(x): return ["metal", "rope", "pistol", "club", "L2", "ration", "boots", "charm"].map(func(k): return x.count(k))
	ok("piena, niente si sovrappone", holes(b).is_empty(), holes(b)); var w0 = many.call(b); b.sort(); ok("riordinata, non perde niente", many.call(b) == w0 and holes(b).is_empty()); var bb = Bag.from(JSON.parse_string(JSON.stringify(b.data()))); bb.gird(3); ok("salvata e riletta", bb.weight() == b.weight() and holes(bb).is_empty() and typeof(bb.st[0].x) == TYPE_INT)
	var kk = b.gird(0); ok("senza cintura la roba esce", not kk.is_empty() and holes(b).is_empty(), kk.size())
	for k in Bal.THINGS:
		var I = Bal.THINGS[k]
		if I.has("wear"): if Gear.new({}).place(k) == "" or (I.wear != "belt" and not I.has("fx") and k != "armor" and not I.wear in ["shield", "sling"]) or Gear.tell(k).contains("%d"): ok("capo " + k, false, Gear.tell(k))
	# in gioco
	main._set_hero(Hero.create("Prova", "veterano")); main._do_host(); await w(0.2); Net.start_expedition(int(dev.a.get("seed", "1001")), 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; g.hud._intro = 0.0; for s in [g.enemies, g.enemies.zombies, g.enemies.raiders, g.enemies.director]: s.set_physics_process(false)
	await w(1.0); ok("parte con la cintura e 4 slot", p.gear.worn("belt0") and p.gear.quick() == 4 and p.bag.cells.size() == 16 and p.quicks.slice(0, 2) == ["pistol", "bandage"] and p.quicks[2] in ["flask", "ration"], p.quicks); ok("niente a terra", Net.objs.is_empty(), Net.objs.values().map(func(o): return o.data.get("items")))
	p.bot = {"x": 1, "tap_slot2": true}; await w(0.2); p.bot = {"x": 1, "tap_slot1": true}; await w(0.2); ok("tasto 1: pistola", p.item() == "pistol"); p.bot = {"x": 1, "tap_slot7": true}; await w(0.2); ok("slot chiuso", p.item() == "pistol")
	var U = g.hud.ui
	var use = func(k): p.use_from(p.bag, only(p.bag.st, k)[0], U)
	var belted = Bag.new(2, 1); belted.add("machete", 1); var hung = belted.weight(); var s0 = belted.first("machete"); var on = belted.hung(s0); s0.x = 0; s0.y = 2; s0.r = false
	ok("in cintura non pesa, nello zaino si'", on and hung == 0.0 and not belted.hung(s0) and is_equal_approx(belted.weight(), Bal.info("machete").kg), [on, hung, belted.weight()])
	belted = Bag.new(2, 1); belted.add("axe", 1); ok("anche un'arma lunga appesa", belted.hung(belted.st[0]) and belted.weight() == 0.0, belted.st); belted.add("metal", 3); ok("il resto pesa", is_equal_approx(belted.weight(), 3 * Bal.info("metal").kg), belted.weight())
	var old = p.bag; var worn = p.gear.weight(); p.bag = Bag.new(0, 1); ok("a mani vuote pesa solo cio' che si indossa", is_equal_approx(p.weight(), worn) and p.load_walk() == 1.0 and Hud.load_col(p, Hud.DIM) == Hud.DIM and BagUi.load_text(p).contains("passo pieno"), [p.weight(), worn])
	p.bag = Bag.new(5, 1); for i in 60: p.bag.add("metal", 90)
	print("  carico ", p.weight(), " passo ", p.load_walk()); ok("carico: rallenta e lo dice", p.load_walk() < 1.0 and Hud.load_col(p, Hud.DIM) != Hud.DIM and BagUi.load_text(p).contains("più piano"), BagUi.load_text(p)); p.bag = Bag.new(5, 1)
	while p.load_f() < 0.61: p.bag.add("metal", 1)
	var th0 = p.thirst; p.thirst = 0.0; ok("al 61%: ambra, rallenta poco, dice la sete", Hud.load_col(p, Hud.DIM) == Hud.YEL and p.load_walk() > 0.88 and BagUi.load_text(p).contains("sete"), [p.load_walk(), BagUi.load_text(p)]); p.thirst = th0; p.bag = old
	p.bag.grow(2); p.bag.add("machete", 1); p.add_item("belt", 1); use.call("belt"); ok("seconda cintura: altre 4 caselle e 7 slot", p.gear.on.belt2.k == "belt" and p.bag.cells.size() == 56 and p.gear.quick() == 7); p.add_item("pouch", 1); use.call("pouch"); ok("8 slot al massimo", p.gear.quick() == 8 and p.count("belt0") == 1, p.gear.on)
	var c0 = p.hero.v("climb_cost"); for i in 2: p.add_item("glove", 1); use.call("glove")
	ok("due guanti", p.gear.on.has("handl") and p.gear.on.has("handr") and is_equal_approx(p.hero.v("climb_cost") - c0, 0.10))
	p.add_item("medal", 2); var h0 = p.max_hp(); use.call("medal"); ok("accessorio", p.max_hp() == h0 + 8); use.call("medal"); ok("non due uguali", p.max_hp() == h0 + 8 and p.count("medal") == 1)
	p.add_item("armor", 1); use.call("armor"); p.hp = 100; p.struck(20, p.chest() + Vector3.FORWARD, 0, false, "prova"); ok("protezioni addosso si consumano", p.armor < 50 and p.armor > 40, p.armor); var ar = p.armor; p.add_item("coat", 1); use.call("coat"); ok("cambio: le vecchie tornano nello zaino, usate", p.armor == 0.0 and p.gear.on.body.k == "coat" and is_equal_approx(only(p.bag.st, "armor")[0].d, ar))
	use.call("armor"); p.struck(500, p.chest() + Vector3.FORWARD, 0, false, "prova") if false else null; p.hp = 100; for i in 6: p.hp = 100; p.struck(20, p.chest() + Vector3.FORWARD, 0, false, "prova")
	ok("a pezzi: il posto si libera", not p.gear.on.has("body")); p.hp = 100
	# mouse
	p.quicks = ["machete", "pistol", "bandage", "ration", "", "", "", ""]
	for k in ["helmet", "trousers", "boots", "tooth", "compass", "coat"]: p.add_item(k, 1); if k != "boots": use.call(k)
	U.toggle(); await w(0.2); var at = func(q): return U._o + q * U._k
	var click = func(q, down, btn = MOUSE_BUTTON_LEFT): var e = InputEventMouseButton.new(); e.position = q; e.pressed = down; e.button_index = btn; U._gui_input(e)
	var pos = func(k): var s = only(p.bag.st, k)[0]; return at.call(U.GRID + (Vector2(s.x, s.y) + Vector2(Bag.size_of(k, s.r)) * 0.5) * U.Z)
	click.call(pos.call("boots"), true); click.call(at.call(U.SLOT.feet.get_center()), false); ok("trascinati ai piedi", p.gear.on.has("feet") and p.count("boots") == 0)
	click.call(at.call(U.SLOT.head.get_center()), true); click.call(at.call(U.SLOT.legs.get_center()), false); ok("il casco non va alle gambe", p.gear.on.head.k == "helmet" and p.gear.on.legs.k == "trousers")
	click.call(at.call(U.SLOT.acc1.get_center()), true); click.call(at.call(U.SLOT.acc6.get_center()), false); ok("accessorio spostato", p.gear.on.has("acc6") and not p.gear.on.has("acc1"))
	click.call(at.call(U.SLOT.head.get_center()), true, MOUSE_BUTTON_RIGHT); ok("clic destro toglie", not p.gear.on.has("head") and p.count("helmet") == 1); use.call("helmet")
	click.call(pos.call("rope"), true); click.call(g.hud._quick_rect(5).get_center(), false); ok("corda trascinata nello slot 6", p.quicks[5] == "rope" and p.count("rope") == 1, p.quicks)
	click.call(pos.call("machete"), true); click.call(g.hud._quick_rect(5).get_center(), false); ok("scambio fra slot", p.quicks[5] == "machete" and p.quicks[0] == "rope", p.quicks); p.quicks[0] = "machete"; p.quicks[5] = "rope"
	p.bag.grow(5); p.add_item("charm", 1); p.bag.st.append({"k": "metal", "n": 3, "x": 6, "y": 8, "r": false, "d": -1}); click.call(pos.call("charm"), true); ok("il ninnolo non si solleva", U._drag.is_empty() and p.count("charm") == 1)
	U.tab = 1; for x in [["cloth", 9], ["metal", 6], ["rubber", 4]]: p.add_item(x[0], x[1])
	var ri = Bal.RECIPES.find_custom(func(r): return r.out == "glove"); click.call(at.call(U._row(ri).get_center()), true); ok("cuce un guanto", p.count("glove") == 1)
	p.sack = Bag.new(10); p.sack.add("wood", 5); p.fed = 60; p.venom = 8; p.fatigue = 40
	ok("tutto ancora al suo posto", holes(p.bag).is_empty(), holes(p.bag)); ok("niente a terra", Net.objs.is_empty(), Net.objs.size())
	if not U.visible: U.toggle()
	p.thirst = 0.0; U._m = Vector2(BagUi.LEFT + 420, BagUi.BAR + 12); var told = U._ask(); ok("il mouse sui kg spiega il peso", told.get("title", "") == "Peso" and told.text.contains("sete"), told)
	if dev.a.has("foto"):
		U.tip.set_process(false); U.tip.tell(told, at.call(U._m)); await w(0.3); U.tip.tell(told, at.call(Vector2(BagUi.LEFT + 420, BagUi.BAR + 12))); await dev.shot("eq_peso"); U.tip.set_process(true)
		for q in [["eq_vestiti", U.SLOT.belt2.get_center()], ["eq_oggetto", (pos.call("pistol") - U._o) / U._k]]: Input.warp_mouse(at.call(q[1])); await w(0.4); await dev.shot(q[0])
		U.tab = 0; await w(0.2); await dev.shot("eq_attrezzi")
	U.close(); await w(0.3); if dev.a.has("foto"): await dev.shot("eq_hud")
	# livello dopo e ritorno al campo
	p.sack = null; p.add_item("L2", 1); var cr = main.profile.credits; var keep = p.gear.on.keys(); p.mags["pistol"] = 5; var bl = p.count("bullets"); g.teleport_home() if g.has_method("teleport_home") else null; await w(0.3)
	ok("a casa: vestiti, zaino e oggetti restano, il bottino va nel deposito", main.hero.d.gear.keys() == keep and main.hero.d.bag[0] == 5 and main.profile.credits == cr and main.camp.count("L2") >= 1 and not main.hero.d.bag.slice(1).any(func(s): return s[0] == "L2") and main.hero.d.bag.slice(1).any(func(s): return s[0] == "charm"))
	main.hero = Hero.new(JSON.parse_string(JSON.stringify(main.hero.d))); main.profile.hero = main.hero.d; ok("al campo la scheda conta i vestiti", main.hero.v("climb_cost") >= 0.10); await w(6.5)
	main._lobby(); await w(0.3); if dev.a.has("foto"): await dev.shot("eq_campo"); main._sheet(); await w(0.3); await dev.shot("eq_scheda")
	var pk = main.packed(); ok("la nuova dotazione completa, non raddoppia", pk[0].count("machete") <= 1 and pk[0].count("pistol") == 1 and pk[0].count("piton") >= 18 and pk[0].count("bullets") >= bl + 5 and holes(pk[0]).is_empty(), pk[0].count("piton"))
	Net.start_expedition(1001, 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	await w(0.5); p = g.player; ok("si riparte con tutto addosso", p.gear.on.keys().size() == keep.size() and p.bag.kind == 5 and p.gear.quick() == 8 and p.quicks[5] == "rope" and holes(p.bag).is_empty(), p.quicks)
	p._safe = 0.0; p.damage(9999, "prova"); await w(7.0); ok("morto: perso tutto", not main.hero.exists() and main.hero.gear().on.keys() == ["belt1", "sling1"] and main.packed()[0].kind == 0)
	main.profile.graves = []; main._set_hero(mine); print("FALLITI ", fails); get_tree().quit()
