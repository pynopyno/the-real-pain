class_name Raiders
extends Node3D
## Esploratori nemici. Li si trova gia' in mezzo a una sparatoria coi mutanti: si sentono da lontano.
## Finiti i mostri, se vedono qualcuno decidono: accanirsi, attaccare o scappare.
## Come i ragni: simulati dall'host solo con gen.sdf(), corpi disegnati con Avatar.

const BASE := 10000            ## i numeri da qui in su, nei pacchetti, sono esploratori
const NONE := Vector3.INF
enum { CALM, HUNT, FIGHT, RUN }

var game: Game
var enemies: Enemies
var gen: CaveGen
var groups: Array[Dictionary] = []    ## {men, mood, quiet, awake, lost}
var men := {}                         ## id -> esploratore (solo host)
var vis := {}                         ## id -> Avatar
var _seen := {}
var _acc := 0.0
var _next_id := BASE
var nav: Nav

func _ready() -> void:
	gen = game.gen
	nav = Nav.new(self)
	if Net.is_host(): nav.start()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([gen.seed_v, gen.level, "esploratori"])
	for nest in enemies.nests:
		if nest.hall < 0: continue
		if gen.halls[nest.hall].band < 2 or rng.randf() > lerpf(Bal.RAIDER_GROUPS.x, Bal.RAIDER_GROUPS.y, nest.f) * Net.swarm: continue
		var H: Dictionary = gen.halls[nest.hall]
		var gr := {"men": [], "mood": CALM, "quiet": 0.0, "awake": false, "lost": 0.0, "nest": nest}
		var want := 1 + int(rng.randf() < 0.55) + int(rng.randf() < 0.25 * nest.f)
		for k in 14:
			if gr.men.size() >= want: break
			var a := rng.randf() * TAU
			var c: Vector3 = H.pos + Vector3(cos(a), 0, sin(a)) * H.r * rng.randf_range(0.1, 0.65)
			var wpn := arm(rng.randf())
			if not gr.men.is_empty() and rng.randf() < Bal.SHAMAN * 1.6: wpn = "staff"      # sta dietro a qualcuno
			if gen.sdf(c) > -1.0: continue
			var p := ground(gen.drop(c, H.r * 2.5) + Vector3.UP * 0.3)
			if p == NONE or gen.water_at(p).x > 0.6: continue
			_man_at(gr, p, a, wpn)
		if not gr.men.is_empty(): groups.append(gr)

func _exit_tree() -> void:
	nav.stop()

## Il grosso della sfida sono loro: gruppi in pattuglia per tutta la rete, al posto dei mostri piu' vicini.
## Il totale non cambia, quindi vale la difficolta' scelta. Solo host, dopo che ragni e zombie sono al loro posto.
func settle() -> void:
	var pool := []
	for n in enemies.nests:
		if n.has("tiny"): continue
		for s in n.sp: if not s.get("species", 0) in [6, 7, 8]: pool.append([s.pos, s, null])
	for z in enemies.zombies.men.values():
		if not z.has("lair") or z.has("house"): pool.append([z.pos, null, z])
	var left := Enemies.some((enemies.sims.size() + enemies.zombies.men.size() + men.size()) * Bal.RAIDER_SHARE) - men.size()
	var spots := PackedVector3Array()
	for H in gen.halls.slice(1) + gen.rooms: for k in 3: spots.append(H.pos + Vector3(randf_range(-0.6, 0.6), 0, randf_range(-0.6, 0.6)) * H.r)
	for l in gen.links: for q: Vector3 in l.pts: spots.append(q)
	var order := range(spots.size())
	order.shuffle()
	for far: float in [Bal.RAIDER_APART, Bal.RAIDER_APART * 0.5]:      # se i posti larghi non bastano si stringono
		for i: int in order:
			if left <= 0: return
			var q := spots[i]
			if q.distance_to(gen.start_pos) < Bal.ZED_SAFE + 20.0 or gen.sheltered(q) or gen.sdf(q) > -0.8: continue
			if enemies.lair >= 0 and q.distance_to(gen.halls[enemies.lair].pos) < gen.halls[enemies.lair].r + 8.0: continue
			if groups.any(func(g): return g.men[0].pos.distance_to(q) < far): continue
			var c := gen.drop(q, 40.0)
			if gen.water_at(c).x > 0.6 or gen.in_cove(c) >= 0 or gen.near_opening(c): continue
			var gr := {"men": [], "mood": CALM, "quiet": 0.0, "awake": false, "lost": 0.0, "nest": {"pos": c + Vector3.UP, "n": Vector3.UP, "sp": [], "max": 0, "grow": 0.0, "mad": 0.0, "f": gen.danger(c.y), "hall": -1, "alert": 0.0, "patrol": true}}
			var yaw := randf() * TAU
			for k in mini(left, randi_range(2, 4)):
				var p := ground(gen.drop(c + Vector3(randf_range(-1, 1), 0.6, randf_range(-1, 1)) * minf(k, 2.0), 20.0) + Vector3.UP * 0.3)
				if p != NONE: _man_at(gr, p, yaw, "staff" if k > 0 and randf() < Bal.SHAMAN * 1.6 else arm(randf()))
			if gr.men.is_empty(): continue
			groups.append(gr)
			left -= gr.men.size()
			for m in gr.men: _instead(pool, m.pos)

