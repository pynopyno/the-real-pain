extends "res://tests/magia.gd"
## Archi, balestre, armi a due mani, pezzi e sciamani nemici (0.38). --foto=1 con finestra: ma_ar_*.
var E
func tap(k):      # finche' il gioco non l'ha letto: un fotogramma lento non deve perderlo
	p.bot["tap_"+k] = true
	for i in 30:
		if not p.bot.has("tap_"+k): return
		await get_tree().process_frame
	p.bot.erase("tap_"+k)
func shoot(t): p.bot = {"x": 1, "tap_use": true, "use": true}; await w(t); p.bot = {"x": 1}; await w(0.12)
func dummies(l):
	E.zombies.men.clear(); await w(1.2)
	for x in l: E.zombies._rise(g.gen.drop(x + Vector3.UP), 0.0)
	for z in E.zombies.men.values(): z.stun = 1e6; z.hp = 900.0
	await w(1.0); return E.zombies.men.values()
func arrows_down():
	var n = 0; for o in Net.objs.values(): if o.kind == "drop" and o.data.items.has("arrow"): n += 1
	return n
func _ready():
	await get_tree().process_frame; var foto = dev.a.has("foto")
	for k in ["bow", "crossbow", "axe", "maul", "spear"]: ok("arma " + k, Bal.THINGS.has(k) and k in Bal.HAND_ITEMS and k in Bal.TWO and Camp.PRICE.has(k) and Bal.SCRAP.has(k) and Bal.RECIPES.any(func(r): return r.out == k))
	for k in Bal.PARTS + ["veil"]: ok("scheda di " + k, Gear.tell(k) != "" and not Gear.tell(k).contains("%d") and not Gear.tell(k).contains("+-") and Camp.PRICE.has(k), Gear.tell(k))
	var h1 = Hero.new(Hero.create("A", "medico")); var h2 = Hero.new(Hero.create("A", "guerriero")); ok("lo spirito resiste alla magia", h1.v("mres") > h2.v("mres") + 0.1, [h1.v("mres"), h2.v("mres")])
	main.hero = Hero.new(Hero.create("Prova", "guerriero")); main.hero.d.at.destrezza = 5; main.hero.refresh(); main._do_host(); await w(0.2); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1001")), 0.3); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; p._safe = 1e6; g.hud._intro = 0.0; E = g.enemies; var G = g.gen
	E.director.set_physics_process(false); E.nests.clear(); E.sims.clear(); E.zones.clear(); E.zombies.men.clear(); E.raiders.groups.clear(); E.raiders.men.clear(); E.critters.all.clear(); await w(1)
	p.bag.grow(5); p.bag.st = p.bag.st.filter(func(s): return s.k in ["machete"]); for x in [["machete", int(p.count("machete") == 0)], ["bow", 1], ["arrow", 20], ["axe", 1], ["spear", 1]]: p.add_item(x[0], x[1])
	ok("ci stanno", p.count("bow") == 1 and p.count("arrow") == 20 and p.count("axe") == 1 and p.count("spear") == 1, p.bag.data())
	var o = p.global_position; var f = Vector3(-sin(p.yaw), 0, -cos(p.yaw)); var s = f.cross(Vector3.UP)
	# arco
	var Z = await dummies([o + f * 6]); await hold_rune("bow"); await aim(Z[0].pos + Vector3.UP * 1.0); if foto: await pic("ar_arco")
	await shoot(0.1); ok("appena toccato non scocca", p.count("arrow") == 20 and Z[0].hp == 900.0, p.count("arrow"))
	p.bot = {"x": 1, "tap_use": true, "use": true}; await w(1.1); ok("arco teso", p.pull >= 1.0, p.pull); if foto: await pic("ar_teso")
	p.bot = {"x": 1}; await w(0.6); ok("freccia a segno", p.count("arrow") == 19 and Z[0].hp < 850, [p.count("arrow"), Z[0].hp]); var full = 900.0 - Z[0].hp
	Z[0].hp = 900.0; await shoot(0.36); await w(0.4); ok("mezza tesa fa meno male", Z[0].hp < 900.0 and p.count("arrow") == 18, [Z[0].hp, full])
	p.bot = {"x": 1, "tap_use": true, "use": true}; await w(0.5); p.bot = {"x": 1, "use": true, "grab": true}; await w(0.2); ok("il destro rinuncia", p.pull == 0.0); p.bot = {"x": 1}; await w(0.4); ok("nessuna freccia persa", p.count("arrow") == 18)
	var d0 = arrows_down(); for i in 8: await aim(p.cam.global_position + (f + s * 0.6).normalized() * 3 + Vector3.DOWN * 1.2); await shoot(0.7); await w(0.35)
	ok("a terra se ne riprendono", arrows_down() - d0 >= 3 and g._arrows.is_empty(), arrows_down() - d0); if foto: await pic("ar_terra")
	p.bag.remove("arrow", 99); await shoot(0.4); ok("senza frecce niente", p.pull == 0.0)
	# balestra
	p.bag.remove("bow"); p.add_item("crossbow", 1); p.add_item("arrow", 10); await hold_rune("crossbow"); await tap("use"); await w(5.0); ok("si carica", p.mags.crossbow == 1 and p.count("arrow") == 9, [p.mags, p.count("arrow")]); if foto: await pic("ar_balestra")
	Z = await dummies([o + f * 6]); await aim(Z[0].pos + Vector3.UP * 1.0); p.bot = {"x": 1, "grab": true}; await w(2.4); await aim(Z[0].pos + Vector3.UP * 1.0); await tap("use"); p.bot = {"x": 1}; await w(0.5); ok("dardo a segno, piu' forte", Z[0].hp < 900.0 - 100, Z[0].hp); if foto: await pic("ar_ricarica")
	await w(2.6); ok("si ricarica da sola", p.mags.crossbow == 1, p.mags)
	p.sack = Bag.new(10); await tap("use"); await w(0.2); ok("con la borsa in mano no", p.mags.crossbow == 1); p.sack = null
	# due mani: ascia
	p.bag.remove("crossbow"); p.bag.remove("axe"); p.add_item("axe2", 1); Z = await dummies([o + f * 1.9, o + f * 1.8 + s * 1.0, o + f * 1.8 - s * 1.0, o - f * 2.5]); p.global_position = Z[0].pos - f * 1.8 + Vector3.UP * 0.1; await hold_rune("axe2"); await aim(Z[0].pos + Vector3.UP * 1.1); if foto: await pic("ar_ascia")
	p.stamina = 100; await tap("use"); await w(0.1); if foto: await pic("ar_ascia2")
	await w(0.6); var hit = Z.filter(func(z): return z.hp < 900.0); ok("l'ascia ne prende tre, non chi sta dietro", hit.size() == 3 and Z[3].hp == 900.0, Z.map(func(z): return z.hp)); ok("costa fiato e si consuma", p.stamina < 95, p.stamina)
	ok("niente scudo con due mani", p.two() and p.shield() == "" and p.guard_with() == "weapon")
	# lancia
	Z = await dummies([o + f * 3.6]); p.global_position = Z[0].pos - f * 3.3 + Vector3.UP * 0.1; await hold_rune("spear"); await aim(Z[0].pos + Vector3.UP * 1.1)
	if foto: await pic("ar_lancia")
	await tap("use"); await w(0.1); if foto: await pic("ar_lancia2")
	await w(0.5); ok("la lancia arriva lontano", Z[0].hp < 900.0, [Z[0].hp, p.cam.global_position.distance_to(Z[0].pos + Vector3.UP * 1.2)])
	Z[0].stun = 1e6; p.global_position = Z[0].pos - f * 3.3 + Vector3.UP * 0.1; p._select(Bal.HAND_ITEMS.find("machete")); await w(0.6); await aim(Z[0].pos + Vector3.UP * 1.1); Z[0].hp = 900.0; p._blow_t = 0; await tap("use"); await w(0.5); ok("il machete no", Z[0].hp == 900.0, Z[0].hp)
	# maglio
	p.bag.remove("axe2"); p.bag.remove("spear"); p.add_item("maul", 1); Z = await dummies([o + f * 1.9]); Z[0].stun = 0.0; p.global_position = Z[0].pos - f * 1.8 + Vector3.UP * 0.1; await hold_rune("maul"); await aim(Z[0].pos + Vector3.UP * 1.1)
	if foto: await pic("ar_maglio")
	await tap("use"); await w(0.34); ok("il maglio stordisce", Z[0].hp < 800 and Z[0].stun > 0.8, [Z[0].hp, Z[0].stun])
	# in parete serve una mano: si passa a una lama
	await w(1.4); p.mode = Player.M.CLIMB; ok("in parete la mischia e' da una mano", p.melee() == "machete"); p.mode = Player.M.WALK; ok("a terra il maglio", p.melee() == "maul")
	# pezzi
	var a0 = p.hero.v("melee_dmg"); p.add_item("m_weight", 1); p.add_item("m_scope", 1); await w(0.1)
	for k in ["m_weight", "m_scope"]: ok("va al suo posto " + k, p.gear.worn(k) or p.gear.place(k) in ["blade1", "gun1"], p.gear.on.keys())
	for k in ["m_weight", "m_scope"]: if not p.gear.worn(k): for x in p.bag.st.duplicate(): if x.k == k: p.equip(p.gear.place(k), k, -1.0); p.bag.remove(k)
	await w(0.1); ok("il contrappeso fa piu' male", is_equal_approx(p.hero.v("melee_dmg"), a0 + 0.16), [a0, p.hero.v("melee_dmg"), p.gear.on.keys()]); ok("la lente stringe la mira", p.hero.v("aim") >= 0.15)
	if foto: g.hud.ui.toggle(); g.hud.ui.tab = 4; for k in ["m_glyph", "m_barrel", "arrow", "bow"]: p.add_item(k, 1)
	if foto: await w(0.4); await pic("ar_zaino"); g.hud.ui.close()
	# magia nemica
	p.global_position = o + Vector3.UP * 0.1
	E.zombies.men.clear(); await w(1.2); p._safe = 0.0; p.hp = p.max_hp(); var hp0 = p.hp; var a = p.chest() + f * 7
	E.shots.hex(a, p.chest() - f * 3, 0); if foto: await w(0.25); await pic("ar_hex")
	await w(1.0); var dm = hp0 - p.hp; ok("la brace ferisce", dm > 15 and dm < 30, dm)
	p.hero.drug({"mres": 0.5}); p.hp = p.max_hp(); hp0 = p.hp; E.shots.hex(a, p.chest() - f * 3, 0); await w(1.0); ok("la resistenza magica la dimezza", hp0 - p.hp < dm * 0.65 and hp0 - p.hp > 1, hp0 - p.hp); p.hero.drug({})
	hp0 = p.hp; E.shots.hex(a, p.chest() - f * 3, 1); await w(0.6); p.mana = 5.0; p._mana_wait = 0.0; await w(1.0); ok("la maledizione ferma il mana", p.curse > 3 and p.mana <= 5.0, [p.curse, p.mana]); p.curse = 0.0
	hp0 = p.hp; E.shots.hex(a, p.chest() - f * 3, 0); p.global_position += s * 1.6; await w(1.0); ok("si schiva", p.hp == hp0, p.hp); p.global_position = o + Vector3.UP * 0.1; await w(0.4)
	# lo sciamano vero
	p.hp = 1e5; E.set_physics_process(true); E.raiders.set_physics_process(true); var R = E.raiders; var gr = {"men": [], "social": "hostile", "rival": -1, "gid": 0, "original": 1, "mood": Raiders.HUNT, "quiet": 9.0, "awake": true, "lost": 0.0, "nest": {"pos": o, "sp": [], "max": 0, "hall": 0, "f": 0.0, "mad": 0.0}}
	R._man_at(gr, R.ground(G.drop(o + f * 8 + Vector3.UP) + Vector3.UP * 0.3), 0.0, "staff"); R._man_at(gr, R.ground(G.drop(o + f * 7 + s + Vector3.UP) + Vector3.UP * 0.3), 0.0, "pistol"); R.groups.append(gr); var m = gr.men[0]; gr.men[1].hp = 40.0
	var lit = 0; var seen = 0; var healed = false; gr.men[1].gun = 1e6; p.torch_on = true
	for i in 90:
		await w(0.1); await aim(m.pos + Vector3.UP * 1.3); healed = healed or gr.men.size() > 1 and gr.men[1].hp > 60.0; lit += int(m.wind > 0.0); seen = maxi(seen, E.shots._hexes.size())
		if foto and m.wind > 0.0 and m.wind < 0.3 and lit < 60: await pic("ar_sciamano"); foto = false
	ok("lo sciamano lancia", lit > 3 and seen > 0, [lit, seen]); ok("e cura i suoi", healed, gr.men.map(func(x): return x.hp)); ok("si vede col bastone", R.vis.has(m.id) and R.vis[m.id].ext[5] == "staff")
	m.wind = 0.5; R.hurt(m.id, 5.0, 1, p.chest()); ok("un colpo spezza l'incantesimo", m.wind == 0.0)
	R.hurt(m.id, 999.0, 1, p.chest()); await w(0.4); ok("lascia qualcosa", range(200).filter(func(_i): return not R.Rules.loot(m, R.drops).is_empty()).size() > 140)
	print("FALLITI ", fails); get_tree().quit()
