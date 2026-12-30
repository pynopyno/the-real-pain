extends "res://tests/meccaniche.gd"
## Piu' giocatori e piu' livelli, piu' mostri. Stesse caverne, gruppi diversi: giocatori finti solo per il conto.
func born(n, lv, s):
	for i in range(1, 8): Net.players.erase(900 + i)
	Net.players[1].pack = {"lv": lv}
	for i in range(1, n): Net.players[900 + i] = {"name": "Finto", "color": Color.WHITE, "body": 0, "status": "lobby", "ready": false, "loot": 0, "depth": 0.0, "pack": {"lv": lv}}
	Net.start_expedition(s, 0.4); g = main.game
	while g.loading(): await get_tree().process_frame
	var E = g.enemies; return [E.sims.size(), E.zombies.men.size(), E.raiders.men.size(), Net.swarm]
func _ready():
	await get_tree().process_frame; var F = Net.foes_for
	ok("da solo all'inizio: come prima", F.call(1.0, [0]) == 1.0 and F.call(1.0, [5]) == 1.0 and F.call(1.0, [6]) == 1.0); ok("facile e difficile valgono ancora", F.call(0.7, [5]) == 0.7 and F.call(1.3, [5]) == 1.3)
	ok("in due 140%, in quattro 220%", is_equal_approx(F.call(1.0, [5, 5]), 1.4) and is_equal_approx(F.call(1.0, [5, 5, 5, 5]), 2.2)); ok("coi livelli cresce", is_equal_approx(F.call(1.0, [Bal.FOES_FROM + 20]), 1.5) and F.call(1.0, [26, 6]) > F.call(1.0, [6, 6])); ok("ma c'e' un tetto", F.call(1.3, [90, 90, 90, 90, 90, 90, 90, 90]) == Bal.FOES_MAX)
	main._do_host(); await w(0.2); var R = []
	for t in [[1, 5], [2, 5], [4, 5], [4, 30]]:
		var a = [0, 0, 0, 0.0]
		for s in [1001, 1003]: var b = await born(t[0], t[1], s); for i in 3: a[i] += b[i]; a[3] = b[3]
		R.append(a); print("  %d giocatori di livello %d: ragni %d, zombie %d, esploratori %d, moltiplicatore %.2f" % [t[0], t[1], a[0], a[1], a[2], a[3]])
	var tot = R.map(func(a): return a[0] + a[1] + a[2]); ok("piu' giocatori, piu' mostri", tot[1] > tot[0] * 1.15 and tot[2] > tot[1] * 1.2, tot); ok("piu' livelli, piu' mostri", tot[3] > tot[2] * 1.15, tot)
	# un mucchio di ragni attorno: nel pacchetto ci stanno i piu' vicini
	var E = g.enemies; var c = g.player.global_position; var ns = E.nests.duplicate(); var N = ns[0]; N.pos = c; var proto = N.sp[0]; N.sp = []
	for i in 80: var x = proto.duplicate(); x.id = 5000 + i; x.pos = c + Vector3(50.0 - i * 0.6, 0, 0); N.sp.append(x)
	var pk = E._packet(c); var ids = []; for i in range(0, pk.size(), 8): ids.append(int(pk[i]))
	ok("il pacchetto non trabocca", pk.size() <= 38 * 8, pk.size() / 8); ok("dentro i piu' vicini, fuori i lontani", 5079 in ids and 5070 in ids and not 5000 in ids and not 5010 in ids)
	Net.players[902].status = "dead"; ok("chi e' morto non conta", is_equal_approx(Net.count_foes(), F.call(1.0, [30, 30, 30]))); print("FALLITI ", fails); get_tree().quit()
