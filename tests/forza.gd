extends "res://tests/armi.gd"
## Quanto fanno davvero le armi da fuoco (0.43): danno medio per colpo a 3, 8 e 16 m, mirando e no, su zombie e ragno. Stampa la tabella.
func hurt(k, foe, n, focus):
	var pitch = p.pitch
	var h0 = foe.hp; foe.hp = 1e6
	var at = foe.pos
	for i in n:
		if i % 10 == 0: foe.pos = at; foe.stun = 1e6; p._rc_to = Vector2.ZERO; p._rc = Vector2.ZERO; p.pitch = pitch; await w(0.12); p._rc_to = Vector2.ZERO; p._rc = Vector2.ZERO; p.pitch = pitch; await get_tree().process_frame
		main.hero.d.m["fuoco"][1] = 0.0; p._bloom = 0.0; p.aim_open = 0.0; p.focus = focus; p._fire(Bal.WEAPONS[k], k)
	await get_tree().process_frame; await get_tree().process_frame
	var out = (1e6 - foe.hp) / n; foe.hp = h0; foe.pos = at; return out
func _ready():
	await get_tree().process_frame; main._set_hero(Hero.create("Prova", "cuoco")); main._do_host(); Net.start_expedition(int(dev.a.get("seed", "1001")), 0.3); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; E = g.enemies; p._safe = 1e6; for x in [E.director, E.raiders]: x.set_physics_process(false)
	E.sims.clear(); E.nests.clear(); p.set_process_input(false); p.set_process_unhandled_input(false); p.bag = Bag.new(5); await w(0.5)
	# un punto e una direzione da cui si vedono tre bersagli in piedi a 3, 8 e 16 m
	var spots = []; var o = Vector3.ZERO; var dir = Vector3.FORWARD
	for H in g.gen.halls.slice(0, 5):
		for k in 6:
			if not spots.is_empty(): break
			var q = g.gen.drop(H.pos + Vector3(k * 1.5, 0, 0)); var eye = q + Vector3.UP * 1.62
			for i in 36:
				var d = Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 36); var l = [3.0, 8.0, 16.0].map(func(t): return g.gen.drop(eye + d * t))
				if l.any(func(x): return absf(x.y - q.y) > 2.5 or not E.raiders.sees(eye, x + Vector3.UP * 0.5) or not E.raiders.sees(eye, x + Vector3.UP * 1.7)): continue
				spots = l; dir = d; p.global_position = q; break
	E.zombies.set_physics_process(true); p.set_physics_process(false); await w(0.3); o = p.cam.global_position; ok("bersagli in vista", spots.size() == 3)
	var foes = []
	for x in spots: E.zombies._rise(x, 0.0); foes.append(E.zombies.men.values()[-1]); foes[-1].stun = 1e6; foes[-1].hp = 1e6
	await w(1.0); var homes = foes.map(func(z): return z.pos); var got = {}
	for lv in [0, 10, 26]:
		main.hero = Hero.new(Hero.create("Prova", "cuoco")); main.hero.d.m["fuoco"] = [lv, 0.0]
		for k in {0: ["pistol"], 10: ["pistol", "pistol2", "shotgun"], 26: ["pistol", "pistol3", "shotgun", "shotgun2", "shotgun3"]}[lv]:
			var row = []
			for d in 3:
				var z = foes[d]; E.zombies.men = {z.id: z}; z.pos = homes[d]; for i in 60: await get_tree().physics_frame; if i > 8 and E.zombies.vis.has(z.id) and E.zombies.vis.size() == 1 and E.zombies.vis[z.id].position.distance_to(z.pos) < 0.05: break
				var v = (z.pos + Vector3.UP * 1.1 - o).normalized(); p.yaw = atan2(-v.x, -v.z); var pt = asin(v.y); p.pitch = pt; await w(0.1)
				if lv == 0: print('    tiro ', d, ' ', E.trace(o, v, 40.0), ' muro ', g.gen.march(o, v, 40.0), ' visto ', E.zombies.vis[z.id].position, ' vero ', z.pos)
				for f in [1.0, 0.0]: p.pitch = pt; p._rc = Vector2.ZERO; p._rc_to = Vector2.ZERO; await get_tree().process_frame; row.append(snappedf(await hurt(k, z, 30, f), 0.1))
			got["%s_%d" % [k, lv]] = row; print("  livello %2d %-9s mirando/no a 3, 8, 16 m: %s" % [lv, k, row])
	ok("senza mirare a 8 m si spreca quasi tutto", got.pistol_0[3] < got.pistol_0[2] * 0.4, got.pistol_0); ok("la migliore fa molto di piu'", got.pistol3_26[0] > got.pistol_26[0] * 1.8 and got.shotgun3_26[0] > got.shotgun_26[0] * 1.8); ok("la pompa da lontano non serve", got.shotgun3_26[4] < got.shotgun3_26[0] * 0.25, got.shotgun3_26)
	E.set_physics_process(false)
	# due in fila: il colpo e' di chi sta davanti
	E.set_physics_process(true); E.zombies.men = {foes[1].id: foes[1], foes[0].id: foes[0]}; await w(0.3); var hitf = []
	for order in [[0, 1], [1, 0]]:
		E.zombies.vis = {foes[order[0]].id: E.zombies.vis[foes[order[0]].id], foes[order[1]].id: E.zombies.vis[foes[order[1]].id]}; hitf.append(E.trace(o, (E.zombies.vis[foes[0].id].position + Vector3.UP * 1.1 - o).normalized(), 40.0).get("id", -1))
	ok("in fila colpisce il primo", hitf == [foes[0].id, foes[0].id], [hitf, foes[0].id]); E.set_physics_process(false)
	# ragno vero
	for id in E.zombies.vis.keys(): E.zombies.vis[id].queue_free(); E.zombies.vis.erase(id)
	E.zombies.men.clear(); var n = {"pos": o + dir * 4 - Vector3.UP * 0.3, "n": Vector3.UP, "sp": [], "max": 1, "grow": 0.0, "mad": 0.0, "f": 0.5, "hall": -1, "alert": 0.0}
	E._spawn(n, true); E.nests.append(n); var s = n.sp[0]; s.size = 1; s.hp = 100.0; s.skill = ""; s.pos = n.pos; s.up = Vector3.UP; for i in 30: E._broadcast(); await get_tree().physics_frame
	var v = (E._vis[s.id].n.transform * Vector3(0, 0.14, -0.48) - p.cam.global_position).normalized(); p.yaw = atan2(-v.x, -v.z); p.pitch = asin(v.y); await w(0.1); var pt = p.pitch
	var shots = 0
	while E.sims.has(s.id) and shots < 40: p.pitch = pt; p._rc_to = Vector2.ZERO; p._rc = Vector2.ZERO; p.focus = 1.0; p._bloom = 0.0; p.aim_open = 0.0; await get_tree().process_frame; p._fire(Bal.WEAPONS.pistol3, "pistol3"); shots += 1; await get_tree().process_frame
	ok("anche i ragni muoiono", not E.sims.has(s.id), [shots, s.hp]); print("FALLITI ", fails); get_tree().quit()
