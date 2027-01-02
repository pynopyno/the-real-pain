class_name Bag
extends RefCounted
## Contenitore a griglia (zaino, borsa): ogni oggetto occupa caselle, disposte come nel concept.
## Colonne 0..5 al centro, -2 e -1 a sinistra, 6 e 7 a destra. Righe: 0 e 1 tasche, 2..7 zaino, 8 e 9 in fondo.

enum {BASE, PACK, PLUS, CHARM, BELT}      ## zone: tasche, zaino, ampliamenti, ninnoli, cintura
## Che cosa aggiunge ogni grandezza dello zaino alla precedente. 10 e' la borsa da tenere in mano.
const STEPS := [
	[[Rect2i(0, 0, 6, 2), BASE]],
	[[Rect2i(0, 2, 6, 3), PACK]],
	[[Rect2i(0, 5, 6, 3), PACK]],
	[[Rect2i(6, 2, 2, 6), PLUS], [Rect2i(6, 8, 2, 2), CHARM]],
	[[Rect2i(-2, 2, 2, 6), PLUS], [Rect2i(-2, 8, 2, 2), CHARM]],
	[[Rect2i(0, 8, 6, 2), PLUS]],
]
const MAX_PACK := 5
const HELD := 40                  ## colonna di cio' che si impugna senza averlo messo via (0.50): fuori dalla griglia, una pila sola
const SLOT := 50                  ## come HELD, ma e' infilato in uno slot rapido perche' altrove non entrava (0.63)
const OUT := -3                   ## per _place: ovunque tranne la cintura
const HALF := -2                  ## per _place: basta che tocchi la cintura
const BELTS := [Rect2i(-2, 0, 2, 2), Rect2i(6, 0, 2, 2)]
## Cio' che si puo' appendere alla cintura: armi, attrezzi, utensili.
const HANGS := ["pistol", "pistol2", "pistol3", "shotgun", "shotgun2", "shotgun3", "machete", "club", "blade", "staff", "bow", "crossbow", "axe", "maul", "spear", "club2", "club3", "blade2", "blade3", "axe2", "axe3", "maul2", "maul3", "spear2", "spear3", "arrow", "pickaxe", "pick", "hook", "rope", "ladder", "piton", "foam", "lamp", "flask", "pot", "pan", "potful", "panful"]
static var pockets := 0            ## tasche in piu', dalle migliorie di chi gioca su questo PC: tre caselle ciascuna, sopra le altre

var kind := 1
var belt := 0                      ## caselle della cintura: 1 a sinistra, 2 a destra (Gear.belts)
var cells := {}                    ## casella -> zona
var st: Array[Dictionary] = []     ## {k, n, x, y, r, d}: oggetto, quanti, casella in alto a sinistra, ruotato, usi rimasti (-1 = non si consuma)

func _init(k := 1, b := 0) -> void:
	belt = b
	grow(k)

func grow(k: int) -> void:
	kind = k
	cells.clear()
	if k == 10:
		_open(Rect2i(0, 0, 4, 4), PACK)
		return
	for i in k + 1:
		for z in STEPS[i]: _open(z[0], z[1])
	for i in 2:
		if belt & (1 << i): _open(BELTS[i], BELT)
	for x in mini(6, pockets * 3): cells[Vector2i(x, -1)] = BASE

func _open(a: Rect2i, zone: int) -> void:
	for x in range(a.position.x, a.end.x):
		for y in range(a.position.y, a.end.y): cells[Vector2i(x, y)] = zone

## Cambia cintura. Restituisce cio' che non ha piu' posto e va rimesso altrove.
func gird(b: int) -> Array:
	if b == belt: return []
	belt = b
	grow(kind)
	var out := []
	var keep: Array[Dictionary] = []
	for s in st: (keep if _in(s) else out).append(s)
	st = keep
	return out

func _in(s: Dictionary) -> bool:
	if s.x >= HELD: return true
	var z := size_of(s.k, s.r)
	for x in z.x:
		for y in z.y:
			if not cells.has(Vector2i(s.x + x, s.y + y)): return false
	return true

