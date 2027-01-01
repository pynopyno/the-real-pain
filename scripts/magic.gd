class_name Magic
extends Node3D
## Magia (0.30, dal concept): rune scolpite nella pietra che si lanciano col mana, e altari che lo ridanno.
## Chi lancia decide i danni, come per le armi; gli altri ricevono solo gli effetti ("r_*" in Net.effect).

## Il segno di ogni runa, tratti in un quadrato -1..1: lo usano il disegno, la pietra in mano e l'altare.
const GLYPH := {
	"r_fire": [Vector2(0, -1), Vector2(-0.6, 0.3), Vector2(-0.6, 0.3), Vector2(0, 1), Vector2(0, 1), Vector2(0.6, 0.3), Vector2(0.6, 0.3), Vector2(0, -1), Vector2(0, -0.2), Vector2(0, 0.5)],
	"r_slide": [Vector2(-0.7, -0.8), Vector2(0.1, 0), Vector2(0.1, 0), Vector2(-0.7, 0.8), Vector2(0, -0.8), Vector2(0.8, 0), Vector2(0.8, 0), Vector2(0, 0.8)],
	"r_light": [Vector2(0, -1), Vector2(0, 1), Vector2(-0.8, 0), Vector2(0.8, 0), Vector2(-0.5, -0.5), Vector2(0.5, 0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5)],
	"r_heal": [Vector2(0, 1), Vector2(0, -0.4), Vector2(0, -0.4), Vector2(-0.7, -1), Vector2(0, -0.4), Vector2(0.7, -1), Vector2(-0.6, 0.4), Vector2(0.6, 0.4)],
	"r_feather": [Vector2(-0.5, 1), Vector2(0.5, -1), Vector2(-0.2, 0.4), Vector2(0.6, 0.2), Vector2(0.05, -0.1), Vector2(0.75, -0.35), Vector2(-0.35, 0.7), Vector2(-0.7, 0.1), Vector2(0, 0), Vector2(-0.4, -0.6)],
	"r_bark": [Vector2(-0.7, -0.9), Vector2(0.7, -0.9), Vector2(-0.7, -0.9), Vector2(-0.7, 0.2), Vector2(0.7, -0.9), Vector2(0.7, 0.2), Vector2(-0.7, 0.2), Vector2(0, 1), Vector2(0.7, 0.2), Vector2(0, 1), Vector2(0, -0.5), Vector2(0, 0.4)],
}
const WARM := Color(0.80, 0.50, 0.24)
const MINT := Color(0.44, 0.80, 0.55)

var game: Game
var bolts := []      ## braci in volo: {n, v, by, t, dmg, c carica, far metri fatti}
var orbs := []       ## lumi: {n, l, pos, t, by, k quanto e' largo, da 0 a 1}
var _altars := []    ## {n, l, m}

static func tint(k: String) -> Color:
	return WARM if k in ["r_fire", "r_light", "r_slide"] else MINT

## Il segno in rilievo, su una faccia rivolta a +Z.
static func carve(p: Node3D, k: String, at: Vector3, s: float, m: Material) -> void:
	var G: Array = GLYPH[k]
	for i in range(0, G.size(), 2):
		var a: Vector2 = G[i] * Vector2(s, -s)
		var b: Vector2 = G[i + 1] * Vector2(s, -s)
		ViewModel.part(p, ViewModel.box(Vector3(a.distance_to(b) + s * 0.14, s * 0.14, s * 0.12)), m, at + Vector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, 0), Vector3(0, 0, (b - a).angle()))

static func glow(c: Color, e := 1.0) -> StandardMaterial3D:
	return ViewModel.mat(c * 0.5, 0.6, c * e)