func _instead(pool: Array, p: Vector3) -> void:
	var b := -1
	for i in pool.size(): if b < 0 or pool[i][0].distance_squared_to(p) < pool[b][0].distance_squared_to(p): b = i
	if b < 0: return
	var x: Array = pool.pop_at(b)
	if x[1] != null:
		x[1].nest.sp.erase(x[1])
		x[1].nest.max -= 1
		enemies.sims.erase(x[1].id)
	else:
		if x[2].has("borgo"): enemies.zombies.folk[x[2].borgo] -= 1
		enemies.zombies.men.erase(x[2].id)

const ARMS: Array[String] = ["pistol", "shotgun", "staff", "bow", "crossbow"]      ## nell'ordine in cui viaggiano nei pacchetti
static func arm(r: float) -> String:
	var all := 0.0
	for k in Bal.RAIDER_ARMS: all += Bal.RAIDER_ARMS[k]
	r *= all
	for k: String in Bal.RAIDER_ARMS:
		r -= Bal.RAIDER_ARMS[k]
		if r < 0.0: return k
	return "pistol"

func _man_at(gr: Dictionary, p: Vector3, yaw: float, wpn: String) -> void:
	var m := {"id": _next_id, "pos": p, "yaw": yaw, "pitch": 0.0, "hp": Bal.SHAMAN_HP if wpn == "staff" else Bal.RAIDER_HP, "wind": 0.0, "heal": 0.0, "wpn": wpn, "g": gr, "gun": randf_range(0.3, 1.5), "sp": 0.0, "side": 1.0 if randf() < 0.5 else -1.0, "aim": 0.0, "t": 0.0,
		"mag": Bal.RAIDER_MAG.get(wpn, 0), "load": 0.0, "bands": 1 + int(randf() < 0.4), "patch": 0.0, "ward": 0.0, "shell": 0.0, "draw": 0.0, "think": 0.0}
	_next_id += 1
	gr.men.append(m)
	men[m.id] = m

## Pattuglia mandata dal regista contro un giocatore. Falso se li' non si sta in piedi.
func ambush(p: Vector3, n: int, nest: Dictionary) -> bool:
	var gr := {"men": [], "mood": HUNT, "quiet": 9.0, "awake": true, "lost": 0.0, "nest": nest, "wild": true}
	for i in n:
		var g := ground(gen.drop(p + Vector3(randf_range(-1, 1), 0.5, randf_range(-1, 1)) * i, 20.0) + Vector3.UP * 0.3)
		if g != NONE: _man_at(gr, g, 0.0, "staff" if i > 0 and randf() < Bal.SHAMAN else arm(randf()))
	if gr.men.is_empty(): return false
	for m in gr.men: m.last = nest.pos
	groups.append(gr)
	return true

## Pavimento calpestabile sotto un punto all'altezza dei piedi, o NONE (muro, soffitto basso, strapiombo).
func ground(p: Vector3) -> Vector3:
	var q := p + Vector3.UP * 1.1
	if gen.sdf(q) > -0.32: return NONE
	var y := 0.0
	while y < 2.3:
		var d := gen.sdf(q + Vector3.DOWN * y)
		if d > -0.03: break
		y += clampf(-d * 0.6, 0.05, 0.3)
	if y >= 2.3: return NONE
	var g := q + Vector3.DOWN * y
	if gen.sdf(g + Vector3.UP * 1.55) > -0.12: return NONE
	return g

func as_targets() -> Array:
	var out := []
	for g in groups:
		if g.awake:
			for m in g.men: out.append([-m.id, m.pos + Vector3.UP * 1.0, true, false, Enemies.aim_dir(m.yaw, m.pitch)])
	return out

func sees(a: Vector3, b: Vector3) -> bool:
	var l := a.distance_to(b)
	var t := gen.march(a, (b - a) / maxf(l, 0.01), l - 0.4)
	return t < 0.0

func _physics_process(dt: float) -> void:
	if not Net.is_host() or not Net.running: return
	_acc += dt
	if _acc < 0.1: return
	var tg := enemies._targets() + enemies.mates.as_targets()
	var ears := enemies._targets().map(func(t): return t[1])
	for g in groups.duplicate():
		_group(g, _acc, tg)
		if not g.has("talk"): g.talk = Chiacchiere.new(_say, _hush)
		g.talk.tick(_acc, g, ears)
		if g.has("wild") and (g.men.is_empty() or not g.awake or g.lost > 25.0):      # pattuglia persa: sparisce
			g.talk.stop()
			for m in g.men: men.erase(m.id)
			groups.erase(g)
	_acc = 0.0

func _say(id: int, key: String, take: int, pitch: float, db: float, far: float) -> void: Net.send_effect("npc_say", [id, key, take, pitch, db, far])
func _hush(id: int) -> void: Net.send_effect("npc_hush", [id])

## Uno sparo li' vicino: smettono di chiacchierare.
func heard(p: Vector3) -> void:
	for g in groups:
		if g.awake and g.has("talk") and not g.men.is_empty() and g.men[0].pos.distance_to(p) < 45.0: g.talk.still = 6.0

