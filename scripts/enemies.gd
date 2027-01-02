class_name Enemies
extends Node3D
## Ragni e vermi. L'host li simula usando solo gen.sdf() e gen.normal(): niente fisica, niente blocchi caricati.
## Tane e zone infestate nascono dal seed con un RNG separato, quindi ogni PC le vede uguali senza inviarle.
## I ragni viaggiano a ~12 Hz, solo verso chi e' vicino. I vermi sono eventi: chi viene attaccato decide se ha schivato.

const Fauna=preload("res://scripts/fauna.gd")
const View=preload("res://scripts/fauna_view.gd")
const Ronda := preload("res://scripts/ronda.gd")
var fauna=Fauna.new()
const SpiderGait = preload("res://scripts/spider_gait.gd")
const HZ := 1.0 / 20.0        ## passo della simulazione
const HOVER := 0.32           ## distanza del corpo dalla roccia
enum { HOME, STALK, ATTACK, FLEE }

var game: Game
var gen: CaveGen
var nests: Array[Dictionary] = []     ## {pos, sp: [ragni]}
var zones: Array[Dictionary] = []     ## {holes: [[pos, normale]], ag, cool, warned}
var raiders: Raiders
var director: Director
var zombies: Zombies
var bosses: Bosses
var critters: Critters
var lair := -1                        ## hall del boss: niente tane ne' zombie
var mates: Mates
var shots: Shots
var sims := {}                        ## id -> ragno (solo host)
var _vis := {}                        ## id -> {n: nodo, p, up, t, gait, st}
var _worms := []
var _acc := 0.0
var _send := 0.0
var _mat: ShaderMaterial
var _hunt_snd := 0.0
var _half := 0
var _next_id := 0
var _told := false
var _dead := []                       ## carcasse: {n, t}
static var _spider: ArrayMesh
static var _worm: ArrayMesh

func _ready() -> void:
	gen = game.gen
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/creature.gdshader")
	Patina.bank(_mat)
	if _spider == null:
		_spider = _spider_mesh()
		_worm = _worm_mesh()
	lair = Bosses.lair_of(gen)
	fauna.survey(gen,lair)
	_place()
	raiders = Raiders.new()
	raiders.enemies = self
	raiders.game = game
	add_child(raiders)
	shots = Shots.new()
	shots.enemies = self
	shots.game = game
	add_child(shots)
	director = Director.new()
	director.enemies = self
	director.game = game
	add_child(director)
	zombies = Zombies.new()
	zombies.enemies = self
	zombies.game = game
	add_child(zombies)
	if Net.is_host():
		npc_target()
		raiders.settle()
		_populate()
	bosses = Bosses.new()
	bosses.enemies = self
	bosses.game = game
	add_child(bosses)
	critters = Critters.new()
	critters.enemies = self
	critters.game = game
	add_child(critters)
	mates = Mates.new()
	mates.enemies = self
	mates.game = game
	add_child(mates)
	Net.foes.connect(_on_foes)
	Net.foe_hit.connect(_on_hit)
	Net.foe_struck.connect(_on_struck)
	Net.foe_parried.connect(_on_parried)
	Net.effect.connect(_on_effect)

# ------------------------------------------------------------ dove abitano

func _place() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([gen.seed_v, gen.level, "nemici"])
	var last: int = gen.halls[-1].band
	for c in gen.caches:      # munizioni nelle casse e sui cadaveri
		if c.has("rich") or c.kind == "stash": continue
		if rng.randf() < 0.8: c.items["bullets"] = rng.randi_range(8, 24)
		if rng.randf() < 0.6: c.items["shells"] = rng.randi_range(4, 10)
	_arm()
	_schemas()
	var wide: Array[Dictionary] = gen.halls + gen.rooms
	for hi in wide.size():
		var H: Dictionary = wide[hi]
		var room := hi >= gen.halls.size()
		if room and H.r < 7.5: continue
		if H.band < 1 or H.band >= last: continue
		var f := gen.danger(H.pos.y)
		var roll := rng.randf()
		var a := rng.randf() * TAU
		var n := rng.randi_range(1, 2) + int(round(f * rng.randf_range(0.5, 2.0))) + gen.level / 3
		if room: n = mini(n, 3)
		var odds: Vector2 = Bal.ROOM_NESTS if room else Bal.SPIDER_NESTS
		if hi == lair or roll > lerpf(odds.x, odds.y, f) * (Bal.HOLE_FOES if room and gen.links[H.link].kind == "buco" else 1.0): continue
		# tana in alto sulla parete, lontana dalle luci fisse
		var d := Vector3(cos(a), rng.randf_range(0.25, 0.7), sin(a)).normalized()
		var t := gen.march(H.pos, d, 45.0)
		if t < 3.0: continue
		var p: Vector3 = H.pos + d * (t - HOVER)
		# spesso la tana sta dietro una roccia o dentro un cratere
		var hid := gen.hides.filter(func(x): return x.hall == hi)
		var pick := rng.randi()
		if rng.randf() < 0.7 and not hid.is_empty():
			var x: Dictionary = hid[pick % hid.size()]
			p = x.pos + gen.normal(x.pos, 1.0) * 0.6
		for k in 10: p += gen.normal(p, 0.5) * clampf(gen.sdf(p) + HOVER, -0.6, 0.6)
		if absf(gen.sdf(p) + HOVER) > 0.25 or _fixed_light(p) or gen.sheltered(p): continue
		var nest := {"pos": p, "n": gen.normal(p), "sp": [], "max": some(mini(n, 6) * Net.swarm), "grow": 0.0, "mad": 0.0, "f": f, "hall": -1 if room else hi, "alert": 0.0}
		nests.append(nest)
		game.later(p, 60.0, _web.bind(nest.pos, nest.n, rng.randi()))
	# nelle gallerie ce ne sono piu' che nelle sale: piccole tane sul soffitto
	for l in gen.links:
		var pts: PackedVector3Array = l.pts
		var left := rng.randf_range(20.0, 90.0)
		for i in range(1, pts.size()):
			var len := pts[i].distance_to(pts[i - 1])
			while left < len:
				var q := pts[i - 1].lerp(pts[i], left / len)
				left += 90.0
				var f := gen.danger(q.y)
				var roll := rng.randf()
				var a := rng.randf() * TAU
				var n := rng.randf_range(1.5, 2.5 + f)
				if roll > lerpf(Bal.TUNNEL_NESTS.x, Bal.TUNNEL_NESTS.y, f) or gen.off_top(q) < 70.0 or gen.sdf(q) > -0.8: continue
				var t := gen.march(q, Vector3(cos(a) * 0.6, 0.8, sin(a) * 0.6), 14.0)
				if t < 1.0: continue
				var p := q + Vector3(cos(a) * 0.6, 0.8, sin(a) * 0.6) * (t - HOVER)
				for k in 10: p += gen.normal(p, 0.5) * clampf(gen.sdf(p) + HOVER, -0.6, 0.6)
				if absf(gen.sdf(p) + HOVER) > 0.25 or _fixed_light(p) or gen.sheltered(p): continue
				var nest := {"pos": p, "n": gen.normal(p), "sp": [], "max": some(n * Net.swarm), "grow": 0.0, "mad": 0.0, "f": f, "hall": -1, "alert": 0.0}
				nests.append(nest)
			left -= len
	for i in gen._pa.size():
		if gen._fl[i] != 0.0 or gen._ab[i].y > -14.0: continue
		var top: Vector3 = gen._pa[i]
		var f := gen.danger(top.y)
		if rng.randf() > lerpf(Bal.WORM_ZONES.x, Bal.WORM_ZONES.y, f) * (Bal.HOLE_FOES if gen._shaft.has(i) else 1.0) * thin() or top.y > -90.0: continue
		var holes := []
		for k in clampi(int(-gen._ab[i].y / 7.0), 4, 14):
			var c: Vector3 = top + gen._ab[i] * rng.randf_range(0.05, 0.95)
			var a := rng.randf() * TAU
			var d := Vector3(cos(a), 0, sin(a))
			var t := gen.march(c, d, 40.0)
			if t < 0.8: continue
			var p := c + d * t
			holes.append([p, gen.normal(p)])
		if holes.size() < 3: continue
		zones.append({"holes": holes, "ag": 0.0, "cool": 0.0, "warned": false, "hp": Bal.WORM_HP})
		game.later(holes[0][0], 130.0, _holes.bind(holes, rng.randi()))
	_inhabit()

## Nelle insenature: ogni tanto uno o due ragni piccoli, di rado il verme.
func _inhabit() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([gen.seed_v, gen.level, "abitanti"])
	for i in gen.coves.size():
		var c: Dictionary = gen.coves[i]
		if c.crack: continue
		var q: PackedVector3Array = c.pts
		var worm := r.randf() / maxf(0.01, thin())
		var web := r.randf() / maxf(0.01, thin())
		var j := r.randi_range(q.size() / 3, q.size() * 2 / 3)
		var many := r.randi_range(1, 2)
		if gen.off_top(q[0]) < 70.0 or gen.off_top(q[-1]) < 70.0: continue
		if worm < Bal.COVE_WORMS and q.size() > 12:
			var holes := []
			for k in range(3, q.size() - 2, 5):
				var z: Vector2 = CaveGen.Insenature.size_at(c, k)
				holes.append([q[k] + Vector3.UP * z.y, Vector3.DOWN])
			if holes.size() < 2: continue
			zones.append({"holes": holes, "ag": 0.0, "cool": 0.0, "warned": false, "hp": Bal.WORM_HP, "cove": i})
			game.later(holes[0][0], 130.0, _holes.bind(holes, r.randi()))
		elif web < Bal.COVE_SPIDERS:
			var nest := {"pos": q[j] + Vector3.UP * HOVER * 0.6, "n": Vector3.UP, "sp": [], "max": many, "grow": 0.0, "mad": 0.0, "f": gen.danger(q[j].y), "hall": -1, "alert": 0.0, "tiny": true}
			nest.seats = []
			for k in many: nest.seats.append(q[clampi(j + k * 2, 1, q.size() - 2)])
			nests.append(nest)

## Si scende senza armi da fuoco: stanno nelle casse e addosso ai morti, le prime due pistole le piu' in alto.
func _arm() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = hash([gen.seed_v, gen.level, "armi"])
	var all := gen.caches.filter(func(c): return c.kind != "stash" and not c.has("vault"))
	all.sort_custom(func(a, b): return a.pos.y > b.pos.y)
	for i in all.size():
		var it: Dictionary = all[i].items
		for k in Bal.FIND: if g.randf() < Bal.FIND[k]: it[k] = 1
		if i < 2: it["pistol"] = 1
		if it.has("pistol"): it["bullets"] = it.get("bullets", 0) + 16
		if it.has("shotgun"): it["shells"] = it.get("shells", 0) + 8
		for k: String in ["pistol", "shotgun"] + Bal.BLADES:      # piu' giu', armi migliori
			if not it.has(k): continue
			it.erase(k)
			it[Bal.better(k, g.randf(), gen.level, clampf(all[i].pos.y / gen.halls[-1].pos.y, 0.0, 1.0))] = 1
		if it.has("bow") or it.has("crossbow"): it["arrow"] = it.get("arrow", 0) + 12
		elif g.randf() < 0.18: it["arrow"] = g.randi_range(4, 9)
		if g.randf() < Bal.FIND_PART: it[Bal.PARTS[g.randi() % Bal.PARTS.size()]] = 1
		if it.has("foam"): it["foamcan"] = 1
		elif g.randf() < 0.12: it["foamcan"] = 1

## Schemi: uno o due per livello, nelle nicchie da raggiungere scalando se ce ne sono.
func _schemas() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = hash([gen.seed_v, gen.level, "schemi"])
	var all: Array = gen.caches.filter(func(c): return c.kind == "crate" and not c.has("vault"))
	var rich: Array = all.filter(func(c): return c.has("rich"))
	if rich.is_empty(): rich = all if not all.is_empty() else gen.caches.filter(func(c): return c.kind != "stash")
	if rich.is_empty(): return
	for i in Bal.SCHEMA_PER.x if Net.size < 0.5 else Bal.SCHEMA_PER.y:
		if rich.is_empty(): return
		rich.pop_at(g.randi() % rich.size()).schema = g.randi()

## Quota di posti abitati alle difficolta' piu' basse: 1 da "difficile" in su.
static func thin() -> float: return minf(1.0, Net.swarm / Bal.MOB_FULL)

## Numero intero che in media fa x: serve alla difficolta'.
static func some(x: float) -> int:
	return int(x) + int(randf() < x - floorf(x))

const Population := preload("res://scripts/population.gd")
var population = Population.new()
var _roster_rng := RandomNumberGenerator.new()
var _initial_capacity := -1
var _npc_goal := -1

