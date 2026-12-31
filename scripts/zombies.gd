class_name Zombies
extends Node3D
## Zombie: solo a piedi, senza armi. Vagano finche' non ti vedono o ti sentono, poi arrivano a braccia tese e colpiscono da vicino.
## Come gli esploratori nemici: simulati dall'host con gen.sdf(), corpi disegnati con Avatar. Non si arrampicano.

const BASE := 30000            ## i numeri da qui in su, nei pacchetti, sono zombie
const NONE := Vector3.INF
const GUARD := BASE + 5000      ## da qui in su sono guardiani: grossi, uguali per tutti
const COAT := Body.ZED
enum { IDLE, HUNT }

var game: Game
var enemies: Enemies
var gen: CaveGen
var men := {}                         ## id -> zombie (solo host)
var vis := {}                         ## id -> Avatar
var _seen := {}
var _moan := {}
var _acc := 0.0
var _next_id := BASE

func _ready() -> void:
	gen = game.gen
	if not Net.is_host(): return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([gen.seed_v, gen.level, "zombie"])
	var busy := enemies.raiders.groups.map(func(g): return g.nest.hall)      # dove gli esploratori sparano ai ragni non ci stanno
	var wide: Array[Dictionary] = gen.halls + gen.rooms
	for hi in wide.size():
		var H: Dictionary = wide[hi]
		var room := hi >= gen.halls.size()
		var f := gen.danger(H.pos.y)
		var odds: Vector2 = Bal.ZED_ROOMS if room else Bal.ZED_HALLS
		if rng.randf() > lerpf(odds.x, odds.y, f) or (not room and (hi in busy or hi == enemies.lair)): continue
		_pack(H.pos, H.r * 0.6, Enemies.some(rng.randf_range(1.0, 3.0 if room else 4.0 + f * 2.5) * Net.swarm), rng)
	# le case: chi ci abitava non se n'e' mai andato
	for h in gen.homes:
		if h.spots.is_empty() or rng.randf() > Bal.ZED_HOMES * Enemies.thin(): continue
		var left := maxi(1, Enemies.some(rng.randf_range(1.5, 1.5 + minf(h.spots.size(), 5.0)) * maxf(Net.swarm, Bal.MOB_FULL)))
		var from := rng.randi() % (h.spots.size() as int)
		for i in h.spots.size():
			if left <= 0: break
			var q: Vector3 = h.pos + (h.inv as Basis).inverse() * (h.spots[(from + i) % h.spots.size()] as Vector3)
			var p := enemies.raiders.ground(q + Vector3.UP * 0.3)
			if p == NONE or p.distance_to(gen.start_pos) < Bal.ZED_SAFE: continue
			var z := _rise(p, rng.randf() * TAU)
			z.lair = true
			z.house = h
			if h.has("borgo") and gen.borghi[h.borgo].posti > 0: _settle(z, h.borgo)      # le casette in galleria non fanno villaggio
			left -= 1
	if Net.swarm > 0.0:
		for i in gen.borghi.size():
			var at: Vector3 = gen.borghi[i].get("guardiano", NONE)
			if at == NONE: continue
			var p := enemies.raiders.ground(at + Vector3.UP * 0.3)
			if p == NONE: continue
			for id in men.keys():      # il posto e' suo
				if men[id].pos.distance_to(p) < 0.6:
					if men[id].has("borgo"): folk[men[id].borgo] -= 1
					men.erase(id)
			var z := _rise(p, 0.0)
			men.erase(z.id)
			z.id = GUARD + i
			men[z.id] = z
			z.hp = Bal.CHIEF_HP
			z.run = Bal.ZED_RUN.x
			z.lair = true
			z.chief = true
			_settle(z, i)
	for l in gen.links:
		if l.kind != "galleria": continue
		for i in range(4, l.pts.size(), 6):
			if rng.randf() < lerpf(Bal.ZED_TUNNELS.x, Bal.ZED_TUNNELS.y, gen.danger(l.pts[i].y)): _pack(l.pts[i], 1.2, Enemies.some(rng.randf_range(1.0, 3.0) * Net.swarm), rng)

var folk := {}                 ## villaggio -> zombie ancora in piedi, solo host
func _settle(z: Dictionary, i: int) -> void:
	z.borgo = i
	folk[i] = folk.get(i, 0) + 1

