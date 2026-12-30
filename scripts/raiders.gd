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

func _ready() -> void:
	gen = game.gen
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
			var wpn := "shotgun" if rng.randf() < 0.35 else "pistol"
			if not gr.men.is_empty() and rng.randf() < Bal.SHAMAN * 1.6: wpn = "staff"      # sta dietro a qualcuno
			if gen.sdf(c) > -1.0: continue
			var p := ground(gen.drop(c, H.r * 2.5) + Vector3.UP * 0.3)
			if p == NONE or gen.water_at(p).x > 0.6: continue
			_man_at(gr, p, a, wpn)
		if not gr.men.is_empty(): groups.append(gr)

func _man_at(gr: Dictionary, p: Vector3, yaw: float, wpn: String) -> void:
	var m := {"id": _next_id, "pos": p, "yaw": yaw, "pitch": 0.0, "hp": Bal.SHAMAN_HP if wpn == "staff" else Bal.RAIDER_HP, "wind": 0.0, "heal": 0.0, "wpn": wpn, "g": gr, "gun": randf_range(0.3, 1.5), "sp": 0.0, "side": 1.0 if randf() < 0.5 else -1.0, "aim": 0.0, "t": 0.0}
	_next_id += 1
	gr.men.append(m)
	men[m.id] = m

## Pattuglia mandata dal regista contro un giocatore. Falso se li' non si sta in piedi.
func ambush(p: Vector3, n: int, nest: Dictionary) -> bool:
	var gr := {"men": [], "mood": HUNT, "quiet": 9.0, "awake": true, "lost": 0.0, "nest": nest, "wild": true}
	for i in n:
		var g := ground(gen.drop(p + Vector3(randf_range(-1, 1), 0.5, randf_range(-1, 1)) * i, 20.0) + Vector3.UP * 0.3)
		if g != NONE: _man_at(gr, g, 0.0, "staff" if i > 0 and randf() < Bal.SHAMAN else "shotgun" if randf() < 0.35 else "pistol")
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
	for g in groups.duplicate():
		_group(g, _acc, tg)
		if g.has("wild") and (g.men.is_empty() or not g.awake or g.lost > 25.0):      # pattuglia persa: sparisce
			for m in g.men: men.erase(m.id)
			groups.erase(g)
	_acc = 0.0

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
		while g.nest.sp.size() < mini(6, g.nest.max + g.men.size()): enemies._spawn(g.nest)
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
			if n.pos.distance_squared_to(m.pos) > 95.0 * 95.0: continue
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
			var lit: bool = t[2] or Enemies.in_beam(t[1], [0, m.pos + Vector3.UP * 1.3, true, false, Enemies.aim_dir(m.yaw, m.pitch)], 40.0)
			if d < (bd if lit else minf(bd, 20.0)) and sees(m.pos + Vector3.UP * 1.5, t[1]): bd = d; m.prey = t
		if not m.prey.is_empty(): seen = true
	g.lost = 0.0 if seen else g.lost + dt
	if g.lost > 15.0 and not g.has("wild"): g.mood = CALM
	if g.has("wild") and not seen:
		for m in g.men: m.last = enemies.director.way_on(m, g.nest, m.pos + Vector3.UP * 1.3)      # la pattuglia segue le tue tracce
	if g.mood == CALM and seen and g.quiet > 2.0:
		var r := randf()
		g.mood = HUNT if r < Bal.RAIDER_MOODS.x else (FIGHT if r < Bal.RAIDER_MOODS.x + Bal.RAIDER_MOODS.y else RUN)
	for m in g.men.duplicate(): _man(m, g, dt, tg)

