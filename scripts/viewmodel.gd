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
var _pouch: Node3D
var _loads := {}      ## cosa lanciabile -> modello nella destra
var _fist := {}
var _open_l: Node3D
var _shut_l: Node3D
var _pole_l: MeshInstance3D      ## lo stesso pugno senza braccio: asce e magli
var _fore_l: MeshInstance3D      ## e il suo avambraccio, dal polso al gomito
const ELBOW := Vector3(-0.62, -1.05, 0.10)
static var _meshes := {}
## Mano che regge da sotto: manico lungo -Z, palmo in su. Destra e sinistra (gia' specchiata).
const UNDER_R := Basis(Vector3(0, -1, 0), Vector3(0, 0, -1), Vector3(1, 0, 0))
const UNDER_L := Basis(Vector3(0, 1, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0))
## Oggetto -> posa della destra e dove passa il manico.
const AIMED := Vector3(0.02, -0.215, -0.50)      ## mano destra con l'arma in linea con lo sguardo
const HOLD := {
	"": ["presa", Vector3(-0.02, 0.03, -0.06)], "pistol": ["presa", Vector3(-0.02, 0.055, -0.08)], "shotgun": ["presa", Vector3(-0.02, 0.055, -0.08)], "crossbow": ["presa", Vector3(-0.02, 0.055, -0.08)],
	"piton": ["presa", Vector3(0, 0.02, -0.04)], "rope": ["presa", Vector3(0, 0.02, -0.06)], "ladder": ["sotto", Vector3(0, 0.02, -0.06)],
	"slimebag": ["larga", Vector3(-0.01, 0.05, -0.07)], "ration": ["larga", Vector3(-0.01, 0.05, -0.07)], "bandage": ["larga", Vector3(-0.01, 0.05, -0.07)],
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
	else: Patina.finish(x)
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
	c.top_radius = r0; c.bottom_radius = r1; c.height = h; c.radial_segments = 24; c.rings = 1
	return c

static func caps(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r; c.height = h; c.radial_segments = 24; c.rings = 9
	return c

## Spigolo arrotondato su due fasce, stessa impronta del componente originale.
static func box(s: Vector3) -> Mesh:
	var b := BoxMesh.new()
	b.size = s
	var r := minf(.012, s[s.min_axis_index()] * .155)
	if r <= .00005: return b
	b.subdivide_width = 2
	b.subdivide_height = 2
	b.subdivide_depth = 2
	var a := b.surface_get_arrays(0)
	var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nor: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var inner := s*.5 - Vector3.ONE*r
	for i in pos.size():
		var q := pos[i]
		var core := q.sign()*inner
		for j in 3:
			if absf(q[j]) < s[j]*.35: q[j] = core[j]
		nor[i] = (q-core).normalized()
		pos[i] = core + r*nor[i]
	a[Mesh.ARRAY_VERTEX] = pos
	a[Mesh.ARRAY_NORMAL] = nor
	a[Mesh.ARRAY_TANGENT] = null
	var rounded := ArrayMesh.new()
	rounded.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	return rounded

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
	# y, dorso, dove comincia il filo, filo
	var prof := [[0.07, 0.020, -0.010, -0.024], [0.27, 0.023, -0.018, -0.042], [0.46, 0.028, -0.036, -0.074], [0.58, 0.026, -0.044, -0.086], [0.655, 0.006, -0.036, -0.066], [0.70, -0.022, -0.030, -0.036]]
	for i in prof.size() - 1:
		var a: Array = prof[i]
		var b: Array = prof[i + 1]
		for s: float in [1.0, -1.0]:
			var w := 0.005 * s
			for q: Array in [[Vector3(w, a[0], a[1]), Vector3(w, a[0], a[2]), Vector3(w, b[0], b[2]), Vector3(w, b[0], b[1])], [Vector3(w, a[0], a[2]), Vector3(0, a[0], a[3]), Vector3(0, b[0], b[3]), Vector3(w, b[0], b[2])]]:
				for j: int in ([0, 1, 2, 0, 2, 3] if s > 0.0 else [0, 2, 1, 0, 3, 2]): st.add_vertex(q[j])
		for j: int in [0, 1, 2, 2, 1, 3]:
			st.add_vertex([Vector3(-0.005, a[0], a[1]), Vector3(0.005, a[0], a[1]), Vector3(-0.005, b[0], b[1]), Vector3(0.005, b[0], b[1])][j])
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
	var edge := mat(Color(0.52, 0.55, 0.54), 0.3, Color.BLACK, 0.8)
	var iron := mat(Color(0.36, 0.36, 0.36), 0.5, Color.BLACK, 0.55)
	var wine := mat(Color(0.33, 0.14, 0.13), 0.95)
	var rag := mat(Color(0.46, 0.38, 0.30), 0.95)
	var dark := mat(Color(0.14, 0.10, 0.09), 0.8)
	var mint := mat(Color(0.12, 0.30, 0.20), 0.4, Color(0.10, 0.42, 0.26))      # materiale esotico: solo le armi di terzo livello
	if kind == "machete":      # tenuto dritto davanti a se'
		var b := Node3D.new()
		b.rotation.x = -0.35
		p.add_child(b)
		machete(b, mat(Color(0.46, 0.47, 0.49), 0.35, Color.BLACK, 0.7), wood)
	elif Bal.kin(kind) in ["axe", "maul", "club", "blade", "staff", "pickaxe"]:      # in piedi nel pugno, come il machete
		var b := Node3D.new()
		b.rotation.x = -0.35
		p.add_child(b)
		match kind:
			"axe":      # una scheggia di lamiera legata a un ramo
				part(b, cyl(0.013, 0.018, 0.82), wood, Vector3(0, 0.18, 0))
				part(b, box(Vector3(0.016, 0.15, 0.17)), rust, Vector3(0, 0.52, -0.08), Vector3(0.22, 0, 0))
				part(b, box(Vector3(0.007, 0.17, 0.05)), st, Vector3(0, 0.535, -0.17), Vector3(0.22, 0, 0))
				for s: float in [-1.0, 1.0]: part(b, box(Vector3(0.042, 0.020, 0.075)), rag, Vector3(0, 0.52 + s * 0.028, -0.005), Vector3(s * 0.5, 0, 0))
			"axe3":      # due lame a mezzaluna e una punta
				part(b, cyl(0.015, 0.018, 0.92), dark, Vector3(0, 0.20, 0))
				part(b, box(Vector3(0.042, 0.12, 0.07)), iron, Vector3(0, 0.55, 0))
				for s: float in [-1.0, 1.0]:
					part(b, box(Vector3(0.022, 0.13, 0.08)), iron, Vector3(0, 0.55, s * 0.07))
					for i in 3: part(b, box(Vector3(0.010, 0.13, 0.055)), edge, Vector3(0, 0.55 + (i - 1) * 0.105, s * (0.150 if i == 1 else 0.125)), Vector3((i - 1) * s * -0.42, 0, 0))
					part(b, box(Vector3(0.046, 0.022, 0.022)), mint, Vector3(0, 0.55, s * 0.045), Vector3(PI / 4, 0, 0))
				part(b, cyl(0.002, 0.016, 0.13), edge, Vector3(0, 0.71, 0))
				part(b, cyl(0.021, 0.021, 0.16), wine, Vector3(0, 0.02, 0))
				part(b, cyl(0.026, 0.020, 0.03), iron, Vector3(0, -0.26, 0))
			"axe2":
				part(b, cyl(0.014, 0.017, 0.86), wood, Vector3(0, 0.20, 0))
				part(b, box(Vector3(0.036, 0.11, 0.10)), rust, Vector3(0, 0.55, -0.03))
				part(b, box(Vector3(0.022, 0.18, 0.09)), st, Vector3(0, 0.55, -0.11))
				part(b, box(Vector3(0.009, 0.27, 0.05)), mat(Color(0.52, 0.55, 0.54), 0.3, Color.BLACK, 0.8), Vector3(0, 0.55, -0.17))
				part(b, box(Vector3(0.024, 0.05, 0.07)), st, Vector3(0, 0.55, 0.06))
				part(b, cyl(0.020, 0.020, 0.12), mat(Color(0.33, 0.14, 0.13), 0.95), Vector3(0, 0.02, 0))
			"maul":      # un sasso legato
				part(b, cyl(0.015, 0.020, 0.80), wood, Vector3(0, 0.16, 0))
				var rock := cyl(0.060, 0.075, 0.20)
				rock.radial_segments = 6
				rock.rings = 1
				part(b, rock, mat(Color(0.30, 0.29, 0.27), 0.95), Vector3(0, 0.57, 0), Vector3(PI / 2, 0, 0.3))
				for s: float in [-1.0, 1.0]: part(b, box(Vector3(0.155, 0.155, 0.022)), rag, Vector3(0, 0.57, s * 0.035), Vector3(0, s * 0.25, 0.2))
			"maul3":      # testa d'acciaio, punte da un lato
				part(b, cyl(0.018, 0.020, 0.90), dark, Vector3(0, 0.18, 0))
				part(b, box(Vector3(0.13, 0.14, 0.24)), iron, Vector3(0, 0.61, 0))
				part(b, box(Vector3(0.155, 0.165, 0.055)), edge, Vector3(0, 0.61, 0.125))
				for x: float in [-1.0, 1.0]:
					for y: float in [-1.0, 1.0]: part(b, cyl(0.002, 0.026, 0.09), edge, Vector3(x * 0.034, 0.61 + y * 0.037, -0.16), Vector3(-PI / 2, 0, 0))
					part(b, box(Vector3(0.012, 0.075, 0.075)), mint, Vector3(x * 0.064, 0.61, 0.02), Vector3(PI / 4, 0, 0))
				part(b, cyl(0.024, 0.024, 0.16), wine, Vector3(0, 0.02, 0))
				part(b, cyl(0.030, 0.022, 0.035), iron, Vector3(0, -0.27, 0))
			"maul2":
				part(b, cyl(0.016, 0.019, 0.84), wood, Vector3(0, 0.18, 0))
				part(b, box(Vector3(0.12, 0.13, 0.25)), mat(Color(0.25, 0.27, 0.26), 0.85), Vector3(0, 0.60, 0))
				for s: float in [-1.0, 1.0]: part(b, box(Vector3(0.135, 0.145, 0.035)), rust, Vector3(0, 0.60, s * 0.095))
				part(b, cyl(0.022, 0.022, 0.12), mat(Color(0.33, 0.14, 0.13), 0.95), Vector3(0, 0.02, 0))
			"pickaxe":      # la testa e' una mezzaluna, una punta e un tagliente
				part(b, cyl(0.014, 0.018, 0.74), wood, Vector3(0, 0.16, 0))
				part(b, box(Vector3(0.045, 0.06, 0.07)), rust, Vector3(0, 0.51, 0))
				for s: float in [-1.0, 1.0]:
					part(b, box(Vector3(0.030, 0.042, 0.15)), st, Vector3(0, 0.505, s * 0.10), Vector3(s * 0.18, 0, 0))
					part(b, box(Vector3(0.022, 0.030, 0.13)), st, Vector3(0, 0.460, s * 0.225), Vector3(s * 0.45, 0, 0))
				part(b, cyl(0.002, 0.014, 0.07), mat(Color(0.52, 0.55, 0.54), 0.3, Color.BLACK, 0.8), Vector3(0, 0.405, -0.31), Vector3(-2.2, 0, 0))
				part(b, box(Vector3(0.055, 0.012, 0.06)), mat(Color(0.52, 0.55, 0.54), 0.3, Color.BLACK, 0.8), Vector3(0, 0.415, 0.30), Vector3(0.6, 0, 0))
			"club2":      # testa di ferro coi denti
				part(b, cyl(0.016, 0.015, 0.54), wood, Vector3(0, 0.16, 0))
				part(b, cyl(0.040, 0.030, 0.17), iron, Vector3(0, 0.42, 0))
				for i in 2: part(b, cyl(0.044, 0.044, 0.018), iron, Vector3(0, 0.36 + i * 0.13, 0))
				for i in 10: part(b, cyl(0.002, 0.012, 0.035), iron, Vector3(sin(i * TAU / 5 + (i / 5) * 0.63) * 0.050, 0.395 + (i / 5) * 0.052, cos(i * TAU / 5 + (i / 5) * 0.63) * 0.050), Vector3(PI / 2, i * TAU / 5 + (i / 5) * 0.63, 0))
				part(b, cyl(0.019, 0.019, 0.11), rag, Vector3(0, 0.0, 0))
			"club3":      # sei alette attorno a un cuore che pulsa
				part(b, cyl(0.014, 0.016, 0.56), dark, Vector3(0, 0.17, 0))
				part(b, cyl(0.026, 0.026, 0.15), mint, Vector3(0, 0.45, 0))
				for i in 6:
					var a := i * TAU / 6
					part(b, box(Vector3(0.010, 0.17, 0.045)), edge, Vector3(sin(a) * 0.044, 0.45, cos(a) * 0.044), Vector3(0, a, 0))
				for i in 2: part(b, cyl(0.036, 0.036, 0.020), iron, Vector3(0, 0.365 + i * 0.17, 0))
				part(b, cyl(0.003, 0.022, 0.06), edge, Vector3(0, 0.575, 0))
				part(b, cyl(0.020, 0.020, 0.13), wine, Vector3(0, 0.0, 0))
				part(b, cyl(0.026, 0.020, 0.03), iron, Vector3(0, -0.10, 0))
			"blade2":      # spada corta: guardia, pomo, punta
				part(b, box(Vector3(0.012, 0.40, 0.052)), edge, Vector3(0, 0.28, 0))
				part(b, box(Vector3(0.016, 0.34, 0.012)), st, Vector3(0, 0.25, 0))
				part(b, cyl(0.001, 0.037, 0.10), edge, Vector3(0, 0.53, 0), Vector3(0, PI / 4, 0), Vector3(1, 1, 1) * Vector3(0.7, 1, 0.7))
				part(b, box(Vector3(0.030, 0.020, 0.14)), rust, Vector3(0, 0.075, 0))
				part(b, cyl(0.015, 0.015, 0.13), wine, Vector3(0, 0.0, 0))
				part(b, cyl(0.022, 0.018, 0.028), rust, Vector3(0, -0.075, 0))
			"blade3":      # anima d'acciaio e denti d'ossidiana sui due fili
				part(b, box(Vector3(0.018, 0.54, 0.040)), iron, Vector3(0, 0.34, 0))
				part(b, box(Vector3(0.022, 0.44, 0.008)), mint, Vector3(0, 0.33, 0))
				var glass := mat(Color(0.05, 0.10, 0.11), 0.12, Color.BLACK, 0.5)
				for i in 14: part(b, box(Vector3(0.009, 0.052, 0.052)), glass, Vector3(0, 0.13 + (i / 2) * 0.072, 0.024 * (1 - 2 * (i % 2))), Vector3(PI / 4, 0, 0))
				part(b, box(Vector3(0.012, 0.055, 0.055)), glass, Vector3(0, 0.61, 0), Vector3(PI / 4, 0, 0))
				part(b, box(Vector3(0.034, 0.022, 0.10)), iron, Vector3(0, 0.075, 0))
				part(b, cyl(0.016, 0.016, 0.14), wine, Vector3(0, 0.0, 0))
				part(b, box(Vector3(0.030, 0.030, 0.030)), mint, Vector3(0, -0.085, 0), Vector3(PI / 4, 0, 0))
			"club":
				part(b, cyl(0.034, 0.015, 0.58), wood, Vector3(0, 0.20, 0))
				for i in 5: part(b, cyl(0.003, 0.005, 0.13), st, Vector3(0, 0.34 + i * 0.03, 0), Vector3(0, i * 1.1, PI / 2))
			"blade":
				part(b, box(Vector3(0.010, 0.40, 0.045)), st, Vector3(0, 0.26, -0.005))
				part(b, cyl(0.014, 0.014, 0.12), wood, Vector3(0, 0.0, 0))
			"staff": Magic.staff(b)
	elif kind == "spear2":      # punta di ferro, arresto a croce
		part(p, cyl(0.014, 0.014, 1.55), wood, Vector3(0, 0.02, -0.28), Vector3(PI / 2, 0, 0))
		part(p, cyl(0.002, 0.036, 0.27), edge, Vector3(0, 0.02, -1.22), Vector3(-PI / 2, 0, 0), Vector3(1, 1, 0.35))
		part(p, cyl(0.021, 0.019, 0.13), rust, Vector3(0, 0.02, -1.03), Vector3(PI / 2, 0, 0))
		part(p, box(Vector3(0.17, 0.018, 0.022)), rust, Vector3(0, 0.02, -1.05))
		part(p, cyl(0.004, 0.018, 0.09), rust, Vector3(0, 0.02, 0.53), Vector3(PI / 2, 0, 0))
		part(p, cyl(0.018, 0.018, 0.16), rag, Vector3(0, 0.02, -0.10), Vector3(PI / 2, 0, 0))
	elif kind == "spear3":      # lama larga con due ali
		part(p, cyl(0.015, 0.015, 1.46), dark, Vector3(0, 0.02, -0.25), Vector3(PI / 2, 0, 0))
		part(p, cyl(0.002, 0.050, 0.34), edge, Vector3(0, 0.02, -1.22), Vector3(-PI / 2, 0, 0), Vector3(1, 1, 0.25))
		part(p, box(Vector3(0.012, 0.026, 0.26)), mint, Vector3(0, 0.02, -1.17))
		for s: float in [-1.0, 1.0]: part(p, cyl(0.002, 0.026, 0.17), edge, Vector3(s * 0.075, 0.02, -1.08), Vector3(-PI / 2, 0, -s * 0.9), Vector3(1, 1, 0.35))
		part(p, cyl(0.024, 0.020, 0.13), st, Vector3(0, 0.02, -0.99), Vector3(PI / 2, 0, 0))
		part(p, cyl(0.020, 0.020, 0.22), wine, Vector3(0, 0.02, -0.10), Vector3(PI / 2, 0, 0))
		part(p, cyl(0.004, 0.022, 0.10), st, Vector3(0, 0.02, 0.51), Vector3(PI / 2, 0, 0))
	elif kind == "spear":      # puntata in avanti, impugnata a meta'
		part(p, cyl(0.013, 0.013, 1.75), wood, Vector3(0, 0.02, -0.22), Vector3(PI / 2, 0, 0))
		part(p, cyl(0.004, 0.030, 0.24), st, Vector3(0, 0.02, -1.21), Vector3(-PI / 2, 0, 0), Vector3(1, 1, 0.4))
		part(p, cyl(0.019, 0.019, 0.09), mat(Color(0.33, 0.14, 0.13), 0.95), Vector3(0, 0.02, -1.05), Vector3(PI / 2, 0, 0))
	elif kind == "bow":        # impugnatura all'origine, archi in verticale, corda verso chi tira
		part(p, box(Vector3(0.030, 0.15, 0.036)), mat(Color(0.33, 0.14, 0.13), 0.95), Vector3.ZERO)
		for s: float in [-1.0, 1.0]:
			part(p, box(Vector3(0.024, 0.27, 0.022)), wood, Vector3(0, s * 0.19, 0.028), Vector3(s * 0.22, 0, 0))
			part(p, box(Vector3(0.020, 0.25, 0.018)), wood, Vector3(0, s * 0.42, 0.115), Vector3(s * 0.48, 0, 0))
			part(p, box(Vector3(0.016, 0.07, 0.016)), rust, Vector3(0, s * 0.555, 0.165), Vector3(s * -0.1, 0, 0))
		for i in 2: part(p, cyl(0.0022, 0.0022, 1.0), mat(Color(0.72, 0.68, 0.58), 0.9), Vector3.ZERO).name = "cord%d" % i
		var a := Node3D.new()
		a.name = "nock"
		arrow(a)
		p.add_child(a)
		string(p, 0.0, false)
	elif kind == "crossbow":
		part(p, box(Vector3(0.042, 0.052, 0.62)), wood, Vector3(0, 0.045, -0.16))
		part(p, box(Vector3(0.050, 0.020, 0.30)), rust, Vector3(0, 0.078, -0.24))
		part(p, box(Vector3(0.03, 0.12, 0.046)), wood, Vector3(0, -0.02, 0.02), Vector3(0.25, 0, 0))
		part(p, box(Vector3(0.036, 0.09, 0.12)), wood, Vector3(0, 0.02, 0.19), Vector3(-0.25, 0, 0))
		for s: float in [-1.0, 1.0]:
			part(p, box(Vector3(0.30, 0.026, 0.022)), st, Vector3(s * 0.145, 0.072, -0.40), Vector3(0, s * -0.32, 0))
			part(p, cyl(0.0024, 0.0024, 0.33), mat(Color(0.72, 0.68, 0.58), 0.9), Vector3(s * 0.145, 0.092, -0.265), Vector3(PI / 2, 0, 0) + Vector3(0, s * 1.08, 0))
		var a := Node3D.new()
		a.name = "nock"
		a.position = Vector3(0, 0.098, -0.42)
		a.scale = Vector3.ONE * 0.62
		arrow(a)
		p.add_child(a)
	elif kind == "pistol":      # logora: canna sottile e rugginosa, calcio fasciato
		rag = mat(Color(0.42, 0.38, 0.31), 0.95)
		part(p, box(Vector3(0.030, 0.034, 0.17)), rust, Vector3(0, 0.05, -0.07))
		part(p, cyl(0.010, 0.012, 0.11), rust, Vector3(0, 0.054, -0.20), Vector3(PI / 2, 0, 0))
		part(p, box(Vector3(0.028, 0.12, 0.046)), wood, Vector3(0, -0.02, 0.0), Vector3(0.25, 0, 0))
		for y: float in [-0.045, -0.015]: part(p, box(Vector3(0.034, 0.014, 0.052)), rag, Vector3(0, y, 0.004 - y * 0.25), Vector3(0.45, 0, 0.12))
		part(p, box(Vector3(0.010, 0.022, 0.016)), st, Vector3(0, 0.076, 0.012), Vector3(-0.5, 0, 0))
		part(p, box(Vector3(0.005, 0.010, 0.008)), st, Vector3(0, 0.069, -0.245))
	elif kind == "pistol2":      # d'ordinanza: carrello squadrato
		part(p, box(Vector3(0.034, 0.042, 0.23)), st, Vector3(0, 0.05, -0.10))
		part(p, cyl(0.013, 0.013, 0.06), rust, Vector3(0, 0.052, -0.235), Vector3(PI / 2, 0, 0))
		part(p, box(Vector3(0.03, 0.12, 0.05)), wood, Vector3(0, -0.02, 0.0), Vector3(0.25, 0, 0))
		part(p, box(Vector3(0.006, 0.012, 0.01)), st, Vector3(0, 0.077, -0.2))
		part(p, box(Vector3(0.022, 0.010, 0.012)), st, Vector3(0, 0.076, 0.004))
	elif kind == "pistol3":      # pesante: canna lunga con freno, caricatore sporgente, fregi verdi
		var brass := mat(Color(0.50, 0.33, 0.16), 0.4, Color.BLACK, 0.7)
		var glow := mat(Color(0.19, 0.69, 0.38), 0.4, Color(0.05, 0.22, 0.11))
		part(p, box(Vector3(0.040, 0.050, 0.27)), st, Vector3(0, 0.052, -0.115))
		part(p, box(Vector3(0.046, 0.044, 0.055)), brass, Vector3(0, 0.052, -0.275))
		part(p, box(Vector3(0.026, 0.022, 0.15)), st, Vector3(0, 0.018, -0.13))
		part(p, box(Vector3(0.034, 0.12, 0.052)), wood, Vector3(0, -0.02, 0.0), Vector3(0.25, 0, 0))
		part(p, box(Vector3(0.030, 0.045, 0.044)), st, Vector3(0, -0.095, 0.020), Vector3(0.25, 0, 0))
		for x: float in [-1.0, 1.0]: part(p, box(Vector3(0.002, 0.008, 0.14)), glow, Vector3(x * 0.021, 0.056, -0.12))
		part(p, box(Vector3(0.006, 0.014, 0.012)), brass, Vector3(0, 0.083, -0.27))
		part(p, box(Vector3(0.026, 0.012, 0.012)), st, Vector3(0, 0.082, 0.008))
	elif kind == "shotgun":      # logora: corta, rappezzata col nastro
		rag = mat(Color(0.42, 0.38, 0.31), 0.95)
		part(p, cyl(0.018, 0.019, 0.46), rust, Vector3(0, 0.068, -0.33), Vector3(PI / 2, 0, 0))
		part(p, cyl(0.013, 0.013, 0.32), rust, Vector3(0, 0.035, -0.27), Vector3(PI / 2, 0, 0))
		part(p, box(Vector3(0.040, 0.070, 0.18)), rust, Vector3(0, 0.045, -0.02))
		part(p, box(Vector3(0.048, 0.046, 0.14)), wood, Vector3(0, 0.033, -0.38)).name = "pump"
		part(p, box(Vector3(0.030, 0.10, 0.044)), wood, Vector3(0, -0.02, 0.0), Vector3(0.25, 0, 0))
		part(p, box(Vector3(0.030, 0.055, 0.12)), wood, Vector3(0, 0.012, 0.11), Vector3(-0.3, 0, 0))
		for z: float in [-0.16, 0.11]: part(p, box(Vector3(0.050, 0.076, 0.026)), rag, Vector3(0, 0.045 if z < 0.0 else 0.012, z), Vector3(-0.3 if z > 0.0 else 0.1, 0, 0))
	else:
		var war := kind == "shotgun3"
		part(p, cyl(0.017, 0.017, 0.62), st, Vector3(0, 0.07, -0.42), Vector3(PI / 2, 0, 0))
		part(p, cyl(0.014, 0.014, 0.50), rust, Vector3(0, 0.035, -0.37), Vector3(PI / 2, 0, 0))
		part(p, box(Vector3(0.042, 0.075, 0.22)), st, Vector3(0, 0.045, -0.03))
		part(p, box(Vector3(0.05, 0.05, 0.17)), wood, Vector3(0, 0.033, -0.38)).name = "pump"
		part(p, box(Vector3(0.03, 0.11, 0.046)), wood, Vector3(0, -0.02, 0.0), Vector3(0.25, 0, 0))
		part(p, box(Vector3(0.032, 0.06, 0.13)), wood, Vector3(0, 0.015, 0.12), Vector3(-0.3, 0, 0))
		if war:      # da guerra: camicia forata, cartucce sul fianco, calcio pieno
			var brass := mat(Color(0.50, 0.33, 0.16), 0.4, Color.BLACK, 0.7)
			var red := mat(Color(0.33, 0.15, 0.13), 0.6)
			var glow := mat(Color(0.19, 0.69, 0.38), 0.4, Color(0.05, 0.22, 0.11))
			for i in 4: part(p, box(Vector3(0.050, 0.014, 0.034)), st, Vector3(0, 0.094, -0.26 - i * 0.075))
			part(p, box(Vector3(0.050, 0.050, 0.07)), brass, Vector3(0, 0.068, -0.71))
			part(p, box(Vector3(0.040, 0.085, 0.20)), wood, Vector3(0, -0.006, 0.23), Vector3(-0.22, 0, 0))
			for i in 4:
				part(p, cyl(0.010, 0.010, 0.050), red, Vector3(0.030, 0.050, -0.105 + i * 0.030))
				part(p, cyl(0.011, 0.011, 0.012), brass, Vector3(0.030, 0.022, -0.105 + i * 0.030))
			part(p, box(Vector3(0.002, 0.008, 0.16)), glow, Vector3(-0.023, 0.060, -0.03))

## Una freccia: punta verso -Z, il centro all'origine.
static func arrow(p: Node3D) -> void:
	part(p, cyl(0.0055, 0.0055, 0.66), mat(Color(0.36, 0.24, 0.13), 0.8), Vector3.ZERO, Vector3(PI / 2, 0, 0))
	part(p, cyl(0.001, 0.014, 0.06), mat(Color(0.46, 0.48, 0.47), 0.35, Color.BLACK, 0.7), Vector3(0, 0, -0.35), Vector3(-PI / 2, 0, 0))
	for i in 3: part(p, box(Vector3(0.002, 0.030, 0.10)), mat(Color(0.33, 0.14, 0.13), 0.95), Vector3(0, 0.016, 0.26).rotated(Vector3.BACK, i * TAU / 3), Vector3(0, 0, i * TAU / 3))

const STRING := 0.16          ## dove sta la corda a riposo, dietro l'impugnatura
const STRING_PULL := 0.30     ## quanto arretra ad arco teso
## Mette corda e freccia secondo quanto l'arco e' teso.
static func string(b: Node3D, pull: float, loaded: bool) -> void:
	var nock := Vector3(0, 0, STRING + STRING_PULL * pull)
	for i in 2:
		var tip := Vector3(0, 0.585 * (1.0 if i else -1.0), STRING)
		var y := tip - nock
		var x := Vector3.RIGHT
		b.get_node("cord%d" % i).transform = Transform3D(Basis(x, y, x.cross(y.normalized())), (tip + nock) * 0.5)
	var a: Node3D = b.get_node("nock")
	a.visible = loaded
	a.position = nock + Vector3(0.014, 0.0, -0.31)

## Una mano di assets/corpi/mani.glb (strumenti/crea_mani.py), col colore del giocatore. La sinistra e' la destra
## specchiata, salvo dove il personaggio ne ha una sua (nome m<corpo>s_<posa>).
static func hand(look: int, pose: String, is_left := false) -> MeshInstance3D:
	if _meshes.is_empty():
		var root: Node = load("res://assets/corpi/mani.glb").instantiate()
		for c in root.get_children():
			if c is MeshInstance3D: _meshes[str(c.name)] = Patina.bind_pose(c.mesh)
		root.free()
	look = Body.fix(look)
	var own := "m%ds_%s" % [look, pose]
	var i := MeshInstance3D.new()
	i.mesh = _meshes[own if is_left and _meshes.has(own) else "m%d_%s" % [look, pose]]
	for k in i.mesh.get_surface_count():
		var mt := mat(Color.WHITE, 0.62)
		mt.vertex_color_use_as_albedo = true
		var src := i.mesh.surface_get_material(k)
		if src and src.resource_name == "Tinta":
			mt.albedo_color = Net.my_color.darkened(0.2)
			Patina.surface(mt,Patina.LINEN)
		else: Patina.surface(mt,Patina.HIDE if look==3 else Patina.SKIN)
		i.set_surface_override_material(k, mt)
	return i

## Separa il pugno "presa" dall'avambraccio, che cosi' puo' seguire il gomito: asce e magli girano ovunque, il braccio no.
## L'avambraccio resta col polso nell'origine, lungo +Z. WRIST e FOREARM sono quelli di strumenti/crea_mani.py.
const WRIST := Vector3(0.0147, -0.01, 0.07)
const FOREARM := Vector3(0.08, -0.115, 0.30)
static func _cut_hand(h: MeshInstance3D, arm: bool) -> void:
	var o := ArrayMesh.new()
	var mats := []
	var q := Basis(Quaternion(FOREARM.normalized(), Vector3.BACK))
	for k in h.mesh.get_surface_count():
		var a := h.mesh.surface_get_arrays(k)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ids: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		var keep := PackedInt32Array()
		for i in range(0, ids.size(), 3):
			var c := (v[ids[i]] + v[ids[i + 1]] + v[ids[i + 2]]) / 3.0
			if ((c - WRIST).dot(FOREARM) > 0.0 and c.z > 0.066) == arm: keep.append_array([ids[i], ids[i + 1], ids[i + 2]])
		if keep.is_empty(): continue
		a[Mesh.ARRAY_INDEX] = keep
		if arm:
			var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			for i in v.size():
				v[i] = q * (v[i] - WRIST)
				nn[i] = q * nn[i]
			a[Mesh.ARRAY_VERTEX] = v
			a[Mesh.ARRAY_NORMAL] = nn
			a[Mesh.ARRAY_TANGENT] = null
		mats.append(h.get_surface_override_material(k))
		o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	h.mesh = o
	for i in mats.size(): h.set_surface_override_material(i, mats[i])

## Allunga la manica all'indietro: nei fendenti ampi se ne vedrebbe la fine.
static func _stretch_arm(h: MeshInstance3D) -> void:
	var mats := range(h.mesh.get_surface_count()).map(func(i): return h.get_surface_override_material(i))
	h.mesh = _longer(h.mesh)
	for i in mats.size(): h.set_surface_override_material(i, mats[i])

static func _longer(m: Mesh) -> ArrayMesh:
	var o := ArrayMesh.new()
	var z0 := m.get_aabb().end.z * 0.6
	for k in m.get_surface_count():
		var a := m.surface_get_arrays(k)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for i in v.size():
			if v[i].z > z0: v[i].z = z0 + (v[i].z - z0) * 5.0
		a[Mesh.ARRAY_VERTEX] = v
		o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return o

func _ready() -> void:
	scale = Vector3.ONE * 0.42   # piccolo e vicino: non entra mai nella roccia
	add_child(right); add_child(left)
	right.position = Vector3(0.30, -0.30, -0.55)
	left.position = Vector3(-0.36, -0.32, -0.55)
	for k in ["presa", "larga", "sotto"]:
		_fist[k] = hand(Net.my_body, k)
		if k == "presa":
			_stretch_arm(_fist[k])
		right.add_child(_fist[k])
	var gl := hand(Net.my_body, "sotto", true)
	gl.basis = UNDER_L * Basis.from_scale(Vector3(-1, 1, 1))
	left.add_child(gl)
	_open_l = gl
	_shut_l = Node3D.new()      # la sinistra chiusa a pugno: a mani nude e su ogni manico (_clench)
	var fl := hand(Net.my_body, "presa", true)
	_stretch_arm(fl)      # nel pugno va lontano: se ne vedeva la fine
	_shut_l.add_child(fl)
	_pole_l = hand(Net.my_body, "presa", true)
	_cut_hand(_pole_l, false)
	_shut_l.add_child(_pole_l)
	_fore_l = hand(Net.my_body, "presa", true)
	_cut_hand(_fore_l, true)
	left.add_child(_fore_l)
	_clench(Vector3.UP, LOOSE)
	left.add_child(_shut_l)
	_hold("")
	_trail = MeshInstance3D.new()
	_trail.mesh = ImmediateMesh.new()
	var tm := StandardMaterial3D.new()
	tm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.cull_mode = BaseMaterial3D.CULL_DISABLED
	tm.vertex_color_use_as_albedo = true
	_trail.material_override = tm
	add_child(_trail)
	var wood := mat(Color(0.33, 0.2, 0.1))
	var steel := mat(Color(0.4, 0.4, 0.43), 0.4, Color.BLACK, 0.8)
	var n := Node3D.new()  # martello + picchetto
	part(n, cyl(0.013, 0.016, 0.34), wood, Vector3(0, 0.06, -0.06), Vector3(-0.5, 0, 0))
	part(n, box(Vector3(0.05, 0.055, 0.13)), steel, Vector3(0, 0.21, -0.14), Vector3(-0.5, 0, 0))
	_items["piton"] = n
	n = Node3D.new()  # cio' che si sta per lanciare, preso dalla borsa porta melma (che sta nella sinistra)
	for k: String in Sling.UNITS:
		var it := ItemModel.make(k)
		it.position = Vector3(-0.01, 0.03, -0.08)
		n.add_child(it)
		_loads[k] = it
	_items[Sling.K] = n
	n = Node3D.new()
	var rm := ShaderMaterial.new(); rm.shader = load("res://shaders/rope.gdshader")
	for i in 5:
		part(n, torus(0.085, 0.11), rm, Vector3(-0.0975, 0.02, -0.096 + i * 0.018), Vector3(PI / 2, i * 0.15, 0))
	_items["rope"] = n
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
	_foods(wood, steel)
	n = Node3D.new()
	var st := Node3D.new()
	st.position = Vector3(0, 0.02, -0.05)
	st.rotation.x = -0.32
	n.add_child(st)
	Magic.staff(st)
	_items["staff"] = n
	for k in Bal.RUNES:
		n = Node3D.new()
		Magic.tablet(n, k, Vector3(-0.01, 0.10, -0.08), Vector3(-0.25, 0.15, 0))
		_items[k] = n
	for k in Bal.POTIONS.keys() + ["acid", "odd_brew"]:      # ampolla di vetro col suo colore
		n = Node3D.new()
		var c: Color = Bal.THINGS[k].col
		part(n, cyl(0.022, 0.05, 0.09), mat(c * 0.5, 0.25, c * 0.25), Vector3(0, 0.08, -0.07))
		part(n, cyl(0.014, 0.014, 0.05), mat(Color(0.30, 0.34, 0.33), 0.3), Vector3(0, 0.145, -0.07))
		part(n, cyl(0.018, 0.016, 0.025), wood, Vector3(0, 0.18, -0.07))
		_items[k] = n
	n = Node3D.new()
	part(n, box(Vector3(0.12, 0.10, 0.09)), mat(Color(0.42, 0.38, 0.33), 0.95), Vector3(0, 0.12, -0.08), Vector3(0.4, 0.5, 0.2))
	part(n, box(Vector3(0.07, 0.05, 0.10)), mat(Color(0.62, 0.40, 0.18), 0.6), Vector3(0.02, 0.15, -0.08), Vector3(0.1, 0.9, 0.5))
	_items["odd_relic"] = n
	for k in Bal.SONGS:
		n = Node3D.new()
		Magic.lute(n)
		_items[k] = n
	for k in ["pistol", "pistol2", "pistol3", "shotgun", "shotgun2", "shotgun3", "bow", "crossbow", "axe", "maul", "spear", "pickaxe", "club2", "club3", "blade2", "blade3", "axe2", "axe3", "maul2", "maul3", "spear2", "spear3"]:
		n = Node3D.new()
		build_gun(n, k)
		n.position = Vector3(0, 0.02, -0.05) if Bal.MELEE.has(k) else Vector3(-0.02, 0.08, -0.08)
		n.rotation.y = 0.07 if Bal.WEAPONS.has(k) else 0.0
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
	_rub = hand(Net.my_body, "aperta")      # quella che striscia sulla parete: avambraccio lungo, mano di misura giusta
	_rub.mesh = _longer(_rub.mesh)
	_rub.top_level = true
	_rub.visible = false
	add_child(_rub)
	_own_layer(_rub)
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
	part(n, cyl(0.016, 0.016, 0.13), mat(Color(0.12, 0.42, 0.40), 0.3, Color(0.05, 0.30, 0.28)), Vector3(0, 0.07, -0.06))
	part(n, cyl(0.003, 0.002, 0.06), steel, Vector3(0, 0.16, -0.06))
	_items["serum"] = n
	_sack = Node3D.new()      # la borsa nella sinistra
	part(_sack, box(Vector3(0.2, 0.26, 0.34)), mat(Color(0.24, 0.27, 0.17), 0.95), Vector3(0, -0.17, -0.02))
	part(_sack, box(Vector3(0.21, 0.05, 0.12)), rag, Vector3(0, -0.10, -0.02))
	part(_sack, box(Vector3(0.15, 0.035, 0.03)), rag, Vector3(0, -0.01, -0.02))      # il manico
	for s: float in [-1.0, 1.0]: part(_sack, box(Vector3(0.025, 0.06, 0.03)), rag, Vector3(s * 0.075, -0.03, -0.02))
	left.add_child(_sack)
	_pouch = Sling.model()
	_pouch.position = Vector3(0.01, -0.13, -0.09)
	left.add_child(_pouch)
	for k: String in ["buckler", "shield"]:
		_shields[k] = plate(k)
		_shields[k].position = Vector3(0.02, 0.04, -0.12)
		left.add_child(_shields[k])

var _shields := {}
var _gd := 0.0             ## guardia alzata, da 0 a 1
var _jolt := 0.0
## Un colpo fermato dalla guardia.
func jolt() -> void:
	_jolt = 1.0

## Scudo a facce nette, la fronte verso -z. Lo usano le mani e i corpi degli altri.
static func plate(k: String) -> Node3D:
	var n := Node3D.new()
	var iron := mat(Color(0.30, 0.31, 0.30), 0.5, Color.BLACK, 0.5)
	if k == "buckler":
		for i in 4: part(n, box(Vector3(0.115, 0.46 - absf(i - 1.5) * 0.07, 0.028)), mat([Hud.OCHRE.darkened(0.45), Hud.OCHRE.darkened(0.3)][i % 2], 0.9), Vector3((i - 1.5) * 0.12, 0, 0), Vector3(0, 0, (i % 3 - 1) * 0.03))
		for y: float in [-0.12, 0.12]: part(n, box(Vector3(0.46, 0.045, 0.02)), iron, Vector3(0, y, -0.022))
	else:
		var tin := mat(Hud.MOSS.darkened(0.35), 0.55, Color.BLACK, 0.4)
		part(n, box(Vector3(0.30, 0.68, 0.022)), tin, Vector3.ZERO)
		for s: float in [-1.0, 1.0]: part(n, box(Vector3(0.14, 0.64, 0.022)), tin, Vector3(s * 0.205, 0, 0.03), Vector3(0, -s * 0.45, 0))
		part(n, box(Vector3(0.34, 0.05, 0.03)), iron, Vector3(0, 0.22, -0.012))
		part(n, box(Vector3(0.34, 0.05, 0.03)), iron, Vector3(0, -0.22, -0.012))
	part(n, box(Vector3(0.05, 0.03, 0.10)), mat(Color(0.20, 0.13, 0.08), 0.95), Vector3(-0.02, -0.06, 0.05))      # la cinghia in cui passa la mano
	part(n, box(Vector3(0.05, 0.03, 0.10)), mat(Color(0.20, 0.13, 0.08), 0.95), Vector3(-0.02, 0.10, 0.05))
	return n

## Cibi, borraccia e fascina: ciotole, spiedi e pezzi crudi nel palmo.
func _foods(wood: Material, steel: Material) -> void:
	var at := Vector3(-0.01, 0.05, -0.07)
	for k: String in ["dish", "potful", "panful", "moss", "sea_meat"]:      # gli stessi modelli che stanno in terra
		var big := Node3D.new()
		var it := ItemModel.make(k)
		it.position = at + (Vector3(0.05, -0.02, -0.08) if k == "potful" else Vector3(0, -0.01, -0.02))
		it.scale = Vector3.ONE * {"dish": 0.72, "moss": 0.8}.get(k, 0.85)
		if k == "panful": it.rotation.y = -PI / 2
		if k == "panful": it.position += Vector3(0.02, 0.0, -0.20)
		big.add_child(it)
		_items[k] = big
	for k: String in ["meat", "leg", "fungus", "root", "flask", "fire"]:
		var n := Node3D.new()
		var m := mat(Bal.THINGS[k].get("col", Color(0.24, 0.30, 0.26)), 0.8)
		match k:
			"flask":
				part(n, box(Vector3(0.085, 0.12, 0.05)), m, at + Vector3(0, 0.03, 0)); part(n, cyl(0.014, 0.014, 0.03), steel, at + Vector3(0, 0.10, 0))
			"fire":
				for i in 4: part(n, cyl(0.016, 0.018, 0.26), wood, at + Vector3(-0.03 + i * 0.02, 0.01 + (i % 2) * 0.03, 0), Vector3(PI / 2, 0.1 * i, 0))
			"fungus":
				part(n, cyl(0.012, 0.016, 0.05), m, at); part(n, cyl(0.008, 0.045, 0.035), m, at + Vector3(0, 0.04, 0))
			"leg": part(n, cyl(0.008, 0.018, 0.22), m, at, Vector3(1.2, 0.3, 0))
			_: part(n, box(Vector3(0.075, 0.045, 0.06)), m, at, Vector3(0.1, 0.4, 0))
		_items[k] = n

## Le mani stanno su un livello di luce proprio, cosi' la torcia non le brucia.
func _own_layer(n: Node) -> void:
	if n is VisualInstance3D and not n is Light3D:
		n.layers = 2
		if n is GeometryInstance3D: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.get_children(): _own_layer(c)

## Pugno sinistro attorno a un manico che passa per at e va verso axis, dalla parte del pollice. Specchiato: e' una sinistra.
## La presa "sotto", col palmo in su, sembrava una seconda destra (segnalato dal committente): resta solo sotto le canne e la lancia.
const LOOSE := Vector3(0.02, 0.03, -0.06)
func _clench(axis: Vector3, at := Vector3.ZERO, arm := Vector3(-0.10, -0.12, 1.0)) -> void:
	var y := axis.normalized()
	var z := arm - y * arm.dot(y)
	if z.length() < 0.05: return
	z = z.normalized()
	_shut_l.transform = Transform3D(Basis(-y.cross(z), y, z), at)

func _hold(k: String) -> void:
	var d: Array = HOLD.ration if Bal.FOOD.has(k) or Bal.POTIONS.has(k) or k in ["fire", "acid", "odd_brew", "odd_relic", "potful", "panful"] or Bal.RUNES.has(k) else HOLD.get(Bal.kin(k), HOLD[""])
	for f in _fist: _fist[f].visible = f == d[0]
	var h: Node3D = _fist[d[0]]
	h.position = d[1]
	h.basis = UNDER_R if d[0] == "sotto" else Basis(Vector3.RIGHT, 0.25 if Bal.kin(k) in ["pistol", "shotgun", "crossbow"] else (-0.5 if k == "piton" else 0.0))

func swap() -> void:
	_swap = 1.0

## Solo animazione. Il danno e il momento del contatto restano in Player.
var impatto_attivo := true
var _arma_colpo := ""
var _esito := "vuoto"
var _pugno_t := -1.0
var _ritmo := 1.0
var _urto := Vector3.ZERO
var _tempo_urto := 1.

func ricevi_urto(direzione: Vector3, forza: float) -> void:
	if not impatto_attivo or not direzione.is_finite(): return
	_tempo_urto=0.
	_urto=direzione.normalized()*clampf(forza,.25,1.2)

func esito_impatto(tipo: String) -> void:
	if not impatto_attivo or _arma_colpo.is_empty(): return
	_esito = tipo if tipo in ["carne", "roccia", "parata"] else "vuoto"
	# Il segnale arriva nel passo fisico. Allinea la prima posa visibile,
	# anche quando l'ultimo fotogramma disegnato precede il contatto.
	if _cut_t >= 0.0: _cut_t = Bal.BLOW_LAND
	if _pugno_t >= 0.0: _pugno_t = Bal.BLOW_LAND

func strike() -> void:
	_stick = 0.0
	var mk := player.item()
	var tipo := Bal.kin(mk)
	_arma_colpo = tipo if impatto_attivo and tipo in ["machete", "axe", "fist"] else ""
	# Il colpo rapido puo' equipaggiare l'arma nello stesso passo fisico.
	# Non nascondere la carica dietro l'animazione di cambio oggetto.
	if not _arma_colpo.is_empty() and _shown != mk: _swap = 0.0
	_ritmo = Bal.BLOW_LAND / float(Bal.MELEE.get(mk, {}).get("land", Bal.BLOW_LAND))
	_esito = "vuoto"
	_pugno_t = 0.0 if _arma_colpo == "fist" else -1.0
	if not tipo in SLASHERS:
		if _pugno_t >= 0.0: _cut_t = -1.0
		_swing = 1.0
		_combo = 1 - mini(_combo, 1)      # a mani nude: destro, sinistro
		return
	_from = _now if _cut_t >= 0.0 else REST
	_combo = (_combo + 1) % CUTS.size() if Time.get_ticks_msec() - _last < 1300 else 0
	_last = Time.get_ticks_msec()
	_cut_t = 0.0
	side = [1.0, -1.0, 0.0][_combo]

## Fendenti in sequenza: da destra, di rovescio, dall'alto. Ogni posa e' [secondi, mano, giro, alzo, rollio, polso]:
## la mano gira attorno alla spalla e il polso butta avanti la lama. La lama arriva a Bal.BLOW_LAND (terza posa).
const SLASHERS := ["machete", "blade", "club", "axe", "maul", "pickaxe"]
const REST := [0.0, Vector3(0.30, -0.30, -0.55), 0.45, 0.0, 0.0, 0.0]      # un po' girata: si vede il piatto della lama
const CUTS := [
	[[0.075, Vector3(0.46, -0.04, -0.50), -0.25, 0.35, -0.9, -0.25], [Bal.BLOW_LAND, Vector3(0.14, -0.24, -0.66), 0.30, 0.25, -0.85, 0.40], [0.21, Vector3(-0.30, -0.36, -0.58), 0.95, 0.15, -1.6, 1.3], [0.29, Vector3(-0.38, -0.40, -0.50), 1.05, 0.12, -1.6, 1.5]],
	[[0.075, Vector3(-0.22, -0.08, -0.50), 0.9, 0.30, 1.0, -0.15], [Bal.BLOW_LAND, Vector3(0.08, -0.24, -0.66), 0.35, 0.25, 0.75, 0.40], [0.21, Vector3(0.42, -0.34, -0.62), -0.35, 0.15, 1.45, 1.9], [0.29, Vector3(0.46, -0.40, -0.58), -0.5, 0.12, 1.45, 2.05]],
	[[0.085, Vector3(0.26, 0.08, -0.44), 0.10, 0.65, -0.2, -0.75], [Bal.BLOW_LAND, Vector3(0.14, -0.10, -0.70), 0.18, 0.15, -0.12, 0.75], [0.21, Vector3(0.04, -0.38, -0.66), 0.35, 0.05, 0.1, 1.2], [0.30, Vector3(0.02, -0.46, -0.62), 0.35, 0.05, 0.1, 1.35]],
]
const CUT_END := 0.52
var _cut_t := -1.0         ## secondi dall'inizio del fendente, -1 = fermo
var _combo := 0
var _last := -99999
var _from: Array = REST
var _now: Array = REST
var _trail: MeshInstance3D

static func _mix(a: Array, b: Array, k: float) -> Array:
	var o := [0.0]
	for i in range(1, 6): o.append(lerp(a[i], b[i], k))
	return o

## La posa del fendente n all'istante t, partendo da from e tornando a riposo.
static func cut_pose(n: int, t: float, from: Array) -> Array:
	var K: Array = CUTS[n]
	if t < K[0][0]: return _mix(from, K[0], ease(t / K[0][0], 0.5))      # carica
	if t < K[1][0]: return _mix(K[0], K[1], pow((t - K[0][0]) / (K[1][0] - K[0][0]), 1.35))      # parte e accelera
	if t < K[2][0]: return _mix(K[1], K[2], (t - K[1][0]) / (K[2][0] - K[1][0]))
	if t < K[3][0]: return _mix(K[2], K[3], ease((t - K[2][0]) / (K[3][0] - K[2][0]), 0.5))      # si spegne
	return _mix(K[3], REST, smoothstep(K[3][0], CUT_END, t))

## Tempo dell'animazione normalizzato. Il punto d'impatto e' comune
## a tutti gli esiti e la scia campiona esattamente lo stesso arco.
static func posa_impatto(arma: String, n: int, t: float, da: Array, tipo: String) -> Array:
	var k: Array = CUTS[n]
	var pesante := Bal.kin(arma) == "axe"
	var verso := 1.0 if n == 0 else (-1.0 if n == 1 else 0.0)
	var carica: Array = k[0].duplicate()
	var contatto: Array = k[1]
	var fine_carica := Bal.BLOW_LAND * (0.53 if pesante else 0.45)
	if t < Bal.BLOW_LAND:
		carica[1] += Vector3(0.055 * verso, 0.08, 0.09) if pesante else Vector3(0.032 * verso, 0.02, 0.045)
		carica[5] -= 0.16 if pesante else 0.08
		if t < fine_carica:
			return _mix(da, carica, smoothstep(0.0, fine_carica, t))
		var u := inverse_lerp(fine_carica, Bal.BLOW_LAND, t)
		var slancio := _mix(carica, contatto, pow(u, 1.70 if pesante else 1.42))
		slancio[1] += Vector3(0.0, 0.024, -0.054) * sin(PI * u)
		return slancio
	var dopo := t - Bal.BLOW_LAND
	var arresto: Array
	var durata: float
	match tipo:
		"roccia", "parata":
			# Il filo rimbalza sulla pietra. Uno scudo lo devia di lato.
			var devia := tipo == "parata"
			arresto = _mix(contatto, carica, 0.17 if devia else 0.34)
			var lato := 1.0 if n == 2 else verso
			arresto[1] += Vector3(0.19 * lato, 0.075, 0.11) if devia else Vector3(0.01 * verso, 0.015, 0.065)
			arresto[4] += (0.54 if devia else 0.11) * lato
			arresto[5] -= 0.24 if devia else 0.18
			durata = 0.10 if devia else 0.065
		"carne":
			# Dopo la breve presa della lama, la si estrae verso il corpo.
			arresto = _mix(contatto, k[2], 0.52 if pesante else 0.64)
			arresto[1] += Vector3(0, -0.045, 0.08)
			durata = 0.135
		_:
			# Senza resistenza il braccio prosegue oltre il bersaglio.
			arresto = k[3].duplicate()
			arresto[1] += Vector3(-0.035 * verso, -0.055, 0.015)
			durata = 0.16
	if dopo < durata:
		return _mix(contatto, arresto, 1.0 - pow(1.0 - dopo / durata, 2.4))
	var rientro := clampf((dopo - durata) / (CUT_END - Bal.BLOW_LAND - durata), 0.0, 1.0)
	var posa := _mix(arresto, REST, smoothstep(0.0, 1.0, rientro))
	posa[1] += Vector3(0.0, -0.054, 0.10 if pesante else 0.067) * sin(PI * rientro)
	return posa

static func estensione_pugno(t: float, tipo: String) -> float:
	var anticipo := Bal.BLOW_LAND * 0.30
	if t < anticipo: return -0.13 * smoothstep(0.0, anticipo, t)
	if t < Bal.BLOW_LAND: return lerpf(-0.13, 1.0, smoothstep(anticipo, Bal.BLOW_LAND, t))
	var dopo := t - Bal.BLOW_LAND
	match tipo:
		"roccia": return 1.0 - smoothstep(0.0, 0.10, dopo)
		"parata": return 1.0 - smoothstep(0.0, 0.14, dopo)
		"carne": return 1.0 - smoothstep(0.0, 0.17, dopo)
		_: return 1.0 + 0.10 * smoothstep(0.0, 0.035, dopo) - 1.10 * smoothstep(0.035, 0.24, dopo)

func _posa_lama(t: float) -> Array:
	if impatto_attivo and _arma_colpo in ["machete", "axe"]:
		return posa_impatto(_arma_colpo, _combo, t, _from, _esito)
	return cut_pose(_combo, t, _from)

static func _hand_tr(k: Array) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, k[2]) * Basis(Vector3.RIGHT, k[3]) * Basis(Vector3.BACK, k[4]), k[1])

