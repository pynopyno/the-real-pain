extends "res://tests/meccaniche.gd"
## 0.63: cintura e slot rapidi a zaino pieno, tetto del bastone, segni da vicino, lizard sempre a terra.
func _ready():
	await get_tree().process_frame; main._do_host(); Net.start_expedition(int(dev.a.get("seed", "1000")), 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; var E = g.enemies; for s in [E.zombies, E.raiders, E.director]: s.set_physics_process(false)
	E.set_physics_process(false)
	# --- zaino
	p.bag = Bag.new(0, 0); p.quicks = ["", "", "", "", "", "", "", ""]; var tocchi = 0
	while p.bag.add("oldpack" if false else "metal", 60) == 0: tocchi += 1
	var o0 = Net.objs.size(); p.add_item("bandage", 2); await w(0.2)
	ok("zaino pieno: in uno slot", p.count("bandage") == 2 and "bandage" in p.quicks and p.bag.slotted().size() == 1 and Net.objs.size() == o0, [p.quicks, p.bag.slotted()])
	p.add_item("cloth", 3); await w(0.2); ok("un materiale non va negli slot", p.count("cloth") == 0 and Net.objs.size() > o0)
	ok("si salva", Bag.from(JSON.parse_string(JSON.stringify(p.bag.data()))).slotted().size() == 1); ok("pesa", p.bag.weight() > 0.0)
	for k in ["ration", "serum", "fungus", "root", "meat", "leg", "moss", "acid", "odd_brew"]: p.add_item(k, 1)
	ok("mai piu' pile che slot", p.bag.slotted().size() <= p.gear.quick(), [p.bag.slotted().size(), p.gear.quick()])
	p.bag.remove("metal", 120); p.bag.sort(); ok("con posto tornano nello zaino", p.bag.slotted().size() < p.gear.quick() and p.count("bandage") == 2, p.bag.slotted())
	var b = Bag.new(0, 3); while b.add("metal", 60) == 0: pass
	ok("la cintura si riempie per ultima, e pesa", b.cells.keys().all(func(c): return not b.at(c).is_empty()) and b.weight() > 0.0); b = Bag.new(0, 3); b.add("metal", 10); ok("prima lo zaino", not b.hung(b.st[0])); b.add("machete", 1); ok("l'arma in cintura", b.hung(b.first("machete")) and is_equal_approx(b.weight(), 10 * Bal.info("metal").kg))
	# --- bastone
	p.quicks.fill(""); p.bag = Bag.new(3); p.bag.add("staff", 1); p._select(Bal.HAND_ITEMS.find("staff")); await w(0.6)
	await tap("use"); await w(0.2); ok("senza runa il clic non colpisce", p._swing.is_empty() and p._blow_t <= 0.0 and p.item() == "staff", [p._blow_t, p.item()])
	ok("V usa i pugni", p.melee() == "fist"); p.bag.add("club", 1); ok("o la mazza", p.melee() == "club"); await tap("melee"); await w(1.8); ok("e poi lo riprende", p.item() == "staff", p.item())
	# --- si para col bastone, ma i tiri solo con lo scudo
	p.pitch = 0.0
	for k in ["fist", "staff", "club", "machete", "axe", "maul", "spear", "pickaxe", "scudo"]:
		if k == "scudo": p.gear.on["handl"] = {"k": "shield", "d": 340.0}; p.geared(); p.bag.add("machete", 1); p._select(Bal.HAND_ITEMS.find("machete"))
		else: p.bag = Bag.new(5, 3); p.bag.add(k, 1) if k != "fist" else 0; p._select(Bal.HAND_ITEMS.find(k))
		await w(0.5); p.bot.erase("grab"); await w(0.9); p.bot["grab"] = true; await w(0.6); var f = -p.cam.global_basis.z; var at = p.chest() + Vector3(f.x, 0, f.z).normalized() * 1.5; var tolti = []
		for guardia in [1, 2, 3, 0]:
			p._safe = 0; p.hp = p.max_hp(); p.stamina = p.max_stamina(); p.armor = 0; p.ward = 0; p.struck(10, at, 0, false, "prova", guardia); tolti.append(p.max_hp() - p.hp)
		ok("guardia con " + k, p.guarding and tolti[0] < tolti[3] and ((tolti[1] < tolti[3] and tolti[2] < tolti[3]) if k == "scudo" else (tolti[1] >= tolti[3] - 0.01 and tolti[2] >= tolti[3] * 0.99)), tolti)
	p.bot.erase("grab")
	# --- specie in giro
	var conta = {}; for s in E.sims.values(): conta[s.species] = conta.get(s.species, 0) + 1
	print("  specie ", conta); ok("lizard rari", conta.get(5, 0) * 2 <= conta.get(3, 0) + 3, conta)
	# --- lizard: mai in parete, con preda in alto o a terra
	var spari = [0]; Net.effect.connect(func(k, _d): if k == "lizard_cast": spari[0] += 1)
	for sp in [5, 3]:
		var vivi = 0; var fermi = 0; var fuori = 0; var alto = 0.0
		for n in E.nests.filter(func(x): return not x.has("tiny")).slice(0, 14):
			E._spawn(n, false, sp); var l = n.sp[-1]
			if l.species != sp: continue
			vivi += 1; var passi = 0.0; var q0 = l.pos
			for k in 300:
				var era = l.pos; E._think(l, 0.05, [[1, q0 + Vector3(cos(k * 0.02) * 9, 4 if k % 150 < 50 else 0.5, sin(k * 0.02) * 9), Vector3.ZERO, false, Vector3.FORWARD, ""]])
				passi += era.distance_to(l.pos); alto = maxf(alto, absf(l.pos.y - era.y)); fuori += int(l.up != Vector3.UP)
			fermi += int(passi < 2.0)
		print("  specie %d: nati %d, fermi %d, scalino %.2f" % [sp, vivi, fermi, alto]); ok("specie %d a terra" % sp, vivi > 2 and fuori == 0 and alto <= 0.7, [vivi, fuori, alto])
	ok("il lizard lancia ancora", spari[0] > 0, spari)
	print("FALLITI ", fails); get_tree().quit()
