class_name Critters
extends Node3D
## Bestiole: armadilli e salamandre scappano, scorpioni e serpenti avvertono e poi avvelenano chi resta vicino.
## Simulate dall'host, disegnate da tutti. I modelli (Frontier Animals di iStep) non stanno nella repo pubblica: se mancano, niente bestiole.

const BASE := 50000            ## numero nei pacchetti: BASE + n * 4 + tipo
const NONE := Vector3.INF
const DIR := "res://assets/animali/"
enum { SCORPION, SNAKE, LIZARD, ARMADILLO }
enum { IDLE, WALK, RUN, WARN, STRIKE }
const FILES := ["Scorpion", "Rattlesnake", "Lizard", "Armadillo", "Mule"]
const SKINS := [["Desert", "Emperor", "Pale"], ["Desert", "Red", "Dusk"], ["Gila", "Beaded", "Sand"], ["Desert", "Pink", "Dark"], ["Brown", "Dark", "Grey"]]
const CLIPS := [["Idle", "Walk", "Run", "Threat", "Sting"], ["Idle", "Slither", "SlitherFast", "Rattle", "Strike"], ["Idle", "Walk", "Run", "Idle", "Idle"], ["Sniff", "Walk", "Run", "CurlIdle", "CurlIdle"]]
const SPEED := [Vector2(0.28, 1.2), Vector2(0.6, 1.8), Vector2(0.27, 1.6), Vector2(0.4, 2.3)]      ## passo, corsa
const PACE := [Vector2(1.0, 1.45), Vector2.ONE, Vector2(1.0, 1.9), Vector2.ONE]                     ## velocita' delle animazioni, perche' i piedi non slittino

var game: Game
var enemies: Enemies
var gen: CaveGen
var all := {}                  ## id -> bestiola (solo host)
var vis := {}
var _dead := []
var _gone := {}
var _acc := 0.0
var _n := 0

static func has_model(k: int) -> bool:
	return ResourceLoader.exists(DIR + FILES[k] + ".glb")

func _ready() -> void:
	gen = game.gen
	if not Net.is_host() or not has_model(SCORPION): return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([gen.seed_v, gen.level, "bestiole"])
	for H in gen.halls:
		for i in rng.randi_range(Bal.PET_HALLS.x, Bal.PET_HALLS.y): _put(H.pos, H.r * 0.7, rng)
	for H in gen.rooms:
		if rng.randf() < Bal.PET_ROOMS: _put(H.pos, H.r * 0.6, rng)
	for l in gen.links:
		if l.kind != "galleria": continue
		for i in range(5, l.pts.size(), 14):
			if rng.randf() < Bal.PET_TUNNELS: _put(l.pts[i], 1.2, rng)
	_coves(rng)

func _coves(rng: RandomNumberGenerator) -> void:
	for c in gen.coves:
		if c.crack or rng.randf() > Bal.COVE_PETS: continue
		for i in rng.randi_range(1, 1 + c.pts.size() / 25):
			var p: Vector3 = c.pts[rng.randi_range(1, c.pts.size() - 2)]
			var kind := rng.randi_range(LIZARD, ARMADILLO) if rng.randf() < 0.75 else rng.randi() % 4
			if kind <= SNAKE and p.distance_to(gen.start_pos) < Bal.PET_SAFE: continue
			spawn(p, kind, rng.randf() * TAU)

func _put(c: Vector3, r: float, rng: RandomNumberGenerator) -> void:
	var kind := rng.randi() % 4
	for k in 8:
		var a := rng.randf() * TAU
		var q := c + Vector3(cos(a), 0, sin(a)) * r * sqrt(rng.randf())
		if gen.sdf(q) > -0.6: continue
		var p := floor_at(gen, gen.drop(q, 60.0))
		if p == NONE or gen.water_at(p).x > 0.05: continue
		if kind <= SNAKE and (p.distance_to(gen.start_pos) < Bal.PET_SAFE or enemies.director._resting(p)): continue
		spawn(p, kind, a)
		return

func spawn(p: Vector3, kind: int, yaw := 0.0) -> Dictionary:
	var z := {"id": BASE + _n * 4 + kind, "kind": kind, "pos": p, "home": p, "yaw": yaw, "hp": Bal.PET_HP[kind], "st": IDLE, "t": randf_range(1.0, 5.0), "dir": Vector3.ZERO, "cool": 0.0, "wind": 0.0, "near": 0.0, "scare": 0.0}
	_n += 1
	all[z.id] = z
	return z

