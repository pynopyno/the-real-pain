extends "res://tests/meccaniche.gd"
## Compagni bot: --parte=strada (seguono in tunnel e buchi) | lotta (sparano, cadono, si rialzano) | numeri (difficolta')
func _ready():
	await get_tree().process_frame
	var part = dev.a.get("parte", "strada")
	if part == "numeri": await numeri(); return
	main._do_host(); Net.bots = int(dev.a.get("bot", "3")); Net.start_expedition(int(dev.a.get("seed","1000")), 1.0); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; var G = g.gen; var E = g.enemies; var M = E.mates; M.armed = true; E.zombies.men.clear(); E.director.set_physics_process(false); await w(2)
	ok("ci sono tutti", M.list.size() == Net.bots and M.vis.size() == Net.bots, M.vis.size())
	ok("non contano come giocatori", Net.players.size() == 1)
	if part == "strada":
		E.sims.clear(); E.nests.clear(); E.zones.clear(); E.raiders.groups.clear(); E.raiders.men.clear(); p.set_physics_process(false)
		var L = G.links.filter(func(l): return l.safe and l.kind == "galleria" and l.pts.size() > 5).slice(0, 3) + G.links.filter(func(l): return l.kind == "buco").slice(0, 3)
		for l in L:
			var vert = l.kind == "buco"; var lo = 1e9; var hi = 0.0; var wall = 0; var n = 0; var jump = 0.0; var still = {}; var t = 0.0; var i = 0
			p.global_position = G.drop(l.pts[0]) + Vector3.UP*0.1 if not vert else l.pts[0]; await w(1.0)
			for b in M.list: still[b.id] = b.at
			while i < l.pts.size() and t < 60:
				await get_tree().physics_frame; t += 1.0/60
				var to = l.pts[i] if vert else G.drop(l.pts[i]) + Vector3.UP*0.1
				p.mode = 1 if vert else 0; p.wall_n = -G.normal(p.global_position, 0.8) if false else Vector3.BACK
				var q = p.global_position.move_toward(to, (3.0 if vert else 4.0)/60)
				if not vert: var gr = E.raiders.ground(q + Vector3.UP*0.5); if gr != Raiders.NONE: q.y = gr.y
				p.global_position = q
				if Vector2(q.x-to.x, q.z-to.z).length() < 0.3 and (not vert or q.distance_to(to) < 0.3): i += 1
				for b in M.list:
					if b.at == Vector3.INF: continue
					jump = maxf(jump, still[b.id].distance_to(b.at)); still[b.id] = b.at; n += 1
					if G.sdf(b.at + Vector3.UP) > 0.1: wall += 1
					if t > 6: var d = b.at.distance_to(q); lo = minf(lo, d); hi = maxf(hi, d)
			p.mode = 0; await w(6)
			var end = M.list.map(func(b): return snappedf(b.at.distance_to(p.global_position), 0.1))
			print("    %s: %.0f s, distanza da %.1f a %.1f m, passo piu' lungo %.2f m, nella roccia %.1f%%, alla fine %s" % [l.kind, t, lo, hi, jump, 100.0*wall/maxi(1,n), end])
			ok("seguono", end.max() < 24.0 and hi < 45.0); ok("niente scatti", jump < 1.6, jump); ok("non nella roccia", wall < n*0.03)
		var g0 = M.list.map(func(b): return b.gap); await w(17); ok("la distanza cambia", M.list.map(func(b): return b.gap) != g0, g0)
		p.global_position = G.halls[8].pos; await w(1.5); ok("ritrovano chi si teletrasporta", M.list.all(func(b): return b.at.distance_to(p.global_position) < 40.0))
	else:
		# il giocatore sta fermo accanto a una tana e non spara
		var kills = 0; var tried = 0; var bites = 0; var downs = 0; var shots = [0]; Net.effect.connect(func(k, d): if k == "shot" and d[3] == 0: shots[0] += 1)
		E.raiders.groups.clear(); E.raiders.men.clear()
		for nest in E.nests.filter(func(x): return x.hall >= 0).slice(0, 4):
			var H = G.halls[nest.hall]; var n0 = E.sims.size(); await put(G.drop(Vector3(H.pos.x, H.floor+2, H.pos.z) + Vector3(cos(H.h),0,sin(H.h))*H.r*0.5) + Vector3.UP*0.2)
			tried += 1; p.torch_on = false
			var t = 0.0
			while t < 25 and not nest.sp.is_empty():
				await get_tree().physics_frame; t += 1.0/60; if p.hp < 100: bites += 1; p.hp = 100
				for b in M.list: if b.down > 0: downs += 1
			kills += n0 - E.sims.size()
			print("    tana da %d: ne restano %d dopo %.0f s, vita bot %s" % [nest.max, nest.sp.size(), t, M.list.map(func(b): return int(b.hp))])
		ok("sparano", shots[0] > 5, shots[0]); ok("uccidono mostri", kills >= 3, kills); print("    morsi al giocatore ", bites)
		for s in E.sims.values(): E.sims.erase(s.id); s.nest.sp.erase(s)
		var b = M.list[0]; b.down = 0.0; M.hurt(b.id, 500); await w(1); ok("a terra", b.down > 0 and M.vis[b.id].down); ok("a terra non e' un bersaglio", M.as_targets().size() < M.list.size() or M.list.size() == 1 and M.as_targets().is_empty())
		await w(Bal.MATE_DOWN); ok("si rialza", b.down <= 0 and b.hp >= 60 and not M.vis[b.id].down, b.hp)
	print("FALLITI ", fails); get_tree().quit()

