extends RefCounted
## Insenature: cunicoli bassi che si passano accucciati o strisciando, spesso con un filo d'acqua che scende.
## Troppo stretti per i cubi da un metro della roccia: hanno mesh e urti propri, fatti ad anelli lungo la linea del fondo,
## e all'imbocco si tolgono i triangoli della parete e si mette un collare che copre il bordo. CaveGen.sdf() li conosce, la mesh della caverna no.
## Una: {pts: linea sul fondo un punto al metro, w: mezza larghezza, h: altezza, wet, mouths: imbocchi nella roccia, ends: [aperta all'inizio, in fondo],
## into: per ogni estremita' aperta, l'insenatura in cui sbuca o -1, box, rooms, seed, crack: fessura solo da vedere, high: sospesa in parete,
## gape: per ogni estremita' [mezza larghezza, altezza, metri in cui si stringe, angolo della punta, sporgenze]}

const OUT := 0.5              ## di quanto la linea parte fuori dalla parete
const SIDES := 11
const STEP := 3.5             ## ogni quanti metri di galleria si cerca un imbocco

## Larghezza e altezza lungo la linea: mai due passi uguali; ogni tanto una stanzetta.
static func size_at(c: Dictionary, s: float) -> Vector2:
	var f: float = c.seed % 97
	var room := 0.0
	var high := 0.0
	for r: Array in c.rooms:      # stanzette: ci si alza in piedi e ci si volta
		var k := 1.0 - smoothstep(0.35, 1.0, absf(s - r[0]) / r[1])
		room = maxf(room, k * r[2]); high = maxf(high, k * r[3])
	var z := Vector2(c.w * (1.0 + 0.16 * sin(s * 0.55 + f) + 0.10 * sin(s * 1.3 + f * 2.0)) + room, c.h * (1.0 + 0.07 * sin(s * 0.8 + f * 3.0)) + high)
	if c.crack: return z
	var m := _flare(c, s)
	if m.x > 0.0: z = z.lerp(Vector2(c.gape[int(m.y)][0], c.gape[int(m.y)][1]), m.x)
	return z

## L'imbuto dell'imbocco (0.58): (quanto si e' dentro, da 1 sulla parete a 0 in gola, quale estremita').
static func _flare(c: Dictionary, s: float) -> Vector2:
	var n: float = c.pts.size() - 1
	var e := 0 if s < n * 0.5 or c.into.size() < 2 else 1
	if c.into[e] >= 0: return Vector2.ZERO
	return Vector2(1.0 - smoothstep(0.6, c.gape[e][2], s if e == 0 else n - s), e)

## Sagoma dell'imbocco: quanto il bordo sta piu' in fuori o piu' in dentro dell'ellisse, secondo l'angolo (0 a destra, PI a sinistra di chi percorre la linea).
## Una punta storta da una parte e qualche sporgenza: mai un rettangolo, mai due uguali.
static func _warp(c: Dictionary, s: float, a: float) -> float:
	var m := _flare(c, s)
	if m.x <= 0.0: return 1.0
	var G: Array = c.gape[int(m.y)]
	a = clampf(a, 0.0, PI)
	var u := a / PI * 6.0
	var j := mini(int(u), 5)
	var k := (a - float(G[3])) / 0.6
	return lerpf(1.0, 0.88 + 0.45 * exp(-k * k) + lerpf(G[4][j], G[4][j + 1], u - j), m.x)

static func _gape(c: Dictionary, wide: bool, r: RandomNumberGenerator) -> Array:
	var tall: bool = c.h > 1.0
	var bits := PackedFloat32Array()
	for i in 7: bits.append(r.randf_range(-0.10, 0.12))
	return [r.randf_range(1.2, 1.7) if wide else r.randf_range(0.84, 1.05), r.randf_range(1.28, 1.4) if tall else r.randf_range(0.84, 1.1), r.randf_range(3.0, 4.2), r.randf_range(0.7, PI - 0.7), bits]

## q (rispetto al piede della parete) sta nel vuoto dell'imbocco?
static func _inside(c: Dictionary, e: int, s: float, z: Vector2, x: float, y: float) -> bool:
	if y <= 0.02: return false
	if c.into[e] >= 0: return absf(x) < z.x + 0.02 and y < z.y + 0.02
	if e == 1: x = -x
	if y < z.y * 0.5: return absf(x) < z.x * _warp(c, s, 0.0 if x > 0.0 else PI) + 0.02
	var v := Vector2(x / z.x, y / (z.y * 0.5) - 1.0)
	return v.length() < _warp(c, s, v.angle()) + 0.03

## Mezza larghezza dal lato di x.
static func _half(c: Dictionary, e: int, s: float, z: Vector2, x: float) -> float:
	return z.x * _warp(c, s, 0.0 if (x > 0.0) == (e == 0) else PI)