## Congela il budget prima di piazzare le pattuglie, indipendente dal loro numero finale.
func npc_target() -> int:
	if _npc_goal < 0:
		_initial_capacity = zombies.men.size() + raiders.men.size()
		for n in nests: _initial_capacity += n.max
		_npc_goal = roundi(_initial_capacity * Bal.RAIDER_SHARE)
	return _npc_goal

## Le sole tane vengono piazzate prima di conoscere il numero di posti a terra.
## Si popolano una volta sola, dopo settle. Nessun rimpiazzo al risveglio degli NPC.
func _populate() -> void:
	_roster_rng.seed = hash([gen.seed_v, gen.level, "popolazione"])
	var space := []
	var coves := []
	for n in nests:
		for i in n.max:
			if n.has("tiny"): coves.append(n)
			else: space.append(n)
	var core := []
	var optional := []
	var priority := []
	var claimed := {}
	var inhabited := {}
	# Conservare il guardiano o almeno un abitante per borgo: l'ultimo apre la ricompensa.
	for z in zombies.men.values():
		if z.has("chief"):
			core.append(z)
			claimed[z.borgo] = true
	var all_z := zombies.men.values()
	Population.shuffle(all_z,_roster_rng)
	for z in all_z:
		if z.has("chief"): continue
		if z.has("borgo") and not claimed.has(z.borgo):
			core.append(z)
			claimed[z.borgo] = true
		elif z.has("house") and not inhabited.has(z.get("borgo",-1)):
			inhabited[z.get("borgo",-1)] = true
			priority.append(z)
		else: optional.append(z)
	priority.append_array(optional)
	var target := npc_target()
	var people := raiders.men.size()
	# Non compensare con altri mostri eventuali posti umani impraticabili.
	var total := _initial_capacity - maxi(0,target-people)
	if people > 0 and people < target:
		total = mini(total, roundi(people / Bal.RAIDER_SHARE))
	# Su mappe dense di borghi, i posti iniziali sono quasi tutti dentro
	# case. Una nuova presenza per tana ordinaria alla volta, massimo sei
	# in tutto, senza aumentare il budget del livello. Solo se necessaria.
	var spare := []
	for depth in range(1,6):
		var row := []
		for n in nests:
			if not n.has("tiny") and n.max > 0 and n.max <= depth: row.append(n)
		Population.shuffle(row,_roster_rng)
		spare.append_array(row)
	var p := Population.plan(total,people,space.size()+spare.size(),coves.size(),core.size(),zombies.men.size(),fauna.water.size(),Fauna.ready(),_roster_rng)
	for i in range(p.zombies-core.size(), priority.size()):
		var z: Dictionary = priority[i]
		if z.has("borgo"): zombies.folk[z.borgo] -= 1
		zombies.men.erase(z.id)
	Population.shuffle(space,_roster_rng)
	space.append_array(spare)
	Population.shuffle(coves,_roster_rng)
	for i in p.tiny: _spawn(coves[i],false,Fauna.BASE)
	for i in p.deck.size(): _spawn(space[i],false,p.deck[i])
	# Non far esaminare alle pattuglie anche le sedi rimaste vuote.
	for i in range(nests.size()-1,-1,-1):
		if nests[i].sp.is_empty(): nests.remove_at(i)
	for n in nests:
		n.max = n.sp.size()
		if n.has("tiny"):
			for i in n.sp.size():
				n.sp[i].pos = n.seats[i] + Vector3.UP * n.sp[i].hov
				n.sp[i].origin = n.sp[i].pos
			n.erase("seats")
		else: _scatter(n)


## Un ragno nuovo nella tana. Dopo la partenza conta solo per l'host, quindi qui il caso puo' essere libero.
func _spawn(nest: Dictionary, summoned:=false, species:=-1) -> void:
	var mix := Bal.SPIDER_MIX_TOP.lerp(Bal.SPIDER_MIX_DEEP, nest.f)
	var roll := randf()
	var size := 0 if roll < mix.x or nest.has("tiny") else (1 if roll < mix.y else 2)
	var Z: Dictionary = Bal.SPIDER_SIZES[size]
	var s := {"skill": "", "shot": randf_range(1.0, 4.0), "aim": 0.0, "eyes": 0.0, "see": false, "lost": 0.0, "chase": 0.0, "met": false, "grit": randf_range(Bal.SPIDER_CHASE.x, Bal.SPIDER_CHASE.y), "quit": 0.0, "dazz": 0.0, "blind": 0.0, "age": 0.0, "size": size, "hov": HOVER * Z.scale, "id": _next_id, "pos": nest.pos, "up": nest.n, "st": HOME, "nest": nest, "cool": 0.0, "side": 1.0 if randf() < 0.5 else -1.0, "hp": Z.hp,
		"t": randf() * 3.0, "best": 1e9, "stuck": 0.0, "off": Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 2.5}
	if species < 0:
		if summoned or nest.has("tiny"): species = Fauna.BASE
		elif Fauna.ready(): species = population.hunter(_roster_rng)
		else: return
	fauna.assign(s,gen,species)
	if species != Fauna.ROACH and s.species == Fauna.ROACH:
		# Niente suolo per un terrestre: al suo posto un ragno, che sta anche in parete.
		# Non trasformare questo posto misto in un moscone in eccesso.
		s.pos = nest.pos
		s.up = nest.n
		s.size = size
		s.hp = Z.hp
		s.hov = HOVER * Z.scale
		fauna.assign(s,gen,Fauna.BASE)
	_next_id += 1
	nest.sp.append(s)
	sims[s.id] = s

## All'inizio non stanno ammucchiati alla tana: uno resta li', gli altri sono gia' in giro fra la sala e le gallerie attorno.
func _scatter(nest: Dictionary) -> void:
	for i in range(1, nest.sp.size()):
		var s: Dictionary = nest.sp[i]
		var k: int = s.get("species", 0)
		if k in [6, 7]: continue      # vivono nell'acqua: assign li ha gia' messi al loro posto
		for j in 5:
			var q := Ronda.stray(gen, nest.pos + nest.n * 1.2)
			if gen.off_top(q) < 70.0 or gen.sdf(q) > -0.7 or lair >= 0 and q.distance_to(gen.halls[lair].pos) < gen.halls[lair].r + 6.0: continue
			var up := Vector3.UP
			if k in [3, 5, 8]: q = fauna.floor_at(gen, q, Fauna.HEIGHT[k], 40.0)
			elif k != 4:
				var d := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
				var t := gen.march(q, d, 30.0)
				if t < 0.0: continue
				q += d * (t - s.hov)
				for n in 8: q += gen.normal(q, 0.5) * clampf(gen.sdf(q) + s.hov, -0.6, 0.6)
				if absf(gen.sdf(q) + s.hov) > 0.25: continue
				up = gen.normal(q, 0.6)
			if q == Vector3.INF or _fixed_light(q) or gen.in_cove(q) >= 0 or gen.sheltered(q): continue
			s.pos = q
			s.up = up
			s.origin = q
			break

func _fixed_light(p: Vector3) -> bool:
	if gen.off_top(p) < 60.0: return true
	for r in gen.rests:
		if r.pos.distance_to(p) < 14.0: return true
	return false

# --------------------------------------------------------------- simulazione

## Chi e' in caverna: [id, petto, torcia, in parete o appeso, direzione della torcia]
func _targets() -> Array:
	var out := []
	for id in Net.states:
		if not Net.players.has(id) or Net.players[id].status != "cave": continue
		var s: Array = Net.states[id]
		if gen.sheltered(s[0]): continue      # nei rifugi in fondo ai vicoli ciechi non entra e non mira nessuno
		var m := int(s[3]) % 10
		var hang := int(s[3]) >= 10 and int(s[3]) < 20
		out.append([id, s[0] + Vector3.UP * (0.35 if int(s[3]) >= 40 else 0.65 if int(s[3]) >= 20 else 1.0), bool(s[4]), m == Player.M.CLIMB or hang, aim_dir(s[1], s[2]), s[5]])
	return out

## Il giocatore piu' vicino a un punto: chi ha sparato da li'. 0 se non c'e' nessuno.
func nearest_to(p: Vector3) -> int:
	var id := 0
	var bd := 6.0
	for t in _targets():
		if t[1].distance_to(p) < bd: bd = t[1].distance_to(p); id = t[0]
	return id

static func aim_dir(yaw: float, pitch: float) -> Vector3:
	return Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3.FORWARD

static func reach_of(s: Dictionary) -> float:
	if s.get("species", 0) == Fauna.LIZARD: return Fauna.REACH[Fauna.LIZARD]
	return 1.1 + 0.65 * Bal.SPIDER_SIZES[s.size].scale

## Vero se il punto sta nel fascio di una torcia.
static func in_beam(p: Vector3, t: Array, reach := Bal.SPIDER_LIGHT) -> bool:
	if not t[2]: return false
	var v: Vector3 = p - t[1]
	var l := v.length()
	return l < reach and v.dot(t[4]) > l * cos(deg_to_rad(Bal.TORCH_ANGLE))

## La zona illuminata che contiene un punto (melma, bracieri, bivacco): [centro, raggio] o [].
## Le torce non contano: fanno un fascio, non un rifugio.
func light_on(p: Vector3) -> Array:
	var best := []
	var deep := 0.0
	var src := []
	for b in game._balls:
		if b.t > 6.0: src.append([b.m.position, 5.0])
	for i in Net.lit: src.append([gen.braziers[i], 15.0])
	for i in game.lamps: src.append([game.lamps[i], Bal.LAMP_R])
	for b in game.magic.lights(): src.append([b.pos, Bal.LAMP_R * b.k])
	for t in gen.tops: src.append([t, 40.0])
	for s in src:
		var d: float = s[1] - s[0].distance_to(p)
		if d > deep: deep = d; best = s
	return best

func _physics_process(dt: float) -> void:
	# La posa è locale anche sull'ospite. La simulazione della caccia resta dell'host.
	for v: Dictionary in _vis.values():
		if v.species==0 and v.gait.pending and v.gait.near_ground:
			v.gait.sample_floor(get_world_3d().direct_space_state)
	if not Net.is_host() or not Net.running: return
	_acc += dt
	if _acc >= HZ * 0.5:
		# meta' dei ragni per volta: stesso lavoro, picchi dimezzati
		var tg := _targets()
		_half = 1 - _half
		_spiders(_acc, tg)
		_worm_ai(_acc, tg)
		_acc = 0.0
	_send -= dt
	if _send <= 0.0:
		_send = 1.0 / 12.0
		_broadcast()

func _spiders(dt: float, only: Array) -> void:
	fauna.listen(dt,only)
	var tg := only + raiders.as_targets() + mates.as_targets()
	_roll_t -= dt
	if _roll_t <= 0.0:
		_roll_t = 0.25
		_enlist(only)
	_beat += 1
	var room := int(Bal.SPIDER_ACTIVE * clampf(Net.swarm, 1.0, 2.0))
	for nest in nests:
		farm_tick(nest,dt)
	# nessuno resta congelato, nemmeno in una sala piena: i piu' lontani, e chi gira senza preda, pensano solo piu' di rado
	for i in _roll.size():
		var s: Dictionary = _roll[i][1]
		if not sims.has(s.id): continue
		var every := 2
		if s.get("victim", 0) == 0 and s.get("angry", 0.0) <= 0.0 and not s.has("leap"):
			if s.st == HOME and not s.nest.has("wild"): every = 4 if _roll[i][0] < 22.0 else 8
			elif i >= room: every = 4
		if (s.id + _beat) % every == 0: _think(s, dt * every, tg)

var _roll := []                ## chi e' abbastanza vicino da muoversi: [distanza, mostro], dal piu' vicino
var _roll_t := 0.0
var _beat := 0
var crowd := PackedVector3Array()      ## dove sono, per non andare tutti dalla stessa parte
func _enlist(only: Array) -> void:
	_roll.clear()
	crowd.clear()
	for nest in nests:
		var far := Bal.RAIDER_WAKE + 15.0 if nest.mad > 0.0 else 62.0
		for s in nest.sp:
			var near := INF
			for t in only: near = minf(near, s.pos.distance_to(t[1]))
			if near > far and not nest.has("wild") and s.get("victim", 0) == 0 and s.get("angry", 0.0) <= 0.0: continue      # le ondate arrivano da lontano, e da lontano tornano via
			_roll.append([near, s])
			crowd.append(s.pos)
	_roll.sort_custom(func(a, b): return a[0] < b[0])

func farm_tick(nest:Dictionary,dt:float) -> void:
	nest.mad=maxf(0.,nest.mad-dt)
	nest.alert=maxf(0.,nest.alert-dt)

