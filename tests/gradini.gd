extends "res://tests/meccaniche.gd"
## Ogni gradino si percorre tenendo solo "avanti": facciate, porte, scale delle case e dei villaggi, dritti e di sbieco. --senza=1 spegne l'aiuto (confronto)
func go(a, to, secs, flat = true):      # cammina da a fino a to; vero se arriva in pianta e in quota
	p.frozen = true; p.velocity = Vector3.ZERO; p.mode = 0; p.global_position = a; p._lag = Vector3.ZERO; await get_tree().physics_frame; p.frozen = false; p.hp = 1e6; p.stamina = 100; p.fatigue = 0
	p._stair_t = 1e9 if dev.a.has("senza") else 0.0; var hi = 0.0; peak = []; p.bot = {"x": 1}; await w(0.25); p.bot = {"fwd": true}
	for i in int(secs * 60):
		var d = to - p.global_position; p.yaw = atan2(-d.x, -d.z); p.pitch = 0; if Vector2(d.x, d.z).length() < 0.3: break
		if dev.a.has("senza"): p._stair_t = 1e9
		p.hp = 1e6; await get_tree().physics_frame; if p.velocity.y > hi: hi = p.velocity.y; peak = [snappedf(hi, 0.1), "modo", p.mode, "secondi", i / 60.0]
	p.bot = {"x": 1}; return Vector2(to.x - p.global_position.x, to.z - p.global_position.z).length() < 0.5 and (not flat or absf(to.y - p.global_position.y) < 0.7)
var peak = []
func what(h):
	var o = [peak]
	for i in p.get_slide_collision_count():
		var c = p.get_slide_collision(i); o.append([c.get_collider().get_class(), c.get_collider_shape().shape.get_class() if c.get_collider_shape() is CollisionShape3D else "", (h.inv * c.get_normal()).snapped(Vector3.ONE * 0.01), (h.inv * (c.get_position() - h.pos)).snapped(Vector3.ONE * 0.01)])
	return o
