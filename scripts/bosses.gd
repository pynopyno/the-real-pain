class_name Bosses
extends Node3D
## I tre boss: la Matriarca (ragno), il Colosso (zombie), il Verme Antico. Uno per livello, in una hall che si puo' aggirare.
## Come gli altri mostri li simula l'host con gen.sdf(). I colpi ad area li giudica ognuno sul proprio schermo, come i vermi.

const BASE := 40000            ## numero nei pacchetti: BASE + tipo
const NONE := Vector3.INF
enum { MOTHER, GIANT, WORM }
enum { SLEEP, HUNT, WIND, RUSH, STUN, OUT, UNDER, WARN }
const GLOW := [Color(0.85, 0.20, 0.18), Color(0.90, 0.48, 0.16), Color(0.20, 0.85, 0.75)]
const SIZE := [3.4, 2.5, 1.9]

static var turn := randi() % 3      ## il prossimo tipo: a rotazione, cosi' non si ripete
static var force := -1              ## solo per le prove

var game: Game
var enemies: Enemies
var gen: CaveGen
var b := {}                    ## solo host: {kind, id, pos, up, yaw, hp, max, st, t, ...}
const WHO := ["matriarca", "colosso", "verme_antico"]
var _breath := 6.0
var vis := {}                  ## {kind, n, to, up, yaw, hp, st, t, hit}
var _acc := 0.0
var _rocks := []               ## massi in volo: {n, a, v, t, done}
var _near := false
static var _stone: SphereMesh

## Hall del boss, uguale su ogni PC, o -1. Mai partenza, arrivo o hall con un bivacco; meglio se nella stessa fascia ce n'e' un'altra.
## Con l'opzione dell'host (`Net.boss`) c'e' sempre, anche al primo livello, e solo oltre i tre quarti della discesa.
static func lair_of(g: CaveGen) -> int:
	if Net.boss: return deep_lair(g)
	return -1 if g.level == 1 and not Net.sandbox else g.lair()

static func deep_lair(g: CaveGen) -> int: return g.deep_lair()

func _ready() -> void:
	gen = game.gen
	if enemies.lair < 0 or not Net.is_host(): return
	var kind := turn if force < 0 else force
	turn = (turn + 1) % 3
	var H := home()
	var at := NONE
	if kind == GIANT:
		for k in 60:
			var a := randf() * TAU
			var p := gen.drop(H.pos + Vector3(cos(a), 0, sin(a)) * H.r * 0.75 * sqrt(randf()), 50.0) + Vector3.UP * 0.3
			at = floor_at(p)
			if at != NONE and gen.water_at(at).x > 0.6: at = NONE
			if at != NONE: break
		if at == NONE: kind = MOTHER      # troppo stretta o piena di buchi: non ci sta in piedi
	var up := Vector3.UP
	if kind == MOTHER:
		at = H.pos
		var t := gen.march(H.pos, Vector3(0.3, 0.9, 0.2).normalized(), 60.0)
		if t > 0.0: at += Vector3(0.3, 0.9, 0.2).normalized() * maxf(0.0, t - 1.1)
		up = gen.normal(at, 0.8)
	elif kind == WORM: at = gen.drop(H.pos, 60.0)
	var more := Net.players.size() - 1 + Net.bots * 0.5
	var hp: float = Bal.BOSS_HP[kind] * (1.0 + Bal.BOSS_MORE * more) * minf(1.6, 1.0 + 0.08 * (gen.level - 1))
	b = {"boss": true, "kind": kind, "id": BASE + kind, "pos": at, "home": at, "up": up, "yaw": 0.0, "hp": hp, "max": hp, "st": SLEEP, "t": 0.0, "sp": 0.0,
		"cool": 2.0, "shot": 4.0, "what": "", "side": 1.0, "hov": 1.1, "lost": 0.0, "brood": 0, "still": 0.0, "was": at, "dir": Vector3.FORWARD, "hits": {}}

func home() -> Dictionary:
	return gen.halls[enemies.lair]

## Pavimento su cui il Colosso sta in piedi (serve spazio anche per la testa), o NONE.
func floor_at(p: Vector3) -> Vector3:
	var q := p + Vector3.UP * 1.8
	if gen.sdf(q) > -0.7: return NONE
	var y := 0.0
	while y < 3.6:
		var d := gen.sdf(q + Vector3.DOWN * y)
		if d > -0.03: break
		y += clampf(-d * 0.6, 0.05, 0.4)
	if y >= 3.6: return NONE
	var g := q + Vector3.DOWN * y
	return g if gen.sdf(g + Vector3.UP * 2.8) < -0.9 else NONE

