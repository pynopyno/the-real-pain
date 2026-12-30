class_name Nav
extends RefCounted
## Strada a piedi per zombie ed esploratori nemici: una griglia di passi scoperta un po' alla volta, solo dove serve, e tenuta a mente.
## Solo host, su un filo suo: qui dentro niente nodi. La schiuma non c'e' (la si sfonda a calci), quindi la griglia vale per tutta la spedizione.

const S := 0.8                 ## lato di una casella
const UP := 0.7                ## salita massima fra due caselle
const DOWN := 1.1              ## discesa massima camminando
const HOIST := 1.7             ## gradone su cui si issano
const LEAP := 6.0              ## da quanto in alto saltano giu' pur di arrivare
const MANY := 1000             ## caselle guardate al massimo per una strada
const NONE := Vector3.INF
const WAYS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

var walk: Raiders
var at := {}                   ## casella -> punto dei piedi
var _next := {}                ## casella -> [[casella, costo, salto]]
var _size := {}                ## casella -> true se da li' si gira largo

func _init(r: Raiders) -> void:
	walk = r

static func key(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x / S), floori(p.y / 1.3), roundi(p.z / S))

## Un gradone davanti, con lo spazio sopra per tirarsi su.
func _hoist(out: Array, k: Vector3i, w: Vector2i, p: Vector3) -> bool:
	if (w.x != 0 and w.y != 0) or walk.gen.sdf(p + Vector3.UP * 2.3) > -0.3: return false
	for up: float in [1.0, 1.5]:
		var g := walk.ground(Vector3((k.x + w.x) * S, p.y + up, (k.z + w.y) * S))
		if g == NONE or g.y - p.y <= UP or g.y - p.y > HOIST or walk.gen.water_at(g).x > 1.0: continue
		if walk.gen.sdf((p + g) * 0.5 + Vector3.UP * (1.2 + (g.y - p.y) * 0.5)) > -0.25: continue
		out.append([_keep(g), 3.0, true])
		return true
	return false

## La casella di chi sta in p, o una accanto.
func here(p: Vector3) -> Vector3i:
	for r: Vector2i in [Vector2i.ZERO] + WAYS:
		var q := Vector3((roundi(p.x / S) + r.x) * S, p.y, (roundi(p.z / S) + r.y) * S)
		var g := walk.ground(q)
		if g != NONE and absf(g.y - p.y) < 1.2: return _keep(g)
	return Vector3i.MAX

func _keep(g: Vector3) -> Vector3i:
	var k := key(g)
	if not at.has(k): at[k] = g
	return k

## Le caselle raggiungibili con un passo, piu' i salti in basso.
func around(k: Vector3i) -> Array:
	if _next.has(k): return _next[k]
	var out := []
	var p: Vector3 = at[k]
	var gen := walk.gen
	for w in WAYS:
		var q := Vector3((k.x + w.x) * S, p.y, (k.z + w.y) * S)
		var long := S * (1.42 if w.x != 0 and w.y != 0 else 1.0)
		var g := walk.ground(q)
		if g != NONE:
			if g.y - p.y > UP: _hoist(out, k, w, p)
			if g.y - p.y > UP or p.y - g.y > DOWN or gen.water_at(g).x > 1.0: continue
			if walk.ground((p + g) * 0.5) == NONE: continue
			out.append([_keep(g), long + absf(g.y - p.y) * 0.5, false])
			continue
		if _hoist(out, k, w, p): continue
		if w.x != 0 and w.y != 0: continue
		# il vuoto: si salta giu' se c'e' spazio per passare e un pavimento sotto
		q = p + Vector3(w.x, 0, w.y) * 1.3
		if gen.sdf(q + Vector3.UP * 1.1) > -0.45 or gen.sdf(q + Vector3.UP * 0.2) > -0.45: continue
		var d := gen.march(q + Vector3.UP * 0.2, Vector3.DOWN, LEAP + 0.4)
		if d < 0.0: continue
		g = walk.ground(q + Vector3.DOWN * (d - 0.5))
		if g == NONE or p.y - g.y < 0.9 or gen.water_at(g).x > 1.0: continue
		out.append([_keep(g), 2.0 + (p.y - g.y) * 1.5, true])
	_next[k] = out
	return out

# --------------------------------------------- lavoro su un filo a parte

var _thread := Thread.new()
var _lock := Mutex.new()
var _wake := Semaphore.new()
var _stop := false
var _asked: Array[Dictionary] = []      ## richieste, le strade prima delle verifiche
var _ready_ := {}                       ## numero -> risposta
var _count := 0

func start() -> void:
	_thread.start(_loop)

func stop() -> void:
	if not _thread.is_started(): return
	_lock.lock()
	_stop = true
	_lock.unlock()
	_wake.post()
	_thread.wait_to_finish()

func _loop() -> void:
	while true:
		_wake.wait()
		_lock.lock()
		var bye := _stop
		var j: Dictionary = {} if _asked.is_empty() else _asked.pop_front()
		_lock.unlock()
		if bye: return
		if j.is_empty(): continue
		var r := _room(j.from) if j.has("room") else road(j.from, j.to)
		_lock.lock()
		_ready_[j.id] = r
		_lock.unlock()