## L'arma ruotata nel pugno.
static func _wrist(a: float) -> Transform3D:
	var c := Vector3(0, 0.02, -0.05)
	return Transform3D(Basis(Vector3.RIGHT, -a), c) * Transform3D(Basis.IDENTITY, -c)

## Scia: il ventaglio che la lama ha appena percorso, sempre piu' tenue verso la coda.
func _sweep() -> void:
	var im: ImmediateMesh = _trail.mesh
	im.clear_surfaces()
	var nuovo := impatto_attivo and _arma_colpo in ["machete", "axe"]
	var limite: float = Bal.BLOW_LAND if nuovo and _esito != "vuoto" else CUTS[_combo][3][0]
	var t1 := minf(_cut_t, limite)
	var t0 := maxf(_cut_t - 0.075 * (_ritmo if nuovo else 1.0), CUTS[_combo][0][0])
	if nuovo and _esito != "vuoto" and _cut_t >= Bal.BLOW_LAND: t0 = t1
	_trail.visible = _cut_t >= 0.0 and t1 - t0 > 0.004
	if not _trail.visible: return
	var glow := 0.30 if player.torch_on else 0.07
	var tip := Vector3(0, 0.72, 0) if Bal.kin(_shown) in ["axe", "maul", "pickaxe"] else Vector3(0, 0.66, 0) if _shown in ["machete", "blade3"] else Vector3(0, 0.44, 0)
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 13:
		var k := i / 12.0
		var posa := _posa_lama(lerpf(t0, t1, k))
		var tr := _hand_tr(posa) * _wrist(posa[5]) * Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0, 0.02, -0.045))
		im.surface_set_color(Color(0.80, 0.84, 0.90, glow * k * k))
		im.surface_add_vertex(tr * tip)
		im.surface_set_color(Color(0.80, 0.84, 0.90, 0.0))
		im.surface_add_vertex(tr * (tip * 0.45))
	im.surface_end()