## Bersaglio per i compagni bot: solo se e' sveglio e fuori dalla roccia.
func foe() -> Dictionary:
	return b if not b.is_empty() and b.hp > 0.0 and not b.st in [SLEEP, UNDER, WARN] else {}

## Li' vicino si combatte gia' col boss: il regista non manda altro.
func busy(p: Vector3) -> bool:
	return not b.is_empty() and b.hp > 0.0 and b.st != SLEEP and p.distance_to(home().pos) < home().r + Bal.BOSS_LEASH

# --------------------------------------------------------------- simulazione

func _physics_process(dt: float) -> void:
	if not vis.is_empty() and vis.kind == MOTHER and not vis.has("dead") and vis.gait.pending and vis.gait.near_ground:
		vis.gait.sample_floor(get_world_3d().direct_space_state)
	_fly(dt)
	if b.is_empty() or b.hp <= 0.0 or not Net.is_host() or not Net.running: return
	_acc += dt
	if _acc < 0.05: return
	var step := _acc
	_acc = 0.0
	var H := home()
	var tg := []
	for t in enemies._targets() + enemies.mates.as_targets():
		if t[1].distance_to(H.pos) > H.r + Bal.BOSS_LEASH: continue
		if gen.in_cove(t[1]) >= 0 and (b.kind == WORM or not enemies.raiders.sees(eye(), t[1])): continue      # chi striscia nella roccia e' fuori portata
		tg.append(t)
	tg.sort_custom(func(x, y): return x[1].distance_squared_to(b.pos) < y[1].distance_squared_to(b.pos))
	b.sp = 0.0
	if b.st == SLEEP:
		for t in tg:
			if t[1].distance_to(H.pos) < H.r + 3.0 and enemies.raiders.sees(eye(), t[1]):
				wake()
				break
		return
	if tg.is_empty():
		b.lost += step
		if b.lost > 15.0:      # se ne sono andati: torna a dormire e recupera meta' della vita persa
			b.hp += (b.max - b.hp) * 0.5
			b.st = SLEEP; b.pos = b.home; b.lost = 0.0
			if b.kind == MOTHER: b.up = gen.normal(b.pos, 0.8)
		return
	b.lost = 0.0
	b.t -= step
	b.cool -= step
	b.shot -= step
	var previous: Vector3 = b.pos
	match b.kind:
		MOTHER: _mother(step, tg)
		GIANT: _giant(step, tg)
		WORM: _worm(step, tg)
	if gen.sheltered(b.pos): b.pos = previous

func eye() -> Vector3:
	return b.pos + (Vector3.UP * 3.0 if b.kind == GIANT else b.up * 0.8)

func wake() -> void:
	b.st = UNDER if b.kind == WORM else HUNT
	b.t = 1.5
	Net.send_effect("boss_wake", [b.kind, b.pos])

func _hit(t: Array, dmg: float) -> void:
	if t[0] <= -Mates.BASE: enemies.mates.hurt(-t[0], dmg)
	elif t[0] > 0: Net.hit_player(t[0], "boss", dmg, eye())

## Colpo ad area: i giocatori si giudicano da soli, ai bot ci pensa l'host.
func _bots(tg: Array, p: Vector3, r: float, dmg: float) -> void:
	for t in tg:
		if t[0] <= -Mates.BASE and t[1].distance_to(p) < r: enemies.mates.hurt(-t[0], dmg * 0.6)

## La schiuma non lo ferma: la sfonda.
func _smash(p: Vector3) -> void:
	var fo := gen.foam_near(p, 2.5)
	if fo != 0: Net.hit_foam(fo, 160.0)