## [distanza, tratto, fondo] di p da un'insenatura, guardando solo i tratti da a a b.
static func dist(c: Dictionary, p: Vector3, a: int, b: int) -> Array:
	var q: PackedVector3Array = c.pts
	var bd := 1e9
	var bj := a
	var bt := 0.0
	for j in range(a, b + 1):
		var ab := q[j + 1] - q[j]
		var t := clampf((p - q[j]).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d := (q[j] + ab * t).distance_squared_to(p)
		if d < bd: bd = d; bj = j; bt = t
	var o := q[bj].lerp(q[bj + 1], bt)
	var z := size_at(c, bj + bt)
	var v := Vector2(Vector2(p.x - o.x, p.z - o.z).length(), p.y - o.y - z.y * 0.5)
	var r := Vector2(z.x, z.y * 0.5)
	var u := v / r
	var l := u.length()
	var d := l * (l - 1.0) / maxf((u / r).length(), 0.0001) if l > 0.001 else -r.y
	return [maxf(d, o.y - p.y), bj, o.y]

## [distanza, indice, tratto, fondo] dell'insenatura piu' vicina fra quelle della cella. all: anche quelle lontane da p.
static func near(g: CaveGen, k: Vector3i, p: Vector3, all := false) -> Array:
	var out := [1e9, -1, 0, 0.0]
	for e: Array in g._ki[k]:
		if not all and not (e[3] as AABB).has_point(p): continue
		var d := dist(g.coves[e[0]], p, e[1], e[2])
		if d[0] < out[0]: out = [d[0], e[0], d[1], d[2]]
	return out

static func _file(g: CaveGen, c: Dictionary) -> void:
	var i := g.coves.size()
	var box := AABB(c.pts[0], Vector3.ZERO)
	for j in c.pts.size() - 1:
		box = box.expand(c.pts[j + 1])
		if c.crack: continue      # solo da vedere: per il gioco e' roccia piena
		var b := AABB(c.pts[j], Vector3.ZERO).expand(c.pts[j + 1]).grow(c.w + 3.4)
		var tight := AABB(c.pts[j], Vector3.ZERO).expand(c.pts[j + 1]).grow(2.6)
		var a := CaveGen.cell(b.position)
		var z := CaveGen.cell(b.end)
		for x in range(a.x, z.x + 1): for y in range(a.y, z.y + 1): for w in range(a.z, z.z + 1):
			var k := Vector3i(x, y, w)
			if not g._ki.has(k): g._ki[k] = []
			var L: Array = g._ki[k]
			if not L.is_empty() and L[-1][0] == i: L[-1][2] = j; L[-1][3] = L[-1][3].merge(tight)
			else: L.append([i, j, j, tight])
	c.box = box.grow(2.0)
	g.coves.append(c)

# ------------------------------------------------------------------ dove

## Un imbocco: {p: piede della parete, d: verso della roccia}, {} se li' la parete non va bene.
static func _mouth(g: CaveGen, from: Vector3, d: Vector3) -> Dictionary:
	var f := g.drop(from, 9.0)
	if g.sdf(f + Vector3.UP * 0.9) > -0.5: return {}
	var w := g.march(f + Vector3.UP * 0.6, d, 11.0)
	if w < 0.9: return {}
	var p := f + Vector3.UP * 0.6 + d * w
	var g0 := g.drop(p - d * 0.9, 3.0)
	for j in 6: g0.y -= clampf(-g.sdf(g0), 0.0, 0.1)      # drop() si ferma un palmo sopra
	if absf(g0.y - f.y) > 0.7: return {}
	var n := g.normal(p, 0.5)
	if n.dot(d) > -0.35 or n.y < -0.5 or n.y > 0.74: return {}
	d = -CaveGen._flat(n).normalized()      # si entra dritti nella parete, da qualunque angolo la si guardi
	# una parete abbastanza liscia tutt'attorno, e il pavimento davanti senza buchi
	var side := Vector3(-d.z, 0, d.x)
	for o: Vector3 in [side * 1.1, -side * 1.1, Vector3.UP * 0.7]:
		var m := g.march(p + o - d * 1.4, d, 4.0)
		if m >= 0.0 and m < 0.4 or m > 2.9: return {}
	for k in 4:      # davanti ci si arriva strisciando: niente rampe ripide
		var q := p - d * (0.5 + k * 0.4)
		q.y = g0.y + 1.0
		var y := _ground(g, q)
		if y == INF or absf(y - g0.y) > 0.3: return {}
	for o: Vector3 in [-d * 1.6, -d * 1.6 + side, -d * 1.6 - side]:
		var q := p + o
		if g.sdf(q) > -0.2 or absf(g.drop(q, 4.0).y - g0.y) > 0.5: return {}
	var at := Vector3(p.x, g0.y, p.z)
	if g.near_opening(at) or g.water_at(at).x > 0.0 or g.home_near(at, 4.0) or g.statue_near(at, 2.5): return {}
	for L: PackedVector3Array in [g.piles, g.altars, g.pools, g.braziers]: for o in L: if o.distance_squared_to(at) < 6.0: return {}
	for o in g.caches: if o.pos.distance_squared_to(at) < 6.0: return {}
	# parete e pavimento buoni anche piu' in la' da tutt'e due le parti: l'imbocco puo' partire largo
	var wide := true
	for o: Vector3 in [side * 1.9, -side * 1.9]:
		var m := g.march(p + o - d * 1.4, d, 4.0)
		var y := _ground(g, at + o * 0.85 - d * 0.9 + Vector3.UP * 0.9)
		wide = wide and m > 0.7 and m < 2.1 and y != INF and absf(y - g0.y) < 0.35
	var up := g.march(p + Vector3.UP * 1.3 - d * 1.4, d, 4.0)
	wide = wide and up > 0.5 and up < 2.1
	return {"p": at, "d": d, "into": -1, "wide": wide}

## Roccia piena attorno a tutta la linea, tranne vicino alle estremita' aperte.
static func _solid(g: CaveGen, c: Dictionary) -> bool:
	var q: PackedVector3Array = c.pts
	for i in range(3, q.size() - (3 if c.ends[1] else 0)):
		var z := size_at(c, i)
		var m := q[i] + Vector3.UP * z.y * 0.5
		var free := maxf(z.x, z.y * 0.5) + 0.65
		if g.rock(m) < free or g.gate_near(q[i], 2.5) or g.home_near(q[i], 3.0): return false
		var k := CaveGen.cell(m)
		if g._ki.has(k) and near(g, k, m, true)[0] < free: return false
	return true

static func _join(a: Dictionary, b: Dictionary, g: RandomNumberGenerator) -> PackedVector3Array:
	var A: Vector3 = a.p - a.d * OUT
	var B: Vector3 = b.p - b.d * OUT
	var l := A.distance_to(B)
	var c1: Vector3 = A + a.d * l * 0.42
	var c2: Vector3 = B + b.d * l * 0.42
	var raw := PackedVector3Array()
	for i in 41: raw.append(A.bezier_interpolate(Vector3(c1.x, lerpf(A.y, B.y, 0.33), c1.z), Vector3(c2.x, lerpf(A.y, B.y, 0.67), c2.z), B, i / 40.0))
	var n := roundi(CaveGen.length_of(raw))
	var out := PackedVector3Array()
	var acc := 0.0
	var step := CaveGen.length_of(raw) / maxi(n, 1)
	out.append(raw[0])
	for i in range(1, raw.size()):
		var seg := raw[i].distance_to(raw[i - 1])
		while out.size() <= n and out.size() * step <= acc + seg + 0.001:
			out.append(raw[i - 1].lerp(raw[i], clampf((out.size() * step - acc) / maxf(seg, 0.0001), 0.0, 1.0)))
		acc += seg
	# ondeggia un poco, mai agli estremi
	var ph := g.randf() * TAU
	for i in range(2, out.size() - 2):
		var t := (out[i + 1] - out[i]).normalized()
		out[i] += Vector3(-t.z, 0, t.x) * sin(i * 0.42 + ph) * 0.55 * minf(1.0, minf(i, out.size() - 1 - i) / 7.0)
	return out

static func _blind(a: Dictionary, len: int, slope: float, g: RandomNumberGenerator) -> PackedVector3Array:
	var out := PackedVector3Array([a.p - a.d * OUT])
	var d: Vector3 = a.d
	var turn := 0.0
	for i in len:
		turn = clampf(turn + g.randf_range(-0.09, 0.09), -0.16, 0.16)
		if i > 3: d = d.rotated(Vector3.UP, turn)
		out.append(out[-1] + d + Vector3.DOWN * (slope if i > 1 else 0.0))
	return out

## Una stanzetta all'ascissa s: [s, mezza lunghezza, quanto allarga, quanto alza].
static func _room(s: float, r: RandomNumberGenerator) -> Array:
	return [s, r.randf_range(2.6, 3.4), r.randf_range(1.05, 1.3), r.randf_range(1.35, 1.6)]

static func _rooms(n: int, r: RandomNumberGenerator) -> Array:
	var out := []
	var s := r.randf_range(9.0, 13.0)
	while s < n - 7:
		out.append(_room(s, r))
		s += r.randf_range(12.0, 18.0)
	return out

## Tutti gli imbocchi possibili: lungo le gallerie da una parte e dall'altra, e attorno a sale e hall.
static func _mouths(g: CaveGen, r: RandomNumberGenerator) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var grid := {}
	var tries := []
	for l: Dictionary in g.links:
		if l.kind != "galleria" and l.kind != "strettoia": continue
		if l.get("settore","") in ["risalita","verticale"]: continue
		var pts: PackedVector3Array = l.pts
		for j in range(1, pts.size()):
			var t := CaveGen._flat(pts[j] - pts[j - 1])
			if t.length() < 0.5: continue
			var n := maxi(1, roundi(t.length() / STEP))
			for s in n:
				var a := r.randf_range(PI / 3, PI * 0.6)
				for side: float in [1.0, -1.0]: tries.append([pts[j - 1].lerp(pts[j], (s + r.randf()) / n), t.normalized().rotated(Vector3.UP, a * side)])
	for H: Dictionary in g.halls + g.rooms:
		var n := clampi(roundi(H.r * TAU / 5.0), 8, 28)
		for a in n: tries.append([Vector3(H.pos.x, H.floor + 1.5, H.pos.z), Vector3.FORWARD.rotated(Vector3.UP, (a + r.randf()) * TAU / n)])
	# ogni tentativo legge soltanto la roccia: si provano tutti insieme, poi si scelgono nell'ordine di sempre
	var got: Array[Dictionary] = []
	got.resize(tries.size())
	var look := func(i: int) -> void: got[i] = _mouth(g, tries[i][0], tries[i][1])
	if not tries.is_empty(): WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(look, tries.size(), -1, true))
	for m: Dictionary in got:
		if m.is_empty() or m.p.distance_to(g.start_pos) < 9.0 or m.p.distance_to(g.exit_pos) < 9.0: continue
		var k := Vector3i((m.p / 6.0).floor())
		var ok := true
		for dx in range(-1, 2): for dy in range(-1, 2): for dz in range(-1, 2):
			for o: Vector3 in grid.get(k + Vector3i(dx, dy, dz), []): ok = ok and o.distance_to(m.p) > 6.0
		if not ok: continue
		if not grid.has(k): grid[k] = []
		grid[k].append(m.p)
		out.append(m)
	for i in range(out.size() - 1, 0, -1):      # mescolati col seme
		var j := r.randi_range(0, i)
		var t := out[i]; out[i] = out[j]; out[j] = t
	return out

