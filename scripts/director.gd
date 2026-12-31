class_name Director
extends Node
## Regista degli incontri, solo host. Ovunque sia un giocatore, tunnel compresi, alterna fasi casuali:
## calma, stillicidio, fase fitta, branco, pattuglia. Dopo un momento duro c'e' sempre respiro.
## Scendendo le fasi dure sono piu' probabili e piu' grosse; nei tratti verticali arriva meno roba.

var game: Game
var enemies: Enemies
var gen: CaveGen
var _t := {}                   ## giocatore -> fase in corso, vedi step()
var _crumbs := {}              ## giocatore -> ultimi ~36 m percorsi, un punto ogni 3 m
var _bags := {}                ## oggetti a terra lasciati dai ragni -> secondi di vita
var _grab := {}
var met_behind := 0
var met := 0                   ## incontri creati (per le prove)

func _ready() -> void:
	gen = game.gen

func _process(_dt: float) -> void:
	_pick_up()

func _physics_process(dt: float) -> void:
	if not Net.is_host() or not Net.running: return
	for id in _bags.keys():
		_bags[id] -= dt
		if _bags[id] <= 0.0:
			_bags.erase(id)
			if Net.objs.has(id): Net._remove.rpc(id, "old")
	var tg := enemies._targets()
	for t in tg:
		var tr: PackedVector3Array = _crumbs.get(t[0], PackedVector3Array())
		var gone := 1e9 if tr.is_empty() else tr[tr.size() - 1].distance_to(t[1])
		if gone > 12.0: tr = PackedVector3Array()      # apparso altrove: la scia vecchia non vale
		_trod[Vector3i((t[1] / TROD).floor())] = true
		if gone > 3.0:
			tr.append(t[1])
			if tr.size() > 12: tr.remove_at(0)
			_crumbs[t[0]] = tr
	var done := []
	for t in tg:
		var id: int = t[0]
		# chi viaggia insieme condivide gli incontri
		var shared := false
		for o in done: shared = shared or o.distance_to(t[1]) < 28.0
		if shared: continue
		done.append(t[1])
		if not _t.has(id): _t[id] = fresh()
		var c: Dictionary = _t[id]
		if t[1].distance_to(gen.start_pos) < Bal.MEET_SAFE or _resting(t[1]) or enemies.bosses.busy(t[1]): continue
		if stock(t[1]) <= 0:
			c.queue = 0      # zona ripulita: qui non nasce piu' nessuno
			_tell(t[1])
			continue
		var f := gen.danger(t[1].y)
		if c.get("rest", false) and c.hold > 0.0 and _hunters(t[1]) > 0:      # si combatte ancora: la tregua non e' cominciata
			c.hold -= dt
			continue
		var steep: bool = t[3] or gen.march(t[1], Vector3.DOWN, 9.0) < 0.0
		step(c, dt, f, Bal.MEET_STEEP if steep else (Bal.MEET_WALK if gen.on_trail(t[1]) else 1.0) * (1.3 if gen.sdf(t[1]) > -3.2 else 0.8), Net.swarm)
		if c.kind == "zombies" and c.queue > 0:
			_horde(t, tg, c, dt)
			continue
		if c.queue <= 0 or _around(t[1]) >= ceili((10 if c.kind == "pack" else 4 + int(f * 3.0)) * Net.swarm): continue
		# pochi tentativi per passo: la ricerca del punto non deve pesare su un solo fotogramma
		if c.tries == 0 and c.kind != "raiders" and randf() < Bal.RAIDER_WAVE: c.men = true      # al posto dei mostri, altrettanti esploratori
		for i in 2:
			var way := _spot(t, tg, c)
			c.tries += 1
			if not way.is_empty():
				_send(t, way, c)
				met_behind += int(c.get("back", false) and c.tries <= 30)
				c.tries = 0
				c.erase("men")
				break
	for n in enemies.nests.duplicate():
		if n.has("wild"): _follow(n, tg, dt)

## Quanti ragni in caccia possono ancora nascere nella zona di p. Finiti quelli, basta per sempre.
var _stock := {}
var _told := {}
func stock(p: Vector3) -> int:
	var k := Vector3i((p / Bal.ZONE).floor())
	if not _stock.has(k): _stock[k] = maxi(1, Enemies.some(lerpf(Bal.ZONE_STOCK.x, Bal.ZONE_STOCK.y, gen.danger(p.y)) * Net.swarm))
	return _stock[k]

