extends "res://tests/rete_zaino.gd"
## Due processi: due esploratori sulla stessa corda ne vedono una sola, e chi era sul cordino passa alla corda. --foto=1 sull'host.
func lines(): return g._lines.values().filter(func(n): return n.visible).size()
func _ready():
	var H = dev.a.get("ruolo","host") == "host"
	if H:
		var a = {"piv": PackedVector3Array([Vector3.ZERO, Vector3(0, -2, 0)]), "c": Vector3(0.3, -5, 0), "slack": 0.0, "at": 5.0}; var b = {"piv": PackedVector3Array([Vector3.ZERO, Vector3(0, -2, 0), Vector3(1, -8, 0)]), "c": Vector3(1, -12, 0), "slack": 0.0, "at": 12.1}
		var L = Game.rope_line([b, a]); var up = 0; for i in range(1, L.size()): up += int(L[i].y > L[i - 1].y + 0.1)
		ok("H il filo passa per tutti e due senza tornare su", L.has(a.c) and L.has(b.c) and up == 0 and L.count(Vector3.ZERO) == 1, L.size())
		await get_tree().process_frame; main.hero = Hero.new({}); main._do_host(); Net.start_expedition(1001, 0.2); g = main.game
		while g.loading(): await get_tree().process_frame
		p = g.player; quiet(); while Net.players.size() < 2: await get_tree().process_frame
		p._safe = 1e6; var c = g.gen.halls[1].pos; var n = Vector3(1, 0, 0); var t = g.gen.march(c, -n, 60.0); var q = c - n * (t - 0.05) + Vector3.UP * 1.0
		Net.place("piton", {"pos": q, "n": g.gen.normal(q), "q": 1.0}); await w(0.4); var pid = Net.objs.keys().filter(func(i): return Net.objs[i].kind == "piton")[0]; var nn = Net.objs[pid].data.n
		p.bot = {"x": 1}; p.global_position = q + nn * 0.9 - Vector3.UP * 2.2; p.velocity = Vector3.ZERO; p.clip_cord(pid); await w(0.3); ok("H sul cordino", p.tie.get("kind", "") == "cord", p.tie)
		Net.place("rope", {"piton": pid}); await w(0.4); ok("H legata la corda, il cordino diventa corda", p.tie.get("kind", "") == "rope" and p.tie.id == Net.rope_on(pid), p.tie)
		await until(func(): return Net.states.size() > 1, 60); var o = Net.states.keys().filter(func(i): return i != 1)[0]; ok("H l'ospite e' sulla stessa", await until(func(): return Net.states[o][7] == p.tie.get("id", -1), 40)); await w(1.0)
		ok("H una corda sola", lines() == 1 and not g._nodes[p.tie.id].visible, [lines(), p.tie]); ok("H mentre ci si sale", Net.states[o][7] == p.tie.id and p.hang())
		if dev.a.has("foto"):
			var K = Camera3D.new(); g.add_child(K); var S = p.global_position + nn * 4.5 + nn.cross(Vector3.UP) * 1.5; K.look_at_from_position(S, p.global_position - Vector3.UP * 1.2); K.make_current(); var l = OmniLight3D.new(); l.omni_range = 14; l.light_energy = 2.0; g.add_child(l); l.position = S; g.hud.visible = false
			await w(0.3); await dev.shot("corda_due")
		await w(3); ok("H ancora una", lines() == 1, lines()); print("H FALLITI ", fails); await w(3); get_tree().quit(); return
	await get_tree().create_timer(1.0).timeout; main.hero = Hero.new({}); main._do_join("127.0.0.1")
	while main.game == null: await get_tree().process_frame
	g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p._safe = 1e6; p.bot = {"x": 1}; ok("C vede la corda", await until(func(): return not g.rope_paths.is_empty(), 60)); var id = g.rope_paths.keys()[0]; var at = g.rope_paths[id]
	var k = 0; while k < at.size() - 1 and at[k].y > at[0].y - 5.0: k += 1
	p.global_position = at[k] + Net.objs[Net.objs[id].data.piton].data.n * 0.7 - Vector3.UP * 1.0; p.velocity = Vector3.ZERO; await get_tree().physics_frame; p.velocity = Vector3.ZERO; p.grab_rope(id, 5.0); await w(2.0)
	ok("C una corda sola", lines() == 1 and p.tie.get("id", 0) == id and not g._nodes[id].visible, [lines(), p.tie]); p.pitch = 0.6; p.bot = {"x": 1, "fwd": true}; await w(1.0); ok("C anche salendo", lines() == 1, lines()); p.bot = {"x": 1}
	print("C FALLITI ", fails); await w(4); get_tree().quit()
