extends "res://tests/meccaniche.gd"
## Gli esploratori che scappano imboccano una galleria e si allontanano davvero.
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.start_expedition(int(dev.a.get("seed","1000")), 0.5); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; var G = g.gen; var E = g.enemies; var R = E.raiders; E.nests.clear(); E.sims.clear(); E.director.set_physics_process(false); await w(0.5)
	var n = 0; var tun = 0; var away = 0; var gr = R.groups.duplicate(); R.groups.clear(); R.men.clear()
	for gg in gr.slice(0, 8):
		R.groups.append(gg); for m in gg.men: R.men[m.id] = m
		var m = gg.men[0]; gg.awake = true; gg.mood = R.RUN; var a0 = m.pos
		var at = G.drop(m.pos + Vector3(7, 2, 0)); await put(at + Vector3.UP * 0.2); p.set_physics_process(false); p.hp = 1e6
		var d0 = m.pos.distance_to(p.global_position); var routed = false; var fought = false
		for k in 60 * 14:
			await get_tree().physics_frame
			routed = routed or not m.get("route", PackedVector3Array()).is_empty(); fought = fought or gg.mood != R.RUN
		var d1 = m.pos.distance_to(p.global_position); n += 1; tun += int(routed); away += int(d1 > d0 + 12 or fought)
		print("  gruppo da %d: distanza %.0f -> %.0f m, imbocca una galleria %s, si volta %s, umore %s" % [gg.men.size(), d0, d1, routed, fought, gg.mood])
		R.groups.clear(); R.men.clear(); p.set_physics_process(true)
	print("  gruppi %d, in galleria %d, lontani o in lotta %d" % [n, tun, away]); print("FALLITI ", int(away < n * 0.7)); get_tree().quit()
