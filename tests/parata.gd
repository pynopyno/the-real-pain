extends "res://tests/meccaniche.gd"
## 0.32: parata con arma e scudo, parata perfetta, risposta, guardia che cede, scudo che si spezza. --foto=1 con finestra: pa_*
func pic(n):
	if not dev.a.has("foto"): return
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("user://pa_%s.png" % n)
func up(s = 0.6):      # alza la guardia e aspetta che non sia piu' perfetta
	p.bot.erase("grab"); await w(0.9); p.bot["grab"] = true; await w(s)
func fresh(): p._safe = 0; p.hp = p.max_hp(); p.stamina = p.max_stamina(); p.armor = 0
func _ready():
	await get_tree().process_frame
	if dev.a.get("parte", "") == "figure": await figure(); return
	main._do_host(); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1001")), 0.3); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; var E = g.enemies
	E.director.set_physics_process(false); E.nests.clear(); E.sims.clear(); E.zones.clear(); E.zombies.men.clear(); E.raiders.groups.clear(); E.critters.all.clear()
	await w(1); var f = -p.cam.global_basis.z; f.y = 0; f = f.normalized(); var front = p.chest() + f * 1.5; var back = p.chest() - f * 1.5
	# con l'arma
	fresh(); p.struck(20, front, 0, false, "prova", 1); var full = p.max_hp() - p.hp
	await up(); ok("guardia alzata", p.guarding and p.guard_with() == "weapon" and p.mode == Player.M.WALK, [p.guarding, p.mode]); await pic("arma")
	fresh(); front = p.chest() + f * 1.5; back = p.chest() - f * 1.5; p.struck(20, front, 0, false, "prova", 1); var half = p.max_hp() - p.hp; ok("l'arma ferma meta'", half < full * 0.6 and half > full * 0.3, [full, half]); ok("costa fiato", p.stamina < p.max_stamina() - 8, p.stamina)
	fresh(); p.struck(20, back, 0, false, "prova", 1); ok("alle spalle no", absf(p.max_hp() - p.hp - full) < 0.1)
	fresh(); p.struck(20, front, 0, false, "prova", 2); ok("un proiettile no", absf(p.max_hp() - p.hp - full) < 0.1)
	fresh(); p.struck(20, front, 0, false, "prova"); ok("lo schianto non si para", absf(p.max_hp() - p.hp - full) < 0.1)
	# scudo
	p.bot.erase("grab"); p.add_item("buckler", 1); for b in p.bag.st: if b.k == "buckler": p.use_from(p.bag, b, g.hud.ui); break
	ok("scudo al braccio", p.shield() == "buckler" and p.count("buckler") == 0, p.gear.on); ok("un guanto non e' uno scudo", not Gear.takes("handr", "buckler") and Gear.takes("handl", "glove"))
	await pic("scudo_giu"); await up(); await pic("scudo_su"); fresh(); var d0 = p.gear.on.handl.d; p.struck(20, front, 0, false, "prova", 2); var few = p.max_hp() - p.hp
	ok("lo scudo ferma i proiettili", few < full * 0.25, few); ok("e si consuma", p.gear.on.handl.d < d0, p.gear.on.handl.d)
	fresh(); E._on_hit("venom", 10.0, front); ok("il veleno resta fuori", p.venom <= 0.0, p.venom)
	fresh(); p.stamina = 3; p.struck(26, front, 0, false, "prova", 2); await w(0.1); ok("senza fiato la guardia cede", not p.guarding and p.max_hp() - p.hp > 12, [p.guarding, p.hp]); p.stamina = 100; await w(0.6); ok("per un po'", not p.guarding); await w(1.0); ok("poi torna", p.guarding)
	p.gear.on.handl.d = 5.0; fresh(); p.struck(20, front, 0, false, "prova", 1); ok("si spezza", not p.gear.on.has("handl") and p.shield() == ""); p.gear.on["handl"] = {"k": "shield", "d": 340.0}; p.geared()
	p.bag.add("pistol", 1); p._select(Bal.HAND_ITEMS.find("pistol")); p.mags["pistol"] = 5; await up(); ok("scudo e pistola insieme", p.guarding and p.gun() == "pistol"); await pic("lamiera_pistola")
	p._select(Bal.HAND_ITEMS.find("machete")); await w(0.5)
	# in guardia si va piano
	p.bot["fwd"] = true; p.bot["sprint"] = true; await w(0.4); var sp = Vector2(p.velocity.x, p.velocity.z).length(); p.bot.erase("fwd"); p.bot.erase("sprint"); ok("in guardia niente corsa", sp < Bal.WALK * 0.75, sp)
	# parata perfetta
	p.bot.erase("grab"); await w(0.9); var at = E.raiders.ground(p.global_position + f * 1.5 + Vector3.UP * 0.5); if at == Vector3.INF: at = p.global_position + f * 1.5
	var z = E.zombies._rise(at, 0.0); await w(0.4); if E.zombies.men.is_empty(): ok("lo zombie c'e'", false)
	else:
		z = E.zombies.men.values()[0]; z.hp = 400.0; z.stun = 0.0; z.wind = 5.0; await aim(z.pos + Vector3.UP * 1.2); fresh()
		p.bot["grab"] = true; await get_tree().process_frame; await get_tree().process_frame; ok("con un nemico davanti si para", p.guarding and p.mode == Player.M.WALK)
		E._on_hit("zombie", 11.0, z.pos + Vector3.UP * 1.2); ok("perfetta: nessun danno", p.hp == p.max_hp() and p.guard_fx > 0.9 and p.riposte > 0, p.hp); await pic("perfetta")
		await get_tree().physics_frame; ok("lo zombie resta scoperto", z.stun > 1.2 and z.wind == 0.0, [z.stun, z.wind])
		var h0 = z.hp; await tap("use"); await w(0.4); var hit = h0 - z.hp; ok("la risposta fa piu' male", p.riposte == 0.0 and hit > 36.0 * 1.4, hit)
		await w(1.0); z.stun = 1e6; z.wind = 0.0; fresh(); p.bot.erase("grab"); await get_tree().process_frame; await get_tree().process_frame; p.bot["grab"] = true; await w(0.05)
		p.bot.erase("grab"); await get_tree().process_frame; await get_tree().process_frame; p.bot["grab"] = true; await get_tree().process_frame; await get_tree().process_frame
		E._on_hit("zombie", 11.0, z.pos + Vector3.UP * 1.2); ok("a raffica non vale", p.guard_fx == 0.0 and p.hp < p.max_hp(), [p.guard_fx, p.hp]); E.zombies.men.clear()
	p.bot.erase("grab"); await w(1.5)
	# la presa resta la presa
	var ok_g = false
	for a in 24:
		p.yaw = a * TAU / 24; p.pitch = 0; await get_tree().process_frame; var c = p.chest(); var h = p.ray(c, c + Vector3(-sin(p.yaw), 0, -cos(p.yaw)) * 14.0)
		if h.is_empty() or h.normal.y > 0.4 or h.normal.y < -0.3: continue
		await put(h.position + h.normal * 0.55 - Vector3.UP * 0.9); await aim(h.position); p.stamina = 100; p.bot["grab"] = true; p.bot["tap_grab"] = true; await w(0.3); p.bot.erase("tap_grab"); ok_g = p.mode == Player.M.CLIMB; p.bot.erase("grab"); if ok_g: break
	ok("col destro ci si aggrappa ancora", ok_g and not p.guarding, p.mode); await pic("parete")
	print("FALLITI ", fails); get_tree().quit()

