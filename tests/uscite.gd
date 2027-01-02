extends SceneTree
## Ogni caverna ha piu' entrate e piu' rifugi in fondo (0.63): stessi posti della caverna accanto, da ogni entrata si arriva
## a un rifugio, a ogni rifugio si arriva, e non c'e' mai una sala da cui debbano passare tutti.
## -- primo ultimo taglia livello
func _init():
	var a = OS.get_cmdline_user_args(); var bad = 0; var sz = float(a[2]) if a.size() > 2 else 0.2; var somma = 0
	for s in range(int(a[0]), int(a[1]) + 1):
		for l in ([int(a[3])] if a.size() > 3 else [1, 2]):
			var t0 = Time.get_ticks_msec(); var g = CaveGen.new(s, l, sz); t0 = Time.get_ticks_msec() - t0; somma += t0
			var why = []; var su = g.gates.filter(func(G): return G.up); var giu = g.gates.filter(func(G): return not G.up)
			if l > 1 and su.size() != g.tops.size(): why.append("stanze in cima %d su %d" % [su.size(), g.tops.size()])
			if giu.size() != g.fins.size(): why.append("rifugi %d su %d" % [giu.size(), g.fins.size()])
			if g.fins.size() < 2: why.append("un rifugio solo")
			var giuste = CaveGen.refuges(Bal.below(s), sz)
			for k in g.fins.size():
				if Vector2(g.fins[k].x - giuste[k].x, g.fins[k].z - giuste[k].z).length() > 12.0: why.append("rifugio %d fuori posto" % k)
			var av = {}; var inn = {}
			for e in g.links:
				if not e.safe: continue
				av.get_or_add(e.a, []).append(e.b); inn[e.b] = true
			for k in g.fins.size(): if not inn.has(g.fin0() + k): why.append("rifugio %d irraggiungibile" % k)
			var tanti = []
			for k in g.tops.size():
				var n = giro(av, k, -1).keys().filter(func(i): return i >= g.fin0()).size(); tanti.append(n)
				if n == 0: why.append("dall'entrata %d non si esce" % k)
			# togliendo una sala qualsiasi di mezzo, da qualche entrata si arriva ancora in fondo
			var imbuti = 0
			for h in g.inner():
				var passa = range(g.tops.size()).any(func(k): return giro(av, k, h).keys().any(func(i): return i >= g.fin0()))
				if not passa: imbuti += 1
			if imbuti > 0 and l > 1: why.append("imbuti %d" % imbuti)
			var largo = []
			for b in range(0, g.halls[-1].band + 1):
				var m = Vector2(INF, -INF)
				for h in g.halls: if h.band == b: m = Vector2(minf(m.x, h.pos.x), maxf(m.y, h.pos.x))
				largo.append("%d/%d" % [g.halls.filter(func(h): return h.band == b).size(), roundi(m.y - m.x)])
			bad += int(not why.is_empty())
			print("seme %d tratto %d  %d ms  %d entrate %d rifugi a %s  da ogni entrata %s  sale %d+%d vie %d imbuti %d incroci %d  fasce %s  %s" % [s, l, t0, g.tops.size(), g.fins.size(), Array(g.fins).map(func(p): return roundi(-p.y)), tanti, g.halls.size(), g.rooms.size(), g.links.size(), imbuti, g.crossed, " ".join(largo), "ok" if why.is_empty() else "FAIL " + ", ".join(why)])
	print("FALLITI ", bad, "  media ", somma / maxi(1, (int(a[1]) - int(a[0]) + 1) * (1 if a.size() > 3 else 2)), " ms"); quit()
func giro(av, da, senza):
	var v = {da: true}; var q = [da]
	while not q.is_empty():
		for b in av.get(q.pop_back(), []):
			if b != senza and not v.has(b): v[b] = true; q.append(b)
	return v
