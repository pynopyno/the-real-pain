extends "res://tests/meccaniche.gd"
## Bisogni e cucina (0.28): fame, sete, caldo e freddo, borraccia, falo', pasti. --foto=1 con finestra: bi_*.
func rec(k): return Bal.RECIPES.find_custom(func(r): return r.out == k)
func pass_time(s):      # solo i bisogni, senza aspettare
	for i in int(s / 0.1): p._needs(0.1)
func _ready():
	await get_tree().process_frame; var mine = main.profile.hero
	# regole: ogni piatto si mangia, si tiene in mano, ha disegno e modello
	for r in Bal.RECIPES:
		if Bal.FOOD.has(r.out): ok("piatto " + r.out, r.out in Bal.HAND_ITEMS and Bal.FOOD[r.out].has("time") and r.need.keys().all(func(k): return Bal.THINGS.has(k)))
	for k in Bal.FOOD: ok("scheda di " + k, Bal.FOOD[k].get("fx", {}).keys().all(func(e): return e in ["hp", "stamina"] or Gear.FX.has(e)) and not Gear.tell(k).contains("%d"), Gear.tell(k))
	var hh = Hero.new({}); hh.eat({"climb_speed": 0.15}); ok("il pasto si somma", is_equal_approx(hh.v("climb_speed"), 0.15)); hh.eat({}); ok("e poi finisce", hh.v("climb_speed") == 0.0)
	main.hero = Hero.new({}); main._do_host(); await w(0.2); Net.start_expedition(int(dev.a.get("seed", "1001")), 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; g.hud._intro = 0.0; for s in [g.enemies, g.enemies.zombies, g.enemies.raiders, g.enemies.director]: s.set_physics_process(false)
	await w(0.5); ok("si parte sazi, con la borraccia piena", p.hunger > 99 and p.thirst > 99 and p.sips() == 4 and absf(p.temp) < 1, p.sips()); ok("niente a terra", Net.objs.is_empty())
	# fame e sete: tempi e conseguenze
	p.set_physics_process(false); p.water = Vector4.ZERO; p.mode = 0; pass_time(600)
	ok("dieci minuti: fame 76, sete 64", absf(p.hunger - 76) < 1.5 and absf(p.thirst - 64) < 1.5, [p.hunger, p.thirst]); ok("al bivacco non fa freddo", p.temp >= -1.0, p.temp)
	var s0 = p.max_stamina(); p.hunger = 0; ok("a digiuno meno stamina", absf(s0 - p.max_stamina() - 25) < 0.1); p.hp = 60; pass_time(600); ok("da sola la fame non uccide", p.hp == Bal.NEED_FLOOR and p.alive, p.hp); p.hp = 100; p.hunger = 90; p.thirst = 90
	# clima
	var seen = []; for i in 3: seen.append(g.climate(Vector3(0, -g.gen.depth * (i + 0.3) / 3.0, 0)))
	ok("il clima segue i biomi", range(3).all(func(i): return signf(seen[i]) == signf(Bal.CLIMATE[g.gen._biomes[i]]) and absf(seen[i]) <= absf(Bal.CLIMATE[g.gen._biomes[i]])), seen); Net.level = 4; g.gen._biomes[2] = 2; g.gen._biomes[1] = 2
	var home = p.global_position; var away = g.gen.path[g.gen.path.size() - 2]; p.global_position = away; ok("lontano dai fuochi", g.fire_far(p.chest()) > Bal.FIRE_R)
	p.temp = 0; pass_time(150); ok("in fondo gela", p.temp < -45 and p.cold() > 0.3, p.temp); var t0 = p.temp
	p.hero.eat({"cold": 0.5}); pass_time(100); ok("coperti si sta meglio", p.temp > t0 + 15, p.temp); p.hero.eat({}); p.water = Vector4(0.6, 0, 0, 0); pass_time(150); ok("fradici e' il gelo", p.temp < -85 and p.wet == 1.0, p.temp); p.water = Vector4.ZERO
	p.set_physics_process(true)
	# falo'
	p.global_position = g.gen.drop(away + Vector3.UP, 60.0) + Vector3.UP * 0.1; p.velocity = Vector3.ZERO; await w(0.6)
	for x in [["wood", 3], ["cloth", 1], ["meat", 6], ["fungus", 6], ["root", 4], ["leg", 3]]: p.bag.grow(4); p.add_item(x[0], x[1])
	ok("senza fuoco non si cucina", not p.can_craft(rec("roast"))); ok("il falo' si costruisce", p.can_craft(rec("fire"))); p.craft(rec("fire")); ok("fatto", p.count("fire") == 1)
	p.quicks[4] = "fire"; p._select(Bal.HAND_ITEMS.find("fire")); await w(0.5); ok("in mano", p.item() == "fire"); p._use(); await w(0.4); ok("falo' acceso", g.fires.size() == 1 and p.count("fire") == 0 and g.fire_far(p.chest()) < Bal.COOK_R, g.fire_far(p.chest()))
	t0 = p.temp; await w(3.0); ok("scalda", p.temp > t0 + 10, [t0, p.temp])
	# cucina
	for k in ["roast", "soup", "tea"]: ok("si puo' fare " + k, p.can_craft(rec(k))); p.craft(rec(k)); ok("cotto " + k, p.count(k) == 1)
	ok("l'acqua viene dalla borraccia", p.sips() == 2, p.sips()); p._select(Bal.HAND_ITEMS.find("soup")); await w(0.5); p.hunger = 40; p.thirst = 40; p.temp = -60; var c0 = p.hero.v("climb_speed")
	p.bot = {"x": 1, "use": true}; await w(3.2); p.bot = {"x": 1}; await w(0.4); ok("mangiata tenendo premuto, poi torna la lama", p.count("soup") == 0 and p.meal == "soup" and p.item() == "machete", [p.item(), p.meal]); ok("sazia, disseta, scalda e fa scalare meglio", p.hunger > 63 and p.thirst > 63 and p.temp > -25 and is_equal_approx(p.hero.v("climb_speed") - c0, 0.15), [p.hunger, p.thirst, p.temp])
	p.consume("roast"); ok("un pasto per volta", p.meal == "roast" and is_equal_approx(p.hero.v("climb_speed"), c0) and p.hero.v("melee_dmg") == 0.15); p.fed = 0.2; await w(0.5); ok("il pasto finisce", p.meal == "" and p.hero.v("melee_dmg") == 0.0)
	p.venom = 0; p.consume("meat"); ok("carne cruda: veleno", p.venom > 0); p.venom = 0; p.consume("flask"); ok("un sorso", p.sips() == 1); p.drink_here(); ok("riempita", p.sips() == 4 and p.thirst == 100.0)
	# acqua vera
	var W = null
	for l in g.gen.lakes:
		var q = Vector3(l.pos.x, l.pos.y - 0.4, l.pos.z)
		if g.gen.sdf(q) < 0.0 and g.gen.sdf(q + Vector3.UP * 1.6) < 0.0: W = l.pos; break
	if W != null: ok("l'acqua si vede", g.water_seen(W + Vector3.UP * 1.5, Vector3.DOWN)); ok("e il vuoto no", not g.water_seen(W + Vector3.UP * 1.5, Vector3.UP))
	# funghi e radici in terra
	var herbs = {}
	for z in 4000:
		if herbs.size() == 2: break
		await get_tree().process_frame
		for k in g.world.digs:
			for D in g.world.digs[k]: if D.kind in ["shroom", "root"]: herbs[D.kind] = D
		if z > 200: break
	print("  erbe vicine ", herbs.keys())
	for k in herbs: var it = g.dig_loot(herbs[k]); ok("si raccoglie " + k, it.has({"shroom": "fungus", "root": "root"}[k]), it)
	if dev.a.has("foto"):
		p.hunger = 24; p.thirst = 8; p.temp = -62; p.consume("tea"); p.thirst = 8; p.temp = -62; var f = g.fires.values()[0]; var d = f - p.cam.global_position; p.yaw = atan2(-d.x, -d.z); p.pitch = -0.35; await w(0.6); await dev.shot("bi_falo")
		g.hud.ui.toggle(); g.hud.ui.tab = 2; await w(0.5); await dev.shot("bi_cucina"); g.hud.ui.close()
		for k in ["flask", "stew", "skewer", "fungus", "fire"]: p.add_item(k, 1); p._select(Bal.HAND_ITEMS.find(k)); p.torch_on = true; await w(0.7); await dev.shot("bi_" + k)
		if herbs.size() > 0:
			for k in herbs: var D = herbs[k]; p.bot = {"x": 1}; p.global_position = g.gen.drop(D.pos + Vector3(0.9, 1, 0), 10) + Vector3.UP * 0.1; await w(0.5); d = D.pos - p.cam.global_position; p.yaw = atan2(-d.x, -d.z); p.pitch = -0.7; p.torch_on = true; p.torch_fuel = 100.0; await w(0.5); await dev.shot("bi_" + k)
	# si spegne
	Net.level = 1
	var fi = g.fires.keys()[0]; Net.objs[fi].data.t0 -= Bal.FIRE_LIFE + 5; await w(2.4); ok("si spegne", g.fires.is_empty() and g.lamps.is_empty(), [g.fires, g.lamps])
	p.hunger = 5; p.thirst = 5; p.rise(home, {}); ok("rianimato non muore di fame", p.hunger == 40.0 and p.thirst == 40.0)
	main._set_hero(mine); print("FALLITI ", fails); get_tree().quit()
