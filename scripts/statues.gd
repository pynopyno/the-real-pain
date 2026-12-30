class_name Statues
extends RefCounted
## Statue nelle sale grandi, da due metri fino al soffitto. Il posto lo decide il seed (CaveGen.statues), uguale su ogni PC.
## Modelli: Low Poly Cemetery Statues di EmacEArt, preparati da strumenti/cuoci_statue.gd e fuori dal git.
## Senza modelli si vede un cippo di pietra della stessa misura: il mondo resta lo stesso.

const DIR := "res://assets/statue/"
const PLAIN := ["colonna", "rotta"]      ## una sola versione, senza terra o muschio
## Ingombro in dodici fette dal basso, con altezza 1: [centro x, centro z, raggio].
const SHAPE := {
	"angelo": [Vector3(0.011, 0.0, 0.211), Vector3(0.011, -0.003, 0.2), Vector3(-0.002, -0.006, 0.108), Vector3(-0.012, 0.022, 0.117), Vector3(-0.016, 0.033, 0.14), Vector3(-0.025, 0.018, 0.147), Vector3(-0.031, 0.028, 0.158), Vector3(-0.034, 0.019, 0.171), Vector3(-0.036, 0.009, 0.176), Vector3(-0.037, 0.006, 0.175), Vector3(-0.033, 0.014, 0.163), Vector3(-0.033, 0.051, 0.133)],
	"lapide": [Vector3(0.0, -0.03, 0.287), Vector3(0.0, -0.033, 0.285), Vector3(0.0, -0.033, 0.284), Vector3(0.0, -0.034, 0.284), Vector3(0.0, -0.033, 0.284), Vector3(0.0, -0.032, 0.285), Vector3(-0.002, -0.024, 0.278), Vector3(-0.014, 0.004, 0.26), Vector3(-0.003, 0.006, 0.257), Vector3(0.003, 0.036, 0.267), Vector3(0.012, 0.067, 0.251), Vector3(0.017, 0.105, 0.205)],
	"croce": [Vector3(0.0, 0.005, 0.357), Vector3(-0.001, 0.001, 0.341), Vector3(0.005, 0.007, 0.32), Vector3(0.006, 0.005, 0.298), Vector3(0.009, 0.007, 0.279), Vector3(0.017, 0.008, 0.244), Vector3(0.008, 0.012, 0.253), Vector3(0.014, -0.017, 0.306), Vector3(0.018, -0.036, 0.326), Vector3(0.037, -0.035, 0.252), Vector3(0.046, -0.071, 0.142), Vector3(0.041, -0.042, 0.143)],
	"velata": [Vector3(0.0, 0.0, 0.254), Vector3(0.002, 0.019, 0.143), Vector3(-0.005, 0.003, 0.121), Vector3(-0.002, 0.016, 0.115), Vector3(-0.007, 0.037, 0.126), Vector3(-0.001, 0.047, 0.139), Vector3(-0.009, 0.039, 0.142), Vector3(-0.012, 0.037, 0.144), Vector3(-0.021, 0.039, 0.141), Vector3(-0.017, 0.041, 0.129), Vector3(-0.028, 0.041, 0.096), Vector3(-0.036, 0.033, 0.05)],
	"busto": [Vector3(0.0, 0.002, 0.221), Vector3(0.013, -0.001, 0.204), Vector3(0.004, 0.011, 0.18), Vector3(-0.023, 0.021, 0.167), Vector3(-0.029, 0.027, 0.172), Vector3(-0.033, 0.023, 0.176), Vector3(-0.037, 0.016, 0.179), Vector3(-0.035, -0.005, 0.176), Vector3(-0.042, 0.016, 0.172), Vector3(-0.047, 0.018, 0.138), Vector3(-0.023, 0.03, 0.125), Vector3(0.034, 0.064, 0.078)],
	"santa": [Vector3(0.0, -0.001, 0.178), Vector3(-0.004, 0.002, 0.169), Vector3(-0.005, 0.018, 0.158), Vector3(-0.009, 0.032, 0.151), Vector3(-0.012, 0.041, 0.142), Vector3(-0.021, 0.048, 0.139), Vector3(-0.016, 0.046, 0.139), Vector3(-0.001, 0.048, 0.162), Vector3(-0.004, 0.05, 0.159), Vector3(-0.011, 0.048, 0.149), Vector3(0.0, 0.047, 0.092), Vector3(-0.028, 0.045, 0.058)],
	"incappucciato": [Vector3(-0.028, -0.011, 0.214), Vector3(-0.005, -0.008, 0.203), Vector3(-0.022, -0.014, 0.171), Vector3(-0.029, 0.002, 0.187), Vector3(0.007, 0.043, 0.245), Vector3(0.0, 0.048, 0.244), Vector3(0.003, 0.058, 0.251), Vector3(-0.006, 0.038, 0.247), Vector3(-0.01, 0.047, 0.237), Vector3(-0.022, 0.051, 0.193), Vector3(-0.029, 0.074, 0.149), Vector3(-0.032, 0.099, 0.107)],
	"teschio": [Vector3(0.0, -0.008, 0.285), Vector3(0.002, -0.008, 0.277), Vector3(0.011, -0.03, 0.194), Vector3(0.019, -0.028, 0.2), Vector3(0.022, -0.018, 0.213), Vector3(0.021, -0.017, 0.244), Vector3(0.02, -0.011, 0.253), Vector3(0.021, 0.029, 0.255), Vector3(0.023, 0.056, 0.257), Vector3(0.021, 0.053, 0.244), Vector3(0.023, 0.053, 0.211), Vector3(0.025, -0.032, 0.185)],
	"scheletri": [Vector3(0.021, 0.032, 0.228), Vector3(0.019, 0.024, 0.211), Vector3(0.017, 0.049, 0.15), Vector3(0.021, 0.065, 0.131), Vector3(0.021, 0.051, 0.141), Vector3(0.121, 0.059, 0.211), Vector3(0.122, 0.062, 0.22), Vector3(0.041, 0.038, 0.338), Vector3(-0.057, -0.053, 0.218), Vector3(-0.023, -0.07, 0.247), Vector3(-0.038, -0.001, 0.315), Vector3(-0.034, -0.018, 0.346)],
	"monaci": [Vector3(0.0, 0.0, 0.303), Vector3(0.0, 0.0, 0.262), Vector3(0.0, 0.0, 0.231), Vector3(0.002, 0.0, 0.224), Vector3(0.001, 0.0, 0.224), Vector3(0.001, 0.0, 0.226), Vector3(0.001, 0.002, 0.225), Vector3(-0.003, 0.001, 0.19), Vector3(0.001, -0.001, 0.232), Vector3(0.003, 0.0, 0.223), Vector3(0.001, 0.0, 0.15), Vector3(0.001, -0.001, 0.158)],
	"becchino": [Vector3(0.016, 0.0, 0.647), Vector3(0.048, -0.006, 0.634), Vector3(0.063, -0.042, 0.592), Vector3(0.114, -0.045, 0.591), Vector3(0.112, -0.059, 0.581), Vector3(0.065, 0.076, 0.56), Vector3(-0.117, 0.037, 0.398), Vector3(-0.152, -0.007, 0.411), Vector3(-0.196, -0.056, 0.439), Vector3(-0.241, -0.12, 0.435), Vector3(-0.279, -0.097, 0.401), Vector3(0.018, 0.005, 0.109)],
	"gargolla": [Vector3(0.009, -0.049, 0.357), Vector3(0.007, -0.05, 0.349), Vector3(0.007, -0.05, 0.309), Vector3(0.006, -0.042, 0.286), Vector3(0.005, -0.041, 0.285), Vector3(-0.002, -0.029, 0.316), Vector3(-0.006, -0.017, 0.347), Vector3(-0.003, 0.044, 0.369), Vector3(0.0, 0.129, 0.378), Vector3(-0.003, 0.147, 0.373), Vector3(-0.002, 0.124, 0.349), Vector3(0.005, 0.062, 0.285)],
	"aquila": [Vector3(0.003, 0.042, 0.331), Vector3(0.02, 0.05, 0.285), Vector3(0.02, 0.045, 0.25), Vector3(-0.003, -0.009, 0.156), Vector3(-0.003, -0.222, 0.27), Vector3(0.0, -0.191, 0.256), Vector3(0.0, -0.146, 0.216), Vector3(0.0, -0.046, 0.39), Vector3(0.0, 0.167, 0.904), Vector3(0.0, 0.196, 0.943), Vector3(0.0, 0.183, 0.833), Vector3(0.0, 0.144, 0.733)],
	"corvi": [Vector3(0.0, 0.001, 0.557), Vector3(0.005, -0.001, 0.557), Vector3(0.005, -0.029, 0.502), Vector3(-0.034, -0.009, 0.492), Vector3(-0.034, 0.012, 0.493), Vector3(-0.027, 0.02, 0.462), Vector3(-0.02, 0.049, 0.433), Vector3(-0.055, 0.057, 0.408), Vector3(-0.022, 0.023, 0.374), Vector3(-0.004, -0.17, 0.227), Vector3(-0.001, -0.172, 0.22), Vector3(0.003, -0.171, 0.181)],
	"colonna": [Vector3(0.0, 0.0, 0.215), Vector3(0.0, 0.0, 0.174), Vector3(0.0, 0.0, 0.138), Vector3(0.001, 0.0, 0.071), Vector3(0.001, -0.002, 0.07), Vector3(0.001, -0.003, 0.071), Vector3(0.001, -0.003, 0.072), Vector3(0.001, 0.001, 0.07), Vector3(0.001, 0.002, 0.064), Vector3(0.001, 0.0, 0.056), Vector3(0.001, 0.0, 0.082), Vector3(0.001, 0.0, 0.109)],
	"rotta": [Vector3(0.0, 0.0, 0.291), Vector3(0.001, 0.005, 0.22), Vector3(0.002, 0.003, 0.159), Vector3(0.004, 0.002, 0.123), Vector3(0.004, 0.006, 0.088), Vector3(0.004, 0.006, 0.088), Vector3(0.004, 0.006, 0.088), Vector3(0.004, 0.006, 0.088), Vector3(0.0, 0.0, 0.02), Vector3(0.004, 0.006, 0.087), Vector3(0.004, 0.007, 0.127), Vector3(0.004, 0.007, 0.176)],
}
const BIG := ["angelo", "velata", "santa", "incappucciato", "teschio", "scheletri", "monaci", "busto", "gargolla", "croce"]      ## anche da colossi
const SMALL := ["lapide", "croce", "busto", "gargolla", "corvi", "colonna", "rotta", "angelo", "velata", "becchino", "aquila"]