func _order(j: Dictionary, first: bool) -> int:
	_lock.lock()
	_count += 1
	j.id = _count
	var i := 0
	if first: while i < _asked.size() and not _asked[i].has("room"): i += 1
	else: i = _asked.size()
	_asked.insert(i, j)
	_lock.unlock()
	_wake.post()
	return j.id

## Chiede una strada; la risposta si ritira con take().
func ask(from: Vector3, to: Vector3) -> int:
	return _order({"from": from, "to": to}, true)

## Chiede se chi sta li' puo' andarsene.
func check(p: Vector3) -> int:
	return _order({"from": p, "room": true}, false)

## La risposta, una volta sola; vuota finche' non c'e'.
func take(id: int) -> Dictionary:
	_lock.lock()
	var r: Dictionary = _ready_.get(id, {})
	_ready_.erase(id)
	_lock.unlock()
	return r

## {ok: si gira largo a piedi, to: altrimenti il punto dove si arriva saltando giu' o issandosi, o NONE}
func _room(p: Vector3) -> Dictionary:
	if roomy(p): return {"ok": true, "to": p}
	var a := here(p)
	if a == Vector3i.MAX: return {"ok": false, "to": NONE}
	var seen := {a: true}
	var q: Array[Vector3i] = [a]
	var i := 0
	while i < q.size() and i < 200:
		for e: Array in around(q[i]):
			if seen.has(e[0]): continue
			if e[2] and roomy(at[e[0]]): return {"ok": false, "to": at[e[0]]}
			seen[e[0]] = true
			q.append(e[0])
		i += 1
	return {"ok": false, "to": NONE}

## Da qui si gira a piedi per almeno n caselle?
func roomy(p: Vector3, n := 45) -> bool:
	var a := here(p)
	if a == Vector3i.MAX: return false
	var seen := {a: true}
	var q: Array[Vector3i] = [a]
	var i := 0
	var good := false
	while i < q.size() and not good:
		if _size.has(q[i]): good = true; break
		for e: Array in around(q[i]):
			if seen.has(e[0]) or e[2]: continue
			seen[e[0]] = true
			q.append(e[0])
		i += 1
		good = q.size() >= n
	if good: _size[a] = true
	return good

## La strada, [[punto, salto]]. Se la meta non si raggiunge (ok falso) porta il piu' vicino possibile.
func road(from: Vector3, to: Vector3) -> Dictionary:
	# si parte da tutte le caselle che si toccano: quella piu' vicina puo' essere una nicchia chiusa
	var open := []
	var cost := {}
	var a := Vector3i.MAX
	for x in range(-2, 3): for z in range(-2, 3):
		var q := Vector3((roundi(from.x / S) + x) * S, from.y, (roundi(from.z / S) + z) * S)
		var g := walk.ground(q)
		if g == NONE or absf(g.y - from.y) > 1.2 or not walk.sees(from + Vector3.UP * 0.9, g + Vector3.UP * 0.9): continue
		var k := _keep(g)
		if cost.has(k): continue
		cost[k] = from.distance_to(g) * 1.5
		_push(open, [cost[k] + _far(at[k], to), k])
		if a == Vector3i.MAX or cost[k] < cost[a]: a = k
	if a == Vector3i.MAX: return {"ok": false, "way": []}
	var back := {}
	var shut := {}
	var best := a
	var ok := false
	while not open.is_empty() and shut.size() < MANY and not _stop:
		var k: Vector3i = _pop(open)[1]
		if shut.has(k): continue
		shut[k] = true
		var p: Vector3 = at[k]
		if _far(p, to) < _far(at[best], to): best = k
		if Vector2(p.x - to.x, p.z - to.z).length() < 1.0 and absf(p.y - to.y) < 1.6:
			best = k
			ok = true
			break
		for e: Array in around(k):
			var c: float = cost[k] + e[1]
			if shut.has(e[0]) or c >= cost.get(e[0], 1e9): continue
			cost[e[0]] = c
			back[e[0]] = [k, e[2]]
			_push(open, [c + _far(at[e[0]], to) * 1.15, e[0]])
	var way := []
	var k := best
	while back.has(k):
		way.push_front([at[k], back[k][1]])
		k = back[k][0]
	way.push_front([at[k], false])
	return {"ok": ok, "way": way}

static func _far(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length() + absf(a.y - b.y) * 1.2

# mucchio ordinato: il minimo in cima
static func _push(h: Array, x: Array) -> void:
	h.append(x)
	var i := h.size() - 1
	while i > 0:
		var u := (i - 1) >> 1
		if h[u][0] <= h[i][0]: return
		var t: Array = h[u]
		h[u] = h[i]
		h[i] = t
		i = u

static func _pop(h: Array) -> Array:
	var out: Array = h[0]
	var last: Array = h.pop_back()
	if h.is_empty(): return out
	h[0] = last
	var i := 0
	while true:
		var c := i * 2 + 1
		if c >= h.size(): break
		if c + 1 < h.size() and h[c + 1][0] < h[c][0]: c += 1
		if h[i][0] <= h[c][0]: break
		var t: Array = h[c]
		h[c] = h[i]
		h[i] = t
		i = c
	return out