var side := 1.0            ## da che parte va il fendente: 1 verso sinistra, -1 verso destra, 0 dall'alto
var _stick := 0.0
## La lama ha preso qualcosa: resta ferma un istante.
func land(stop: float) -> void:
	_stick = stop

func recoil(force := 1.0, flash := true) -> void:
	_kick = 1.0
	_force = force
	if flash: _flash = 1.0

## Le armi pesanti girano piu' piano: la lama deve arrivare quando arriva il colpo.
func _pace() -> float:
	return Bal.BLOW_LAND / float(Bal.MELEE.get(player.item(), {}).get("land", Bal.BLOW_LAND))

var _orb: MeshInstance3D      ## luce che cresce sulla runa o in cima al bastone mentre si carica
var _orb_l: OmniLight3D
func _charging() -> void:
	var on := player.charge > 0.0 and _items.has(_shown)
	if _orb == null:
		if not on: return
		var s := SphereMesh.new()
		s.radius = 0.03
		s.height = 0.06
		s.radial_segments = 6
		s.rings = 3
		_orb = part(right, s, Magic.glow(Magic.MINT, 2.5), Vector3.ZERO)
		_orb_l = OmniLight3D.new()
		_orb_l.omni_range = 6.0
		_orb.add_child(_orb_l)
	_orb.visible = on
	if not on: return
	var c := Magic.tint(player.rune())
	var m: StandardMaterial3D = _orb.material_override
	m.albedo_color = c * 0.5
	m.emission = c * 2.5
	_orb_l.light_color = c
	_orb_l.light_energy = player.charge * 0.9
	_orb.position = _items[_shown].transform * (Vector3(0, 0.66, -0.27) if _shown == "staff" else Vector3(-0.01, 0.12, -0.13))
	_orb.scale = Vector3.ONE * (0.25 + 0.75 * player.charge) * (1.15 + 0.15 * sin(Time.get_ticks_msec() * 0.02) if player.charge >= 1.0 else 1.0)