func _pack(c: Vector3, r: float, n: int, rng: RandomNumberGenerator) -> void:
	for k in n * 5:
		if n <= 0: return
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), 0, sin(a))
		if r > 3.0:      # sale: sparsi fino alle pareti e dentro le imboccature
			var l := gen.march(c, d, r * 2.2)
			r = maxf(r, 0.0 if l < 0.0 else l - 1.0)
		var q := c + d * r * sqrt(rng.randf())
		if gen.sdf(q) > -0.6: continue
		var p := enemies.raiders.ground(gen.drop(q, 60.0) + Vector3.UP * 0.3)
		if p == NONE or gen.water_at(p).x > 0.6 or p.distance_to(gen.start_pos) < Bal.ZED_SAFE or enemies.director._resting(p): continue
		_rise(p, a)
		n -= 1

func _rise(p: Vector3, yaw: float) -> Dictionary:
	var f := gen.danger(p.y)
	var roll := randf()
	var hp: float = Bal.ZED_HP[0 if roll < 0.4 - f * 0.2 else (1 if roll < 0.9 - f * 0.25 else 2)]
	var z := {"zed": true, "id": _next_id, "pos": p, "home": p, "yaw": yaw, "hp": hp, "sp": 0.0, "side": 1.0 if randf() < 0.5 else -1.0, "run": randf_range(Bal.ZED_RUN.x, Bal.ZED_RUN.y),
		"mood": IDLE, "who": 0, "last": p, "lost": 0.0, "eye": randf() * 0.4, "see": false, "cool": 0.0, "wind": 0.0, "stun": 0.0, "t": 0.0, "dir": Vector3.ZERO}
	_next_id += 1
	men[z.id] = z
	return z

## Orda mandata dal regista: arriva seguendo le tracce. Restituisce quanti ne sono nati.
func horde(p: Vector3, n: int, nest: Dictionary, seats := []) -> int:
	var out := 0
	for i in n:
		if i > 0 and not seats.is_empty() and i >= seats.size(): break      # uno per posto: mai fuori dai muri ne' in vista
		var g: Vector3 = seats[i] if i < seats.size() else enemies.raiders.ground(gen.drop(p + Vector3(randf_range(-1, 1), 0.4, randf_range(-1, 1)) * i * 0.6, 20.0) + Vector3.UP * 0.3)
		if g == NONE: continue
		var z := _rise(g, 0.0)
		z.mood = HUNT
		z.who = nest.wild
		z.last = nest.pos
		z.nest = nest
		out += 1
	return out

## Chi sta gia' attorno, non visto e dove nessuno e' ancora passato, sente la preda e si muove. Quanti.
func rouse(t: Array, tg: Array) -> int:
	var n := 0
	for id in men:
		var z: Dictionary = men[id]
		var v: Vector3 = z.pos - t[1]
		if z.mood != IDLE or z.has("chief") or absf(v.y) > 6.0 or v.length() > 45.0 or enemies.director.trodden(z.pos, 5.0) or not enemies.director._hidden(z.pos + Vector3.UP, tg, 8.0): continue
		z.mood = HUNT
		z.last = t[1]
		z.who = t[0]
		z.lost = 0.0
		n += 1
	return n

## Uno sparo li richiama.
func hear(p: Vector3, r := Bal.ZED_HEAR) -> void:
	for id in men:
		var z: Dictionary = men[id]
		if z.mood == IDLE and z.pos.distance_to(p) < r:
			z.mood = HUNT; z.last = p; z.who = 0; z.lost = 0.0

func _physics_process(dt: float) -> void:
	if not Net.is_host() or not Net.running: return
	_acc += dt
	if _acc < 0.1: return
	var tg := enemies._targets() + enemies.mates.as_targets()
	for id in men.keys():
		var z: Dictionary = men[id]
		var near := 1e9
		for t in tg: near = minf(near, z.pos.distance_to(t[1]))
		if near > 70.0:
			if z.has("nest"): men.erase(id)
			continue
		if not z.has("chief") and not enemies.raiders.vet(z):      # nato dove non si esce
			men.erase(id)
			if z.has("borgo"): _left(z.borgo)
			continue
		var was: Vector3 = z.pos
		_think(z, _acc, tg)
		if gen.sheltered(z.pos) and not gen.sheltered(was): z.pos = was; z.erase("ro")
		if z.has("nest") and z.lost > 30.0 and not enemies.director._watched(z.pos + Vector3.UP, tg): men.erase(id)      # orda persa: sparisce
	_acc = 0.0