func use_stock(p: Vector3, n: int) -> void:
	stock(p)
	_stock[Vector3i((p / Bal.ZONE).floor())] -= n

func _tell(p: Vector3) -> void:
	var k := Vector3i((p / Bal.ZONE).floor())
	if _told.has(k) or _around(p) > 0: return
	_told[k] = true
	Net._say.rpc("quiet|Zona ripulita")

## Il punto piu' avanti della scia di un giocatore che si vede da qui; se non se ne vede nessuno, dov'e' lui.
func trail_to(id: int, eye: Vector3, other: Vector3) -> Vector3:
	var tr: PackedVector3Array = _crumbs.get(id, PackedVector3Array())
	for i in range(tr.size() - 1, -1, -1):
		if tr[i].distance_to(eye) > 1.5 and raider_sees(eye, tr[i]): return tr[i]
	return other

static func fresh() -> Dictionary:
	return {"kind": "calm", "left": randf_range(12.0, 30.0), "next": 0.0, "queue": 0, "tries": 0}

## Fa scorrere le fasi. "queue" e' quanti nemici devono ancora comparire. Funzione pura: si prova senza caverna.
## "mob": difficolta'. "pace": quanti ne arrivano rispetto al normale (meno in verticale, di piu' sulla via a piedi).
static func step(c: Dictionary, dt: float, f: float, pace: float, mob := 1.0) -> void:
	c.left -= dt
	if c.left <= 0.0: _next_phase(c, f, pace, mob)
	c.next -= dt
	if c.next > 0.0 or not (c.kind in ["trickle", "steady"]): return
	var w: Vector2 = Bal.MEET_TRICKLE if c.kind == "trickle" else Bal.MEET_STEADY
	c.next = randf_range(w.x, w.y) / maxf(1.0, pace * mob)
	if randf() > pace * mob: return
	c.queue = mini(c.queue + 1 + int(randf() < (0.15 + f * 0.35)), 4)

static func _next_phase(c: Dictionary, f: float, pace: float, mob := 1.0) -> void:
	var hard: bool = c.kind in ["steady", "pack", "raiders", "zombies"]
	var k := "calm"
	if hard:
		if randf() < 0.15: k = "trickle"
	else:
		var r := randf()
		for o in Bal.MEET_ODDS:
			var q: Vector2 = Bal.MEET_ODDS[o]
			r -= lerpf(q.x, q.y, f)
			if r < 0.0: k = o; break
	c.kind = k
	c.rest = hard and k == "calm"
	c.hold = Bal.MEET_HOLD
	c.queue = 0
	c.erase("den")
	c.next = randf_range(0.0, 6.0)
	match k:
		"calm": c.left = randf_range(lerpf(Bal.MEET_LULL.x, Bal.MEET_LULL.y, f), lerpf(Bal.MEET_CALM.x, Bal.MEET_CALM.y, f))
		"trickle": c.left = randf_range(30.0, 80.0)
		"steady": c.left = randf_range(40.0, 80.0)
		"raiders", "zombies": c.left = 25.0; c.queue = 1
		"pack":
			var a: Vector2i = Bal.MEET_PACK[0]
			var b: Vector2i = Bal.MEET_PACK[1]
			c.left = 20.0
			c.queue = randi_range(int(lerpf(a.x, b.x, f)), int(lerpf(a.y, b.y, f)))
			c.queue = maxi(1, Enemies.some(int(c.queue * minf(pace, 1.2)) * mob))

func _resting(p: Vector3) -> bool:
	if gen.sheltered(p): return true
	for r in gen.rests:
		if r.pos.distance_to(p) < 9.0: return true
	return false

func _patrols(p: Vector3) -> int:
	var n := 0
	for g in enemies.raiders.groups: if g.has("wild"): for m in g.men: n += int(m.pos.distance_squared_to(p) < 900.0)
	return n

## Quanti di quelli mandati dal regista sono ancora addosso.
func _hunters(p: Vector3) -> int:
	var n := _patrols(p)
	for s in enemies.sims.values(): if s.nest.has("wild") and s.pos.distance_squared_to(p) < 900.0: n += 1
	for z in enemies.zombies.men.values(): if z.has("nest") and z.pos.distance_squared_to(p) < 900.0: n += 1
	return n

