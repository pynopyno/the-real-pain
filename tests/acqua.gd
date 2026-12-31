extends "res://tests/meccaniche.gd"
## Laghi, fiumi con corrente e tempo di costruzione dei blocchi.
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.start_expedition(int(dev.a.get("seed","1000")), float(dev.a.get("taglia", "1"))); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; var G = g.gen; await w(0.5)
	g.enemies.director.set_physics_process(false); g.enemies.sims.clear(); g.enemies.zombies.set_physics_process(false); g.enemies.set_physics_process(false); g.enemies.raiders.set_physics_process(false)      # qui si prova l'acqua, non i nemici
	# tempo per blocco, a campione
	var ks = G._ip.keys(); ks.sort(); var tot = 0.0; var mx = 0.0; var n = 0
	for i in 80:
		var t = Time.get_ticks_usec(); var r = CaveWorld.build(G, ks[(i*7919)%ks.size()]); var d = (Time.get_ticks_usec()-t)/1000.0
		if not r.empty: tot += d; n += 1; mx = max(mx, d)
	print("  blocco medio %.1f ms, massimo %.1f ms" % [tot/n, mx])
	print("  laghi %d su %d voluti: %s" % [G.lakes.size(), G.halls.filter(func(h): return h.lake).size(), G.lakes.map(func(l): return "%.1f/%.1f" % [l.r, l.pos.y - G.drop(l.pos + Vector3.UP, 8).y])])
	if G.lakes.size() > 0:
		var l = G.lakes[0]
		for q in G.lakes: if q.pos.y - G.drop(q.pos + Vector3.UP, 8).y > l.pos.y - G.drop(l.pos + Vector3.UP, 8).y: l = q
		await put(l.pos + Vector3.UP*0.5); await w(2); ok("nel lago non affonda", l.pos.y - p.global_position.y < 1.5, "piedi a %.2f m sotto il pelo" % (l.pos.y - p.global_position.y))
		var a = p.global_position; p.bot = {"fwd":true}
		var out = false
		for d in 4:
			p.yaw = d*PI/2; await w(12)
			print("    verso %d: a %.1f m dal centro (raggio %.1f), acqua %.2f, a terra %s" % [d, Vector2(p.global_position.x-l.pos.x, p.global_position.z-l.pos.z).length(), l.r, p.water.x, p.is_on_floor()])
			if p.water.x <= 0.05 and p.is_on_floor(): out = true; break
		ok("esce dal lago", out, p.global_position.distance_to(a)); p.bot = {"x":1}
	var tried = 0; var dragged = 0      # uno su quattro puo' fermarsi su un sasso che affiora
	for k in G.rivers.size():
		var R = G.rivers[k]
		if not R.push or tried >= 4: continue
		tried += 1
		var i = R.pts.size()/2
		for o in R.pts.size()/3:      # qualche sasso affiora: si parte da dove l'acqua c'e' davvero
			await put(G.drop(R.pts[i + o]) + Vector3.UP*0.2)
			if p.water.x > 0.05: i += o; break
		await put(G.drop(R.pts[i]) + Vector3.UP*0.2); var y = p.global_position.y; var a = p.global_position
		await w(2); dragged += int(p.global_position.distance_to(a) > 3 and p.global_position.y < y); print("  fiume %d trascina a valle: " % k, "%.1f m, quota %.1f, acqua %s" % [p.global_position.distance_to(a), p.global_position.y-y, p.water])
		for m in ["cammino", "corsa"]:
			await put(G.drop(R.pts[i]) + Vector3.UP*0.2); a = p.global_position; p.stamina = 100
			for f in 60*3:
				var j = 0; var bd = 1e9
				for q in R.pts.size():
					var dd = R.pts[q].distance_to(p.global_position); if dd < bd: bd = dd; j = q
				var to = R.pts[max(0, j-2)] - p.global_position; p.yaw = atan2(-to.x, -to.z)
				p.bot = {"fwd":true, "sprint": m == "corsa"}; await get_tree().physics_frame
			p.bot = {"x":1}; print("    controcorrente, %s: dislivello %+.1f m in 3 s" % [m, p.global_position.y - a.y])
	ok("la corrente trascina a valle", dragged >= maxi(1, tried - 1), [dragged, tried])
	print("FALLITI ", fails); get_tree().quit()