## Pavimento su cui sta una bestiola, vicino a un punto. NONE se e' muro, ripido o vuoto.
static func floor_at(g: CaveGen, p: Vector3) -> Vector3:
	var low := g.cove_at(p + Vector3.UP * 0.25)
	if not low.is_empty() and g.rock(p + Vector3.UP * 0.25) > -0.2:      # nelle insenature il fondo si sa gia'
		return Vector3(p.x, low[3], p.z) if low[0] < -0.12 and absf(low[3] - p.y) < 0.6 else NONE
	var q := p + Vector3.UP * 0.6
	if g.sdf(q) > -0.2: return NONE
	var f := g.drop(q, 1.6)
	if q.y - f.y > 1.5 or g.normal(f, 0.4).y < 0.7: return NONE
	var lo := 0.0      # drop va a passi di 25 cm: qui serve il punto esatto
	var hi := 0.25
	for i in 5:
		var m := (lo + hi) * 0.5
		if g.sdf(f + Vector3.DOWN * m) > 0.0: hi = m
		else: lo = m
	f.y -= lo
	return f if absf(g.sdf(f)) < 0.12 else NONE

func _physics_process(dt: float) -> void:
	if not Net.is_host() or not Net.running: return
	_acc += dt
	if _acc < 0.1: return
	var tg := enemies._targets()
	for id in all:
		var z: Dictionary = all[id]
		var who := []
		var d := 40.0
		for t in tg:
			var l: float = z.pos.distance_to(t[1] - Vector3.UP)
			if l < d: d = l; who = t
		if not who.is_empty(): _think(z, _acc, who, d)
	_acc = 0.0

func _think(z: Dictionary, dt: float, who: Array, d: float) -> void:
	z.cool -= dt
	z.scare -= dt
	var feet: Vector3 = who[1] - Vector3.UP
	var to := Vector3(feet.x - z.pos.x, 0, feet.z - z.pos.z)
	var close: bool = d < 8.0 and absf(feet.y - z.pos.y) < 1.5 and enemies.raiders.sees(z.pos + Vector3.UP * 0.4, who[1])
	if z.kind <= SNAKE:
		var reach: float = Bal.PET_REACH[z.kind]
		if z.wind > 0.0:
			z.wind -= dt
			if z.wind > 0.0: return
			z.cool = Bal.PET_COOL
			if close and to.length() < reach + 0.3 and absf(feet.y - z.pos.y) < 1.0: Net.hit_player(who[0], "venom", Bal.PET_VENOM[z.kind], z.pos + Vector3.UP * 0.2)
			return
		if close and d < Bal.PET_WARN:
			_face(z, to)
			z.near += dt
			if to.length() < reach:
				z.st = WARN
				if z.near > Bal.PET_PATIENCE and z.cool <= 0.0:
					z.st = STRIKE
					z.wind = Bal.PET_WIND
					Net.send_effect("critter_bite", [z.id])
			elif z.kind == SCORPION and z.near > Bal.PET_PATIENCE: _go(z, to.normalized(), RUN, dt)      # lo scorpione avanza, il serpente aspetta
			else: z.st = WARN
			return
		z.near = 0.0
	elif (close and d < Bal.PET_FLEE) or z.scare > 0.0:
		if z.kind == ARMADILLO and d < 1.8 or not _go(z, -to.normalized(), RUN, dt): z.st = WARN if z.kind == ARMADILLO else IDLE      # senza scampo si appallottola
		return
	z.t -= dt
	if z.t <= 0.0:
		z.t = randf_range(2.0, 6.0)
		var a := randf() * TAU
		z.dir = Vector3.ZERO if randf() < 0.55 else Vector3(cos(a), 0, sin(a))
		if z.pos.distance_to(z.home) > 6.0: z.dir = Vector3(z.home.x - z.pos.x, 0, z.home.z - z.pos.z).normalized()
	if z.dir == Vector3.ZERO or not _go(z, z.dir, WALK, dt):
		z.st = IDLE
		z.dir = Vector3.ZERO

func _face(z: Dictionary, d: Vector3) -> void:
	if d.length() > 0.05: z.yaw = lerp_angle(z.yaw, atan2(-d.x, -d.z), 0.35)

func _go(z: Dictionary, dir: Vector3, st: int, dt: float) -> bool:
	var sp: float = SPEED[z.kind][st - 1]
	for a: float in [0.0, 0.7, -0.7, 1.4, -1.4]:
		var d := dir.rotated(Vector3.UP, a)
		if floor_at(gen, z.pos + d * 0.6) == NONE: continue
		var g := floor_at(gen, z.pos + d * sp * dt)
		if g == NONE or absf(g.y - z.pos.y) > 0.35 or gen.water_at(g).x > 0.1: continue
		z.pos = g
		z.st = st
		_face(z, d)
		return true
	return false

