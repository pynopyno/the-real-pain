extends "res://tests/meccaniche.gd"
## Progressione dei livelli. Un processo solo, oppure host e ospite con --ruolo=host / --ruolo=ospite (senza --fixed-fps).
## Scende di botola in botola; con --sandbox=0.5 controlla che la lunghezza resti fissa.
func _ready():
	await get_tree().process_frame
	var role = dev.a.get("ruolo", ""); var fixed = float(dev.a.get("sandbox", "0")); var N = int(dev.a.get("livelli", "4"))
	if role == "ospite": main._do_join("127.0.0.1")
	else:
		main._do_host(); while role == "host" and Net.players.size() < 2: await get_tree().process_frame
		Net.start_expedition(1001, fixed)
	var last = 0.0; var fuel = -1.0
	for l in range(1, N + 1):
		while Net.level < l or main.game == null or main.game == g or main.game.loading() or main.game.player == null: await get_tree().process_frame
		g = main.game; p = g.player; var G = g.gen; await get_tree().process_frame
		print("%s livello %d: lunghezza %.2f, %d m, via sicura %d m, %d hall, larghezza %d, nube %.0f min (ferma %.1f), batteria %.0f s, pericolo in fondo %.2f, tane %d, casse %d, ristori %d" % [role, l, Net.size, G.depth, G.length_of(G.path), G.halls.size(), G.halls.reduce(func(m, h): return maxf(m, h.pos.x), -1e9) - G.halls.reduce(func(m, h): return minf(m, h.pos.x), 1e9), Bal.level_seconds(Net.size)/60, Bal.grace_seconds(Net.size)/60, p.torch_max, G.danger(-G.depth), g.enemies.nests.size(), G.caches.size(), G.rests.size()])
		if fixed > 0: ok("resta fissa", Net.sandbox and Net.size == fixed)
		else: ok("sempre un chilometro", not Net.sandbox and Net.size == Bal.size_of_level(l) and (last == 0.0 or is_equal_approx(G.depth, last)), G.depth)
		last = G.depth; var a = 0.0
		Net._elapsed = Bal.level_seconds(Net.size, Net.cloud); ok("alla fine la nube copre la botola", g.toxic_y() < Array(G.fins).map(func(f): return f.y).min()); Net._elapsed = 0.0; ok("all'inizio e' fuori", g.toxic_y() > 10)
		await w(0.5)
		if l < N: Net.set_ready(true)
	await w(1.0); print(role, " FALLITI ", fails); get_tree().quit()
