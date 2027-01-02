extends "res://tests/passaggio.gd"
## Due processi (--ruolo=host | ospite), senza --fixed-fps: si scende solo insieme, si arriva insieme, e chi muore nel passaggio si rialza di sotto.
func _ready():
	dev.a.async = "1"; var H = dev.a.get("ruolo", "host") == "host"; await get_tree().process_frame; var n = "H " if H else "C "; var ui_seen = [false]
	if H:
		main._do_host(); Net.cloud = 3; while Net.players.size() < 2: await get_tree().process_frame
		Net.start_expedition(1000, 0.2)
	else: await get_tree().create_timer(1.0).timeout; main._do_join("127.0.0.1")
	while main.game == null or main.game.loading(): await get_tree().process_frame
	g = main.game; p = g.player; p.bot = {"x": 1}; calm(); var o = 0
	while Net.states.size() < 2: await get_tree().process_frame
	o = Net.players.keys().filter(func(i): return i != Net.me())[0]
	for l in [2, 3]:
		ok(n + "caverna sotto pronta per tutti", await until(func(): return Net.players.values().all(func(q): return int(q.get("map", 0)) == l), 40.0))
		var giu = g.gen.gates.filter(func(x): return not x.up); var G = giu[l % 2]; var side = G.b.x * (1.5 if H else -1.5)
		if H: await put(G.o + side + Vector3.UP * 0.3); ok("H uno solo non basta", Net.level == l - 1 and await until(func(): return Net.players[1].ready, 3.0)); await w(1.5); ok("H ancora qui", Net.level == l - 1); Net.send_effect("vieni", [])
		else:
			var go = [false]; Net.effect.connect(func(k, _d): if k == "vieni": go[0] = true)
			await until(func(): return go[0], 30.0)
			if l == 2:
				var altro = giu[(l + 1) % 2]; p.frozen = true; p.global_position = altro.o + Vector3.UP * 0.1; await w(0.2); p.frozen = false
				ok("C pronto, ma in un altro rifugio", await until(func(): return Net.players[Net.me()].ready and Net.players[Net.me()].via == altro.n, 4.0)); await w(2.5); ok("C non si scende divisi", Net.level == 1)
				p.frozen = true; p.global_position = G.o + side + Vector3.UP * 0.1; await w(0.2); p.frozen = false
			else: p.frozen = true; p.global_position = G.o + side + Vector3.UP * 0.1; await get_tree().physics_frame; p.damage(999, "prova"); ok("C morto nel passaggio", not p.alive)
		var t = Time.get_ticks_msec(); var old = g; ok(n + "si scende", await until(func(): return Net.level == l and main.game != null and main.game != old, 18.0), Time.get_ticks_msec() - t); ok(n + "senza schermate", main.ui == null)
		g = main.game; await until(func(): return not g.loading()); calm(); p = g.player; var B = g.gen.gate(true)
		if l == 2:
			p.bot = {"x": 1}; var q = B.xf.affine_inverse() * p.global_position; ok(n + "ognuno al suo posto", absf(q.x - (1.5 if H else -1.5)) < 0.4, q)
			await w(1.0); ok(n + "si vede il compagno accanto", Net.states.has(o) and absf((B.xf.affine_inverse() * Net.states[o][0]).x + q.x) < 0.5); ok(n + "nessuno e' gia' pronto", Net.players.values().all(func(x): return not x.ready))
			ok(n + "stessa caverna", Net.seed_v == Bal.below(1000) and Net.deep > 100.0, [Net.seed_v, Net.deep, g.gen.exit_pos])
		elif H:
			var b = Net.body_of(o); ok("H il corpo e' sceso con noi", b != 0 and Passaggio.inside(B, Net.objs[b].data.pos + Vector3.UP * 0.2)); p.bot = {"x": 1}
			if b != 0: p.global_position = Net.objs[b].data.pos + Vector3.UP * 0.2; await w(0.5); Net.revive(b); ok("H rialzato di sotto", await until(func(): return Net.players[o].status == "cave", 4.0))
		else: ok("C rialzato di sotto", await until(func(): return g.player != null and g.player.alive, 12.0)); ok("C nella stanza", g.player != null and Passaggio.inside(B, g.player.global_position, -0.3))
	print(n, "FALLITI ", fails); await w(4); get_tree().quit()