func _man(m: Dictionary, g: Dictionary, dt: float, tg: Array) -> void:
	m.gun -= dt
	m.t -= dt
	if m.wpn == "staff": _shaman(m, g, dt)
	var W: Dictionary = Bal.WEAPONS.get(m.wpn, Bal.WEAPONS.pistol)
	var eye: Vector3 = m.pos + Vector3.UP * 1.5
	var dir := Vector3.ZERO
	var sp := 0.0
	var look := NONE
	if not m.foe.is_empty() and (g.mood == CALM or m.pos.distance_to(m.foe.pos) < 9.0):
		# mutanti: spara arretrando
		var q: Vector3 = m.foe.pos
		look = q
		var d := eye.distance_to(q)
		if d < 7.0: dir = m.pos - q; sp = Bal.RAIDER_WALK * 1.3
		if m.gun <= 0.0 and m.wpn != "staff" and sees(eye, q):
			m.gun = randf_range(0.7, 1.3) if m.wpn == "pistol" else randf_range(1.2, 1.9)
			var hit := randf() < (Bal.RAIDER_HIT.x if d < Bal.RAIDER_NEAR else Bal.RAIDER_HIT.y)
			_bang(m, eye, q, hit)
			if hit: enemies._on_struck("spider", m.foe.id, _power(W, d), eye)
	elif g.mood != CALM:
		var T: Array = m.prey
		if not T.is_empty(): m.last = T[1]; m.who = T[0]
		elif m.get("who", 0) > 0 and not g.has("wild"): m.last = enemies.director.trail_to(m.who, eye, m.get("last", m.pos))
		var q: Vector3 = m.get("last", m.pos)
		var d := eye.distance_to(q)
		look = q
		var mood: int = RUN if m.hp < 35.0 else g.mood
		var side: Vector3 = (q - m.pos).cross(Vector3.UP).normalized() * m.side
		if m.t <= 0.0: m.t = randf_range(1.0, 2.6); m.side = -m.side
		var best := 6.0 if m.wpn == "shotgun" else 14.0 if m.wpn == "staff" else 11.0
		match mood:
			HUNT:
				# si accanisce: ti viene addosso e ti insegue anche quando sparisci
				if d > best: dir = q - m.pos; sp = Bal.RAIDER_RUN
				else: dir = side; sp = Bal.RAIDER_WALK
			FIGHT:
				if d < best: dir = m.pos - q + side * 3.0; sp = Bal.RAIDER_WALK
				elif d > best + 11.0: dir = q - m.pos; sp = Bal.RAIDER_WALK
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
		if mood != RUN and m.wpn != "staff" and m.aim > 0.9 and m.gun <= 0.0 and d < (W.far if m.wpn == "shotgun" else 55.0):
			m.gun = randf_range(1.3, 2.2) if m.wpn == "pistol" else randf_range(2.2, 3.2)
			var hit := randf() < (Bal.RAIDER_HIT.x if d < Bal.RAIDER_NEAR else Bal.RAIDER_HIT.y)
			_bang(m, eye, q, hit)
			if hit and T[0] <= -Mates.BASE: enemies.mates.hurt(-T[0], _power(W, d) * Bal.RAIDER_DAMAGE)
			elif hit: Net.hit_player(T[0], "bullet", _power(W, d) * Bal.RAIDER_DAMAGE, eye)
	elif m.pos.distance_to(g.nest.pos) > 40.0:
		dir = g.nest.pos - m.pos; sp = Bal.RAIDER_WALK
	dir.y = 0.0
	m.sp = 0.0
	if sp > 0.0 and dir.length() > 0.1: _walk(m, dir.normalized(), sp, dt)
	var f: Vector3 = look - eye if look != NONE else dir
	if Vector2(f.x, f.z).length() > 0.05:
		m.yaw = lerp_angle(m.yaw, atan2(-f.x, -f.z), 0.45)
		m.pitch = atan2(f.y, Vector2(f.x, f.z).length()) if look != NONE else 0.0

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
		var a := eye + (q - eye).normalized() * 0.7
		Net.send_effect("hex", [a, q + (q - a).normalized() * 3.0 if foe.is_empty() or not T.is_empty() else q, m.spell])
		if T.is_empty(): enemies._on_struck("spider", foe.id, Bal.HEX_DMG[0] * 1.6, eye)
		elif T[0] <= -Mates.BASE and randf() < 0.6: enemies.mates.hurt(-T[0], Bal.HEX_DMG[m.spell])
		return
	if m.gun > 0.0 or m.aim < 0.0: return
	if m.heal <= 0.0:
		for x in g.men:
			if x.hp < 65.0 and x != m and x.pos.distance_to(m.pos) < 12.0 and sees(eye, x.pos + Vector3.UP):
				x.hp = minf(Bal.RAIDER_HP, x.hp + Bal.HEX_HEAL)
				m.heal = 8.0
				m.gun = 1.2
				Net.send_effect("mend", [eye, x.pos + Vector3.UP])
				return
	var q: Vector3 = T[1] if g.mood != CALM and not T.is_empty() else (foe.pos if not foe.is_empty() else NONE)
	if g.mood == RUN or q == NONE or eye.distance_to(q) > Bal.HEX_REACH or not sees(eye, q): return
	m.wind = Bal.HEX_WIND
	m.gun = randf_range(Bal.HEX_COOL.x, Bal.HEX_COOL.y)
	m.spell = int(randf() < 0.35 and not T.is_empty())
	Net.send_effect("hex_wind", [m.id, m.spell])