## Unisce due imbocchi se la pendenza e la roccia lo permettono: asciutta se corta e quasi in piano, con l'acqua se lunga e in discesa.
static func _link(g: CaveGen, a: Dictionary, b: Dictionary, r: RandomNumberGenerator) -> bool:
	if a.p.y < b.p.y: var t := a; a = b; b = t
	var l := Vector2(a.p.x - b.p.x, a.p.z - b.p.z).length()
	var dy: float = a.p.y - b.p.y
	var wet := l > 22.0
	if l < 7.0 or l > 52.0 or dy > l * (0.17 if wet else 0.08) or wet and dy < l * 0.025: return false
	var to: Vector3 = (b.p - a.p).normalized()
	if to.dot(a.d) < 0.1 or -to.dot(b.d) < 0.1: return false
	var q := _join(a, b, r)
	if q.size() > 62 or q.size() < 7: return false
	for i in range(2, q.size() - 2):      # un corpo steso e' lungo quasi due metri: niente gomiti
		if CaveGen._flat(q[i] - q[i - 2]).normalized().dot(CaveGen._flat(q[i + 2] - q[i]).normalized()) < 0.76: return false
	var c := _new(q, wet, [a.into, b.into], r, [a.get("wide", false), b.get("wide", false)])
	if not _solid(g, c): return false
	_file(g, c)
	return true