func _think(z: Dictionary, dt: float, tg: Array) -> void:
	z.cool -= dt
	z.eye -= dt
	z.sp = 0.0
	if enemies.raiders.falling(z, dt): return
	if z.stun > 0.0:
		z.stun -= dt
		return
	var eye: Vector3 = z.pos + Vector3.UP * 1.5
	if z.eye <= 0.0:
		z.eye = randf_range(0.3, 0.5)
		z.see = false
		var bd := 40.0
		for t in tg:
			var d: float = eye.distance_to(t[1])
			# al buio ti notano solo da vicino, la torcia accesa ti tradisce
			if d < (bd if z.mood == HUNT else minf(bd, (Bal.ZED_SIGHT.y if t[2] else Bal.ZED_SIGHT.x) * (1.0 - Net.race(t[0]).fx.get("quiet", 0.0)))) and enemies.raiders.sees(eye, t[1]):
				bd = d; z.who = t[0]; z.see = true
		if z.see:
			if z.mood == IDLE: Net.send_effect("moan", [z.id])
			z.mood = HUNT
	var prey := []
	for t in tg: if t[0] == z.who: prey = t
	if z.wind > 0.0:
		# braccia gia' alzate: chi si sposta in tempo la scampa
		z.wind -= dt
		if z.wind > 0.0: return
		z.cool = Bal.ZED_COOL
		var contact:=not prey.is_empty() and _reach(z, prey, Bal.ZED_REACH + 0.35)
		Net.send_effect("zed_swing",[z.id,contact])
		if not contact: return
		if prey[0] <= -Mates.BASE: enemies.mates.hurt(-prey[0], Bal.ZED_DAMAGE)
		else: Net.hit_player(prey[0], "zombie", Bal.CHIEF_DMG if z.has("chief") else Bal.ZED_DAMAGE, z.pos + Vector3.UP * 1.2)
		return
	var goal: Vector3 = z.pos
	var speed := 0.0
	if z.mood == HUNT:
		if z.see and not prey.is_empty(): z.last = prey[1]; z.lost = 0.0; z.met = true
		else: z.lost += dt
		speed = z.run
		goal = z.last
		if not z.see:
			if z.has("nest") and not z.has("met"): goal = enemies.director.way_on(z, z.nest, eye)
			elif z.who > 0: goal = enemies.director.trail_to(z.who, eye, z.last)
			if z.lost > Bal.ZED_LOST and not z.has("nest"): z.mood = IDLE; z.who = 0; z.home = z.pos
		# anche se ti vede: da una finestra andrebbe dritto contro il muro
		if z.pos.distance_to(goal) > 2.2: goal = _way_out(z.pos, goal)
		if z.see and not prey.is_empty() and _reach(z, prey, Bal.ZED_REACH):
			speed = 0.0
			if z.cool <= 0.0: z.wind = Bal.ZED_WIND
	else:
		if z.has("house"): goal = _indoors(z, dt)
		elif not z.has("lair"):
			goal = Enemies.Ronda.next(enemies, z, dt, z.pos + Vector3.UP * 1.2, Enemies.Ronda.FLOOR)
			if goal == NONE: goal = z.pos
		z.t -= dt
		if (z.has("lair") and not z.has("house")) and z.t <= 0.0:      # il guardiano resta sul suo posto
			z.t = randf_range(2.0, 6.0)
			var a := randf() * TAU
			z.dir = Vector3.ZERO if randf() < 0.5 else (Vector3(cos(a), 0, sin(a)) if z.pos.distance_to(z.home) < (1.2 if z.has("lair") else 5.0) else z.home - z.pos)
		if z.has("lair") and not z.has("house"): goal = z.pos + z.dir
		speed = Bal.ZED_PACE
	var dir: Vector3 = goal - z.pos
	dir.y = 0.0
	if dir.length() > 0.05:
		z.yaw = lerp_angle(z.yaw, atan2(-dir.x, -dir.z), 0.4)
		dir = dir.normalized()
	if speed <= 0.0 or (z.mood == HUNT and Vector2(goal.x - z.pos.x, goal.z - z.pos.z).length() < 0.8): return
	var push := Vector3.ZERO
	for id in men:      # non si sovrappongono
		var v: Vector3 = z.pos - men[id].pos
		if id != z.id and v.length_squared() < 0.9: push += Vector3(v.x, 0, v.z).normalized() * 0.7 if v.length() > 0.05 else Vector3(z.side, 0, 0)
	if z.mood == HUNT or z.has("house"): enemies.raiders.go(z, goal, speed, dt, push)
	elif (dir + push).length() > 0.05: enemies.raiders._walk(z, (dir + push).normalized(), speed, dt)

