class_name Shots
extends Node3D
## Cio' che i ragni lanciano: ragnatele che tirano verso di loro e sputi luminosi. Li vedono tutti;
## ognuno decide sul proprio schermo se e' stato colpito, cosi' schivare funziona anche con la rete lenta.

var game: Game
var enemies: Enemies
var _webs: Array[Dictionary] = []      ## {id, a, b, t, len, hold, m}
var _spits: Array[Dictionary] = []     ## {a, b, t, len, size, n, done}
var _hexes: Array[Dictionary] = []    ## {a, b, t, len, kind, n, l, done}
var _trails: Array[Dictionary] = []    ## {a, b, t, len, n, mt}
static var _strand: CylinderMesh
static var _wake: CylinderMesh
static var _blob: SphereMesh
static var _web_mat: StandardMaterial3D

func _ready() -> void:
	if _strand: return
	_strand = CylinderMesh.new()
	_strand.top_radius = 0.022; _strand.bottom_radius = 0.022; _strand.height = 1.0; _strand.radial_segments = 5; _strand.rings = 1
	_wake = CylinderMesh.new()      # sottile alla partenza, larga dove arriva: si legge il verso
	_wake.top_radius = 0.075; _wake.bottom_radius = 0.004; _wake.height = 1.0; _wake.radial_segments = 6; _wake.rings = 1
	_blob = SphereMesh.new()
	_blob.radius = 0.5; _blob.height = 1.0; _blob.radial_segments = 10; _blob.rings = 5
	_web_mat = StandardMaterial3D.new()
	_web_mat.albedo_color = Color(0.85, 0.87, 0.85)
	_web_mat.roughness = 0.35
	_web_mat.emission_enabled = true          # al buio il filo si deve intravedere
	_web_mat.emission = Color(0.5, 0.55, 0.6)
	_web_mat.emission_energy_multiplier = 0.22

func _mesh(m: Mesh, mt: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = m
	n.material_override = mt
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n

func web(id: int, a: Vector3, b: Vector3) -> void:
	Sfx.at("web", a, 3.0, randf_range(0.94, 1.08), 70.0)
	var strands: Array[MeshInstance3D] = []
	for i in 3: strands.append(_mesh(_strand, _web_mat))
	_webs.append({"id": id, "a": a, "b": b, "t": 0.0, "len": a.distance_to(b) / Bal.WEB_SPEED, "hold": 0.0, "me": false, "m": strands})

func spit(size: int, a: Vector3, b: Vector3) -> void:
	Sfx.at("spit", a, 1.0, [1.25, 1.0, 0.75][size], 60.0)
	var c: Color = Bal.SPIDER_EYES[size]
	var mt := StandardMaterial3D.new()
	mt.albedo_color = c * 0.3
	mt.emission_enabled = true
	mt.emission = c
	mt.emission_energy_multiplier = 1.6
	var n := _mesh(_blob, mt)
	# in volo e' un piccolo raggio, dove colpisce diventa una macchia
	n.transform = _along(a, b, 0.09 + size * 0.03, 1.1 + size * 0.25)
	n.position = a
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = 1.6
	l.omni_range = 7.0 + size * 2.0
	n.add_child(l)
	_spits.append({"a": a, "b": b, "t": 0.0, "len": a.distance_to(b) / Bal.SPIT_SPEED, "size": size, "n": n, "l": l, "done": false})

## Incantesimo di uno sciamano nemico: lento abbastanza da scansarsi. kind: 0 brace, 1 maledizione.
func hex(a: Vector3, b: Vector3, kind: int) -> void:
	var c: Color = Magic.MINT if kind == 1 else Color(0.80, 0.40, 0.16)
	Sfx.at("splat", a, 2.0, 1.7 if kind else 1.3, 70.0)
	var n := _mesh(_blob, Magic.glow(c, 0.9))
	n.position = a
	n.scale = Vector3(0.34, 0.34, 0.34)
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = 2.2
	l.omni_range = 9.0
	n.add_child(l)
	_hexes.append({"a": a, "b": b, "t": 0.0, "len": maxf(0.05, a.distance_to(b) / Bal.HEX_SPEED), "kind": kind, "n": n, "l": l, "done": false})

## Cura fra razziatori: un filo di luce da chi la lancia a chi la riceve.
func mend(a: Vector3, b: Vector3) -> void:
	Sfx.at("teleport", a, -8.0, 1.5, 50.0)
	var n := _mesh(_strand, Magic.glow(Magic.MINT, 2.0))
	n.transform = _along(a, b, 1.4, a.distance_to(b))
	get_tree().create_timer(0.5).timeout.connect(n.queue_free)

## Asse Y da a verso b: spessore e lunghezza dati.
static func _along(a: Vector3, b: Vector3, wide: float, long: float) -> Transform3D:
	var y := (b - a).normalized() if a.distance_to(b) > 0.01 else Vector3.UP
	var x := y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(x * wide, y * long, x.cross(y) * wide), (a + b) * 0.5)

## Scia di un balzo, del colore degli occhi. Compare tenue solo quando il ragno e' gia' arrivato, e si spegne subito.
func trail(size: int, a: Vector3, b: Vector3) -> void:
	var c: Color = Bal.SPIDER_EYES[size]
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mt.albedo_color = Color(c, 0.0)
	var n := _mesh(_wake, mt)
	n.transform = _along(a, b, 1.0 + size * 0.5, maxf(0.05, a.distance_to(b)))
	n.visible = false
	_trails.append({"a": a, "b": b, "t": 0.0, "len": maxf(0.3, a.distance_to(b) / Bal.SPIDER_LEAP) + 0.2, "n": n, "mt": mt})