## Solo host.
func hurt(id: int, dmg: float) -> void:
	if not all.has(id): return
	var z: Dictionary = all[id]
	z.hp -= dmg
	z.scare = 5.0
	if z.hp > 0.0: return
	all.erase(id)
	Net.send_effect("critter_die", [id])
	enemies.director._bags[Net._next] = 180.0
	Net.drop_items(z.pos + Vector3.UP * 0.05, {"meat": Bal.PET_MEAT[z.kind]})

# ------------------------------------------------------------- rete e corpi

func packet(c: Vector3) -> PackedFloat32Array:
	var near := []
	for id in all:
		var d: float = all[id].pos.distance_squared_to(c)
		if d < 30.0 * 30.0: near.append([d, all[id]])
	near.sort_custom(func(a, b): return a[0] < b[0])
	var out := PackedFloat32Array()
	for n in near.slice(0, 5):
		var z: Dictionary = n[1]
		out.append_array([z.id, z.pos.x, z.pos.y, z.pos.z, z.yaw, z.st, z.hp, 0.0])
	return out

## Corpo con la livrea scelta: [nodo, AnimationPlayer].
static func model(k: int, skin: int) -> Array:
	var n := Node3D.new()
	var m: Node3D = load(DIR + FILES[k] + ".glb").instantiate()
	m.rotation.y = PI
	m.scale = Vector3.ONE * Bal.PET_SCALE[k]
	n.add_child(m)
	var mt := StandardMaterial3D.new()
	mt.albedo_texture = load(DIR + "%s_%s.png" % [FILES[k], SKINS[k][skin % 3]])
	mt.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# Conserva la livrea e le UV animate. Dettaglio nella stessa parametrizzazione.
	mt.normal_enabled=true
	mt.normal_texture=load("res://assets/strati/n%d.res"%[6,4,4,2,8][k])
	mt.normal_scale=.58
	mt.detail_enabled=true
	mt.detail_blend_mode=BaseMaterial3D.BLEND_MODE_MUL
	mt.detail_albedo=load("res://assets/strati/d%d.res"%[6,4,4,2,8][k])
	mt.roughness = 0.85
	for x: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false): x.material_override = mt
	return [n, m.find_children("*", "AnimationPlayer", true, false)[0]]

func see(a: PackedFloat32Array) -> void:
	var id := int(a[0])
	if _gone.has(id) or not has_model(SCORPION): return
	var p := Vector3(a[1], a[2], a[3])
	if not vis.has(id):
		var b := model(id % 4, id / 4)
		b[0].position = p
		add_child(b[0])
		for c in 4: (b[1] as AnimationPlayer).get_animation(CLIPS[id % 4][c]).loop_mode = Animation.LOOP_LINEAR
		vis[id] = {"n": b[0], "a": b[1], "p": p, "yaw": a[4], "y": a[4], "st": -1, "up": Vector3.UP, "t": 0.0, "snd": 0.0}
	var v: Dictionary = vis[id]
	if v.p.distance_squared_to(p) > 0.0001 or v.st < 0: v.up = gen.normal(p, 0.4)
	v.p = p; v.y = a[4]; v.t = 0.0
	if int(a[5]) != v.st:
		v.st = int(a[5])
		var pace := 1.0
		if v.st in [WALK, RUN]: pace = PACE[id % 4][v.st - 1]
		v.a.play(CLIPS[id % 4][v.st], 0.2 if v.st != STRIKE else 0.05, pace)

## Centro e raggio per chi colpisce.
func ball(id: int) -> Array:
	return [vis[id].n.position + vis[id].up * 0.15, [0.34, 0.42, 0.36, 0.36][id % 4]]