func _group(g: Dictionary, dt: float, tg: Array) -> void:
	if g.men.is_empty(): return
	var c: Vector3 = g.men[0].pos
	var near := 1e9
	for t in tg: near = minf(near, c.distance_to(t[1]))
	if not g.awake:
		if near > Bal.RAIDER_WAKE: return
		# comincia la sparatoria: la tana si scaglia su di loro
		g.awake = true
		g.nest.mad = 45.0
		while not g.nest.has("patrol") and g.nest.sp.size() < mini(6, g.nest.max + g.men.size()): enemies._spawn(g.nest)
	elif near > Bal.RAIDER_WAKE * 1.5:
		g.awake = false
		g.mood = CALM
		return
	# mostri vicini?
	var beast := false
	for m in g.men:
		m.foe = {}
		var bd := 24.0
		for n in enemies.nests:
			for s in n.sp:
				var d: float = s.pos.distance_to(m.pos)
				if d < bd: bd = d; m.foe = s
		if not m.foe.is_empty(): beast = true
	g.quiet = 0.0 if beast else g.quiet + dt
	# finiti i mostri, chi vede un esploratore decide cosa farne
	var seen := false
	for m in g.men:
		m.prey = []
		var bd := 50.0
		for t in tg:
			var d: float = m.pos.distance_to(t[1])
			# al buio ti vedono solo da vicino, o se finisci nel loro fascio; la tua torcia accesa ti tradisce
			var lit: bool = t[2] or g.get("spot", 0.0) > 0.0 or Enemies.in_beam(t[1], [0, m.pos + Vector3.UP * 1.3, true, false, Enemies.aim_dir(m.yaw, m.pitch)], 40.0)
			if d < (bd if lit else minf(bd, 20.0)) and sees(m.pos + Vector3.UP * 1.5, t[1]): bd = d; m.prey = t
		if not m.prey.is_empty(): seen = true
	g.spot = g.get("spot", 0.0) - dt
	g.lost = 0.0 if seen else g.lost + dt
	if g.lost > 15.0 and not g.has("wild"): g.mood = CALM
	if g.has("wild") and not seen:
		for m in g.men: m.last = enemies.director.way_on(m, g.nest, m.pos + Vector3.UP * 1.3)      # la pattuglia segue le tue tracce
	if g.mood == CALM and seen and g.quiet > 2.0:
		var r := randf()
		g.mood = HUNT if r < Bal.RAIDER_MOODS.x else (FIGHT if r < Bal.RAIDER_MOODS.x + Bal.RAIDER_MOODS.y else RUN)
	if seen and g.mood != CALM:      # si avvisano fra loro
		var spot: Array = g.men.filter(func(m): return not m.prey.is_empty())[0].prey
		for m in g.men: if m.prey.is_empty(): m.last = spot[1]; m.who = spot[0]
	for m in g.men.duplicate():
		if vet(m):
			var was: Vector3 = m.pos
			_man(m, g, dt, tg)
			if gen.sheltered(m.pos) and not gen.sheltered(was): m.pos = was; m.erase("ro")
		else: _drop_man(m)

func _drop_man(m: Dictionary) -> void:
	men.erase(m.id)
	m.g.men.erase(m)

## Chi e' nato su una sporgenza scende subito dove si cammina. Falso: di li' non esce nessuno, va tolto.
func vet(m: Dictionary) -> bool:
	if m.has("vetted"): return true
	if not m.has("vet"):
		m.vet = nav.check(m.pos)
		m.vet_at = m.pos
		return true
	for t in enemies._targets():      # con la preda accanto non se ne va: prima si combatte
		if m.pos.distance_to(t[1]) < 4.0: return true
	var r := nav.take(m.vet)
	if r.is_empty(): return true
	m.vetted = true
	if r.ok or m.pos.distance_to(m.vet_at) > 3.0: return true
	if r.to == NONE: return enemies.director._watched(m.pos + Vector3.UP, enemies._targets())      # sotto gli occhi di qualcuno non si sparisce
	if m.has("lair"): return true      # dalle case si salta giu' quando serve
	m.fall = r.to
	return true

# ------------------------------------------------------------- muoversi

## Verso una meta anche lontana: dritto finche' si va avanti; se ci si ferma si chiede la strada e la si segue passo per passo, saltando giu' dove serve.
func go(m: Dictionary, goal: Vector3, sp: float, dt: float, push := Vector3.ZERO) -> void:
	if falling(m, dt): return
	m.n_cd = m.get("n_cd", 0.0) - dt
	if m.has("n_ask"):
		var r := nav.take(m.n_ask)
		if not r.is_empty():
			m.erase("n_ask")
			m.n_cd = 1.5 if r.ok else 4.0
			if r.way.is_empty(): m.erase("n_way")
			else:
				m.n_way = r.way
				m.n_i = 0
				m.n_to = m.n_goal
	if m.has("n_way"):
		if goal.distance_to(m.n_to) > 3.0 and m.n_cd <= 0.0 and not m.has("n_ask"): _ask_way(m, goal)
		if _follow(m, sp, dt): return
		m.erase("n_way")
		m.erase("n_best")
	var flat := Vector3(goal.x - m.pos.x, 0, goal.z - m.pos.z)
	if flat.length() > 0.1: _walk(m, (flat.normalized() + push).normalized() if (flat.normalized() + push).length() > 0.05 else flat.normalized(), sp, dt)
	# si avvicina? altrimenti e' uno spigolo, un muro o un salto
	var d := Nav._far(m.pos, goal)
	if not m.has("n_best") or m.n_goal2.distance_to(goal) > 3.0 or d < m.n_best - 0.4:
		m.n_best = d
		m.n_goal2 = goal
		m.n_t = 0.0
	else: m.n_t += dt
	if m.n_t > 0.6 and d > 1.2 and m.n_cd <= 0.0 and not m.has("n_ask"): _ask_way(m, goal)

func _ask_way(m: Dictionary, goal: Vector3) -> void:
	m.n_goal = goal
	m.n_ask = nav.ask(m.pos, goal)

