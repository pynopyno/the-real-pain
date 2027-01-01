class_name Stanza
extends Node3D
## La stanza del passaggio (vedi passaggio.gd): blocchi di pietra, due lampade e due porte che salgono nel muro.
## Deve venire identica ogni volta: il caso qui ha sempre lo stesso seme.

const DOOR := Vector2(3.2, 2.9)
const P := preload("res://scripts/passaggio.gd")

static var _walls: ArrayMesh      ## le stanze sono tutte uguali: i conci si fanno una volta sola
var gate := {}
var _slab := []      ## porta sopra (+Z) e porta sotto (-Z)
var _col := []
var _open := [false, false]

func build(G: Dictionary) -> void:
	gate = G
	transform = G.xf
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var w := P.W * 0.5
	var l := P.L * 0.5
	var t := P.WALL
	_hull(body, Vector3(P.W + t * 2, 1.6, P.L + t * 2), Vector3(0, -0.8, 0))
	_hull(body, Vector3(P.W + t * 2, t, P.L + t * 2), Vector3(0, P.H + t * 0.5, 0))
	for s: float in [-1.0, 1.0]:
		_hull(body, Vector3(t, P.H, P.L + t * 2), Vector3(s * (w + t * 0.5), P.H * 0.5, 0))
		var jamb := w - DOOR.x * 0.5
		for x: float in [-1.0, 1.0]: _hull(body, Vector3(jamb, P.H, t), Vector3(x * (w - jamb * 0.5), P.H * 0.5, s * (l + t * 0.5)))
		_hull(body, Vector3(DOOR.x, P.H - DOOR.y, t), Vector3(0, (P.H + DOOR.y) * 0.5, s * (l + t * 0.5)))
	_stones()
	for s: float in [1.0, -1.0]: _door(s)
	var iron := ViewModel.mat(Color(0.12, 0.10, 0.09), 0.6, Color.BLACK, 0.6)
	for s: float in [-1.0, 1.0]:
		var at := Vector3(s * (w - 0.22), 2.2, 0)
		ViewModel.part(self, ViewModel.box(Vector3(0.3, 0.05, 0.05)), iron, at + Vector3(s * 0.08, 0.22, 0))
		ViewModel.part(self, ViewModel.cyl(0.09, 0.12, 0.05), iron, at + Vector3(0, -0.15, 0))
		ViewModel.part(self, ViewModel.cyl(0.12, 0.05, 0.08), iron, at + Vector3(0, 0.17, 0))
		ViewModel.part(self, ViewModel.cyl(0.07, 0.07, 0.26), ViewModel.mat(Color(0.50, 0.33, 0.16), 0.8, Color(0.55, 0.30, 0.10)), at)
		_lamp(at - Vector3(s * 0.35, 0, 0), 1.25, 9.0)
		ViewModel.part(self, ViewModel.box(Vector3(0.42, 0.10, 2.6)), ViewModel.mat(Color(0.20, 0.14, 0.09), 0.95), Vector3(s * (w - 0.3), 0.44, -2.6 * s))
		for z: float in [-0.95, 0.95]: ViewModel.part(self, ViewModel.box(Vector3(0.34, 0.40, 0.2)), ViewModel.mat(Color(0.17, 0.17, 0.16), 0.95), Vector3(s * (w - 0.3), 0.2, -2.6 * s + z))
	# un lume fuori, sopra la porta che da' sulla sala: di la' si capisce dove si scende
	var out := -1.0 if G.up else 1.0
	_lamp(Vector3(0, P.MOUTH.y - 0.5, out * (l + t + 1.2)), 1.5, 12.0)
	ViewModel.part(self, ViewModel.box(Vector3(0.22, 0.26, 0.16)), ViewModel.mat(Color(0.50, 0.33, 0.16), 0.8, Color(0.55, 0.30, 0.10)), Vector3(0, DOOR.y + 0.28, out * (l + t + 0.06)))

