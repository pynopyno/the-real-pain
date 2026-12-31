extends "res://tests/armi.gd"
## Impugnare, indossare e mettere in spalla da terra senza raccogliere (0.50). --foto=1 con finestra: ma_im_*.
func ids(kind): return Net.objs.keys().filter(func(i): return Net.objs[i].kind == kind)
func lay(k, n = 1, d = -1.0):      # un oggetto davanti ai piedi, e lo si guarda
	for i in ids("drop") + ids("bag"): Net._remove.rpc(i, "break")
	await w(0.2); p.global_position = home; p.velocity = Vector3.ZERO; await w(0.2)
	Net.place("drop", {"pos": g.gen.drop(home + ahead * 1.2 + Vector3.UP) + Vector3.UP * 0.03, "items": {k: n}, "dur": {k: d}}); await w(0.3); await face("drop")
func face(kind): await aim(Net.objs[ids(kind)[0]].data.pos + Vector3.UP * 0.1); await w(0.25)
func long(): p.bot = {"x": 1, "tap_interact": true, "interact": true}; await w(0.8); p.bot = {"x": 1}; await w(0.4)
func short(): p.bot = {"x": 1, "tap_interact": true}; await w(0.5); p.bot = {"x": 1}
func full(kind): p.bag = Bag.new(kind, p.gear.belts()); while p.bag.add("metal", 6) == 0: pass
var home; var ahead
func _ready():
	await get_tree().process_frame; var foto = dev.a.has("foto")
	main.hero = Hero.new({}); main._do_host(); await w(0.2); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1001")), 0.3); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; p._safe = 1e6; g.hud._intro = 0.0; E = g.enemies
	E.director.set_physics_process(false); E.nests.clear(); E.sims.clear(); E.zones.clear(); E.zombies.men.clear(); E.raiders.groups.clear(); E.raiders.men.clear(); E.critters.all.clear(); await w(1)
	home = p.global_position; ahead = Vector3(-sin(p.yaw), 0, -cos(p.yaw)); var U = g.hud.ui
	# zaino pieno: in mano lo stesso
	full(1); p._select(Bal.HAND_ITEMS.find("fist")); var n0 = p.count("metal"); await lay("axe2", 1, 20.0); ok("lo dice", p.target.get("text", "").contains("impugna"), p.target); if foto: await pic("im_mira")
	await long(); ok("impugnata a zaino pieno", p.item() == "axe2" and p.bag.held().get("k", "") == "axe2" and ids("drop").is_empty() and p.count("metal") == n0, [p.item(), p.bag.held(), ids("drop").size()])
	ok("tiene l'usura", p.bag.uses("axe2") == 20, p.bag.uses("axe2")); ok("pesa", is_equal_approx(p.bag.weight(), n0 * Bal.info("metal").kg + Bal.info("axe2").kg), p.bag.weight())
	p._blow_t = 0; p.stamina = 100; await tap("use"); await w(0.8); ok("si usa", p.item() == "axe2" and p.melee() == "axe2")
	U.toggle(); await w(0.2); U._m = BagUi.HELD.get_center(); ok("si vede nella borsa", U._ask().get("k", "") == "axe2", U._ask()); if foto: await pic("im_borsa")
	U._m = BagUi.HELD.get_center(); U._press(false); ok("si prende col mouse", U._drag.get("s", {}).get("k", "") == "axe2" and p.bag.held().is_empty()); U._back(); ok("e torna in mano", p.bag.held().get("k", "") == "axe2"); U.close()
	ok("si salva", Bag.from(JSON.parse_string(JSON.stringify(p.bag.data()))).held().get("k", "") == "axe2")
	await lay("spear", 1); await long(); ok("ne impugno un'altra: la prima resta a terra", p.item() == "spear" and p.count("axe2") == 0 and ids("drop").size() == 1 and Net.objs[ids("drop")[0]].data.items.has("axe2"), [p.item(), ids("drop").size()])
	p._select(Bal.HAND_ITEMS.find("fist")); await w(0.4); ok("passo ad altro: a terra", p.count("spear") == 0 and ids("drop").size() == 2)
	# pistola impugnata e colpo di mischia: non cade
	p.bag.remove("metal", 6); p.bag.add("club", 1); full(1); p.bag.st.pop_back(); await lay("pistol"); await long(); p._blow_t = 0; p.stamina = 100; await tap("melee"); await w(1.6); ok("V non fa cadere la pistola", p.item() == "pistol" and p.count("pistol") == 1, p.item())
	# con posto: passando ad altro va via da sola
	p.bag = Bag.new(3, p.gear.belts()); p._select(Bal.HAND_ITEMS.find("fist")); await lay("maul"); await long(); ok("con posto: impugnato, zaino libero", p.item() == "maul" and p.bag.held().get("k", "") == "maul"); p._select(Bal.HAND_ITEMS.find("fist")); ok("poi nello zaino", p.count("maul") == 1 and p.bag.held().is_empty() and p.bag.st[0].x < 10)
	# tocco breve: come prima
	await lay("club", 1); await short(); ok("tocco breve: raccolto", p.count("club") == 1 and p.bag.held().is_empty() and p.item() == "fist", [p.item(), p.bag.data()])
	await lay("metal", 3); ok("cio' che non si impugna non lo propone", not p.target.get("text", "").contains("tieni"), p.target.get("text", "")); await tap("interact"); await w(0.4); ok("e si raccoglie subito", p.count("metal") == 3)
	# vestiti
	full(1); p.gear.on.erase("feet"); await lay("boots", 1); ok("lo dice: indossa", p.target.text.contains("indossa")); await long(); ok("indossati a zaino pieno", p.gear.on.get("feet", {}).get("k", "") == "boots" and ids("drop").is_empty())
	# zaini
	p.bag = Bag.new(0, p.gear.belts()); p.bag.add("bandage", 1); await lay("oldpack"); ok("lo dice: in spalla", p.target.text.contains("in spalla")); await long(); ok("zaino in spalla", p.bag.kind == 1 and p.count("bandage") == 1 and p.count("oldpack") == 0, p.bag.data())
	for i in 12: p.bag.add("wood", 5)
	var big = Bag.new(3); big.add("rope", 1); big.add("serum", 1); for i in ids("drop"): Net._remove.rpc(i, "break")
	Net.place("bag", {"pos": g.gen.drop(home + ahead * 1.2 + Vector3.UP) + Vector3.UP * 0.02, "bag": big.data(), "name": "Zaino di prova"}); p.global_position = home; await w(0.4); await face("bag")
	ok("lo scambio e' proposto", p.target.text.contains("in spalla"), p.target.text); if foto: await pic("im_zaino")
	await long(); await w(0.4); ok("scambiato: il suo in spalla, il mio a terra", p.bag.kind == 3 and p.count("rope") == 1 and p.count("bandage") == 1 and p.sack == null and ids("bag").size() == 1 and int(Net.objs[ids("bag")[0]].data.bag[0]) == 1, [p.bag.kind, ids("bag").size(), p.bag.data()])
	# morte: cio' che impugno cade
	full(1); await lay("axe2"); await long(); p._safe = 0.0; p.hp = 1; p.damage(9999, "prova"); await w(1.0); ok("da morto cade accanto", ids("drop").any(func(i): return Net.objs[i].data.items.has("axe2")))
	print("FALLITI ", fails); get_tree().quit()