## Chi abita una casa gira fra le sue stanze e quelle dello stesso villaggio, passando dalle porte.
func _indoors(z: Dictionary, dt: float) -> Vector3:
	z.t -= dt
	var g: Vector3 = z.get("ro", NONE)
	if g == NONE or z.t <= 0.0 or Vector2(g.x - z.pos.x, g.z - z.pos.z).length() < 0.9:
		var h: Dictionary = z.house
		if h.has("borgo") and randf() < 0.35:
			var near := gen.homes.filter(func(x): return x.get("borgo", -1) == h.borgo and not x.spots.is_empty() and absf(x.pos.y - h.pos.y) < 1.5 and x.pos.distance_to(h.pos) < 14.0)
			if not near.is_empty(): h = near[randi() % near.size()]
		g = h.pos + (h.inv as Basis).inverse() * (h.spots[randi() % (h.spots.size() as int)] as Vector3)
		if Vector2(g.x - z.pos.x, g.z - z.pos.z).length() < 1.2:      # una stanza sola: due passi avanti e indietro, o sulla soglia
			g += Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized() * randf_range(1.6, 3.0)
		z.ro = g
		z.t = randf_range(4.0, 9.0)
	return _way_out(z.pos, g)

## Dentro un villaggio si passa di stanza in stanza dalle porte: il prossimo punto verso g, o g stesso se non serve.
func _way_out(p: Vector3, g: Vector3) -> Vector3:
	for i: int in gen._hi.get(CaveGen.cell(p), []):
		var h: Dictionary = gen.homes[i]
		if not h.has("borgo") or h.passaggi.is_empty(): continue
		var here := _room(h, p)
		if not h.up.has(here): continue
		var to := _room(h, g)
		var b := (h.inv as Basis).inverse()
		# a ritroso non serve: si allarga la ricerca dalla stanza in cui sta, ricordando la prima porta
		var first := {here: here}
		var q: Array[Vector2i] = [here]
		var best := here
		var bd := 1e9
		while not q.is_empty():
			var c: Vector2i = q.pop_front()
			if c == to and h.up.has(c):
				best = c
				break
			if not h.up.has(c):      # una porta verso fuori: vince la piu' vicina alla preda
				var d := g.distance_to(h.pos + b * Homes.at(c))
				if d < bd:
					bd = d
					best = c
				continue
			for e: Array in h.passaggi:
				var n: Vector2i = e[1] if e[0] == c else (e[0] if e[1] == c else c)
				if first.has(n): continue
				first[n] = n if c == here else first[c]
				q.append(n)
		if best == here: return g
		var next := first[best] as Vector2i
		var door: Vector3 = h.pos + b * ((Homes.at(here) + Homes.at(next)) * 0.5)
		# il punto sta oltre la porta: chi arriva a meno di 0.8 m dalla meta si ferma
		var go := Vector3(door.x - p.x, 0, door.z - p.z)
		if go.length() > 0.45: return door + go.normalized()
		return h.pos + b * Homes.at(next)
	return g

static func _room(h: Dictionary, p: Vector3) -> Vector2i:
	var q: Vector3 = (h.inv as Basis) * (p - (h.pos as Vector3))
	if absf(q.y - 1.0) > 2.2: return Vector2i(-9, -9)
	return Vector2i(roundi(q.x / Homes.M), floori(-q.z / Homes.M))

## Il petto della preda e' a portata di mano.
func _reach(z: Dictionary, prey: Array, r: float) -> bool:
	var v: Vector3 = prey[1] - z.pos - Vector3.UP
	return Vector2(v.x, v.z).length() < r and v.y > -1.3 and v.y < 1.7 and enemies.raiders.sees(z.pos + Vector3.UP * 1.3, prey[1])

func _left(i: int) -> void:
	folk[i] -= 1
	if folk[i] == 0: Net.open_cache(Bal.CLEAR + i)