## Matriarca: cammina ovunque, morde impennandosi, sputa a ventaglio e chiama la covata.
func _mother(dt: float, tg: Array) -> void:
	if b.has("leap"):
		var l: Dictionary = b.leap
		l.t = minf(1.0, l.t + dt / l.len)
		b.pos = l.a.lerp(l.b, l.t)
		b.up = l.up.lerp(l.n, l.t).normalized() if l.up.dot(l.n) > -0.95 else l.n
		if l.t >= 1.0: b.erase("leap"); b.cool = maxf(b.cool, 0.8)
		return
	var T: Array = tg[0]
	var d: float = b.pos.distance_to(T[1])
	if b.st == WIND:
		if b.t > 0.0: return
		b.st = HUNT
		if b.what == "bite":
			b.cool = 1.5
			Net.send_effect("boss_motion", ["bite"])
			for t in tg: if b.pos.distance_to(t[1]) < 4.0: _hit(t, Bal.BOSS_BITE)
			Net.send_effect("snd", ["splat", b.pos, 0.6])
		else:
			b.shot = randf_range(4.5, 7.5)
			Net.send_effect("boss_motion", ["spit"])
			var o: Vector3 = b.pos + b.up * 0.9
			var f: Vector3 = (b.aim - o).normalized()
			var ax: Vector3 = f.cross(b.up).cross(f).normalized() if absf(f.dot(b.up)) < 0.98 else Vector3.UP
			for i in 5:
				var v := f.rotated(ax, (i - 2) * 0.17)
				var w := gen.march(o, v, Bal.SPIT_RANGE.y)
				Net.send_effect("spit", [2, o, o + v * (w if w >= 0.0 else Bal.SPIT_RANGE.y)])
		return
	if b.hp < b.max * (0.7 if b.brood == 0 else 0.4) and b.brood < 2:
		b.brood += 1
		_brood()
	var see := enemies.raiders.sees(eye(), T[1])
	if d < 3.6 and b.cool <= 0.0:
		b.st = WIND; b.what = "bite"; b.t = 0.6
		return
	if see and d > 5.0 and d < Bal.SPIT_RANGE.y and b.shot <= 0.0:
		b.st = WIND; b.what = "spit"; b.t = 0.75; b.aim = T[1]
		return
	if d > 2.8:
		b.sp = 4.4
		enemies.crawl(b, (T[1] - b.pos).normalized(), 4.4 * dt)
		_smash(b.pos + (T[1] - b.pos).limit_length(1.5))
	b.still += dt
	if b.pos.distance_to(b.was) > 1.2: b.was = b.pos; b.still = 0.0
	if b.still > 1.6 and d > 5.0:
		b.still = 0.0
		_jump(T[1])

## Bloccata: balza sul punto raggiungibile piu' vicino alla preda, mai addosso.
func _jump(goal: Vector3) -> void:
	var o: Vector3 = b.pos + b.up * 1.2
	var best := 1e9
	var to := NONE
	for i in 24:
		var d := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
		var t := gen.march(o, d, 28.0)
		if t < 3.0: continue
		var p: Vector3 = o + d * (t - b.hov)
		for k in 6: p += gen.normal(p, 0.8) * clampf(gen.sdf(p) + b.hov, -0.6, 0.6)
		if absf(gen.sdf(p) + b.hov) > 0.4 or p.distance_to(goal) < 5.0: continue
		if p.distance_to(goal) < best: best = p.distance_to(goal); to = p
	if to == NONE: return
	b.leap = {"a": b.pos, "b": to, "t": 0.0, "len": maxf(0.6, b.pos.distance_to(to) / 14.0), "up": b.up, "n": gen.normal(to, 0.8)}
	Net.send_effect("boss_motion", ["leap",b.leap.len,b.pos.y-to.y])

func _brood() -> void:
	var n := {"pos": b.pos, "n": b.up, "sp": [], "max": 0, "grow": 0.0, "mad": 0.0, "f": 0.0, "hall": enemies.lair, "alert": 20.0}
	for i in 3 + mini(3, Net.players.size() - 1):
		enemies._spawn(n,true)
		var s: Dictionary = n.sp[-1]
		s.size = 0; s.skill = ""; s.hp = Bal.SPIDER_SIZES[0].hp; s.hov = Enemies.HOVER * Bal.SPIDER_SIZES[0].scale
	enemies.nests.append(n)
	Net.send_effect("boss_brood", [b.pos])