## I ragni non saltano mai addosso: il balzo serve a spostarsi o a superare un ostacolo, l'ultimo tratto e' a piedi.
func _may_leap(s: Dictionary, p: Vector3) -> bool:
	if (s.get("size", 2) > 0 or s.get("species", 0) != 0) and gen.in_cove(p) >= 0: return false
	var far: float = s.pos.distance_to(p)
	var prey: Vector3 = s.get("prey", Vector3.INF)
	if prey == Vector3.INF: return far <= Bal.LEAP_MAX
	var land := p.distance_to(prey)
	if far <= Bal.LEAP_HOP: return land >= minf(Bal.LEAP_HOP + 1.0, s.pos.distance_to(prey))
	if land < minf(Bal.LEAP_NEAR, s.pos.distance_to(prey)): return false
	return far <= (Bal.LEAP_SEEN if s.see and land < Bal.LEAP_FAR else Bal.LEAP_MAX)

## Balzo: cerca attorno un punto della roccia piu' vicino alla meta, raggiungibile in linea retta nell'aria.
func _leap(s: Dictionary, goal: Vector3) -> bool:
	var o: Vector3 = s.pos + s.up * 0.5
	var gd := o.distance_to(goal)
	var best := gd - 1.5
	var to := Vector3.INF
	for i in 14:
		var d := (goal - o).normalized()
		if i > 0: d = (d + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * (0.3 + i * 0.08)).normalized()
		var t := gen.march(o, d, Bal.LEAP_MAX)
		if t < 0.0:
			# nel vuoto: si lascia cadere sotto il punto piu' lontano
			var q := o + d * minf(gd, 26.0)
			var g := gen.drop(q, 30.0)
			if gen.march(o, (g - o).normalized(), o.distance_to(g) - 0.8) >= 0.0: continue
			t = o.distance_to(g); d = (g - o).normalized()
		if t < 2.0: continue
		var p: Vector3 = o + d * (t - s.hov)
		if p.distance_to(goal) < best and _may_leap(s, p) and light_on(p).is_empty() and light_on(o.lerp(p, 0.33)).is_empty() and light_on(o.lerp(p, 0.66)).is_empty():
			best = p.distance_to(goal); to = p
	if to == Vector3.INF: return false
	s.leap = {"a": s.pos, "b": to, "t": 0.0, "len": maxf(0.35, s.pos.distance_to(to) / Bal.SPIDER_LEAP), "up": s.up, "n": gen.normal(to, 0.6)}
	Net.send_effect("leap", [s.size, s.pos, to, s.id, s.leap.len])
	s.stuck = 0.0
	s.best = 1e9
	return true

func _think(s: Dictionary, dt: float, tg: Array) -> void:
	var was: Vector3 = s.pos
	var up: Vector3 = s.up
	_pursue(s, dt, tg)
	if gen.sheltered(s.pos) and not gen.sheltered(was):      # sulla soglia di un rifugio torna indietro
		s.pos = was
		s.up = up
		s.st = HOME
		s.skill = ""
		s.erase("ro")

func _pursue(s: Dictionary, dt: float, tg: Array) -> void:
	s.cool -= dt
	s.t -= dt
	s.angry = s.get("angry", 0.0) - dt
	if s.get("species",0) >= Fauna.CHUP:
		fauna.step(self,s,dt,tg)
		return
	var shy := Bal.SHY.has(s.get("species", 0))
	if s.has("leap"):
		var l: Dictionary = s.leap
		l.t = minf(1.0, l.t + dt / l.len)
		s.pos = l.a.lerp(l.b, l.t)
		s.up = l.up.lerp(l.n, l.t).normalized() if l.up.dot(l.n) > -0.95 else l.n
		if l.t >= 1.0:
			s.erase("leap")
			s.cool = maxf(s.cool, 0.35)      # atterra e solo dopo morde
		return
	if shy and _shy(s, dt, tg): return
	var pos: Vector3 = s.pos
	var home: Vector3 = s.nest.pos + s.off
	var base: Vector3 = s.nest.pos if s.nest.has("wild") else s.get("base", s.nest.pos)      # da dove e' partito a cacciare: non se ne allontana troppo
	var T := []
	var bd := 1e9
	s.prey = Vector3.INF      # il piu' vicino, anche per chi ha rinunciato: nessuno atterra addosso
	for t in tg:
		var d: float = pos.distance_to(t[1])
		if s.prey == Vector3.INF or d < pos.distance_to(s.prey): s.prey = t[1]
		var sense := Bal.SPIDER_SENSE * (1.35 if s.st != HOME or s.nest.alert > 0.0 else 1.0)
		if t[0] < 0 and s.nest.mad > 0.0:
			d *= 0.6         # nella mischia pensa prima a chi gli spara gia' da un pezzo
			sense *= 1.5
		var free: bool = base.distance_to(t[1]) < Bal.SPIDER_LEASH or t[0] < 0 and s.nest.mad > 0.0
		if s.angry > 0.0:      # colpito: sa da dove e' arrivato, e ci va
			free = true
			sense = Bal.ANGRY_SENSE
			if t[1].distance_to(s.get("by", Vector3.INF)) < 5.0: d *= 0.3
		if d < bd and d < sense and free: bd = d; T = t
	_weary(s, T, dt)
	if s.quit > 0.0: T = []
	# contro gli esploratori la furia vince la paura della luce
	if not T.is_empty():
		bd = pos.distance_to(T[1])
	var brave: bool = not T.is_empty() and T[0] < 0 and s.nest.mad > 0.0
	var Z: Dictionary = Bal.SPIDER_SIZES[s.size]
	var goal := home
	var speed := 2.4
	var lamp := [] if brave else light_on(pos)
	# il fascio abbaglia per un attimo: scarta di lato, poi torna alla carica
	var beam := []
	s.dazz -= dt
	if s.size < 2 and not brave:
		if s.dazz <= 0.0:
			for t in tg:
				if in_beam(pos, t): beam = t; break
		if not beam.is_empty():
			s.blind += dt
			if s.blind > Bal.SPIDER_DAZZLE: s.blind = 0.0; s.dazz = 4.0
	if not beam.is_empty():
		s.st = FLEE
		var ax: Vector3 = beam[1] + beam[4] * (pos - beam[1]).dot(beam[4])
		var out: Vector3 = pos - ax
		goal = pos + (out.normalized() if out.length() > 0.2 else s.up.cross(beam[4]).normalized() * s.side) * 6.0
		speed = Z.speed * 1.2
	elif not lamp.is_empty():
		# la luce brucia: via, dalla parte opposta
		s.st = FLEE
		goal = pos + (pos - lamp[0]).normalized() * 6.0
		speed = Z.speed * 1.25
	elif T.is_empty():
		s.st = HOME
		if s.nest.has("wild"): speed = Z.speed * (0.7 if s.quit > 0.0 else 1.0)      # quelli in caccia non vagano: vengono a cercarti
		else:
			s.base = pos
			if s.stuck > 0.8: s.erase("ro"); s.stuck = 0.0; s.best = 1e9
			goal = Ronda.next(self, s, dt, _air(s), Ronda.CRAWL)
			speed = Z.speed * (0.7 if s.quit > 0.0 else Bal.ROAM_PACE)
			if goal == Vector3.INF: goal = pos + s.up.cross(Vector3(0.3, 0.9, 0.2)) * s.side * 4.0
	elif s.cool > 0.0 and s.st == ATTACK:
		# dopo il morso si stacca un attimo
		goal = pos + (pos - T[1]).normalized() * 4.0
		speed = 3.0
	elif not brave and not light_on(T[1]).is_empty():
		# preda illuminata: gira appena fuori dalla luce e aspetta
		s.st = STALK
		var ring := 0.0
		var L := light_on(T[1])
		ring = L[1] + 1.6
		var c: Vector3 = L[0]
		var d := pos.distance_to(c)
		if d > ring + 2.5: goal = c; speed = Z.speed * 0.75
		elif d < ring: goal = pos + (pos - c).normalized() * 4.0; speed = 3.5
		else:
			if s.t <= 0.0:
				s.t = randf_range(1.2, 4.0)
				if randf() < 0.35: s.side = -s.side
			goal = pos + (c - pos).cross(s.up).normalized() * s.side * 4.0
			speed = 1.7
	else:
		s.st = ATTACK
		goal = T[1]
		speed = Z.speed
		if T[0] > 0 and _shoot(s, T, bd, dt):
			speed = 0.0
		elif s.skill == "spit" and s.see and bd < 11.0 and bd > 4.0:
			# chi sputa resta a distanza e gira di lato
			goal = pos + (T[1] - pos).cross(s.up).normalized() * s.side * 4.0
			speed = 2.2
		if not shy and bd < reach_of(s) and s.cool <= 0.0 and raiders.sees(pos,T[1]):
			s.cool = Bal.SPIDER_COOL
			Net.send_effect("spider_bite", [s.id, (T[1]-pos).normalized()])
			if T[0] <= -Mates.BASE: mates.hurt(-T[0], Z.bite)
			elif T[0] < 0: raiders.hurt(-T[0], Z.bite, 0)
			else: Net.hit_player(T[0], "spider", Z.bite, pos)
	if s.nest.has("way") and s.st in [ATTACK, HOME] and s.cool <= 0.0:
		# chi e' in caccia, se non ti vede, segue la scia invece di puntare dritto contro la roccia
		s.look = s.get("look", 0.0) - dt
		if s.look <= 0.0:
			s.look = randf_range(0.3, 0.5)
			var eye: Vector3 = pos + s.up * 0.5
			s.erase("wp")
			if s.quit > 0.0: s.wp = director.way_back(s, s.nest, eye)
			elif T.is_empty() or not raiders.sees(eye, T[1]): s.wp = director.way_on(s, s.nest, eye)
		if s.has("wp"): goal = s.wp; speed = Z.speed * (0.7 if s.quit > 0.0 else 1.0)
	elif s.st == ATTACK and s.cool <= 0.0 and not s.see and T[0] > 0:
		# anche chi vive in una tana segue le tracce, invece di spingere contro la roccia
		s.look = s.get("look", 0.0) - dt
		if s.look <= 0.0:
			s.look = randf_range(0.3, 0.5)
			s.wp = director.trail_to(T[0], pos + s.up * 0.5, T[1])
		goal = s.get("wp", goal)
	elif s.st == HOME and s.nest.has("wild") and pos.distance_to(home) < 1.5: speed = 0.0
	if s.st == ATTACK and s.cool <= 0.0 and bd < reach_of(s) - 0.25: speed = 0.0
	# bloccato dietro una sporgenza: aggira di lato per un po'
	var gd := pos.distance_to(goal)
	if speed > 0.0 and (s.st != FLEE) and not (s.st == STALK and speed < 3.0) and gd > 1.6 and s.cool <= 0.0:
		if gd < s.best - 0.3: s.best = gd; s.stuck = 0.0
		else: s.stuck += dt
		if s.stuck > 0.8 and (s.st != HOME or s.nest.has("wild")) and _leap(s, goal): return
		if s.stuck > 1.2: s.detour = 1.4; s.stuck = 0.0; s.best = 1e9; s.side = -s.side
	else: s.best = 1e9
	var dir := (goal - pos).normalized()
	if s.get("detour", 0.0) > 0.0:
		s.detour -= dt
		dir = (dir * 0.3 + dir.cross(s.up).normalized() * s.side).normalized()
	for o in s.nest.sp:
		if o != s:
			var v: Vector3 = pos - o.pos
			if v.length() < 1.5: dir += (v.normalized() if v.length() > 0.05 else s.off.normalized()) * 0.8; speed = maxf(speed, 1.0)
	crawl(s, dir, speed * dt)
	# schiuma fra lui e la preda: la rosicchia
	if s.st == ATTACK and not s.see and not gen.foams.is_empty():
		s.chew = s.get("chew", 0.0) + dt
		if s.chew > 0.6:
			s.chew = 0.0
			var fo := gen.foam_near(s.pos + (T[1] - s.pos).limit_length(1.0), 1.2)
			if fo != 0 and Net.elapsed() - _bitten.get(fo, -9.0) > Bal.GNAW_EVERY:
				_bitten[fo] = Net.elapsed()
				Net.hit_foam(fo, Bal.GNAW * (1 + s.size))
				Net.send_effect("snd", ["splat", s.pos, 1.7])
	# fermo sullo stesso spigolo mentre vorrebbe muoversi: rosicchia la schiuma, o salta via
	if speed <= 0.0 or s.pos.distance_to(s.get("was", Vector3.INF)) > 0.7:
		s.was = s.pos
		s.held = 0.0
		return
	s.held = s.get("held", 0.0) + dt
	if s.held < 1.6: return
	if _escape(s, goal): s.held = 0.0

var _bitten := {}