func _lamp(at: Vector3, e: float, r: float) -> void:
	var o := OmniLight3D.new()
	o.position = at
	o.light_color = Color(1.0, 0.66, 0.36)
	o.light_energy = e
	o.omni_range = r
	o.distance_fade_enabled = true
	o.distance_fade_begin = 50.0
	add_child(o)

static func _hull(body: Node3D, size: Vector3, at: Vector3) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	c.shape = b
	c.position = at
	body.add_child(c)
	return c

## Conci sfalsati su pareti, pavimento e soffitto, fusi in una mesh sola.
func _stones() -> void:
	if _walls == null: _walls = _masonry()
	var m := MeshInstance3D.new()
	m.mesh = _walls
	var mt := StandardMaterial3D.new()
	mt.vertex_color_use_as_albedo = true
	mt.roughness = 0.95
	m.material_override = mt
	add_child(m)
	# dietro i conci, buio: dalle fughe non si deve vedere la caverna
	var w := P.W * 0.5
	var t := P.WALL
	var dark := ViewModel.mat(Color(0.02, 0.02, 0.02), 1.0)
	for s: float in [-1.0, 1.0]:
		ViewModel.part(self, _plain(Vector3(0.1, P.H + 1.0, P.L + t * 2)), dark, Vector3(s * (w + 0.45), P.H * 0.5, 0))
	ViewModel.part(self, _plain(Vector3(P.W + t * 2, 0.1, P.L + t * 2)), dark, Vector3(0, -0.45, 0))
	ViewModel.part(self, _plain(Vector3(P.W + t * 2, 0.1, P.L + t * 2)), dark, Vector3(0, P.H + 0.5, 0))

func _masonry() -> ArrayMesh:
	var g := RandomNumberGenerator.new()
	g.seed = 61
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := P.W * 0.5
	var l := P.L * 0.5
	var t := P.WALL
	for s: float in [-1.0, 1.0]:
		_wall(tool, g, Vector3(s * w, 0, -l), Vector3(0, 0, 1), Vector3(s, 0, 0), P.L, 0.0)
		_wall(tool, g, Vector3(-w, 0, s * l), Vector3(1, 0, 0), Vector3(0, 0, s), P.W, DOOR.x)
		_wall(tool, g, Vector3(-w - t, 0, s * (l + t)), Vector3(1, 0, 0), Vector3(0, 0, -s), P.W + t * 2, DOOR.x)
		for x: float in [-1.0, 1.0]: _block(tool, Vector3(0.30, DOOR.y, t + 0.10), Vector3(x * (DOOR.x * 0.5 + 0.149), DOOR.y * 0.5, s * (l + t * 0.5)), 0.17)
		_block(tool, Vector3(DOOR.x + 0.9, 0.34, t + 0.14), Vector3(0, DOOR.y + 0.17, s * (l + t * 0.5)), 0.20)
	for y: float in [0.0, P.H]:
		var x := -w
		while x < w - 0.01:
			var wide := minf(g.randf_range(0.8, 1.3), w - x)
			if w - x - wide < 0.4: wide = w - x
			var z := -l - t
			while z < l + t - 0.01:
				var long := minf(g.randf_range(1.0, 1.9), l + t - z)
				if l + t - z - long < 0.5: long = l + t - z
				var lift := g.randf_range(-0.02, 0.0) if y == 0.0 else g.randf_range(0.0, 0.07)
				_block(tool, Vector3(wide - 0.015, 0.4, long - 0.015), Vector3(x + wide * 0.5, y + (-0.2 if y == 0.0 else 0.2) + lift, z + long * 0.5), g.randf_range(0.10, 0.15))
				z += long
			x += wide
	tool.index()
	return tool.commit()

static func _plain(s: Vector3) -> Mesh:
	var b := BoxMesh.new()
	b.size = s
	return b