func _process(dt: float) -> void:
	_charging()
	# Il contraccolpo sposta le due mani insieme, senza influire su mira o camera.
	if _tempo_urto<.37:
		_tempo_urto+=dt
		var f := smoothstep(0.,.057,_tempo_urto)*(1.-smoothstep(.061,.32,_tempo_urto))-.14*sin(PI*clampf((_tempo_urto-.19)/.18,0.,1.))
		if not impatto_attivo or player.mode!=Player.M.WALK or player.hang() or player.mark_t>0.:
			_tempo_urto=1.
			f=0.
		position=Vector3(.034*_urto.x,-.032*_urto.length(),.037*_urto.z)*f
		rotation=Vector3(-.066*_urto.z,0.,-.092*_urto.x)*f
	if not _arma_colpo.is_empty() and _arma_colpo != Bal.kin(player.item()):
		_arma_colpo = ""
		_pugno_t = -1.0
		_cut_t = -1.0
		_swing = 0.0
		_stick = 0.0
	if _stick > 0.0: _stick -= dt
	else:
		_swing = maxf(0.0, _swing - dt * (3.2 if Bal.kin(player.item()) == "spear" else 4.5))
		if _pugno_t >= 0.0:
			_pugno_t += dt * _ritmo
			if _pugno_t > Bal.BLOW_LAND + 0.24: _pugno_t = -1.0
		if _cut_t >= 0.0: _cut_t += dt * (_ritmo if not _arma_colpo.is_empty() else _pace())
	if _cut_t > CUT_END or not Bal.kin(player.item()) in SLASHERS: _cut_t = -1.0
	var jab := sin(_swing * PI)
	_swap = maxf(0.0, _swap - dt * 4.0)
	var climbing := player.mode == Player.M.CLIMB or player.mode == Player.M.LADDER or (player.hang() and not player.guarding)
	_lamp.light_energy = ((player._torch.light_energy / Bal.TORCH_ENERGY * 0.11 if player.torch_on else 0.0) + 0.012 + _flash * 0.5) * (4.0 if player.mode == Player.M.CLIMB else 1.8 if player.mark_t > 0.0 else 1.0)
	_lamp.position = Vector3(-0.30, 0.12, -0.75) if player.mode != Player.M.CLIMB and player.mark_t <= 0.0 else Vector3(-0.5, 0.6, 0.9) if player.mark_t <= 0.0 else Vector3(0.1, 0.1, -0.2)
	var it := player.item() if player.count(player.item()) > 0 or player.item() == "piton" else ""   # il martello resta sempre
	if it != _shown and _swap < 0.55:
		_shown = it
		for k in _items:
			_items[k].visible = k == it
		_hold(it)
	var t := Time.get_ticks_msec() * 0.001
	var mv := player.moving * 0.004 if player.mode == Player.M.WALK else 0.0
	# Il passo arriva dallo stesso contatore usato per il suono. La mano segue
	# la distanza percorsa, anche quando si accelera o si rallenta.
	var onda_dx:=sin(t*8.)*mv
	var onda_sx:=cos(t*8.)*mv
	if impatto_attivo and player.mode==Player.M.WALK and not player.hang() and Bal.kin(_shown) in ["fist","machete","axe"]:
		var fase:=player._step*PI
		var peso:=player._gait*Bal.HEAD_BOB
		var appoggio:=-.009*cos(2.*fase-.55)
		var alterna:=.012*sin(fase-.27)
		onda_dx=(appoggio+alterna)*peso
		onda_sx=(appoggio-alterna)*peso
	var show_r := player.mark_t <= 0.0 and (not climbing or player.one_hand() or (player.gun() != "" and player.mode != Player.M.CLIMB))
	var ry := -0.30 if show_r else -0.75
	_flash = maxf(0.0, _flash - dt * 7.0)
	# la sinistra serve solo a reggere la pompa
	var pump := Bal.kin(player.gun()) == "shotgun" and not climbing
	var ly := -0.33 if pump else (-0.36 if player.sack and not climbing else -0.85)
	_sack.visible = player.sack != null
	var slung := _shown == Sling.K and not climbing and player.sack == null
	_pouch.visible = slung
	for k in _loads: _loads[k].visible = k == Sling.kind(player.pouch()) and (k != "slime" or Sling.units(player.pouch()) >= 1.0) and player._blow_t < 0.2
	var bare := _shown == "fist" and not climbing
	var pugno := impatto_attivo and bare and _pugno_t >= 0.0 and not player.sack and not player.guarding
	if pugno: jab = estensione_pugno(_pugno_t, _esito)
	var pr := jab if bare and _combo == 0 else 0.0
	var pl := jab if bare and _combo == 1 else 0.0
	if bare: jab = 0.0
	var ads := smoothstep(0.0, 1.0, player.zoom) if player.gun() != "" else 0.0      # si mira: l'arma va davanti all'occhio
	right.position = right.position.lerp(Vector3(0.30 - pr * 0.20, ry - _swap * 0.25 + onda_dx + pr * 0.14, -0.55 - jab * 0.14 - pr * 0.42).lerp(AIMED + Vector3(0, sin(t * 1.7) * 0.004 * (1.0 - player.focus) + onda_dx * 0.5, 0), ads), 1.0 - exp(-dt * 14.0))
	_kick = maxf(0.0, _kick - dt * 6.0)
	var rl := 0.0
	var g := player.gun()
	if g != "" and player.reloading > 0.0: rl = sin(PI * clampf(player.reloading / Bal.WEAPONS[g].reload, 0.0, 1.0))
	right.visible = show_r or right.position.y > -0.62      # con due mani sulla roccia l'arma e' riposta: non deve spuntare
	if Bal.kin(_shown) == "spear" and show_r:      # affondo
		right.position.z -= jab * 0.10
		_items[_shown].position.z = -0.05 - jab * 0.30
		_items[_shown].rotation = Vector3(0.10, 0.16, 0)
	right.position.z += _kick * _kick * 0.075 * _force
	right.rotation.y = REST[2] if Bal.kin(_shown) in SLASHERS else -0.07 * ads
	right.rotation.x = -jab * (0.0 if Bal.kin(_shown) == "spear" else 0.8) + _kick * _kick * 0.38 * _force - rl * 0.5
	right.rotation.z = rl * 0.35
	if _items.has(_shown) and Bal.kin(_shown) in SLASHERS:
		_now = _posa_lama(_cut_t) if _cut_t >= 0.0 else REST
		if _cut_t >= 0.0: right.transform = _hand_tr(_now)
		_items[_shown].transform = _wrist(_now[5])
	_sweep()
	if Bal.kin(g) == "shotgun": _items[g].get_node("pump").position.z = -0.38 + 0.14 * sin(PI * clampf(player._gun_t / 0.55, 0.0, 1.0))
	var lp := Vector3(-0.36, ly + onda_sx, -0.55)
	if _shown in Bal.TWO and Bal.kin(_shown) != "shotgun" and not climbing and not player.sack: lp = _two_hands(dt)
	if bare and not player.sack: lp = Vector3(-0.30 + pl * 0.20, -0.32 - _swap * 0.25 + onda_sx + pl * 0.16, -0.55 - pl * 0.42)
	var two: bool = _shown in Bal.TWO and not climbing and not player.sack
	_open_l.visible = pump or two and Bal.kin(_shown) in ["shotgun", "crossbow", "spear"]
	_shut_l.visible = not _open_l.visible
	var pole := two and not _open_l.visible and not Bal.kin(_shown) in ["bow", Sling.K]
	_pole_l.visible = pole
	_fore_l.visible = pole
	_shut_l.get_child(0).visible = not pole
	if player.sack: _clench(Vector3.RIGHT, Vector3(0, -0.01, -0.02))      # dorso in su, come si porta una borsa
	elif slung: _clench(Vector3(0.10, 1, 0), Vector3(0.01, 0.01, -0.09), Vector3(-0.45, -0.35, 1.0))      # per il collo
	elif two and not _open_l.visible:
		var ax: Vector3 = right.basis * _items[_shown].basis * (Vector3.UP if Bal.kin(_shown) == "bow" else Basis(Vector3.RIGHT, -0.35) * Vector3.UP)
		_clench(ax, Vector3.ZERO, Vector3(-0.45, -0.45, 0.8) if not pole else ELBOW - left.position)
		if pole:
			var wr := _shut_l.transform * WRIST
			var to := ELBOW - left.position - wr
			_fore_l.transform = Transform3D(Basis(Quaternion(Vector3.BACK, to.normalized())) * Basis.from_scale(Vector3(1, 1, clampf(to.length() / 0.36, 1.0, 5.0))), wr)
	else: _clench(Vector3.UP, LOOSE)
	if pump: lp = right.transform * (_items[g].transform * (_items[g].get_node("pump").position as Vector3))      # segue il carrello
	var sh := player.shield() if not climbing else ""
	for k in _shields: _shields[k].visible = k == sh
	_gd = move_toward(_gd, float(player.guarding), dt * 9.0)
	_jolt = maxf(0.0, _jolt - dt * 5.0)
	var e := smoothstep(0.0, 1.0, _gd)
	if sh != "": lp = Vector3(-0.46, -0.50 + onda_sx, -0.62).lerp(Vector3(-0.17, -0.24 if sh == "buckler" else -0.37, -0.58 + _jolt * 0.14), e)
	left.rotation = Vector3(0, 0.55 * (1.0 - e), 0.12 * (1.0 - e)) if sh != "" else Vector3.ZERO
	if sh == "" and _gd > 0.0:      # con la sola arma: la lama di traverso davanti al viso
		right.transform = right.transform.interpolate_with(Transform3D(Basis(Vector3.BACK, 1.15) * Basis(Vector3.RIGHT, 0.25), Vector3(0.24, -0.20, -0.52 + _jolt * 0.12)), e)
	if _cut_t >= 0.0 and _shown in Bal.TWO and not player.sack: left.position = lp      # nel fendente non resta indietro
	left.position = left.position.lerp(lp, 1.0 - exp(-dt * (22.0 if sh != "" or bare else 35.0 if (pump or _shown in Bal.TWO) and left.position.distance_to(lp) < 0.2 else 10.0)))
	if pugno and sh == "" and show_r and _swap < 0.05 and _gd <= 0.0:
		# La mano che non attacca si chiude a protezione del viso.
		# Posa diretta per evitare il ritardo introdotto dal filtro di camminata.
		var estensione := pr + pl
		var devia := 0.0
		if _esito == "parata":
			devia = sin(PI * clampf((_pugno_t - Bal.BLOW_LAND) / 0.14, 0.0, 1.0))
		right.position = Vector3(0.30 - pr * 0.21, ry + pr * 0.18 + pl * 0.10, -0.55 - pr * 0.37 + pl * 0.07)
		left.position = Vector3(-0.30 + pl * 0.21, -0.32 + pl * 0.20 + pr * 0.10, -0.55 - pl * 0.37 + pr * 0.07)
		var main := right if _combo == 0 else left
		var segno := 1.0 if _combo == 0 else -1.0
		main.position.x += segno * devia * 0.15
		main.rotation.z = segno * (-0.44 * estensione + 0.37 * devia)
	_climb_hands(player.mode == Player.M.CLIMB)
	_mark_hand()