## Colosso: solo a piedi. Pugno a terra, carica, e massi a chi sta lontano o in alto.
func _giant(dt: float, tg: Array) -> void:
	var T: Array = tg[0]
	var v: Vector3 = T[1] - b.pos - Vector3.UP
	var d := Vector2(v.x, v.z).length()
	if b.st == STUN:
		if b.t <= 0.0: b.st = HUNT
		return
	if b.st == RUSH:
		var g := _step(b.dir, 11.0 * dt)
		for t in tg:
			var u: Vector3 = t[1] - b.pos
			if not b.hits.has(t[0]) and Vector2(u.x, u.z).length() < 1.9 and u.y > -0.5 and u.y < 4.4:
				b.hits[t[0]] = true
				_hit(t, Bal.BOSS_RUSH)
		_smash(b.pos + b.dir * 1.5 + Vector3.UP * 1.5)
		if not g:
			# contro la roccia resta stordito, sull'orlo di un buco si ferma soltanto
			var wall := gen.march(b.pos + Vector3.UP * 2.0, b.dir, 4.5) >= 0.0
			b.st = STUN if wall else HUNT
			b.t = Bal.BOSS_STUN
			if wall: Net.send_effect("boss_crash", [b.pos + b.dir * 1.6 + Vector3.UP * 2.0, -b.dir])
		elif b.t <= 0.0: b.st = HUNT
		b.cool = 1.6
		return
	if v.length() > 0.1 and not (b.st == WIND and b.what == "rush" and b.t < 0.4): b.yaw = lerp_angle(b.yaw, atan2(-v.x, -v.z), minf(1.0, dt * 5.0))
	if b.st == WIND:
		if b.what == "rush" and b.t > 0.4: b.dir = Vector3(v.x, 0, v.z).normalized()
		if b.what == "rock" and b.t > 0.25: b.aim = T[1]
		if b.t > 0.0: return
		b.st = HUNT
		b.cool = randf_range(1.3, 2.2)
		match b.what:
			"slam":
				Net.send_effect("boss_slam", [b.pos])
				_bots(tg, b.pos, Bal.BOSS_SLAM_R, Bal.BOSS_SLAM)
			"rush":
				b.st = RUSH; b.t = 2.0; b.hits = {}
				Net.send_effect("snd", ["growl", b.pos, 0.6])
			"rock":
				b.shot = randf_range(3.0, 5.0)
				var o: Vector3 = b.pos + Vector3.UP * 4.2
				var time := maxf(0.5, o.distance_to(b.aim) / 17.0)
				Net.send_effect("boss_rock", [o, (b.aim - o) / time + Vector3.UP * Bal.GRAVITY * time * 0.5])
		return
	var see := enemies.raiders.sees(eye(), T[1])
	if b.cool <= 0.0:
		if d < 4.2 and v.y > -2.0 and v.y < 2.5:
			b.st = WIND; b.what = "slam"; b.t = 0.95
			return
		if see and absf(v.y) < 2.5 and d > 7.0 and d < 22.0 and randf() < 0.5:
			b.st = WIND; b.what = "rush"; b.t = 0.9; b.dir = Vector3(v.x, 0, v.z).normalized()
			return
		if see and v.length() < 32.0 and b.shot <= 0.0 and (d > 6.0 or v.y > 2.5):
			b.st = WIND; b.what = "rock"; b.t = 0.9; b.aim = T[1]
			return
	if d > 2.6 and _walk(Vector3(v.x, 0, v.z).normalized(), 2.8 * dt): b.sp = 2.8

func _walk(dir: Vector3, l: float) -> bool:
	for a: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6]:
		if _step(dir.rotated(Vector3.UP, a * b.side), l): return true
	b.side = -b.side
	return false

func _step(d: Vector3, l: float) -> bool:
	if floor_at(b.pos + d * 1.4) == NONE: return false
	var g := floor_at(b.pos + d * l)
	if g == NONE or absf(g.y - b.pos.y) > 0.9 or gen.water_at(g).x > 1.4: return false
	b.pos = g
	return true

## Verme: sotto la roccia non si colpisce. Sbuca accanto a qualcuno, resta fuori qualche secondo e sputa.
func _worm(_dt: float, tg: Array) -> void:
	var weak: bool = b.hp < b.max * 0.5
	match b.st:
		UNDER:
			if b.t > 0.0: return
			tg.shuffle()
			for T in tg:
				var p: Vector3 = T[1]
				for k in 16: p += -gen.normal(p, 0.6) * clampf(-gen.sdf(p), 0.0, 1.0)
				if absf(gen.sdf(p)) > 0.3 or p.distance_to(T[1]) > 7.0: continue
				b.pos = p
				b.up = gen.normal(p, 1.0)
				b.st = WARN; b.t = Bal.BOSS_WARN
				Net.send_effect("boss_warn", [p, b.up])
				return
			b.t = 0.6      # tutti appesi nel vuoto: riprova
		WARN:
			if b.t > 0.0: return
			_smash(b.pos + b.up)
			b.st = OUT
			b.t = 3.5 if weak else 5.0
			b.shot = 1.2
			Net.send_effect("boss_bite", [b.pos, b.up])
			_bots(tg, b.pos + b.up, Bal.BOSS_WORM_R, Bal.BOSS_WORM)
		OUT:
			var o: Vector3 = b.pos + b.up * 5.0
			if b.shot <= 0.0:
				b.shot = 1.1 if weak else 1.7
				for T in tg.slice(0, 2):
					if not enemies.raiders.sees(o, T[1]) or o.distance_to(T[1]) > 28.0: continue
					var f: Vector3 = (T[1] - o).normalized()
					var w := gen.march(o, f, 28.0)
					Net.send_effect("spit", [2, o, o + f * (w if w >= 0.0 else 28.0)])
			if b.t <= 0.0:
				b.st = UNDER
				b.t = randf_range(0.8, 1.6) if weak else randf_range(2.0, 3.2)
				Net.send_effect("boss_dive", [b.pos, b.up])

