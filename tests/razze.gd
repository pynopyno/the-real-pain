extends "res://tests/meccaniche.gd"
## Razze (0.31): regole, corpi, sensi dell'uomo talpa, furtivita', carne viva. --foto=1 con finestra: ra_*.
func pic(n):
	await get_tree().process_frame; await get_tree().process_frame; await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("user://ra_%s.png" % n)
func lineup():
	var layers = []
	for c in main.find_children("*", "", true, false): if (c is CanvasItem or c is CanvasLayer) and c.visible: c.visible = false; layers.append(c)
	var W = Node3D.new(); get_tree().root.add_child(W); var cam = Camera3D.new(); cam.fov = 38; W.add_child(cam); cam.make_current()
	var env = WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.10,0.10,0.10); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.6,0.6,0.6); env.environment.ambient_light_energy = 0.6; W.add_child(env)
	var l = DirectionalLight3D.new(); l.rotation = Vector3(-0.8, 2.6, 0); W.add_child(l)
	for set in 2:
		var all = []
		for i in 10:
			var kin = (i % 4) if set == 0 else (i % 3 + 1); var b = Body.make(i % 5 + 8 * kin, Color(0.33,0.14,0.13)); W.add_child(b); all.append(b)
			b.position = Vector3(3.6 - (i % 5) * 1.8, 0, 0 if i < 5 else 9.0); b.rotation.y = 0.35 if set == 0 else 0.9
		for f in 40:
			await get_tree().process_frame
			for i in 10: all[i].pose(0.03, "walk" if set == 0 or i % 2 == 0 else "climb", Vector3.ZERO if set == 0 else Vector3(0, 0, -3), false, 0.0, 0.0, "")
		if set == 0:
			for i in 3: var hd = all[i + 1].global_transform * all[i + 1].head + Vector3.UP * 0.08; cam.look_at_from_position(hd + Vector3(-0.55, 0.0, -1.0), hd); await pic("volto%d" % i)
		cam.position = Vector3(0, 1.2, -6.4); cam.rotation = Vector3(0, PI, 0); await pic("fila%d" % set)
		for b in all.slice(5): b.position.z = 0
		for b in all.slice(0, 5): b.position.z = 9
		await pic("fila%db" % set)
		for b in all: b.queue_free()
	W.queue_free(); for c in layers: c.visible = true