## Via da uno spigolo cieco: un balzo verso qualunque punto raggiungibile, meglio se vicino alla meta.
func _escape(s: Dictionary, goal: Vector3) -> bool:
	var o: Vector3 = s.pos + s.up * 0.5
	for k in 6:
		if gen.sdf(o) < -0.5: break
		o += gen.normal(o, 1.0) * 0.4
	var best := 1e9
	var to := Vector3.INF
	for i in 20:
		var d := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
		var t := gen.march(o, d, 16.0)
		if t < 1.2: continue
		var p: Vector3 = o + d * (t - s.hov)
		if absf(gen.sdf(p) + s.hov) > 0.4 or p.distance_to(s.pos) < 1.5 or not _may_leap(s, p): continue
		if p.distance_to(goal) < best: best = p.distance_to(goal); to = p
	if to == Vector3.INF: return false
	s.leap = {"a": s.pos, "b": to, "t": 0.0, "len": maxf(0.3, s.pos.distance_to(to) / Bal.SPIDER_LEAP), "up": s.up, "n": gen.normal(to, 0.6)}
	Net.send_effect("leap", [s.size, s.pos, to, s.id, s.leap.len])
	s.stuck = 0.0
	s.best = 1e9
	return true

## BGE e Recluse: colpiscono solo da lontano e scappano da chiunque si avvicini. Falso se non c'e' nessuno da cui stare lontani.
func _shy(s: Dictionary, dt: float, tg: Array) -> bool:
	var pos: Vector3 = s.pos
	var keep: float = Bal.SHY[s.species]
	var T := []
	var bd := 1e9
	var near := 1e9
	var foe := Vector3.ZERO
	var away := Vector3.ZERO
	for t in tg:
		var d: float = pos.distance_to(t[1])
		if d < near: near = d; foe = t[1]
		if d < keep + 6.0: away += (pos - t[1]) / maxf(d * d, 0.1)
		if t[0] > 0 and d < bd: bd = d; T = t      # si tira solo ai giocatori
	if near > (Bal.ANGRY_SENSE if s.angry > 0.0 else Bal.SPIDER_LEASH + 5.0):
		s.st = HOME
		return false
	s.prey = foe
	s.quit = 0.0
	s.chase = 0.0
	s.flee = s.get("flee", 0.0) - dt
	_weary(s, T, dt)
	s.quit = 0.0
	var scared: bool = near < keep or s.angry > 0.0 and near > Bal.WEB_RANGE.y      # colpito da piu' lontano di quanto possa rispondere: se ne va
	# prende la mira solo se ha spazio; col filo teso, se la preda gli arriva vicino, corre via tirandosela dietro
	if not T.is_empty() and bd < Bal.WEB_RANGE.y and (s.aim > 0.0 or s.get("hold", 0.0) > 0.0 or near > keep * 0.45):
		if _shoot(s, T, bd, dt) and (s.aim > 0.0 or near > 6.0):
			s.st = ATTACK
			return true
	if not scared:
		s.st = ATTACK if s.see else HOME
		s.stuck = 0.0
		if s.t <= 0.0:
			s.t = randf_range(1.5, 4.0)
			s.side = -s.side
		var way := (foe - pos).cross(s.up)
		if not s.see:      # non visto, gira per conto suo, ma mai verso chi teme
			var q: Vector3 = Ronda.next(self, s, dt, _air(s), Ronda.CRAWL)
			if q != Vector3.INF: way = q - pos
		_edge(s, way, 1.8 * dt, foe)
		if s.pos == pos:
			s.erase("ro")
			s.side = -s.side
			s.pinned = s.get("pinned", 0.0) + dt
			if s.pinned > 1.2: s.pinned = 0.0; _away(s, foe)      # in un angolo: se ne va con un balzo
		else: s.pinned = 0.0
		return true
	s.st = FLEE
	var Z: Dictionary = Bal.SPIDER_SIZES[s.size]
	if away.length() < 0.001: away = pos - foe
	s.think = s.get("think", 0.0) - dt
	if s.think <= 0.0:      # due volte al secondo guarda da che parte ci si allontana davvero, seguendo la roccia
		s.think = 0.5
		s.run = _way_out(s, away, foe)
	_edge(s, s.run, Z.speed * Bal.SHY_RUN * dt, foe)
	# in un angolo, o con qualcuno quasi addosso: via con un balzo
	if s.pos.distance_to(foe) - near < Z.speed * dt * 0.25: s.stuck += dt
	else: s.stuck = maxf(0.0, s.stuck - dt)
	if s.flee <= 0.0 and (s.stuck > 0.4 or near < 5.0):
		s.flee = Bal.SHY_LEAP if _away(s, foe) else 0.5
	return true

## Un punto libero appena sopra il ragno: da li' si guarda attorno.
func _air(s: Dictionary) -> Vector3:
	var o: Vector3 = s.pos + s.up * 0.5
	for k in 4:
		if gen.sdf(o) < -0.6: break
		o += gen.normal(o, 1.0) * 0.4
	return o

func _way_out(s: Dictionary, away: Vector3, foe: Vector3) -> Vector3:
	var p: Vector3 = s.pos
	var up: Vector3 = s.up
	var a := up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.BACK).normalized()
	var best := -1e9
	var out := away
	for i in 8:
		var d := a.rotated(up, i * TAU / 8.0)
		for j in 3: crawl(s, d, 1.0)
		var v: float = s.pos.distance_to(foe) + d.dot(away.normalized()) * 0.5
		if v > best: best = v; out = d
		s.pos = p
		s.up = up
	return out

## Un passo che non avvicina mai a chi si teme: se la roccia lo riporterebbe verso di lui, prova di lato e poi resta fermo.
func _edge(s: Dictionary, dir: Vector3, dist: float, foe: Vector3) -> void:
	var p: Vector3 = s.pos
	var up: Vector3 = s.up
	var d := p.distance_to(foe)
	var tan := dir - up * dir.dot(up)
	if tan.length() < 0.05: tan = up.cross(Vector3(0.3, 0.9, 0.2))
	for a: float in [0.0, 0.8, -0.8, 1.5, -1.5]:
		crawl(s, tan.rotated(up, a * s.side), dist)
		if s.pos != p and s.pos.distance_to(foe) >= d - 0.005: return
		s.pos = p
		s.up = up

## Balzo di fuga: il punto di roccia piu' lontano da chi si teme, senza passargli accanto.
func _away(s: Dictionary, foe: Vector3) -> bool:
	var o: Vector3 = s.pos + s.up * 0.5
	var now := o.distance_to(foe)
	var best := now + 3.0
	var to := Vector3.INF
	for i in 24:
		var d := ((o - foe).normalized() * 0.8 + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))).normalized()
		var t := gen.march(o, d, Bal.LEAP_MAX)
		if t < 2.0: continue
		var p: Vector3 = o + d * (t - s.hov)
		if (s.get("size", 2) > 0 or s.get("species", 0) != 0) and gen.in_cove(p) >= 0: continue
		if p.distance_to(foe) <= best or (p - s.pos).normalized().dot((s.pos - foe).normalized()) < 0.15: continue
		best = p.distance_to(foe)
		to = p
	if to == Vector3.INF: return false
	s.leap = {"a": s.pos, "b": to, "t": 0.0, "len": maxf(0.35, s.pos.distance_to(to) / Bal.SPIDER_LEAP), "up": s.up, "n": gen.normal(to, 0.6)}
	Net.send_effect("leap", [s.size, s.pos, to, s.id, s.leap.len])
	s.stuck = 0.0
	return true

## Nessuno insegue per sempre: chi non ti vede da un po' perde le tracce, chi ti insegue da troppo rinuncia.
func _weary(s: Dictionary, T: Array, dt: float) -> void:
	if s.quit > 0.0:
		s.quit -= dt
		if s.quit <= 0.0: s.met = false; s.lost = 0.0; s.chase = 0.0
		return
	if T.is_empty() or T[0] < 0:
		s.see = false
		if s.met: s.lost += dt
	else:
		s.eyes -= dt
		if s.eyes <= 0.0:
			s.eyes = randf_range(0.3, 0.5)
			s.see = raiders.sees(s.pos + s.up * 0.5, T[1])
			if s.see: s.met = true
		s.lost = 0.0 if s.see else s.lost + (dt if s.met else 0.0)
	if s.met: s.chase += dt
	if s.met and (s.lost > Bal.SPIDER_LOST or s.chase > s.grit):
		s.quit = 1e9 if s.nest.has("wild") else Bal.SPIDER_REST
		s.aim = 0.0

## Ragnatela o sputo. Vero mentre prende la mira o tiene il filo: in quei momenti sta fermo.
func _shoot(s: Dictionary, T: Array, d: float, dt: float) -> bool:
	if s.skill == "": return false
	s.shot -= dt
	var web: bool = s.skill == "web"
	if s.aim > 0.0:
		s.aim -= dt
		if s.aim > Bal.SHOT_LOCK or not s.has("aimed"): s.aimed = T[1]      # poi non corregge piu': chi si sposta la scampa
		if s.aim > 0.0: return true
		var o: Vector3 = s.pos + s.up * 0.4
		if s.cool > 0.0 or not raiders.sees(o, T[1]): return false      # colpito mentre mirava, o preda nascosta
		var dir: Vector3 = (s.aimed - o).normalized()
		var far: float = d + 2.0 if web else Bal.SPIT_RANGE.y
		var w := gen.march(o, dir, far)
		if w >= 0.0: far = w
		if s.skill=="spell":
			var mode:=3 if d<Bal.HEX_SLIDE.x else randi_range(0,1)
			Net.send_effect("lizard_cast",[s.id,o,o+dir*far,mode])
		elif web: Net.send_effect("web", [s.id, o, o + dir * far])
		else: Net.send_effect("spit", [s.size, o, o + dir * far, s.id])
		s.hold = Bal.WEB_TIME if web else 0.3
		return true
	if s.get("hold", 0.0) > 0.0:
		s.hold -= dt
		return true
	var r: Vector2 = Bal.WEB_RANGE if web else Bal.SPIT_RANGE
	if s.skill=="spell":r=Vector2(3.0,Bal.HEX_REACH)
	if s.shot > 0.0 or not s.see or d < r.x or d > r.y: return false
	var e: Vector2 = Bal.WEB_EVERY if web else Bal.SPIT_EVERY
	s.shot = randf_range(3.2,5.0) if s.skill=="spell" else randf_range(e.x, e.y)
	s.aim = Bal.SHOT_AIM
	Net.send_effect("spider_aim", [s.id])
	return true

## Un passo lungo la superficie, su pavimento, pareti e soffitto.
func crawl(s: Dictionary, dir: Vector3, dist: float) -> void:
	if dist <= 0.0: return
	var up: Vector3 = s.up
	var tan := dir - up * dir.dot(up)
	if tan.length() < 0.05: tan = up.cross(Vector3(0.3, 0.9, 0.2)) * s.side
	var left := dist
	var big: bool = s.get("size", 2) > 0 or s.get("species", 0) != 0
	while left > 0.0:
		var st := minf(left, 0.25)
		left -= st
		var went := false
		for a: float in [0.0, 0.6, -0.6, 1.3, -1.3, 2.1, -2.1]:      # spigolo impossibile: lo si costeggia
			var p: Vector3 = s.pos + tan.normalized().rotated(up, a * s.side) * st
			for k in 3:
				p += gen.normal(p, 0.5) * clampf(gen.sdf(p) + s.hov, -0.6, 0.6)
			if absf(gen.sdf(p) + s.hov) > 0.5 or p.distance_to(s.pos) < st * 0.25: continue
			if big and gen.in_cove(p) >= 0: continue      # nelle insenature passano solo i piccoli
			s.pos = p
			went = true
			break
		if not went: break
	s.up = up.lerp(gen.normal(s.pos, 0.6), 0.45).normalized()

# --------------------------------------------------------------------- vermi

func noise(p: Vector3, loud := false) -> void:
	if not Net.is_host(): return
	fauna.heard=2.5
	fauna.noise_at=p
	if loud:
		raiders.heard(p)
		for n in nests:
			if n.pos.distance_to(p) < 55.0: n.alert = 12.0
			for s in n.sp:      # chi e' vicino viene a vedere
				if s.st == HOME and not n.has("wild") and not Bal.SHY.has(s.get("species", 0)) and s.pos.distance_to(p) < Bal.ROAM_HEAR: Ronda.call_to(s, p)
		zombies.hear(p)
	for z in zones:
		var d := 1e9
		for h in z.holes: d = minf(d, h[0].distance_to(p))
		if d < 14.0: z.ag += Bal.WORM_NOISE
		elif d < 35.0: z.ag += Bal.WORM_NOISE * 0.35