static func _new(q: PackedVector3Array, wet: bool, into: Array, r: RandomNumberGenerator, wide := [false, false]) -> Dictionary:
	var tall := r.randf() < 0.25      # una su quattro si passa accucciati
	var c := {"pts": q, "w": r.randf_range(0.70, 0.84), "h": 1.28 if tall else r.randf_range(0.76, 0.84), "wet": wet, "into": into, "ends": [true, into.size() > 1], "seed": r.randi() & 0xffff, "crack": false, "high": false,
		"rooms": _rooms(q.size(), r), "mouths": []}
	c.gape = []
	var own := RandomNumberGenerator.new()      # un dado suo: le linee restano quelle
	own.seed = c.seed
	for e in into.size(): c.gape.append(_gape(c, wide[e] and own.randf() < 0.75, own))
	for e in into.size(): if into[e] < 0: c.mouths.append(_end(c, e)[0])
	return c

## I fianchi delle stanzette, dove un'altra insenatura puo' sbucare.
static func _sides(g: CaveGen, i: int) -> Array[Dictionary]:
	var c: Dictionary = g.coves[i]
	var out: Array[Dictionary] = []
	for R: Array in c.rooms:
		var j := clampi(int(R[0]), 1, c.pts.size() - 3)
		var o: Vector3 = c.pts[j].lerp(c.pts[j + 1], R[0] - j)
		var t := CaveGen._flat(c.pts[j + 1] - c.pts[j]).normalized()
		var z := size_at(c, R[0])
		var u := (0.45 - z.y * 0.5) / (z.y * 0.5)
		for s: float in [1.0, -1.0]:
			var d := Vector3(-t.z, 0, t.x) * s
			out.append({"p": o + d * z.x * sqrt(1.0 - u * u), "d": d, "into": i})
	return out

static func _zone(p: Vector3) -> Vector2i: return Vector2i((Vector2(p.x, p.z) / 52.0).floor())

static func _around(zone: Dictionary, p: Vector3) -> Array:
	var out := []
	var k := _zone(p)
	for x in range(-1, 2): for z in range(-1, 2): out.append_array(zone.get(k + Vector2i(x, z), []))
	return out

## Circa il doppio dei tunnel. Sei su dieci si percorrono: meta' portano altrove, un terzo a un'altra insenatura, le altre sono cieche.
## Le restanti sono fessure strette, solo da vedere e senza funghetto.
static func dig(g: CaveGen) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([g.seed_v, g.level, "insenature"])
	var tunnels := g.rooms.size() + g.links.filter(func(l): return l.kind == "galleria").size()
	var M := _mouths(g, r)
	var want := mini(tunnels * 2, roundi(M.size() * 0.8))
	var walk := want * 0.6
	var free := {}
	var zone := {}      # imbocchi per zone di 52 m: nelle mappe grandi sono migliaia
	for i in M.size():
		free[i] = true
		zone.get_or_add(_zone(M[i].p), []).append(i)
	# da un tunnel all'altro
	var done := 0
	for i in M.size():
		if done >= walk * 0.52: break
		if not free.has(i): continue
		var near_by := _around(zone, M[i].p).filter(func(j): return j > i and free.has(j) and M[j].p.distance_squared_to(M[i].p) < 2700.0)
		near_by.sort()
		var tried := 0
		for j: int in near_by:
			if tried > 24: break
			if absf(M[i].p.y - M[j].p.y) > 9.0: continue
			tried += 1
			if _link(g, M[i], M[j], r):
				free.erase(i); free.erase(j)
				done += 1
				break
	# da un tunnel a un'altra insenatura
	var doors: Array[Dictionary] = []
	var near_doors := {}
	for i in g.coves.size(): for d in _sides(g, i): near_doors.get_or_add(_zone(d.p), []).append(doors.size()); doors.append(d)
	done = 0
	for i: int in free.keys():
		if done >= walk * 0.33: break
		var some := _around(near_doors, M[i].p)
		some.sort()
		for u: int in some:
			var d := doors[u]
			if d.has("used"): continue
			if d.p.distance_squared_to(M[i].p) > 1600.0 or absf(d.p.y - M[i].p.y) > 7.0: continue
			if not _link(g, M[i], d, r): continue
			d.used = true
			free.erase(i)
			for x in _sides(g, g.coves.size() - 1): near_doors.get_or_add(_zone(x.p), []).append(doors.size()); doors.append(x)
			done += 1
			break
	# cieche
	done = 0
	for i: int in free.keys():
		if done >= walk * 0.15: break
		var q := _blind(M[i], r.randi_range(8, 14), 0.02, r)
		var c := _new(q, false, [-1], r, [M[i].wide])
		c.rooms = [_room(q.size() - 2.5, r)] if r.randf() < 0.6 else []
		if not _solid(g, c): continue
		_file(g, c)
		free.erase(i)
		done += 1
	# pozze per le pozioni, nelle stanzette asciutte
	var tot := 0.0
	for k in Bal.LIQUIDS: tot += Bal.LIQUIDS[k]
	for c in g.coves:
		if c.wet or c.rooms.is_empty() or r.randf() > Bal.COVE_POOLS: continue
		var x := r.randf() * tot
		var at: float = c.rooms[0][0]
		var o: Vector3 = c.pts[int(at)].lerp(c.pts[mini(int(at) + 1, c.pts.size() - 1)], at - int(at))
		for k in Bal.LIQUIDS:
			x -= Bal.LIQUIDS[k]
			if x > 0.0: continue
			g.liquids.append({"pos": o + Vector3.UP * 0.05, "k": k, "full": r.randi_range(2, 4)})
			break
	# fessure
	done = 0
	for i: int in free:
		if done >= want * 0.4: break
		var m := M[i]
		var high := r.randf() < 0.5
		if high:
			var from: Vector3 = m.p - m.d * 1.4 + Vector3.UP * r.randf_range(0.6, 1.9)
			var t := g.march_rock(from, m.d, 3.5)
			if t < 0.4: continue
			m = {"p": from + m.d * t, "d": m.d, "into": -1}
		var flat := r.randf() < 0.6
		var c := _new(_blind(m, r.randi_range(3, 5), 0.0, r), false, [-1], r)
		c.crack = true; c.high = high; c.rooms = []; c.mouths = []
		c.w = r.randf_range(0.38, 0.62) if flat else r.randf_range(0.15, 0.20)
		c.h = r.randf_range(0.28, 0.40) if flat else r.randf_range(0.8, 1.5)
		if _solid(g, c): _file(g, c); done += 1