## Un tratto della strada. Falso quando e' finita.
func _follow(m: Dictionary, sp: float, dt: float) -> bool:
	var left := sp * dt
	while left > 0.0:
		if m.n_i >= m.n_way.size(): return false
		var n: Array = m.n_way[m.n_i]
		var to: Vector3 = n[0]
		if n[1]:
			m.fall = to
			m.n_i += 1
			return true
		var v := Vector3(to.x - m.pos.x, 0, to.z - m.pos.z)
		if v.length() > 2.5 or absf(to.y - m.pos.y) > 2.0: return false      # spinto fuori strada
		var fo := gen.foam_near(m.pos + Vector3.UP + v.normalized() * 0.8, 0.6) if not gen.foams.is_empty() else 0
		if fo != 0:
			Net.hit_foam(fo, 40.0 * dt)
			return true
		var k := minf(1.0, left / maxf(v.length(), 0.01))
		m.pos = m.pos.lerp(to, k)      # fra due caselle il passaggio e' gia' provato
		var g := ground(m.pos)
		if g != NONE and absf(g.y - m.pos.y) < 0.6: m.pos = g
		m.sp = sp
		left -= v.length()
		if k >= 1.0: m.n_i += 1
	return true

## Un salto giu' in corso, o un gradone da salire: prima fuori dal bordo, poi in basso.
func falling(m: Dictionary, dt: float) -> bool:
	if not m.has("fall"): return false
	var to: Vector3 = m.fall
	if not m.has("fall_v") and to.y > m.pos.y + 0.3:      # si issa: prima su, poi avanti
		m.pos.y = minf(to.y, m.pos.y + 2.4 * dt)
		return true
	var v := Vector2(to.x - m.pos.x, to.z - m.pos.z)
	var s := v.limit_length(5.0 * dt)
	m.pos.x += s.x
	m.pos.z += s.y
	if v.length() > 0.5: return true
	m.fall_v = m.get("fall_v", 1.0) + Bal.GRAVITY * dt
	m.pos.y = maxf(to.y, m.pos.y - m.fall_v * dt)
	if m.pos.y > to.y + 0.02: return true
	m.pos = to
	m.erase("fall")
	m.erase("fall_v")
	return false

## Un posto a pochi passi dove q non vede: per ricaricare e fasciarsi. NONE se non c'e'.
func _cover(m: Dictionary, q: Vector3) -> Vector3:
	var best := NONE
	var bd := 1e9
	for i in 14:
		var a := i * 2.4
		var r := 1.8 + i * 0.6
		var g := ground(m.pos + Vector3(cos(a) * r, 0.5, sin(a) * r))
		if g == NONE or gen.water_at(g).x > 0.6: continue
		var d: float = g.distance_to(m.pos) + maxf(0.0, m.pos.distance_to(q) - g.distance_to(q)) * 1.5      # non verso il nemico
		if d >= bd or sees(g + Vector3.UP * 1.3, q) or not sees(m.pos + Vector3.UP * 1.1, g + Vector3.UP * 1.1): continue
		bd = d
		best = g
	return best

## Ferito: si ripara, si ferma e si fascia. Vero se in questo istante pensa a questo.
func _mend_self(m: Dictionary, q: Vector3, eye: Vector3, dt: float) -> bool:
	if m.patch > 0.0:
		m.patch -= dt
		if m.patch <= 0.0:
			m.bands -= 1
			m.hp = minf(_full(m), m.hp + Bal.RAIDER_PATCH_HP)
			m.erase("hide")
		return true
	if m.bands <= 0 or m.hp > _full(m) * Bal.RAIDER_HURT:
		m.bare = 0.0
		return false
	m.bare = m.get("bare", 0.0) + dt if not m.has("hide") else 0.0      # niente ripari: dopo un po' si fascia dov'e'
	var hidden := q == NONE or not sees(eye, q)
	if hidden or eye.distance_to(q) > 22.0 or (m.bare > 3.0 and eye.distance_to(q) > 6.0) or (m.has("hide") and m.pos.distance_to(m.hide) < 0.8):
		m.patch = Bal.RAIDER_PATCH
		Net.send_effect("patch", [m.id])
		return true
	return false

static func _full(m: Dictionary) -> float:
	return Bal.SHAMAN_HP if m.wpn == "staff" else Bal.RAIDER_HP