## Solo host.
func hurt(dmg: float) -> void:
	if b.is_empty() or b.hp <= 0.0 or b.st in [UNDER, WARN]: return
	if b.st == SLEEP: wake()
	b.hp -= dmg * (2.0 if b.st == STUN else 1.0)
	if b.hp > 0.0: return
	b.hp = 0.0
	Net.send_effect("boss_die", [b.kind, b.pos, b.up, randi() % 1000000])
	var at := gen.drop(b.pos + b.up * 1.2, 80.0) + Vector3.UP * 0.05
	Net.drop_items(at, {"exotic": 4, "bullets": 40, "shells": 16, "bandage": 2, "battery": 2})
	for i in 2 + Net.players.size():      # bottino: vale solo per chi lo riporta su
		var a := TAU * i / (2.0 + Net.players.size())
		var q := at + Vector3(cos(a), 0.4, sin(a)) * 1.3
		Net.drop_items(gen.drop(q, 60.0) + Vector3.UP * 0.05 if gen.sdf(q) < -0.1 else at, {"L%d" % [1, 2, 3, 4, 5][randi() % 5]: 1})

# ------------------------------------------------------------- rete e corpi

func packet(c: Vector3) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if b.is_empty() or b.hp <= 0.0 or b.pos.distance_to(c) > 95.0: return out
	var u: Vector3 = Vector3(b.yaw, b.sp, 0.0) if b.kind == GIANT else b.up
	out.append_array([b.id, b.pos.x, b.pos.y, b.pos.z, u.x, u.y, u.z, b.st * 2000 + int(ceilf(b.hp / b.max * 1000.0))])
	return out

func see(a: PackedFloat32Array) -> void:
	var kind := int(a[0]) - BASE
	var p := Vector3(a[1], a[2], a[3])
	var u := Vector3(a[4], a[5], a[6])
	if vis.is_empty(): _make(kind, p, u)
	if vis.has("dead"): return
	vis.to = p
	vis.t = 0.0
	vis.st = int(a[7]) / 2000
	var hp := (int(a[7]) % 2000) / 1000.0
	if hp < vis.hp - 0.001: vis.hit = 1.0
	vis.hp = hp
	if kind == GIANT:
		var what: String = {SLEEP: "calm", WIND: "lunge", STUN: "calm"}.get(vis.st, "zed")
		var s := [p, u.x, 0.0, 0, false, what, 100.0, 0, PackedVector3Array(), u.y, Vector3.BACK]
		vis.n.ext = s
		vis.n.apply(s)
	else: vis.up = u

func _make(kind: int, p: Vector3, u: Vector3) -> void:
	var n: Node3D
	if kind == GIANT:
		var v := Avatar.new()
		v.zed = true
		v.ext = [p, u.x, 0.0, 0, false, "calm", 100.0, 0, PackedVector3Array(), 0.0, Vector3.BACK]
		v.position = p
		add_child(v)
		v.setup(BASE, Body.ZED, "", 1)
		n = v
	else:
		var m := MeshInstance3D.new()
		m.mesh = Enemies._spider if kind == MOTHER else Enemies._worm
		m.material_override = enemies._mat
		preload("res://scripts/ceppi.gd").applica(m,10 if kind==MOTHER else 11,BASE+kind,hash([gen.seed_v,gen.level]))
		m.custom_aabb = AABB(Vector3(-3, -4, -3), Vector3(6, 9, 6))
		m.position = p
		add_child(m)
		m.set_instance_shader_parameter("eyes", GLOW[kind])
		if kind == WORM: m.set_instance_shader_parameter("worm", 0.0)
		n = m
	n.scale = Vector3.ONE * SIZE[kind]
	# un alone tenue: al buio la sagoma si deve intuire
	for at: Vector3 in [[Vector3(0, 0.9, 0)], [Vector3(0, 1.7, -1.0)], [Vector3(0.9, 2.6, 0.9), Vector3(-0.9, 2.6, -0.9)]][kind]:
		var l := OmniLight3D.new()
		l.light_color = GLOW[kind]
		l.light_energy = 0.9 if kind == MOTHER else 1.4
		l.omni_range = 11.0
		l.position = at
		n.add_child(l)
	vis = {"kind": kind, "n": n, "to": p, "up": u, "fw": Vector3.FORWARD, "hp": 1.0, "st": SLEEP, "t": 0.0, "hit": 0.0, "gait": Enemies.SpiderGait.new() if kind == MOTHER else null, "out": 0.0, "rear": 0.0}

