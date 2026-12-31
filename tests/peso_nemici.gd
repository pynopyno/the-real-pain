extends "res://tests/insenature.gd"
## Quanto costa al processore il branco intero (ms per passo di fisica) dove ci sono piu' esploratori svegli, e se i pacchetti restano piccoli.
func _ready():
	await get_tree().process_frame; main._do_host(); Net.cloud = 3; Net.mob = 0.7; Net.start_expedition(1001, 0.35); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p._safe = 1e6; p.bot = {"x": 1}; var R = g.enemies.raiders; var best = null; var bn = -1
	for a in R.groups: var n = R.groups.filter(func(b): return b.men[0].pos.distance_to(a.men[0].pos) < 80.0).size(); if n > bn: bn = n; best = a
	p.global_position = best.men[0].pos + Vector3.UP * 0.4; await w(1.0); var t = Time.get_ticks_usec(); var worst = 0; var sum = 0; var n = 0
	while n < 900:
		var a = Time.get_ticks_usec(); R._physics_process(0.1); var d = Time.get_ticks_usec() - a; worst = maxi(worst, d); sum += d; n += 1
		if n % 10 == 0: await get_tree().physics_frame
	print("    gruppi vicini ", bn, ", svegli ", R.groups.filter(func(x): return x.awake).size(), ", passo medio ", sum / n / 1000.0, " ms, peggiore ", worst / 1000.0, " ms, pacchetto ", R.packet(p.chest()).size())
	ok("leggero", sum / n < 6000, sum / n); print("FALLITI: ", fails); get_tree().quit()