func _around(p: Vector3) -> int:
	var n := _patrols(p)
	for id in enemies.sims:
		if enemies.sims[id].pos.distance_squared_to(p) < 900.0: n += 1
	for id in enemies.zombies.men:
		if enemies.zombies.men[id].pos.distance_squared_to(p) < 900.0: n += 1
	return n

## Un punto della roccia dove nessuno vede nascere il nemico, con la strada fino al giocatore
## (il primo punto e' quello di nascita). Vuoto se il tentativo non riesce.
func _spot(t: Array, tg: Array, c: Dictionary) -> PackedVector3Array:
	if c.tries == 0: c.back = c.kind != "raiders" and not c.has("men") and randf() < Bal.MEET_BEHIND
	if c.get("back", false) and c.tries < 30: return _behind(t, tg)
	var q: Vector3 = t[1]
	var way := PackedVector3Array([q])
	for b in 4:
		var d := Vector3(randf_range(-1, 1), randf_range(-0.6, 0.6), randf_range(-1, 1)).normalized()
		var l := gen.march(q, d, 24.0)
		q += d * maxf(0.0, (l if l >= 0.0 else 24.0) - 1.2) * randf_range(0.6, 1.0)
		way.append(q)
		var far := q.distance_to(t[1])
		if far < 13.0 or far > 38.0: continue
		var p := _lair(q)
		if p == Vector3.INF or not _unseen(p, tg, 13.0, c.tries > 40): continue
		way.append(p)
		way.reverse()
		return way
	return PackedVector3Array()

# ---------------------------------------------- da dove arrivano gli zombie
# Mai dal nulla ne' da dove si e' appena passati (richiesta del committente, 0.41): escono da una casa in cui nessuno e' entrato,
# o da una galleria ancora da percorrere. La strada si prova per intero prima di farli nascere, pochi passi per volta.

const TROD := 5.0              ## lato delle celle calpestate
var _trod := {}                ## celle in cui e' stato un giocatore, per tutto il livello

func trodden(p: Vector3, r: float) -> bool:
	var c := Vector3i((p / TROD).floor())
	var n := ceili(r / TROD)
	for x in range(-n, n + 1): for y in range(-1, 2): for z in range(-n, n + 1):
		if _trod.has(c + Vector3i(x, y, z)) and Vector2(x, z).length() * TROD <= r + 0.1: return true
	return false

func _horde(t: Array, tg: Array, c: Dictionary, dt: float) -> void:
	if not c.has("den"):
		c.tries += 1
		c.den_t = c.get("den_t", 0.0) - dt
		if c.den_t > 0.0: return
		c.den_t = 0.06
		var d := _den(t, tg)
		if not d.is_empty(): c.den = d
		elif c.left < 17.0:      # le gallerie sono spezzate da salti di venti metri, spesso a piedi non arriva nessuno: si svegliano quelli che aspettavano li' attorno
			if enemies.zombies.rouse(t, tg) > 0:
				c.queue = 0
				return
			c.kind = "trickle"
			c.left = 30.0
			c.queue = 2
			c.tries = 0
		return
	var d: Dictionary = c.den
	for i in 10:      # gli stessi passi che farebbe uno zombie vero
		d.n += 1
		var was: Vector3 = d.m.pos
		var goal := way_on(d.m, d, was + Vector3.UP * 1.5)
		var flat := Vector2(goal.x - was.x, goal.z - was.z).length()
		if d.m.ri == d.way.size() - 1 and flat < 1.8:
			# arrivano davvero: si guarda un'ultima volta che nessuno li veda nascere
			if _around(t[1]) < 30 and d.seats.all(func(q): return _hidden(q + Vector3.UP, tg, 9.0)):
				d.way.append(t[1])
				_send(t, d.way, c)
				c.tries = 0
			else: c.erase("den")
			return
		if flat > 2.2: goal = enemies.zombies._way_out(was, goal)
		enemies.raiders._walk(d.m, Vector3(goal.x - was.x, 0, goal.z - was.z).normalized(), 3.0, 0.1)
		if d.n % 30 > 0: continue
		if d.n > 420 or d.m.pos.distance_to(d.far) < 2.0:      # non passa: se ne cerca un'altra
			c.erase("den")
			return
		d.far = d.m.pos

## Nessuno ha una linea libera fin li', nemmeno voltandosi.
func _hidden(p: Vector3, tg: Array, near: float) -> bool:
	if gen.sheltered(p): return false
	for o in tg:
		if p.distance_to(o[1]) < near or raider_sees(p, o[1]) or raider_sees(p + Vector3.UP * 0.6, o[1] + Vector3.UP * 0.6): return false
	return true

