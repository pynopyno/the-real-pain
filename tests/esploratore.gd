extends "res://tests/meccaniche.gd"
## Esploratore, professioni, maestrie, carte, morte (concept, 0.26). --foto=1 con finestra: schermate es_*.
func _ready():
	await get_tree().process_frame
	var mine = main.profile.hero; var graves = main.profile.graves
	# regole pure
	for j in Hero.JOBS:
		var h = Hero.new(Hero.create("Prova", j)); ok(j + ": perk e maestrie validi", Hero.PERKS.has(Hero.JOBS[j].perk) and Hero.JOBS[j].m.keys().all(func(k): return Hero.MAST.has(k)) and Hero.JOBS[j].at.values().reduce(func(a, b): return a + b) == 8 and Hero.JOBS[j].kit.keys().all(func(k): return Bal.info(k).size() > 0))
		main._set_hero(h.d); main.profile.kit = {}; for k in Bal.ITEMS: main.profile.kit[k] = Bal.ITEMS[k].kit
		ok(j + ": dotazione normale piu' la sua entra nelle tasche", main.kit_fits(), main._kit_list(true))
	for id in Hero.PERKS: if not Hero.MAST.has(Hero.PERKS[id][0]) or Hero.PERKS[id][1] > 2: ok("perk " + id, false)
	var none = Hero.new(); ok("senza esploratore tutto e' neutro", none.v("hp") == 0.0 and none.gain("melee", 999.0) == 0 and none.cards().is_empty())
	var h = Hero.new(Hero.create("Prova", "guerriero")); ok("4 punti in mischia = +200%", h.boost("melee") == 2.0 and h.boost("mining") == 0.5 and h.boost("cucina") == 0.0)
	h.gain("melee", Hero.need(4) / 3.0 + 0.01); ok("sale al livello 5 e c'e' una carta", h.level("melee") == 5 and h.d.pend.size() == 1, h.d.m.melee)
	var c = h.cards().duplicate(); ok("tre carte diverse, sempre le stesse", c.size() == 3 and c[0] != c[1] and c[1] != c[2] and c[0] != c[2] and h.cards() == c, c)
	var banned = ""
	for i in 3: if h.can_ban(i): banned = h.cards()[i]; h.ban(i); break
	ok("bandita: non esce piu'", banned == "" or (not banned in h.cards() and banned in h.d.ban and h.cards().size() == 3), banned)
	var was = h.d.perks.size(); var sum = h.d.at.values().reduce(func(a, b): return a + b); h.pick(0); ok("la carta vale", h.d.pend.is_empty() and (h.d.perks.size() == was + 1 or h.d.at.values().reduce(func(a, b): return a + b) > sum))
	# fino al 50: epica garantita, mai doppioni
	var epic = false; var dup = false; var kinds = [0, 0, 0]
	while h.level("melee") < 100:
		h.gain("melee", 30.0)
		while not h.d.pend.is_empty():
			var P = h.d.pend[0]; var k = h.cards(); for x in k: kinds[Hero.rarity(x)] += 1
			if P.ep: epic = epic or k.any(func(x): return Hero.rarity(x) == 2); if not k.any(func(x): return Hero.rarity(x) == 2): ok("epica al 50", false, k)
			dup = dup or k[0] == k[1] or k[1] == k[2] or k[0] == k[2]; h.pick(randi() % 3)
	ok("epica al 50 e al 100", epic); ok("mai carte doppie", not dup, kinds); var ps = h.d.perks.duplicate(); ps.sort(); var twice = false; for i in ps.size() - 1: twice = twice or ps[i] == ps[i+1]; ok("perk presi una volta sola", not twice, ps.size())
	for k in Hero.CAPS: if h.v(k) > Hero.CAPS[k] + 0.001: ok("limite " + k, false, h.v(k))
	var back = Hero.new(JSON.parse_string(JSON.stringify(h.d))); ok("salvato e riletto uguale", back.level("melee") == h.level("melee") and is_equal_approx(back.v("melee_dmg"), h.v("melee_dmg")) and back.d.perks == h.d.perks)
	# in gioco
	main._set_hero(Hero.create("Prova", "veterano")); main._do_host(); await w(0.2); ok("il nome e' il suo", Net.my_name == "Prova")
	if dev.a.has("foto"): main._create(main._to_menu); await w(0.6); await dev.shot("es_crea"); main._lobby(); await w(0.6); await dev.shot("es_campo")
	Net.start_expedition(int(dev.a.get("seed", "1001")), 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; g.hud._intro = 0.0; for s in [g.enemies, g.enemies.zombies, g.enemies.raiders, g.enemies.director]: s.set_physics_process(false)
	await w(1.0); ok("parte con la pistola e il machete", p.count("pistol") == 1 and p.count("machete") == 1 and p.count("bullets") == 16 and p.item() == "machete")
	ok("vita dalla costituzione", p.hp == 106.0 and p.max_hp() == 106.0, p.hp); p.hp = 50; p.heal(38.0); ok("cura", p.hp > 87.9, p.hp)
	p.struck(10.0, p.chest() + Vector3.FORWARD, 0.0, false, "prova"); ok("danno ridotto", p.hp > 78.0 and p.hp < 79.0, p.hp)
	p.bag.add("ration", 1); p.fatigue = 40.0; p._hold_done("ration"); ok("stomaco pieno", p.fed == 120.0 and p.top_stamina() == 113.0 and main.hero.d.m.cucina[1] > 0.0)
	p.bag = Bag.new(3); p.bag.add("metal", 6); p.bag.add("cloth", 6); var x0 = main.hero.d.m.crafting.duplicate(); p.craft(Bal.RECIPES.find_custom(func(r): return r.out == "piton")); ok("costruire insegna", main.hero.d.m.crafting != x0 and p.count("piton") == 2, main.hero.d.m.crafting)
	var at = g.enemies.raiders.ground(p.global_position - p.cam.global_basis.z * 1.5 + Vector3.UP * 0.4)
	if at != Vector3.INF:
		var z = g.enemies.zombies._rise(at, 0.0); z.hp = 500.0; z.stun = 60.0; g.enemies.set_physics_process(true); g.enemies.zombies.set_physics_process(true); p.bag.add("machete", 1); p._select(Bal.HAND_ITEMS.find("machete")); await w(0.6); await aim(z.pos + Vector3.UP * 1.2); var m0 = main.hero.d.m.melee.duplicate(); print("  mira ", g.enemies.aimed(p.cam.global_position, -p.cam.global_basis.z, Bal.HAMMER_REACH), p.cam.global_position.distance_to(z.pos), " ", p.item(), p.stamina, p.mode, g.gen.sdf(z.pos + Vector3.UP)); await tap("melee"); await w(0.8); ok("colpire insegna la mischia", main.hero.d.m.melee != m0 and z.hp < 500.0, [main.hero.d.m.melee, z.hp]); g.enemies.zombies.men.clear()
	for i in 6: p.learn("fuoco", 20.0)
	ok("carta in attesa", main.hero.d.pend.size() >= 1); if dev.a.has("foto"): await w(0.3); await dev.shot("es_avviso")
	var S = g.hud.sheet; S.toggle(); await w(0.5); ok("la scheda si apre", S.visible and g.menu_open); if dev.a.has("foto"): await dev.shot("es_carte")
	var n = main.hero.d.pend.size(); var e = InputEventMouseButton.new(); e.button_index = MOUSE_BUTTON_LEFT; e.pressed = true; e.position = S._o + S.card(1).get_center() * S._k; S._gui_input(e); ok("clic sulla carta", main.hero.d.pend.size() == n - 1)
	while not main.hero.cards().is_empty(): main.hero.pick(0)
	for id in ["filo", "sete", "falco", "piatto", "colpo", "ragno"]: if not id in main.hero.d.perks: main.hero.d.perks.append(id)
	main.hero.refresh(); await w(0.4); if dev.a.has("foto"): await dev.shot("es_scheda")
	S.close(); ok("si chiude", not S.visible and not g.menu_open)
	# morte: rianimato resta suo, altrimenti e' perso
	p._safe = 0.0; p.damage(999, "prova"); ok("a terra, non ancora perso", main.hero.exists() and main.hero.d.down); g._on_revived(p.global_position, {}, "Amico"); ok("rianimato: resta lui", main.hero.exists() and not main.hero.d.down)
	p._safe = 0.0; p.damage(999, "prova"); await w(7.0); ok("al campo non c'e' piu'", not main.hero.exists() and main.profile.graves[0].name == "Prova" and main.profile.graves[0].job == "veterano", main.profile.graves); ok("crediti e schemi restano", main.profile.has("credits") and main.profile.has("know"))
	main._create(main._new_ready); await w(0.3); for b in main.ui.find_children("*", "Button", true, false): if b.text == "Parti con lui": b.pressed.emit(); break
	await w(0.3); ok("creato al campo", main.hero.exists() and main.ui.name == "Lobby"); main.profile.graves = graves; main._set_hero(mine)
	print("FALLITI ", fails); get_tree().quit()
