extends "res://tests/meccaniche.gd"
## 0.51: i mostri sono sparsi e girano sempre; chi viene colpito da lontano reagisce. --parte=giro | colpi | esplo
func med(a): a.sort(); return a[a.size() / 2] if not a.is_empty() else 0.0
func _ready():
	await get_tree().process_frame; main.hero = Hero.new({}); main._do_host(); await w(0.2); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1001")), 0.5); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; p._safe = 1e6; p.torch_on = false; var E = g.enemies; var G = g.gen; E.director.set_physics_process(false); var part = dev.a.get("parte", "giro"); await w(0.5)
	var free = func(q): p.set_physics_process(false); p.global_position = q - Vector3.UP; p.velocity = Vector3.ZERO
	var halls = G.halls.filter(func(H): return H.band > 0 and H.r > 14 and H.pos.distance_to(G.start_pos) > 90)
	if part == "giro":
		var far = []; for n in E.nests: for s in n.sp: far.append(s.pos.distance_to(n.pos))
		var near = []; var all = E.sims.values(); for s in all: var b = 1e9; for o in all: if o != s: b = minf(b, s.pos.distance_to(o.pos)); near.append(b)
		print("  mostri %d, distanza mediana dalla tana %.1f m, dal piu' vicino %.1f m, nella roccia %d" % [all.size(), med(far), med(near), all.filter(func(s): return G.sdf(s.pos) > 0.3).size()])
		var tot = 0; var still = 0; var zt = 0; var zs = 0; var bad = 0; var kinds = {}; var cost = 0
		E.raiders.groups.clear(); E.raiders.men.clear()
		for j in 4:
			var H = halls[(j * 3 + 1) % halls.size()]; free.call(H.pos)
			await w(1.0); var A = {}; var Z = {}
			for s in E.sims.values(): if s.pos.distance_to(H.pos) < 50: A[s.id] = [s.pos, 0.0, s.pos, 0.0]
			for z in E.zombies.men.values(): if z.pos.distance_to(H.pos) < 50: Z[z.id] = [z.pos, 0.0, "casa" if z.has("house") else ("guardiano" if z.has("chief") else "libero")]
			# nessuno vede il giocatore: si guarda solo come girano
			p._safe = 1e6; var st = Net.states.duplicate()
			for i in 15:
				await w(1.0); p.hp = 100
				for id in A: if E.sims.has(id): var q = E.sims[id].pos; A[id][1] += q.distance_to(A[id][2]); A[id][2] = q; A[id][3] = maxf(A[id][3], q.distance_to(A[id][0]))
				for id in Z: if E.zombies.men.has(id): Z[id][1] = maxf(Z[id][1], E.zombies.men[id].pos.distance_to(Z[id][0]))
			for id in A:
				if not E.sims.has(id): continue
				var k = E.sims[id].get("species", 0); if not kinds.has(k): kinds[k] = [0, 0]
				tot += 1; kinds[k][0] += 1; if A[id][1] < 3.0: still += int(not k in [6, 7]); kinds[k][1] += 1      # chi vive in una pozza piccola ha poco spazio
				if A[id][1] < 3.0: var x = E.sims[id]; print("    fermo: ", E.Fauna.NAMES[k], " stato ", x.st, " rinuncia ", int(x.quit), " dal giocatore ", int(x.pos.distance_to(p.chest())), " m, meta ", x.get("ro"), " in ", x.pos, " sdf %.2f acqua %.1f" % [G.sdf(x.pos), G.water_at(x.pos).x])
				if G.sdf(E.sims[id].pos) > 0.4: bad += 1
			for id in Z: zt += 1; zs += int(Z[id][1] < 1.5 and Z[id][2] != "guardiano"); if Z[id][1] < 1.5: print("    zombie fermo: ", Z[id][2], " ", E.zombies.men.get(id, {}).get("ro"), " da ", Z[id][0], " umore ", E.zombies.men.get(id, {}).get("mood"), " cade ", E.zombies.men.get(id, {}).has("fall"))
		print("  vicino al giocatore %d, fermi per 15 s %d; zombie %d, fermi %d; specie [quanti, fermi] %s; nella roccia %d" % [tot, still, zt, zs, kinds, bad])
		ok("si muovono tutti", still <= tot * 0.12, [still, tot]); ok("anche gli zombie", zs <= zt * 0.2, [zs, zt]); ok("mai dentro la roccia", bad == 0, bad)
		var t0 = Time.get_ticks_usec(); for i in 200: E._half = 1 - E._half; E._spiders(0.025, E._targets())
		print("  costo: %.2f ms per passo (40 al secondo), %d in lista" % [(Time.get_ticks_usec() - t0) / 200000.0, E._roll.size() if "_roll" in E else -1])
		for k in 9:
			var one = E.sims.values().filter(func(s): return s.get("species", 0) == k).slice(0, 6); if one.is_empty(): continue
			for s in one: for i in 20: E._think(s, 0.1, [])
			t0 = Time.get_ticks_usec(); for s in one: for i in 100: E._think(s, 0.1, [])
			print("    %s: %.0f microsecondi per pensiero" % [E.Fauna.NAMES[k], (Time.get_ticks_usec() - t0) / 100.0 / one.size()])
		t0 = Time.get_ticks_usec(); for i in 50: E._enlist(E._targets())
		print("    elenco: %.0f, bersagli %.0f" % [(Time.get_ticks_usec() - t0) / 50.0, 0])
	if part == "colpi":
		E.raiders.groups.clear(); E.raiders.men.clear(); for n in [E, E.zombies]: n.set_physics_process(false)
		var ids = E.sims.values(); var res = {}; var N = 0; var good = 0
		for k in 9: for j in 4:
			var pool = ids.filter(func(s): return s.get("species", 0) == k and E.sims.has(s.id)); if pool.size() <= j: continue
			var s = pool[(j * 7) % pool.size()]; var o = E._air(s) if k in [0, 1, 2, 5] else s.pos + Vector3.UP * 0.6; var q = Vector3.INF
			for i in 60:      # un punto a 30-50 m che si vede
				var d = Vector3(randf_range(-1, 1), randf_range(-0.4, 0.8), randf_range(-1, 1)).normalized(); var l = G.march(o, d, 50.0); if l < 0: l = 50.0
				if l > 14 and (q == Vector3.INF or l - 1.5 > q.distance_to(o)): q = o + d * (l - 1.5)
			if q == Vector3.INF: continue
			for i in 40: E._think(s, 0.05, [])      # tranquillo
			s.hp = 1e4; s.armor = 0.0; var a = s.pos; var d0 = s.pos.distance_to(q); E._on_struck("spider", s.id, 5.0, q); var tg = [[Net.me(), q, false, false, Vector3.FORWARD, ""]]
			var best = d0; var most = 0.0; for i in 160: E._think(s, 0.05, tg); best = minf(best, s.pos.distance_to(q)); most = maxf(most, s.pos.distance_to(a))
			N += 1; var y = most > 2.5; good += int(y); if not res.has(k): res[k] = []
			res[k].append("da %d m: arriva a %d, si sposta di %d" % [d0, best, most])
		for k in res: print("    ", E.Fauna.NAMES[k], " ", res[k])
		ok("chi e' colpito reagisce", good >= N * 0.9, "%d su %d" % [good, N])
		var Z = E.zombies; var m = Z.men.values().filter(func(z): return not z.has("lair")); var zg = 0; var zn = 0
		for z in m.slice(0, 12): zn += 1; z.hp = 1e4; Z.hurt(z.id, 5.0, z.pos + Vector3(9, 1, 9)); zg += int(z.mood == 1 and z.last.distance_to(z.pos) > 5)
		ok("anche gli zombie", zg == zn, [zg, zn])
	if part == "esplo":
		var R = E.raiders; var n = 0; var good = 0; var walk = []
		for gr in R.groups.duplicate().slice(0, 7):
			if gr.men.is_empty(): continue
			for x in E.nests: if x.pos.distance_to(gr.men[0].pos) < 90: for s in x.sp: E.sims.erase(s.id); x.sp.clear()
			gr.nest.max = -9; var m = gr.men[0]; var o = m.pos + Vector3.UP * 1.5; var q = Vector3.INF
			for i in 80:
				var d = Vector3(randf_range(-1, 1), randf_range(-0.1, 0.7), randf_range(-1, 1)).normalized(); var l = G.march(o, d, 45.0)
				if l < 0: l = 45.0
				if q == Vector3.INF or l - 2 > q.distance_to(o): q = o + d * (l - 2.0)
			if q.distance_to(o) < 22: continue
			free.call(q); await w(0.4); for x in E.nests: if x == gr.nest: for s in x.sp: E.sims.erase(s.id); x.sp.clear()
			var a = m.pos; var len = 0.0; var was = m.pos; for i in 8: await w(1.0); len += was.distance_to(m.pos); was = m.pos
			walk.append(int(len)); gr.mood = 0; gr.lost = 0; if gr.men.is_empty(): continue
			o = m.pos + Vector3.UP * 1.5; free.call(q); await w(0.2); p.hp = 100; var shots = [0]; var f = func(k, d): if k in ["shot", "hex", "draw"]: shots[0] += 1
			Net.effect.connect(f); m.hp = 1e4; var d0 = m.pos.distance_to(q); var b = m.pos; Net.strike("raider", m.id, 20.0, p.chest()); var best = d0; var most = 0.0
			for i in 50: await w(0.2); p.hp = 100; best = minf(best, m.pos.distance_to(q)); most = maxf(most, m.pos.distance_to(b))
			Net.effect.disconnect(f); n += 1; good += int(shots[0] > 0 or most > 3.0); print("    da %d m: umore %d, colpi sparati %d, spostato di %d, arrivato a %d" % [d0, gr.mood, shots[0], most, best])
		print("  pattuglie, metri in 8 s: ", walk); ok("pattugliano", med(walk) >= 4, walk); ok("colpiti dal buio reagiscono", n > 0 and good >= n * 0.8, [good, n])
	print("FALLITI ", fails); get_tree().quit()