func _man(m: Dictionary, g: Dictionary, dt: float, tg: Array) -> void:
	m.gun -= dt
	m.t -= dt
	m.think -= dt
	m.shell -= dt
	if m.shell <= 0.0: m.ward = 0.0
	if falling(m, dt): return
	if m.wpn == "staff": _shaman(m, g, dt)
	if m.load > 0.0:
		m.load -= dt
		if m.load <= 0.0: m.mag = Bal.RAIDER_MAG[m.wpn]
	var W: Dictionary = Bal.FOE_GUNS.get(m.wpn, Bal.FOE_GUNS.pistol)
	var eye: Vector3 = m.pos + Vector3.UP * 1.5
	var dir := Vector3.ZERO
	var sp := 0.0
	var look := NONE
	var aimed: bool = m.gun <= 0.0 and m.load <= 0.0 and m.patch <= 0.0 and m.wpn != "staff"
	var arrow: bool = m.wpn in Bal.RAIDER_ARROW
	var goal := NONE      # meta da raggiungere con giudizio; altrimenti si va solo verso dir
	if not m.foe.is_empty() and (g.mood == CALM or m.pos.distance_to(m.foe.pos) < 9.0):
		# mutanti: spara arretrando
		var q: Vector3 = m.foe.pos
		look = q
		var d := eye.distance_to(q)
		if d < 7.0: dir = m.pos - q; sp = Bal.RAIDER_WALK * 1.3
		if aimed and sees(eye, q):
			_spend(m, randf_range(0.7, 1.3) if m.wpn == "pistol" else randf_range(1.2, 1.9))
			var hit := randf() < (Bal.RAIDER_HIT.x if d < Bal.RAIDER_NEAR else Bal.RAIDER_HIT.y)
			var bite: float = Bal.RAIDER_ARROW[m.wpn] * 1.6 if arrow else _power(W, d)
			if arrow: Net.send_effect("hex", [eye + (q - eye).normalized() * 0.6, q, 2, 0.0])
			else: _bang(m, eye, q, hit)
			if hit:
				Net.send_effect("felt", ["spider", m.foe.id, q, (q - eye).normalized(), clampf(bite / 45.0, 0.4, 1.3)])
				enemies._on_struck("spider", m.foe.id, bite, eye)
	elif g.mood != CALM:
		var T: Array = m.prey
		if not T.is_empty(): m.last = T[1]; m.who = T[0]
		elif m.get("who", 0) > 0 and not g.has("wild"): m.last = enemies.director.trail_to(m.who, eye, m.get("last", m.pos))
		var q: Vector3 = m.get("last", m.pos)
		var d := eye.distance_to(q)
		look = q
		var mood: int = RUN if m.hp < 35.0 and m.bands <= 0 and not g.men.any(func(x): return x.wpn == "staff" and x != m) else g.mood
		var mending := mood != RUN and _mend_self(m, T[1] if not T.is_empty() else NONE, eye, dt)
		var side: Vector3 = (q - m.pos).cross(Vector3.UP).normalized() * m.side
		if m.t <= 0.0: m.t = randf_range(1.0, 2.6); m.side = -m.side
		var best: float = {"shotgun": 6.0, "staff": 14.0, "bow": 15.0, "crossbow": 16.0}.get(m.wpn, 11.0)
		# ferito o scarico, si toglie di mezzo
		var shy: bool = mood != RUN and not T.is_empty() and (m.load > 0.0 or m.hp < _full(m) * Bal.RAIDER_HURT and m.bands > 0)
		if shy and m.think <= 0.0:
			m.think = 1.2
			var c := _cover(m, q)
			if c != NONE: m.hide = c
		elif not shy and mood != RUN and m.load <= 0.0 and m.patch <= 0.0: m.erase("hide")
		if mending: sp = 0.0
		elif m.has("hide") and mood != RUN:
			goal = m.hide
			if m.pos.distance_to(goal) > 0.5: sp = Bal.RAIDER_RUN
		else: match mood:
			HUNT:
				# si accanisce: ti viene addosso e ti insegue anche quando sparisci
				if d > best or T.is_empty(): goal = q; sp = Bal.RAIDER_RUN
				else: dir = side; sp = Bal.RAIDER_WALK
			FIGHT:
				if d < best: dir = m.pos - q + side * 3.0; sp = Bal.RAIDER_WALK
				elif d > best + 9.0 or T.is_empty(): goal = q; sp = Bal.RAIDER_WALK * 1.3
				else: dir = side; sp = Bal.RAIDER_WALK * 0.7
			RUN:
				if d < 55.0:
					# scappa dentro una galleria e la percorre; se non ha via d'uscita si volta e combatte
					var e := _way_out(m, q)
					if e != NONE: dir = e - m.pos; sp = Bal.RAIDER_RUN
					elif d < 25.0 and m.hp >= 35.0: g.mood = FIGHT
					else: dir = m.pos - q; sp = Bal.RAIDER_RUN
				look = NONE
		m.aim = m.aim + dt if not T.is_empty() else minf(m.aim, 0.0)
		if m.wind > 0.0: sp = 0.0      # lancia da fermo
		if m.draw > 0.0:
			# arco o balestra gia' puntati: parte dove sei adesso, chi si sposta la scampa
			m.draw -= dt
			sp = 0.0
			if m.draw <= 0.0 and not T.is_empty() and sees(eye, q):
				_spend(m, randf_range(0.6, 1.2))
				var a := eye + (q - eye).normalized() * 0.6
				var off := Vector3(randf_range(-1, 1), randf_range(-0.6, 0.6), randf_range(-1, 1)) * d * 0.035
				Net.send_effect("hex", [a, q + off + (q - a).normalized() * 6.0, 2, Bal.RAIDER_ARROW[m.wpn]])
				if T[0] <= -Mates.BASE and randf() < 0.5: enemies.mates.hurt(-T[0], Bal.RAIDER_ARROW[m.wpn])
		elif arrow and mood != RUN and m.aim > 0.6 and aimed and not T.is_empty() and d < 32.0:
			m.draw = Bal.RAIDER_DRAW
			Net.send_effect("draw", [m.id])
		elif not arrow and mood != RUN and m.aim > 0.9 and aimed and d < (W.far if m.wpn == "shotgun" else 55.0):
			_spend(m, randf_range(1.3, 2.2) if m.wpn == "pistol" else randf_range(2.2, 3.2))
			var hit := randf() < (Bal.RAIDER_HIT.x if d < Bal.RAIDER_NEAR else Bal.RAIDER_HIT.y)
			_bang(m, eye, q, hit)
			if hit and T[0] <= -Mates.BASE: enemies.mates.hurt(-T[0], _power(W, d) * Bal.RAIDER_DAMAGE * (Bal.RAIDER_PUMP if m.wpn == "shotgun" else 1.0))
			elif hit: Net.hit_player(T[0], "bullet", _power(W, d) * Bal.RAIDER_DAMAGE * (Bal.RAIDER_PUMP if m.wpn == "shotgun" else 1.0), eye)
	elif _mend_self(m, NONE, eye, dt): sp = 0.0      # a cose fatte si rimette in sesto
	else:
		# nessuno in vista: pattugliano, il primo sceglie la strada e gli altri gli stanno dietro
		sp = Bal.RAIDER_WALK * 0.8
		var i: int = g.men.find(m)
		if i == 0: goal = Enemies.Ronda.next(enemies, m, dt, m.pos + Vector3.UP * 1.2, Enemies.Ronda.FLOOR)
		else:
			var a: Dictionary = g.men[0]
			goal = a.pos - Enemies.aim_dir(a.yaw, 0.0) * 1.8 * i + Vector3.RIGHT.rotated(Vector3.UP, a.yaw) * m.side * 1.2
			if m.pos.distance_to(goal) < 0.7: goal = NONE
			elif m.pos.distance_to(goal) > 6.0: sp = Bal.RAIDER_RUN * 0.8
	dir.y = 0.0
	m.sp = 0.0
	if goal != NONE and sp > 0.0:
		var was: Vector3 = m.pos
		go(m, goal, sp, dt)
		dir = m.pos - was
	elif sp > 0.0 and dir.length() > 0.1: _walk(m, dir.normalized(), sp, dt)
	var f: Vector3 = look - eye if look != NONE else dir
	if Vector2(f.x, f.z).length() > 0.05:
		m.yaw = lerp_angle(m.yaw, atan2(-f.x, -f.z), 0.45)
		m.pitch = atan2(f.y, Vector2(f.x, f.z).length()) if look != NONE else 0.0