## Taglia le ragnatele che mi tengono (martellata).
func cut() -> bool:
	var any := false
	for w in _webs:
		if w.me: any = true; w.me = false; w.hold = 99.0
	if any: Sfx.play("snap", -4.0, 1.5)
	return any

func held() -> bool:
	return _webs.any(func(w): return w.me)

func _physics_process(dt: float) -> void:
	var p := game.player if game.player and game.player.alive and not game.player.frozen else null
	_fly_hexes(dt, p)
	for i in range(_webs.size() - 1, -1, -1):
		var w: Dictionary = _webs[i]
		var alive: bool = enemies._vis.has(w.id)
		if alive: w.a = enemies._vis[w.id].n.position + enemies._vis[w.id].up * 0.25
		var tip: Vector3 = w.b
		if w.t < w.len:
			var old: Vector3 = w.a.lerp(w.b, w.t / w.len)
			w.t += dt
			tip = w.a.lerp(w.b, minf(1.0, w.t / w.len))
			if p and Geometry3D.get_closest_point_to_segment(p.chest(), old, tip).distance_to(p.chest()) < Bal.WEB_HIT:
				w.t = w.len
				w.me = true
				Sfx.play("web_hit", -3.0)
				p.shake = maxf(p.shake, 0.35)
				p.fear = minf(100.0, p.fear + 10.0)
				game.hud.say("Ragnatela: [V] taglia", "machete")
		else:
			w.hold += dt
			if w.me and p:
				tip = p.chest()
				if not alive or w.hold > Bal.WEB_TIME or tip.distance_to(w.a) < 1.8: w.me = false; w.hold = 99.0
				else: p.reel(w.a, dt)
		if not alive or (not w.me and w.hold > 0.5) or (w.me and not p):
			for m in w.m: m.queue_free()
			_webs.remove_at(i)
			continue
		_draw_web(w, tip)
	for i in range(_trails.size() - 1, -1, -1):
		var r: Dictionary = _trails[i]
		r.t += dt
		if r.t < r.len: continue      # ancora in volo: niente scia (0,2 s in piu' per il ritardo con cui lo si vede)
		var left: float = 1.0 - (r.t - r.len) / 1.2
		if left <= 0.0:
			r.n.queue_free()
			_trails.remove_at(i)
			continue
		r.n.visible = true
		r.mt.albedo_color.a = Bal.LEAP_GLOW * left
	for i in range(_spits.size() - 1, -1, -1):
		var s: Dictionary = _spits[i]
		s.t += dt
		if s.done:
			# macchia che si spegne sulla roccia
			var fade: float = 1.0 - s.t / 2.5
			s.l.light_energy = 1.2 * maxf(fade, 0.0)
			s.n.scale = Vector3.ONE * (0.3 + s.size * 0.12) * maxf(fade, 0.02)
			if fade <= 0.0: s.n.queue_free(); _spits.remove_at(i)
			continue
		var old: Vector3 = s.n.position
		var k: float = minf(1.0, s.t / s.len)
		s.n.position = s.a.lerp(s.b, k)
		var hit: bool = p != null and Geometry3D.get_closest_point_to_segment(p.chest(), old, s.n.position).distance_to(p.chest()) < Bal.SPIT_HIT
		if hit:
			p.struck(Bal.SPIDER_SIZES[s.size].bite * Bal.SPIT_DAMAGE, s.a, 1.0, false, "sciolto dallo sputo di un ragno", 2)
		if hit or k >= 1.0:
			s.done = true; s.t = 0.0
			s.n.basis = Basis()
			Sfx.at("splat", s.n.position, -4.0, 1.4)

func _fly_hexes(dt: float, p: Player) -> void:
	for i in range(_hexes.size() - 1, -1, -1):
		var s: Dictionary = _hexes[i]
		s.t += dt
		if s.done:
			var fade: float = 1.0 - s.t / 0.5
			s.l.light_energy = 3.0 * maxf(fade, 0.0)
			s.n.scale = Vector3.ONE * (1.3 - fade * 0.9)
			if fade <= 0.0:
				s.n.queue_free()
				_hexes.remove_at(i)
			continue
		var old: Vector3 = s.n.position
		var k: float = minf(1.0, s.t / s.len)
		s.n.position = s.a.lerp(s.b, k)
		var hit: bool = p != null and Geometry3D.get_closest_point_to_segment(p.chest(), old, s.n.position).distance_to(p.chest()) < Bal.HEX_HIT
		if hit and p.struck(Bal.HEX_DMG[s.kind], s.a, 1.5, false, "arso da uno sciamano", 3) and s.kind == 1:
			p.curse = maxf(p.curse, Bal.HEX_CURSE * (1.0 - p.hero.v("mres")))
			game.hud.say("Maledizione", "r_slide", true)
		if hit or k >= 1.0:
			s.done = true
			s.t = 0.0
			Sfx.at("splat", s.n.position, 0.0, 0.8)

func _draw_web(w: Dictionary, tip: Vector3) -> void:
	var a: Vector3 = w.a
	var d: Vector3 = tip - a
	var l := d.length()
	if l < 0.1: return
	var y := d / l
	var x := y.cross(Vector3.UP if absf(y.y) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	# tre fili che si aprono verso la preda
	for i in 3:
		var e: Vector3 = tip + (x * cos(TAU * i / 3.0) + z * sin(TAU * i / 3.0)) * 0.22
		var v := e - a
		var yy := v.normalized()
		var xx := yy.cross(z).normalized()
		w.m[i].global_transform = Transform3D(Basis(xx, v, xx.cross(yy)), a + v * 0.5)
