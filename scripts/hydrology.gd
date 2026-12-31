extends RefCounted
## Profilo statico sul terreno ultimato. Nessun RNG della mappa, nessun accesso ai chunk caricati.
## Le righe di un tratto comprendono il volo, ma solo quelle appoggiate sono indicizzate per il nuoto.
var runs: Array[Dictionary] = []
var bins := {}
var impacts: Array[Dictionary] = []
const GRAVITY := 9.81
const STEP := 0.48
const BANK_STEPS := 5
const RIM := 128

func _init(g: CaveGen) -> void:
	for lake in g.lakes:
		_shore(g, lake)
	# Ogni corso si calcola per conto suo, su piu' processori; poi si mettono in fila sempre nello stesso ordine.
	var jobs := []
	for r in g.rivers: jobs.append([r.pts, r.w, r.push, r.edge, {}, false])
	for c in g.coves:
		if c.wet: jobs.append([c.pts, 0.54, false, false, c, false])
	for l in g.lakes:
		if l.fall.is_empty(): continue
		var src: PackedVector3Array = l.fall
		var dir := CaveGen._flat(src[1] - src[0]).normalized()
		var start := src[0] + Vector3.UP * 0.7
		var end := src[1] + Vector3.UP * 0.6 + dir * 1.5
		l.fall = PackedVector3Array()
		jobs.append([PackedVector3Array([start, end]), 0.65, false, true, {}, true])
	if not jobs.is_empty():
		var done := []
		for j in jobs: done.append([])
		var work := func(i: int) -> void:
			var J: Array = jobs[i]
			_channel(g, done[i], J[0], J[1], J[2], J[3], J[4], J[5])
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(work, jobs.size(), -1, true))
		for i in jobs.size(): for r: Dictionary in done[i]: _index(r, jobs[i][1])
	# Prima si indicizzano TUTTI i letti, poi si può intercettare anche il corso sotto il pozzo.
	g.falls.clear()
	for r in runs:
		if r.drop: _plunge(g, r)

# Segui la prima riva, senza riempire una cavità dietro una parete.
func _shore(g: CaveGen, l: Dictionary) -> void:
	var rim := PackedFloat32Array()
	for i in RIM:
		var a := TAU * i / RIM
		var d := Vector3(cos(a), 0, sin(a))
		var t := 0.25
		while t < l.r + 1.25:
			var p: Vector3 = l.pos + d * t
			if g.bare(p) >= 0.06: break
			if g.bare(p + Vector3.DOWN * 5.0) < -0.02 and _bed(g, p, 5.0) == INF: break
			t += 0.32
		rim.append(t)
	l.rim = rim

static func radius(l: Dictionary, angle: float) -> float:
	var u := fposmod(angle, TAU) * RIM / TAU
	var j := int(u) % RIM
	return lerpf(l.rim[j], l.rim[(j + 1) % RIM], u - floorf(u))

static func lake_contains(l: Dictionary, p: Vector3) -> bool:
	var v := p - (l.pos as Vector3)
	return v.x*v.x + v.z*v.z < pow(radius(l, atan2(v.z, v.x)), 2.0)

# INF distingue un vuoto dal limite di ricerca. Non traslare l'asse quando si sfiora un muro.
static func _bed(g: CaveGen, p: Vector3, limit: float) -> float:
	var air := 0.0
	var t := 0.0
	while true:
		var s := g.bare(p + Vector3.DOWN * t)
		if s >= 0.0:
			if t == 0.0: return -INF
			for i in 5:
				var m := (air + t) * 0.5
				if g.bare(p + Vector3.DOWN * m) < 0: air = m
				else: t = m
			return p.y - air
		if t >= limit: break
		air = t
		t = minf(limit, t + clampf(-s * 0.78, 0.1, 0.52))
	return INF