func _worm_ai(dt: float, tg: Array) -> void:
	for z in zones:
		if z.hp <= 0.0: continue
		z.cool -= dt
		var prey := []
		for t in tg:
			if z.has("cove"):      # nelle insenature sente chi striscia, non chi si arrampica
				if gen.in_cove(t[1]) == z.cove: prey.append(t)
				continue
			if not t[3]: continue
			for h in z.holes:
				if h[0].distance_to(t[1]) < 9.0: prey.append(t); break
		if prey.is_empty():
			z.ag = maxf(0.0, z.ag - 0.02 * dt)
			if z.ag < 0.3: z.warned = false
			continue
		z.ag += (Bal.COVE_WORM if z.has("cove") else Bal.WORM_CLIMB) * prey.size() * dt
		var t: Array = prey[randi() % prey.size()]
		if z.ag > 0.55 and not z.warned:
			z.warned = true
			z.cool = maxf(z.cool, 2.5)
			var h: Array = z.holes[0]
			for o in z.holes: if o[0].distance_to(t[1]) < h[0].distance_to(t[1]): h = o
			Net.send_effect("tremor", [h[0], h[1], t[0]])
		if z.ag >= 1.0 and z.cool <= 0.0:
			# sbuca dalla roccia accanto alla preda: chi si sposta in tempo lo schiva
			var p: Vector3 = t[1]
			if z.has("cove"):      # esce da un buco che si vede, non dalla parete accanto: basta non fermarsi li' sotto
				for h in z.holes: if p == t[1] or h[0].distance_to(t[1]) < p.distance_to(t[1]): p = h[0]
				if p.distance_to(t[1]) > 3.0: continue
				z.ag = 0.3
				z.cool = Bal.WORM_COOL
				Net.send_effect("worm", [p, Vector3.DOWN, t[0], zones.find(z)])
				continue
			for k in 14: p += -gen.normal(p, 0.6) * clampf(-gen.sdf(p), 0.0, 1.0)
			if p.distance_to(t[1]) > 3.2: continue       # appeso nel vuoto, lontano dalla parete
			z.ag = 0.3
			z.cool = Bal.WORM_COOL
			Net.send_effect("worm", [p, gen.normal(p, 0.6), t[0], zones.find(z)])

# --------------------------------------------------------------- combattimento

## Il nemico davanti a chi colpisce: {kind, id, pos} o vuoto.
func aimed(o: Vector3, d: Vector3, reach: float) -> Dictionary:
	var best := {}
	var bd := reach
	for id in _vis:
		var v: Vector3 = _vis[id].n.position - o
		var l: float = v.length() - 0.35 * _vis[id].scale
		if l < bd and (l < 0.9 or v.normalized().dot(d) > 0.72):
			bd = l; best = {"kind": "spider", "id": id, "pos": _vis[id].n.position}
	for who: Array in [["raider", raiders.vis], ["zombie", zombies.vis]]:
		for id in who[1]:
			var v: Vector3 = who[1][id].position + Vector3.UP * (.70 if who[1][id].get_meta("duck",false) else 1.2) - o
			if v.length() < bd and v.normalized().dot(d) > 0.72:
				bd = v.length(); best = {"kind": who[0], "id": id, "pos": o + v}
	for b in bosses.balls():
		var v: Vector3 = b[1] - o
		var l: float = v.length() - b[2]
		if l < bd and (l < 0.4 or v.normalized().dot(d) > 0.6):
			bd = l; best = {"kind": "boss", "id": b[0], "pos": b[1] - v.normalized() * b[2]}
	for id in critters.vis:
		var b := critters.ball(id)
		var v: Vector3 = b[0] - o
		var l: float = v.length() - b[1]
		if l < bd and v.normalized().dot(d) > 0.75:
			bd = l; best = {"kind": "critter", "id": id, "pos": b[0]}
	for w in _worms:
		if not w.hit or w.t > Bal.WORM_WARN + 2.6 or w.zone < 0: continue
		for k: float in [0.4, 1.3, 2.2]:
			var q: Vector3 = w.p + w.n * k
			var v := q - o
			if v.length() < bd + 0.4 and v.normalized().dot(d) > 0.6:
				bd = v.length(); best = {"kind": "worm", "id": w.zone, "pos": q}
	return best

static func _ball_hit(o: Vector3, d: Vector3, c: Vector3, r: float) -> float:
	var v := c - o
	var b := v.dot(d)
	var q := v.length_squared() - b * b
	if b < 0.0 or q > r * r: return -1.0
	return maxf(0.0, b - sqrt(r * r - q))

## Primo nemico su una linea di tiro: {kind, id, head, pos, dist} o vuoto. Lo decide chi spara, sul proprio schermo.
func trace(o: Vector3, d: Vector3, far: float) -> Dictionary:
	var best := {}
	var bd := far
	var hit := func(kind: String, id: int, body: float, head: float) -> void:
		# la testa conta anche se sporge appena dal corpo
		var is_head := head >= 0.0 and (body < 0.0 or head < body + 0.3)
		var t := head if is_head else body
		if t >= 0.0 and t < best.get("dist", far):      # da best, non da bd: una funzione tiene la copia di bd di quando e' nata, e vinceva l'ultimo della fila
			best.merge({"kind": kind, "id": id, "head": is_head, "pos": o + d * t, "dist": t}, true)
	for id in _vis:
		var n: MeshInstance3D = _vis[id].n
		var k: float = _vis[id].scale
		var species:int=_vis[id].species
		if species!=0:
			var head:Vector3=[Vector3.ZERO,Vector3(0,0,.16),Vector3(0,-.04,.10),Vector3(0,.01,.40),Vector3(0,.08,.28),Vector3(0,.25,.31),Vector3(.056,.17,.15),Vector3(0,0,.32),Vector3(0,.39,.17)][species]
			var radius:float=[0.,.16,.145,.16,.205,.135,.21,.31,.173][species]
			for z:float in [-.20,0.,.18]:
				var offset:=Vector3(0,z,0) if species==8 else Vector3(0,0,z)
				hit.call("spider",id,_ball_hit(o,d,n.transform*offset,radius*k),-1.)
			hit.call("spider",id,-1.,_ball_hit(o,d,n.transform*head,k*radius*.7))
			bd=best.get("dist",far)
			continue
		if _ball_hit(o, d, n.position, 1.1 * k) < 0.0: continue
		var a := _ball_hit(o, d, n.transform * Vector3(0, 0.14, -0.48), 0.40 * k)
		var b := _ball_hit(o, d, n.transform * Vector3(0, 0.06, 0.05), 0.27 * k)
		hit.call("spider", id, b if a < 0.0 or (b >= 0.0 and b < a) else a, _ball_hit(o, d, n.transform * Vector3(0, 0.10, 0.34), 0.19 * k))
		bd = best.get("dist", far)
	for w in _worms:
		if not w.hit or w.t > Bal.WORM_WARN + 2.6 or w.zone < 0: continue
		var b := -1.0
		for k: float in [0.3, 0.9, 1.5]:
			var t := _ball_hit(o, d, w.p + w.n * k, 0.5)
			if t >= 0.0 and (b < 0.0 or t < b): b = t
		hit.call("worm", w.zone, b, _ball_hit(o, d, w.p + w.n * 2.2, 0.5))
		bd = best.get("dist", far)
	for who: Array in [["raider", raiders.vis], ["zombie", zombies.vis]]:
		for id in who[1]:
			var f: Vector3 = who[1][id].position
			if _ball_hit(o, d, f + Vector3.UP, 1.1) < 0.0: continue
			var b := -1.0
			var height:float=.62 if who[1][id].get_meta("duck",false) else 1.0
			for k: float in [0.35, 0.75, 1.12, 1.32]:
				var t := _ball_hit(o, d, f + Vector3.UP * k * height, 0.27)
				if t >= 0.0 and (b < 0.0 or t < b): b = t
			hit.call(who[0], id, b, _ball_hit(o, d, f + Vector3.UP * (1.61 * height), 0.18))
			bd = best.get("dist", far)
	for b in bosses.balls():
		var t := _ball_hit(o, d, b[1], b[2])
		hit.call("boss", b[0], -1.0 if b[3] else t, t if b[3] else -1.0)
		bd = best.get("dist", far)
	for id in critters.vis:
		var b := critters.ball(id)
		hit.call("critter", id, _ball_hit(o, d, b[0], b[1] * 0.8), -1.0)
		bd = best.get("dist", far)
	return best

## Solo host: qualcuno ha colpito un nemico.
func _on_struck(kind: String, id: int, dmg: float, from: Vector3) -> void:
	if kind == "spider" and sims.has(id):
		var s: Dictionary = sims[id]
		if fauna.damage(s,dmg):Net.send_effect("shell_break",[id,s.pos])
		s.nest.alert = 12.0
		_provoke(s, from)
		if s.hp > 0.0:
			for n in nests: for o in n.sp: if o != s and o.st == HOME and o.pos.distance_to(s.pos) < Bal.ANGRY_MATES: _provoke(o, from)
		if s.hp <= 0.0:
			fauna.release(s)
			sims.erase(id)
			s.nest.sp.erase(s)
			Net.send_effect("spider_die" if s.get("species",0)<=2 else "fauna_die", [id, s.pos, s.up])
			if s.get("species",0) in [6,7]:
				fauna.water.append(Vector3(s.pos.x,s.surface,s.pos.z))
				Net.drop_items(Vector3(s.pos.x,s.surface+.025,s.pos.z),Fauna.LOOT.duplicate())
			elif s.get("species",0)<=2 and randf() < Bal.LEG_DROP: Net.drop_items(gen.drop(s.pos + s.up * 0.3, 80.0) + Vector3.UP * 0.05, {"leg": 1 + s.size})
			director.spoils(s)
		else:
			# piu' e' grosso, meno lo fermi
			s.cool = maxf(s.cool, Bal.SPIDER_STAGGER / (1.0 + s.size))
			if s.get("species",0) <= 2 and not s.has("leap"): crawl(s, (s.pos - from).normalized(), 0.8 / (1.0 + s.size))
	elif kind == "raider": raiders.hurt(id, dmg, 1, from)
	elif kind == "zombie": zombies.hurt(id, dmg, from)
	elif kind == "boss": bosses.hurt(dmg)
	elif kind == "critter": critters.hurt(id, dmg)
	elif kind == "worm" and id >= 0 and id < zones.size() and zones[id].hp > 0.0:
		zones[id].hp -= dmg
		if zones[id].hp <= 0.0: Net.send_effect("worm_die", [id])

## Sa chi l'ha colpito, da qualunque distanza e anche al buio; se aveva rinunciato ci ripensa.
func _provoke(s: Dictionary, from: Vector3) -> void:
	s.angry = Bal.ANGRY
	s.by = from
	s.quit = 0.0
	s.chase = 0.0
	s.lost = -4.0
	s.met = true
	s.erase("ro")
	if s.get("species", 0) == Fauna.FRIEND: s.memory = 8.0; s.heard = from

## Parata perfetta: il mostro resta scoperto. I boss sono troppo grossi.
func _on_parried(kind: String, id: int, from: Vector3) -> void:
	if kind == "spider" and sims.has(id):
		var s: Dictionary = sims[id]
		s.cool = maxf(s.cool, Bal.PARRY_STUN)
		if s.get("species",0) <= 2 and not s.has("leap"): crawl(s, (s.pos - from).normalized(), 1.0 / (1.0 + s.size))
	elif kind == "zombie" and zombies.men.has(id):
		zombies.men[id].stun = maxf(zombies.men[id].stun, Bal.PARRY_STUN)
		zombies.men[id].wind = 0.0
	elif kind == "raider" and raiders.men.has(id):
		raiders.men[id].swing=0.0
		raiders.men[id].aim = -Bal.PARRY_STUN
		raiders.men[id].gun = Bal.PARRY_STUN
		raiders.men[id].wind = 0.0
	elif kind == "critter" and critters.all.has(id): critters.all[id].cool = maxf(critters.all[id].cool, Bal.PARRY_STUN * 2.0)

func _die(id: int, p: Vector3) -> void:
	if not _vis.has(id): return
	var n: MeshInstance3D = _vis[id].n
	Sfx.hush(id)
	var sung: bool = Sfx.voice(id, View.who(_vis[id])+"_death", p, -4.0, 45.0)
	if _vis[id].species!=0:
		if not sung: Sfx.at(Sfx.AB_FAMILY[_vis[id].species],p,-4.,1.,45.)
		n.set_instance_shader_parameter("dead",1.)
		n.set_instance_shader_parameter("hit",0.)
		var target:=gen.drop(p,80.)+Vector3.UP*.17
		if _vis[id].species in [6,7]:target=p-Vector3.UP*.53
		_dead.append({"n":n,"t":0.,"to":target,"v":0.})
		_vis.erase(id)
		return
	var rig=_vis[id].gait
	_vis.erase(id)
	n.set_instance_shader_parameter("rear", 0.0)
	n.set_instance_shader_parameter("impulse",Vector4.ZERO)
	n.set_instance_shader_parameter("hit", 0.0)
	n.set_instance_shader_parameter("eyes", Color(0, 0, 0, 0))
	_dead.append({"n": n, "t": 0.0, "to": gen.drop(p, 80.0) + Vector3.UP * 0.41*n.scale.x, "v": 0.0, "impact":-1.0, "rig":rig})
	if not sung: Sfx.at("ragno",p,-5.,1.,38.)

