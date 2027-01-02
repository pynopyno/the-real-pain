class_name Passaggio
extends RefCounted
## La stanza di pietra che unisce una caverna a quella sotto (0.61, al posto della botola). Solo dati: l'aspetto sta in stanza.gd.
## E' uguale in fondo a una caverna e in cima alla successiva: a porte chiuse il mondo attorno cambia e chi e' dentro non se ne accorge.
## Assi della stanza: origine al centro del pavimento, +Z verso la caverna sopra, -Z verso quella sotto.

const W := 7.0          ## larghezza, lunghezza e altezza di dentro
const L := 9.0
const H := 3.6
const WALL := 1.6       ## spessore dei muri: nascondono la roccia, che si scosta dal taglio fino a mezzo metro
const GAP := 1.25       ## quanto lo scavo e' piu' grande della stanza
const MOUTH := Vector2(2.2, 3.5)      ## mezza larghezza e altezza dell'andito davanti alla porta

## Scava stanza e andito nella parete della sala. up = in cima (da li' si arriva), se no in fondo.
static func dig(g: CaveGen, up: bool, n := 0) -> Dictionary:
	var c: Vector3 = g.tops[n] if up else g.fins[n]
	var off := []      # [punto, quanto starne lontani]
	if up:
		var side := g.camp_side(n)
		off = [[c + side * 2.6, 2.6], [c + side * 6.2, 4.0]]
	for p in g.braziers: if p.distance_to(c) < 30.0: off.append([p, 2.4])
	for k in g.caches: if k.pos.distance_to(c) < 30.0: off.append([k.pos, 2.0])
	var turn: float = g.halls[n if up else g.fin0() + n].h
	var best := {}
	var ways := []
	for t in 72: ways.append(_walk(g, c, CaveGen._dir(turn + t * TAU / 72.0)))
	# prima dove si arriva senza gradini, a costo di un andito piu' lungo; poi ci si accontenta
	for lim: Vector2 in [Vector2(0.36, 2.0), Vector2(0.36, 5.0), Vector2(0.36, 9.0), Vector2(0.36, 14.0), Vector2(0.7, 2.0), Vector2(0.7, 9.0), Vector2(0.7, 22.0), Vector2(1.3, 14.0), Vector2(1.3, 32.0)]:
		var extra := lim.y
		var score := 1e9
		for t in 72:
			var d := CaveGen._dir(turn + t * TAU / 72.0)
			var way: Dictionary = ways[t]
			if way.is_empty() or way.step > lim.x: continue
			var s: float = way.step * 3.0 + way.far * 0.03
			if s >= score: continue
			var end: Vector3 = c + d * (way.far + extra)
			if off.any(func(o): return _plan(o[0], c + d * 3.0, end) < o[1]): continue
			var o: Vector3 = c + d * (way.far + extra + WALL + L * 0.5)
			o.y = way.y
			if g.water_at(Vector3(o.x, way.y, o.z) - d * (L * 0.5 + extra + 4.0)).x > 0.0: continue
			if not _solid(g, o, d, extra): continue
			score = s
			best = {"o": o, "d": d, "far": way.far, "extra": extra}
		if not best.is_empty(): break
	if best.is_empty(): return {}
	var z: Vector3 = best.d if up else -best.d
	var b := Basis(Vector3.UP, atan2(z.x, z.z))
	var o: Vector3 = best.o
	var G := {"o": o, "b": b, "up": up, "n": n, "yaw": atan2(z.x, z.z), "xf": Transform3D(b, o), "run": best.extra + 3.0}
	_cut(g, o + Vector3.UP * (H + GAP - 1.1) * 0.5, b, Vector3(W * 0.5 + GAP, (H + GAP + 1.1) * 0.5, L * 0.5 + 1.1))
	var run: float = best.extra + 3.0 + WALL
	_cut(g, o - best.d * (L * 0.5 + run * 0.5 - 0.75) + Vector3.UP * (MOUTH.y - 0.15) * 0.5, b, Vector3(MOUTH.x, (MOUTH.y + 0.15) * 0.5, run * 0.5 + 0.75))
	G.door = o - best.d * (L * 0.5 + WALL + 1.0)
	var reach := Vector3(1, 0, 1) * (L * 0.5 + run) + Vector3.UP * (H + 2.0) + Vector3.ONE * 4.0
	g._insert(g._gi, g.gates.size(), AABB(o - reach, reach * 2.0))
	g.gates.append(G)
	g.shelters.append(o)
	g._walk_space.append({"pts": PackedVector3Array([c + Vector3.UP * 1.5, G.door + Vector3.UP * 1.5, o + Vector3.UP * 1.5])})
	return G

