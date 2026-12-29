class_name Bag
extends RefCounted
## Contenitore a griglia (zaino, borsa): ogni oggetto occupa caselle, come nel concept.

## Zone di caselle di ogni tipo: 0 solo tasche (si parte cosi'), 1 zaino, 2 e 3 zaino ampliato, 10 borsa da tenere in mano.
const SHAPES := {
	0: [Rect2i(0, 0, 5, 3)],
	1: [Rect2i(0, 0, 5, 3), Rect2i(0, 3, 5, 3)],
	2: [Rect2i(0, 0, 5, 3), Rect2i(0, 3, 5, 3), Rect2i(5, 0, 2, 2), Rect2i(5, 3, 1, 1)],
	3: [Rect2i(0, 0, 5, 3), Rect2i(0, 3, 5, 3), Rect2i(5, 0, 2, 2), Rect2i(5, 3, 1, 1), Rect2i(-2, 4, 2, 1), Rect2i(0, 6, 5, 1)],
	10: [Rect2i(0, 0, 4, 4)],
}
const MAX_PACK := 3
static var pockets := 0            ## colonne di tasche in piu', dalle migliorie di chi gioca su questo PC

var kind := 1
var cells := {}                    ## casella -> indice della zona
var st: Array[Dictionary] = []     ## {k, n, x, y, r, d}: oggetto, quanti, casella in alto a sinistra, ruotato, usi rimasti (-1 = non si consuma)

func _init(k := 1) -> void:
	grow(k)

func grow(k: int) -> void:
	kind = k
	cells.clear()
	for i in SHAPES[k].size():
		var a: Rect2i = SHAPES[k][i]
		for x in range(a.position.x, a.end.x):
			for y in range(a.position.y, a.end.y): cells[Vector2i(x, y)] = i
	if k != 10:
		for x in pockets:
			for y in 3: cells[Vector2i(-1 - x, y)] = 0

## Si toglie lo zaino: resta cio' che sta tutto nelle tasche, il resto va via con lui.
func split() -> Bag:
	var out := Bag.new(kind)
	var mine: Array[Dictionary] = []
	for s in st:
		var z := size_of(s.k, s.r)
		var pocket: bool = cells.get(Vector2i(s.x, s.y), -1) == 0 and cells.get(Vector2i(s.x + z.x - 1, s.y + z.y - 1), -1) == 0
		(mine if pocket else out.st).append(s)
	st = mine
	grow(0)
	return out

func is_pack() -> bool:
	return kind >= 1 and kind <= MAX_PACK

static func size_of(k: String, r: bool) -> Vector2i:
	var s: Vector2i = Bal.info(k).get("size", Vector2i.ONE)
	return Vector2i(s.y, s.x) if r else s

func _taken(skip := {}) -> Dictionary:
	var t := {}
	for s in st:
		if is_same(s, skip): continue
		var z := size_of(s.k, s.r)
		for x in z.x:
			for y in z.y: t[Vector2i(s.x + x, s.y + y)] = s
	return t

func at(c: Vector2i) -> Dictionary:
	return _taken().get(c, {})

func fits(k: String, x: int, y: int, r: bool, skip := {}) -> bool:
	return _free(k, x, y, r, _taken(skip))

func _free(k: String, x: int, y: int, r: bool, t: Dictionary) -> bool:
	var z := size_of(k, r)
	for i in z.x:
		for j in z.y:
			var c := Vector2i(x + i, y + j)
			if not cells.has(c) or t.has(c): return false
	return true

## Mette quanto entra e restituisce quanto resta fuori.
func add(k: String, n: int, d := -1) -> int:
	var I := Bal.info(k)
	var most: int = I.get("stack", 1)
	if d < 0: d = I.get("uses", -1)
	for s in st:
		if n <= 0: return 0
		if s.k == k and most > 1:
			var m := mini(n, most - s.n)
			s.n += m; n -= m
	while n > 0:
		var p := _place(k)
		if p.is_empty(): return n
		var m := mini(n, most)
		st.append({"k": k, "n": m, "x": p[0], "y": p[1], "r": p[2], "d": d})
		n -= m
	return 0

func _place(k: String) -> Array:
	var t := _taken()
	for r in [false, true]:
		for y in 7:
			for x in range(-2, 7):
				if _free(k, x, y, r, t): return [x, y, r]
	return []

func count(k: String) -> int:
	var n := 0
	for s in st:
		if s.k == k: n += s.n
	return n

func remove(k: String, n := 1) -> int:
	for i in range(st.size() - 1, -1, -1):
		if n <= 0: break
		if st[i].k != k: continue
		var m := mini(n, st[i].n)
		st[i].n -= m; n -= m
		if st[i].n <= 0: st.remove_at(i)
	return n

## Consuma un uso. Vero se l'oggetto si e' rotto.
func wear(k: String) -> bool:
	for i in st.size():
		if st[i].k == k:
			st[i].d -= 1
			if st[i].d > 0: return false
			st.remove_at(i)
			return true
	return false

func uses(k: String) -> int:
	for s in st:
		if s.k == k: return s.d
	return -1

## Porta la quantita' a n, senza badare a cio' che non entra.
func put(k: String, n: int) -> void:
	remove(k, 9999)
	add(k, n)

func weight() -> float:
	var w := 0.0
	for s in st: w += s.n * float(Bal.info(s.k).kg)
	return w

func value() -> int:
	var v := 0
	for s in st: v += s.n * int(Bal.info(s.k).get("val", 0))
	return v

## Rimette in ordine, prima gli oggetti grandi. Se cosi' non entra tutto lascia com'era.
func sort() -> bool:
	return fill(st)

func fill(list: Array) -> bool:
	var old := st
	var l := list.duplicate()
	l.sort_custom(func(a, b):
		var x := size_of(a.k, false); var y := size_of(b.k, false)
		var u := x.x * x.y * 100 + maxi(x.x, x.y); var v := y.x * y.y * 100 + maxi(y.x, y.y)
		return u > v if u != v else a.k < b.k)
	st = []
	for s in l:
		if add(s.k, s.n, s.get("d", -1)) > 0:
			st = old
			return false
	return true

func data() -> Array:
	var out := [kind]
	for s in st: out.append([s.k, s.n, s.x, s.y, s.r, s.d])
	return out

static func from(a: Array) -> Bag:
	var b := Bag.new(int(a[0]))
	for i in range(1, a.size()):
		var s: Array = a[i]
		b.st.append({"k": s[0], "n": s[1], "x": s[2], "y": s[3], "r": s[4], "d": s[5]})
	return b