## Un colpo in meno; finito il caricatore si ricarica.
func _spend(m: Dictionary, wait: float) -> void:
	m.gun = wait
	m.mag -= 1
	if m.mag > 0: return
	m.load = Bal.RAIDER_LOAD[m.wpn]
	m.think = 0.0
	Net.send_effect("reload", [m.id])

## Lo sciamano: prima un bagliore, poi l'incantesimo verso dove sei in quel momento. Fra un lancio e l'altro cura i suoi.
func _shaman(m: Dictionary, g: Dictionary, dt: float) -> void:
	var eye: Vector3 = m.pos + Vector3.UP * 1.5
	var foe: Dictionary = m.foe
	var T: Array = m.prey
	m.heal -= dt
	if m.wind > 0.0:
		m.wind -= dt
		if m.wind > 0.0: return
		var q := NONE
		if not T.is_empty(): q = T[1]
		elif not foe.is_empty(): q = foe.pos
		if q == NONE or eye.distance_to(q) > Bal.HEX_REACH + 2.0 or not sees(eye, q): return
		if m.spell == 2:      # frana: tutto cio' che ha davanti
			Net.send_effect("landslide", [eye, (q - eye).normalized()])
			if not T.is_empty() and T[0] <= -Mates.BASE: enemies.mates.hurt(-T[0], Bal.HEX_SLIDE.y)
			if T.is_empty(): enemies._on_struck("spider", foe.id, Bal.HEX_SLIDE.y * 2.0, eye)
			return
		var a := eye + (q - eye).normalized() * 0.7
		Net.send_effect("hex", [a, q + (q - a).normalized() * 3.0 if foe.is_empty() or not T.is_empty() else q, m.spell])
		if T.is_empty():
			Net.send_effect("felt",["spider",foe.id,q,(q-eye).normalized(),0.85])
			enemies._on_struck("spider", foe.id, Bal.HEX_DMG[0] * 1.6, eye)
		elif T[0] <= -Mates.BASE and randf() < 0.6: enemies.mates.hurt(-T[0], Bal.HEX_DMG[m.spell])
		return
	if m.gun > 0.0 or m.aim < 0.0: return
	if m.heal <= 0.0:
		for x in g.men:
			if x.hp < _full(x) * 0.65 and (x != m or g.men.size() == 1 or m.hp < 40.0) and x.pos.distance_to(m.pos) < 12.0 and sees(eye, x.pos + Vector3.UP):
				x.hp = minf(_full(x), x.hp + Bal.HEX_HEAL)
				m.heal = 8.0 if x != m else 14.0
				m.gun = 1.2
				Net.send_effect("mend", [eye, x.pos + Vector3.UP * (1.0 if x != m else 0.2)])
				return
		# scorza su chi e' sotto tiro
		if m.get("bark", 0.0) < Net.elapsed():
			for x in g.men:
				if x.ward <= 0.0 and not x.prey.is_empty() and x.hp < _full(x) and x.pos.distance_to(m.pos) < 12.0:
					x.ward = Bal.HEX_BARK
					x.shell = 12.0
					m.bark = Net.elapsed() + 16.0
					m.gun = 1.0
					Net.send_effect("shell", [x.id])
					return
	var q: Vector3 = T[1] if g.mood != CALM and not T.is_empty() else (foe.pos if not foe.is_empty() else NONE)
	if g.mood == RUN or q == NONE or eye.distance_to(q) > Bal.HEX_REACH or not sees(eye, q): return
	m.wind = Bal.HEX_WIND
	m.gun = randf_range(Bal.HEX_COOL.x, Bal.HEX_COOL.y)
	m.spell = 2 if eye.distance_to(q) < Bal.HEX_SLIDE.x - 1.0 else int(randf() < 0.35 and not T.is_empty())
	Net.send_effect("hex_wind", [m.id, m.spell])
	if g.has("talk"): g.talk.danger(m, "lancio")