static func _plan(p: Vector3, a: Vector3, b: Vector3) -> float:
	var q := Vector2(p.x, p.z)
	return Geometry2D.get_closest_point_to_segment(q, Vector2(a.x, a.z), Vector2(b.x, b.z)).distance_to(q)

static func _cut(g: CaveGen, o: Vector3, b: Basis, half: Vector3) -> void:
	g.scavi.append({"o": o, "inv": b.transposed(), "half": half, "rough": 0.0, "scala": true})
	var e := b.x.abs() * half.x + Vector3.UP * half.y + b.z.abs() * half.z
	g._insert(g._ip, -g.scavi.size(), AABB(o - e, e * 2.0).grow(4.0))

## Dal centro della sala verso la parete: quanto e' lontana, a che quota e' il pavimento li' davanti e il dislivello piu' brusco.
static func _walk(g: CaveGen, c: Vector3, d: Vector3) -> Dictionary:
	var y := _floor(g, c + Vector3.UP * 1.2, 3.0)
	if y == -INF: return {}
	var ys := PackedFloat32Array([y])
	for i in range(1, 40):
		var p := c + d * float(i)
		p.y = y + 1.6
		if g.rock(p) > -0.35:
			if i < 6: return {}
			var at := ys[i - 3]
			var step := maxf(absf(ys[i - 1] - at), absf(ys[i - 2] - at))
			for j in range(1, i): step = maxf(step, absf(ys[j] - ys[j - 1]))
			return {"far": float(i), "y": at, "step": step}
		y = _floor(g, p, 3.4)
		if y == -INF: return {}
		ys.append(y)
	return {}

static func _floor(g: CaveGen, p: Vector3, deep: float) -> float:
	var t := 0.0
	while t < deep:
		if g.rock(p + Vector3.DOWN * t) > 0.0: return p.y - t + 0.05
		t += 0.1
	return -INF

## Tutto attorno roccia piena: la stanza non deve sbucare in nessun'altra galleria.
static func _solid(g: CaveGen, o: Vector3, d: Vector3, extra: float) -> bool:
	var side := Vector3(-d.z, 0, d.x)
	for z: float in [-L * 0.5 - 0.6, -2.6, 0.0, 2.6, L * 0.5 + 1.6]:
		for x: float in [-W * 0.5 - 2.2, -2.6, 0.0, 2.6, W * 0.5 + 2.2]:
			for y: float in [-2.2, 0.0, 1.8, H, H + 2.4]:
				if g.rock(o + d * z + side * x + Vector3.UP * y) < 0.5: return false
	if extra > 4.0:
		for i in int(extra) - 2:
			var p := o - d * (L * 0.5 + WALL + i)
			for x: float in [-3.4, 0.0, 3.4]:
				if g.rock(p + side * x) < 0.4 or g.rock(p + side * x + Vector3.UP * 4.0) < 0.4: return false
	return true

static func inside(G: Dictionary, p: Vector3, m := 0.0) -> bool:
	var q: Vector3 = (G.xf as Transform3D).affine_inverse() * p
	return absf(q.x) < W * 0.5 - m + 0.01 and absf(q.z) < L * 0.5 - m and q.y > -1.0 and q.y < H

## Stanza e andito, con m metri attorno: qui la caverna non mette sassi, funghi ne' rifiuti.
static func near(G: Dictionary, p: Vector3, m: float) -> bool:
	var q: Vector3 = (G.xf as Transform3D).affine_inverse() * p
	if q.y < -2.0 or q.y > H + 3.0: return false
	if absf(q.x) < W * 0.5 + WALL + m and absf(q.z) < L * 0.5 + WALL + m: return true
	var z: float = -q.z if G.up else q.z      # l'andito e' dalla parte della sala
	return absf(q.x) < MOUTH.x - 0.4 + m and z > 0.0 and z < L * 0.5 + WALL + G.run - 1.0

## Muri, pavimento e soffitto per chi ragiona con la sdf (oggetti che cadono, sguardi, nemici). Positivo = dentro il muro.
static func dist(G: Dictionary, p: Vector3) -> float:
	var q: Vector3 = (G.xf as Transform3D).affine_inverse() * p
	if absf(q.x) > W * 0.5 + GAP + 0.5 or absf(q.z) > L * 0.5 + WALL or q.y < -1.0 or q.y > H + GAP + 0.5: return -12.0
	return maxf(absf(q.x) - W * 0.5, maxf(-q.y, q.y - H))