var _pl := 0.0
## Dove va la sinistra con un'arma a due mani. Per l'arco sposta anche la destra, che tiene la corda.
func _two_hands(dt: float) -> Vector3:
	var it: Node3D = _items[_shown]
	match Bal.kin(_shown):
		"slimebag":
			right.position += Vector3(0.05, 0.10, 0.24) * smoothstep(0.0, 1.0, player.heave) * (1.0 - exp(-dt * 14.0))      # il braccio si carica
			return Vector3(-0.26, -0.24 - _swap * 0.25, -0.56)
		"bow":
			_pl = lerpf(_pl, player.pull, 1.0 - exp(-dt * (18.0 if player.pull > 0.0 else 45.0)))
			var up := float(player.pull > 0.0)
			var grip := Vector3(-0.22 + 0.05 * _pl, -0.20 + 0.02 * _pl, -0.78)      # l'arco sta fermo davanti, spostato a sinistra
			right.position = Vector3(-0.17 + 0.07 * _pl, -0.21 + 0.01 * _pl, -0.78 + STRING + STRING_PULL * _pl + 0.07) if up > 0.0 else right.position
			right.rotation.y = 0.0
			var b := Basis(Vector3.BACK, 0.42) * Basis(Vector3.UP, -0.10 - 0.06 * _pl)
			it.transform = right.transform.affine_inverse() * Transform3D(b, grip + Vector3(0, -_swap * 0.25, 0))
			string(it, _pl, player.count("arrow") > 0 and player._gun_t <= 0.0)
			return grip + Vector3(0, -0.02, 0.02)
		"crossbow":
			it.get_node("nock").visible = int(player.mags.crossbow) > 0
			return right.transform * (it.transform * Vector3(-0.01, 0.0, -0.26))
		"spear": return right.transform * (it.transform * Vector3(-0.02, 0.0, -0.42))
	return right.transform * (it.transform * (Basis(Vector3.RIGHT, -0.35) * Vector3(-0.01, 0.24, 0.0)))      # piu' in alto sul manico

