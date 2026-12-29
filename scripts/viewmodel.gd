class_name ViewModel
extends Node3D
## Mani e oggetto in prima persona. La torcia sta al petto: vedi Player.chest_lamp().

var player: Player
var right := Node3D.new()
var left := Node3D.new()
var _items := {}
var _shown := ""
var _swing := 0.0
var _swap := 0.0
var _kick := 0.0
var _force := 1.0
var _flash := 0.0
var _hands: Array[Node3D] = []
var _sack: Node3D
var _fist := {}
static var _meshes := {}
## Mano che regge da sotto: manico lungo -Z, palmo in su. Destra e sinistra (gia' specchiata).
const UNDER_R := Basis(Vector3(0, -1, 0), Vector3(0, 0, -1), Vector3(1, 0, 0))
const UNDER_L := Basis(Vector3(0, 1, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0))
## Oggetto -> posa della destra e dove passa il manico.
const HOLD := {
	"": ["presa", Vector3(-0.02, 0.03, -0.06)], "pistol": ["presa", Vector3(-0.02, 0.055, -0.08)], "shotgun": ["presa", Vector3(-0.02, 0.055, -0.08)],
	"piton": ["presa", Vector3(0, 0.02, -0.04)], "rope": ["presa", Vector3(0, 0.02, -0.06)], "ladder": ["sotto", Vector3(0, 0.02, -0.06)],
	"stone": ["larga", Vector3(-0.01, 0.05, -0.07)], "ration": ["larga", Vector3(-0.01, 0.05, -0.07)], "bandage": ["larga", Vector3(-0.01, 0.05, -0.07)],
}
var _grip: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _gn: Array[Vector3] = [Vector3.UP, Vector3.UP]
var _phase := -1
var _lamp: OmniLight3D

static func mat(c: Color, r := 0.8, e := Color.BLACK, m := 0.0) -> StandardMaterial3D:
	var x := StandardMaterial3D.new()
	x.albedo_color = c
	x.roughness = r
	x.metallic = m
	if e != Color.BLACK:
		x.emission_enabled = true
		x.emission = e
	return x

static func part(p: Node3D, m: Mesh, mt: Material, pos: Vector3, rot := Vector3.ZERO, sc := Vector3.ONE) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = m
	i.material_override = mt
	i.position = pos
	i.rotation = rot
	i.scale = sc
	p.add_child(i)
	return i

