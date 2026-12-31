extends "res://tests/insenature.gd"
## Nessun mostro dentro l'altro: quattro della stessa specie nati nello stesso punto si scostano, inseguono e mordono senza compenetrarsi.
## Con --foto=si (e una finestra) fotografa tre Roach, Monster di fronte e Lizard: am_*.png
func pic(n):
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("user://am_%s.png" % n)
func _ready():
	await get_tree().process_frame
	var foto: bool = dev.a.has("foto")
	main._do_host(); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1000")), 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p._safe = 1e6; p.bot = {"x": 1}; var E = g.enemies; var G = g.gen; var F = E.Fauna
	for x in [E.raiders, E.zombies, E.director]: x.set_physics_process(false)
	for c in E.get_children(): if c is Bosses: c.set_physics_process(false)
	E.nests.clear(); E.sims.clear(); E.zones.clear(); E.critters.all.clear()
	var H = G.halls[2]; for h in G.halls.slice(1, -1): if h.r > H.r and not h.lake: H = h
	await put(G.drop(H.pos) + Vector3.UP * 0.3); var o: Vector3 = p.global_position
	var f = Vector3.FORWARD; var far = 0.0
	for i in 24:
		var d = Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 24); var t = G.march(o + Vector3.UP * 1.5, d, 14.0); t = 14.0 if t < 0.0 else t
		if t > far and G.drop(o + d * t * 0.7 + Vector3.UP * 1.5).distance_to(o + d * t * 0.7) < 1.2: far = t; f = d
	p.yaw = atan2(-f.x, -f.z); p.torch_on = true; p.torch_fuel = 999.0; far *= 0.7
	for k in [4, 3, 8]:
		var at: Vector3 = F.new().floor_at(G, o + f * far + Vector3.UP * 2.0, F.HEIGHT[k], 8.0) if k != 4 else G.drop(o + f * far + Vector3.UP) + Vector3.UP * 1.7
		if at == Vector3.INF: ok("posto per " + F.NAMES[k], false); continue
		var nest = {"pos": at, "n": Vector3.UP, "sp": [], "max": 4, "grow": 0.0, "mad": 0.0, "f": 0.5, "hall": -1, "alert": 0.0, "tiny": true}
		for i in 4:
			E._spawn(nest); var s = nest.sp[i]; s.species = k; s.skill = ""; s.pos = at; s.origin = at; s.hov = F.HEIGHT[k]; s.up = Vector3.UP; s.hp = 999.0; s.merge({"evade": 0.0, "dodge": Vector3.ZERO, "tracked": 0.0, "tracker": 0, "victim": 0, "grab": 0.0, "memory": 0.0, "armor": 0.0}, true)
		E.nests.append(nest); p.hp = 100.0
		var worst := 9.0; var seen := 9.0; var bad := 0; var n := 0; var need: float = F.ROOM[k] * 2.0; var bites := [0]; var hear = func(e, _d): if e == "spider_bite" or e == "friend_hold": bites[0] += 1
		Net.effect.connect(hear); var shake := 0.0; var last := {}
		for t in 60 * 12:
			await get_tree().physics_frame
			if t < 90: continue      # il tempo di separarsi
			n += 1; var m := 9.0
			for i in 4: for j in i: m = minf(m, nest.sp[i].pos.distance_to(nest.sp[j].pos))
			worst = minf(worst, m); if m < need * 0.75: bad += 1
			if foto and k == 4 and t in [150, 260]: await pic("roach%d" % t)
		Net.effect.disconnect(hear)
		ok(F.NAMES[k] + " non si compenetrano", bad < n / 50, "minimo %.2f m su %.2f, stretti %d/%d" % [worst, need, bad, n])
		if k != 8: ok(F.NAMES[k] + " attaccano lo stesso", bites[0] > 0, bites[0])      # Monster e' cieco: chi sta fermo non lo sente
		for s in nest.sp: E.fauna.release(s)
		E.nests.clear(); E.sims.clear(); await w(1.3)
	if foto:
		E.set_physics_process(false); p.hug_time = 0.0
		for k in [8, 5]:
			var at = G.drop(o + f * 3.0 + Vector3.UP * 1.5) + Vector3.UP * F.HEIGHT[k]; var a = PackedFloat32Array([900 + k, at.x, at.y, at.z, 0, 1, 0, 100 + 1000 * k])
			for i in 50: E._on_foes(a); if E._vis.has(900 + k): E._vis[900 + k].fw = -f; await get_tree().physics_frame
			await pic(str(k)); E._vis[900 + k].n.queue_free(); E._vis.erase(900 + k)
	print("FALLITI: ", fails); get_tree().quit()