func _ready():
	await get_tree().process_frame; var foto = dev.a.has("foto"); var mine = main.profile.hero
	for k in Hero.RACES:
		var R = Hero.RACES[k]
		for j in Hero.JOBS:
			main._set_hero(Hero.create("Prova", j, {}, k)); main.profile.kit = {}; for i in Bal.ITEMS: main.profile.kit[i] = Bal.ITEMS[i].kit
			if not main.kit_fits(): ok("dotazione %s %s" % [k, j], false)
		var h = Hero.new(Hero.create("Prova", "cuoco", {}, k)); ok(k + ": effetti e testi", R.fx.keys().all(func(e): return is_equal_approx(h.v(e) - Hero.new(Hero.create("P", "cuoco")).v(e) + (0.1 if e == "xp" and k == "umano" else 0.0), R.fx[e]) or Hero.CAPS.has(e)) and R.gift != "" and R.bad != "")
	ok("esploratore di prima: umano", Hero.new({"job": "cuoco", "at": {}, "m": {}, "perks": []}).race().name == "Umano"); ok("l'umano ha un punto in piu'", Hero.points("umano") == 4 and Hero.points("troll") == 3)
	var t = Hero.new(Hero.create("P", "bardo", {}, "troll")).sheet(); ok("i pesi si leggono giusti", t[12][1] == "+25%" or t[12][1] == "+23%", t[12]); 
	for i in 40: if Body.fix(i) != Body.look_of(i) + 8 * Body.kin_of(i) or Body.look_of(i) > 4 or Body.kin_of(i) > 3: ok("indice del corpo", false, i)
	ok("indici strani", Body.fix(999) < 32 and Body.fix(-5) == 0)
	if foto:
		await lineup()
		for k in ["goblino", "troll", "talpa", "umano"]: main._new = {"race": k, "job": "sciamano" if k != "troll" else "guerriero", "extra": {}, "msg": ""}; main._create(func(): pass); await w(0.5); await pic("crea_" + k)
	for k in ["goblino", "troll", "talpa"]:
		main._set_hero(Hero.create("Prova", "guerriero", {}, k)); main._do_host(); await w(0.2); Net.cloud = 3; ok(k + ": il corpo viaggia", Body.kin_of(Net.players[1].body) == Hero.RACES.keys().find(k) and Net.race(1).name == Hero.RACES[k].name and Net.race(-105).name == "Umano")
		if k == "goblino" and foto: await w(0.4); await pic("campo")
		Net.start_expedition(int(dev.a.get("seed", "1001")), 0.2); g = main.game
		while g.loading(): await get_tree().process_frame
		p = g.player; p.bot = {"x": 1}; g.hud._intro = 0.0; var E = g.enemies; E.director.set_physics_process(false); E.nests.clear(); E.sims.clear(); E.zones.clear(); E.zombies.men.clear(); E.raiders.groups.clear(); E.critters.all.clear(); await w(1.2)
		ok(k + ": occhi e vita", absf(p._eye - Hero.RACES[k].eye) < 0.02 and p.hp == p.max_hp() and p.hp == 118 + Hero.RACES[k].fx.get("hp", 0.0), [p._eye, p.hp]); if foto: p.torch_on = true; await w(0.5); await pic("mano_" + k)
		match k:
			"goblino":
				p.consume("meat") if p.count("meat") > 0 else p.add_item("meat", 1); p.consume("meat"); ok("carne cruda senza veleno", p.venom == 0.0); p.poison(10); ok("veleno piu' che dimezzato", p.venom > 2.0 and p.venom <= 5.0, p.venom); p.venom = 0
				p.torch_on = false; await w(0.6); var f = Vector3(-sin(p.yaw), 0, -cos(p.yaw)); var z = E.zombies._rise(g.gen.drop(p.global_position + f * 7.5 + Vector3.UP), atan2(f.x, f.z)); p.torch_on = false; z.t = 99.0; z.dir = Vector3.ZERO; await w(2.5); var d = z.pos.distance_to(p.global_position)
				ok("a 7 metri non lo nota", z.mood == 0 and d > 5.6 and E.raiders.sees(z.pos + Vector3.UP * 1.5, p.chest()), [z.mood, d]); Net.players[1].body = 0; await w(1.5); ok("un umano si'", z.mood != 0, z.mood)
			"troll":
				p._safe = 0; p.hp = 60; await w(3); ok("la carne si chiude", p.hp > 60.7, p.hp); var c0 = p.hp; p.mode = Player.M.CLIMB; p.struck(10, p.chest() + Vector3.RIGHT, 5.0, true, "prova"); ok("non si stacca", p.mode == Player.M.CLIMB and p.hp < c0); p.mode = 0
			"talpa":
				ok("vede di piu'", g._env.ambient_light_energy > Bal.AMBIENT * 1.8); var q = g.gen.path[mini(3, g.gen.path.size() - 1)]; E.zombies._rise(g.gen.drop(p.global_position + Vector3(2, 1, 4)), 0.0).stun = 1e6; E.zombies._rise(g.gen.drop(p.global_position + Vector3(-3, 1, -4)), 0.0).stun = 1e6; await w(2.0)
				pass
				ok("sente chi c'e' vicino", g.magic.near(p.chest(), p.hero.v("sense")).size() == 2); await aim(p.global_position + Vector3(2, 1, 4)); await w(1.5); ok("solo da fermo", g.hud._still > 0.9 or not foto, g.hud._still); if foto: p.torch_on = false; await w(0.5); print("  sente: ", g.hud._felt, " still ", g.hud._still, " cam ", p.cam.global_position, " dietro ", g.hud._felt.map(func(x): return p.cam.is_position_behind(x.pos)), " bot ", p.moving); await pic("sente"); g.hud.sheet.toggle(); await w(0.3); await pic("scheda"); g.hud.sheet.close()
		if k == "troll": p.damage(9999, "prova"); await w(6.0); ok("caduto con la sua razza", main.profile.graves[0].race == "troll")
		Net.leave(); main._drop_game(); main._to_menu(); await w(0.6)
	main._set_hero(mine); print("FALLITI ", fails); get_tree().quit()