## Solo host.
func hurt(id: int, dmg: float, from: Vector3) -> void:
	if not men.has(id): return
	var z: Dictionary = men[id]
	z.hp -= dmg
	z.mood = HUNT
	z.lost = 0.0
	if not z.see:
		z.last = from
		z.who = enemies.nearest_to(from)
	if z.hp > 0.0:      # gli altri lo sentono; chi cade sul colpo non avvisa nessuno
		for o in men.values():
			if o.mood == IDLE and o.pos.distance_to(z.pos) < Bal.ANGRY_MATES: o.mood = HUNT; o.last = from; o.who = z.who; o.lost = 0.0
	var away: Vector3 = z.pos - from
	away.y = 0.0
	if z.hp > 0.0:
		z.stun = Bal.ZED_STUN * (0.4 if z.has("chief") else 1.0)
		z.wind = 0.0
		if away.length() > 0.05 and not z.has("fall"): enemies.raiders._walk(z, away.normalized(), clampf(dmg * 0.015, 0.2, 0.7), 1.0)
		return
	men.erase(id)
	Net.send_effect("zombie_die", [id])
	Net.send_effect("corpse", [z.pos, COAT, look_of(id), z.yaw, 60.0])
	if z.has("borgo"):
		_left(z.borgo)
	var it := {}
	if z.has("chief"): it["key"] = 1
	if randf() < 0.30: it["cloth"] = randi_range(1, 2)
	if randf() < 0.20: it["bullets"] = randi_range(4, 10)
	if randf() < 0.08: it["battery"] = 1
	if randf() < 0.08: it["bandage"] = 1
	if randf() < 0.03: it["pistol"] = 1
	if it.is_empty(): return
	if not z.has("chief"): enemies.director._bags[Net._next] = 120.0      # la chiave non sparisce
	Net.drop_items(z.pos + Vector3(0.4, 0.05, 0.3), it)

# ------------------------------------------------------------- rete e corpi

func packet(c: Vector3) -> PackedFloat32Array:
	var near := []
	for id in men:
		var d: float = men[id].pos.distance_squared_to(c)
		if d < 60.0 * 60.0: near.append([d, men[id]])
	near.sort_custom(func(a, b): return a[0] < b[0])
	var out := PackedFloat32Array()
	for n in near.slice(0, 12):
		var z: Dictionary = n[1]
		out.append_array([z.id, z.pos.x, z.pos.y, z.pos.z, z.yaw, 1.0 if z.wind > 0.0 else (2.0 if z.mood == IDLE else 0.0), z.sp, z.hp])
	return out

func see(a: PackedFloat32Array) -> void:
	var id := int(a[0])
	var s := [Vector3(a[1], a[2], a[3]), a[4], 0.0, 0, false, ["zed", "lunge", "calm"][int(a[5])], a[7], 0, PackedVector3Array(), a[6], Vector3.BACK]
	if not vis.has(id):
		var v := Avatar.new()
		v.ext = s
		v.zed = true
		v._hp = a[7]
		v.position = s[0]
		add_child(v)
		v.setup(id, COAT, "", look_of(id))
		if id >= GUARD: v.scale = Vector3.ONE * 1.1
		vis[id] = v
		_moan[id] = randf_range(1.0, 9.0)
	if s[5] == "lunge" and vis[id].ext[5] != "lunge":      # alza il braccio: si sente prima del colpo
		Sfx.voice("z%d" % id, "zombie_attack", s[0] + Vector3.UP * 1.5, -3.0, 28.0, 0.86 if id >= GUARD else 1.0)
		_moan[id] = maxf(_moan[id], 3.0)
	vis[id].ext = s
	vis[id].apply(s)
	_seen[id] = 0.0

## Lo stesso corpo per tutti i giocatori.
static func look_of(id: int) -> int:
	return 2 if id >= GUARD else id * 3 % Body.NAMES.size()

func moan(id: int, loud := 0.0) -> void:
	if not vis.has(id): return
	# tranquillo: un respiro. Chi ha visto qualcuno richiama gli altri, come prima
	if loud <= 0.0 and vis[id].ext[5] == "calm" and Sfx.idle("z%d" % id, "zombie_idle", vis[id].position + Vector3.UP * 1.5, -8.5, Sfx.IDLE_FAR, 0.86 if id >= GUARD else 1.0): return
	Sfx.at("ferita",vis[id].position+Vector3.UP*1.5,-13.+loud,randf_range(.53,.66))

func gone(id: int) -> void:
	if not vis.has(id): return
	vis[id].queue_free()
	vis.erase(id)
	_seen.erase(id)
	_moan.erase(id)

func _process(dt: float) -> void:
	for id in _seen.keys():
		_seen[id] += dt
		_moan[id] -= dt
		if _moan[id] <= 0.0:
			_moan[id] = randf_range(5.0, 14.0)
			moan(id)
		if _seen[id] > 1.0: gone(id)
