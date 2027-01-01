extends Node
## Insenature: ci si sdraia, si entra, si percorrono fino in fondo e si torna. Headless.
var main; var dev; var g; var p
var fails := 0
func ok(n, c, extra = ""):
	print(("  OK   " if c else "  FAIL "), n, "  ", extra)
	if not c: fails += 1
func w(s):
	var t: float = s
	while t > 0: await get_tree().physics_frame; t -= 1.0 / 60
func put(pos):
	p.untie(); p.mode = 0; p.velocity = Vector3.ZERO; p.frozen = true; p.global_position = pos; p.bot = {"x": 1}
	g.world.focus = pos
	var t := 0
	while (not g.world.area_loaded(pos) or g.gen.coves.size() > 0 and range(g.gen.coves.size()).any(func(i): return g.gen.coves[i].box.has_point(pos) and g.world.coves.get(i) == null)) and t < 3000: await get_tree().process_frame; t += 1
	await w(0.5); p.frozen = false; await w(0.6); p.hp = 100; p.stamina = 100; p._air_speed = 0
func tap(k):
	p.bot["tap_" + k] = true; await get_tree().process_frame; await get_tree().physics_frame; await get_tree().physics_frame; p.bot.erase("tap_" + k)
## Sdraiato sulla linea al punto s, rivolto in avanti.
func lay(q: PackedVector3Array, s: int):
	var o: Vector3 = q[s + 1] - q[s] if s < q.size() - 1 else q[s] - q[s - 1]
	p.yaw = atan2(-o.x, -o.z); p.lie_yaw = p.yaw; p._lie = true; p.prone = true; p.cap.radius = 0.27; p.cap.height = Bal.PRONE_H; p.col.position.y = Bal.PRONE_H * 0.5
	await put(q[s] + Vector3.UP * 0.1)
## Segue la linea dal punto a al punto b guardando un metro e mezzo avanti. Restituisce [arrivato, secondi, dove].
func crawl(c, a: int, b: int, limit: float) -> Array:
	var q: PackedVector3Array = c.pts
	var j := a
	var d := signi(b - a)
	var t := 0.0
	var still := 0.0
	while t < limit:
		while j != b and Vector2(q[j].x - p.global_position.x, q[j].z - p.global_position.z).length() < 1.2: j += d
		var o: Vector3 = q[j] - p.global_position
		if j == b and Vector2(o.x, o.z).length() < 0.7: return [true, t, j]
		var to := atan2(-o.x, -o.z)      # se la meta e' alle spalle si va a gambero, col tasto S, come farebbe una persona
		var back: bool = p.prone and absf(wrapf(to - p.lie_yaw, -PI, PI)) > PI * 0.5
		p.yaw = wrapf(to + (PI if back else 0.0), -PI, PI); p.pitch = 0.0
		p.bot = {"back": true} if back else {"fwd": true}
		var was: Vector3 = p.global_position
		await get_tree().physics_frame
		t += 1.0 / 60
		still = still + 1.0 / 60 if p.global_position.distance_to(was) < 0.003 else 0.0
		if fmod(t, 0.7) < 1.0 / 60:
			var cn: Array = g.gen.cove_at(p.global_position + Vector3.UP * 0.25)
			if still > 0.3 or j < 9 and b == 0: print("    t %.1f p %s linea %d dista %.2f nel tubo %s roccia %.2f urti %s h %.2f legge %.2f" % [t, p.global_position - q[j], j, Vector2(o.x, o.z).length(), "%.2f" % cn[0] if not cn.is_empty() else "NO", g.gen.rock(p.global_position + Vector3.UP * 0.3), range(p.get_slide_collision_count()).map(func(u): return p.get_slide_collision(u).get_normal().snapped(Vector3.ONE * 0.1)), p.cap.height, wrapf(p.yaw - atan2(-o.x, -o.z), -PI, PI)])
		if still > 2.0: return [false, t, j]
		if p.global_position.y < minf(q[0].y, q[q.size() - 1].y) - 4.0: return [false, -1.0, j]
	return [false, t, j]