func _update_dead(dt: float) -> void:
	for i in range(_dead.size() - 1, -1, -1):
		var c: Dictionary = _dead[i]
		c.t += dt
		c.v += Bal.GRAVITY * dt
		var n: MeshInstance3D = c.n
		if not c.has("rig"): n.position = n.position.move_toward(c.to, c.v * dt)      # i boss non hanno zampe da comporre
		elif c.impact<0.0:
			n.position = n.position.move_toward(c.to, c.v * dt)
			if n.position.is_equal_approx(c.to):c.impact=0.0
		else:c.impact+=dt
		if c.has("rig") and c.impact<0.9:
			var lift:=SpiderGait.Motion.corpse(n,c.rig.rest,c.t,c.impact,dt)
			if c.impact>=0.0:n.position=c.to+Vector3.UP*lift*n.scale.x
		var z := n.basis.z
		z.y = 0.0
		z = z.normalized() if z.length() > 0.05 else Vector3.FORWARD
		var flat := Basis(Vector3.DOWN.cross(z).normalized(), Vector3.DOWN, z)      # zampe all'aria
		var sc := n.basis.get_scale().x
		n.basis = n.basis.orthonormalized().slerp(flat, 1.0 - exp(-dt * 6.0)).scaled(Vector3.ONE * sc)
		if c.t > 45.0:
			n.queue_free()
			_dead.remove_at(i)

# --------------------------------------------------------------- rete e corpi

const FULL := 38 * 8
## Tutto cio' che si vede attorno a un punto: esploratori, poi ragni. Resta sotto un pacchetto (1392 byte).
func _packet(c: Vector3, pages:=false) -> PackedFloat32Array:
	var out := bosses.packet(c)
	var first := out.size()      # il boss c'e' sempre
	out.append_array(mates.packet(c))
	out.append_array(raiders.packet(c))
	out.append_array(zombies.packet(c))
	out.append_array(critters.packet(c))
	for nest in nests:
		for s in nest.sp:
			if s.pos.distance_squared_to(c) < 55.0 * 55.0:
				out.append_array([s.id, s.pos.x, s.pos.y, s.pos.z, s.up.x, s.up.y, s.up.z, s.st + (10 if s.cool > 0.0 else 0) + s.size * 100 + 1000*s.get("species",0) + 10000*int(s.get("armor",0.)>0.) + 20000*int(s.get("victim",0)!=0)])
	if out.size() <= FULL or pages: return out
	# non ci stanno tutti: restano fuori i piu' lontani, mai uno che sta addosso a qualcuno
	var all := []
	for i in range(first, out.size(), 8): all.append([Vector3(out[i + 1], out[i + 2], out[i + 3]).distance_squared_to(c), i])
	all.sort_custom(func(a, b): return a[0] < b[0])
	var cut := out.slice(0, first)
	for q in all:
		if cut.size() >= FULL: break
		cut.append_array(out.slice(q[1], q[1] + 8))
	return cut

func _broadcast() -> void:
	for id in Net.states:
		if not Net.players.has(id): continue
		var c: Vector3 = Net.states[id][0]
		if id == Net.me() and Net.my_status() != "cave": c = game.focus_pos()
		var out := _packet(c,true)
		for offset in range(0,out.size(),FULL): Net.send_foes(id,out.slice(offset,offset+FULL))
	# anche chi guarda da morto deve vederli: riceve quelli attorno al compagno che segue
	for id in Net.players:
		if Net.players[id].status == "cave" or Net.states.has(id): continue
		var at := []
		for o in Net.states: at.append(Net.states[o][0])
		if at.is_empty() and Net.body_of(id) != 0: at.append(Net.objs[Net.body_of(id)].data.pos)      # tutti a terra: si guarda attorno al corpo
		for c in at:
			var out := _packet(c,true)
			for offset in range(0,out.size(),FULL): Net.send_foes(id,out.slice(offset,offset+FULL))

func _on_foes(a: PackedFloat32Array) -> void:
	for i in a.size() / 8:
		var k := i * 8
		var id := int(a[k])
		if id >= Critters.BASE:
			critters.see(a.slice(k, k + 8))
			continue
		if id >= Bosses.BASE:
			bosses.see(a.slice(k, k + 8))
			continue
		if id >= Zombies.BASE:
			zombies.see(a.slice(k, k + 8))
			continue
		if id >= Mates.BASE:
			mates.see(a.slice(k, k + 8))
			continue
		if id >= Raiders.BASE:
			raiders.see(a.slice(k, k + 8))
			continue
		var p := Vector3(a[k + 1], a[k + 2], a[k + 3])
		var up := Vector3(a[k + 4], a[k + 5], a[k + 6])
		var flags:=int(a[k+7])
		var species:=flags/1000%10
		var sz:=flags/100%10
		if not _vis.has(id):
			var m := MeshInstance3D.new()
			m.mesh = _spider
			m.material_override = _mat
			m.position = p
			m.custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 3, 4))
			m.scale = Vector3.ONE * Bal.SPIDER_SIZES[sz].scale
			add_child(m)
			if species==0:m.set_instance_shader_parameter("eyes", Bal.SPIDER_EYES[sz])
			_vis[id] = {"id":id,"species":species,"n": m, "p": p, "up": up, "fw": Vector3.FORWARD, "gait": SpiderGait.new(randf() * 6.0), "st": 0, "tell": 0.0, "hit": 0.0, "size": sz, "scale": Bal.SPIDER_SIZES[sz].scale}
			if species!=0:View.bind(_vis[id],species)
			preload("res://scripts/ceppi.gd").applica(m,species,id,hash([gen.seed_v,gen.level]))
		var v: Dictionary = _vis[id]
		v.shell=flags/10000%2==1
		v.hug=flags>=20000
		if v.n.position.distance_to(p) > 8.0: v.n.position = p
		v.p = p; v.up = up; v.st = int(a[k + 7]) % 100; v.t = 0.0

func _process(dt: float) -> void:
	var pl := game.player if game.player and game.player.alive else null
	var close := 99.0
	var hunting := false
	for id in _vis.keys():
		var v: Dictionary = _vis[id]
		v.t += dt
		if v.t > 1.0:
			v.n.queue_free(); _vis.erase(id)
			continue
		var n: MeshInstance3D = v.n
		var old := n.position
		n.position = old.lerp(v.p, 1.0 - exp(-dt * 11.0))
		var mv := n.position - old
		var up: Vector3 = v.up
		var look: Vector3 = mv.normalized() if mv.length() > dt * 0.4 else v.fw
		if pl and mv.length() <= dt * 0.4 and pl.global_position.distance_to(n.position) < 25.0: look = (pl.chest() - n.position).normalized()
		if v.species==6 and v.lunge>0. and v.has("strike_dir"):look=v.strike_dir
		if v.species==8 and not v.hug and mv.length()<=dt*.4:look=v.fw
		if v.species==0 and v.gait.motion.action==&"bite" and v.gait.motion.facing.length_squared()>0.01:
			look=v.gait.motion.facing
		v.fw = v.fw.lerp(look, 1.0 - exp(-dt * 7.0))
		var z: Vector3 = v.fw - up * v.fw.dot(up)
		if z.length() < 0.05: z = up.cross(Vector3(0.7, 0.1, 0.7))
		z = z.normalized()
		var b := Basis(up.cross(z).normalized(), up, z).orthonormalized()
		n.basis = n.basis.orthonormalized().slerp(b, 1.0 - exp(-dt * 10.0)).scaled(Vector3.ONE * v.scale)
		if v.species!=0:
			v.tell=maxf(0.,v.tell-dt)
		elif v.tell > 0.0:      # sta per lanciare: occhi piu' accesi e zampe alzate
			v.tell -= dt
			n.set_instance_shader_parameter("eyes", Bal.SPIDER_EYES[v.size] * (3.0 if v.tell > 0.0 else 1.0))
		if v.hit > 0.0:      # colpito: si ritrae, si schiaccia e le zampe tremano
			v.hit = maxf(0.0, v.hit - dt * 2.3)
			n.set_instance_shader_parameter("hit", v.hit)
		var ready:=1.0 if v.tell>0.0 else 0.0
		if pl:
			var d := n.position.distance_to(pl.chest())
			close = minf(close, d)
			if v.st % 10 == ATTACK and d < 16.0: hunting = true
			if v.st==ATTACK: ready=maxf(ready,0.84*clampf((2.0+v.scale*1.5-d)/1.6,0.0,1.0))
		if v.species!=0: View.tick(v,dt,mv.length()/maxf(dt,.001))
		else:
			View.murmur(v,dt)
			v.gait.tick(n,dt,pl!=null and pl.global_position.distance_squared_to(n.global_position)<324.0,ready)
	if pl:
		if close < 7.0 and not _told:
			_told = true
			game.hud.say("[1] pistola   [2] pompa   [Clic] spara   [R] ricarica   [V] martellata")
		if close < 13.0: pl.fear = minf(100.0, pl.fear + (13.0 - close) * 0.35 * dt)
		_hunt_snd -= dt
		if _hunt_snd <= 0.0 and close < 22.0:
			_hunt_snd = randf_range(0.8, 1.6) if hunting else randf_range(4.0, 9.0)
			var q := pl.chest()
			var bd := 99.0
			for id in _vis:
				if _vis[id].species!=0:continue
				var d: float = _vis[id].n.position.distance_to(pl.chest())
				if d < bd: bd = d; q = _vis[id].n.position
			if bd<22.:Sfx.at("scurry", q, 2.0 if hunting else -4.0, randf_range(1.15, 1.5))
	_update_worms(dt, pl)
	_update_dead(dt)

func _on_hit(kind: String, dmg: float, from: Vector3) -> void:
	var p := game.player
	if p == null or not p.alive or p.frozen: return
	if kind == "raider_melee":
		p.struck(dmg, from, 1.5, false, "abbattuto da un esploratore", 1)
		return
	if kind.begins_with("fauna_"):
		var species:=int(kind.trim_prefix("fauna_"))
		if species in [3,4,5,6,7]:p.struck(dmg,from,1.9,false,"ucciso da "+Fauna.NAMES[species],1)
	elif kind == "spider":
		p.struck(dmg, from, 1.8, false, "divorato dai ragni", 1)
	elif kind == "zombie":
		if p.struck(dmg, from, 2.2, false, "fatto a pezzi dagli zombie", 1) and (dmg >= Bal.CHIEF_DMG or randf() < Bal.ZED_CUT): p.wound(Bal.ZED_BLEED)
	elif kind == "venom":
		if p.struck(Bal.PET_STING, from, 0.5, false, "avvelenato", 1): p.poison(dmg)      # parato: il veleno non entra
	elif kind == "boss": p.struck(dmg, from, 6.0, false, "ucciso da un boss", 2)
	else:
		p.struck(dmg, from, 0.4, false, "ucciso da un altro esploratore", 2)

## Sangue scuro per chi e' stato uomo, umori giallastri per ragni e vermi.
static func blood_of(kind: String, id: int) -> Color:
	if kind in ["spider", "worm"] or kind == "boss" and id != Bosses.BASE + Bosses.GIANT: return Color(0.11, 0.34, 0.20)
	return Color(0.22, 0.03, 0.04) if kind in ["zombie", "boss"] else Color(0.42, 0.04, 0.03)

## Un mostro accusa il colpo, sullo schermo di tutti. h: [tipo, id, punto, verso, forza]. Nessun mostro resta fermo.
func felt(h: Array) -> void:
	var id: int = h[1]
	var dir: Vector3 = h[3]
	var force: float = h[4]
	_dust(h[2], (dir * 0.5 + Vector3.UP).normalized(), 8 + int(force * 12.0), blood_of(h[0], id), true)
	match h[0]:
		"spider":
			if not _vis.has(id): return
			var v: Dictionary = _vis[id]
			v.hit = clampf(0.55 + force * 0.5, 0.0, 1.0) / (1.0 + v.size * 0.15)
			if v.species!=0:
				View.cry(v,1.31,-8.)
				return
			v.gait.receive_hit(v.n,h[2],dir,force/(1.0+v.size*0.19))
			v.n.set_instance_shader_parameter("hit_dir", (v.n.basis.orthonormalized().inverse() * dir).normalized())
			Sfx.at("scurry", v.n.position, -7.0, randf_range(1.7, 2.0))
		"zombie":
			if zombies.vis.has(id):
				zombies.vis[id].flinch(dir, force, h[2])
				_ab_voice(id,h[2],true)
		"raider":
			if raiders.vis.has(id):
				raiders.vis[id].flinch(dir, force, h[2])
				_ab_voice(id,h[2],false)
		"boss": bosses.felt(dir, force, h[2])
		"critter": critters.felt(id, dir, force)
		"worm":
			for w in _worms:
				if w.zone != id: continue
				var tw := (w.m as MeshInstance3D).create_tween()
				w.m.set_instance_shader_parameter("hit_dir", (w.m.basis.inverse() * dir).normalized())
				tw.tween_method(func(x: float): w.m.set_instance_shader_parameter("hit", x), 1.0, 0.0, 0.4)