## Colpito: sono grossi, ma si vede.
func felt(dir: Vector3, force: float, point:=Vector3.INF) -> void:
	if vis.is_empty() or vis.has("dead"): return
	vis.hit = 1.0
	if vis.kind == GIANT: (vis.n as Avatar).flinch(dir, force * 0.55,point)
	elif vis.kind==MOTHER:
		vis.gait.receive_hit(vis.n,point if point.is_finite() else vis.n.global_position,dir,force*0.58)
	else: vis.n.set_instance_shader_parameter("hit_dir", (vis.n.basis.orthonormalized().inverse() * dir).normalized())

## Cosa scrivere in alto: {name, hp, stun} o vuoto.
func shown() -> Dictionary:
	if vis.is_empty() or vis.has("dead") or vis.st == SLEEP: return {}
	return {"name": Bal.BOSS_NAMES[vis.kind], "hp": vis.hp, "stun": vis.st == STUN}

## Sfere da colpire: [numero, centro, raggio, testa].
func balls() -> Array:
	if vis.is_empty() or vis.has("dead"): return []
	var id: int = BASE + vis.kind
	var n: Node3D = vis.n
	match vis.kind:
		MOTHER:
			return [[id, n.transform * Vector3(0, 0.14, -0.48), 1.35, false], [id, n.transform * Vector3(0, 0.06, 0.05), 0.92, false], [id, n.transform * Vector3(0, 0.10, 0.34), 0.62, true]]
		GIANT:
			var f: Vector3 = n.position
			return [[id, f + Vector3.UP * 0.9, 0.65, false], [id, f + Vector3.UP * 1.9, 0.7, false], [id, f + Vector3.UP * 2.9, 0.8, false], [id, f + Vector3.UP * 4.0, 0.48, true]]
	if vis.st != OUT: return []
	var out := []
	for k: float in [0.7, 1.9, 3.1, 4.3]: out.append([id, vis.to + vis.up * k, 0.8, false])
	out.append([id, vis.to + vis.up * 5.5, 0.75, true])
	return out

func _process(dt: float) -> void:
	var pl := game.player if game.player and game.player.alive and not game.player.frozen else null
	if enemies.lair >= 0 and pl and not _near and pl.global_position.distance_to(home().pos) < home().r + 22.0:
		_near = true
		game.hud.say("Qualcosa di enorme respira qui vicino", "skull")
		Sfx.at("growl", home().pos, 6.0, 0.45, 140.0)
	if vis.is_empty(): return
	vis.t += dt
	if vis.t > 1.5 and not vis.has("dead"):
		vis.n.queue_free()
		vis = {}
		return
	if vis.has("dead"):
		if vis.kind == WORM: vis.n.position -= vis.up * dt * 2.2
		return
	_breath -= dt
	if _breath <= 0.0:
		_breath = randf_range(8.0, 15.0)
		Sfx.idle("boss", WHO[vis.kind] + "_idle", vis.to, -4.0, 34.0)
	vis.hit = maxf(0.0, vis.hit - dt * 2.5)
	var n: Node3D = vis.n
	if vis.kind == GIANT: return
	n.set_instance_shader_parameter("hit", vis.hit * 0.5)
	var up: Vector3 = vis.up
	if vis.kind == WORM:
		vis.out = move_toward(vis.out, 1.0 if vis.st == OUT else 0.0, dt * (4.5 if vis.st == OUT else 1.4))
		n.visible = vis.out > 0.01
		n.set_instance_shader_parameter("worm", 1.0 if vis.out > 0.6 else 0.0)
		if vis.st in [OUT, WARN] or vis.out <= 0.01: n.set_meta("at", vis.to); n.set_meta("up", up)
		up = n.get_meta("up", up)
		n.basis = (Basis(Quaternion(Vector3.UP, up)) if up.y > -0.999 else Basis(Vector3.RIGHT, PI)).scaled(Vector3.ONE * SIZE[WORM])
		n.position = n.get_meta("at", vis.to) - up * 6.6 * (1.0 - vis.out)
		return
	var old := n.position
	n.position = old.lerp(vis.to, 1.0 - exp(-dt * 11.0)) if old.distance_to(vis.to) < 12.0 else vis.to
	var mv := n.position - old
	var look: Vector3 = mv.normalized() if mv.length() > dt * 0.5 else vis.fw
	if pl and mv.length() <= dt * 0.5 and vis.st != SLEEP: look = (pl.chest() - n.position).normalized()
	vis.fw = vis.fw.lerp(look, 1.0 - exp(-dt * 6.0))
	var z: Vector3 = vis.fw - up * vis.fw.dot(up)
	if z.length() < 0.05: z = up.cross(Vector3(0.7, 0.1, 0.7))
	z = z.normalized()
	n.basis = n.basis.orthonormalized().slerp(Basis(up.cross(z).normalized(), up, z).orthonormalized(), 1.0 - exp(-dt * 8.0)).scaled(Vector3.ONE * SIZE[MOTHER])
	vis.rear = move_toward(vis.rear, 1.0 if vis.st == WIND else 0.0, dt * 5.0)
	vis.gait.tick(n,dt,pl!=null and pl.global_position.distance_squared_to(n.global_position)<900.0,vis.rear)
	n.set_instance_shader_parameter("eyes", GLOW[MOTHER] * (1.0 + vis.rear * 2.0))

