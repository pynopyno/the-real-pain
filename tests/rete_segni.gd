extends "res://tests/rete_zaino.gd"
## Due processi: il segno dell'host lo trova chi entra dopo, quello dell'ospite lo vede l'host; niente trucchi sui tempi e sulla distanza.
func tags(): return Net.objs.values().filter(func(o): return o.kind == "tag")
func shown(): return g._nodes.values().filter(func(n): return n is Decal).size()
func near():
	for i in 48:
		var a = p.global_position + Vector3.UP * 1.2; var h = p.ray(a, a + Vector3(cos(i * .39), .0, sin(i * .39)) * 25.0)
		if not h.is_empty() and absf(h.normal.y) < .5: return h
	return {}
func _ready():
	var H = dev.a.get("ruolo","host") == "host"
	if H:
		await get_tree().process_frame; main.hero = Hero.new({}); main._do_host(); Net.start_expedition(1001, 0.2); g = main.game
		while g.loading(): await get_tree().process_frame
		p = g.player; quiet(); p._safe = 1e6; p.bot = {"x": 1}; var h = near(); p.global_position = h.position + h.normal * 1.0 - Vector3.UP * 1.2; p.velocity = Vector3.ZERO; await w(1.0)
		Net.place("tag", {"pos": h.position, "n": h.normal, "job": "medico"}); await w(.3); ok("H lasciato", tags().size() == 1 and shown() == 1, [tags(), Net.states.get(1, []).slice(0, 1), h.position, h.normal, Net.players[1]])
		while Net.players.size() < 2: await get_tree().process_frame
		ok("H vede quello dell'ospite", await until(func(): return tags().size() == 2, 60)); await w(.3); var t = tags()[1].data if tags().size() > 1 else {}
		ok("H razza e mestiere dell'ospite", t.get("race") == 3 and t.get("job") == "cuoco" and shown() == 2, t); await w(4); ok("H un solo segno, niente da lontano", tags().size() == 2, tags().size()); print("H FALLITI ", fails); await w(3); get_tree().quit(); return
	await get_tree().create_timer(1.0).timeout; main.hero = Hero.new(Hero.create("Prova", "cuoco", "talpa")); main._do_join("127.0.0.1")
	while main.game == null: await get_tree().process_frame
	g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p._safe = 1e6; p.bot = {"x": 1}; ok("C trova il segno fatto prima", await until(func(): return shown() == 1, 30), tags())
	var h = near(); Net.place("tag", {"pos": h.position + Vector3.UP * 30.0, "n": h.normal, "job": "cuoco"}); await w(.5); ok("C da lontano no", tags().size() == 1)
	p.global_position = h.position + h.normal * 1.0 - Vector3.UP * 1.2; p.velocity = Vector3.ZERO; await w(1.0)
	for i in 3: Net.place("tag", {"pos": h.position, "n": h.normal, "job": "cuoco"})
	await w(1.5); ok("C il suo, uno solo", tags().size() == 2 and shown() == 2, tags().size()); print("C FALLITI ", fails); await w(4); get_tree().quit()