## Si toglie lo zaino: resta cio' che sta tutto nelle tasche e alla cintura, il resto va via con lui.
func split() -> Bag:
	var out := Bag.new(kind)
	var mine: Array[Dictionary] = []
	for s in st:
		var z := size_of(s.k, s.r)
		var pocket := true
		if s.x < HELD: for x in z.x:
			for y in z.y: pocket = pocket and cells.get(Vector2i(s.x + x, s.y + y), -1) in [BASE, BELT]
		(mine if pocket else out.st).append(s)
	st = mine
	grow(0)
	return out

func is_pack() -> bool:
	return kind >= 1 and kind <= MAX_PACK

static func size_of(k: String, r: bool) -> Vector2i:
	var s: Vector2i = Bal.info(k).get("size", Vector2i.ONE)
	return Vector2i(s.y, s.x) if r else s

## Ninnoli al loro posto, cioe' in una casella degli ampliamenti: ognuno apre un angolo viola, prima quello di destra.
func charms() -> int:
	var n := 0
	for s in st: n += int(s.k == "charm" and cells.get(Vector2i(s.x, s.y), -1) == PLUS)
	return n

static func _corner(c: Vector2i) -> int:
	return 0 if c.x > 0 else 1

## Vero se togliendo un ninnolo resterebbe qualcosa in un angolo che si chiude.
func charm_stuck() -> bool:
	var n := charms() - 1
	for s in st:
		var z := size_of(s.k, s.r)
		for x in z.x:
			for y in z.y:
				var c := Vector2i(s.x + x, s.y + y)
				if cells.get(c, -1) == CHARM and _corner(c) >= n: return true
	return false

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

func _free(k: String, x: int, y: int, r: bool, t: Dictionary, only := -1) -> bool:
	var z := size_of(k, r)
	for i in z.x:
		for j in z.y:
			var c := Vector2i(x + i, y + j)
			if not cells.has(c) or t.has(c): return false
			var zone: int = cells[c]
			if only >= 0 and zone != only: return false
			if only == OUT and zone == BELT: return false
			if zone == CHARM and (k == "charm" or charms() <= _corner(c)): return false
	return true

## Mette quanto entra e restituisce quanto resta fuori.
func add(k: String, n: int, d := -1.0, over := true) -> int:
	var I := Bal.info(k)
	var most: int = I.get("stack", 1)
	if d < 0: d = I.get("uses", -1)
	for s in st:
		if n <= 0: return 0
		if s.k == k and most > s.n and same(k, s.d, d):
			var m := mini(n, most - s.n)
			s.n += m; n -= m
	while n > 0:
		var p := _place(k, over)
		if p.is_empty(): return n
		var m := mini(n, most)
		st.append({"k": k, "n": m, "x": p[0], "y": p[1], "r": p[2], "d": d})
		n -= m
	return 0

## Cibo e ingredienti stanno nella stessa pila solo se identici: d dice cosa c'e' nel piatto, o il foraging di chi ha trovato l'ingrediente (0.52).
static func same(k: String, a: float, b: float) -> bool:
	return maxf(a, 0.0) == maxf(b, 0.0) if k == "dish" or Cook.ING.has(k) else true

## La prima pila di k, {} se non c'e'. E' quella che si ha in mano.
func first(k: String) -> Dictionary:
	for s in st:
		if s.k == k: return s
	return {}

## Porta una pila davanti alle altre uguali.
func lead(s: Dictionary) -> void:
	for i in st.size():
		if is_same(st[i], s):
			st.remove_at(i)
			st.push_front(s)
			return

## Armi e attrezzi vanno prima alla cintura, il resto solo se altrove non entra (0.63), quelli troppo grandi almeno con una parte (over), i ninnoli negli ampliamenti.
func _place(k: String, over := true) -> Array:
	var t := _taken()
	for only: int in ([BELT, HALF, -1] if k in HANGS and over else [BELT, -1] if k in HANGS else ([PLUS, OUT, -1] if k == "charm" else [OUT, -1])):
		for r in [false, true]:
			for y in range(-1, 10):
				for x in range(-2, 8):
					if _free(k, x, y, r, t, only) and (only != HALF or hung({"k": k, "x": x, "y": y, "r": r})): return [x, y, r]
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
			if st[i].d <= 0: st[i].d = int(Bal.info(k).get("uses", 1))      # trovata quando ancora non si consumava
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

