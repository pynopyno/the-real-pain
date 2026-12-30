extends "res://tests/meccaniche.gd"
## Campo base (0.29): deposito, banco, mercante, contratti, storia. --foto=1 con finestra: ca_*.
func total(): return main.profile.stash.reduce(func(a, s): return a + int(s[1]), 0)
func rec(k): return Bal.RECIPES.find_custom(func(r): return r.out == k)
func _ready():
	await get_tree().process_frame; var mine = main.profile.duplicate(true); var c = main.camp; var P = main.profile
	for x in [["stash", []], ["jobs", []], ["taken", []], ["sold", []], ["story", 0], ["tale", 0], ["day", 3], ["salt", 77], ["credits", 0], ["best", 0], ["know", []], ["up", {}], ["trophies", [0, 0, 0]]]: P[x[0]] = x[1]
	main._set_hero(Hero.create("Prova", "guerriero")); Bag.pockets = 0
	# regole: tutto cio' che si vende o si regala esiste e ha un prezzo
	for k in Camp.PRICE: if k != "schema" and not (Bal.ITEMS.has(k) or Bal.THINGS.has(k)): ok("prezzo di " + k, false)
	for k in Camp.OFFERED + Camp.COUNTER.map(func(x): return x[0]): if not Camp.PRICE.has(k): ok("in vendita " + k, false)
	for r in Bal.RECIPES:      # costruire per rivendere non rende
		var o = "oldpack" if r.out == "pack" else r.out; var mats = 0
		for k in r.need: if k != "water": mats += Camp.PRICE[k] * r.need[k]
		if c.worth(o, r.get("n", 1)) > mats: ok("rivendita di " + o, false, [c.worth(o, r.get("n", 1)), mats])
	for k in Camp.PRICE: if k != "schema" and c.worth(k) >= c.cost(k): ok("compra e rivendi " + k, false)
	for j in Hero.JOBS.values(): for k in j.kit: ok("non compra la dotazione: " + k, c.worth(k) == 0)
	# deposito
	c.put("metal", 14); ok("pile da 6", P.stash.map(func(s): return s[1]) == [6, 6, 2] and c.count("metal") == 14, P.stash); c.take("metal", 7); ok("tolti", c.count("metal") == 7)
	for i in 60: c.put("club", 1)
	ok("pieno a %d" % Camp.SLOTS, P.stash.size() == Camp.SLOTS and c.put("club", 1) == 1); ok("il bottino entra lo stesso", c.put("L2", 1, -1, true) == 0); P.stash = []
	c.put("metal", 8); c.put("coat", 1); c.put("club", 1, 4); c.sort(); var n0 = total(); ok("riordinato", n0 == 10 and c.count("metal") == 8)
	ok("nello zaino", c.pack(P.stash.find_custom(func(s): return s[0] == "club")) == "" and c.bag().uses("club") == 4 and c.count("club") == 0)
	ok("indossa", c.dress(P.stash.find_custom(func(s): return s[0] == "coat")) == "" and main.hero.v("cold") > 0.3 and c.count("coat") == 0); c.undress("body"); ok("spoglia", c.count("coat") == 1 and not main.hero.d.gear.has("body"))
	ok("di nuovo nel deposito, usata", c.store("bag", c.bag().st.find_custom(func(s): return s.k == "club")) == "" and P.stash.any(func(s): return s[0] == "club" and int(s[2]) == 4))
	c.put("rope", 1); c.pack(P.stash.find_custom(func(s): return s[0] == "rope")); c.undress("belt1"); ok("senza cintura niente si perde", c.count("rope") + c.bag().count("rope") == 1 and c.count("belt0") == 1); c.dress(P.stash.find_custom(func(s): return s[0] == "belt0"))
	ok("la dotazione completa cio' che ho messo", main.packed()[0].count("rope") == 1 and main.packed()[0].count("piton") == 18 and main.packed()[1].is_empty(), main.packed()[1])
	n0 = total(); var ro = c.bag().count("rope"); main.profile = JSON.parse_string(JSON.stringify(P)); P = main.profile; main.hero = Hero.new(P.hero); ok("salvato e riletto", total() == n0 and c.bag().count("rope") == ro); c.put("metal", 1); ok("e si usa ancora", c.count("metal") == 9)
	# banco
	P.stash = []; ok("senza materiali non si fa", not c.can_make(rec("boots"))); c.put("cloth", 8); c.put("rubber", 5); c.put("root", 2); c.make(rec("boots")); ok("stivali", c.count("boots") == 1 and c.count("cloth") == 6 and c.count("rubber") == 2)
	c.put("vial", 1); c.put("meat", 1); c.make(rec("p_vigor")); ok("pozione: l'acqua al campo c'e'", c.count("p_vigor") >= 1 and c.count("root") == 0 and c.count("vial") == 0); c.make(rec("pack")); ok("zaino", c.count("oldpack") == 1 and c.count("cloth") == 0); ok("gli schemi servono anche qui", not c.can_make(rec("hook")))
	# mercante
	ok("senza crediti no", c.buy("metal", 3) != "" and c.count("metal") == 0); P.credits = 2000; var c0 = P.credits; c.buy("metal", 3); ok("comprato", c.count("metal") == 3 and P.credits == c0 - c.cost("metal", 3))
	var o = c.offers(); ok("cinque arrivi diversi, stabili", o.size() == 5 and o == c.offers(), o); var oi = o.find_custom(func(k): return k != "schema"); c.buy_offer(oi); c0 = P.credits; c.buy_offer(oi); ok("uno solo di ciascuno", P.credits == c0 and c._sold() == [oi])
	var full = c.cost("coat"); main._set_hero(Hero.create("Prova", "cuoco")); ok("il carisma fa sconti", c.cost("coat") < full and c.worth("L2") > 170, [full, c.cost("coat"), c.worth("L2")]); main._set_hero(Hero.create("Prova", "guerriero"))
	c.put("L3", 1, -1, true); c.put("L0", 2, -1, true); P.jobs = [{"id": "x", "who": "Prova", "text": "", "kind": "bring", "what": "L3", "n": 1, "have": 0, "cr": 50, "gift": {"schema": 1}}]
	ok("il tesoro promesso non si vende", c.spare_loot() == [2, 50], c.spare_loot()); c0 = P.credits; c.sell_loot(); ok("venduti gli altri", P.credits == c0 + 50 and c.count("L3") == 1 and c.count("L0") == 0)
	# contratti
	ok("pronto", c.ready_n() == 1); c.deliver(0); ok("consegnato e pagato, con lo schema", c.count("L3") == 0 and P.credits == c0 + 100 and P.know.size() == 1 and P.jobs.is_empty()); c.deliver(-1); ok("la storia non si salta", int(P.story) == 0)
	var seen = {}; for d in 400:
		P.day = d; P.best = (d % 6) * 700; P.taken = []
		var B = c.board(); if B.size() != Camp.BOARD: ok("bacheca", false, B)
		for j in B:
			seen[j.kind] = true; if j.cr < 20 or j.cr > 2500 or j.n < 1 or Camp.ask(j).contains("%") or Camp.pay(j) == "": ok("contratto", false, j)
	ok("ogni tipo di contratto, stesso giorno stessa bacheca", seen.size() == 7 and c.board() == c.board(), seen.keys()); P.day = 3; P.best = 0; P.taken = []
	for i in 3: c.accept(c.board()[0])
	ok("tre al massimo, e spariscono dalla bacheca", P.jobs.size() == 3 and not c.accept(c.board()[0]) and c.board().size() == 2); c.drop(0); ok("rinuncia", P.jobs.size() == 2)
	if dev.a.has("foto"):
		for x in [["metal", 14], ["cloth", 9], ["coat", 1], ["tooth", 1], ["L1", 1], ["L4", 1], ["L0", 3], ["meat", 5], ["fungus", 4], ["pistol", 1], ["serum", 2], ["boots", 1], ["soup", 2], ["hook", 1]]: c.put(x[0], x[1], -1, true)
		P.credits = 640; main._do_host(); await w(0.4); await dev.shot("ca_campo"); var U = main.camp_ui
		U.open("stash"); await w(0.4); await dev.shot("ca_deposito"); U.tab = 2; U.open("stash"); await w(0.3); await dev.shot("ca_cucina"); U.open("shop"); await w(0.4); await dev.shot("ca_mercante"); U.open("jobs"); await w(0.4); await dev.shot("ca_contratti"); U.open("work"); await w(0.4); await dev.shot("ca_officina")
	else: main._do_host(); await w(0.2)
	for k in ["stash", "shop", "jobs", "work"]:
		main.camp_ui.open(k); await get_tree().process_frame; await get_tree().process_frame; var hi = main.ui.get_child(1).get_child(0).get_combined_minimum_size(); ok("sta nello schermo: " + k, hi.x <= 1420 and hi.y <= 800 and main.ui.name != "Lobby", hi)
	# in spedizione
	P.jobs = []; for q in [["kill", "spider", 2], ["lit", "", 1], ["cache", "", 1], ["bring", "L1", 1]]: P.jobs.append({"id": q[0], "who": "Banco dei Debiti", "text": "", "kind": q[0], "what": q[1], "n": q[2], "have": 0, "cr": 100, "gift": {}})
	P.stash = []; Net.start_expedition(int(dev.a.get("seed", "1001")), 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; g.hud._intro = 0.0; for s in [g.enemies, g.enemies.zombies, g.enemies.raiders, g.enemies.director]: s.set_physics_process(false)
	await w(0.5); Net.send_effect("spider_die", [-5, p.chest(), Vector3.UP]); await w(0.1); ok("un ragno contato", int(P.jobs[0].have) == 1); Net.send_effect("spider_die", [-6, p.chest(), Vector3.UP]); Net.send_effect("spider_die", [-7, p.chest(), Vector3.UP]); await w(0.1); ok("due, e non oltre", int(P.jobs[0].have) == 2)
	main._deed("lit"); Net.open_cache(0); await w(0.3); ok("braciere e cassa", int(P.jobs[1].have) == 1 and int(P.jobs[2].have) == 1, [P.jobs[1].have, P.jobs[2].have])
	p.bag.grow(2); p.add_item("L1", 1); p.add_item("metal", 4); g.hud.ui.toggle(); g.hud.ui.deeds = true; await w(0.4)
	if dev.a.has("foto"): await dev.shot("ca_tab")
	g.hud.ui.close(); var d0 = int(P.day); g.teleport_home(); await w(0.3); ok("a casa: tesoro nel deposito, materiali nello zaino", c.count("L1") >= 1 and c.bag().count("metal") >= 4 and c.bag().count("L1") == 0, [c.count("L1"), c.bag().data(), P.stash])
	await w(6.5); ok("bacheca nuova, di nuovo al campo", int(P.day) == d0 + 1 and main.ui.name == "Lobby"); ok("quattro contratti e la storia pronti", c.ready_n() == 5, c.ready_n())
	c0 = P.credits; for i in 4: c.deliver(0)
	ok("tutti pagati", P.credits == c0 + 400 and P.jobs.is_empty()); c.deliver(-1); ok("la storia va avanti", int(P.story) == 1 and c.count("bandage") == 2 and c.tale().kind == "bring"); c.store_scraps(); ok("materiali depositati", c.count("metal") >= 4 and c.bag().count("metal") == 0)
	# tutta la storia
	for i in range(1, Camp.STORY.size()):
		var t = c.tale(); if t.kind == "bring": c.put(t.what, t.n, -1, true)
		else: c.event(t.kind, t.get("what", ""), t.n)
		c.deliver(-1)
	ok("la storia finisce", c.tale().is_empty() and int(P.story) == Camp.STORY.size()); main.camp_ui.open("jobs"); await w(0.2); ok("e la pagina regge", main.ui.name == "Contratti")
	# morte: il deposito resta
	n0 = total(); main.hero.d.down = true; main._bury(); ok("morto l'esploratore, il deposito resta", not main.hero.exists() and total() == n0 and n0 > 0); main.camp_ui.open("stash"); await w(0.2); ok("deposito senza esploratore", main.ui.name == "Deposito" and c.pack(0) != "")
	main.profile = mine; main.hero = Hero.new(mine.hero); main.save(); print("FALLITI ", fails); get_tree().quit()