static var _mesh := {}

## Distanza da una statua, positiva fuori. Approssimata per fette: basta a nemici, sguardi e oggetti lasciati cadere.
static func dist(st: Dictionary, p: Vector3) -> float:
	var h: float = st.h
	var o := p - (st.pos as Vector3)
	if o.length_squared() > (h * 1.3 + 8.0) * (h * 1.3 + 8.0): return 8.0
	var q: Vector3 = (st.inv as Basis) * o
	var sh: Array = SHAPE[st.kind]
	var at := clampi(int(q.y / h * 12.0), 0, 11)
	var best := 1e9
	for i in range(maxi(0, at - 4), mini(12, at + 5)):
		var s: Vector3 = sh[i]
		var dr := Vector2(q.x - s.x * h, q.z - s.y * h).length() - s.z * h
		var dy := absf(q.y - (i + 0.5) * h / 12.0) - h / 24.0
		best = minf(best, Vector2(maxf(dr, 0.0), maxf(dy, 0.0)).length() + minf(maxf(dr, dy), 0.0))
	return best

static func mesh_of(kind: String, look: String) -> Mesh:
	var f := kind if kind in PLAIN else kind + "_" + look
	if not _mesh.has(f):
		var path := DIR + f + ".res"
		_mesh[f] = load(path) if ResourceLoader.exists(path) else _stele(kind)
	return _mesh[f]