func _on_effect(kind: String, d: Array) -> void:
	if kind.begins_with("boss"):
		bosses.effect(kind, d)
		return
	if kind.begins_with("critter"):
		critters.effect(kind, d[0])
		return
	match kind:
		"snd":
			if String(d[0]).begins_with("hammer"): noise(d[1])
		"shot": _shot(d)
		"friend_hold":
			if d[1]==Net.me() and game.player:
				game.player.embrace(d[0])
				game.hud.say("Monster ti stringe per 8 secondi")
			if _vis.has(d[0]):View.act(_vis[d[0]],"monster_attack",.91)
		"friend_free":
			if d[1]==Net.me() and game.player:game.player.let_go(d[0])
		"roach_turn":
			if _vis.has(d[0]):
				_vis[d[0]].bank=d[1]
				View.act(_vis[d[0]],"roach_turn",1.54)
		"shell_break":
			Sfx.at("corazza",d[1],-1.,1.)
			if _vis.has(d[0]): _vis[d[0]].shell=false
			_dust(d[1],Vector3.UP,26,Color(.25,.48,.42),false)
		"lizard_cast":
			if d[3]==3:shots.landslide(d[1],(d[2]-d[1]).normalized())
			else:shots.hex(d[1],d[2],d[3])
			if _vis.has(d[0]):
				_vis[d[0]].lunge=.45
				_vis[d[0]].tell=0.
				View.act(_vis[d[0]],"lizard_cast")
		"spider_bite":
			if d.size()==2 and d[1] is Vector3 and _vis.has(d[0]):
				if _vis[d[0]].species!=0:
					_vis[d[0]].lunge=.45
					_vis[d[0]].strike_dir=d[1]
					View.act(_vis[d[0]],View.who(_vis[d[0]])+"_attack")
				else:
					_vis[d[0]].gait.motion.bite(d[1])
					_vis[d[0]].voice=randf_range(3.,6.)
					Sfx.voice(d[0],"ragno_attack",_vis[d[0]].n.position)
		"web","spit":
			var shooter: int=d[0] if kind=="web" else (d[3] if d.size()>3 else -1)
			var call: String="recluse_web" if kind=="web" else "bge_spit"
			# la voce di chi tira prende il posto del suono alla bocca: mai tutti e due
			var own: bool=_vis.has(shooter) and _vis[shooter].species!=0 and Sfx.has_voice(call)
			if kind=="web": shots.web(d[0],d[1],d[2],own)
			else: shots.spit(d[0],d[1],d[2],own)
			if _vis.has(shooter):
				var v:Dictionary=_vis[shooter]
				v.tell=0.0
				if v.species!=0:
					v.lunge=.45
					View.act(v,call)
					return
				v.n.set_instance_shader_parameter("eyes",Bal.SPIDER_EYES[v.size])
				v.gait.motion.fire(kind=="web")
		"leap":
			if d.size()>=5 and _vis.has(d[3]):
				var duration:float=d[4]+0.085
				if _vis[d[3]].species<=2:Sfx.voice(d[3],"ragno_leap",d[1],-4.)
				if _vis[d[3]].species==0:_vis[d[3]].gait.motion.leap(duration,d[1].y-d[2].y)
				shots.trail(d[0],d[1],d[2],duration,_vis[d[3]].n,d[3])
			elif d.size()==3:shots.trail(d[0],d[1],d[2])
		"spider_aim":
			if _vis.has(d[0]):
				_vis[d[0]].tell = Bal.SHOT_AIM + 0.15
				Sfx.at("hatch", _vis[d[0]].n.position, -6.0, 1.7)
		"raider_die":
			if raiders.vis.has(d[0]):
				Sfx.hush("r%d" % d[0])
				Sfx.at("ultimo_fiato" if int(d[0])%3 else "caduta",raiders.vis[d[0]].position+Vector3.UP,-4.)
			raiders.gone(d[0])
		"hex_wind": raiders.glow(d[0], d[1])
		"npc_piton": Raiders.Pitons.draw(raiders, d[0], d[1], d[2])
		"npc_say": if raiders.vis.has(d[0]): Sfx.line("r%d" % d[0], d[1], d[2], raiders.vis[d[0]].position + Vector3.UP * 1.5, d[4], d[5], d[3])
		"npc_hush": Sfx.hush("r%d" % d[0])
		"hex": shots.hex(d[0], d[1], d[2], d[3] if d.size() > 3 else 0.0)
		"landslide": shots.landslide(d[0], d[1], d[2] if d.size()>2 else Bal.HEX_SLIDE.y)
		"patch", "reload", "draw", "shell": raiders.sign_of(kind, d[0])
		"mend": shots.mend(d[0], d[1])
		"zed_swing":
			if d.size()==2 and zombies.vis.has(d[0]) and d[1] is bool:
				zombies.vis[d[0]].zed_strike(d[1])
		"zombie_die":
			if zombies.vis.has(d[0]):
				var mouth: Vector3 = zombies.vis[d[0]].position+Vector3.UP
				Sfx.hush("z%d" % d[0])
				if not Sfx.voice("z%d" % d[0], "zombie_death", mouth, -4.0, 45.0): Sfx.at("zombie",mouth,-4.)
			zombies.gone(d[0])
		"moan": zombies.moan(d[0], 6.0)
		"spider_die","fauna_die": _die(d[0], d[1])
		"blow":
			felt(d)
			if d.size() > 5: game.magic.sear(d[2], d[5])
			_dust(d[2], (d[3] as Vector3).cross(Vector3.UP) * (0.8 if randf() < 0.5 else -0.8) + Vector3.UP * 0.5, 14, blood_of(d[0], d[1]), true)      # schizza di lato, col fendente
			Sfx.at(_ab_impact(d),d[2],-3.,randf_range(.95,1.04))
		"felt": felt(d)
		"parry":      # [posto, verso, perfetta, suono]
			_dust(d[0], d[1], 14 if d[2] else 5)
			Sfx.at(d[3], d[0], 3.0 if d[2] else -2.0, (1.35 if d[2] else 0.85) * randf_range(0.95, 1.05))
		"clank":
			_dust(d[0], d[1], 5)
			Sfx.at("clank", d[0], -3.0, randf_range(0.9, 1.15))
		"worm_die":
			for w in _worms:
				if w.zone == d[0]:
					w.t = maxf(w.t, Bal.WORM_WARN + 2.0)
					if not Sfx.voice("w%d" % w.zone, "worm_death", w.p, -4.0, 45.0): Sfx.at("creature",w.p,-4.,.78)
					_dust(w.p, w.n, 30)
					break
		"tremor":
			_dust(d[0], d[1], 26)
			Sfx.at("rocks", d[0], 0.0, 0.7)
			if d[2] == Net.me(): game.hud.say("Qualcosa si muove nella roccia", "alert")
		"worm":
			var m := MeshInstance3D.new()
			m.mesh = _worm
			m.material_override = _mat
			preload("res://scripts/ceppi.gd").applica(m,9,int(d[3]) if d.size()>3 else hash(d[0]),hash([gen.seed_v,gen.level]))
			m.custom_aabb = AABB(Vector3(-2, -3, -2), Vector3(4, 7, 4))
			var n: Vector3 = d[1]
			m.basis = Basis(Quaternion(Vector3.UP, n)) if n.y > -0.999 else Basis(Vector3.RIGHT, PI)
			m.position = d[0] - n * 3.4
			add_child(m)
			m.set_instance_shader_parameter("worm", 1.0)
			m.set_instance_shader_parameter("eyes", Color(0.85, 0.28, 0.22))
			_dust(d[0], n, 40)
			Sfx.at("rocks", d[0], 5.0, 0.85)
			Sfx.voice("w%d" % (d[3] if d.size() > 3 else -1), "worm_idle", d[0], -5.0, 30.0)
			if d[2] == Net.me():
				game.hud.say("La roccia cede!", "alert")
				if game.player: game.player.shake = maxf(game.player.shake, 0.45)
			_worms.append({"m": m, "p": d[0], "n": n, "zone": d[3] if d.size() > 3 else -1, "t": 0.0, "hit": false, "d": 0.0})

func _update_worms(dt: float, pl: Player) -> void:
	for i in range(_worms.size() - 1, -1, -1):
		var w: Dictionary = _worms[i]
		w.t += dt
		var k: float = w.t - Bal.WORM_WARN
		w.d -= dt
		if k < 0.0:
			if w.d <= 0.0: w.d = 0.45; _dust(w.p, w.n, 12); Sfx.at("rocks", w.p, -6.0, 1.3)
			continue
		if not w.hit:
			w.hit = true
			_dust(w.p, w.n, 50)
			if not Sfx.voice("w%d" % w.zone, "worm_attack", w.p, 0.0, 45.0): Sfx.at("growl", w.p, 6.0, 1.7)
			# chiunque sia li' accanto viene colpito, non solo la preda
			if pl and not pl.frozen and pl.chest().distance_to(w.p + w.n * 0.6) < Bal.WORM_REACH:
				pl.struck(Bal.WORM_DAMAGE, w.p, 4.0, true, "strappato via da un verme")
		var out := smoothstep(0.0, 0.16, k) * (1.0 - smoothstep(2.0, 3.0, k))
		w.m.position = w.p - w.n * (3.4 - 2.9 * out)
		if k > 3.0:
			w.m.queue_free()
			_worms.remove_at(i)

## Sparo visto da tutti: [bocca, arrivi, arma, chi, sangue]
func _shot(d: Array) -> void:
	if not Bal.WEAPONS.has(d[2]): return
	var kin := Bal.kin(d[2])
	var tone := 1.0 if d[2] == kin else (0.94 if d[2].ends_with("2") else 0.86)      # le migliori suonano piu' piene
	var o: Vector3 = d[0]
	var ends: PackedVector3Array = d[1]
	var mine: bool = d[3] == Net.me()
	var sound:=Sfx.ab_shot(gen,get_world_3d().direct_space_state,o,kin)
	if mine: Sfx.play(sound,-6.,randf_range(.98,1.02)*tone)
	else: Sfx.at(sound,o,-1.,randf_range(.97,1.03)*tone,190.)
	noise(o, true)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.72, 0.38)
	# al buio la vampata illumina tutta la sala per un istante
	l.light_energy = 9.0 if kin == "shotgun" else 6.5
	l.omni_range = 40.0 if kin == "shotgun" else 32.0
	l.omni_attenuation = 0.8
	l.shadow_enabled = mine and game.world.quality > 0
	l.position = o
	add_child(l)
	var tw := l.create_tween()
	tw.tween_interval(0.035)
	tw.tween_property(l, "light_energy", 0.0, 0.13).set_ease(Tween.EASE_OUT)
	tw.tween_callback(l.queue_free)
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	for e in ends:
		im.surface_add_vertex(o)
		im.surface_add_vertex(e)
	im.surface_end()
	var m := MeshInstance3D.new()
	m.mesh = im
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.albedo_color = Color(1.0, 0.85, 0.55, 0.5)
	m.material_override = mt
	add_child(m)
	var tw2 := m.create_tween()
	tw2.tween_property(mt, "albedo_color:a", 0.0, 0.09)
	tw2.tween_callback(m.queue_free)
	var blood: PackedVector3Array = d[4]
	if d.size() > 5:
		var heard:={}
		for h in d[5]:
			felt(h)
			var victim:=Vector2i(hash(h[0]),h[1])
			if heard.has(victim) or heard.size()>=3: continue
			heard[victim]=true
			Sfx.at("guscio" if _ab_shell(h) else "proiettile",h[2],-7.,randf_range(.96,1.04))
	else:
		for i in mini(3, blood.size()): _dust(blood[i], (o - blood[i]).normalized(), 9, Color(0.35, 0.05, 0.03))
	if blood.is_empty() and not ends.is_empty():
		_dust(ends[0], (o - ends[0]).normalized(), 7)
	# un colpo che passa vicino si sente
	if not mine and game.player and game.player.alive and not ends.is_empty():
		var c := game.player.chest()
		if Geometry3D.get_closest_point_to_segment(c, o, ends[0]).distance_to(c) < 2.5:
			Sfx.play("throw", 2.0, 2.4)
			game.player.fear = minf(100.0, game.player.fear + 6.0)