## Una parete a corsi: along = verso lungo cui si stende, out = dove sta la roccia. hole = larghezza della porta al centro.
func _wall(tool: SurfaceTool, g: RandomNumberGenerator, from: Vector3, along: Vector3, out: Vector3, length: float, hole: float) -> void:
	var y := 0.0
	while y < P.H - 0.01:
		var tall := minf(g.randf_range(0.42, 0.62), P.H - y)
		if P.H - y - tall < 0.3: tall = P.H - y
		var x := 0.0
		while x < length - 0.01:
			var wide := minf(g.randf_range(0.6, 1.35), length - x)
			if length - x - wide < 0.35: wide = length - x
			var a := x
			var b := x + wide
			x = b
			if hole > 0.0 and y < DOOR.y:
				var h0 := (length - hole) * 0.5
				var h1 := (length + hole) * 0.5
				if a >= h0 and b <= h1: continue
				if a < h0 and b > h0: b = h0
				if b > h1 and a < h1: a = h1
				if b - a < 0.06: continue
			var size := Vector3(0.42, tall - 0.015, 0.42)
			if along.x != 0.0: size.x = b - a - 0.015
			else: size.z = b - a - 0.015
			_block(tool, size, from + along * (a + b) * 0.5 + out * (0.21 + g.randf_range(0.0, 0.05)) + Vector3.UP * (y + tall * 0.5), g.randf_range(0.11, 0.17))
		y += tall

static func _block(tool: SurfaceTool, size: Vector3, at: Vector3, tone: float) -> void:
	var arr := ViewModel.box(size).surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var i = arr[Mesh.ARRAY_INDEX]
	var idx: PackedInt32Array = i if i is PackedInt32Array and not i.is_empty() else PackedInt32Array(range(v.size()))
	var c := Color(tone * 1.02, tone * 1.04, tone * 0.98)
	for k in idx:
		tool.set_color(c)
		tool.set_normal(n[k])
		tool.add_vertex(v[k] + at)

func _door(s: float) -> void:
	var b := AnimatableBody3D.new()
	b.sync_to_physics = false
	b.collision_layer = 1
	b.collision_mask = 0
	b.position = Vector3(0, 0, s * (P.L * 0.5 + P.WALL * 0.5))
	add_child(b)
	var stone := ViewModel.mat(Color(0.13, 0.13, 0.12), 0.95)
	var iron := ViewModel.mat(Color(0.20, 0.12, 0.08), 0.6, Color.BLACK, 0.6)
	var x := DOOR.x / 3.0
	for i in 3: ViewModel.part(b, ViewModel.box(Vector3(x - 0.012, DOOR.y - 0.02, 0.34)), stone, Vector3((i - 1) * x, DOOR.y * 0.5, 0))
	ViewModel.part(b, _plain(Vector3(DOOR.x, DOOR.y, 0.2)), stone, Vector3(0, DOOR.y * 0.5, 0))      # fra un'asse e l'altra non si vede di la'
	for y: float in [0.5, 1.45, 2.4]: ViewModel.part(b, ViewModel.box(Vector3(DOOR.x - 0.1, 0.16, 0.42)), iron, Vector3(0, y, 0))
	_slab.append(b)
	_col.append(_hull(b, Vector3(DOOR.x, DOOR.y, 0.36), Vector3(0, DOOR.y * 0.5, 0)))

## which: 0 = porta di sopra, 1 = porta di sotto. Chiusa ferma subito; aperta lascia passare subito: non si resta mai sotto.
func swing(which: int, open: bool, now := false) -> void:
	if _open[which] == open: return
	_open[which] = open
	(_col[which] as CollisionShape3D).set_deferred("disabled", open)
	var b: Node3D = _slab[which]
	var y := DOOR.y - 0.12 if open else 0.0
	if now:
		b.position.y = y
		b.visible = not open
		return
	b.visible = true
	Sfx.at("rocks", global_transform * b.position, -4.0, 0.7)
	var tw := create_tween()
	tw.tween_property(b, "position:y", y, 1.6 if open else 0.7).set_ease(Tween.EASE_IN_OUT if open else Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	if open: tw.tween_callback(func(): b.visible = not _open[which])

func is_open(which: int) -> bool: return _open[which]