## Corpo fisso di una statua: si puo' scalare come la roccia.
static func node(st: Dictionary, mat: Material) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.position = st.pos
	var m := mesh_of(st.kind, st.look)
	var t := Transform3D((st.inv as Basis).inverse().scaled(Vector3.ONE * st.h), Vector3.ZERO)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.transform = t
	mi.material_override = mat
	b.add_child(mi)
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.set_faces(t * (m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	cs.shape = sh
	b.add_child(cs)
	return b

## Lumini ai piedi dei colossi: una luce fioca dal basso, o nel buio nessuno li vedrebbe. Non tengono lontani i nemici.
static func candles(b: Node3D, foot: Vector3, st: Dictionary, sd: int) -> void:
	var g := RandomNumberGenerator.new()
	g.seed = sd
	var side := (st.inv as Basis).inverse().x
	var wax := StandardMaterial3D.new()
	Patina.surface(wax,Patina.BONE)
	wax.albedo_color = Color(0.5, 0.42, 0.3)
	wax.emission_enabled = true
	wax.emission = Color(1.0, 0.55, 0.2)
	wax.emission_energy_multiplier = 0.9
	for i in 6:
		var c := CylinderMesh.new()
		c.top_radius = 0.035
		c.bottom_radius = 0.045
		c.radial_segments = 6
		c.rings = 1
		c.height = g.randf_range(0.10, 0.26)
		var m := MeshInstance3D.new()
		m.mesh = c
		m.material_override = wax
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position = foot + side * g.randf_range(-0.6, 0.6) + Vector3(g.randf_range(-0.15, 0.15), c.height * 0.4, g.randf_range(-0.15, 0.15))
		b.add_child(m)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.6, 0.28)
	l.light_energy = 2.0
	l.omni_range = clampf(st.h * 1.1, 8.0, 22.0)
	l.omni_attenuation = 0.8
	l.position = foot + Vector3.UP * 0.9 + (st.inv as Basis).inverse().z * st.h * 0.12
	l.distance_fade_enabled = true
	l.distance_fade_begin = 55.0
	b.add_child(l)

static func _stele(kind: String) -> Mesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var mid := PackedFloat32Array()
	var sh: Array = SHAPE[kind]
	for i in 12:
		var s: Vector3 = sh[i]
		var y0 := i / 12.0
		var y1 := (i + 1) / 12.0
		for j in 6:
			var a := Vector3(s.x + cos(j * TAU / 6) * s.z, 0, s.y + sin(j * TAU / 6) * s.z)
			var b := Vector3(s.x + cos((j + 1) * TAU / 6) * s.z, 0, s.y + sin((j + 1) * TAU / 6) * s.z)
			var o := Vector3(s.x, 0, s.y)
			for tri: Array in [[a + Vector3.UP * y0, b + Vector3.UP * y0, b + Vector3.UP * y1], [a + Vector3.UP * y0, b + Vector3.UP * y1, a + Vector3.UP * y1], [a + Vector3.UP * y1, b + Vector3.UP * y1, o + Vector3.UP * y1]]:
				var nn: Vector3 = (tri[2] - tri[0]).cross(tri[1] - tri[0]).normalized()
				var ce: Vector3 = (tri[0] + tri[1] + tri[2]) / 3.0
				for q: Vector3 in tri: v.append(q); n.append(nn); c.append(Color(0.3, 0.3, 0.28, 0.25)); mid.append_array([ce.x, ce.y, ce.z])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_COLOR] = c; arr[Mesh.ARRAY_CUSTOM0] = mid
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m