func _ready():
	await get_tree().process_frame; main._do_host(); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1001")), 0.2); g = main.game
	while g.loading() or g.player == null: await get_tree().process_frame
	p = g.player; var E = g.enemies; for s in [E, E.zombies, E.raiders, E.director]: s.set_physics_process(false)
	g.segreti.set_physics_process(false); E.zombies.men.clear(); var G = g.gen; var R = {}; var t0 = Time.get_ticks_msec()
	if dev.a.get("solo", "") == "roccia":      # tratti di grotta dove a occhio si passa: aria davanti e nessun gradino oltre mezzo metro
		var rg = RandomNumberGenerator.new(); rg.seed = 7; var ways = Array(G.links); R["roccia"] = [0, 0]
		while Time.get_ticks_msec() - t0 < 45000 and R.roccia[1] < 60:
			var L = ways[rg.randi() % ways.size()].pts; var k0 = rg.randi() % (L.size() - 1); var s = [L[k0], L[k0 + 1]]
			var c = (s[0] as Vector3).lerp(s[1], rg.randf()) + Vector3(rg.randf_range(-4, 4), 0, rg.randf_range(-4, 4)); if G.sdf(c) > -0.6: continue
			var a = E.raiders.ground(G.drop(c, 6.0) + Vector3.UP * 0.1); if a == Vector3.INF: continue
			var d = Vector3.FORWARD.rotated(Vector3.UP, rg.randf() * TAU); var q = a; var fine = true; var big = 0.0
			for k in 20:
				var y = G._down(q + d * 0.25 + Vector3.UP * 1.0, 1.6); if y < 0.0: fine = false; break
				var n = q + d * 0.25 + Vector3.UP * (1.0 - y); big = maxf(big, n.y - q.y); if absf(n.y - q.y) > 0.48 or G.sdf(n + Vector3.UP * 1.2) > -0.5: fine = false; break
				q = n
			if not fine or big < 0.2: continue
			g.world.focus = a; p.frozen = true; p.global_position = a + Vector3.UP; var t = 0
			while not g.world.area_loaded(a) and t < 600: await get_tree().process_frame; t += 1
			R.roccia[1] += 1; R.roccia[0] += int(await go(a + Vector3.UP * 0.15, q, 5.0))
	else: for i in G.homes.size():
		if Time.get_ticks_msec() - t0 > int(dev.a.get("tempo", "42")) * 1000: break
		if dev.a.get("solo", "") == "facciate" and not G.homes[i].has("style") or dev.a.get("solo", "") == "case" and G.homes[i].has("style"): continue
		var h = G.homes[i]; var B = h.inv.inverse(); var way = []      # [genere, da, a]
		if h.has("style"):
			if h.style == "monolite" or R.get(h.style, [0, 0])[1] >= 14: continue
			var x = 0.0; if h.style == "telaio": x = lerpf(-h.w * 0.5 + 0.14, h.w * 0.5 - 0.14, 0.5 / (2 if h.w < 3.6 else 3))
			var y = {"foro": 0.25, "telaio": 0.22, "tempio": 0.48}[h.style]; var z = {"foro": -0.6, "telaio": -0.3, "tempio": -0.95}[h.style]
			for sx in ([0.0, 0.9] if h.style == "tempio" else [0.0]): way.append([h.style, Vector3(x + sx, 0, 1.7), Vector3(x, y, z)])
		else:
			var k = "villaggio" if h.has("borgo") else "casa"; if R.get(k, [0, 0])[1] >= 36 or h.has("borgo") and not h.has("ingressi"): continue
			for D in h.doors:
				var l = D[2] * Homes.RUN; var side = Vector3(D[1].z, 0, -D[1].x)
				for off in [0.0, 0.75, -0.75]: way.append([k, D[0] + D[1] * (l + 0.5) + side * off * D[3] * 0.5, D[0] - D[1] * 0.75])
				for off in [1.0, -1.0]:      # di sbieco dal piede e di fianco agli ultimi scalini: prima l'asse della scala, poi su
					for zz in [0.5, -0.45]: way.append([k + (" sbieco" if zz > 0 else " fianco"), D[0] + D[1] * (l - 0.62 + zz) + side * off * (D[3] * 0.5 + 0.75), D[0] - D[1] * 0.75, D[0] + D[1] * maxf(l - 1.0, 0.1)])
		for q in way:
			var a = h.pos + B * q[1]; var to = h.pos + B * q[2]; g.world.focus = a; p.frozen = true; p.global_position = a + Vector3.UP; var t = 0
			while (not g.world.area_loaded(a) or g.world.homes.get(i) == null) and t < 600: await get_tree().process_frame; t += 1
			var f = E.raiders.ground(G.drop(a + Vector3.UP * (1.3 if h.has("style") else 0.6), 4.0) + Vector3.UP * 0.1); if f == Vector3.INF or absf(f.y - a.y) > 0.5 and h.has("style"): continue      # davanti c'e' roccia: non e' un accesso
			if G.normal(f + Vector3.UP * 0.1, 0.3).y < 0.64: continue      # li' non si sta nemmeno in piedi
			if q.size() > 3:      # vale solo se tra li' e la scala c'e' aria, e il terreno e' quello del piede
				var foot = h.pos + B * q[3]; var clear = G.sdf(f + Vector3.UP * 1.0) < -0.5 and f.y - foot.y > -0.75
				for e in [0.3, 0.6, 1.0]: clear = clear and G.sdf(f.lerp(foot, e) + Vector3.UP * 1.3) < -0.5
				if not clear: continue
			if not R.has(q[0]): R[q[0]] = [0, 0]
			var good = true; if q.size() > 3: good = await go(f + Vector3.UP * 0.1, h.pos + B * q[3], 2.5, false)
			if good: good = await go(p.global_position if q.size() > 3 else f + Vector3.UP * 0.1, to, 5.0); R[q[0]][1] += 1; R[q[0]][0] += int(good)
			if not good and not dev.a.has("senza"): print("    fermo ", q[0], " ", i, " da ", q[1], " partenza ", h.inv * (f - h.pos), " ora ", h.inv * (p.global_position - h.pos), " contro ", what(h), " roccia testa ", G.sdf(p.global_position + Vector3.UP * 1.6), " parete ", p.is_on_wall(), " modo ", p.mode)
	print("    ", R); for k in R: ok(k, R[k][0] == R[k][1] or k == "roccia" and R[k][0] >= R[k][1] * 0.65, R[k])      # la roccia puo' essere troppo ripida: li' si arrampica
	print("FALLITI ", fails); get_tree().quit()