func _channel(g: CaveGen, out: Array, path: PackedVector3Array, wide: float, push: bool, edge: bool, c := {}, spring := false) -> void:
	var samples := PackedVector3Array([path[0]])
	for i in range(1, path.size()):
		var n := maxi(1, ceili(path[i].distance_to(path[i-1]) / STEP))
		for j in range(1, n + 1): samples.append(path[i-1].lerp(path[i], float(j)/n))
	var low := not c.is_empty()
	var depth := 0.37 if push else (0.095 if low else 0.16)
	var limit := 0.74 if low else (2.12 if spring else 2.65)
	var line := PackedVector3Array()
	var last := Vector3.ZERO
	var tail := CaveGen._flat(samples[-1] - samples[-2]).normalized()
	# Cerca anche il labbro *oltre* l'ultimo punto di un tunnel davanti a un crepaccio.
	var extra := 10 if edge else 3
	var stop := samples.size()
	for i in range(stop + extra):
		var a := samples[i] if i < stop else samples[-1] + tail * ((i - stop + 1) * 0.36)
		if low: a.y += 0.32
		var bed := _bed(g, a, limit)
		var cliff := bed == INF or (is_finite(bed) and not line.is_empty() and line[-1].y - depth - bed > 0.58)
		if cliff and line.size() >= 2:
			var dir := CaveGen._flat(a - last).normalized()
			var near := last
			var far := a
			for u in 6:
				var m := near.lerp(far, 0.5)
				var h := _bed(g, m, limit)
				if not is_finite(h) or h < line[-1].y - depth - 0.30: far = m
				else: near = m
			var lip := Vector3(near.x, line[-1].y, near.z)
			if lip.distance_to(line[-1]) > 0.025: line.append(lip)
			_finish(g, out, line, wide, depth, push, dir, low, spring)
			line = PackedVector3Array()
			if i >= stop or spring: return
		if not is_finite(bed):
			if line.size() >= 2: _finish(g, out, line, wide, depth, push, Vector3.ZERO, low, spring)
			line = PackedVector3Array()
			continue
		if i >= stop and line.is_empty(): return
		last = a
		line.append(Vector3(a.x, bed + depth, a.z))
	if line.size() >= 2: _finish(g, out, line, wide, depth, push, Vector3.ZERO, low, spring)

static func _bank(g: CaveGen, p: Vector3, across: Vector3, reach: float, depth: float) -> float:
	var width := 0.0
	for i in range(1, BANK_STEPS + 1):
		var w := i * reach / BANK_STEPS
		var q := p + across * w
		# Sponda alta: termina appena dentro la pietra. Sponda a strapiombo: ritira il bordo.
		if g.bare(q) > 0.035: return w
		if g.bare(q - Vector3.UP * (depth + 0.34)) < -0.04: break
		width = w
	return maxf(width, 0.10)

func _finish(g: CaveGen, out: Array, pts: PackedVector3Array, w: float, depth: float, push: bool, dir: Vector3, low: bool, spring: bool) -> void:
	var raw := pts.duplicate()
	for j in range(1, pts.size()-1):
		var avg := (raw[j-1].y + 2.0 * raw[j].y + raw[j+1].y) * 0.25
		pts[j].y += clampf(avg - raw[j].y, -depth*0.45, depth*0.45)
	var ends := dir.length_squared() > 0.8
	var r := {"p":pts, "banks":PackedVector2Array(), "side":PackedVector3Array(), "dist":PackedFloat32Array(), "speed":PackedFloat32Array(), "count":pts.size(), "dir":dir, "drop":ends, "push":push, "low":low, "spring":spring, "depth":depth}
	var dist := 0.0
	for i in pts.size():
		var a := pts[maxi(0, i-1)]
		var b := pts[mini(i+1, pts.size()-1)]
		var f := CaveGen._flat(b-a).normalized()
		if i == pts.size()-1 and ends: f = dir
		var side := Vector3(-f.z, 0, f.x)
		if i > 0: dist += pts[i].distance_to(pts[i-1])
		var w0 := w * (1.11 + 0.09 * sin(dist * 0.85))
		var widths := Vector2(_bank(g, pts[i], -side, w0, depth), _bank(g, pts[i], side, w0, depth))
		r.banks.append(widths)
		r.side.append(side)
		r.dist.append(dist)
		var slope := (a.y - b.y) / maxf(0.1, a.distance_to(b))
		var factor := clampf(1.0 + slope * 0.8 + (1.0 - (widths.x + widths.y)/(w*2.0)) * 0.25, 0.72, 1.4)
		r.speed.append(factor * (3.45 if push else (5.8 if spring else 1.15)))
	# Il flusso converge gradualmente verso l'apertura. Evita una mensola
	# orizzontale quando solo una sponda cede prima dell'altra.
	for i in range(pts.size()-2, -1, -1):
		var cap: Vector2 = r.banks[i+1] + Vector2.ONE * (r.dist[i+1]-r.dist[i])*0.62
		r.banks[i] = cap.min(r.banks[i])
	out.append(r)

func _index(r: Dictionary, w: float) -> void:
	var id := runs.size()
	var pts: PackedVector3Array = r.p
	for i in range(1, pts.size()):
		var a := pts[i-1]
		var m := Vector3(w*1.25, 1, w*1.25)
		var lo := CaveGen.cell(pts[i].min(a) - m)
		var hi := CaveGen.cell(pts[i].max(a) + m)
		for x in range(lo.x, hi.x+1):
			for y in range(lo.y, hi.y+1):
				for z in range(lo.z, hi.z+1):
					var key := Vector3i(x,y,z)
					if not bins.has(key): bins[key] = PackedInt32Array()
					bins[key].append((id << 16) | (i-1))
	runs.append(r)