## Una proposta: {seats: dove nascono, way: la strada, m: chi la prova}. Vuota se questo tentativo non trova niente.
func _den(t: Array, tg: Array) -> Dictionary:
	var at: Vector3 = t[1]
	var seats := []
	var way := PackedVector3Array()
	var road := PackedVector3Array()
	if randf() < 0.5:
		var hs := gen.homes.filter(func(h): return not h.spots.is_empty() and h.pos.distance_to(at) < 55.0 and absf(h.pos.y - at.y) < 14.0)
		if hs.is_empty(): return {}
		var h: Dictionary = hs[randi() % hs.size()]
		var b := (h.inv as Basis).inverse()
		var from := randi() % (h.spots.size() as int)
		for i in h.spots.size():
			var q := enemies.raiders.ground((h.pos as Vector3) + b * (h.spots[(from + i) % h.spots.size()] as Vector3) + Vector3.UP * 0.3)
			if q == Vector3.INF or trodden(q, 5.0) or not _hidden(q + Vector3.UP, tg, 10.0): continue
			if not seats.is_empty() and (seats[0] as Vector3).distance_to(q) > 12.0: continue
			seats.append(q)
			if seats.size() >= 8: break
	else:
		var L := []
		for l in gen.links:
			if l.kind != "galleria" or l.pts.size() < 4: continue
			var bi := 0
			for i in l.pts.size():
				if l.pts[i].distance_squared_to(at) < l.pts[bi].distance_squared_to(at): bi = i
			if l.pts[bi].distance_to(at) < 32.0: L.append([l.pts, bi])
		if L.is_empty(): return {}
		var pick: Array = L[randi() % L.size()]
		var pts: PackedVector3Array = pick[0]
		var i: int = pick[1]
		var s := 1 if randf() < 0.5 else -1
		# avanti lungo la galleria finche' non si trova un punto nascosto e mai calpestato: il primo, o a volte uno piu' in la'
		var q := Vector3.INF
		var gone := 0.0
		var road_at := 0
		while gone < 75.0:
			var f := gen.drop(pts[i], 9.0) + Vector3.UP * 1.4
			if not road.is_empty() and absf(f.y - road[road.size() - 1].y) > pts[i].distance_to(pts[i - s]) * 0.7: break      # un salto: a piedi non si passa
			road.append(f)
			if gone > 16.0 and pts[i].distance_to(at) < 62.0:
				var e := enemies.raiders.ground(f + Vector3.DOWN * 1.1)
				if e != Vector3.INF and not trodden(e, 12.0) and _hidden(e + Vector3.UP, tg, 15.0):
					q = e
					road_at = road.size()
					if randf() < 0.5: break
			if i + s < 0 or i + s >= pts.size(): break
			gone += pts[i].distance_to(pts[i + s])
			i += s
		if q == Vector3.INF: return {}
		road.resize(road_at)
		seats.append(q)
		for k in 9:
			var e := enemies.raiders.ground(q + Vector3(randf_range(-3, 3), 0.4, randf_range(-3, 3)))
			if e != Vector3.INF and seats.all(func(x): return x.distance_to(e) > 0.8) and _hidden(e + Vector3.UP, tg, 15.0): seats.append(e)
		way = road
		way.reverse()
	if seats.is_empty() or seats[0].distance_to(gen.start_pos) < Bal.MEET_SAFE or gen.water_at(seats[0]).x > 0.6: return {}
	way.insert(0, seats[0] + Vector3.UP * 1.4)
	way.append(at)
	return {"seats": seats, "way": way, "sure": true, "n": 0, "far": seats[0], "m": {"pos": seats[0], "side": 1.0 if randf() < 0.5 else -1.0, "sp": 0.0}}

## Alle spalle: vicino a un punto da cui il giocatore e' appena passato, risalendo le sue briciole.
func _behind(t: Array, tg: Array) -> PackedVector3Array:
	var tr: PackedVector3Array = _crumbs.get(t[0], PackedVector3Array())
	if tr.size() < 5: return PackedVector3Array()
	var i := randi_range(0, tr.size() - 4)
	var p := _lair(tr[i])
	if p == Vector3.INF or not _unseen(p, tg, 8.0, false): return PackedVector3Array()
	var way := PackedVector3Array([p])
	way.append_array(tr.slice(i))
	way.append(t[1])
	return way

