extends "res://tests/passaggio.gd"
## 0.63: rive, rottami e arredi di Codex. In finestra (--foto=1) anche le foto r_*; --senza=1 per il confronto. Misura lo scorrere veloce lungo la discesa.
func corsa(nome):
	var v = g.gen.path; var tempi = []; p.frozen = true; p.global_position = v[0] + Vector3.UP; await w(4.0); var t = Time.get_ticks_usec(); var d = 0.0; var i = 1; var q = v[0]
	while i < v.size() and tempi.size() < 20000 and d < 20.0:
		await get_tree().process_frame; var x = Time.get_ticks_usec(); var dt = (x - t) / 1e6; t = x; tempi.append(dt * 1000); d += dt; var resta = 14.0 * dt      # 14 m/s: una caduta lungo la corda
		while i < v.size() and resta > 0.0:
			var k = minf(resta, q.distance_to(v[i])); q = q.move_toward(v[i], k); resta -= k
			if q.distance_to(v[i]) < 0.01: i += 1
		p.global_position = q + Vector3.UP; if i < v.size(): var z = v[i] - q; p.yaw = lerp_angle(p.yaw, atan2(-z.x, -z.z), dt * 3)
	tempi.sort(); var n = tempi.size(); print("  %s: %d fotogrammi, mediana %.1f ms, 99%% %.1f, 99,9%% %.1f, peggiore %.1f, oltre 20 ms %d; video %d MB, disegni %d" % [nome, n, tempi[n / 2], tempi[n * 99 / 100], tempi[n * 999 / 1000], tempi[-1], tempi.filter(func(a): return a > 20).size(), Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
func _ready():
	await get_tree().process_frame; DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
	main.profile.quality = int(dev.a.get("qualita", "2")); main._do_host(); Net.start_expedition(int(dev.a.get("seed", "1000")), float(dev.a.get("taglia", "0.3")))
	while main.game == null: await get_tree().process_frame
	g = main.game; if dev.a.has("senza"): g.world.densita = 0.0
	while g.loading(): await get_tree().process_frame
	if dev.a.has("senza"): g.world.start(g.gen, g.gen.start_pos); await w(3)
	p = g.player; Net.cloud = 3; calm(); var W = g.world; await w(4)
	if not dev.a.has("senza"): ok("rive montate", W._live.size() > 0, W._live.size())
	# niente sulle vie, sulle cose e sui passaggi
	var male = 0; var visti = 0; var B = W._field
	for k in W._plans if not dev.a.has("senza") else []:
		for id in W._plans[k]:
			if id < 10: continue
			var b = W._plans[k][id]
			for j in range(0, b.size(), 16):
				var q = Vector3(k) * CaveGen.CELL + Vector3(b[j + 3], b[j + 7], b[j + 11]); visti += 1
				if B.cose.get(k, []).any(func(c): return c[0].distance_to(q) < c[1]): male += 1
				elif B.piste.get(k, []).any(func(c): var z = Geometry3D.get_closest_point_to_segment(q, c[0], c[1]); return absf(z.y - q.y) < 3.0 and Vector2(z.x - q.x, z.z - q.z).length() < 1.1): male += 1
	ok("rottami lontani da cose e vie", male == 0, [male, visti])
	if dev.a.has("foto"):
		p.torch_on = true; p.torch_fuel = 100.0
		if dev.a.has("stanze"): await stanze()
		elif dev.a.has("vicino"): await vicino()
		elif dev.a.has("corsa"): await corsa("senza" if dev.a.has("senza") else "con")
		else: await foto()
	print("FALLITI ", fails); get_tree().quit()
func guarda(nome, da, a):
	p.frozen = true; p.global_position = da - Vector3.UP * 1.4; await w(3.5); await aim(a); await w(0.5); await snap(nome)
func foto():
	var G = g.gen; var n = 0
	for k in range(2, G.path.size() - 2, maxi(3, G.path.size() / 9)):
		if n >= 6: break
		if absf(G.path[k + 1].y - G.path[k].y) > 2.0: continue
		await guarda("r_via%d" % n, G.drop(G.path[k]) + Vector3.UP * 1.6, G.path[k + 1] + Vector3.UP * 0.3); n += 1
	n = 0
	for i in G.halls.size():
		if n >= 3: break
		if not g.world._field.sale.values().any(func(x): return i in x): continue
		var H = G.halls[i]; await guarda("r_sala%d" % n, G.drop(H.pos + Vector3.UP) + Vector3.UP * 1.6, Vector3(H.pos.x + H.r, H.floor + 0.5, H.pos.z)); n += 1
	n = 0
	for i in G.homes.size():
		if n >= 3: break
		var h = G.homes[i]; if h.get("stanze", {}).is_empty(): continue
		var c = h.stanze.keys()[n % h.stanze.size()]; if h.stanze[c] == "crollo": continue
		var inv = (h.inv as Basis).inverse(); await guarda("r_casa%d" % n, h.pos + inv * (Homes.at(c) + Vector3(0.8, 1.6, 0.9)), h.pos + inv * (Homes.at(c) + Vector3(-1.5, 1.2, -1.5))); n += 1
func vicino():      # un mucchio, un pozzo, un cunicolo
	var G = g.gen; var W = g.world; var fatti = 0
	for k in G._ip.keys():
		if fatti >= 2: break
		if absf(k.y * 16.0) > 120: continue
		var r = CaveWorld.build(G, k); if r.empty: continue
		var d = W._field.scatter(G, k, r); var id = [16, 17, 18, 19, 20].filter(func(x): return d.has(x)); if id.is_empty(): continue
		var b = d[id[0]]; var q = Vector3(k) * 16.0 + Vector3(b[3], b[7], b[11]); var da = Vector3.INF
		for a in 12: var z = q + Vector3(cos(a * 0.52), 0.35, sin(a * 0.52)) * 3.2; if G.sdf(z) < -0.8 and G.march(z, (q - z).normalized(), 3.0) < 0: da = z; break
		if da == Vector3.INF: continue
		await guarda("r_mucchio%d" % fatti, G.drop(da) + Vector3.UP * 1.6, q); fatti += 1
	fatti = 0
	for k in G._ip.keys():
		if fatti >= 2: break
		if absf(k.y * 16.0) > 200: continue
		var r = CaveWorld.build(G, k); if r.empty: continue
		var z = W.Wells.scatter(G, k, r, 1.3); if z.is_empty(): continue
		var a = z.anchors[0]; await guarda("r_pozzo%d" % fatti, a.p.move_toward(a.axis, 2.6) + Vector3.UP * 0.1, a.p - Vector3.UP * 0.5); fatti += 1
	for c in G.coves:
		if c.crack or c.pts.size() < 8: continue
		await guarda("r_cunicolo", c.pts[3] + Vector3.UP * 0.45, c.pts[5] + Vector3.UP * 0.1); break
func stanze():      # una stanza per mestiere e due case isolate, con la sola torcia del petto; e quanto costa prepararle e montarle
	var G = g.gen; var I = load("res://scripts/bordi_interni_v3.gd"); var visti = {}; var conta = [0.0, 0.0, 0, 0.0, 0, -1.0]
	for i in G.homes.size():
		var h = G.homes[i]; if h.has("style") or h.get("up", {}).is_empty(): continue
		var t = Time.get_ticks_usec(); var dati = I.prepara(G, i, 1.0, 1.0); var ms = (Time.get_ticks_usec() - t) / 1000.0
		if dati.is_empty(): continue
		conta[0] += ms; conta[1] = maxf(conta[1], ms); conta[2] += 1; conta[4] += dati[1][0][Mesh.ARRAY_VERTEX].size() / 3
		var finta = Node3D.new(); t = Time.get_ticks_usec(); I.mount(finta, dati, 1.0); ms = (Time.get_ticks_usec() - t) / 1000.0; finta.free()
		if conta[5] < 0: conta[5] = ms
		else: conta[3] = maxf(conta[3], ms)
		var inv = (h.inv as Basis).inverse(); var celle = h.get("stanze", {}); var sola = celle.is_empty()
		for c in (h.up if sola else celle):
			var r = "isolata" if sola else celle[c]; if r in ["crollo", "vicolo"] or visti.get(r, 0) >= (2 if sola else 1) or visti.size() > 9: continue
			visti[r] = visti.get(r, 0) + 1
			await guarda("r_st_%s%d" % [r, visti[r]], h.pos + inv * (Homes.at(c) + Vector3(0.7, 1.6, 1.0)), h.pos + inv * (Homes.at(c) + Vector3(-0.9, 0.9, -1.5)))
			if sola: break
	print("  arredi: %d case, preparare %.1f ms in media, %.1f al massimo; montare %.2f ms la prima, poi %.2f al massimo; %d triangoli in media" % [conta[2], conta[0] / maxf(1, conta[2]), conta[1], conta[5], conta[3], conta[4] / maxi(1, conta[2])])
