extends RefCounted
## Nessuno aspetta fermo (richiesta del committente, 0.51): chi non ha una preda gira per la caverna, ognuno per conto suo.
## Una meta alla volta, scelta guardando la roccia attorno: avanti dove si andava gia', lontano dagli altri, mai verso la partenza e i bivacchi.
## Vale per ragni, bestiario, zombie ed esploratori nemici. Solo host. Numeri in Bal.ROAM_*.

enum { CRAWL, FLOOR, AIR, WATER }
const NONE := Vector3.INF

## La meta di adesso, o NONE se per un momento non si trova da che parte andare. "s" ha almeno pos; "from" e' un punto libero da cui guardare.
static func next(e: Enemies, s: Dictionary, dt: float, from: Vector3, kind: int) -> Vector3:
	if not s.has("den"): s.den = s.pos
	var g: Vector3 = s.get("ro", NONE)
	s.ro_t = s.get("ro_t", 0.0) - dt
	if g != NONE:
		s.ro_c = s.get("ro_c", 0.0) + dt
		if s.ro_c > 1.4:      # non avanza: si volta
			if (s.pos as Vector3).distance_to(s.get("ro_w", NONE)) < 0.5:
				g = NONE
				s.head = -s.get("head", Vector3.ZERO)
			s.ro_c = 0.0
			s.ro_w = s.pos
		if g != NONE:
			var v: Vector3 = g - s.pos
			if kind == FLOOR: v.y = 0.0
			if v.length() < 1.6 or s.ro_t <= 0.0: g = NONE
	elif s.ro_t > 0.0: return NONE
	if g == NONE:
		g = _pick(e, s, from, kind)
		s.ro_t = 14.0 if g != NONE else 0.4
		if g != NONE: s.head = (g - from).normalized()
		else: s.head = Vector3.ZERO
	s.ro = g
	return g

## Va a vedere in quel punto.
static func call_to(s: Dictionary, p: Vector3) -> void:
	s.ro = p
	s.ro_t = 14.0
	s.ro_c = 0.0
	s.ro_w = NONE

static func _pick(e: Enemies, s: Dictionary, from: Vector3, kind: int) -> Vector3:
	var gen := e.gen
	var head: Vector3 = s.get("head", Vector3.ZERO)
	var shun: Vector3 = s.get("prey", NONE) if s.get("quit", 0.0) > 0.0 else NONE      # chi ha rinunciato se ne va dalla parte opposta
	var best := -1e9
	var out := NONE
	for i in 6:
		var d := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) + head * (1.0 if i < 3 else 0.0)
		d.y *= 0.0 if kind == FLOOR or kind == WATER else (0.35 if kind == AIR else 0.7)
		if d.length() < 0.1: continue
		d = d.normalized()
		var l := gen.march(from, d, Bal.ROAM_FAR)
		var hit := l >= 0.0
		if not hit: l = Bal.ROAM_FAR
		if l < 2.6: continue
		var q := from + d * ((l - 0.4) if kind == CRAWL and hit else (l - 1.2) * randf_range(0.7, 1.0))
		if kind == CRAWL and not hit: q = gen.drop(q, 30.0)
		if q.distance_to(gen.start_pos) < 60.0 or e.director._resting(q) or not e.light_on(q).is_empty(): continue
		var v := l * 0.35 + d.dot(head) * 5.0 - maxf(0.0, q.distance_to(s.den) - Bal.ROAM_DEN) * 0.6 + randf() * 3.0
		if shun != NONE: v += (q.distance_to(shun) - from.distance_to(shun)) * 1.5
		for o: Vector3 in e.crowd: if o.distance_squared_to(q) < 100.0 and o.distance_squared_to(s.pos) > 0.01: v -= 3.0
		if v > best:
			best = v
			out = q
	return out

## All'inizio: da "from" si allontana di uno o due tratti a vista e restituisce un punto libero, anche dentro le gallerie vicine.
static func stray(gen: CaveGen, from: Vector3) -> Vector3:
	var o := from
	for i in 1 + randi() % 3:
		var d := Vector3(randf_range(-1, 1), randf_range(-0.5, 0.5), randf_range(-1, 1)).normalized()
		var l := gen.march(o, d, 34.0)
		o += d * maxf(0.0, (l if l >= 0.0 else 34.0) - 1.3) * randf_range(0.5, 1.0)
	return o