static func cyl(r0: float, r1: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r0; c.bottom_radius = r1; c.height = h; c.radial_segments = 10; c.rings = 1
	return c

static func caps(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r; c.height = h; c.radial_segments = 12; c.rings = 4
	return c

static func box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b

static func torus(a: float, b: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = a; t.outer_radius = b; t.rings = 20; t.ring_segments = 8
	return t

static func build_piton(p: Node3D) -> void:
	var st := mat(Color(0.55, 0.55, 0.58), 0.35, Color.BLACK, 0.85)
	part(p, cyl(0.013, 0.004, 0.2), st, Vector3(0, -0.02, 0))
	part(p, torus(0.022, 0.034), st, Vector3(0, 0.09, 0), Vector3(PI / 2, 0, 0))

static func flame(p: Node3D, pos: Vector3, size: Vector2, green := false) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/flame.gdshader")
	m.set_shader_parameter("tex_h", load("res://assets/tex/rock.png"))
	if green:
		m.set_shader_parameter("hot", Vector3(0.75, 1.0, 0.6))
		m.set_shader_parameter("cold", Vector3(0.08, 0.8, 0.2))
	var i := part(p, q, m, pos, Vector3.ZERO, Vector3(size.x, size.y, 1))
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.extra_cull_margin = 2.0
	return i

## Lama lungo +Y, filo verso -Z: si allarga in punta. Il manico sta sull'origine.
static func machete(p: Node3D, steel: Material, grip: Material) -> void:
	part(p, box(Vector3(0.026, 0.13, 0.034)), grip, Vector3(0, 0.0, 0))
	part(p, box(Vector3(0.030, 0.022, 0.046)), grip, Vector3(0, -0.068, -0.006))
	part(p, box(Vector3(0.034, 0.012, 0.06)), steel, Vector3(0, 0.07, -0.004))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prof := [[0.07, 0.016, -0.020], [0.24, 0.018, -0.034], [0.37, 0.020, -0.052], [0.44, 0.004, -0.036], [0.47, -0.016, -0.020]]      # y, dorso, filo
	for i in prof.size() - 1:
		var a: Array = prof[i]
		var b: Array = prof[i + 1]
		for s: float in [1.0, -1.0]:
			var q := [Vector3(0.004 * s, a[0], a[1]), Vector3(0, a[0], a[2]), Vector3(0, b[0], b[2]), Vector3(0.004 * s, b[0], b[1])]
			for j: int in ([0, 1, 2, 0, 2, 3] if s > 0.0 else [0, 2, 1, 0, 3, 2]): st.add_vertex(q[j])
		for j: int in [0, 1, 2, 2, 1, 3]:
			st.add_vertex([Vector3(-0.004, a[0], a[1]), Vector3(0.004, a[0], a[1]), Vector3(-0.004, b[0], b[1]), Vector3(0.004, b[0], b[1])][j])
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m = steel.duplicate()
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	part(p, st.commit(), m, Vector3.ZERO)

## Canna verso -Z.
static func build_gun(p: Node3D, kind: String) -> void:
	var st := mat(Color(0.16, 0.16, 0.18), 0.38, Color.BLACK, 0.85)
	var rust := mat(Color(0.30, 0.19, 0.12), 0.7, Color.BLACK, 0.5)
	var wood := mat(Color(0.30, 0.17, 0.08), 0.7)
	if kind == "machete":      # tenuto dritto davanti a se'
		var b := Node3D.new()
		b.rotation.x = -0.35
		p.add_child(b)
		machete(b, mat(Color(0.46, 0.47, 0.49), 0.35, Color.BLACK, 0.7), wood)
	elif kind == "pistol":
		part(p, box(Vector3(0.034, 0.042, 0.23)), st, Vector3(0, 0.05, -0.10))
		part(p, cyl(0.013, 0.013, 0.06), rust, Vector3(0, 0.052, -0.235), Vector3(PI / 2, 0, 0))
		part(p, box(Vector3(0.03, 0.12, 0.05)), wood, Vector3(0, -0.02, 0.0), Vector3(0.25, 0, 0))
		part(p, box(Vector3(0.006, 0.012, 0.01)), st, Vector3(0, 0.077, -0.2))
	else:
		part(p, cyl(0.017, 0.017, 0.62), st, Vector3(0, 0.07, -0.42), Vector3(PI / 2, 0, 0))
		part(p, cyl(0.014, 0.014, 0.50), rust, Vector3(0, 0.035, -0.37), Vector3(PI / 2, 0, 0))
		part(p, box(Vector3(0.042, 0.075, 0.22)), st, Vector3(0, 0.045, -0.03))
		part(p, box(Vector3(0.05, 0.05, 0.17)), wood, Vector3(0, 0.033, -0.38)).name = "pump"
		part(p, box(Vector3(0.03, 0.11, 0.046)), wood, Vector3(0, -0.02, 0.0), Vector3(0.25, 0, 0))
		part(p, box(Vector3(0.032, 0.06, 0.13)), wood, Vector3(0, 0.015, 0.12), Vector3(-0.3, 0, 0))

## Una mano di assets/corpi/mani.glb (strumenti/crea_mani.py), col colore del giocatore. La sinistra e' la destra
## specchiata, salvo dove il personaggio ne ha una sua (la tenaglia di Verricello).
static func hand(look: int, pose: String, is_left := false) -> MeshInstance3D:
	if _meshes.is_empty():
		var root: Node = load("res://assets/corpi/mani.glb").instantiate()
		for c in root.get_children():
			if c is MeshInstance3D: _meshes[str(c.name)] = c.mesh
		root.free()
	var own := "m%ds_%s" % [look, pose]
	var i := MeshInstance3D.new()
	i.mesh = _meshes[own if is_left and _meshes.has(own) else "m%d_%s" % [look, pose]]
	for k in i.mesh.get_surface_count():
		var mt := mat(Color.WHITE, 0.62)
		mt.vertex_color_use_as_albedo = true
		var src := i.mesh.surface_get_material(k)
		if src and src.resource_name == "Tinta": mt.albedo_color = Net.my_color.darkened(0.2)
		i.set_surface_override_material(k, mt)
	return i

func _ready() -> void:
	scale = Vector3.ONE * 0.42   # piccolo e vicino: non entra mai nella roccia
	add_child(right); add_child(left)
	right.position = Vector3(0.30, -0.30, -0.55)
	left.position = Vector3(-0.36, -0.32, -0.55)
	for k in ["presa", "larga", "sotto"]:
		_fist[k] = hand(Net.my_body, k)
		right.add_child(_fist[k])
	var gl := hand(Net.my_body, "sotto", true)
	gl.basis = UNDER_L * Basis.from_scale(Vector3(-1, 1, 1))
	left.add_child(gl)
	_hold("")
	var wood := mat(Color(0.33, 0.2, 0.1))
	var steel := mat(Color(0.4, 0.4, 0.43), 0.4, Color.BLACK, 0.8)
	var n := Node3D.new()  # martello + picchetto
	part(n, cyl(0.013, 0.016, 0.34), wood, Vector3(0, 0.06, -0.06), Vector3(-0.5, 0, 0))
	part(n, box(Vector3(0.05, 0.055, 0.13)), steel, Vector3(0, 0.21, -0.14), Vector3(-0.5, 0, 0))
	_items["piton"] = n
	n = Node3D.new()  # borsa di melma
	part(n, caps(0.05, 0.12), mat(Color(0.10, 0.28, 0.12), 0.35, Color(0.08, 0.42, 0.13)), Vector3(0, 0.0, -0.07))
	part(n, cyl(0.018, 0.028, 0.05), mat(Color(0.06, 0.05, 0.04), 0.95), Vector3(0, 0.07, -0.07))
	_items["slime"] = n
	n = Node3D.new()
	var rm := ShaderMaterial.new(); rm.shader = load("res://shaders/rope.gdshader")
	for i in 5:
		part(n, torus(0.085, 0.11), rm, Vector3(-0.0975, 0.02, -0.096 + i * 0.018), Vector3(PI / 2, i * 0.15, 0))
	_items["rope"] = n
	n = Node3D.new()
	Game._pebble(n).position = Vector3(-0.01, 0.06, -0.08)
	_items["stone"] = n
	n = Node3D.new()
	for s in [-0.09, 0.09]:
		part(n, box(Vector3(0.022, 0.03, 0.8)), steel, Vector3(s - 0.09, 0.02, -0.25))
	for i in 5:
		part(n, box(Vector3(0.18, 0.015, 0.02)), steel, Vector3(-0.09, 0.02, 0.05 - i * 0.15))
	_items["ladder"] = n
	n = Node3D.new()
	part(n, cyl(0.045, 0.045, 0.1), mat(Color(0.35, 0.33, 0.28), 0.5, Color.BLACK, 0.6), Vector3(-0.01, 0.055, -0.07))
	_items["ration"] = n
	n = Node3D.new()
	part(n, cyl(0.045, 0.045, 0.1), mat(Color(0.75, 0.70, 0.62)), Vector3(-0.01, 0.055, -0.07))
	_items["bandage"] = n
	_extras(wood, steel)
	for k in ["pistol", "shotgun"]:
		n = Node3D.new()
		build_gun(n, k)
		n.position = Vector3(-0.02, 0.08, -0.08)
		n.rotation.y = 0.07
		_items[k] = n
	for k in _items:
		_items[k].visible = false
		right.add_child(_items[k])
	_own_layer(self)
	for i in 2:
		var h := Node3D.new()
		h.add_child(hand(Net.my_body, "aperta", i == 0))
		h.top_level = true
		h.visible = false
		if i == 0: h.scale.x = -1
		add_child(h)
		_own_layer(h)
		_hands.append(h)
	_lamp = OmniLight3D.new()
	_lamp.light_cull_mask = 2
	_lamp.omni_range = 2.5
	_lamp.light_color = Color(1.0, 0.86, 0.66)
	_lamp.position = Vector3(-0.30, 0.12, -0.75)
	add_child(_lamp)

## Oggetti trovati e costruiti: pochi pezzi, manico nel pugno.
func _extras(wood: Material, steel: Material) -> void:
	var foam := mat(Color(0.80, 0.70, 0.42), 0.9)
	var red := mat(Color(0.45, 0.10, 0.06), 0.6)
	var rag := mat(Color(0.35, 0.28, 0.20), 0.95)
	var n := Node3D.new()
	part(n, box(Vector3(0.07, 0.09, 0.24)), red, Vector3(-0.02, 0.13, -0.12))
	part(n, cyl(0.028, 0.045, 0.2), steel, Vector3(-0.02, 0.14, -0.33), Vector3(-PI / 2, 0, 0))
	part(n, box(Vector3(0.03, 0.12, 0.045)), steel, Vector3(-0.02, 0.05, -0.08), Vector3(0.25, 0, 0))
	part(n, cyl(0.05, 0.05, 0.2), foam, Vector3(-0.02, 0.215, -0.08), Vector3(PI / 2, 0, 0))
	_items["foam"] = n
	n = Node3D.new()
	part(n, cyl(0.04, 0.05, 0.05), steel, Vector3(0, 0.02, -0.06))
	part(n, cyl(0.035, 0.035, 0.11), mat(Color(1, 0.85, 0.6), 0.5, Color(0.8, 0.55, 0.3)), Vector3(0, 0.10, -0.06))
	_items["lamp"] = n
	n = Node3D.new()
	part(n, cyl(0.012, 0.012, 0.22), steel, Vector3(0, 0.08, -0.06))
	for i in 3:
		var p := part(n, box(Vector3(0.012, 0.09, 0.016)), steel, Vector3(cos(i * 2.1) * 0.035, 0.17, -0.06 + sin(i * 2.1) * 0.035))
		p.rotation = Vector3(sin(i * 2.1) * -0.9, 0, cos(i * 2.1) * 0.9)
	_items["hook"] = n
	n = Node3D.new()
	part(n, cyl(0.012, 0.015, 0.36), wood, Vector3(0, 0.07, -0.06), Vector3(-0.5, 0, 0))
	part(n, box(Vector3(0.018, 0.03, 0.2)), steel, Vector3(0, 0.22, -0.17), Vector3(-0.75, 0, 0))
	_items["pick"] = n
	n = Node3D.new()
	part(n, cyl(0.03, 0.014, 0.5), wood, Vector3(0, 0.14, -0.11), Vector3(-0.5, 0, 0))
	for i in 5: part(n, cyl(0.003, 0.005, 0.12), steel, Vector3(0, 0.24 + i * 0.02, -0.165 - i * 0.011), Vector3(0, 0, PI / 2 + i))
	_items["club"] = n
	n = Node3D.new()
	var b := Node3D.new()
	b.position = Vector3(0, 0.02, -0.045)
	b.rotation.x = -0.5
	n.add_child(b)
	machete(b, mat(Color(0.50, 0.51, 0.53), 0.32, Color.BLACK, 0.7), wood)
	_items["machete"] = n
	n = Node3D.new()
	part(n, cyl(0.016, 0.016, 0.12), rag, Vector3(0, 0.03, -0.05), Vector3(-0.5, 0, 0))
	part(n, box(Vector3(0.008, 0.34, 0.045)), steel, Vector3(0, 0.23, -0.16), Vector3(-0.5, 0, 0))
	_items["blade"] = n
	n = Node3D.new()
	part(n, cyl(0.016, 0.016, 0.13), mat(Color(0.5, 0.25, 0.7), 0.3, Color(0.35, 0.1, 0.55)), Vector3(0, 0.07, -0.06))
	part(n, cyl(0.003, 0.002, 0.06), steel, Vector3(0, 0.16, -0.06))
	_items["serum"] = n
	_sack = Node3D.new()      # la borsa nella sinistra
	part(_sack, box(Vector3(0.2, 0.26, 0.34)), mat(Color(0.24, 0.27, 0.17), 0.95), Vector3(0, -0.17, -0.02))
	part(_sack, box(Vector3(0.21, 0.05, 0.12)), rag, Vector3(0, -0.10, -0.02))
	left.add_child(_sack)

## Le mani stanno su un livello di luce proprio, cosi' la torcia non le brucia.
func _own_layer(n: Node) -> void:
	if n is VisualInstance3D and not n is Light3D:
		n.layers = 2
		if n is GeometryInstance3D: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children(): _own_layer(c)

func _hold(k: String) -> void:
	var d: Array = HOLD.get(k, HOLD[""])
	for f in _fist: _fist[f].visible = f == d[0]
	var h: Node3D = _fist[d[0]]
	h.position = d[1]
	h.basis = UNDER_R if d[0] == "sotto" else Basis(Vector3.RIGHT, 0.25 if k == "pistol" or k == "shotgun" else (-0.5 if k == "piton" else 0.0))

func swap() -> void:
	_swap = 1.0

func strike() -> void:
	_swing = 1.0
	_stick = 0.0
	side = -side

var side := 1.0            ## da che parte va il fendente: si alterna
var _stick := 0.0
## La lama ha preso qualcosa: resta ferma un istante.
func land(stop: float) -> void:
	_stick = stop

func recoil(force := 1.0) -> void:
	_kick = 1.0
	_force = force
	_flash = 1.0

func _process(dt: float) -> void:
	var slash := _shown in ["machete", "blade"]
	if _stick > 0.0: _stick -= dt
	else: _swing = maxf(0.0, _swing - dt * (3.0 if slash else 4.5))
	# fendente: carica da una parte, taglia di traverso, torna
	var s := 1.0 - _swing if slash else 0.0
	var env := smoothstep(0.0, 0.2, s) * (1.0 - smoothstep(0.6, 1.0, s))
	var arc := (1.0 - 2.0 * smoothstep(0.2, 0.5, s)) * env * side
	var jab := sin(_swing * PI) if not slash else 0.0
	_swap = maxf(0.0, _swap - dt * 4.0)
	var climbing := player.mode == Player.M.CLIMB or player.mode == Player.M.LADDER or player.hang()
	_lamp.light_energy = ((player._torch.light_energy / Bal.TORCH_ENERGY * 0.11 if player.torch_on else 0.0) + 0.012 + _flash * 0.5) * (4.0 if player.mode == Player.M.CLIMB else 1.0)
	_lamp.position = Vector3(-0.30, 0.12, -0.75) if player.mode != Player.M.CLIMB else Vector3(-0.5, 0.6, 0.9)
	var it := player.item() if player.count(player.item()) > 0 or player.item() == "piton" else ""   # il martello resta sempre
	if it != _shown and _swap < 0.55:
		_shown = it
		for k in _items:
			_items[k].visible = k == it
		_hold(it)
	var t := Time.get_ticks_msec() * 0.001
	var mv := player.moving * 0.004 if player.mode == Player.M.WALK else 0.0
	var show_r := not climbing or player.gun() != "" or not player.hammer.is_empty() or player._blow_t > 0.0
	var ry := -0.30 if show_r else -0.75
	_flash = maxf(0.0, _flash - dt * 7.0)
	# la sinistra serve solo a reggere la pompa
	var pump := player.gun() == "shotgun" and not climbing
	var ly := -0.33 if pump else (-0.36 if player.sack and not climbing else -0.85)
	_sack.visible = player.sack != null
	right.position = right.position.lerp(Vector3(0.30 + arc * 0.14 + env * 0.02, ry - _swap * 0.25 + sin(t * 8.0) * mv - env * 0.11, -0.55 - jab * 0.14 + env * 0.05), 1.0 - exp(-dt * (40.0 if env > 0.0 else 14.0)))
	_kick = maxf(0.0, _kick - dt * 6.0)
	var rl := 0.0
	var g := player.gun()
	if g != "" and player.reloading > 0.0: rl = sin(PI * clampf(player.reloading / Bal.WEAPONS[g].reload, 0.0, 1.0))
	right.position.z += _kick * _kick * 0.075 * _force
	right.rotation.y = -arc * 0.6
	right.rotation.x = -jab * 0.8 - env * 0.5 + _kick * _kick * 0.38 * _force - rl * 0.5
	right.rotation.z = rl * 0.35 - side * env * 0.35
	if g == "shotgun": _items.shotgun.get_node("pump").position.z = -0.38 + 0.14 * sin(PI * clampf(player._gun_t / 0.55, 0.0, 1.0))
	var lp := Vector3(-0.36, ly + cos(t * 8.0) * mv, -0.55)
	if pump: lp = right.transform * (_items.shotgun.transform * (_items.shotgun.get_node("pump").position as Vector3))      # segue il carrello
	left.position = left.position.lerp(lp, 1.0 - exp(-dt * (35.0 if pump and left.position.distance_to(lp) < 0.2 else 10.0)))
	_climb_hands(player.mode == Player.M.CLIMB)

func _climb_hands(on: bool) -> void:
	var c := player.cam.global_position
	var n := player.wall_n
	var up := (Vector3.UP - n * n.y).normalized()
	var side := (-n).cross(up)
	var ph := int(player._climb_step)
	for i in 2:
		var h := _hands[i]
		h.visible = on and (i == 0 or (player.hammer.is_empty() and player.gun() == ""))   # con un'arma ci si regge con la sinistra
		if not on:
			_phase = -1
			continue
		# chi si regge con una mano sola la sposta a ogni passo; una presa rimasta sotto gli occhi si riprende
		var alone := not player.hammer.is_empty() or player.gun() != ""
		if _phase == -1 or (ph != _phase and (ph % 2 == i or alone)) or _grip[i].distance_to(c) > 1.1 or (_grip[i] - c).dot(up) < -0.42:
			var s := -1.0 if i == 0 else 1.0
			var o := c + side * s * 0.27 + up * randf_range(0.04, 0.26) + player.velocity * 0.25
			var hit := player.ray(o + n * 0.2, o - n * 1.6)
			if not hit.is_empty():
				_grip[i] = hit.position + hit.normal * 0.03
				_gn[i] = hit.normal
			elif _phase == -1:
				_grip[i] = o - n * 0.4
				_gn[i] = n
		# l'avambraccio punta verso la spalla
		var sh := c + side * (-0.24 if i == 0 else 0.24) - up * 0.42 + n * 0.12 - _grip[i]
		var z := (sh - _gn[i] * sh.dot(_gn[i]) * 0.75).normalized()
		var bx := _gn[i].cross(z).normalized()
		var b := Basis(bx, z.cross(bx), z)
		if i == 0:
			b.x = -b.x
		var tr := Transform3D(b, _grip[i])
		h.global_transform = tr if _phase == -1 else Transform3D(tr.basis, h.global_position.lerp(tr.origin, 0.3))
	if on:
		_phase = ph
