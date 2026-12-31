extends "res://tests/meccaniche.gd"
## Mirino, rinculo, scia dei balzi e reazione dei ragni. Con --foto=1 (e finestra) salva le schermate.
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.start_expedition(int(dev.a.get("seed", "1001")), 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; var G = g.gen; var E = g.enemies; E.zombies.men.clear(); var foto = dev.a.has("foto"); g.hud._intro = 0
	E.director.set_physics_process(false); E.raiders.set_physics_process(false); E.nests.clear(); E.sims.clear(); await w(0.5)
	var H = G.halls[1]; await put(G.drop(H.pos) + Vector3.UP * 0.2); p.bag = Bag.new(3); p.bag.add("pistol", 1); p.bag.add("shotgun", 1); p.bag.add("bullets", 40); p.bag.add("shells", 20); p.torch_on = true
	p._select(Bal.HAND_ITEMS.find("pistol")); p.pitch = 0.0; await w(1.0); var W = Bal.WEAPONS.pistol; p.set_process_input(false); p.set_process_unhandled_input(false)      # il mouse vero non deve disturbare
	var fermo = p.spread(W); if foto: await dev.shot("m_fermo")
	# la direzione piu' libera, per poter correre
	var far = 0.0
	for k in 16:
		var d = Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 16); var t = G.march(p.chest(), d, 40.0); if t < 0: t = 40.0
		if t > far: far = t; p.yaw = k * TAU / 16
	p.bot = {"fwd": true}; await w(0.6); var passo = p.spread(W); if foto: await dev.shot("m_passo")
	p.bot = {"fwd": true, "sprint": true}; await w(0.6); var corsa = p.spread(W); p.bot = {"x": 1}; await w(1.2); var dopo = p.spread(W)
	ok("il mirino si apre muovendosi", fermo > 0.1 and passo > fermo * 1.08 and corsa > passo * 1.05, "fermo %.4f passo %.4f corsa %.4f" % [fermo, passo, corsa]); ok("fermandosi si richiude", dopo < fermo * 1.3, dopo)
	# rinculo: la vista sale e torna quasi dov'era
	for a in ["pistol", "shotgun"]:
		p._select(Bal.HAND_ITEMS.find(a)); p.mags[a] = 5; await w(1.2); p.pitch = 0.0; await w(0.1); var r0 = p.cam.rotation.x; var pk = [0.0]; var cb = func(): pk[0] = maxf(pk[0], p.cam.rotation.x - r0)
		get_tree().process_frame.connect(cb); await tap("use"); await w(0.15); get_tree().process_frame.disconnect(cb); var top = pk[0]
		var largo = p.spread(Bal.WEAPONS[a]); if foto and a == "shotgun": await dev.shot("m_colpo")
		await w(1.5); var resta = p.cam.rotation.x - r0
		ok("rinculo %s: sale e torna" % a, top > Bal.WEAPONS[a].kick * 0.35 and resta < top * 0.75 and resta > 0.0, "%.4f poi %.4f, mirino %.4f" % [top, resta, largo])
	# precisione a 12 m contro un ragno medio: fermi e di corsa
	for f in [0.0, 1.0, 2.0]: print("  raggio dei colpi a 12 m, apertura %.0f: %.2f m" % [f, tan(W.spread + W.loose * f) * 12.0])
	# ragno colpito
	var at = G.drop(p.global_position - p.global_basis.z * 0 + Vector3(-sin(p.yaw), 1, -cos(p.yaw)) * 3.6)
	var n = {"pos": at, "n": Vector3.UP, "sp": [], "max": 1, "grow": 0.0, "mad": 0.0, "f": 0.5, "hall": -1, "alert": 0.0}
	E._spawn(n, true); E.nests.append(n); var s = n.sp[0]; s.size = 1; s.hp = 100.0; s.skill = ""; s.hov = 0.32 * Bal.SPIDER_SIZES[1].scale; s.pos = at; s.up = Vector3.UP; for k in 8: E.crawl(s, Vector3(0.1, 0, 0.1), 0.05)
	E.set_physics_process(false); E._broadcast(); await w(0.6); await aim(s.pos)
	for i in 30: E._broadcast(); await get_tree().physics_frame
	if foto: await dev.shot("m_ragno0")
	ok("il ragno si vede", E._vis.has(s.id)); E.felt(["spider", s.id, s.pos, (s.pos - p.cam.global_position).normalized(), 0.8]); Net.strike("spider", s.id, 25.0, p.cam.global_position); await get_tree().process_frame; await get_tree().process_frame
	var v = E._vis.get(s.id, {}); ok("colpito reagisce", v.get("hit", 0.0) > 0.3, v.get("hit", 0.0)); E._broadcast(); await w(0.05); if foto: await dev.shot("m_ragno1")
	for i in 40: E._broadcast(); await get_tree().physics_frame
	ok("poi si riprende", v.get("hit", 1.0) == 0.0)
	Net.strike("spider", s.id, 200.0, p.cam.global_position); await w(0.2); ok("e muore come prima", not E._vis.has(s.id) and E._dead.size() == 1)
	# La scia avanza durante il volo, senza anticipare il punto di arrivo.
	var c = p.cam.global_position; var fw = -p.cam.global_basis.z; var x = p.cam.global_basis.x; p.pitch = 0.0
	E.shots.trail(1, c + fw * 9 - x * 4, c + fw * 9 + x * 4)
	var tr = E.shots._trails.back()
	await w(tr.len * 0.50)
	var progress = (tr.points.back()-tr.a).length()/tr.a.distance_to(tr.b)
	ok("scia già in volo", tr.n.visible and progress>0.25 and progress<0.75, progress)
	if foto: await dev.shot("m_scia")
	await w(tr.len*0.50+0.07)
	ok("scia in dissolvenza",tr.n.visible and tr.mt.get_shader_parameter("glow")<Bal.LEAP_GLOW)
	await w(0.35)
	ok("scia sparita", E.shots._trails.is_empty())
	print("FALLITI ", fails); get_tree().quit()