## Colpita: sobbalza e si schiaccia.
func felt(id: int, dir: Vector3, force: float) -> void:
	if not vis.has(id): return
	var v: Dictionary = vis[id]
	v.n.position += Vector3(dir.x, 0.0, dir.z) * 0.3 * force + v.up * 0.12
	var m: Node3D = v.n.get_child(0)
	var s := Vector3.ONE * float(Bal.PET_SCALE[id % 4])
	m.scale = s * Vector3(1.25, 0.6, 1.25)
	m.create_tween().tween_property(m, "scale", s, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func effect(kind: String, id: int) -> void:
	if not vis.has(id):
		if kind == "critter_die": _gone[id] = true
		return
	var v: Dictionary = vis[id]
	if kind == "critter_bite":
		Sfx.at("sting", v.n.position, -6.0, 1.5)
		return
	_gone[id] = true
	vis.erase(id)
	v.a.play("Death", 0.1)
	Sfx.at("proiettile",v.n.position,-8.,1.16)
	_dead.append([v.n, 40.0])

func _process(dt: float) -> void:
	for id in vis.keys():
		var v: Dictionary = vis[id]
		v.t += dt
		if v.t > 1.0:
			v.n.queue_free()
			vis.erase(id)
			continue
		var n: Node3D = v.n
		n.position = n.position.lerp(v.p, 1.0 - exp(-dt * 10.0)) if n.position.distance_to(v.p) < 4.0 else v.p
		v.yaw = lerp_angle(v.yaw, v.y, 1.0 - exp(-dt * 8.0))
		n.basis = n.basis.orthonormalized().slerp(Basis(Quaternion(Vector3.UP, v.up)) * Basis(Vector3.UP, v.yaw), 1.0 - exp(-dt * 10.0))
		v.snd -= dt
		if v.st == WARN and id % 4 <= SNAKE and v.snd <= 0.0:
			v.snd = 1.1 if id % 4 == SNAKE else 0.7
			if id % 4 == SNAKE: Sfx.at("rattle", n.position, -2.0, randf_range(0.95, 1.05))
			else: Sfx.at("scurry", n.position, -12.0, 2.4)
	for i in range(_dead.size() - 1, -1, -1):
		_dead[i][1] -= dt
		if _dead[i][1] <= 0.0:
			_dead[i][0].queue_free()
			_dead.remove_at(i)

# ------------------------------------------------------------- l'asino al bivacco

## Fermo accanto al fuoco, mai sulla via d'uscita ne' dove si nasce.
static func mule_spot(g: CaveGen) -> Vector3:
	var side := (g.path[1] - g.start_pos).normalized().rotated(Vector3.UP, 1.9)
	var fire := g.drop(g.start_pos + side * 2.6 + Vector3.UP * 1.5)
	var tent := g.drop(g.start_pos + side * 6.2 + Vector3.UP * 2.0)
	var best := NONE
	var score := 1e9
	for i in 96:
		var q := g.start_pos + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 24.0) * (4.0 + i / 24 * 1.0)
		var p := floor_at(g, g.drop(q + Vector3.UP * 1.5, 6.0))
		if p == NONE or absf(p.y - g.start_pos.y) > 1.2 or p.distance_to(fire) < 2.4 or p.distance_to(tent) < 3.0 or g.water_at(p).x > 0.0: continue
		var way := 1e9
		for k in mini(g.path.size() - 1, 6): way = minf(way, Geometry3D.get_closest_point_to_segment(p, g.path[k], g.path[k + 1]).distance_to(p))
		var up := g.gate(true)
		if not up.is_empty(): way = minf(way, Geometry3D.get_closest_point_to_segment(p, g.start_pos, up.door).distance_to(p))
		if way < 2.2 or g.sdf(p + Vector3.UP * 1.4) > -1.35: continue
		var tilt := 0.0
		for a in 6:
			var f := g.drop(p + Vector3.UP + Vector3.FORWARD.rotated(Vector3.UP, a * TAU / 6.0) * 0.9, 4.0)
			tilt = maxf(tilt, absf(f.y - p.y))
		var s := tilt * 4.0 + p.distance_to(fire) * 0.2
		if tilt < 0.45 and s < score: score = s; best = p
	return best

static func mule(g: Game) -> Node3D:
	if not has_model(4): return null
	var p := mule_spot(g.gen)
	if p == NONE: return null
	var b := model(4, g.gen.seed_v)
	var n: Node3D = b[0]
	var side := (g.gen.path[1] - g.gen.start_pos).normalized().rotated(Vector3.UP, 1.9)
	var fire := g.gen.start_pos + side * 2.6
	n.name = "Asino"
	n.position = p
	n.rotation.y = atan2(-(fire.x - p.x), -(fire.z - p.z)) + 0.9      # di tre quarti verso il fuoco
	g.add_child(n)
	var body := StaticBody3D.new()
	body.collision_layer = 4
	body.collision_mask = 0
	var c := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(0.7, 1.5, 1.7)
	c.shape = bx
	c.position = Vector3(0, 0.85, 0)
	body.add_child(c)
	n.add_child(body)
	var an: AnimationPlayer = b[1]
	an.get_animation("Idle").loop_mode = Animation.LOOP_NONE
	an.get_animation("Graze").loop_mode = Animation.LOOP_NONE
	an.animation_finished.connect(func(was: StringName) -> void:
		var next: String = {"GrazeIn": "Graze", "Graze": "GrazeOut"}.get(String(was), "")
		if next == "": next = "Idle" if was != "Idle" else ["GrazeIn", "Shake", "HeadShake", "Idle", "GrazeIn", "PawGround"].pick_random()
		an.play(next, 0.25))
	an.play("Idle")
	return n