func at(p: Vector3) -> Vector4:
	var k := CaveGen.cell(p)
	if not bins.has(k): return Vector4.ZERO
	var result := Vector4.ZERO
	var best := INF
	for code in bins[k]:
		var r: Dictionary = runs[code >> 16]
		var j: int = code & 65535
		var a: Vector3 = r.p[j]
		var b: Vector3 = r.p[j+1]
		var ab := CaveGen._flat(b-a)
		var u := (p-a).dot(ab) / maxf(ab.length_squared(), 0.00001)
		if u < 0.0 or u > 1.0:
			# Ai gomiti due sezioni possono formare un cuneo. Condividono la bisettrice.
			var end: int = j if u < 0.0 else j+1
			var side: Vector3 = r.side[end]
			var along := (p - (r.p[end] as Vector3)).dot(Vector3(side.z,0,-side.x))
			if (u < 0.0 and along < 0.0) or (u > 1.0 and along > 0.0): continue
		var forward: Vector3 = r.dir
		if r.drop and (p - (r.p[r.count-1] as Vector3)).dot(forward) > 0.0 and j >= r.count - 10: continue
		u = clampf(u,0,1)
		var v := p - a.lerp(b,u)
		if v.y >= 0 or -v.y > r.depth + (0.11 if r.low else 0.33): continue
		var d := v.x*v.x + v.z*v.z
		if d >= best: continue
		var widths: Vector2 = r.banks[j].lerp(r.banks[j+1],u)
		var width := widths.x if v.dot(r.side[j]) < 0.0 else widths.y
		if d > width * width: continue
		v.y += (r.depth+0.12)*smoothstep(0.65,1.0,sqrt(d)/maxf(width,0.01))
		if v.y >= 0.0: continue
		var s := lerpf(r.dist[j],r.dist[j+1],u)
		var left: float = r.dist[r.count-1] - s
		var alpha := smoothstep(0.0, 1.15, s)
		if not r.drop: alpha *= smoothstep(0.0, 1.6, left)
		var vel := Vector3.ZERO
		if r.push:
			vel = (b-a).normalized() * Bal.RIVER_PUSH * clampf(lerpf(r.speed[j],r.speed[j+1],u)/3.45,0.9,1.12)
			if r.drop: vel *= smoothstep(2.0, 10.0, left)
		best = d
		result = Vector4(-v.y,vel.x,vel.y,vel.z) * alpha
	return result

func _hit(g: CaveGen, p: Vector3) -> int:
	for i in g.lakes.size():
		var l := g.lakes[i]
		if p.y <= l.pos.y and p.y > l.pos.y - 0.6 and lake_contains(l,p): return i
	if g.bare(p) >= 0.0: return -2
	if at(p).x > 0.015: return -3
	return -1

func _plunge(g: CaveGen, r: Dictionary) -> void:
	var start: Vector3 = r.p[-1]
	var wide: Vector2 = r.banks[-1]
	var speed: float = r.speed[-1]
	var dir: Vector3 = r.dir
	var last := start
	var t := 0.0
	var vy := clampf((start.y - r.p[-2].y) * speed / maxf(0.1, start.distance_to(r.p[-2])), -1.6, 0)
	# Passo adattivo, massimo 26 cm anche quando il getto accelera.
	for j in 1600:
		t += minf(0.045, 0.26 / Vector2(speed, vy - GRAVITY*t).length())
		var p := start + dir * speed * t + Vector3.UP * (vy*t - 0.5*GRAVITY*t*t)
		var hit := _hit(g,p)
		if hit != -1:
			var a := last
			for i in 8:
				var m := a.lerp(p,0.5)
				var h := _hit(g,m)
				if h == -1: a = m
				else: p = m; hit = h
		var v := Vector2(speed, vy - GRAVITY*t).length()
		r.dist.append(r.dist[-1] + p.distance_to(last))
		r.p.append(p)
		r.side.append(r.side[-1])
		r.speed.append(v)
		r.banks.append(wide * maxf(0.46, sqrt(speed/v)))
		if hit != -1:
			r.hit = hit
			var fall := PackedVector3Array([r.p[r.count-2], start, p])
			if r.spring and hit >= 0: g.lakes[hit].fall = fall
			else: g.falls.append(fall)
			impacts.append({"p":p,"v":v,"radius":clampf(wide.length()*0.32 + v*0.045,0.36,2.1),"hit":hit})
			return
		last = p
	# Protezione per mappe aperte/moddate senza fondo.
	r.hit = -4

