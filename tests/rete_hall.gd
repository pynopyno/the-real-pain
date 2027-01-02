extends SceneTree
## Controlla la rete: ogni hall deve avere una discesa sicura davvero percorribile, e tutte portano alla botola.
## godot --headless --path . -s res://tests/rete_hall.gd -- 1000 1005
func _init():
	var a = OS.get_cmdline_user_args(); var s0 = int(a[0]); var s1 = int(a[1]) if a.size() > 1 else s0
	for s in range(s0, s1 + 1): check(s, float(a[2]) if a.size() > 2 else 1.0)
	quit()
func check(s, size):
	var t = Time.get_ticks_msec(); var g = load("res://scripts/cave_gen.gd").new(s, 1, size); t = Time.get_ticks_msec() - t
	var kinds = {}; var hid = 0; var out = {}; var bad = []; var up = 0.0; var mn = Vector3.INF; var mx = -Vector3.INF
	for h in g.halls: mn = mn.min(h.pos); mx = mx.max(h.pos)
	for i in g.links.size():
		var l = g.links[i]; kinds[l.kind] = kinds.get(l.kind, 0) + 1; hid += int(l.hidden); out[l.a] = out.get(l.a, 0) + 1
		if not l.safe: continue
		up = max(up, l.climb)
		var e = walk(g, l.pts, l.gaps)
		if e != "": bad.append("%d->%d %s" % [l.a, l.b, e])
	# Non assumere che gli indici siano ordinati per quota o per avanzamento.
	var avanti := {}
	var indietro := {}
	for l in g.links:
		if not l.safe: continue
		if l.a < 0 or l.b < 0 or l.a >= g.halls.size() or l.b >= g.halls.size():
			bad.append("indice hall %d->%d" % [l.a, l.b])
			continue
		if not avanti.has(l.a): avanti[l.a] = []
		if not indietro.has(l.b): indietro[l.b] = []
		avanti[l.a].append(l.b)
		indietro[l.b].append(l.a)
	var reach := visita(avanti, 0)
	var safe := {}
	for k in range(g.fin0(), g.halls.size()): safe.merge(visita(indietro, k))
	var n = 0; var m = 0
	for k in g._ip: n += g._ip[k].size(); m = max(m, g._ip[k].size())
	print("seed %d | %s | hall %d link %d %s nascosti %d | uscite per hall %.1f | %d x %d m, prof %d | via sicura %d m, risalita max %.0f | laghi %d cascate %d fiumi %d | prim %d, per cella %.1f max %d | casse %d ristori %d | %d ms" % [s, "OK" if bad.is_empty() and safe.size() == g.halls.size() and reach.size() == g.halls.size() else "FAIL senza uscita %d non raggiunte %d" % [g.halls.size() - safe.size(), g.halls.size() - reach.size()], g.halls.size(), g.links.size(), kinds, hid, float(g.links.size()) / g.halls.size(), mx.x - mn.x, mx.z - mn.z, g.depth, g.length_of(g.path), up, g.lakes.size(), g.lakes.filter(func(x): return not x.fall.is_empty()).size(), g.rivers.filter(func(x): return x.push).size(), g._pa.size(), float(n) / g._ip.size(), m, g.caches.size(), g.rests.size(), t])
	for b in bad: print("   BLOCCO ", b)

func visita(archi: Dictionary, inizio: int) -> Dictionary:
	var visti := {}
	visti[inizio] = true
	var pila: Array[int] = [inizio]
	while not pila.is_empty():
		var nodo: int = pila.pop_back()
		for vicino in archi.get(nodo, []):
			if visti.has(vicino): continue
			visti[vicino] = true
			pila.append(vicino)
	return visti

## Segue il pavimento a passi di 0.5 m: spazio per il corpo e niente gradini verso l'alto oltre 2.6 m (salvo le risalite volute).
func who(g, p):
	var o = ""
	for i in g.prims_of(g.cell(p)):
		var c = Geometry3D.get_closest_point_to_segment(p, g._pa[i], g._pa[i] + g._ab[i])
		if c.distance_to(p) < max(g._ra[i], g._rb[i]) * 1.3 + 1.0: o += " [%d r%.1f fl%.2f te%.1f dy%.1f d%.1f]" % [i, g._ra[i], g._fl[i], g._te[i], c.y - p.y, c.distance_to(p)]
	return o
func walk(g, pts, gaps):
	var last = INF; var was = false
	for i in range(1, pts.size()):
		var L = pts[i].distance_to(pts[i-1]); var steep = pts[i].y - pts[i-1].y > 3.0; var d = (pts[i]-pts[i-1])/max(L, 0.01); var side = d.cross(Vector3.UP).normalized()
		if pts[i-1].y - pts[i].y > 5.0 and L > 0.0 and (pts[i-1].y - pts[i].y) / L > 0.8: last = INF; was = true; continue   # salto voluto
		for j in int(L/0.5):
			var p = pts[i-1] + d*j*0.5; var free = -9.0; var at = p
			for q in [0.0, -0.8, 0.8, -1.6, 1.6]:
				for y in [0.0, 0.7, -0.6]:
					var v = -g.sdf(p + side*q + Vector3.UP*y)
					if v > free: free = v; at = p + side*q + Vector3.UP*y
			if free < 0.45: return "stretto %.2f in %s" % [free, p]
			var rim = gaps.any(func(q): return q.distance_to(p) < 11.0)   # voragine voluta
			for o in [i - 1, i, i + 1]: rim = rim or (o > 0 and o < pts.size() and pts[o-1].y - pts[o].y > 5.0 and Vector2(pts[o].x - pts[o-1].x, pts[o].z - pts[o-1].z).length() < 6.0 and minf(p.distance_to(pts[o-1]), p.distance_to(pts[o])) < 13.0)
			if rim: last = INF; continue   # attorno a un salto il pavimento manca apposta
			if steep or (was and j < 7): last = INF; continue   # il bordo del camino fa parte della risalita
			var f = g.drop(at, 30.0).y
			if last != INF and f - last > 2.6: return "gradino +%.1f in %s %s" % [f-last, p, who(g, p)]
			if last != INF and last - f > 6.0: return "buco -%.1f in %s sotto: %s" % [last-f, p, who(g, Vector3(p.x, (last+f)*0.5, p.z))]
			last = f
		was = steep
	return ""
