extends "res://tests/magia.gd"
## Classi lontane fra loro, cure runiche, machete, mani nude, fibra e provenienza degli zombie (0.41).
func pro(m, lv, job = "cuoco"):
	var d = Hero.create("Prova", job); d.m[m] = [lv, 0.0]; return Hero.new(d)
func _ready():
	await get_tree().process_frame
	print("  classe       vita stam mana mana/s  mischia fuoco rune  mira  kg")
	for j in Hero.JOBS:
		var h = Hero.new(Hero.create("P", j)); var q = {}; for r in h.sheet(): q[r[0]] = r[1]
		print("  %-11s %s  %s  %s  %s   %s %s %s  %s  %s" % [j, q["Vita massima"], q["Stamina massima"], q["Mana massimo"], q["Mana al secondo"], q["Danno in mischia"], q["Danno a distanza"], q["Forza delle rune"], q["Ampiezza della mira"], q["Peso trasportabile"]])
	var tot = Hero.JOBS.keys().map(func(j): return Hero.new(Hero.create("P", j)).total()); ok("tutti partono dallo stesso livello", tot.all(func(x): return x == Bal.FOES_FROM), tot)
	for x in [["melee", "melee_dmg", 1.6], ["fuoco", "gun_dmg", 1.5], ["rune", "spell_dmg", 2.2], ["rune", "mana_regen", 3.0], ["medicina", "heal", 1.5]]:
		var a = pro(x[0], 0).skill(x[1]); var b = pro(x[0], 30).skill(x[1]); ok("escursione %s" % x[1], b / a >= x[2], [a, b])
	ok("senza esploratore neutro", Hero.new().skill("spread") == 1.0)
	# chi c'era gia'
	var old = {"name": "V", "race": "umano", "job": "guerriero", "at": {}, "m": {}, "perks": ["pelle"], "ban": [], "pend": [], "down": false, "best": 3, "runs": 2}
	for k in Hero.ATTR: old.at[k] = 5.0 + Hero.JOBS_OLD.guerriero.get(k, 0)
	old.at.forza += 2.0
	for k in Hero.MAST: old.m[k] = [12.0 if k == "melee" else 1.0, 3.0]
	var h = Hero.new(old); ok("esploratore vecchio: attributi nuovi, conquiste salve", h.at("forza") == 11 and h.at("spirito") == 4 and h.level("melee") == 12 and h.level("mining") == 3, h.d.at); Hero.new(h.d); ok("una volta sola", h.at("forza") == 11)
	main._set_hero(Hero.create("Prova", "cuoco")); main._do_host(); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1001")), 0.6); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; p._safe = 1e6; var E = g.enemies; var D = E.director; var Z = E.zombies; print("  zombie all'inizio ", Z.men.size(), "  ragni ", E.sims.size())
	for x in [E, D, Z, E.raiders]: x.set_physics_process(false)
	await w(1)
	# mira e rinculo
	var W = Bal.WEAPONS.pistol; p.set_physics_process(false); p.aim_open = 0.0; p._bloom = 0.0; p.focus = 1.0; var a = p.spread(W); var ka = p.kick(); main.hero = pro("fuoco", 30, "veterano"); var b = p.spread(W); p.set_physics_process(true); ok("chi non spara mai ha la rosa larga anche mirando", a > 0.02 and b < 0.009, [a, b]); ok("e molto piu' rinculo", ka > 2.5 and p.kick() < 0.9, [ka, p.kick()]); ok("la schiuma va dritta", p.spread(Bal.WEAPONS.foam) == 0.0)
	# cure
	main.hero = pro("rune", 30, "sciamano"); p.bag.grow(1); p.add_item("staff", 1); var M = g.magic; p.hp = 10.0; var got = []
	for i in 4: var h0 = p.hp; M.effect("r_heal", [p.chest(), Bal.RUNES.r_heal.hp * M.balm(p), Net.me()]); got.append(snappedf(p.hp - h0, 0.1))
	ok("la prima cura vale, le altre quasi niente", got[0] > 25 and got[1] < got[0] * 0.15 and got.slice(1).all(func(x): return x < got[0] * 0.15), got); p.soothed = 0.0; p.hp = 10.0; M.effect("r_heal", [p.chest(), 30.0, 77]); ok("da un compagno arriva meno", p.hp < 35, p.hp)
	p.ward = 0.0; M.effect("r_bark", [p.chest(), 30.0, Net.me(), 30.0]); p.ward = 0.0; M.effect("r_bark", [p.chest(), 30.0, Net.me(), 30.0]); ok("scorza non a ripetizione", p.ward < 5.0, p.ward)
	# machete e mani
	main.hero = Hero.new(); p.bag.add("machete", 1); ok("il machete si consuma", p.bag.uses("machete") == 90); p.bag.st.filter(func(s): return s.k == "machete")[0].d = -1; p.bag.wear("machete"); ok("quello vecchio riparte da nuovo", p.bag.uses("machete") == 89, p.bag.uses("machete")); p.bag.st.filter(func(s): return s.k == "machete")[0].d = 1; ok("e alla fine si rompe", p.bag.wear("machete") and p.count("machete") == 0)
	ok("fa un quarto in meno", Bal.MELEE.machete.dmg == 27.0)
	var most = 0; var moss = 0; var hp1 = null
	for k in g.world.digs: most = maxi(most, g.world.digs[k].size()); for x in g.world.digs[k]: moss += int(x.kind == "moss"); if x.hp == 1 and x.kind == "grass": hp1 = x
	ok("posto per tutti nel blocco", most < 128, most); ok("mucchietti d'erba da tagliare", moss > 0, moss); p.target = {"type": "dig", "dig": hp1.id}
	p._dig(hp1.id, "fist"); await w(0.2); ok("a mani nude un colpo non basta", not Net.opened.has(hp1.id)); p.target = {"type": "dig", "dig": hp1.id}; p._dig(hp1.id, "fist"); await w(0.2); ok("due si'", Net.opened.has(hp1.id))
	# da dove arrivano gli zombie
	Z.men.clear(); E.sims.clear(); E.nests.clear(); E.zones.clear(); E.raiders.men.clear(); E.raiders.groups.clear(); D.set_physics_process(true); p.set_physics_process(false); D._stock.clear()
	var came = 0; var other = 0; var tries = 0; var bad = 0; var house = 0; var reach = 0; var L = g.gen.links.filter(func(l): return l.kind == "galleria" and l.pts.size() > 9 and l.pts[0].distance_to(g.gen.start_pos) > 60); D._trod.clear()
	for i in 8:
		var pts = L[(i * 3) % L.size()].pts; D._trod.clear(); var walked = []; tries += 1
		for j in 5: p.global_position = g.gen.drop(pts[j]) + Vector3.UP * 0.1; walked.append(p.global_position); await w(0.12)
		await w(0.5); D._stock.clear(); Z.men.clear(); D._t[Net.me()] = {"kind": "zombies", "left": 25.0, "next": 99.0, "queue": 1, "tries": 0}; var t = 0.0; Z.set_physics_process(false)
		while t < 11 and Z.men.is_empty() and D._t[Net.me()].kind == "zombies": await get_tree().physics_frame; t += 1.0 / 60
		if Z.men.is_empty(): other += int(D._t[Net.me()].kind == "trickle"); E.sims.clear(); E.nests.clear(); continue
		came += 1; var q = Z.men.values()[0].pos; house += int(g.gen.home_near(q, 1.0))
		for z in Z.men.values(): if E.raiders.sees(z.pos + Vector3.UP, p.chest()) or walked.any(func(v): return v.distance_to(z.pos) < 5.0): bad += 1
		Z.set_physics_process(true); t = 0.0; var near = 1e9; p.set_physics_process(false)
		while t < 26 and near > 3.0: await get_tree().physics_frame; t += 1.0 / 60; p.hp = 100; for z in Z.men.values(): near = minf(near, z.pos.distance_to(p.global_position))
		print("    vicino ", near, " vivi ", Z.men.size(), " strada ", E.nests[0].way.size() if not E.nests.is_empty() else 0, " chi ", Z.men.values().slice(0, 2).map(func(z): return [z.pos.distance_to(p.global_position), z.get("ri", -1), z.mood, z.lost])); reach += int(near <= 3.0); Z.men.clear(); E.nests.clear()
	# chi aspettava li' attorno si sveglia, ma non se e' gia' stato visto
	D._trod.clear(); var tt = E._targets(); var R = E.raiders; var hid = null
	for k in 400: var q = R.ground(p.global_position + Vector3(randf_range(-30, 30), randf_range(-3, 3), randf_range(-30, 30))); if q != Vector3.INF and D._hidden(q + Vector3.UP, tt, 10.0): hid = q; break
	if hid != null: Z.men.clear(); Z._rise(hid, 0.0); ok("chi aspetta nascosto si sveglia", Z.rouse(tt[0], tt) == 1); Z.men.clear(); Z._rise(hid, 0.0); D._trod[Vector3i((hid / 5.0).floor())] = true; ok("non dove si e' passati", Z.rouse(tt[0], tt) == 0)
	print("  arrivate %d su %d, da case %d, raggiungono %d" % [came, tries, house, reach]); ok("ogni fase ha un esito", came + other >= tries - 1, [came, other, tries]); ok("mai in vista ne' dove si e' passati", bad == 0, bad); ok("e trovano la strada", reach >= came * 0.6, [reach, came])
	print("FALLITI ", fails); get_tree().quit()