# ------------------------------------------------------------------ roccia attorno

static func _end(c: Dictionary, e: int) -> Array:      ## [piede della parete, verso della roccia, ascissa]
	var q: PackedVector3Array = c.pts
	var n := q.size() - 1
	var d := CaveGen._flat((q[1] - q[0]) if e == 0 else (q[n - 1] - q[n])).normalized()
	return [q[0 if e == 0 else n] + d * OUT, d, 0.0 if e == 0 else float(n)]

## Centro di ogni apertura nella roccia dentro box, comprese le fessure.
static func doors(list: Array, box: AABB) -> Array:
	var out := []
	for c: Dictionary in list:
		for e in c.into.size():
			if c.into[e] >= 0: continue
			var E := _end(c, e)
			var p: Vector3 = E[0] + Vector3.UP * size_at(c, E[2]).y * 0.5
			if box.has_point(p): out.append(p)
	return out

static func at_mouth(list: Array, p: Vector3, m: float) -> bool:
	for c: Dictionary in list: for e: Vector3 in c.mouths: if e.distance_to(p) < m: return true
	return false

## La soglia: davanti a un imbocco il terreno non sale. Conta solo la posizione del vertice, cosi' i blocchi vicini combaciano.
static func sill(list: Array, org: Vector3, v: PackedVector3Array) -> void:
	for C: Dictionary in list:
		if C.high: continue
		for e in C.into.size():
			if C.into[e] >= 0: continue
			var E := _end(C, e)
			var z := size_at(C, E[2])
			var side := Vector3(-E[1].z, 0, E[1].x)
			for i in v.size():
				var q: Vector3 = org + v[i] - E[0]
				if q.y < 0.04 or q.y > 0.75 or q.length_squared() > 12.0: continue
				var s := q.dot(E[1])
				if s < -2.4 or s > 0.3: continue
				var top := 0.04 + maxf(0.0, absf(q.dot(side)) - _half(C, e, E[2], z, q.dot(side))) * 1.2 + maxf(0.0, -1.5 - s) * 0.7
				if q.y > top: v[i].y -= q.y - top