## Il bagliore in cima al bastone, prima del lancio.
func glow(id: int, spell: int) -> void:
	if not vis.has(id): return
	var l := OmniLight3D.new()
	l.light_color = Magic.MINT if spell else Color(0.80, 0.40, 0.16)
	l.light_energy = 0.0
	l.omni_range = 10.0
	l.position = Vector3(0.2, 1.9, -0.4)
	vis[id].add_child(l)
	Sfx.at("hatch", vis[id].position + Vector3.UP, 0.0, 0.6, 60.0)
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 4.0, Bal.HEX_WIND)
	tw.tween_callback(l.queue_free)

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
	var W: Dictionary = Bal.WEAPONS[m.wpn]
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
	m.hp -= dmg
	var g: Dictionary = m.g
	if by == 1 and g.mood in [CALM, RUN] and m.hp > 35.0:
		g.mood = FIGHT if randf() < 0.6 else HUNT      # chi gli spara addosso se li ritrova contro
		g.lost = 0.0
	if m.hp > 0.0:
		m.gun = maxf(m.gun, Bal.RAIDER_STAGGER)      # perde la mira
		m.aim = 0.0
		m.wind = 0.0      # l'incantesimo si spezza
		var away: Vector3 = m.pos - from if from != Vector3.INF else Vector3.ZERO
		away.y = 0.0
		if away.length() > 0.05: _walk(m, away.normalized(), clampf(dmg * 0.012, 0.15, 0.6), 1.0)
		return
	men.erase(id)
	g.men.erase(m)
	Net.send_effect("raider_die", [id])
	Net.send_effect("corpse", [m.pos, Color(0.10, 0.32, 0.26) if m.wpn == "staff" else COAT, look_of(m.id), m.yaw])
	var it := {"bullets": randi_range(10, 24)} if m.wpn == "pistol" else {"shells": randi_range(5, 12)}
	if m.wpn == "staff":
		it = {"exotic": 1}
		if randf() < 0.3: it[["r_fire", "r_slide", "r_heal"][randi() % 3]] = 1
		if randf() < 0.35: it["p_mana"] = 1
		if randf() < 0.12: it["veil"] = 1
	if randf() < (0.3 if m.wpn == "staff" else 0.5): it[m.wpn] = 1
	if randf() < 0.15: it[Bal.PARTS[randi() % Bal.PARTS.size()]] = 1
	if randf() < 0.12: it.merge({["bow", "crossbow"][randi() % 2]: 1, "arrow": randi_range(5, 10)})
	if randf() < 0.5: it["battery"] = 1
	if randf() < 0.5: it["bandage"] = 1
	if randf() < 0.3: it["ration"] = 1
	if randf() < 0.4: it["piton"] = randi_range(2, 4)
	it["clothes"] = 1
	if randf() < 0.2: it["oldpack"] = 1
	Net.drop_items(m.pos + Vector3(0.5, 0.05, 0.3), it)

# ------------------------------------------------------------- rete e corpi

const COAT := Body.FOE

func packet(c: Vector3) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for g in groups:
		if not g.awake: continue
		for m in g.men:
			if out.size() < 10 * 8 and m.pos.distance_squared_to(c) < 90.0 * 90.0:
				out.append_array([m.id, m.pos.x, m.pos.y, m.pos.z, m.yaw, m.pitch, m.sp, ["pistol", "shotgun", "staff"].find(m.wpn)])
	return out

func see(a: PackedFloat32Array) -> void:
	var id := int(a[0])
	var s := [Vector3(a[1], a[2], a[3]), a[4], a[5], 0, true, ["pistol", "shotgun", "staff"][clampi(int(a[7]), 0, 2)], 100.0, 0, PackedVector3Array(), a[6], Vector3.BACK]
	if not vis.has(id):
		var v := Avatar.new()
		v.ext = s
		v.position = s[0]
		add_child(v)
		v.setup(id, Color(0.10, 0.32, 0.26) if a[7] > 1.5 else COAT, "", look_of(id))
		vis[id] = v
	vis[id].ext = s
	vis[id].apply(s)
	_seen[id] = 0.0

## Uno dei quattro popoli, uguale per tutti i giocatori.
static func look_of(id: int) -> int:
	return id % Body.NAMES.size()

func gone(id: int) -> void:
	if vis.has(id):
		vis[id].queue_free()
		vis.erase(id)
		_seen.erase(id)

func _process(dt: float) -> void:
	for id in _seen.keys():
		_seen[id] += dt
		if _seen[id] > 1.0: gone(id)