func effect(kind: String, d: Array) -> void:
	var p := game.player if game.player and game.player.alive and not game.player.frozen else null
	match kind:
		"boss_motion":
			if vis.is_empty() or vis.kind!=MOTHER or vis.has("dead") or d.is_empty():return
			match d[0]:
				"bite":
					vis.gait.motion.bite()
					_say(MOTHER, vis.n.position)
				"spit": vis.gait.motion.fire()
				"leap":
					if d.size()==3:vis.gait.motion.leap(d[1]+0.085,d[2])
		"boss_wake":
			Sfx.at("growl", d[1], 12.0, 0.5, 160.0)
			if p and p.global_position.distance_to(d[1]) < 70.0:
				game.hud.say("%s si è svegliat%s" % [Bal.BOSS_NAMES[d[0]], "a" if d[0] == MOTHER else "o"], "skull")
				Sfx.play("sting", -4.0)
				p.fear = minf(100.0, p.fear + 25.0)
		"boss_brood":
			Sfx.at("scream", d[0], 6.0, 0.8, 120.0)
			if p and p.global_position.distance_to(d[0]) < 60.0: game.hud.say("Arriva la covata", "alert")
		"boss_slam":
			if not vis.is_empty() and vis.kind==GIANT and not vis.has("dead"):vis.n.zed_strike(true)
			var at: Vector3 = d[0]
			for i in 8: enemies._dust(at + Vector3(cos(i * PI / 4), 0.1, sin(i * PI / 4)) * 2.8, Vector3.UP, 10)
			Sfx.at("rocks", at, 9.0, 0.55, 110.0)
			_say(GIANT, at + Vector3.UP * 3.0)
			if p == null: return
			var v := p.global_position - at
			p.shake = maxf(p.shake, clampf(1.2 - v.length() / 22.0, 0.0, 0.9))
			# chi salta, sta in parete o e' appeso non sente l'onda
			if Vector2(v.x, v.z).length() < Bal.BOSS_SLAM_R and absf(v.y) < 2.2 and p.mode == Player.M.WALK and p.is_on_floor() and gen.in_cove(p.chest()) < 0:
				p.struck(Bal.BOSS_SLAM, at, 7.0, false, "schiacciato dal Colosso")
		"boss_crash":
			enemies._dust(d[0], d[1], 60)
			Sfx.at("rocks", d[0], 9.0, 0.7, 110.0)
			if p and p.global_position.distance_to(d[0]) < 45.0:
				p.shake = maxf(p.shake, 0.5)
				game.hud.say("Stordito: colpisci ora", "club")
		"boss_rock": _throw(d[0], d[1])
		"boss_warn":
			for i in 3: enemies._dust(d[0], d[1], 30)
			Sfx.at("rocks", d[0], 7.0, 0.6, 90.0)
			if p:
				var l := p.chest().distance_to(d[0])
				p.shake = maxf(p.shake, clampf(1.0 - l / 25.0, 0.0, 0.7))
				if l < 6.0: game.hud.say("Spostati!", "alert")
		"boss_bite":
			for i in 3: enemies._dust(d[0], d[1], 50)
			if not _say(WORM, d[0]): Sfx.at("growl", d[0], 10.0, 0.8, 120.0)
			if p and p.chest().distance_to(d[0] + d[1]) < Bal.BOSS_WORM_R and gen.in_cove(p.chest()) < 0: p.struck(Bal.BOSS_WORM, d[0], 7.0, true, "inghiottito dal Verme Antico")
		"boss_dive":
			enemies._dust(d[0], d[1], 40)
			Sfx.at("rocks", d[0], 4.0, 0.8, 90.0)
		"boss_die": _die(d)