## Il bagliore in cima al bastone, prima del lancio.
func glow(id: int, spell: int) -> void:
	if not vis.has(id): return
	var l := OmniLight3D.new()
	l.light_color = Magic.MINT if spell == 1 else Color(0.80, 0.40, 0.16)
	l.light_energy = 0.0
	l.omni_range = 10.0
	l.position = Vector3(0.2, 1.9, -0.4)
	vis[id].add_child(l)
	Sfx.at("hatch", vis[id].position + Vector3.UP, 0.0, 0.6, 60.0)
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 4.0, Bal.HEX_WIND)
	tw.tween_callback(l.queue_free)

## Segni che si vedono addosso: si fascia, ricarica, tende l'arco, si copre di scorza.
func sign_of(kind: String, id: int) -> void:
	if not vis.has(id): return
	var at: Vector3 = vis[id].position + Vector3.UP * 1.2
	match kind:
		"patch": Sfx.at("break_leaf", at, 0.0, 0.7, 30.0)
		"reload": Sfx.at("reload", at, -2.0, 0.9, 35.0)
		"draw": Sfx.at("snap", at, -6.0, 0.45, 35.0)
		"shell": Sfx.at("break_wood", at, -4.0, 0.6, 40.0)
	if kind in ["reload", "draw"]: return
	game.magic._ring(at, Magic.MINT, 1.0)
	game.magic._flash(at, Magic.MINT, 1.2 if kind == "patch" else 2.2)

## Prossimo punto di una galleria che porta lontano da q, o NONE se non ce n'e'.
func _way_out(m: Dictionary, q: Vector3) -> Vector3:
	var w: PackedVector3Array = m.get("route", PackedVector3Array())
	if w.is_empty():
		if m.get("tried", 0.0) > Net.elapsed(): return NONE
		m.tried = Net.elapsed() + 2.0
		var eye: Vector3 = m.pos + Vector3.UP * 1.3
		var bs := 4.0
		for l in gen.links:
			var pts: PackedVector3Array = l.pts
			for i in pts.size():
				if absf(pts[i].y - m.pos.y) > 7.0 or pts[i].distance_squared_to(m.pos) > 900.0: continue
				for s: int in [1, -1]:
					var out := PackedVector3Array([pts[i]])
					var j := i + s
					while j >= 0 and j < pts.size() and out.size() < 9:
						if absf(pts[j].y - pts[j - s].y) > 3.5: break      # salto: di li' non si passa
						out.append(pts[j]); j += s
					if out.size() < 3: continue
					var gain: float = out[out.size() - 1].distance_to(q) - m.pos.distance_to(q) - pts[i].distance_to(m.pos) * 0.5
					# l'imbocco non deve stare addosso alla minaccia
					if pts[i].distance_to(q) < pts[i].distance_to(m.pos) * 0.8 or gain <= bs or not sees(eye, pts[i]): continue
					bs = gain; w = out
		m.ri2 = 0
		m.route = w
		if w.is_empty(): return NONE
	var k: int = m.ri2
	if Vector2(w[k].x - m.pos.x, w[k].z - m.pos.z).length() < 1.8: k += 1; m.ri2 = k
	# fermo da un po': quella via non va
	if m.pos.distance_to(m.get("at", Vector3.INF)) > 0.8: m.at = m.pos; m.at_t = Net.elapsed()
	if k >= w.size() or Net.elapsed() - m.at_t > 1.5:
		m.route = PackedVector3Array()
		m.at_t = Net.elapsed()
		return NONE
	return w[k]

## Quanto toglierebbe la nostra stessa arma, tutti i pallini a segno.
static func _power(W: Dictionary, d: float) -> float:
	return W.dmg * W.pellets * Player.falloff(W, d)

func _walk(m: Dictionary, dir: Vector3, sp: float, dt: float) -> void:
	for a: float in [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9]:
		var d := dir.rotated(Vector3.UP, a * m.side)
		if ground(m.pos + d * 0.9) == NONE: continue       # guarda avanti: niente salti nel vuoto
		var g := ground(m.pos + d * sp * dt)
		if g == NONE or g.y - m.pos.y > 0.6 or gen.water_at(g).x > 1.0: continue
		m.pos = g
		m.sp = sp
		return
	# murato dalla schiuma: la sfonda a calci
	var fo := gen.foam_near(m.pos + Vector3.UP + dir * 0.8, 1.3)
	if fo != 0: Net.hit_foam(fo, 40.0 * dt)

func _bang(m: Dictionary, eye: Vector3, q: Vector3, hit: bool) -> void:
	var W: Dictionary = Bal.FOE_GUNS[m.wpn]
	var ends := PackedVector3Array()
	var d := (q - eye).normalized()
	for i in W.pellets:
		var miss: Vector3 = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * (W.spread if hit else maxf(W.spread, 0.09))
		var e: Vector3 = (d + miss).normalized()
		var t := gen.march(eye, e, 60.0)
		ends.append(q if hit and i == 0 else eye + e * (t if t >= 0.0 else 60.0))
	Net.send_effect("shot", [eye + d * 0.8 + Vector3.DOWN * 0.15, ends, m.wpn, 0, PackedVector3Array([q]) if hit else PackedVector3Array()])