var _smear := false
var _rub: MeshInstance3D
## La mano aperta striscia sulla parete mentre il segno compare (tasto Y).
func _mark_hand() -> void:
	var h := _rub
	h.visible = player.mark_t > 0.0
	if not h.visible:
		_smear = false
		return
	var t := 1.0 - player.mark_t / Bal.TAG_TIME
	var n: Vector3 = player.mark.n
	var b := Segni.frame(n)
	var at := Segni.stroke(t)
	var q: Vector3 = player.mark.pos + b.x * at.x - b.z * at.y
	var hit := player.ray(q + n * 0.5, q - n * 0.5)
	if not hit.is_empty(): q = hit.position
	q += n * 0.035
	var c := player.cam.global_position
	var sh := c + player.cam.global_basis.x * 0.28 - player.cam.global_basis.y * 0.45 - q
	var z := (sh - n * sh.dot(n) * 0.6).normalized()
	var bx := n.cross(z).normalized()
	var tr := Transform3D(Basis(bx, z.cross(bx), z), q)
	h.global_transform = Transform3D(tr.basis, h.global_position.lerp(q, 0.5)) if _smear else tr
	_smear = true

func _climb_hands(on: bool) -> void:
	var c := player.cam.global_position
	var n := player.wall_n
	var up := (Vector3.UP - n * n.y).normalized()
	var side := (-n).cross(up)
	var ph := int(player._climb_step)
	for i in 2:
		var h := _hands[i]
		h.visible = on and (i == 0 or not player.one_hand())   # con un'arma ci si regge con la sinistra
		if not on:
			_phase = -1
			continue
		# chi si regge con una mano sola la sposta a ogni passo; una presa rimasta sotto gli occhi si riprende
		var alone := player.one_hand()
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
		# sporgenza: prima la destra, poi la sinistra, ben salde sull'orlo
		var on_lip: bool = not player._lip.is_empty() and not (player._lip.hands[i] as Array).is_empty() and float(player._lip.t) > (0.02 if i == 1 or alone else 0.42)
		if on_lip:
			_grip[i] = player._lip.hands[i][0]
			_gn[i] = player._lip.hands[i][1]
		# l'avambraccio punta verso la spalla
		var sh := c + side * (-0.24 if i == 0 else 0.24) - up * 0.42 + n * 0.12 - _grip[i]
		var z := (sh - _gn[i] * sh.dot(_gn[i]) * 0.75).normalized()
		var bx := _gn[i].cross(z).normalized()
		var b := Basis(bx, z.cross(bx), z)
		if i == 0:
			b.x = -b.x
		if on_lip: b.z *= clampf(sh.length() / 0.55, 1.0, 2.2)      # staccati dalla parete le braccia si stendono
		var tr := Transform3D(b, _grip[i])
		h.global_transform = tr if _phase == -1 else Transform3D(tr.basis, h.global_position.lerp(tr.origin, 0.3))
	if on:
		_phase = ph
