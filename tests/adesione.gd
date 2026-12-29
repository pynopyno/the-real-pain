extends "res://tests/meccaniche.gd"
## Diagnosi: ragni che partono o finiscono staccati dalla roccia, e costo della simulazione.
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.start_expedition(int(dev.a.get("seed","1000"))); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; var G = g.gen; var E = g.enemies; E.set_physics_process(false)
	var b0 = 0; var b1 = 0; var mv = 0; var n = 0
	for id in E.sims:
		n += 1; var s = E.sims[id].duplicate(); var a = s.pos; var d0 = G.sdf(a); var len = 0.0
		for i in 200:
			var q = s.pos; E.crawl(s, Vector3(sin(id), cos(id*2.0), sin(id*3.0)).normalized() if i < 100 else Vector3.DOWN, 0.23); len += q.distance_to(s.pos)
		var d1 = G.sdf(s.pos)
		if absf(d0+0.32) > 0.5: b0 += 1
		if absf(d1+0.32) > 0.5: b1 += 1
		if len < 5: mv += 1
		if (absf(d1+0.32) > 0.5) and b1 < 5: print("  %d: partenza %.2f, fine %.2f, percorsi %.1f m, distanza vera sotto %.2f" % [id, d0, d1, len, G.march(s.pos, -s.up, 5)])
	print("  ragni %d: partono staccati %d, finiscono staccati %d, quasi fermi %d" % [n, b0, b1, mv])
	var tg = E._targets(); var worst = 0; var t0 = Time.get_ticks_usec()
	for i in 200:
		var t1 = Time.get_ticks_usec()
		for s in E.sims.values().slice(0, 24): E._think(s, 0.05, tg)
		worst = max(worst, Time.get_ticks_usec()-t1)
	print("  costo medio %.2f ms, peggiore %.2f" % [(Time.get_ticks_usec()-t0)/200000.0, worst/1000.0])
	get_tree().quit()