## Dove appoggiare chi nasce vicino a q: di preferenza in una piega, se no sulla parete.
func _lair(q: Vector3) -> Vector3:
	var p := Vector3.INF
	var ns := gen.nooks_near(q, 9.0)
	if not ns.is_empty() and randf() < 0.75:
		var n: Array = ns[randi() % ns.size()]
		if raider_sees(n[1], q): p = n[0]
	if p == Vector3.INF:
		var e := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
		var w := gen.march(q, e, 9.0)
		if w < 0.0: return Vector3.INF
		p = q + e * w
	for k in 8: p += gen.normal(p, 0.5) * clampf(gen.sdf(p) + 0.32, -0.6, 0.6)
	if absf(gen.sdf(p) + 0.32) > 0.25 or p.distance_to(gen.start_pos) < Bal.MEET_SAFE or not enemies.light_on(p).is_empty(): return Vector3.INF
	return p

## Nessuno deve vederlo comparire: dietro la roccia, oppure alle spalle di tutti. "any" = accetta anche lontano in vista, se non c'e' di meglio.
func _unseen(p: Vector3, tg: Array, near: float, any: bool) -> bool:
	for o in tg:
		var v: Vector3 = p - o[1]
		if v.length() < near or Enemies.in_beam(p, o, 40.0): return false
		if v.normalized().dot(o[4]) > 0.1 and raider_sees(p, o[1]) and not (any and v.length() > 22.0): return false
	return true

func raider_sees(a: Vector3, b: Vector3) -> bool:
	return enemies.raiders.sees(a, b)

func _send(t: Array, way: PackedVector3Array, c: Dictionary) -> void:
	met += 1
	var p := way[0]
	var f := gen.danger(p.y)
	var n := {"pos": p, "n": gen.normal(p), "sp": [], "max": 0, "grow": 0.0, "mad": 0.0, "f": f, "hall": -1, "alert": 20.0, "wild": t[0], "age": 0.0, "way": way}
	enemies.nests.push_front(n)
	if c.kind == "raiders":
		c.queue = 0
		if enemies.raiders.ambush(p, 1 + int(randf() < 0.35 + f * 0.3) + int(randf() < f * 0.3), n): return
		c.queue = 2      # li' non si sta in piedi: al loro posto due ragni
		c.kind = "trickle"
	if c.kind == "zombies" and randf() < Bal.RAIDER_WAVE and enemies.raiders.ambush(p, clampi(Enemies.some((3.5 + f * 2.0) * Net.swarm), 1, 4), n):
		c.queue = 0
		c.erase("den")
		return
	if c.kind == "zombies":
		c.queue = 0
		var got := enemies.zombies.horde(p, clampi(Enemies.some((randf_range(3.0, 5.0) + f * 2.5) * Net.swarm), 1, maxi(1, stock(t[1]))), n, c.den.seats)
		n.sure = true      # strada gia' provata: la segue punto per punto, senza scorciatoie
		use_stock(t[1], got)
		c.erase("den")
		if got == 0: enemies.nests.erase(n)
		return
	# un branco sbuca da piu' punti, quattro per volta al massimo
	var k := mini(c.queue, randi_range(2, 4) if c.kind == "pack" else 2)
	k = clampi(stock(t[1]), 0, k)
	if c.has("men") and enemies.raiders.ambush(p, k, n):
		use_stock(t[1], k)
		c.queue -= k
		return
	for i in k: enemies._spawn(n)
	n["zone"] = t[1]
	use_stock(t[1], k)
	c.queue -= k

## I branchi in caccia seguono la preda; se la perdono del tutto spariscono.
func _follow(n: Dictionary, tg: Array, dt: float) -> void:
	n.age += dt
	var prey := []
	var near := 1e9
	for t in tg:
		if t[0] == n.wild: prey = t
	if prey.is_empty() and not tg.is_empty(): prey = tg[0]; n.wild = prey[0]
	if not prey.is_empty():
		n.pos = prey[1]
		# briciole: la scia allunga il percorso mentre la preda si sposta
		if n.way[n.way.size() - 1].distance_to(prey[1]) > 4.0:
			var w: PackedVector3Array = n.way
			w.append(prey[1])
			n.way = w
	for s in n.sp.duplicate():
		s.age += dt
		var d := 1e9
		for t in tg: d = minf(d, s.pos.distance_to(t[1]))
		# chi ha rinunciato torna sui suoi passi e sparisce appena nessuno lo vede; chi non ti ha mai trovato, idem
		var gone: bool = s.quit > 0.0 or (s.age > 40.0 and not s.met)
		if d > 75.0 or (gone and d > 6.0 and not _watched(s.pos + s.up * 0.4, tg)):
			enemies.fauna.release(s)
			n.sp.erase(s)
			enemies.sims.erase(s.id)
			if n.has("zone"): use_stock(n.zone, -1)      # se n'e' andato vivo: potra' tornare
	if n.sp.is_empty() and n.age > 1.0: enemies.nests.erase(n)