## Dal centro di ogni insenatura raggi in tutte le direzioni: devono incontrare qualcosa dove finisce il vuoto, senza passare da un buco.
func holes():
	var bad := 0
	var rays := 0
	var sp: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var away := 0      # lontano dall'insenatura: roccia di sempre
	for i in g.gen.coves.size():
		var c: Dictionary = g.gen.coves[i]
		if c.crack: continue
		var q: PackedVector3Array = c.pts
		for s in range(0, q.size(), 9):
			p.frozen = true; p.global_position = q[s]; g.world.focus = q[s]
			var t := 0
			while (not g.world.area_loaded(q[s]) or range(g.gen.coves.size()).any(func(u): return g.gen.coves[u].box.has_point(q[s]) and g.world.coves.get(u) == null)) and t < 9000: await get_tree().process_frame; t += 1
			if t >= 9000: print("  non caricata ", i, " ", s)
			await get_tree().physics_frame; await get_tree().physics_frame
			sp = p.get_world_3d().direct_space_state
			for u in range(maxi(s - 4, 0), mini(s + 5, q.size())):
				var z: Vector2 = g.gen.Insenature.size_at(c, u)
				var o: Vector3 = q[u] + Vector3.UP * z.y * 0.45
				if g.gen.sdf(o) > -0.1: continue
				for a in 60:
					var y := 1.0 - 2.0 * (a + 0.5) / 60.0
					var d := Vector3(cos(a * 2.39996) * sqrt(1.0 - y * y), y, sin(a * 2.39996) * sqrt(1.0 - y * y))
					var far: float = g.gen.march(o, d, 9.0)
					if far < 0.0: continue
					var first := far
					while far < 14.0 and g.gen.sdf(o + d * (far + 1.3)) < 0.9: far += 0.25      # di striscio la roccia vera puo' scostarsi: si va fin dentro la pietra
					if far >= 14.0: continue
					rays += 1
					if not p.ray(o, o + d * (far + 1.3)).is_empty(): continue
					var x: Vector3 = o + d * first      # dove si esce dal vuoto, visto dall'imbocco piu' vicino: di lato, in alto, in dentro
					var where := ""
					for e in c.into.size():
						var E: Array = g.gen.Insenature._end(c, e)
						if x.distance_to(E[0]) > 3.0: continue
						var r: Vector3 = x - E[0]
						where = "di lato %.1f, alto %.1f, dentro %.1f%s, mezza apertura %s" % [r.dot(Vector3(-E[1].z, 0, E[1].x)), r.y, r.dot(E[1]), " (incrocio)" if c.into[e] >= 0 else "", g.gen.Insenature.size_at(c, E[2]).snapped(Vector2.ONE * 0.1)]
					if where == "" and u > 1 and u < q.size() - 2: where = "a meta', punto %d di %d" % [u, q.size() - 1]
					if where == "": away += 1; continue
					bad += 1
					var fl: Dictionary = p.ray(x + Vector3.UP * 0.4, x - Vector3.UP * 2.0)
					print("  buco? %d: %s, verso %s, sotto c'e' %s, tutto il raggio %s" % [i, where, d.snapped(Vector3.ONE * 0.1), "%.2f" % (fl.position.y - x.y) if not fl.is_empty() else "NIENTE", p.ray(o, o + d * 40.0).get("position", o).distance_to(o) - first])
	ok("nessun buco nelle pareti", bad <= rays / 2000, "%d raggi su %d, altri %d lontano" % [bad, rays, away])
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.start_expedition(int(dev.a.get("seed", "1000")), float(dev.a.get("taglia", "0.2"))); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player
	for x in [g.enemies, g.enemies.zombies, g.enemies.raiders, g.enemies.director]: x.set_physics_process(false)
	g.fauna.set_physics_process(false) if "fauna" in g and g.fauna else null
	await w(0.5)
	# al bivacco: giu', su, e la velocita'
	await tap("prone"); await w(0.6)
	ok("Ctrl sdraia", p.prone and p.cap.height < 0.6, "%.2f m, occhio %.2f" % [p.cap.height, p._eye])
	var a: Vector3 = p.global_position; var v := 0.0
	for u in 4:      # puo' esserci una cassa davanti: si prova in piu' direzioni
		a = p.global_position; p.bot = {"fwd": true}; await w(1.0); v = maxf(v, p.global_position.distance_to(a)); p.bot = {"x": 1}
		for k in 50: p.yaw = p._neck(p.yaw + 0.035); await get_tree().physics_frame
	ok("striscia piano", v > 0.5 and v < 1.7, "%.2f m/s" % v); p.bot = {"x": 1}
	ok("in rete e' sdraiato", int(p.state()[3]) == 40)
	await tap("prone"); await w(1.0)
	ok("Ctrl rialza", not p.prone and p.cap.height > 1.7, p.cap.height)
	await tap("prone"); await w(0.5); var was: bool = p.prone; await tap("jump"); await w(1.0); ok("Spazio rialza", was and not p.prone and p.cap.height > 1.7, [was, p._lie, p.prone, p.cap.height])
	ok("ci sono insenature", g.gen.coves.size() >= 1, g.gen.coves.size())
	var some: Array = range(g.gen.coves.size()).filter(func(i): return not g.gen.coves[i].crack)
	var joined := some.filter(func(i): return g.gen.coves[i].into.max() >= 0)
	some = (joined.slice(0, 2) + some.filter(func(i): return not i in joined)).slice(int(dev.a.get("parte", "0")), 0 if dev.a.get("parte", "0") == "buchi" else int(dev.a.get("parte", "0")) + int(dev.a.get("quante", "4")))
	for i in some:
		var c: Dictionary = g.gen.coves[i]
		var q: PackedVector3Array = c.pts
		var n := q.size() - 1
		print("  insenatura %d: %d m, %s, scende %.1f m, dal bivacco %.0f m" % [i, n, ("acqua" if c.wet else "asciutta") + (", incrocio" if c.into.max() >= 0 else "") + (", alta" if c.h > 1.0 else ""), q[0].y - q[n].y, q[0].distance_to(g.gen.start_pos)])
		var d := CaveGen._flat(q[1] - q[0]).normalized()
		var f: Vector3 = g.gen.drop(q[0] - d * 1.3 + Vector3.UP * 0.8, 4.0)
		p._lie = false
		if c.into[0] >= 0: f = q[0]; await lay(q, 0)      # parte da un'altra insenatura
		else: await put(f + Vector3.UP * 0.3); await w(0.5)
		ok("davanti all'imbocco si sta in piedi", p.is_on_floor() and p.global_position.distance_to(f) < 1.5, p.global_position - f)
		print("  prima: ", [p._lie, p.prone, p.cap.height, p.bot])
		var r: Array = await crawl(c, 1, 4, 6.0)
		if c.into[0] < 0 and c.h < 1.0: ok("in piedi non si entra", not r[0], r)
		if c.into[0] >= 0: await lay(q, 0)
		else:
			await put(f + Vector3.UP * 0.3); p.yaw = atan2(-d.x, -d.z); await tap("prone"); await w(0.4)
		r = await crawl(c, 1, n - (0 if c.ends[1] else 1), 130.0)
		ok("sdraiati si arriva in fondo", r[0], "%.0f s, %.2f m/s, punto %d di %d, %s" % [r[1], r[2] / maxf(r[1], 0.1), r[2], n, p.global_position - q[r[2]]])
		r = await crawl(c, n - 1, 0, 130.0)
		ok("e si torna indietro", r[0], "%.0f s, punto %d" % [r[1], r[2]])
		p.bot = {"x": 1}
		# in una strettoia non ci si gira e non ci si alza; in una stanzetta si'
		var tight := 3
		for u in range(3, n - 2): if g.gen.Insenature.size_at(c, u).x < g.gen.Insenature.size_at(c, tight).x: tight = u
		for room in ([false, true] if not c.rooms.is_empty() and c.h < 1.0 else []):
			var s: int = int(c.rooms[0][0]) if room else tight
			await lay(q, s)
			var y0: float = p.lie_yaw
			var turned := 0.0
			for u in 100: p.yaw = p._neck(p.yaw + 0.05); await get_tree().physics_frame; turned = maxf(turned, absf(wrapf(p.lie_yaw - y0, -PI, PI)))
			await tap("prone"); await w(1.0)
			var z: Vector2 = g.gen.Insenature.size_at(c, s)
			if room: ok("nella stanzetta ci si alza e ci si gira", p.cap.height > 1.7, "gira %.1f, alto %.2f, spazio %s" % [turned, p.cap.height, z])
			else: ok("nella strettoia no", p.prone and turned < 1.2, "gira %.1f, alto %.2f, spazio %s" % [turned, p.cap.height, z])
		await lay(q, n / 2)
		ok("a meta' si resta dentro", p.global_position.distance_to(q[n / 2]) < 1.0, p.global_position - q[n / 2])
	if dev.a.get("parte", "0") == "buchi": await holes()
	print("FALLITI: ", fails)
	get_tree().quit()