## Una runa a terra, in mano o altrove: una tavoletta di pietra col segno acceso.
static func tablet(p: Node3D, k: String, at := Vector3.ZERO, rot := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = at
	n.rotation = rot
	p.add_child(n)
	ViewModel.part(n, ViewModel.box(Vector3(0.10, 0.13, 0.028)), ViewModel.mat(Color(0.17, 0.16, 0.16), 0.95), Vector3.ZERO)
	carve(n, k, Vector3(0, 0, 0.015), 0.036, glow(tint(k), 0.9))
	return n

## Il bastone, in piedi lungo +Y, con l'impugnatura all'origine.
static func staff(p: Node3D) -> void:
	var wood := ViewModel.mat(Color(0.20, 0.12, 0.08), 0.95)
	ViewModel.part(p, ViewModel.cyl(0.013, 0.017, 0.95), wood, Vector3(0, 0.12, 0))
	for s: float in [-1.0, 1.0]: ViewModel.part(p, ViewModel.cyl(0.005, 0.011, 0.17), wood, Vector3(s * 0.035, 0.66, 0), Vector3(0, 0, s * -0.38))
	ViewModel.part(p, ViewModel.box(Vector3(0.034, 0.055, 0.034)), glow(MINT, 0.8), Vector3(0, 0.68, 0), Vector3(0.5, 0.6, 0.3))
	ViewModel.part(p, ViewModel.cyl(0.021, 0.021, 0.07), ViewModel.mat(Color(0.33, 0.14, 0.13), 0.95), Vector3(0, 0.50, 0))

## Il liuto, tenuto per il manico: la cassa sta in basso a sinistra.
static func lute(p: Node3D) -> void:
	var n := Node3D.new()
	n.position = Vector3(-0.02, 0.03, -0.06)
	n.rotation = Vector3(-0.35, 0.25, -0.75)
	p.add_child(n)
	var wood := ViewModel.mat(Color(0.34, 0.20, 0.11), 0.7)
	var dark := ViewModel.mat(Color(0.13, 0.08, 0.06), 0.9)
	ViewModel.part(n, ViewModel.box(Vector3(0.03, 0.34, 0.022)), dark, Vector3(0, 0.02, 0))
	ViewModel.part(n, ViewModel.box(Vector3(0.05, 0.08, 0.02)), dark, Vector3(0, 0.21, -0.02), Vector3(-0.6, 0, 0))
	var body := ViewModel.cyl(0.10, 0.10, 0.055)
	body.radial_segments = 8
	ViewModel.part(n, body, wood, Vector3(0, -0.22, 0), Vector3(PI / 2, 0, 0), Vector3(1.0, 1.0, 1.25))
	ViewModel.part(n, ViewModel.cyl(0.03, 0.03, 0.058), dark, Vector3(0, -0.20, 0.001), Vector3(PI / 2, 0, 0))
	for i in 4: ViewModel.part(n, ViewModel.box(Vector3(0.002, 0.46, 0.002)), ViewModel.mat(Color(0.62, 0.55, 0.42), 0.4), Vector3(-0.010 + i * 0.0066, -0.05, 0.031))

# ------------------------------------------------------------------ altari

func build() -> void:
	for i in game.gen.altars.size():
		var n := Node3D.new()
		n.position = game.gen.altars[i]
		n.rotation.y = float(hash([Net.seed_v, i]) % 628) * 0.01
		add_child(n)
		var stone := ViewModel.mat(Color(0.15, 0.15, 0.16), 0.95)
		ViewModel.part(n, ViewModel.cyl(0.85, 1.0, 0.18), stone, Vector3(0, 0.05, 0))
		ViewModel.part(n, ViewModel.cyl(0.55, 0.68, 0.16), stone, Vector3(0, 0.2, 0))
		ViewModel.part(n, ViewModel.box(Vector3(0.62, 1.35, 0.26)), stone, Vector3(0, 0.92, 0), Vector3(-0.05, 0, 0.03))
		ViewModel.part(n, ViewModel.box(Vector3(0.44, 0.30, 0.22)), stone, Vector3(0.05, 1.68, 0), Vector3(0, 0, 0.32))
		var m := glow(MINT, 1.1)
		carve(n, altar_rune(i), Vector3(0, 1.08, 0.15), 0.22, m)
		var l := game._omni(n, Vector3(0, 1.2, 0.9), MINT, 1.3, 9.0)
		_altars.append({"n": n, "l": l, "m": m})
		game._far.append([n, 80.0])
		if Net.opened.has(Bal.ALTAR + i): _spent(i)

## Quale runa da': uguale per tutti, dal seme.
func altar_rune(i: int) -> String:
	var all := Bal.RUNES.keys()
	return all[(hash([Net.seed_v, Net.level, "altari"]) + i) % all.size()]

func _spent(i: int) -> void:
	_altars[i].m.emission = Color.BLACK
	_altars[i].m.albedo_color = Color(0.10, 0.11, 0.11)
	_altars[i].l.visible = false

## Toccato da qualcuno: la runa a chi l'ha toccato, il mana a chi gli sta vicino.
func open(i: int, by: int) -> void:
	if i >= _altars.size(): return
	_spent(i)
	var at: Vector3 = game.gen.altars[i] + Vector3.UP
	Sfx.at("teleport", at, -8.0, 1.5)
	_ring(at, MINT, 5.0)
	var p := game.player
	if p == null or not p.alive: return
	if p.chest().distance_to(at) < Bal.ALTAR_R or by == Net.me():
		p.mana = p.top_mana()
	if by != Net.me(): return
	var k := altar_rune(i)
	p.learn("rune", 20.0)
	game.hud.say("[B] per scegliere la runa", k)
	p.add_item(k, 1)

# ----------------------------------------------------------------- lanciare

static func cost(p: Player, k: String) -> float:
	return Bal.RUNES[k].mana

## Potenza senza critico, per cure e scorze.
static func might(p: Player) -> float:
	return (1.0 + p.hero.v("spell_dmg")) * p.hero.skill("spell_dmg") * (Bal.STAFF if p.have("staff") > 0 else 1.0)

## Cure e scorze crescono piu' piano dei danni: un maestro non deve tenere in vita tutti da solo.
static func balm(p: Player) -> float:
	return pow(might(p), 0.6)

## Quanto rende una carica c, da 0 a 1: vale per danni, cure e durate. L'area colpita segue la stessa quota, quindi il raggio la sua radice.
static func worth(c: float) -> float:
	return 1.0 if c >= 1.0 else Bal.CAST_CUT * pow(maxf(c, 0.0), Bal.CAST_BEND)

static func speed(c: float) -> float:
	return Bal.BOLT_SPEED if c >= 1.0 else lerpf(Bal.BOLT_SLOW.x, Bal.BOLT_SLOW.y, c)

static func flat(c: float) -> float:
	return Bal.BOLT_FLAT if c >= 1.0 else 0.0

## Dove si trova dopo t secondi una cosa lanciata da o verso d con carica c.
static func along(o: Vector3, d: Vector3, c: float, t: float) -> Vector3:
	var v := speed(c)
	var fall := maxf(0.0, t - flat(c) / v)
	return o + d * v * t + Vector3.DOWN * 0.5 * Bal.BOLT_FALL * fall * fall

## Secondi di volo prima della roccia, o di aver fatto r metri.
func _flight(o: Vector3, d: Vector3, c: float, r: float) -> float:
	var t := 0.0
	var gone := 0.0
	var a := o
	while gone < r:
		var b := along(o, d, c, t + 0.04)
		var l := a.distance_to(b)
		var hit := game.gen.march(a, (b - a) / l, l + 0.7)      # si ferma a un palmo dalla parete
		if hit >= 0.0: return t + 0.04 * clampf((hit - 0.7) / l, 0.0, 1.0)
		t += 0.04
		gone += l
		a = b
	return t

static func lasting(p: Player) -> float:
	return (1.0 + p.hero.v("last") + p.hero.v("buff")) * p.hero.skill("last")

## c = carica raggiunta: sotto 1 costa meno mana, ma rende molto meno (vedi worth).
func cast(p: Player, k: String, c := 1.0) -> void:
	if p.count(k) <= 0 or p._blow_t > 0.0 or p.mode == Player.M.MANTLE: return
	var R: Dictionary = Bal.RUNES[k]
	var pay := cost(p, k) * c
	if p.mana < pay:
		game.hud.say("Mana: serve %d" % ceili(pay), k, true)
		Sfx.play("empty", -12.0, 0.8)
		p._blow_t = 0.3
		return
	if randf() >= p.hero.v("free"): p.mana -= pay
	var s := worth(c)
	var wide := sqrt(s)
	p._mana_wait = Bal.MANA_WAIT * p.hero.skill("mana_wait")
	p._blow_t = R.cool
	p._vm.strike()
	var o := p.cam.global_position
	var d := -p.cam.global_basis.z
	if R.has("dmg"):      # il contraccolpo di un'arma, piu' morbido
		p._rc_to += Vector2(0.022 if k == "r_fire" else 0.040, randf_range(-0.012, 0.012)) * wide
		p.shake = maxf(p.shake, (0.22 if k == "r_fire" else 0.5) * wide)
	var crit := (Bal.STAFF if p.have("staff") > 0 else 1.0)
	match k:
		"r_fire": Net.send_effect("r_fire", [o + d * 0.5 + p.cam.global_basis * Vector3(0.18, -0.14, 0), d * speed(c), Net.me(), R.dmg * s * crit * p.power("spell_dmg"), c])
		"r_slide":
			var reach: float = R.r * wide
			Net.send_effect("r_slide", [o, d, Net.me(), wide])
			for f in near(o + d * reach * 0.5, reach * 0.75):
				var v: Vector3 = f.pos - o
				if v.length() > reach or v.length() > 1.0 and v.normalized().dot(d) < 0.55 or not _clear(o, f.pos): continue
				_wound(p, f, R.dmg * s * crit * p.power("spell_dmg"), v.normalized(), 1.4, WARM)
		"r_light":
			Net.send_effect("r_light", [o, d, Net.me(), R.time * s * lasting(p), c, maxf(_flight(o, d, c, R.r), 0.001)])
		"r_heal": Net.send_effect("r_heal", [p.chest(), R.hp * s * balm(p), Net.me(), s])
		"r_feather": Net.send_effect("r_feather", [p.chest(), R.time * s * lasting(p), Net.me(), s])
		"r_bark": Net.send_effect("r_bark", [p.chest(), R.hp * s * balm(p), Net.me(), R.time * s * lasting(p), s])
	if not R.has("dmg"): p.learn("rune", R.mana * 0.15 * s)

func _wound(p: Player, f: Dictionary, dmg: float, dir: Vector3, force: float, c: Color) -> void:
	Net.send_effect("blow", [f.kind, f.id, f.pos, dir, force, c])
	Net.strike(f.kind, f.id, dmg, p.cam.global_position)
	p.learn("rune", minf(dmg, 90.0) * Bal.XP_HIT)
	p.hit_head = f.get("head", false) or p.hit_head and p.spell_t >= 1.0      # piu' bersagli insieme: basta una testa
	if p.spell_t < 1.0: Sfx.play("spell_hit", -3.0, (1.25 if p.hit_head else 1.0) * randf_range(0.97, 1.03))      # un suono solo per lancio, e lo sente chi ha colpito
	p.spell_t = 1.0
	p.spell_col = c
	p.shake = maxf(p.shake, 0.18)

## Addosso al mostro colpito, per tutti: scintille del colore della runa e un bagliore che lo stacca dal buio.
func sear(at: Vector3, c: Color) -> void:
	var q := CPUParticles3D.new()
	q.one_shot = true
	q.explosiveness = 0.9
	q.amount = 18
	q.lifetime = 0.7
	var m := BoxMesh.new()
	m.size = Vector3.ONE * 0.045
	m.material = glow(c, 2.4)
	q.mesh = m
	q.direction = Vector3.UP
	q.spread = 85.0
	q.initial_velocity_min = 1.5
	q.initial_velocity_max = 4.5
	q.gravity = Vector3(0, -5, 0)
	q.scale_amount_curve = _fade()
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.position = at
	add_child(q)
	q.emitting = true
	q.finished.connect(q.queue_free)
	_flash(at + Vector3.UP * 0.3, c, 2.2)

static var _shrink: Curve
static func _fade() -> Curve:
	if _shrink == null:
		_shrink = Curve.new()
		_shrink.add_point(Vector2(0, 1))
		_shrink.add_point(Vector2(1, 0))
	return _shrink

func _clear(a: Vector3, b: Vector3) -> bool:
	var l := a.distance_to(b)
	if l < 0.6: return true
	var t := game.gen.march(a, (b - a) / l, l)
	return t < 0.0 or t > l - 0.7

## Tutti i mostri entro r metri: {kind, id, pos}, uno per mostro.
func near(c: Vector3, r: float) -> Array:
	var E := game.enemies
	var out := []
	for id in E._vis:
		if E._vis[id].n.position.distance_to(c) < r: out.append({"kind": "spider", "id": id, "pos": E._vis[id].n.position})
	for who: Array in [["raider", E.raiders.vis], ["zombie", E.zombies.vis]]:
		for id in who[1]:
			var q: Vector3 = who[1][id].position + Vector3.UP * (.68 if who[1][id].get_meta("duck",false) else 1.1)
			if q.distance_to(c) < r: out.append({"kind": who[0], "id": id, "pos": q})
	var seen := {}
	for b in E.bosses.balls():
		if not seen.has(b[0]) and b[1].distance_to(c) < r + b[2]:
			seen[b[0]] = true
			out.append({"kind": "boss", "id": b[0], "pos": b[1]})
	for id in E.critters.vis:
		var b: Array = E.critters.ball(id)
		if b[0].distance_to(c) < r: out.append({"kind": "critter", "id": id, "pos": b[0]})
	return out

# ------------------------------------------------------------- canti e fiale

var auras := {}      ## chi canta: {k, s forza, t, r}

## Il canto segue chi canta: vale per tutti quelli che gli stanno abbastanza vicino, lui compreso. Uno alla volta.
func sing(p: Player, k: String) -> void:
	if p.count(k) <= 0 or p._blow_t > 0.0 or p.mode == Player.M.MANTLE: return
	var c: float = Bal.SONGS[k].mana
	p._blow_t = 1.0
	if p.mana < c:
		game.hud.say("Mana: serve %d" % int(c), k, true)
		Sfx.play("empty", -12.0, 0.8)
		return
	p.mana -= c
	p._mana_wait = Bal.MANA_WAIT * p.hero.skill("mana_wait")
	p._vm.strike()
	var r := Bal.SONG_R
	var fans := game._avatars.keys().filter(func(id): return _singer(id) and game._avatars[id].position.distance_to(p.global_position) < r).size()
	p.learn("rune", 6.0 + 5.0 * fans)
	Net.send_effect("r_song", [p.chest(), k, Net.me(), (1.0 + p.hero.v("song")) * p.hero.skill("song"), Bal.SONG_TIME * (1.0 + p.hero.v("buff")), r])

func _singer(id: int) -> bool:
	return Net.players.has(id) and Net.players[id].status == "cave" and game._avatars.has(id)

## I canti che arrivano a questo giocatore: {quale: {s, t}}. Due uguali non si sommano, vale il piu' forte.
func heard(p: Player) -> Dictionary:
	var out := {}
	for id in auras:
		var a: Dictionary = auras[id]
		if id != Net.me() and (not _singer(id) or game._avatars[id].position.distance_to(p.global_position) > a.r): continue
		if not out.has(a.k) or out[a.k].s < a.s: out[a.k] = {"s": a.s, "t": a.t}
	return out

func hurl(p: Player) -> void:
	if p.count("acid") <= 0 or p._blow_t > 0.0: return
	p.bag.remove("acid")
	p._blow_t = 0.7
	p._vm.strike()
	p.learn("alchimia", 5.0)
	var d := -p.cam.global_basis.z
	Net.send_effect("r_acid", [p.cam.global_position + d * 0.4, d * Bal.ACID.v + Vector3.UP * 2.0, Net.me(), Bal.ACID.dmg * (1.0 + p.hero.v("brew")) * p.hero.skill("brew")])
	if p.count("acid") <= 0: p._back = Bal.HAND_ITEMS.find(p.melee())

# ------------------------------------------------------------------ effetti

func effect(kind: String, d: Array) -> void:
	var p := game.player
	var mine: bool = p != null and p.alive
	if not kind in ["r_burst", "r_splash"]: _gesture(d[2])
	match kind:
		"r_fire":
			var n := Node3D.new()
			n.position = d[0]
			add_child(n)
			ViewModel.part(n, ViewModel.box(Vector3.ONE * 0.13 * lerpf(0.4, 1.0, worth(d[4]))), glow(WARM, 2.2), Vector3.ZERO, Vector3(0.6, 0.6, 0))
			game._omni(n, Vector3.ZERO, WARM, 1.6 * lerpf(0.3, 1.0, worth(d[4])), 9.0)
			bolts.append({"n": n, "v": d[1], "by": d[2], "t": 5.0, "dmg": d[3], "c": d[4], "far": 0.0})
			Sfx.at("throw", d[0], -4.0, 0.7)
		"r_burst":
			for b in bolts:
				if b.by == d[1] and not b.has("acid"): b.t = minf(b.t, 0.0) if b.n.position.distance_to(d[0]) < 6.0 else b.t
			_ring(d[0], WARM, Bal.RUNES.r_fire.r * d[2])
			_flash(d[0], WARM, 3.0 * d[2])
			game.enemies._dust(d[0], Vector3.UP, ceili(8 * d[2]), WARM)
			Sfx.at("break_stone", d[0], -2.0 - 10.0 * (1.0 - d[2]), 0.7 + 0.5 * (1.0 - d[2]))
		"r_song":
			auras[d[2]] = {"k": d[1], "s": d[3], "t": d[4], "r": d[5]}
			_ring(d[0], WARM, d[5])
			Sfx.at(str(d[1]).replace("s_", "song_"), d[0], -4.0)
			if Net.is_host() and d[1] != "s_rest": game.enemies.zombies.hear(d[0], Bal.SONG_HEARD)
		"r_acid":
			var n := Node3D.new()
			n.position = d[0]
			add_child(n)
			ViewModel.part(n, ViewModel.cyl(0.03, 0.06, 0.16), glow(MINT, 0.7), Vector3.ZERO)
			bolts.append({"n": n, "v": d[1], "by": d[2], "t": 5.0, "dmg": d[3], "acid": true})
			Sfx.at("throw", d[0], -4.0)
		"r_splash":
			for b in bolts:
				if b.by == d[1] and b.has("acid") and b.n.position.distance_to(d[0]) < 6.0: b.t = 0.0
			_ring(d[0], MINT, Bal.ACID.r)
			_flash(d[0], MINT, 2.0)
			game.enemies._dust(d[0], Vector3.UP, 10, MINT)
			Sfx.at("break_glass", d[0], 0.0, 0.9)
			Sfx.at("spit", d[0], -4.0, 0.7)
		"r_slide":
			Sfx.at("rocks", d[0], -12.0 * (1.0 - d[3]), 1.2)
			for i in 4: game.enemies._dust(d[0] + d[1] * (1.4 + i * 1.5) * d[3] + Vector3.DOWN * 0.8, d[1], ceili(9 * d[3]))
			_flash(d[0] + d[1] * 2.0 * d[3], WARM, 1.6 * d[3])
		"r_light":
			var old := orbs.filter(func(x): return x.by == d[2])
			if old.size() >= Bal.ORBS: old[0].t = 0.0
			var n := Node3D.new()
			n.position = d[0]
			add_child(n)
			var k := maxf(sqrt(worth(d[4])), 0.25)
			ViewModel.part(n, ViewModel.box(Vector3.ONE * 0.12 * k), glow(WARM, 1.8), Vector3.ZERO, Vector3(0.6, 0.6, 0))
			var go := func(t: float) -> void:
				n.position = along(d[0], d[1], d[4], t) + d[1] * 0.3 * (1.0 - t / d[5])
			n.create_tween().tween_method(go, 0.0, d[5], d[5] * 1.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			orbs.append({"n": n, "l": game._omni(n, Vector3.ZERO, WARM.lightened(0.25), 2.6, Bal.ORB_R * k), "pos": along(d[0], d[1], d[4], d[5]), "t": d[3], "by": d[2], "k": k})
			Sfx.at("throw", d[0], -8.0, 1.5)
		"r_heal":
			var r: float = Bal.RUNES.r_heal.r * sqrt(d[3])
			_ring(d[0], MINT, r)
			Sfx.at("web_hit", d[0], -8.0, 1.5)
			if mine and p.chest().distance_to(d[0]) < r:
				# le stesse ferite non si richiudono di continuo: vale per chi riceve, chiunque lanci
				var q := Player.fresh(p.soothed)
				p.heal(d[1] * q * (1.0 if d[2] == Net.me() else Bal.HEAL_OTHERS))
				if q < 0.6: game.hud.say("Ferite appena curate: %d s" % ceili(p.soothed), "r_heal", true)
				p.soothed = minf(Bal.RUNE_REST, p.soothed + Bal.RUNE_REST * d[3])      # tanti soffi piccoli non aggirano il riposo
		"r_feather":
			var r: float = Bal.RUNES.r_feather.r * sqrt(d[3])
			_ring(d[0], MINT, r)
			Sfx.at("swing", d[0], -6.0, 0.6)
			if mine and p.chest().distance_to(d[0]) < r: p.feather = maxf(p.feather, d[1])
		"r_bark":
			var r: float = Bal.RUNES.r_bark.r * sqrt(d[4])
			_ring(d[0], MINT, r)
			Sfx.at("break_wood", d[0], -6.0, 0.6)
			if mine and p.chest().distance_to(d[0]) < r:
				var had := p.ward if p.ward_t > 0.0 else 0.0
				var got: float = d[1] * Player.fresh(p.barked)
				p.ward = maxf(had, got)
				p.barked = minf(Bal.RUNE_REST, p.barked + Bal.RUNE_REST * d[4])
				p.ward_t = d[3] if had <= 0.0 else maxf(p.ward_t, d[3])

func _gesture(by: int) -> void:
	if game._avatars.has(by): game._avatars[by].swing(0)

func _flash(at: Vector3, c: Color, e: float) -> void:
	var l := game._omni(self, at, c, e, 12.0)
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.45)
	tw.tween_callback(l.queue_free)

## Cerchio sottile che si allarga e svanisce.
func _ring(at: Vector3, c: Color, r: float) -> void:
	var m := glow(c, 1.4)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var n := ViewModel.part(self, ViewModel.torus(0.96, 1.0), m, at + Vector3.DOWN * 0.5, Vector3.ZERO, Vector3.ONE * 0.2)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tw := n.create_tween().set_parallel()
	tw.tween_property(n, "scale", Vector3(r, 1.0, r), 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.55)
	tw.tween_property(m, "emission_energy_multiplier", 0.0, 0.55)
	tw.chain().tween_callback(n.queue_free)

func _physics_process(dt: float) -> void:
	for id in auras.keys():
		auras[id].t -= dt
		if auras[id].t <= 0.0 or id != Net.me() and not _singer(id): auras.erase(id)
	for i in range(orbs.size() - 1, -1, -1):
		var b: Dictionary = orbs[i]
		b.t -= dt
		b.l.light_energy = 2.6 * clampf(b.t / 8.0, 0.0, 1.0)
		b.n.rotation.y += dt
		if b.t <= 0.0:
			b.n.queue_free()
			orbs.remove_at(i)
	for i in range(bolts.size() - 1, -1, -1):
		var b: Dictionary = bolts[i]
		b.t -= dt
		if b.t > 0.0 and _fly(b, dt): continue
		b.n.queue_free()
		bolts.remove_at(i)

## Avanza una brace. Solo chi l'ha lanciata decide cosa prende.
func _fly(b: Dictionary, dt: float) -> bool:
	var acid := b.has("acid")
	if acid: b.v.y -= Bal.GRAVITY * dt
	elif b.far >= flat(b.c): b.v.y -= Bal.BOLT_FALL * dt
	var a: Vector3 = b.n.position
	var dir: Vector3 = b.v.normalized()
	var l: float = b.v.length() * dt
	if not acid: b.far += l
	b.n.rotation += Vector3(7, 9, 0) * dt
	var t := game.gen.march(a, dir, l + 0.1)
	var f := {}
	if b.by == Net.me(): f = game.enemies.trace(a, dir, t if t >= 0.0 else l + 0.1)
	if f.is_empty() and t < 0.0:
		b.n.position = a + b.v * dt
		return true
	var at: Vector3 = f.pos if not f.is_empty() else a + dir * maxf(t - 0.1, 0.0)
	b.n.position = at
	if b.by != Net.me(): return false
	var wide := 1.0 if acid else sqrt(worth(b.c))
	Net.send_effect("r_splash" if acid else "r_burst", [at, Net.me()] + ([] if acid else [wide]))
	var p := game.player
	if p == null: return false
	if not f.is_empty(): _wound(p, f, b.dmg * (1.4 if f.head else 1.0), dir, 1.0, MINT if acid else WARM)
	for o in near(at, Bal.ACID.r if acid else Bal.RUNES.r_fire.r * wide):
		if not f.is_empty() and o.kind == f.kind and o.id == f.id or not _clear(at - dir * 0.2, o.pos): continue
		_wound(p, o, b.dmg * (0.7 if acid else 0.5), (o.pos - at).normalized(), 0.6, MINT if acid else WARM)
	return false

## Luci accese, per la paura e per i ragni.
func lights() -> Array:
	return orbs.filter(func(x): return x.t > 3.0)