func _dust(p: Vector3, n: Vector3, amount: int, tint := Color(0.30, 0.25, 0.19), blood := false) -> void:
	var c := CPUParticles3D.new()
	c.one_shot = true; c.explosiveness = 0.75; c.amount = amount; c.lifetime = 1.3
	var m := BoxMesh.new(); m.size = Vector3(0.07, 0.05, 0.06)
	if blood: m.size *= 0.5      # gocce, non zolle, e un filo di luce propria: al buio erano nere
	m.material = ViewModel.mat(tint, 1.0, tint * 0.35 if blood else Color.BLACK)
	c.mesh = m
	c.direction = n; c.spread = 55.0; c.initial_velocity_min = 1.0; c.initial_velocity_max = 3.6
	c.gravity = Vector3.DOWN * 9.0; c.scale_amount_min = 0.4; c.scale_amount_max = 1.8
	c.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; c.emission_sphere_radius = 0.45
	c.position = p + n * 0.15
	add_child(c)
	c.emitting = true
	c.finished.connect(c.queue_free)

# -------------------------------------------------------------------- modelli

class Bake:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var u := PackedVector2Array()
	func add(m: Mesh, t: Transform3D, col: Color, leg := -1.0, w0 := 0.0, w1 := 0.0) -> void:
		var a := m.surface_get_arrays(0)
		var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var pn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var nb := t.basis.inverse().transposed()
		var h := m.get_aabb().size.y
		for i in a[Mesh.ARRAY_INDEX]:
			v.append(t * pv[i]); n.append((nb * pn[i]).normalized()); c.append(col)
			u.append(Vector2(leg, lerpf(w0, w1, pv[i].y / h + 0.5)))
	func mesh() -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_TEX_UV2] = u
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m

static func _cone(r0: float, r1: float, h: float, seg := 5) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = r0; c.top_radius = r1; c.height = h; c.radial_segments = seg+2; c.rings = 1
	return c

static func _ball(seg := 9) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = 0.5; s.height = 1.0; s.radial_segments = seg+4; s.rings = 7
	return s

## Cilindro da a verso b.
static func _bone(a: Vector3, b: Vector3) -> Transform3D:
	return Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) * 0.5)

## Ogni segmento mantiene il riferimento originale per i bersagli IK.
static func _link(k: Bake, a: Vector3, b: Vector3, ra: float, rb: float, col: Color, leg := -1., wa := 0., wb := 0., seg := 8) -> void:
	var m := _cone(ra,rb,a.distance_to(b),seg)
	m.rings = 0
	k.add(m,_bone(a,b),col,leg,wa,wb)

static func _shell(k: Bake, p: Vector3, size: Vector3, col: Color, leg := -1., w := 0., sides := 7, tilt := 0.) -> void:
	var m := _ball(sides)
	m.rings = maxi(4,sides / 2)
	k.add(m,Transform3D(Basis(Vector3.RIGHT,tilt)*Basis.from_scale(size),p),col,leg,w,w)

## Il muso guarda verso +Z. Scudo, suture, palpi e uncini sono solidali al capo.
static func _spider_mesh() -> ArrayMesh:
	var k := Bake.new()
	var shell := Color(.087,.057,.044,0.)
	var joint := Color(.033,.023,.021,0.)
	var ochre := Color(.23,.129,.071,0.)
	var horn := Color(.375,.276,.18,0.)
	_shell(k,Vector3(0,.154,-.483),Vector3(.653,.558,.887),shell,-1.,0.,24,.21)
	_shell(k,Vector3(0,.066,.094),Vector3(.487,.361,.596),joint,-1.,0.,18)
	_shell(k,Vector3(0,.127,.107),Vector3(.463,.304,.514),shell,-1.,0.,18)
	for s: float in [-1.0, 1.0]:
		# Coppie di macchie a spina, immerse nello scudo dorsale.
		for j in 5:
			var z := -.74+.105*j
			var y := .154+.279*sqrt(1.-pow((z+.483)/.444,2))-.206*(z+.483)
			var span := .057+.034*sin(PI*j/4.)
			_link(k,Vector3(.012*s,y-.005,z-.021),Vector3(span*s,y-.015,z+.035),.017,.009,ochre)
		_shell(k,Vector3(.087*s,.069,.316),Vector3(.158,.198,.155),shell)
		_shell(k,Vector3(.082*s,.01,.381),Vector3(.118,.15,.13),ochre,-2.,0.,10,-.44)
		var jaw := Vector3(.087*s,-.028,.393)
		var bend := Vector3(.097*s,-.120,.462)
		_link(k,jaw,bend,.044,.024,horn,-2.)
		_link(k,bend,Vector3(.04*s,-.195,.438),.025,.001,joint,-2.)
		var claw := Vector3(.245*s,-.032,.379)
		_link(k,Vector3(.128*s,.045,.243),claw,.047,.029,shell)
		_shell(k,claw,Vector3(.069,.07,.092),ochre)
		_link(k,claw,Vector3(.181*s,-.10,.509),.03,.004,shell)
		for e: Array in [[.05,.159,.351,.054],[.113,.171,.302,.039],[.16,.13,.27,.030],[.088,.205,.251,.027]]:
			var pos := Vector3(e[0]*s,e[1],e[2])
			_shell(k,pos,Vector3.ONE*e[3]*1.57,joint)
			_shell(k,pos+Vector3(.24*s,.39,.69)*e[3],Vector3.ONE*e[3],Color.WHITE)
		for i in 4:
			var a := lerpf(0.95, -0.95, i / 3.0)
			var d := Vector3(cos(a) * s, 0, sin(a))
			var p0 := Vector3(0.17 * s, 0.05, 0.12 + 0.10 * (1.5 - i))
			var p1 := p0 + d * 0.52 + Vector3.UP * 0.42
			var p2 := p0 + d * (1.12 if i in [0, 3] else 0.98) + Vector3.DOWN * 0.36
			var leg := float(i * 2 + (0 if s > 0 else 1))
			var hip := p0.lerp(p1,.22)
			var cuff := p1.lerp(p2,.14)
			var heel := p1.lerp(p2,.69) + d*.034
			_shell(k,p0,Vector3(.13,.129,.122),joint,leg,0.)
			_link(k,p0,hip,.064,.046,ochre,leg,0.,.11)
			_link(k,hip,p1,.056,.031,shell,leg,.11,.49,11)
			_shell(k,p1,Vector3.ONE*.091,joint,leg,.5)
			_link(k,p1,cuff,.038,.045,ochre,leg,.51,.57)
			_link(k,cuff,heel,.046,.021,shell,leg,.57,.845,10)
			_shell(k,heel,Vector3.ONE*.054,ochre,leg,.845)
			_link(k,heel,p2,.024,.0025,joint,leg,.845,1.)
			for j in 3:
				var f := .19+j*.19
				var spur := cuff.lerp(heel,f)
				_link(k,spur,spur+d*(.092-.013*j)+Vector3.UP*.027,.014,.0008,ochre,leg,.57+.275*f,.57+.275*f,4)
	return k.mesh()

## Anelli carnosi, gola incavata e due corone sfalsate.
static func _worm_mesh() -> ArrayMesh:
	var k := Bake.new()
	var deep := Color(.125,.038,.032,0.)
	var muscle := Color(.32,.147,.122,0.)
	for i in 11:
		var r := lerpf(.46,.3,i/11.)
		var p := Vector3.UP*(i*.27)
		_link(k,p,p+Vector3.UP*.083,r*.95,r*1.117,deep,-1.,0.,0.,22)
		_shell(k,p+Vector3.UP*.142,Vector3(2.26*r,.342,2.26*r),muscle.darkened(.076*(i%3)),-1.,0.,20)
	_shell(k,Vector3(0,2.971,0),Vector3(.616,.166,.616),deep.darkened(.71),-1.,0.,20)
	for i in 24:
		var a := TAU*i/24.
		var o := Vector3(cos(a),0,sin(a))
		var outer := i%2==0
		var base := o*(.276 if outer else .176)+Vector3.UP*2.995
		var mid := base+Vector3.UP*(.20 if outer else .13)-o*.026
		var tip := mid+Vector3.UP*(.114+.029*sin(i) if outer else .068)-o*.084
		if outer: _shell(k,base,Vector3(.155,.202,.155),muscle)
		_link(k,base,mid,.05 if outer else .03,.023,Color(.42,.237,.15,0.))
		_link(k,mid,tip,.023,.001,Color(.72,.64,.48,0.))
		if i%4==0: _shell(k,o*.341+Vector3.UP*2.78,Vector3.ONE*.075,Color.WHITE)
	return k.mesh()

func _decor(m: ArrayMesh, at: Vector3, dist: float) -> void:
	var i := MeshInstance3D.new()
	i.mesh = m
	i.material_override = _mat
	i.position = at
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(i)
	game._far.append([i, dist])

## Ragnatele e sacche d'uova: segnalano una tana.
func _web(c: Vector3, up: Vector3, dice: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = dice
	var k := Bake.new()
	var egg := _ball(7)
	var pts := []
	for i in 13:
		var d: Vector3 = (up * 0.5 + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))).normalized()
		var t := gen.march(c + up * 0.6, d, 7.0)
		if t > 0.5: pts.append(up * 0.6 + d * t)
	for i in pts.size():
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[(i + 1 + rng.randi() % 3) % pts.size()]
		if a.distance_to(b) > 0.3: k.add(_cone(0.009, 0.009, a.distance_to(b), 3), _bone(a, b), Color(0.50, 0.50, 0.47, 0.03))
	for i in rng.randi_range(3, 7):
		var q := c + Vector3(rng.randf_range(-1.6, 1.6), rng.randf_range(-1.2, 1.2), rng.randf_range(-1.6, 1.6))
		for j in 3: q += gen.normal(q, 0.5) * clampf(gen.sdf(q) + 0.08, -0.8, 0.8)
		k.add(egg, Transform3D(Basis.from_scale(Vector3(0.34, 0.46, 0.34) * rng.randf_range(0.6, 1.3)), q - c), Color(0.52, 0.49, 0.40, 0.02))
	_decor(k.mesh(), c, 60.0)

## Buchi dei vermi: neri, con un bordo di terra smossa.
func _holes(holes: Array, dice: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = dice
	var c: Vector3 = holes[0][0]
	var k := Bake.new()
	var black := _ball()
	var clod := _ball(5)
	for h in holes:
		var b := Basis(Quaternion(Vector3.UP, h[1])) if h[1].y > -0.99 else Basis(Vector3.RIGHT, PI)
		var r := rng.randf_range(0.38, 0.62)
		k.add(black, Transform3D(b * Basis.from_scale(Vector3(r * 2.0, 0.5, r * 2.0)), h[0] - c + h[1] * 0.06), Color(0.004, 0.003, 0.003, 0.0))
		for i in 8:
			var a := TAU * i / 8.0 + rng.randf() * 0.4
			k.add(clod, Transform3D(b * Basis(Vector3.UP, a) * Basis.from_scale(Vector3(0.36, 0.55, 0.42) * rng.randf_range(0.7, 1.5)), h[0] - c + b * Vector3(cos(a) * r * 1.1, 0.12, sin(a) * r * 1.1)), Color(0.15, 0.10, 0.075, 0.0))
	_decor(k.mesh(), c, 130.0)

# Soltanto presentazione locale. Nessuna modifica alle collisioni o ai danni.
var _ab_swings:Dictionary={}

func ab_gesture(d:Array) -> void:
	if d.size()<4: return
	var now:=Time.get_ticks_msec()
	for k in _ab_swings.keys():
		if now-_ab_swings[k][0]>900: _ab_swings.erase(k)
	var heavy:bool=d.size()>4 and d[4] in ["pickaxe","club","maul","hammer"]
	_ab_swings[d[0]]=[now,d[1],heavy]

func _ab_shell(h:Array) -> bool:
	if h[0]=="spider":
		var v:Dictionary=_vis.get(h[1],{})
		return int(v.get("species",0)) in [0,1,2,4] or v.get("shell",false)
	return h[0]=="worm" or (h[0]=="boss" and h[1]!=Bosses.BASE+Bosses.GIANT)

func _ab_impact(d:Array) -> String:
	if _ab_shell(d): return "guscio"
	if d.size()>5: return "proiettile"
	var key:="taglio"
	var best:=26.0
	for s in _ab_swings.values():
		if Time.get_ticks_msec()-s[0]>900: continue
		var dist:float=s[1].distance_squared_to(d[2])
		if dist<best:
			key="piccone" if s[2] else "taglio"
			best=dist
	return key

func _ab_voice(id:int,pos:Vector3,zed:bool) -> void:
	var speaker:Node=zombies.vis.get(id) if zed else raiders.vis.get(id)
	if not is_instance_valid(speaker): return
	var now:=Time.get_ticks_msec()
	if now-int(speaker.get_meta("last_voice",-500))<450: return
	speaker.set_meta("last_voice",now)
	# I danni letali rimuovono la visuale. Evita il doppio verso nello stesso fotogramma.
	get_tree().create_timer(.08).timeout.connect(func():
		if not is_instance_valid(speaker) or speaker.is_queued_for_deletion(): return
		Sfx.hush(("z%d" if zed else "r%d") % id)
		Sfx._own[("z%d" if zed else "r%d") % id]=Sfx.at("ferita",pos,-9.,.73 if zed else 1.)
	)
