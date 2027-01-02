extends "res://tests/meccaniche.gd"
## Da una caverna a quella sotto, a piedi e senza schermate (lanciare con --async=1, senza --fixed-fps).
## Ogni volta da un rifugio diverso, mai da quello della via piu' breve. --livelli=3 --taglia=0.2. Con --foto=1 e una finestra: pa_*.
var shot := 0
func until(f, s = 20.0):
	while s > 0 and not f.call(): await get_tree().physics_frame; s -= 1.0/60
	return f.call()
func calm():
	var E = g.enemies; E.director.set_physics_process(false); E.nests.clear(); E.sims.clear(); E.zones.clear(); E.zombies.men.clear(); E.raiders.groups.clear()
func snap(n):
	if not dev.a.has("foto"): return
	for i in 4: await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("user://pa_%02d_%s.png" % [shot, n]); shot += 1
## Cammina fino a li' tenendo solo avanti.
func walk(to, s = 14.0):
	p.bot = {"fwd": true}
	while s > 0 and Vector2(p.global_position.x - to.x, p.global_position.z - to.z).length() > 0.5:
		var d = to - p.global_position; p.yaw = atan2(-d.x, -d.z); p.pitch = 0.0; await get_tree().physics_frame; s -= 1.0/60
	p.bot = {"x": 1}; await w(0.3)
	return s > 0
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.cloud = 3; Net.depth_scale = 1; Net.start_expedition(int(dev.a.get("seed", "1000")), float(dev.a.get("taglia", "0.2")))
	while main.game == null or main.game.loading(): await get_tree().process_frame
	g = main.game; p = g.player; ok("nessuna stanza in cima alla prima", g._ups.is_empty()); calm()
	p.add_item("club", 1); p.add_item("rope", 2)
	for l in range(2, int(dev.a.get("livelli", "3")) + 1):
		var giu = g.gen.gates.filter(func(x): return not x.up); var G = giu[(l * 7 + 1) % giu.size()]; ok("piu' rifugi, a quote diverse", giu.size() >= 2 and absf(giu[0].o.y - giu[1].o.y) > 2.0, giu.size()); var o = G.o; var up = G.b.z
		await until(func(): return int(Net.players[1].map) == l, 60.0); Net.players[1].map = 0      # si trattiene la discesa finche' le prove qui non sono finite
		await put(G.door + up * (G.run - 1.0) + Vector3.UP * 0.8); await walk(G.door + up * (G.run - 1.5)); var look = o - p.global_position; p.yaw = atan2(-look.x, -look.z); await snap("andito")
		ok("fuori non e' pronto", not Net.players[1].ready)
		ok("si entra a piedi", await walk(o + up * 1.0), G.xf.affine_inverse() * p.global_position); ok("dentro e' pronto, per questo rifugio", Net.players[1].ready and Net.players[1].via == G.n)
		p.yaw = G.yaw + PI + 0.5; await snap("dentro"); p.yaw = G.yaw; await snap("porta_sopra")
		ok("si esce e non lo e' piu'", await walk(G.door + up) and not Net.players[1].ready); await walk(o + up * 1.0)
		p.yaw = G.yaw + 0.4; p.pitch = -0.1; p.hp = 71.0; p.stamina = 66.0; var bag = p.bag.data(); var deep = g.gen.exit_pos.y
		Net.place("drop", {"pos": o + up * 2.0 + Vector3.UP * 0.05, "items": {"rope": 1}}); Net.place("drop", {"pos": G.door + up * 2.0, "items": {"rope": 1}})
		var was = []; await w(0.3); Net.tell_map(l); var old = g; var t0 = Time.get_ticks_msec(); var hitch = 0; var tk = t0
		while Net.level < l and Net.running: p.yaw = G.yaw + 0.4; p.pitch = -0.1; was = [G.xf.affine_inverse() * p.global_position, p.yaw - G.yaw, g.depth_now(), p.hp, p.stamina]; await get_tree().process_frame; hitch = maxi(hitch, Time.get_ticks_msec() - tk); tk = Time.get_ticks_msec()
		var t1 = Time.get_ticks_msec(); var worst = 0; var tl = t1; g = main.game; ok("subito nella nuova, senza schermate", g != null and g != old and main.ui == null and g.player != null)
		p = g.player; p.bot = {"x": 1}; calm(); await snap("appena_sotto"); var B = g.gen.gate(true); ok("si arriva dall'entrata giusta", Net.via == G.n and B.n == G.n and g.gen.tops.size() == giu.size(), [Net.via, B.get("n"), G.n]); ok("le due caverne combaciano", Vector2(B.o.x - G.o.x, B.o.z - G.o.z).length() < 70.0, Vector2(B.o.x - G.o.x, B.o.z - G.o.z).length())
		var here = B.xf.affine_inverse() * p.global_position
		ok("stesso punto", here.distance_to(was[0]) < 0.25, [here, was[0]]); ok("stesso sguardo", absf(angle_difference(p.yaw - B.yaw, was[1])) < 0.02)
		ok("stessa profondita'", absi(g.depth_now() - was[2]) <= 1, [g.depth_now(), was[2], Net.deep]); ok("vita e fiato", absf(p.hp - was[3]) < 1.5 and absf(p.stamina - was[4]) < 6.0, [p.hp, p.stamina, was[4]]); ok("zaino", p.bag.data() == bag)
		ok("la corda a terra e' scesa, quella fuori no", Net.objs.values().filter(func(x): return x.kind == "drop").size() == 1)
		for id in Net.objs: ok("posata dentro", Passaggio.inside(B, Net.objs[id].data.pos + Vector3.UP * 0.2), B.xf.affine_inverse() * Net.objs[id].data.pos)
		p.velocity = Vector3.ZERO
		while g.loading(): await get_tree().process_frame; var n = Time.get_ticks_msec(); worst = maxi(worst, n - tl); tl = n
		print("  attesa (scatto del cambio %d ms)" % hitch, " attesa della caverna sotto %.1f s, porta aperta dopo %.2f s, fotogramma piu' lungo %d ms, scavo %s" % [(t1 - t0) / 1000.0, (tl - t1) / 1000.0, worst, Net.size])
		await w(2.0); ok("in piedi nella stanza", p.is_on_floor() and absf(p.global_position.y - B.o.y) < 0.15, p.global_position.y - B.o.y); ok("porta di sotto aperta, di sopra chiusa", g._ups[G.n].is_open(1) and not g._ups[G.n].is_open(0))
		p.yaw = B.yaw; await snap("porta_sotto"); ok("si esce a piedi", await walk(B.o - B.b.z * (4.5 + 1.2 + 1.5))); await snap("andito_sotto"); ok("fino al bivacco", await walk(g.gen.start_pos)); await snap("bivacco")
		ok("un mercante e un fuoco a ogni entrata", g._hearths.size() == g.gen.tops.size() and range(g.gen.tops.size()).all(func(k): return g.bottega.spots.any(func(s): return s.pos.distance_to(g.gen.tops[k]) < 22.0)), g.bottega.spots.size())
	print("FALLITI ", fails); get_tree().quit()
