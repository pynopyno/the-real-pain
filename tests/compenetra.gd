extends "res://tests/meccaniche.gd"
## Scalata a caso su tante pareti: il corpo non deve mai finire dentro la roccia. Va lanciato con --fixed-fps 60. --prove=n
## Dentro la roccia: guardando verso l'aria la prima faccia che si incontra e' vista da dietro.
func inside(c):
	var q = PhysicsRayQueryParameters3D.create(c, c + g.gen.normal(c, 0.4) * 3.0, 1); var sp = p.get_world_3d().direct_space_state; var b = sp.intersect_ray(q)
	if b.is_empty(): return g.gen.sdf(c) > 0.8
	q.hit_back_faces = false; var f = sp.intersect_ray(q)
	return f.is_empty() or f.position.distance_to(c) > b.position.distance_to(c) + 0.01
func _ready():
	await get_tree().process_frame
	var sd = int(dev.a.get("seed", "1000"))
	main._do_host(); Net.start_expedition(sd, 0.5); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; var G = g.gen; var E = g.enemies; E.zombies.set_physics_process(false); E.set_physics_process(false); E.director.set_physics_process(false); E.raiders.set_physics_process(false); E.nests.clear(); E.zones.clear()
	Net.cloud = 3; var rng = RandomNumberGenerator.new(); rng.seed = sd * 7 + 1; var tot = 0; var bad = 0; var deep = 0; var worst = 0.0; var secs = 0.0; var rescued = 0; var voids = 0; var cal = [0, 0, 0, 0]; var why = {}
	for k in int(dev.a.get("prove", "60")):
		var i = rng.randi() % G._pa.size(); var c = G._pa[i] + G._ab[i] * rng.randf(); var a = rng.randf() * TAU; var d = Vector3(cos(a), 0, sin(a)); var t = G.march(c, d, 40)
		if t < 2 or G.sdf(c) > -1.0: continue
		await put(c + d * (t - 0.65) - Vector3.UP * 1.1); await aim(c + d * (t + 1)); await tap("grab")
		if p.mode != 1: continue
		if tot < 8:      # il controllo stesso: punti presi apposta dentro e fuori
			for j in 40:
				var x = p.chest() + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 1.5; var v = G.sdf(x)
				if v > 0.35 and v < 1.2: cal[0] += 1; cal[1] += int(inside(x))
				elif v < -0.35: cal[2] += 1; cal[3] += int(inside(x))
		tot += 1; var hist = []; var into = false; p.bot = {"fwd": true}; var hold = 0
		for f in 60 * 14:
			p._safe = 9.0; p.stamina = 100; p.fatigue = 0; p.hp = 100; p.crouched = false if p.mode == 1 else p.crouched
			hold -= 1
			if hold <= 0:
				hold = rng.randi_range(15, 80); p.bot = {}
				p.bot[["fwd", "fwd", "fwd", "fwd", "fwd", "back"][rng.randi() % 6]] = true
				var s = rng.randi() % 4
				if s < 2: p.bot[["left", "right"][s]] = true
				if rng.randf() < 0.25: p.bot["tap_jump"] = true
				if rng.randf() < 0.3: p.yaw += rng.randf_range(-1.2, 1.2)
			if p.mode == 0 and rng.randf() < 0.25: p.bot["tap_grab"] = true
			var m0 = p.mode; var p0 = p.global_position
			await get_tree().physics_frame; secs += 1.0 / 60
			var sdv = G.sdf(p.chest()); worst = maxf(worst, sdv)
			hist.append("m%d>%d sdf %.2f v(%.1f %.1f %.1f) d%.2f snag %.2f brake %.1f h%.2f" % [m0, p.mode, sdv, p.velocity.x, p.velocity.y, p.velocity.z, p.global_position.distance_to(p0), p._snag, p._brake, p.cap.height])
			if hist.size() > 14: hist.pop_front()
			var now = inside(p.chest())
			if now and not into:
				into = true; bad += 1; why[m0] = why.get(m0, 0) + 1
				if bad <= int(dev.a.get("mostra", "3")): print("  DENTRO a ", p.global_position, " n ", p.wall_n, " roccia n ", G.normal(p.chest(), 0.5)); for h in hist: print("     ", h)
			if sdv > 0.8: deep += 1
			if into and not now: into = false; rescued += 1
			if p.global_position.y < -G.depth - 30: voids += 1; break
	print("controllo: dentro %d su %d, fuori %d sbagliati su %d" % [cal[1], cal[0], cal[3], cal[2]])
	print("pareti %d, %.0f s di scalata, dentro %d volte (%s per modo), uscito %d, fotogrammi oltre 0.8 m %d, massimo %.2f, caduti nel nulla %d" % [tot, secs, bad, why, rescued, deep, worst, voids])
	ok("mai dentro la roccia", tot > 10 and bad == 0, bad); print("FALLITI ", fails); get_tree().quit()