## I compagni con lo scudo, visti da fuori (--parte=figure --foto=1).
func figure():
	for c in main.find_children("*", "", true, false): if (c is CanvasItem or c is CanvasLayer) and c.visible: c.visible = false
	var W = Node3D.new(); get_tree().root.add_child(W); var cam = Camera3D.new(); cam.fov = 38; W.add_child(cam); cam.make_current(); var i = 0
	var env = WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.10, 0.10, 0.10); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.6, 0.6, 0.6); W.add_child(env)
	var l = DirectionalLight3D.new(); l.rotation = Vector3(-0.8, 2.6, 0); W.add_child(l)
	for q in [[0, "machete", 1, 0], [1, "machete", 11, 0], [2, "machete", 10, 0], [3, "pistol", 12, 0], [17, "machete", 12, 0], [4, "machete", 2, 1]]:
		var av = Avatar.new(); W.add_child(av); av.setup(100 + i, Color(0.33, 0.14, 0.13), "", q[0])
		var at = Vector3(3.2 - i * 1.25, 0, 0); av.position = at; i += 1
		av.ext = [at, 0.45, 0.0, Player.M.WALK if q[3] == 0 else Player.M.CLIMB, false, q[1], 100.0, 0, PackedVector3Array(), 0.0, Vector3(0.9, 0, 0.4), false, q[2]]; av.apply(av.ext)
	cam.position = Vector3(0, 1.2, -6.4); cam.rotation = Vector3(0, PI, 0); await w(1.5); await pic("figure"); get_tree().quit()