## Ritaglia dalla parete gli imbocchi; il pavimento davanti resta. I triangoli a cavallo del bordo si spezzano, cosi' il foro combacia.
static func open(gen: CaveGen, list: Array, org: Vector3, v: PackedVector3Array, n: PackedVector3Array, col: PackedColorArray, idx: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	var gone := {}      # [insenatura, estremita'] -> triangoletti tolti
	for j in range(0, idx.size(), 3):
		var t := [[idx[j], idx[j + 1], idx[j + 2]]]
		for k in list.size():
			var C: Dictionary = list[k]
			for e in C.into.size():
				if C.into[e] >= 0: continue
				var next := []
				var g := []
				for x: Array in t: _cut(C, e, org, v, n, col, x, CUTS, next, g)
				t = next
				if not g.is_empty(): gone.get_or_add([k, e], []).append_array(g)
		for x: Array in t: out.append(x[0]); out.append(x[1]); out.append(x[2])
	if gone.is_empty(): return out
	var rim := _rim(v, idx)
	for k: Array in gone:
		for q: Array in _lip(gen, list[k[0]], k[1], org, v, gone[k], rim):
			var f: Vector3 = (q[2] - q[0]).cross(q[1] - q[0]).normalized()
			var b := v.size()
			for u in 4: v.append(q[u] - org); n.append(f); col.append(col[q[4 + (u & 1)]])
			for u: int in [0, 1, 2, 2, 1, 3, 0, 2, 1, 2, 3, 1]: out.append(b + u)
	return out

## Lati di un solo triangolo: dove finisce il blocco di roccia e comincia quello accanto.
static func _rim(v: PackedVector3Array, idx: PackedInt32Array) -> Array:
	var seen := {}
	for j in range(0, idx.size(), 3):
		for u in 3:
			var a := idx[j + u]
			var b := idx[j + (u + 1) % 3]
			var k := Vector2i(mini(a, b), maxi(a, b))
			seen[k] = seen.get(k, 0) + 1
	var out := []
	for k: Vector2i in seen: if seen[k] == 1: out.append([v[k.x], v[k.y]])
	return out

## Il risvolto: dal bordo del taglio una striscia di roccia va in dentro (dal pavimento in giu'), cosi' dietro la giunta col collare c'e' sempre pietra.
static func _lip(g: CaveGen, C: Dictionary, e: int, org: Vector3, v: PackedVector3Array, gone: Array, rim: Array) -> Array:
	var E := _end(C, e)
	var z := size_at(C, E[2])
	var mid: Vector3 = E[0] + Vector3.UP * z.y * 0.5
	var near := rim.filter(func(x): return Geometry3D.get_closest_point_to_segment(mid - org, x[0], x[1]).distance_squared_to(mid - org) < 9.0)
	var seen := {}
	for t: Array in gone:
		for u in 3:
			var a: Vector3 = v[t[u]]
			var b: Vector3 = v[t[(u + 1) % 3]]
			var k := Vector3i(((a + b) * 500.0).round())
			if seen.has(k): seen[k] = []
			else: seen[k] = [t[u], t[(u + 1) % 3], t[(u + 2) % 3]]
	var out := []
	for k: Vector3i in seen:
		var t: Array = seen[k]
		if t.is_empty(): continue
		var a := org + v[t[0]]
		var b := org + v[t[1]]
		var c := org + v[t[2]]
		var m := (a + b) * 0.5
		var edge := near.any(func(x): return Geometry3D.get_closest_point_to_segment(m - org, x[0], x[1]).distance_squared_to(m - org) < 0.0004)
		if edge:
			var on := a + b - c
			var nn := (b - a).cross(c - a).normalized()
			if g.rock(on + nn * 0.3) > g.rock(on - nn * 0.3): nn = -nn
			for u in 4: on += nn * clampf(g.rock(on), -0.3, 0.3)      # sulla roccia vera, che li' puo' piegare
			if _covers(C, e, a, b, on): continue      # il foro prosegue nel blocco accanto
		var by := Vector3.DOWN * 0.8
		if C.high or m.y > E[0].y + z.y * (0.8 if C.into[e] >= 0 else 0.5) or absf((m - mid).dot(Vector3(-E[1].z, 0, E[1].x))) > _half(C, e, E[2], z, (m - mid).dot(Vector3(-E[1].z, 0, E[1].x))) * 0.9 and absf((b - a).cross(c - a).normalized().y) < 0.72:
			var away := m - mid
			away -= E[1] * away.dot(E[1])
			by = E[1] * 1.1 + away.normalized() * 0.2
		# dove il tubo curva subito la falda gli finirebbe in mezzo: si ferma prima
		var A := by
		var B := by
		for u in (6 if C.into[e] >= 0 else 0):
			if dist(C, a + A, 0, C.pts.size() - 2)[0] < -0.08: A *= 0.75
			if dist(C, b + B, 0, C.pts.size() - 2)[0] < -0.08: B *= 0.75
		out.append([a, b, a + A, b + B, t[0], t[1]])
	return out

const CUTS := 3
static func _cut(C: Dictionary, e: int, org: Vector3, v: PackedVector3Array, n: PackedVector3Array, col: PackedColorArray, t: Array, deep: int, out: Array, gone: Array) -> void:
	var a := org + v[t[0]]
	var b := org + v[t[1]]
	var c := org + v[t[2]]
	if not _covers(C, e, a, b, c):
		out.append(t)
		return
	if deep == 0:
		if C.into[e] >= 0 or not _clip(C, e, org, v, n, col, t, out, gone): gone.append(t)
		return
	var m := []
	for i in 3:
		var x: int = t[i]
		var y: int = t[(i + 1) % 3]
		m.append(v.size())
		v.append((v[x] + v[y]) * 0.5)
		if not n.is_empty(): n.append((n[x] + n[y]).normalized()); col.append(col[x].lerp(col[y], 0.5))
	for x: Array in [[t[0], m[0], m[2]], [m[0], t[1], m[1]], [m[2], m[1], t[2]], [m[0], m[1], m[2]]]: _cut(C, e, org, v, n, col, x, deep - 1, out, gone)

## L'ultimo taglio segue la sagoma: il triangolo a cavallo del bordo si divide li', senza dentini. Falso se e' tutto da togliere.
static func _clip(C: Dictionary, e: int, org: Vector3, v: PackedVector3Array, n: PackedVector3Array, col: PackedColorArray, t: Array, out: Array, gone: Array) -> bool:
	var E := _end(C, e)
	var z := size_at(C, E[2])
	var side := Vector3(-E[1].z, 0, E[1].x)
	var into := func(p: Vector3) -> bool: return _inside(C, e, E[2], z, (org + p - E[0]).dot(side), org.y + p.y - E[0].y)
	var on := [into.call(v[t[0]]), into.call(v[t[1]]), into.call(v[t[2]])]
	var k: int = int(on[0]) + int(on[1]) + int(on[2])
	if k == 3 or k == 0: return false
	var one := k == 1      # il vertice solo dalla sua parte viene per primo
	var i := 0
	while on[i] != one: i += 1
	var a: int = t[i]
	var b: int = t[(i + 1) % 3]
	var c: int = t[(i + 2) % 3]
	var m := []
	for x: int in [b, c]:
		var p: int = a if one else x      # dentro
		var q: int = x if one else a      # fuori
		var lo := 0.0
		var hi := 1.0
		for u in 9:
			var h := (lo + hi) * 0.5
			if into.call(v[p].lerp(v[q], h)): lo = h
			else: hi = h
		m.append(v.size())
		v.append(v[p].lerp(v[q], hi))
		if not n.is_empty(): n.append((n[p] + n[q]).normalized()); col.append(col[p].lerp(col[q], hi))
	var tip := [a, m[0], m[1]]
	var rest := [[m[0], b, c], [m[0], c, m[1]]]
	if one: gone.append(tip); out.append_array(rest)
	else: out.append(tip); gone.append_array(rest)
	return true

## Il triangolo chiude l'imbocco e di C?
static func _covers(C: Dictionary, e: int, a: Vector3, b: Vector3, c: Vector3) -> bool:
	var E := _end(C, e)
	if (a - E[0]).length_squared() > 16.0: return false
	var z := size_at(C, E[2])
	var side := Vector3(-E[1].z, 0, E[1].x)
	if not C.high and absf((b - a).cross(c - a).normalized().y) > 0.72 and (a.y + b.y + c.y) / 3.0 < E[0].y + (0.13 if C.into[e] < 0 else 0.7): return false
	for u in 5:
		for w in 5 - u:
			var q: Vector3 = a + (b - a) * (u / 4.0) + (c - a) * (w / 4.0) - E[0]
			var s := q.dot(E[1])
			if s < -0.9 or s > 2.4: continue
			if _inside(C, e, E[2], z, q.dot(side), q.y): return true
	return false

# ------------------------------------------------------------------ disegno

## Un anello di punti attorno alla linea: [sotto a sinistra, su, sotto a destra].
static func _ring(c: Dictionary, s: float, o: Vector3, side: Vector3, grow: float, rough: float) -> PackedVector3Array:
	var z := size_at(c, s)
	var out := PackedVector3Array()
	var up := Vector3.UP
	for i in SIDES:
		var a := -0.2 + (PI + 0.4) * (i - 1) / (SIDES - 3)
		var m := _warp(c, s, a)
		var x := cos(a) * (z.x * m + grow)
		var y := maxf(z.y * 0.5 + sin(a) * (z.y * 0.5 * (m if a > 0.0 and a < PI else 1.0) + grow), 0.0)
		if i == 0 or i == SIDES - 1:      # il fondo, piatto: e' il lato che chiude il giro
			x = (z.x * 0.82 * _warp(c, s, 0.0 if i == 0 else PI) + grow) * (1.0 if i == 0 else -1.0)
			y = 0.0
		var h := hash([c.seed, roundi(s * 10.0), i])
		var k := (h % 1000) / 1000.0 * rough
		if y > 0.02: y += k * 0.7
		out.append(o + side * (x + signf(x) * k) + up * (y + (((h >> 10) % 100) / 100.0 * 0.05 if y <= 0.02 else 0.0)))
	return out

static func draw(g: CaveGen, i: int, merge: Callable) -> Array:
	var c: Dictionary = g.coves[i]
	var q: PackedVector3Array = c.pts
	var n := q.size() - 1
	var rings: Array[PackedVector3Array] = []
	if c.ends[0]: rings.append_array(_collar(g, c, 0))
	for j in range(1, n + (0 if c.ends[1] else 1)):
		var t := CaveGen._flat(q[mini(j + 1, n)] - q[j - 1]).normalized()
		rings.append(_ring(c, j, q[j], Vector3(-t.z, 0, t.x), 0.0, 0.16))
	if c.ends[1]:
		var back := _collar(g, c, 1)
		back.reverse()
		rings.append_array(back)
	var v := PackedVector3Array()
	for j in rings.size() - 1:
		for u in SIDES:
			var w := (u + 1) % SIDES
			_tri(v, rings[j][u], rings[j + 1][u], rings[j + 1][w])
			_tri(v, rings[j][u], rings[j + 1][w], rings[j][w])
	if not c.ends[1]:      # in fondo si chiude
		var L := rings[-1]
		var t := (q[n] - q[n - 1]).normalized()
		var m := q[n] + t * 0.5 + Vector3.UP * size_at(c, n).y * 0.4
		for u in SIDES: _tri(v, L[u], m, L[(u + 1) % SIDES])
	for o: Dictionary in g.coves:      # chi sbuca nelle stanzette di questa
		var e: int = o.into.find(i)
		if e < 0: continue
		var kept := PackedVector3Array()
		var none := PackedVector3Array()
		var dull := PackedColorArray()
		var gone := []
		for j in range(0, v.size(), 3):
			var bits := []
			_cut(o, e, Vector3.ZERO, v, none, dull, [j, j + 1, j + 2], CUTS, bits, gone)
			for x: Array in bits: kept.append(v[x[0]]); kept.append(v[x[1]]); kept.append(v[x[2]])
		for x: Array in _lip(g, o, e, Vector3.ZERO, v, gone, []):
			for u: int in [0, 1, 2, 2, 1, 3, 0, 2, 1, 2, 3, 1]: kept.append(x[u])
		v = kept
	var nn := PackedVector3Array(); var cc := PackedColorArray(); var uv := PackedVector2Array()
	for j in range(0, v.size(), 3):
		var f := (v[j + 2] - v[j]).cross(v[j + 1] - v[j]).normalized()
		for u in 3:
			nn.append(f)
			var tn := g.tint(v[j + u])
			tn = Color(tn.r * 0.72, tn.g * 0.76, tn.b * 0.78, 1.0) if c.wet else Color(tn.r, tn.g, tn.b, tn.a * 0.3)
			cc.append(tn); uv.append(Vector2(0.0, 1.0))      # 1: pietra, non ghiaia, che vista raso terra sembra acqua
	return [v, nn, cc, uv, [] if c.crack else _signs(g, c, merge), []]

static func _tri(v: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3) -> void:
	if (b - a).cross(c - a).length_squared() < 1e-7: return
	v.append(a); v.append(b); v.append(c)

## Dal bordo nascosto dietro la parete, al labbro, alla gola: copre il buco lasciato nei triangoli grandi.
static func _collar(g: CaveGen, c: Dictionary, e: int) -> Array[PackedVector3Array]:
	var E := _end(c, e)
	var o: Vector3 = E[0]
	var d: Vector3 = E[1]
	var side := Vector3(-d.z, 0, d.x) * (1.0 if e == 0 else -1.0)
	var out: Array[PackedVector3Array] = []
	var host: Dictionary = g.coves[c.into[e]] if c.into[e] >= 0 else {}
	for step: Array in [[0.85, 0.40, 1.35, 0.40], [0.60, 0.10, 1.10, 0.05], [0.40, 0.04, 0.45, 0.03], [0.14, 0.15, 0.0, 0.02]]:      # [quanto oltre il bordo, quanto dentro la roccia, quanto avanti la soglia, quanto sotto]
		var R := _ring(c, E[2], o, side, step[0], 0.10)
		for u in R.size():
			var p := R[u]
			if c.high and p.y <= o.y + 0.06: p.y -= step[0]
			elif p.y <= o.y + 0.06:
				# la soglia: dal pavimento davanti, piu' alto o piu' basso che sia, una rampa fino a quello dell'insenatura.
				# I due punti in mezzo restano dentro l'apertura e bassi, che non facciano da gradino; quelli ai lati seguono il piede della parete.
				var mid: bool = u == 0 or u == R.size() - 1
				if mid: p = o + side * signf((p - o).dot(side)) * size_at(c, E[2]).x * 0.95 * _warp(c, E[2], 0.0 if u == 0 else PI) + Vector3.UP * (p.y - o.y)
				var f: Vector3 = p - d * float(step[2])
				if host.is_empty() and step[2] > 0.0:
					var y := _ground(g, f + Vector3.UP * 0.9)
					if y != INF: f.y = minf(y, o.y + ((0.2 if step[2] > 1.0 else 0.12) if mid else 0.9))
				R[u] = f + Vector3.DOWN * float(step[3])
				continue
			var t := -1.0
			var from := p
			for b: float in [0.5, 1.1, 1.7]:      # si parte dal vuoto davanti, il piu' vicino che c'e': da lontano si prenderebbe una sporgenza
				from = p - d * b
				if not host.is_empty(): t = _march(host, from, d)
				elif g.rock(from) < -0.05: t = g.march_rock(from, d, b + 4.0)      # la parete puo' curvare via: mai un bordo a mezz'aria
				if t >= 0.0: break
			R[u] = (from + d * t if t >= 0.0 else p) + d * float(step[1])
		out.append(R)
	return out

## Quota del pavimento di roccia sotto p, INF se non c'e' vicino.
static func _ground(g: CaveGen, p: Vector3) -> float:
	for i in 40:
		var d := g.rock(p)
		if d > -0.015: return p.y if i > 0 else INF
		p.y -= clampf(-d * 0.7, 0.02, 0.3)
	return INF

## Dalla stanzetta di c verso la sua parete.
static func _march(c: Dictionary, p: Vector3, d: Vector3) -> float:
	var t := 0.0
	var n: int = c.pts.size() - 2
	while t < 4.0:
		var s: float = dist(c, p + d * t, 0, n)[0]
		if s > -0.02: return t if t > 0.0 else -1.0
		t += clampf(-s * 0.6, 0.04, 0.5)
	return -1.0

## Un funghetto e un po' d'erba accanto all'imbocco: di qui si passa.
static func _signs(g: CaveGen, c: Dictionary, merge: Callable) -> Array:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var k := PackedColorArray()
	var r := RandomNumberGenerator.new()
	r.seed = c.seed
	for e in c.into.size():
		if c.into[e] >= 0: continue
		var E := _end(c, e)
		var side := Vector3(-E[1].z, 0, E[1].x) * (1.0 if r.randf() < 0.5 else -1.0)
		var glow: Color = CaveGen.GLOW[g.epoch(E[0].y)]
		for i in 9:
			var p: Vector3 = E[0] - E[1] * r.randf_range(0.35, 0.95) + side * (size_at(c, E[2]).x * 1.1 * (1.0 if i < 6 else -1.0) + r.randf_range(0.0, 0.7) * (1.0 if i < 6 else -1.0))
			p = g.drop(p + Vector3.UP * 0.4, 2.0)
			for j in 6: p.y -= clampf(-g.sdf(p), 0.0, 0.1)
			var b := Basis(Vector3.UP, r.randf() * TAU)
			if i < 3: merge.call("cap", Transform3D(b * Basis.from_scale(Vector3.ONE * r.randf_range(0.13, 0.22)), p + Vector3.UP * (0.06 + 0.05 * i)), glow, v, n, k)
			else: merge.call("tuft", Transform3D(b * Basis.from_scale(Vector3.ONE * r.randf_range(0.5, 0.8)), p + Vector3.DOWN * 0.02), Color(0.13, 0.27, 0.17, 0.0), v, n, k)
	return [v, n, k]

static func node(a: Array, rock: Material, props: Material, water: Material) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	var s := ConcavePolygonShape3D.new()
	s.backface_collision = true      # un corpo in piedi non deve passare con la testa oltre il soffitto
	s.set_faces(a[0])
	var cs := CollisionShape3D.new()
	cs.shape = s
	b.add_child(cs)
	for x: Array in [[[a[0], a[1], a[2], a[3]], rock], [a[4], props], [a[5], water]]:
		if x[0].is_empty() or x[0][0].is_empty(): continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = x[0][0]; arr[Mesh.ARRAY_NORMAL] = x[0][1]; arr[Mesh.ARRAY_COLOR] = x[0][2]
		if x[0].size() > 3: arr[Mesh.ARRAY_TEX_UV] = x[0][3]
		if x[0].size() > 4: arr[Mesh.ARRAY_TEX_UV2] = x[0][4]
		if x[1] == props:
			var tag := PackedVector2Array()
			tag.resize(x[0][0].size())
			arr[Mesh.ARRAY_TEX_UV] = tag
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = x[1]
		if x[1] == water: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.add_child(mi)
	return b
