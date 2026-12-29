extends "res://tests/meccaniche.gd"
## Schermate di tane, ragni, verme (con finestra). Finiscono in user://
func hall_of(q):
	var H = g.gen.halls[0]
	for h in g.gen.halls: if h.pos.distance_to(q) < H.pos.distance_to(q): H = h
	return H
func look(at):
	var d = (at - p.cam.global_position).normalized(); p.yaw = atan2(-d.x,-d.z); p.pitch = asin(clampf(d.y,-1,1))
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.start_expedition(int(dev.a.get("seed","1001"))); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; var E = g.enemies
	g.hud._intro = 0.0; var R = E.raiders
	# sparatoria: esploratori contro mutanti, vista da lontano
	var gr = R.groups[0]
	for x in R.groups: if x.men.size() > gr.men.size(): gr = x
	var m = gr.men[0]; var back = Vector3.ZERO
	for i in 24:
		var d = Vector3(cos(i*0.26), 0.12, sin(i*0.26)); if g.gen.march(m.pos + Vector3.UP*1.5, d, 14) < 0 or g.gen.march(m.pos + Vector3.UP*1.5, d, 14) > 9: back = d; break
	var spot = m.pos + Vector3.UP*0.2 + back*8.0; await put(spot); p.frozen = true; p.global_position = spot; p._select(0); p.torch_on = true
	for i in 3:
		var n0 = [0]; var f = func(k, d): if k == "shot": n0[0] = 1
		Net.effect.connect(f); var t = 0
		while n0[0] == 0 and t < 300: p.hp = 100; look(m.pos + Vector3.UP*1.2); await get_tree().process_frame; t += 1
		Net.effect.disconnect(f); p.hurt_fx = 0; p.shake = 0; await dev.shot("nem_spari%d" % i); await w(0.4)
	# rocce e crateri
	for i in 3:
		var hs = g.gen.hides.filter(func(x): return x.r > 1.8); var x = hs[i * hs.size() / 3]; var H0 = g.gen.halls[x.hall] if x.hall < g.gen.halls.size() else hall_of(x.pos)
		var d = (H0.pos - x.pos).normalized(); await put(x.pos + d*7.0); p.frozen = true; p.global_position = x.pos + d*7.0; p._select(1); look(x.pos)
		var l0 = OmniLight3D.new(); l0.omni_range = 30; l0.light_energy = 3; l0.position = p.global_position + Vector3.UP*4; g.add_child(l0); await w(0.6); await dev.shot("nem_rocce%d" % i); l0.queue_free()
	var N = E.nests[0]
	for n in E.nests: if n.sp.size() > N.sp.size(): N = n
	await put(N.pos + N.n*3.5); p.frozen = true; E.set_physics_process(false); p.global_position = N.pos + N.n*3.5 - Vector3.UP*1.6; p.torch_on = true
	while N.sp.size() < 3: E._spawn(N)
	for i in N.sp.size():
		var s = N.sp[i]; s.size = i % 3; s.hov = 0.32*Bal.SPIDER_SIZES[s.size].scale; s.erase("leap"); s.pos = N.pos; for k in 12: E.crawl(s, Vector3(sin(i*2.1),cos(i*2.1),sin(i*4.0)), 0.12)
	for i in 40: look(N.pos); E._broadcast(); await get_tree().process_frame
	await dev.shot("nem_tana")
	# da vicino, luce di servizio
	var l = OmniLight3D.new(); l.omni_range = 9; l.light_energy = 2.5; l.position = N.pos + N.n*2.2; g.add_child(l)
	var q = E._vis[N.sp[0].id].n
	p.global_position = N.pos + N.n*1.7 - Vector3.UP*1.6
	for i in 20: look(q.position); E._broadcast(); await get_tree().process_frame
	await dev.shot("nem_ragno")
	Net.send_effect("spider_die", [N.sp[0].id, q.position, N.n]); await w(1.5); l.queue_free()
	var Z = E.zones[0]; var H = Z.holes[0]
	await put(H[0] + H[1]*3.5); p.frozen = true; p.global_position = H[0] + H[1]*3.2 - Vector3.UP*1.6; p.torch_on = true
	await w(0.6); look(H[0]); await w(0.4); await dev.shot("nem_buchi")
	Net.send_effect("worm", [H[0], H[1], 0, 0]); await w(1.2); await dev.shot("nem_avviso"); await w(Bal.WORM_WARN - 1.2 + 0.5); p.hurt_fx = 0; p.shake = 0; look(H[0]+H[1]); await w(0.3); await dev.shot("nem_verme")
	get_tree().quit()