func _watched(p: Vector3, tg: Array) -> bool:
	for t in tg:
		var v: Vector3 = p - t[1]
		# da vicino basta che sia allo scoperto, da lontano deve anche essere davanti agli occhi
		if v.length() < 45.0 and (v.length() < 14.0 or v.normalized().dot(t[4]) > 0.1) and enemies.raiders.sees(p, t[1]): return true
	return false

## La stessa strada al contrario, per chi rinuncia.
func way_back(who: Dictionary, n: Dictionary, eye: Vector3) -> Vector3:
	var w: PackedVector3Array = n.way
	if who.has("esc"):
		if eye.distance_to(who.esc) > 2.5 and randf() > 0.01: return who.esc
		who.erase("esc")
	var i: int = mini(who.get("rb", mini(who.get("ri", 1), w.size() - 1)), w.size() - 1)
	if i > 0 and (eye.distance_to(w[i]) < 3.0 or enemies.raiders.sees(eye, w[i - 1])): i -= 1
	who["rb"] = i
	if i == 0 and eye.distance_to(w[0]) < 3.5:
		# arrivato dov'era nato ma ancora allo scoperto: cerca un angolo nascosto, o almeno lontano dalla preda
		var best := -1e9
		for k in 10:
			var d := Vector3(randf_range(-1, 1), randf_range(-0.5, 0.7), randf_range(-1, 1)).normalized()
			var l := gen.march(eye, d, 26.0)
			var q := eye + d * maxf(0.0, (l if l >= 0.0 else 26.0) - 1.0)
			var v := q.distance_to(n.pos) + (0.0 if enemies.raiders.sees(q, n.pos) else 40.0)
			if v > best: best = v; who["esc"] = q
		return who.esc
	return w[i]

## Prossimo punto del percorso per chi non vede la preda. "ri" avanza quando il punto e' raggiunto o quello dopo e' in vista.
func way_on(who: Dictionary, n: Dictionary, eye: Vector3) -> Vector3:
	var w: PackedVector3Array = n.way
	var i: int = who.get("ri", 1)
	if i < w.size() - 1 and (eye.distance_to(w[i]) < 3.0 or (not n.has("sure") or Vector2(eye.x - w[i].x, eye.z - w[i].z).length() < 6.0) and enemies.raiders.sees(eye, w[i + 1])): i += 1
	who["ri"] = i
	return w[mini(i, w.size() - 1)]

## Cio' che un ragno aveva addosso: di solito munizioni, a volte una batteria.
func spoils(s: Dictionary) -> void:
	var it := {}
	if randf() < Bal.DROP_AMMO:
		if randf() < 0.65: it["bullets"] = randi_range(4, 8) + s.size * 4
		else: it["shells"] = randi_range(2, 4) + s.size * 2
	if randf() < 0.05 + s.size * 0.05: it["battery"] = 1
	if randf() < 0.08 + s.size * 0.14: it["exotic"] = 1 + s.size / 2
	if it.is_empty(): return
	_bags[Net._next] = 120.0
	Net.drop_items(gen.drop(s.pos + s.up * 0.5, 80.0) + Vector3.UP * 0.03, it)

## Munizioni e batterie si raccolgono passandoci sopra. Vale per ogni giocatore, sul proprio PC.
func _pick_up() -> void:
	var p := game.player
	if p == null or not p.alive or p.frozen: return
	for id in Net.objs:
		var o: Dictionary = Net.objs[id]
		if o.kind != "drop" or _grab.has(id) or o.data.items.has("rope") or o.data.by != 0: continue
		if o.data.pos.distance_squared_to(p.global_position) < 2.6:
			_grab[id] = true
			Net.take(id)