## La voce dell'attacco; poi per un po' non respira.
func _say(kind: int, at: Vector3) -> bool:
	_breath = randf_range(5.0, 9.0)
	return Sfx.voice("boss", WHO[kind] + "_attack", at, 4.0, 110.0)

## Trofeo e schema vanno a tutta la spedizione, anche a chi e' morto o lontano.
func _die(d: Array) -> void:
	var main := game.main
	main.profile.trophies[d[0]] = int(main.profile.trophies[d[0]]) + 1
	game.hud.say(Bal.BOSS_NAMES[d[0]] + " abbattut" + ("a" if d[0] == MOTHER else "o"), "medal")
	game.hud.say(main.learn(d[3]), "scroll")
	Sfx.hush("boss")
	if not Sfx.voice("boss", WHO[d[0]] + "_death", d[1], 3.0, 200.0): Sfx.at(["recluse","zombie","lizard"][d[0]],d[1],-1.,.72,200.)
	if vis.is_empty(): return
	vis.dead = true
	vis.hp = 0.0
	var n: Node3D = vis.n
	for l in n.get_children(): if l is OmniLight3D: l.queue_free()
	match vis.kind:
		GIANT:
			n.down = true
			n._eyes.visible = false
			get_tree().create_timer(60.0).timeout.connect(func(): if is_instance_valid(n): n.queue_free())
		MOTHER:
			n.set_instance_shader_parameter("eyes", Color(0, 0, 0, 0))
			n.set_instance_shader_parameter("rear", 0.0)
			n.set_instance_shader_parameter("hit", 0.0)
			enemies._dead.append({"n": n, "t": 0.0, "to": gen.drop(d[1], 80.0) + Vector3.UP * 0.9, "v": 0.0})
		WORM:
			n.set_instance_shader_parameter("eyes", Color(0, 0, 0, 0))
			get_tree().create_timer(4.0).timeout.connect(func(): if is_instance_valid(n): n.queue_free())

# ------------------------------------------------------------------- massi

func _throw(o: Vector3, v: Vector3) -> void:
	if _stone == null:
		_stone = SphereMesh.new()
		_stone.radius = 0.55; _stone.height = 1.0; _stone.radial_segments = 6; _stone.rings = 3
	var m := MeshInstance3D.new()
	m.mesh = _stone
	m.material_override = ViewModel.mat(Color(0.20, 0.17, 0.14), 1.0)
	m.position = o
	add_child(m)
	Sfx.at("throw", o, 6.0, 0.5, 80.0)
	_rocks.append({"n": m, "v": v, "t": 0.0})

## Chi e' stato colpito lo decide il suo schermo, come per gli sputi.
func _fly(dt: float) -> void:
	var p := game.player if game.player and game.player.alive and not game.player.frozen else null
	for i in range(_rocks.size() - 1, -1, -1):
		var r: Dictionary = _rocks[i]
		var old: Vector3 = r.n.position
		r.t += dt
		r.n.position += r.v * dt - Vector3.UP * Bal.GRAVITY * dt * dt * 0.5
		r.v.y -= Bal.GRAVITY * dt
		r.n.rotate_x(dt * 5.0)
		var hit: bool = p != null and Geometry3D.get_closest_point_to_segment(p.chest(), old, r.n.position).distance_to(p.chest()) < 1.1
		if hit: p.struck(Bal.BOSS_ROCK, old, 4.0, false, "colpito da un masso del Colosso", 2)
		if hit or r.t > 5.0 or (r.t > 0.25 and gen.sdf(r.n.position) > -0.3):
			enemies._dust(r.n.position, gen.normal(r.n.position, 0.8), 24)
			Sfx.at("rocks", r.n.position, 3.0, 1.1, 70.0)
			r.n.queue_free()
			_rocks.remove_at(i)