## Solo host. by: 0 = mostro, 1 = giocatore
func hurt(id: int, dmg: float, by: int, from := Vector3.INF) -> void:
	if not men.has(id): return
	var m: Dictionary = men[id]
	if m.ward > 0.0:
		var took := minf(m.ward, dmg)
		m.ward -= took
		dmg -= took
		if dmg <= 0.0: return
	m.hp -= dmg
	m.patch = 0.0
	m.draw = 0.0
	var g: Dictionary = m.g
	if by == 1 and from != Vector3.INF:      # anche dal buio: per un po' sanno dov'e' chi li ha colpiti, e rispondono
		g.spot = 6.0
		g.lost = 0.0
		var who := enemies.nearest_to(from)
		for x in g.men: if x.get("prey", []).is_empty(): x.last = from; x.who = who
	if by == 1 and g.mood in [CALM, RUN] and m.hp > 35.0:
		g.mood = FIGHT if randf() < 0.6 else HUNT      # chi gli spara addosso se li ritrova contro
		g.lost = 0.0
	if m.hp > 0.0:
		m.gun = maxf(m.gun, Bal.RAIDER_STAGGER)      # perde la mira
		m.aim = 0.0
		m.wind = 0.0      # l'incantesimo si spezza
		var away: Vector3 = m.pos - from if from != Vector3.INF else Vector3.ZERO
		away.y = 0.0
		if away.length() > 0.05 and not m.has("fall"): _walk(m, away.normalized(), clampf(dmg * 0.012, 0.15, 0.6), 1.0)
		return
	men.erase(id)
	g.men.erase(m)
	Net.send_effect("raider_die", [id])
	Net.send_effect("corpse", [m.pos, Color(0.10, 0.32, 0.26) if m.wpn == "staff" else COAT, look_of(m.id), m.yaw])
	var it := {"bullets": randi_range(5, 12)} if m.wpn == "pistol" else {"arrow": randi_range(3, 6)} if m.wpn in Bal.RAIDER_ARROW else {"shells": randi_range(2, 6)}
	if m.wpn == "staff":
		it = {"exotic": 1}
		if randf() < 0.3: it[["r_fire", "r_slide", "r_heal"][randi() % 3]] = 1
		if randf() < 0.35: it["p_mana"] = 1
		if randf() < 0.12: it["veil"] = 1
	if randf() < (0.12 if m.wpn == "staff" else 0.2): it[Bal.better(m.wpn, randf(), gen.level, clampf(m.pos.y / gen.halls[-1].pos.y, 0.0, 1.0)) if Bal.FOE_GUNS.has(m.wpn) else m.wpn] = 1
	if randf() < 0.07: it[Bal.PARTS[randi() % Bal.PARTS.size()]] = 1
	if randf() < 0.05 and not m.wpn in Bal.RAIDER_ARROW: it.merge({["bow", "crossbow"][randi() % 2]: 1, "arrow": randi_range(5, 10)})
	if randf() < 0.2: it["battery"] = 1
	if m.bands > 0: it["bandage"] = m.bands      # quelle che non ha usato
	if randf() < 0.3: it["ration"] = 1
	if randf() < 0.25: it["piton"] = randi_range(1, 3)
	it["clothes"] = 1
	if randf() < 0.08: it["oldpack"] = 1
	Net.drop_items(m.pos + Vector3(0.5, 0.05, 0.3), it)

# ------------------------------------------------------------- rete e corpi

const COAT := Body.FOE

func packet(c: Vector3) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var near := []
	for g in groups:
		if not g.awake: continue
		for m in g.men:
			var d: float = m.pos.distance_squared_to(c)
			if d < 90.0 * 90.0: near.append([d, m])
	near.sort_custom(func(a, b): return a[0] < b[0])
	for x in near.slice(0, 14):      # i piu' vicini: ora sono tanti
		var m: Dictionary = x[1]
		out.append_array([m.id, m.pos.x, m.pos.y, m.pos.z, m.yaw, m.pitch, m.sp, ARMS.find(m.wpn)])
	return out

func see(a: PackedFloat32Array) -> void:
	var id := int(a[0])
	var s := [Vector3(a[1], a[2], a[3]), a[4], a[5], 0, true, ARMS[clampi(int(a[7]), 0, ARMS.size() - 1)], 100.0, 0, PackedVector3Array(), a[6], Vector3.BACK]
	if not vis.has(id):
		var v := Avatar.new()
		v.ext = s
		v.position = s[0]
		add_child(v)
		v.setup(id, Color(0.10, 0.32, 0.26) if int(a[7]) == 2 else COAT, "", look_of(id))
		vis[id] = v
	vis[id].ext = s
	vis[id].apply(s)
	_seen[id] = 0.0

## Uno dei quattro popoli, uguale per tutti i giocatori.
static func look_of(id: int) -> int:
	return id % Body.NAMES.size()

func gone(id: int) -> void:
	if vis.has(id):
		Sfx.hush("r%d" % id)
		vis[id].queue_free()
		vis.erase(id)
		_seen.erase(id)

func _process(dt: float) -> void:
	for id in _seen.keys():
		Sfx.follow("r%d" % id, vis[id].position + Vector3.UP * 1.5)
		_seen[id] += dt
		if _seen[id] > 1.0: gone(id)