func numeri():
	# stesse caverne, tutte le difficolta': quanti ragni e gruppi alla partenza, e quanti arrivi in un'ora
	var born = []; var zed = []; var met = []; var men = []; var big = []
	main._do_host()
	for m in Bal.MOBS.slice(0, 3):
		Net.mob = m; zed.append(0); var n = 0; var gr = 0
		for s in [1001, 1003, 1005]:
			Net.start_expedition(s, 0.35); g = main.game
			while g.loading(): await get_tree().process_frame
			n += g.enemies.sims.size(); zed[-1] += g.enemies.zombies.men.size(); gr += g.enemies.raiders.groups.size()
		var sum = 0; var mx = 0
		for k in 20:
			var c = Director.fresh()
			for i in 36000:
				Director.step(c, 0.1, 0.5, 1.0, m)
				if c.queue > 0: sum += c.queue; mx = maxi(mx, c.queue); c.queue = 0
		born.append(n); men.append(gr); met.append(sum/1200.0); big.append(mx)
	print("    ragni nelle tane ", born, ", zombie ", zed, ", gruppi ", men, ", arrivi al minuto ", met, ", branco piu' grosso ", big)
	for x in [born, zed, met]:      # rispetto a "difficile", il vecchio facile
		ok("facile circa la meta'", absf(float(x[0])/x[2] - 0.5) < 0.12, float(x[0])/x[2]); ok("medio circa tre quarti", absf(float(x[1])/x[2] - 0.75) < 0.12, float(x[1])/x[2])
	# tregua dopo un momento duro
	for z in [[0.0, 60.0, 120.0], [1.0, 50.0, 100.0]]:
		for pace in [1.0, Bal.MEET_WALK]:
			var gaps = []; var c = Director.fresh()
			for i in 200000:
				var was = c.kind; Director.step(c, 0.1, z[0], pace, 0.525); c.queue = 0
				if was != c.kind and was in ["steady", "pack", "raiders", "zombies"]: gaps.append(c.left if c.kind == "calm" else 0.0)
			var quiet = gaps.filter(func(x): return x > 0.0); print("    tregua a profondita' ", z[0], " passo ", pace, ": da ", quiet.min(), " a ", quiet.max(), " media ", quiet.reduce(func(a, x): return a + x, 0.0) / quiet.size())
			ok("tregua nei limiti", quiet.min() >= z[1] - 0.2 and quiet.max() <= z[2] and quiet.max() > z[2] - 8.0, [quiet.min(), quiet.max()])
	print("FALLITI ", fails); get_tree().quit()