## Appeso alla cintura: basta che una parte stia nelle sue caselle, cosi' vale anche per le armi lunghe.
func hung(s: Dictionary) -> bool:
	var z := size_of(s.k, s.r)
	for x in z.x:
		for y in z.y:
			if cells.get(Vector2i(s.x + x, s.y + y), -1) == BELT: return true
	return false

## Armi e attrezzi appesi alla cintura non pesano (0.47); il resto si'.
func weight() -> float:
	var w := 0.0
	for s in st:
		if not hung(s) or not s.k in HANGS: w += s.n * float(Bal.info(s.k).kg)
	return w

func value() -> int:
	var v := 0
	for s in st: v += s.n * int(Bal.info(s.k).get("val", 0))
	return v

## Rimette in ordine, prima i ninnoli (aprono caselle), poi gli oggetti grandi. Se cosi' non entra tutto lascia com'era.
func sort() -> bool:
	var off := st.filter(func(s): return s.x >= HELD)
	if off.is_empty(): return fill(st)
	var ok := fill(st.filter(func(s): return s.x < HELD))
	for s in off:
		if not st.any(func(q): return is_same(q, s)): st.append(s)
		_stow_at(s)
	return ok

## Le pile che stanno solo negli slot rapidi.
func slotted() -> Array:
	return st.filter(func(s): return s.x == SLOT)

## Chi sta in uno slot torna fra le altre cose appena c'e' posto.
func settle() -> void:
	for s in slotted(): _stow_at(s)

## Cio' che si ha in mano senza che occupi caselle, {} se niente.
func held() -> Dictionary:
	for s in st:
		if s.x == HELD: return s
	return {}

func hold(k: String, n: int, d: float) -> void:
	st.push_front({"k": k, "n": n, "x": HELD, "y": 0, "r": false, "d": d if d >= 0.0 else float(Bal.info(k).get("uses", -1))})

func _stow_at(h: Dictionary) -> bool:
	var p := _place(h.k)
	if p.is_empty(): return false
	h.x = p[0]; h.y = p[1]; h.r = p[2]
	return true

## Mette via cio' che si impugna, riordinando se serve. Falso se non c'e' posto.
func stow() -> bool:
	var h := held()
	if h.is_empty() or _stow_at(h): return true
	sort()
	return held().is_empty()

## Prova tre ordini: i piu' grandi, i piu' lunghi, i piu' alti per primi; se non basta, senza armi a cavallo della cintura. Le cose uguali restano vicine.
func fill(list: Array) -> bool:
	var old := st
	for go in 6:
		var way := go % 3
		var l := list.duplicate()
		l.sort_custom(func(a, b):
			var u := _bulk(a.k, way)
			var v := _bulk(b.k, way)
			return u > v if u != v else a.k < b.k)
		st = []
		var ok := true
		for s in l:
			if add(s.k, s.n, s.get("d", -1), go < 3) > 0:
				ok = false
				break
		if ok: return true
	st = old
	return false

static func _bulk(k: String, way: int) -> int:
	if k == "charm": return 99999
	var z := size_of(k, false)
	return [z.x * z.y * 100 + maxi(z.x, z.y), maxi(z.x, z.y) * 100 + z.x * z.y, z.y * 100 + z.x][way]

func data() -> Array:
	var out := [kind]
	for s in st: out.append([s.k, s.n, s.x, s.y, s.r, s.d])
	return out

static func from(a: Array) -> Bag:
	var b := Bag.new(int(a[0]))
	for i in range(1, a.size()):
		var s: Array = a[i]
		var now := Cook.modern(s[0], float(s[5]))
		b.st.append({"k": now[0], "n": int(s[1]), "x": int(s[2]), "y": int(s[3]), "r": s[4], "d": now[1]})      # dal profilo salvato i numeri tornano con la virgola
	return b
