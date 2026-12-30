extends "res://tests/magia.gd"
## Pozioni, fiale, canti e oggetti da studiare (0.37). --foto=1 con finestra: ma_*.
func hold_use(t): p.bot = {"x": 1, "tap_use": true, "use": true}; await w(t); p.bot = {"x": 1}; await w(0.15)
func _ready():
	await get_tree().process_frame; var foto = dev.a.has("foto")
	for k in Bal.POTIONS.keys() + Bal.SONGS.keys() + Bal.RELICS + ["acid", "odd_brew", "odd_relic", "lute"]: ok("scheda di " + k, Bal.THINGS.has(k) and (Bal.SONGS.has(k) or Camp.PRICE.has(k)) and not Gear.tell(k).contains("%d") and (Gear.tell(k) != "" or Bal.THINGS[k].get("text", "") != ""), Gear.tell(k))
	for k in Bal.POTIONS.keys() + Bal.SONGS.keys(): for e in Bal.POTIONS.get(k, Bal.SONGS.get(k)).get("fx", {}): if not Gear.FX.has(e) and not e in ["stamina", "hp", "mana"]: ok("effetto senza nome " + e, false)
	var n0 = 0; var n1 = 0
	for i in 400: n0 += int(Lore.reveal("odd_relic", 0.0).keys()[0] in Bal.RELICS); n1 += int(Lore.reveal("odd_relic", 0.4).keys()[0] in Bal.RELICS)
	ok("con l'intelletto i reperti riescono meglio", n1 > n0 + 80, [n0, n1])
	main.hero = Hero.new(Hero.create("Prova", "bardo")); ok("il bardo canta gia'", main.hero.v("song") > 0.17, main.hero.v("song")); ok("niente maestria del canto", not Hero.MAST.has("canto") and Hero.PERKS.values().all(func(x): return Hero.MAST.has(x[0])))
	var old = Hero.create("V", "bardo"); old.m.canto = [7, 3.0]; old.m.rune = [1, 0.0]; old.at = {"forza": 5, "agilita": 6, "costituzione": 5, "destrezza": 8, "intelletto": 5, "spirito": 6, "carisma": 9, "intraprendenza": 5}; old.perks.append("voce"); old.pend = [{"m": "canto", "ep": false, "cards": ["ritmo"]}]
	var ov = Hero.new(old); ok("un bardo della 0.37 passa alle rune", ov.level("rune") == 7 and not ov.d.m.has("canto") and ov.d.perks == ["bivacco"] and ov.d.pend.size() == 2 and ov.cards().size() > 0, [ov.d.m.rune, ov.d.pend.size(), ov.d.at])
	main._do_host(); await w(0.2); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1001")), 0.3); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; p._safe = 1e6; g.hud._intro = 0.0; var E = g.enemies; var G = g.gen; var M = g.magic
	E.director.set_physics_process(false); E.nests.clear(); E.sims.clear(); E.zones.clear(); E.zombies.men.clear(); E.raiders.groups.clear(); E.critters.all.clear(); await w(1)
	ok("parte col liuto e con le mani libere", p.count("lute") == 1 and p.count("s_war") == 1 and Net.objs.is_empty(), Net.objs.size())
	# canti
	var d0 = p.hero.v("melee_dmg"); await hold_rune("s_war"); if foto: await pic("liuto")
	await tap("use"); await w(0.3); ok("canto di rissa: piu' danno", p.songs.has("s_war") and p.hero.v("melee_dmg") > d0 + 0.075, p.hero.v("melee_dmg") - d0); ok("costa mana, non il liuto", p.mana < p.top_mana() - 13 and p.count("lute") == 1); if foto: await pic("canto")
	await w(0.9); await hold_rune("s_march"); await tap("use"); await w(0.3); ok("un canto alla volta", p.songs.keys() == ["s_march"] and is_equal_approx(p.hero.v("melee_dmg"), d0), p.songs)
	M.auras[Net.me()].t = 0.05; await w(0.3); ok("finisce", p.songs.is_empty() and M.auras.is_empty())
	p.bot = {"x": 1, "tap_rune": true, "rune": true}; await w(0.4); ok("ventaglio: solo cio' che si ha", p.fan() == ["s_march", "s_war", "s_rest"] and p.wheel_open(), p.fan()); if foto: await pic("ventaglio3")
	p._point(Vector2.from_angle(Player.wheel_angle(2, 3)) * 90); p.bot = {"x": 1}; await w(0.2); ok("scelta la ninna nanna", p.item() == "s_rest", p.item())
	# pozioni
	p.bag.grow(5); for k in Bal.POTIONS: p.add_item(k, 2)
	p.hp = 30.0; await hold_rune("p_life"); if foto: await pic("ampolla")
	await hold_use(1.5); ok("vita", p.hp > 30 + 45 * p.hero.skill("brew") and p.count("p_life") == 1, p.hp)
	p.stamina = 5.0; var st = p.top_stamina(); await hold_rune("p_vigor"); await hold_use(1.4); ok("vigore", p.stamina > 90 and p.top_stamina() > st + 10 * p.hero.skill("brew"), [p.stamina, p.top_stamina()])
	var a0 = g._env.ambient_light_energy; await hold_rune("p_sight"); await hold_use(1.4); ok("occhio di gatto: si vede", g._env.ambient_light_energy > a0 * 1.6, [a0, g._env.ambient_light_energy])
	var t0 = p.hero.v("tough"); await hold_rune("p_stone"); await hold_use(1.4); ok("pelle di pietra", p.hero.v("tough") > t0 + 0.12 * p.hero.skill("brew") and p.brews.size() == 3, p.brews.keys()); if foto: await pic("moodle")
	p.mana = 2.0; await hold_rune("p_mana"); await hold_use(1.4); ok("infuso di luce", p.mana >= minf(2.0 + 60.0 * p.hero.skill("brew"), p.top_mana()) - 0.1, p.mana)
	for k in p.brews: p.brews[k].t = 0.05
	await w(0.3); ok("gli effetti finiscono", p.brews.is_empty() and is_equal_approx(p.hero.v("tough"), t0) and is_equal_approx(g._env.ambient_light_energy, a0))
	# preparare
	var at = func(k): for i in Bal.RECIPES.size(): if Bal.RECIPES[i].out == k: return i
	for x in [["fungus", 6], ["root", 4], ["l_blood", 1]]: p.add_item(x[0], x[1])
	p.fill_flask(); p.global_position = G.rests[0].pos + Vector3(0, 0.4, 1.4); await w(0.4); var had = p.count("p_life"); ok("accanto al fuoco si distilla", p.can_craft(at.call("p_life"))); p.craft(at.call("p_life")); ok("pozione fatta", p.count("p_life") >= had + 1 and p.count("l_blood") == 0, p.count("l_blood"))
	if foto: g.hud.ui.toggle(); g.hud.ui.tab = 3; await w(0.4); await pic("alchimia"); g.hud.ui.close()
	# studiare
	p.bag = Bag.new(5); for k in ["odd_relic", "odd_brew"]: p.add_item(k, 1)
	await hold_rune("odd_relic"); if foto: await pic("reperto")
	await hold_use(6.5); ok("reperto studiato", p.count("odd_relic") == 0 and p.bag.st.size() == 2, p.bag.data()); await hold_rune("odd_brew"); await hold_use(6.5); ok("ampolla studiata", p.count("odd_brew") == 0 and p.bag.st.any(func(s): return Bal.POTIONS.has(s.k) or s.k == "acid"), p.bag.data())
	# acido
	p.bag = Bag.new(5); p.add_item("acid", 2); await put(G.start_pos + Vector3.UP * 0.2); var f = Vector3(-sin(p.yaw), 0, -cos(p.yaw)); var q = G.drop(p.global_position + f * 5 + Vector3.UP)
	for x in [q, q + f.cross(Vector3.UP) * 1.1]: E.zombies._rise(G.drop(x + Vector3.UP), 0.0)
	for z in E.zombies.men.values(): z.stun = 1e6; z.hp = 500.0
	await w(1); var Z = E.zombies.men.values(); await hold_rune("acid"); await aim(Z[0].pos + Vector3.UP * 1.0); await tap("use"); await w(1.2); ok("l'acido prende entrambi", Z[0].hp < 470 and Z[1].hp < 475 and p.count("acid") == 1 and M.bolts.is_empty(), [Z[0].hp, Z[1].hp, M.bolts.size()])
	print("FALLITI ", fails); get_tree().quit()
