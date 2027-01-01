class_name ItemModel
extends RefCounted
## Il modello di ogni oggetto quando sta in terra o salta fuori da qualcosa. Tutto da codice, a facce nette.
## Ogni oggetto si disegna una volta sola: _draw riempie un nodo di pezzi, _bake li fonde in una mesh con la base a y = 0 e il centro in mezzo.
## Un oggetto nuovo in Bal va aggiunto qui: la prova `modelli` ferma chi se ne dimentica.

const STEEL := Color(0.42, 0.44, 0.45)
const IRON := Color(0.20, 0.21, 0.22)
const RUST := Color(0.36, 0.19, 0.10)
const WOOD := Color(0.36, 0.22, 0.12)
const BARK := Color(0.22, 0.14, 0.09)
const BONE := Color(0.66, 0.60, 0.48)
const HIDE := Color(0.33, 0.20, 0.12)
const RAG := Color(0.46, 0.38, 0.30)
const WINE := Color(0.33, 0.14, 0.13)
const GOLD := Color(0.70, 0.48, 0.20)
const BLACK := Color(0.06, 0.06, 0.07)
const MOSS := Color(0.24, 0.32, 0.22)
const MINT := Color(0.30, 0.70, 0.46)
const LAY := Vector3(-PI / 2, 0, 0)        ## cio' che e' disegnato in piedi, sdraiato con la faccia in su

static var _mesh := {}      ## oggetto -> ArrayMesh gia' fusa
static var _mats := {}

## Un oggetto appoggiato: base sull'origine.
static func make(k: String) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh(k)
	return n

static func mesh(k: String) -> ArrayMesh:
	if not _mesh.has(k):
		var n := Node3D.new()
		if not _draw(n, k):
			push_warning("Oggetto senza modello: " + k)
			_put(n, _lump(0.09, 0.10, 0.08, 1), RAG)
		_mesh[k] = _bake(n)
		n.free()
	return _mesh[k]

static func known(k: String) -> bool:
	var n := Node3D.new()
	var yes := _draw(n, k)
	n.free()
	return yes

## Quanti esemplari si vedono di una pila.
static func copies(k: String, n: int) -> int:
	if k in ["bullets", "shells", "powder"]: return 1
	return clampi(n, 1, 3 if k != "arrow" else 5)

## Tutto cio' che cade insieme, sparso attorno al punto. Al terreno lo adatta Game._lay_down.
static func pile(items: Dictionary, seed_v: int) -> Node3D:
	var root := Node3D.new()
	var g := RandomNumberGenerator.new()
	g.seed = seed_v
	var all: Array[MeshInstance3D] = []
	for k: String in items:
		for i in copies(k, int(items[k])):
			if all.size() < 14: all.append(make(k))
	all.sort_custom(func(a, b): return _wide(a) > _wide(b))
	var spots: Array[Vector3] = []      # x, z, raggio
	for m in all:
		var r := _wide(m) * 0.95
		var q := Vector2.ZERO
		for t in 60:      # si allarga a spirale finche' non tocca nessuno
			if not spots.any(func(s): return Vector2(s.x, s.y).distance_to(q) < s.z + r): break
			q = Vector2.from_angle(t * 2.4 + g.randf()) * (0.05 + t * 0.014)
		spots.append(Vector3(q.x, q.y, r))
		m.position = Vector3(q.x, 0, q.y)
		m.rotation.y = g.randf() * TAU
		root.add_child(m)
	return root

static func _wide(m: MeshInstance3D) -> float:
	var s := m.mesh.get_aabb().size
	return (s.x + s.z) * 0.25

# ---------------------------------------------------------------- mattoncini

static func _mat(c: Color, metal := 0.0, glow := 0.0) -> StandardMaterial3D:
	var key := [c, metal, glow]
	if not _mats.has(key):
		var m:=ViewModel.mat(c, 0.42 if metal > 0.0 else 0.88, c * glow if glow > 0.0 else Color.BLACK, metal)
		var materials:={STEEL:Patina.IRON,IRON:Patina.IRON,RUST:Patina.IRON,GOLD:Patina.IRON,WOOD:Patina.OAK,BARK:Patina.OAK,HIDE:Patina.HIDE,BONE:Patina.BONE,RAG:Patina.LINEN}
		if glow==0.0 and materials.has(c): Patina.surface(m,materials[c])
		_mats[key]=m
	return _mats[key]

static func _put(p: Node3D, m: Mesh, c: Color, at := Vector3.ZERO, rot := Vector3.ZERO, metal := 0.0, glow := 0.0, sc := Vector3.ONE) -> void:
	ViewModel.part(p, m, _mat(c, metal, glow), at, rot, sc)

static func _box(p: Node3D, s: Vector3, c: Color, at := Vector3.ZERO, rot := Vector3.ZERO, metal := 0.0, glow := 0.0) -> void:
	_put(p, ViewModel.box(s), c, at, rot, metal, glow)

static func _sub(p: Node3D, at := Vector3.ZERO, rot := Vector3.ZERO, sc := 1.0) -> Node3D:
	var n := Node3D.new()
	n.position = at
	n.rotation = rot
	n.scale = Vector3.ONE * sc
	p.add_child(n)
	return n

static func _tris(v: PackedVector3Array) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

## Anelli di punti uniti fra loro, chiusi in cima e in fondo. Gli anelli salgono e girano in senso antiorario visti dall'alto.
static func _skin(rings: Array) -> ArrayMesh:
	var v := PackedVector3Array()
	var n: int = rings[0].size()
	for i in rings.size() - 1:
		for j in n:
			var a: Vector3 = rings[i][j]; var b: Vector3 = rings[i][(j + 1) % n]
			var c: Vector3 = rings[i + 1][(j + 1) % n]; var d: Vector3 = rings[i + 1][j]
			v.append_array([a, c, b, a, d, c])
	for e: Array in [[rings[0], false], [rings[-1], true]]:
		var mid := Vector3.ZERO
		for q: Vector3 in e[0]: mid += q / n
		for j in n:
			var a: Vector3 = e[0][j]; var b: Vector3 = e[0][(j + 1) % n]
			v.append_array([mid, b, a] if e[1] else [mid, a, b])
	return _tris(v)

## Tornito: coppie (raggio, altezza) dal basso in alto.
static func _lathe(prof: Array, sides := 8) -> ArrayMesh:
	sides = maxi(14, sides * 2)
	return _skin(prof.map(func(q): return range(sides).map(func(j): return Vector3(cos(-j * TAU / sides) * q.x, q.y, sin(-j * TAU / sides) * q.x))))

## Sagoma ritagliata: punti sul piano xy, spessa th. `puff` gonfia le due facce al centro (stoffa, carne).
static func _slab(pts: Array, th: float, puff := 0.0) -> ArrayMesh:
	var P := PackedVector2Array(pts)
	if Geometry2D.is_polygon_clockwise(P): P.reverse()
	var v := PackedVector3Array()
	var ix := Geometry2D.triangulate_polygon(P)
	var mid := Vector2.ZERO
	for q in P: mid += q / P.size()
	var h := th * 0.5
	if puff > 0.0:
		for j in P.size():
			var a := P[j]; var b := P[(j + 1) % P.size()]
			v.append_array([Vector3(mid.x, mid.y, h + puff), Vector3(b.x, b.y, h), Vector3(a.x, a.y, h), Vector3(mid.x, mid.y, -h - puff), Vector3(a.x, a.y, -h), Vector3(b.x, b.y, -h)])
	else:
		for t in range(0, ix.size(), 3):
			var a := P[ix[t]]; var b := P[ix[t + 1]]; var c := P[ix[t + 2]]
			if (b - a).cross(c - a) > 0.0:
				var s := b
				b = c
				c = s
			v.append_array([Vector3(a.x, a.y, h), Vector3(b.x, b.y, h), Vector3(c.x, c.y, h), Vector3(a.x, a.y, -h), Vector3(c.x, c.y, -h), Vector3(b.x, b.y, -h)])
	for j in P.size():
		var a := P[j]; var b := P[(j + 1) % P.size()]
		v.append_array([Vector3(a.x, a.y, h), Vector3(b.x, b.y, h), Vector3(b.x, b.y, -h), Vector3(a.x, a.y, h), Vector3(b.x, b.y, -h), Vector3(a.x, a.y, -h)])
	return _tris(v)

## Tubo che segue dei punti e cambia spessore da r0 a r1: corna, denti, radici, cinghie.
static func _horn(path: Array, r0: float, r1: float, sides := 6, flat := 1.0) -> ArrayMesh:
	sides = maxi(10, sides)
	var rings := []
	var u := Vector3.UP
	for i in path.size():
		var d: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		if absf(d.dot(u)) > 0.95: u = Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.BACK
		var x := d.cross(u).normalized()
		u = x.cross(d).normalized()
		var r := lerpf(r0, r1, float(i) / (path.size() - 1))
		var R := []
		for j in sides: R.append(path[i] + (x * cos(j * TAU / sides) + d.cross(x) * sin(j * TAU / sides) * flat) * r)
		rings.append(R)
	return _skin(rings)

## Sasso o grumo irregolare; lo stesso numero da' sempre la stessa forma.
static func _lump(x: float, y: float, z: float, s: int, sides := 7, rough := 0.22) -> ArrayMesh:
	var g := RandomNumberGenerator.new()
	g.seed = s * 7919 + 3
	var rings := []
	for i in 4:
		var f := (i + 0.35) / 3.7
		var R := []
		for j in sides:
			var a := -(j + i * 0.5) * TAU / sides
			var r := sin(f * PI) * (1.0 + g.randf_range(-rough, rough))
			R.append(Vector3(cos(a) * r * x, (0.5 - cos(f * PI) * 0.5) * y * 2.0 - y + g.randf_range(-rough, rough) * y * 0.3, sin(a) * r * z))
		rings.append(R)
	return _skin(rings)

static func _circle(r: float, n: int, sx := 1.0, sy := 1.0) -> Array:
	return range(n).map(func(i): return Vector2(cos(i * TAU / n) * r * sx, sin(i * TAU / n) * r * sy))

## Un cordino o una cinghia ad anello, appoggiata.
static func _loop(p: Node3D, rx: float, rz: float, r: float, c: Color, at := Vector3.ZERO, flat := 1.0) -> void:
	var pts := []
	for i in 13: pts.append(Vector3(cos(i * TAU / 12) * rx, 0, sin(i * TAU / 12) * rz))
	_put(p, _horn(pts, r, r, 5, flat), c, at)

## Fonde i pezzi per materiale, con le normali di faccia.
static func _bake(root: Node3D) -> ArrayMesh:
	var by := {}
	var todo: Array = [[root, Transform3D.IDENTITY]]
	var lo := Vector3.INF
	var hi := -Vector3.INF
	while not todo.is_empty():
		var it: Array = todo.pop_back()
		var xf: Transform3D = it[1]
		for c: Node3D in it[0].get_children():
			if c.visible: todo.append([c, xf * c.transform])
		var m := it[0] as MeshInstance3D
		if m == null or m.mesh == null: continue
		if not by.has(m.material_override): by[m.material_override] = [PackedVector3Array(), PackedVector3Array(), PackedVector2Array()]
		var B: Array = by[m.material_override]
		var flip := xf.basis.determinant() < 0.0
		var nt := xf.basis.inverse().transposed()
		for s in m.mesh.get_surface_count():
			var a: Array = m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
			for t in range(0, ix.size(), 3):
				var q := [ix[t], ix[t + 2], ix[t + 1]] if flip else [ix[t], ix[t + 1], ix[t + 2]]
				var w := [xf * v[q[0]], xf * v[q[1]], xf * v[q[2]]]
				var n: Vector3 = (w[2] - w[0]).cross(w[1] - w[0])
				if n.length_squared() < 1e-14: continue
				n = n.normalized()
				for i in 3:
					var normal := n
					if a[Mesh.ARRAY_NORMAL] != null:
						var sn: Vector3 = (nt * a[Mesh.ARRAY_NORMAL][q[i]]).normalized()
						if sn.dot(n) > .10: normal = sn
					B[0].append(w[i]); B[1].append(normal); B[2].append(uv[q[i]] if not uv.is_empty() else Vector2.ZERO)
					lo = lo.min(w[i]); hi = hi.max(w[i])
	var off := -Vector3((lo.x + hi.x) * 0.5, lo.y, (lo.z + hi.z) * 0.5)
	var out := ArrayMesh.new()
	for mt in by:
		var B: Array = by[mt]
		var v: PackedVector3Array = B[0]
		for i in v.size(): v[i] += off
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = B[1]
		a[Mesh.ARRAY_TEX_UV] = B[2]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(out.get_surface_count() - 1, mt)
	return out

# ---------------------------------------------------------------- pezzi che tornano

static func _coil(p: Node3D, r: float, turns: int, at := Vector3.ZERO) -> void:
	if not _mats.has("rope"):
		_mats["rope"] = ShaderMaterial.new()
		_mats["rope"].shader = load("res://shaders/rope.gdshader")
	for i in turns: ViewModel.part(p, ViewModel.torus(r * 0.80, r), _mats["rope"], at + Vector3(sin(i * 2.0) * 0.008, r * 0.1 + i * r * 0.17, cos(i * 2.0) * 0.008))

static func _boot(p: Node3D, at: Vector3, yaw: float, c: Color) -> void:
	var n := _sub(p, at, Vector3(0, yaw, 0))
	var side := [Vector2(-0.06, 0.02), Vector2(0.17, 0.02), Vector2(0.175, 0.055), Vector2(0.10, 0.09), Vector2(0.045, 0.12), Vector2(0.045, 0.24), Vector2(-0.06, 0.25)]
	_put(n, _slab(side, 0.085, 0.008), c)
	_box(n, Vector3(0.25, 0.022, 0.095), BLACK, Vector3(0.056, 0.011, 0))
	_box(n, Vector3(0.115, 0.03, 0.098), c.lightened(0.18), Vector3(-0.006, 0.235, 0))
	for i in 3: _box(n, Vector3(0.012, 0.008, 0.06), RAG, Vector3(0.052 + i * 0.022 * float(i < 1), 0.19 - i * 0.032, 0))

static func _hand(p: Node3D, c: Color, cuff: Color) -> void:
	var o := [Vector2(-0.045, -0.09), Vector2(0.045, -0.09), Vector2(0.052, -0.01), Vector2(0.095, 0.025), Vector2(0.088, 0.055), Vector2(0.05, 0.045), Vector2(0.050, 0.115), Vector2(0.030, 0.118), Vector2(0.026, 0.055),
		Vector2(0.022, 0.135), Vector2(0.002, 0.137), Vector2(-0.001, 0.055), Vector2(-0.006, 0.128), Vector2(-0.026, 0.126), Vector2(-0.028, 0.05), Vector2(-0.034, 0.10), Vector2(-0.052, 0.096), Vector2(-0.055, 0.0)]
	_put(p, _slab(o, 0.034), c, Vector3.ZERO, LAY)
	_box(p, Vector3(0.105, 0.044, 0.045), cuff, Vector3(0, 0, 0.095))

static func _trousers(p: Node3D, c: Color) -> void:
	var o := [Vector2(-0.12, 0.22), Vector2(0.12, 0.22), Vector2(0.15, -0.05), Vector2(0.16, -0.25), Vector2(0.05, -0.26), Vector2(0.0, 0.06), Vector2(-0.07, -0.25), Vector2(-0.18, -0.22), Vector2(-0.14, 0.0)]
	_put(p, _slab(o, 0.05), c, Vector3.ZERO, LAY)
	_box(p, Vector3(0.25, 0.056, 0.03), HIDE, Vector3(0, 0, -0.205))
	_box(p, Vector3(0.04, 0.06, 0.036), STEEL, Vector3(0, 0, -0.205), Vector3.ZERO, 0.6)

static func _shirt(w: float) -> Array:
	return [Vector2(-0.15, -0.22), Vector2(0.15, -0.22), Vector2(0.14, 0.05), Vector2(0.24 + w, -0.12), Vector2(0.31 + w, -0.07), Vector2(0.17, 0.20), Vector2(0.06, 0.22), Vector2(0.0, 0.17), Vector2(-0.06, 0.22), Vector2(-0.17, 0.20), Vector2(-0.31 - w, -0.07), Vector2(-0.24 - w, -0.12), Vector2(-0.14, 0.05)]

static func _strap(p: Node3D, c: Color, w: float) -> void:
	_loop(p, 0.15, 0.10, w, c, Vector3(0, w, 0), 0.0)
	var pts := []
	for i in 13: pts.append(Vector3(cos(i * TAU / 12) * 0.15, 0, sin(i * TAU / 12) * 0.10))
	for i in 12:
		var a: Vector3 = pts[i]; var b: Vector3 = pts[i + 1]
		_box(p, Vector3(0.010, w * 2.0, a.distance_to(b) + 0.006), c, (a + b) * 0.5 + Vector3(0, w, 0), Vector3(0, atan2(b.x - a.x, b.z - a.z), 0))
	_box(p, Vector3(0.05, w * 2.3, 0.016), GOLD.darkened(0.25), Vector3(0, w, 0.104), Vector3.ZERO, 0.6)
	_box(p, Vector3(0.028, w * 1.2, 0.020), BLACK, Vector3(0, w, 0.104))

static func _bowl(p: Node3D, food: Color, r := 0.085) -> void:
	_put(p, _lathe([Vector2(r * 0.45, 0), Vector2(r * 0.85, r * 0.35), Vector2(r, r * 0.8), Vector2(r * 0.9, r * 0.8), Vector2(r * 0.86, r * 0.62)], 9), WOOD)
	_put(p, _lathe([Vector2(r * 0.7, r * 0.5), Vector2(r * 0.88, r * 0.70)], 9), food)

## Pentola con due manici, piena o vuota.
static func _pot(p: Node3D, full: bool) -> void:
	_put(p, _lathe([Vector2(0.10, 0), Vector2(0.135, 0.025), Vector2(0.142, 0.15), Vector2(0.150, 0.158), Vector2(0.132, 0.158), Vector2(0.126, 0.03), Vector2(0.002, 0.014)], 9), STEEL.darkened(0.35), Vector3.ZERO, Vector3.ZERO, 0.6)
	if not full: _put(p, _lathe([Vector2(0.126, 0.028), Vector2(0.129, 0.060), Vector2(0.002, 0.061)], 9), Color(0.012, 0.012, 0.012))
	for s: float in [-1.0, 1.0]: _put(p, _horn([Vector3(s * 0.142, 0.125, -0.045), Vector3(s * 0.185, 0.130, -0.030), Vector3(s * 0.185, 0.130, 0.030), Vector3(s * 0.142, 0.125, 0.045)], 0.009, 0.009, 5), IRON, Vector3.ZERO, Vector3.ZERO, 0.6)
	if full: _food(p, 0.126, 0.128)

## Padella col manico lungo.
static func _pan(p: Node3D, full: bool) -> void:
	_put(p, _lathe([Vector2(0.105, 0), Vector2(0.140, 0.040), Vector2(0.146, 0.044), Vector2(0.134, 0.044), Vector2(0.102, 0.010), Vector2(0.002, 0.008)], 10), IRON.darkened(0.2), Vector3(-0.08, 0, 0), Vector3.ZERO, 0.6)
	if not full: _put(p, _lathe([Vector2(0.101, 0.008), Vector2(0.110, 0.018), Vector2(0.002, 0.019)], 10), Color(0.012, 0.012, 0.012), Vector3(-0.08, 0, 0))
	_box(p, Vector3(0.06, 0.012, 0.030), STEEL.darkened(0.2), Vector3(0.080, 0.036, 0), Vector3(0, 0, 0.10), 0.6)
	_put(p, _horn([Vector3(0.10, 0.038, 0), Vector3(0.18, 0.050, 0), Vector3(0.27, 0.056, 0)], 0.014, 0.012, 6), WOOD)
	if full: _food(_sub(p, Vector3(-0.08, 0, 0)), 0.120, 0.030)

## Il cibo in superficie, largo r all'altezza y.
static func _food(p: Node3D, r: float, y: float) -> void:
	_put(p, _lathe([Vector2(r, y - 0.012), Vector2(r, y), Vector2(0.002, y + 0.004)], 9), Color(0.09, 0.04, 0.016))
	for i in 9:
		var a := i * 2.4
		_put(p, _lump(0.028, 0.017, 0.024, i + 30, 5), [Color(0.26, 0.10, 0.05), Color(0.46, 0.27, 0.10), Color(0.15, 0.24, 0.08)][i % 3], Vector3(cos(a), 0, sin(a)) * r * (0.22 + 0.075 * i) + Vector3.UP * (y + 0.006))

## Fiaschetta da un quarto: vetro spesso, tappo di legno, spago al collo.
static func _flacon(p: Node3D, c: Color, full: float) -> void:
	var glass := Color(0.40, 0.46, 0.44)
	if full > 0.0: _put(p, _lathe([Vector2(0.040, 0), Vector2(0.056, 0.014), Vector2(0.056, 0.078), Vector2(0.050, 0.086)], 8), c, Vector3.ZERO, Vector3.ZERO, 0.25, 0.30)
	else: _put(p, _lathe([Vector2(0.040, 0), Vector2(0.056, 0.014), Vector2(0.056, 0.078), Vector2(0.050, 0.086)], 8), glass.darkened(0.25), Vector3.ZERO, Vector3.ZERO, 0.3)
	_put(p, _lathe([Vector2(0.050, 0.086), Vector2(0.022, 0.112), Vector2(0.020, 0.138), Vector2(0.026, 0.142)], 8), glass, Vector3.ZERO, Vector3.ZERO, 0.3)
	_put(p, _lathe([Vector2(0.0225, 0.116), Vector2(0.0245, 0.126)], 8), HIDE)
	_put(p, _lathe([Vector2(0.017, 0.140), Vector2(0.020, 0.166), Vector2(0.002, 0.168)], 7), WOOD)
	for i in 3: _box(p, Vector3(0.022, 0.004, 0.002), glass.lightened(0.35), Vector3(0.0, 0.026 + i * 0.019, 0.0565))      # le tacche

## Ampolla: `prof` la forma del vetro, il liquido e' il vetro stesso, che luce appena.
static func _vial(p: Node3D, prof: Array, c: Color, neck: float, top: float, cork := WOOD) -> void:
	_put(p, _lathe(prof, 7), c.darkened(0.25), Vector3.ZERO, Vector3.ZERO, 0.25, 0.35)
	_put(p, _lathe([Vector2(neck * 1.35, top - 0.012), Vector2(neck * 1.35, top)], 7), Color(0.40, 0.44, 0.42), Vector3.ZERO, Vector3.ZERO, 0.3)
	_put(p, _lathe([Vector2(neck * 0.9, top), Vector2(neck * 1.05, top + 0.03)], 6), cork)

static func _stick(p: Node3D, l: float, r: float, c: Color, at: Vector3, yaw: float, tilt := 0.0) -> void:
	_put(p, _lathe([Vector2(r, -l * 0.5), Vector2(r * 1.1, 0), Vector2(r * 0.85, l * 0.5)], 6), c, at, Vector3(PI / 2 + tilt, yaw, 0))

static func _cord(p: Node3D, r := 0.055, at := Vector3(0, 0.004, -0.075)) -> void:
	_loop(p, r, r * 1.15, 0.004, HIDE, at)

static func _pack(p: Node3D, c: Color) -> void:
	_put(p, _skin([[Vector3(0.16, 0, 0.11), Vector3(0.16, 0, -0.10), Vector3(-0.16, 0, -0.10), Vector3(-0.16, 0, 0.11)], [Vector3(0.20, 0.10, 0.15), Vector3(0.18, 0.10, -0.11), Vector3(-0.18, 0.10, -0.11), Vector3(-0.20, 0.10, 0.15)],
		[Vector3(0.17, 0.32, 0.12), Vector3(0.16, 0.34, -0.10), Vector3(-0.16, 0.34, -0.10), Vector3(-0.17, 0.32, 0.12)], [Vector3(0.11, 0.40, 0.06), Vector3(0.12, 0.41, -0.07), Vector3(-0.12, 0.41, -0.07), Vector3(-0.11, 0.40, 0.06)]]), c)
	_put(p, _slab([Vector2(-0.18, 0.02), Vector2(0.18, 0.02), Vector2(0.15, 0.24), Vector2(-0.15, 0.24)], 0.02), c.darkened(0.3), Vector3(0, 0.425, -0.09), Vector3(PI / 2 + 0.32, 0, 0))
	_put(p, _lump(0.12, 0.075, 0.045, 5, 8, 0.08), c.lightened(0.08), Vector3(0, 0.13, 0.15))
	for s: float in [-1.0, 1.0]:
		_box(p, Vector3(0.028, 0.20, 0.012), HIDE, Vector3(s * 0.085, 0.29, 0.145), Vector3(-0.12, 0, 0))
		_box(p, Vector3(0.036, 0.03, 0.02), GOLD.darkened(0.2), Vector3(s * 0.085, 0.22, 0.158), Vector3.ZERO, 0.5)
		_put(p, _horn([Vector3(s * 0.09, 0.36, -0.10), Vector3(s * 0.11, 0.30, -0.18), Vector3(s * 0.12, 0.16, -0.18), Vector3(s * 0.12, 0.04, -0.10)], 0.018, 0.016, 5, 0.5), HIDE)
	_put(p, _lathe([Vector2(0.05, -0.19), Vector2(0.055, 0.0), Vector2(0.05, 0.19)], 8), RAG, Vector3(0, 0.455, -0.03), Vector3(0, 0, PI / 2))
	for s: float in [-1.0, 1.0]: _put(p, _lathe([Vector2(0.058, -0.012), Vector2(0.058, 0.012)], 8), HIDE, Vector3(s * 0.10, 0.455, -0.03), Vector3(0, 0, PI / 2))

static func _gun(p: Node3D, k: String) -> void:
	ViewModel.build_gun(_sub(p, Vector3.ZERO, Vector3(0, 0, PI / 2)), k)

# ---------------------------------------------------------------- tutti gli oggetti

static func _draw(p: Node3D, k: String) -> bool:
	var c: Color = Bal.info(k).get("col", RAG) if k[0] != "L" and (Bal.ITEMS.has(k) or Bal.THINGS.has(k)) else GOLD
	match k:
		# --- attrezzi da scalata
		"piton":
			var n := _sub(p, Vector3.ZERO, Vector3(PI / 2, 0, 0), 1.3)
			ViewModel.build_piton(n)
		"rope": _coil(p, 0.17, 5)
		"ladder":
			for s: float in [-1.0, 1.0]: _box(p, Vector3(0.035, 0.04, 0.95), WOOD, Vector3(s * 0.15, 0, 0), Vector3(0, s * 0.02, 0))
			for i in 5: _box(p, Vector3(0.32, 0.026, 0.03), WOOD.lightened(0.12), Vector3(0, 0.012, -0.38 + i * 0.19), Vector3(0, (i % 2) * 0.05, 0))
			for i in 2: _box(p, Vector3(0.05, 0.05, 0.05), RAG, Vector3(-0.15 + i * 0.3, 0, -0.38 + i * 0.57))
		"pick":
			_put(p, _lathe([Vector2(0.017, -0.30), Vector2(0.013, 0), Vector2(0.018, 0.28)], 6), WOOD, Vector3.ZERO, LAY)
			_put(p, _horn([Vector3(0.0, 0, -0.27), Vector3(0.10, 0, -0.275), Vector3(0.18, 0, -0.235), Vector3(0.235, 0, -0.17)], 0.024, 0.004, 5, 0.7), STEEL, Vector3.ZERO, Vector3.ZERO, 0.7)
			_box(p, Vector3(0.12, 0.012, 0.05), STEEL, Vector3(-0.065, 0, -0.265), Vector3(0, 0.15, 0), 0.7)
			_box(p, Vector3(0.05, 0.045, 0.06), IRON, Vector3(0, 0, -0.27), Vector3.ZERO, 0.6)
			for i in 3: _box(p, Vector3(0.042, 0.042, 0.03), WINE, Vector3(0, 0, 0.17 + i * 0.035))
		"hook":
			_coil(p, 0.13, 3)
			var n := _sub(p, Vector3(0.10, 0.10, 0.02), Vector3(1.25, 0.5, 0))
			_put(n, _lathe([Vector2(0.016, -0.14), Vector2(0.014, 0.10)], 6), IRON, Vector3.ZERO, Vector3.ZERO, 0.7)
			for i in 4:
				var d := Vector3(cos(i * PI / 2), 0, sin(i * PI / 2))
				_put(n, _horn([Vector3(0, 0.09, 0), d * 0.05 + Vector3.UP * 0.13, d * 0.10 + Vector3.UP * 0.09, d * 0.125 + Vector3.UP * 0.01], 0.014, 0.003, 5), STEEL, Vector3.ZERO, Vector3.ZERO, 0.7)
		# --- armi
		"pistol", "pistol2", "pistol3", "shotgun", "shotgun2", "shotgun3", "crossbow", "pickaxe", "machete", "axe", "maul", "club", "blade", "bow", "club2", "club3", "blade2", "blade3", "axe2", "axe3", "maul2", "maul3":
			var n := _sub(p, Vector3.ZERO, Vector3(-PI / 2, 0, 0) if Bal.kin(k) in ["machete", "pickaxe", "axe", "maul", "club", "blade"] else Vector3.ZERO)
			if Bal.kin(k) in ["machete", "pickaxe", "axe", "maul", "club", "blade"]: ViewModel.build_gun(_sub(n, Vector3.ZERO, Vector3(0, PI / 2, 0)), k)
			else: _gun(p, k)
			if Bal.kin(k) == "pistol": p.scale = Vector3.ONE * 1.15
		"spear": _gun(p, k)
		"spear2", "spear3": _gun(_sub(p, Vector3.ZERO, Vector3(0, 0, PI / 2)), k)      # di piatto: hanno le ali
		"staff": Magic.staff(_sub(p, Vector3.ZERO, LAY))
		"arrow": ViewModel.arrow(p)
		"foam":
			var n := _sub(p, Vector3.ZERO, Vector3(0, 0, PI / 2))
			_box(n, Vector3(0.07, 0.09, 0.26), WINE.lightened(0.05), Vector3(0, 0.10, 0))
			_put(n, _lathe([Vector2(0.024, 0), Vector2(0.03, 0.12), Vector2(0.055, 0.20)], 8), IRON, Vector3(0, 0.11, -0.12), Vector3(-PI / 2, 0, 0), 0.6)
			_put(n, _lathe([Vector2(0.055, -0.13), Vector2(0.062, -0.10), Vector2(0.062, 0.10), Vector2(0.03, 0.14)], 8), Color(0.62, 0.52, 0.30), Vector3(0, 0.20, 0.02), Vector3(PI / 2, 0, 0))
			_box(n, Vector3(0.032, 0.13, 0.05), IRON, Vector3(0, 0.0, 0.06), Vector3(0.25, 0, 0))
		"foamcan":
			_put(p, _lathe([Vector2(0.062, 0), Vector2(0.07, 0.015), Vector2(0.07, 0.17), Vector2(0.035, 0.215), Vector2(0.035, 0.225)], 9), Color(0.62, 0.52, 0.30))
			_put(p, _lathe([Vector2(0.0715, 0.06), Vector2(0.0715, 0.11)], 9), WINE)
			_put(p, _lathe([Vector2(0.016, 0.22), Vector2(0.016, 0.25)], 6), STEEL, Vector3.ZERO, Vector3.ZERO, 0.6)
			_box(p, Vector3(0.07, 0.012, 0.018), IRON, Vector3(0, 0.255, 0))
		"bullets":
			for i in 7:
				var a := i * 2.4
				var n := _sub(p, Vector3(cos(a), 0, sin(a)) * (0.018 + 0.011 * i) + Vector3.UP * 0.012, Vector3(PI / 2, a * 1.7, 0) if i % 3 else Vector3.ZERO)
				_put(n, _lathe([Vector2(0.011, 0), Vector2(0.011, 0.034)], 6), GOLD, Vector3.ZERO, Vector3.ZERO, 0.6)
				_put(n, _lathe([Vector2(0.010, 0.034), Vector2(0.008, 0.046), Vector2(0.002, 0.056)], 6), RUST, Vector3.ZERO, Vector3.ZERO, 0.5)
		"shells":
			for i in 5:
				var a := i * 2.4
				var n := _sub(p, Vector3(cos(a), 0, sin(a)) * (0.025 + 0.018 * i) + Vector3.UP * 0.018, Vector3(PI / 2, a * 1.3, 0) if i % 2 else Vector3.ZERO)
				_put(n, _lathe([Vector2(0.018, 0.022), Vector2(0.018, 0.078), Vector2(0.012, 0.082)], 7), Color(0.42, 0.12, 0.09))
				_put(n, _lathe([Vector2(0.021, 0), Vector2(0.019, 0.004), Vector2(0.019, 0.022)], 7), GOLD, Vector3.ZERO, Vector3.ZERO, 0.6)
		"stone": _put(p, _lump(0.085, 0.06, 0.075, 4), Color(0.42, 0.40, 0.36))
		"boom":
			_put(p, _lump(0.075, 0.062, 0.07, 9), Color(0.34, 0.31, 0.27))
			_put(p, _lathe([Vector2(0.079, 0.040), Vector2(0.081, 0.052), Vector2(0.077, 0.064)], 8), HIDE, Vector3.ZERO, Vector3(0, 0, 0.0))
			_put(p, _horn([Vector3(0, 0.10, 0), Vector3(0.012, 0.135, 0), Vector3(0.034, 0.155, 0.008)], 0.007, 0.005, 5), Color(0.62, 0.52, 0.36))
			_put(p, _lump(0.010, 0.010, 0.010, 3), Color(0.95, 0.45, 0.15), Vector3(0.036, 0.150, 0.008), Vector3.ZERO, 0.0, 1.2)
		"slime":
			_put(p, _lump(0.072, 0.040, 0.066, 5, 8, 0.10), Color(0.10, 0.42, 0.20), Vector3.ZERO, Vector3.ZERO, 0.0, 0.8)
			_put(p, _lump(0.026, 0.016, 0.024, 7, 7, 0.10), Color(0.12, 0.46, 0.23), Vector3(0.078, 0, 0.034), Vector3.ZERO, 0.0, 0.8)
		"slimebag":
			_put(p, _lathe([Vector2(0.05, 0), Vector2(0.085, 0.04), Vector2(0.07, 0.10), Vector2(0.025, 0.135)], 8), Color(0.24, 0.25, 0.17))
			_put(p, _lathe([Vector2(0.03, 0.13), Vector2(0.026, 0.145), Vector2(0.045, 0.175)], 7), HIDE)
		# --- materiali
		"wood":
			for i in 3: _put(p, _lathe([Vector2(0.036, -0.16), Vector2(0.034, 0.02), Vector2(0.038, 0.16)], 6), BARK, Vector3([-0.045, 0.045, 0.0][i], [0.035, 0.035, 0.10][i], i * 0.01), Vector3(PI / 2, [0.05, -0.08, 0.12][i], 0))
			for i in 3:
				for s: float in [-1.0, 1.0]: _put(p, _lathe([Vector2(0.029, 0), Vector2(0.027, 0.003)], 6), WOOD.lightened(0.25), Vector3([-0.045, 0.045, 0.0][i], [0.035, 0.035, 0.10][i], i * 0.01) + Basis.from_euler(Vector3(PI / 2, [0.05, -0.08, 0.12][i], 0)).y * s * 0.161, Vector3(PI / 2 * s, 0, 0))
		"rubber":
			var arc := []
			for i in 8: arc.append(Vector3(cos(i * 0.5) * 0.12, 0, sin(i * 0.5) * 0.12))
			_put(p, _horn(arc, 0.042, 0.042, 6, 0.9), Color(0.11, 0.12, 0.12), Vector3(0, 0.04, 0))
			for i in 7: _box(p, Vector3(0.03, 0.05, 0.016), Color(0.17, 0.18, 0.18), Vector3(cos(i * 0.5 + 0.25) * 0.148, 0.04, sin(i * 0.5 + 0.25) * 0.148), Vector3(0, -i * 0.5 - 0.25, 0))
		"parts":
			_box(p, Vector3(0.18, 0.012, 0.12), Color(0.08, 0.26, 0.20), Vector3(0, 0.006, 0))
			_box(p, Vector3(0.045, 0.018, 0.045), BLACK, Vector3(-0.03, 0.02, 0.01))
			for i in 3: _put(p, _lathe([Vector2(0.011, 0), Vector2(0.011, 0.035)], 6), [GOLD, STEEL, RUST][i], Vector3(0.035 + i * 0.022, 0.012, -0.035 + i * 0.012), Vector3.ZERO, 0.5)
			_put(p, _horn([Vector3(-0.08, 0.012, -0.03), Vector3(-0.11, 0.05, -0.05), Vector3(-0.07, 0.07, -0.09), Vector3(0.0, 0.01, -0.12)], 0.005, 0.005, 4), WINE)
			_put(p, _horn([Vector3(0.07, 0.012, 0.04), Vector3(0.11, 0.06, 0.06), Vector3(0.08, 0.03, 0.12), Vector3(0.01, 0.006, 0.11)], 0.005, 0.005, 4), GOLD)
		"metal":
			var gear := []
			for i in 16: gear.append(Vector2.from_angle(i * TAU / 16.0) * (0.075 if i % 4 < 2 else 0.055))
			_put(p, _slab(gear, 0.022), RUST, Vector3(-0.05, 0.012, 0.03), LAY, 0.5)
			_put(p, _lathe([Vector2(0.022, 0), Vector2(0.022, 0.030)], 6), BLACK, Vector3(-0.05, 0, 0.03))
			_put(p, _lathe([Vector2(0.022, -0.12), Vector2(0.022, 0.12)], 7), STEEL, Vector3(0.05, 0.03, -0.02), Vector3(PI / 2, 0.5, 0), 0.7)
			_put(p, _slab([Vector2(-0.08, -0.04), Vector2(0.03, -0.055), Vector2(0.09, 0.0), Vector2(0.04, 0.05), Vector2(-0.06, 0.04)], 0.006), STEEL.darkened(0.2), Vector3(0.0, 0.055, -0.06), Vector3(-PI / 2 + 0.35, 0.4, 0), 0.7)
		"cloth":
			for i in 3: _put(p, _slab([Vector2(-0.10, -0.075), Vector2(0.10, -0.07), Vector2(0.105, 0.075), Vector2(-0.095, 0.08)], 0.022, 0.004), [RAG, RAG.lightened(0.14), RAG.darkened(0.15)][i], Vector3(i * 0.006, 0.014 + i * 0.026, 0), Vector3(-PI / 2, 0, i * 0.14))
			_put(p, _slab([Vector2(0.0, -0.03), Vector2(0.10, -0.045), Vector2(0.13, 0.03), Vector2(0.0, 0.03)], 0.008), RAG.lightened(0.14), Vector3(0.08, 0.02, 0.04), Vector3(-PI / 2, -0.12, -0.3))
		"fiber":      # un mazzetto di steli legato in vita
			for i in 9:
				var a := i * 2.4
				var o := Vector3(cos(a), sin(a), 0) * 0.018 * sqrt(i * 0.5)
				_put(p, _horn([o * 2.2 + Vector3(0, 0, -0.17 - (i % 3) * 0.015), o + Vector3(0, 0, -0.05), o * 0.8, o * 2.6 + Vector3(0, 0, 0.15 + (i % 4) * 0.012)], 0.007, 0.003, 4), [Color(0.44, 0.46, 0.24), Color(0.52, 0.48, 0.28), Color(0.32, 0.40, 0.22)][i % 3])
			_put(p, _lathe([Vector2(0.032, -0.014), Vector2(0.034, 0), Vector2(0.032, 0.014)], 7), HIDE, Vector3(0, 0, -0.015), Vector3(PI / 2, 0, 0))
		"powder":
			_put(p, _lathe([Vector2(0.05, 0), Vector2(0.08, 0.03), Vector2(0.065, 0.085), Vector2(0.05, 0.10), Vector2(0.066, 0.118), Vector2(0.052, 0.112)], 8), HIDE)
			_put(p, _lathe([Vector2(0.050, 0.10), Vector2(0.018, 0.128)], 7), Color(0.12, 0.10, 0.09))
			_put(p, _lathe([Vector2(0.055, 0), Vector2(0.02, 0.016)], 7), Color(0.12, 0.10, 0.09), Vector3(0.10, 0, 0.03))
		"exotic":
			_put(p, _lump(0.065, 0.05, 0.06, 8, 7, 0.3), Color(0.24, 0.10, 0.12), Vector3(0, 0.045, 0))
			for i in 4: _put(p, _lump(0.022, 0.024, 0.022, 11 + i, 5, 0.2), Color(0.70, 0.26, 0.24), Vector3(cos(i * 1.7) * 0.045, 0.055 + (i % 2) * 0.028, sin(i * 1.7) * 0.042), Vector3.ZERO, 0.0, 1.0)
			_put(p, _horn([Vector3(0.05, 0.03, 0), Vector3(0.10, 0.015, 0.03), Vector3(0.12, 0.004, 0.08)], 0.014, 0.003, 5), Color(0.24, 0.10, 0.12))
		# --- cura e luce
		"bandage":
			_put(p, _lathe([Vector2(0.048, 0), Vector2(0.05, 0.01), Vector2(0.05, 0.075), Vector2(0.048, 0.085), Vector2(0.014, 0.085), Vector2(0.012, 0.07)], 10), Color(0.66, 0.62, 0.54))
			_put(p, _slab([Vector2(0, -0.036), Vector2(0.15, -0.034), Vector2(0.16, 0.034), Vector2(0, 0.036)], 0.006), Color(0.60, 0.56, 0.48), Vector3(0.0, 0.040, 0.05), Vector3(0, -0.15, 0))
			for s in 2: _box(p, Vector3(0.008, 0.040, 0.013) if s else Vector3(0.008, 0.013, 0.040), Color(0.46, 0.13, 0.11), Vector3(-0.049, 0.042, 0))
		"battery":
			for i in 2:
				var n := _sub(p, Vector3(0, 0.026, i * 0.058), Vector3(0, i * 0.12, PI / 2))
				_put(n, _lathe([Vector2(0.025, -0.06), Vector2(0.025, 0.025)], 8), Color(0.10, 0.22, 0.22))
				_put(n, _lathe([Vector2(0.0253, 0.025), Vector2(0.0253, 0.06), Vector2(0.010, 0.061), Vector2(0.010, 0.070)], 8), GOLD, Vector3.ZERO, Vector3.ZERO, 0.6)
		"lamp":
			_put(p, _lathe([Vector2(0.075, 0), Vector2(0.075, 0.025), Vector2(0.05, 0.045)], 8), IRON, Vector3.ZERO, Vector3.ZERO, 0.5)
			_put(p, _lathe([Vector2(0.045, 0.045), Vector2(0.055, 0.09), Vector2(0.040, 0.145)], 8), Color(0.78, 0.58, 0.30), Vector3.ZERO, Vector3.ZERO, 0.0, 0.8)
			_put(p, _lathe([Vector2(0.062, 0.145), Vector2(0.045, 0.17), Vector2(0.016, 0.19)], 8), IRON, Vector3.ZERO, Vector3.ZERO, 0.5)
			for i in 4: _box(p, Vector3(0.007, 0.115, 0.007), IRON, Vector3(cos(i * PI / 2 + 0.8), 0, sin(i * PI / 2 + 0.8)) * 0.058 + Vector3.UP * 0.095)
			_put(p, _horn([Vector3(-0.05, 0.16, 0), Vector3(-0.055, 0.22, 0), Vector3(0, 0.25, 0), Vector3(0.055, 0.22, 0), Vector3(0.05, 0.16, 0)], 0.005, 0.005, 4), STEEL, Vector3.ZERO, Vector3.ZERO, 0.6)
		"serum":
			var n := _sub(p, Vector3.ZERO, Vector3(PI / 2, 0, 0), 1.25)
			_put(n, _lathe([Vector2(0.018, -0.05), Vector2(0.018, 0.05)], 7), Color(0.12, 0.42, 0.38), Vector3.ZERO, Vector3.ZERO, 0.2, 0.6)
			for y: float in [-0.052, 0.052]: _put(n, _lathe([Vector2(0.021, -0.006), Vector2(0.021, 0.006)], 7), STEEL, Vector3(0, y, 0), Vector3.ZERO, 0.7)
			_put(n, _lathe([Vector2(0.007, 0.05), Vector2(0.003, 0.07), Vector2(0.0012, 0.14)], 5), STEEL, Vector3.ZERO, Vector3.ZERO, 0.8)
			_put(n, _lathe([Vector2(0.005, -0.10), Vector2(0.005, -0.05)], 5), STEEL, Vector3.ZERO, Vector3.ZERO, 0.7)
			_box(n, Vector3(0.05, 0.007, 0.02), IRON, Vector3(0, -0.10, 0))
		# --- cibo
		"ration":
			_put(p, _lathe([Vector2(0.055, 0), Vector2(0.055, 0.008), Vector2(0.050, 0.012), Vector2(0.050, 0.083), Vector2(0.055, 0.087), Vector2(0.055, 0.095), Vector2(0.046, 0.090)], 10), STEEL.darkened(0.15), Vector3.ZERO, Vector3.ZERO, 0.6)
			_put(p, _lathe([Vector2(0.0515, 0.022), Vector2(0.0515, 0.072)], 10), MOSS.lightened(0.08))
			_box(p, Vector3(0.05, 0.003, 0.014), STEEL, Vector3(0.018, 0.096, 0), Vector3(0, 0.6, 0.1), 0.7)
		"flask":
			_put(p, _slab(_circle(0.085, 10, 0.85, 1.0), 0.045, 0.012), MOSS, Vector3(0, 0.085, 0))
			_put(p, _lathe([Vector2(0.018, 0.16), Vector2(0.018, 0.185)], 7), STEEL, Vector3.ZERO, Vector3.ZERO, 0.6)
			_put(p, _lathe([Vector2(0.024, 0.183), Vector2(0.022, 0.21)], 7), WOOD)
			_box(p, Vector3(0.16, 0.022, 0.062), HIDE, Vector3(0, 0.085, 0))
			_put(p, _horn([Vector3(-0.075, 0.12, 0), Vector3(-0.13, 0.06, 0.03), Vector3(-0.12, 0.005, 0.09), Vector3(0.02, 0.005, 0.13), Vector3(0.12, 0.01, 0.07), Vector3(0.075, 0.12, 0)], 0.008, 0.008, 4), HIDE)
		"water": _put(p, _lathe([Vector2(0.03, 0), Vector2(0.05, 0.035), Vector2(0.03, 0.08), Vector2(0.003, 0.13)], 7), c, Vector3.ZERO, Vector3.ZERO, 0.3, 0.3)
		"fire":
			for i in 5: _stick(p, 0.36, 0.022, [WOOD, BARK][i % 2], Vector3(-0.05 + (i % 3) * 0.05 + float(i > 2) * 0.025, 0.024 + float(i > 2) * 0.042, 0), (i - 2) * 0.05)
			for z: float in [-0.09, 0.09]: _box(p, Vector3(0.165, 0.10, 0.018), RAG, Vector3(0, 0.046, z))
		"ichor":
			_put(p,_lump(.094,.018,.087,3,14),c.darkened(.22),Vector3(0,.012,0))
			for j in 5:
				_put(p,_lump(.026,.017,.024,j,8),c.lightened(.23),Vector3(cos(j*2.4)*.068,.022,sin(j*2.4)*.06))
		"sea_meat":      # un trancio e un pezzo di tentacolo arricciato
			_put(p, _slab([Vector2(-0.085, -0.03), Vector2(0.0, -0.062), Vector2(0.075, -0.022), Vector2(0.06, 0.035), Vector2(-0.03, 0.055)], 0.038, 0.012), c, Vector3(-0.015, 0.024, 0.02), LAY)
			_put(p, _horn([Vector3(-0.09, 0.022, -0.03), Vector3(-0.02, 0.026, -0.075), Vector3(0.065, 0.024, -0.055), Vector3(0.10, 0.022, 0.0), Vector3(0.082, 0.020, 0.038), Vector3(0.058, 0.018, 0.022)], 0.024, 0.006, 6), c.darkened(0.28))
			for i in 4: _put(p, _lump(0.009, 0.006, 0.009, i, 6), c.lightened(0.25), Vector3(-0.055 + i * 0.036, 0.046 - i * 0.002, -0.055 - sin(i * 1.05) * 0.02))
		"meat":
			_put(p, _slab([Vector2(-0.09, -0.04), Vector2(-0.02, -0.075), Vector2(0.08, -0.05), Vector2(0.105, 0.02), Vector2(0.04, 0.07), Vector2(-0.07, 0.05)], 0.045, 0.012), c.darkened(0.15), Vector3(0, 0.03, 0), LAY)
			_put(p, _slab([Vector2(-0.10, -0.045), Vector2(-0.02, -0.083), Vector2(0.088, -0.056), Vector2(0.115, 0.02), Vector2(0.045, 0.078), Vector2(-0.078, 0.056)], 0.018), BONE.darkened(0.1), Vector3(0, 0.022, 0), LAY)
			_put(p, _lathe([Vector2(0.016, 0), Vector2(0.016, 0.008)], 6), BONE, Vector3(0.05, 0.056, 0.0))
		"moss":
			for i in 7:
				var a := i * 2.4
				_put(p, _horn([Vector3(cos(a) * 0.012, 0, sin(a) * 0.012), Vector3(cos(a) * 0.035, 0.05, sin(a) * 0.035), Vector3(cos(a) * 0.075, 0.075 - (i % 3) * 0.012, sin(a) * 0.075)], 0.011, 0.003, 5), c.darkened(0.12 * (i % 3)))
				_put(p, _lump(0.024, 0.016, 0.022, i, 5), c.darkened(0.08 * (i % 3)), Vector3(cos(a) * 0.072, 0.074 - (i % 3) * 0.012, sin(a) * 0.072))
			_put(p, _lump(0.032, 0.014, 0.030, 9, 6), BARK, Vector3(0, 0.010, 0))
		"pot": _pot(p, false)
		"potful": _pot(p, true)
		"pan": _pan(p, false)
		"panful": _pan(p, true)
		"bowl":
			_put(p, _lathe([Vector2(0.045, 0), Vector2(0.082, 0.034), Vector2(0.098, 0.078), Vector2(0.088, 0.078), Vector2(0.070, 0.036), Vector2(0.002, 0.020)], 9), WOOD)
			_put(p, _lathe([Vector2(0.066, 0.030), Vector2(0.076, 0.050), Vector2(0.002, 0.051)], 9), WOOD.darkened(0.80))
		"dish":
			_bowl(p, Color(0.13, 0.065, 0.03), 0.10)
			for i in 5: _put(p, _lump(0.022, 0.016, 0.020, i + 20, 5), [Color(0.26, 0.10, 0.05), Color(0.46, 0.27, 0.10), Color(0.15, 0.24, 0.08)][i % 3], Vector3(cos(i * 1.26) * 0.044, 0.070, sin(i * 1.26) * 0.044))
			_put(p, _horn([Vector3(0.02, 0.07, 0.03), Vector3(0.08, 0.12, 0.05), Vector3(0.13, 0.165, 0.065)], 0.009, 0.007, 5, 0.6), WOOD.lightened(0.15))
		"vial": _flacon(p, c, 0.0)
		"l_piss":      # ognuna ha il suo segno: tappo di cera, straccio, etichetta, foglia
			_flacon(p, c, 1.0)
			_put(p, _lump(0.026, 0.016, 0.026, 3, 6), GOLD.darkened(0.2), Vector3(0, 0.166, 0))
		"l_blood":
			_flacon(p, c, 1.0)
			_put(p, _lathe([Vector2(0.026, 0.106), Vector2(0.034, 0.112), Vector2(0.030, 0.130), Vector2(0.024, 0.134)], 8), WINE)
			_put(p, _slab([Vector2(-0.010, 0), Vector2(0.012, 0), Vector2(0.020, -0.065), Vector2(0.004, -0.052), Vector2(-0.012, -0.070)], 0.005), WINE, Vector3(0.012, 0.112, 0.050), Vector3(-0.15, 0, 0))
		"l_oil":
			_flacon(p, c, 1.0)
			_put(p, _lathe([Vector2(0.0575, 0.030), Vector2(0.0575, 0.066)], 8), RAG)
			_box(p, Vector3(0.018, 0.018, 0.004), BLACK, Vector3(0, 0.048, 0.0575))
		"l_sap":
			_flacon(p, c, 1.0)
			for s: float in [-1.0, 1.0]: _put(p, _slab([Vector2(0, -0.010), Vector2(0.03, -0.018), Vector2(0.060, 0), Vector2(0.03, 0.016), Vector2(0, 0.008)], 0.004), Color(0.16, 0.34, 0.14), Vector3(s * 0.016, 0.120, 0.012), Vector3(-0.5, 0 if s > 0.0 else PI, s * 0.5))
		"fungus":
			for i in 3:
				var h: float = [0.09, 0.065, 0.045][i]
				var n := _sub(p, Vector3([0.0, 0.055, -0.045][i], 0, [0.0, 0.03, 0.04][i]), Vector3([0.0, 0.15, -0.2][i], i, [0.05, -0.25, 0.2][i]))
				_put(n, _lathe([Vector2(h * 0.20, 0), Vector2(h * 0.14, h * 0.8)], 6), BONE)
				_put(n, _lathe([Vector2(h * 0.35, h * 0.72), Vector2(h * 0.62, h * 0.75), Vector2(h * 0.45, h * 1.02), Vector2(h * 0.12, h * 1.18)], 8), c.darkened(0.2))
		"root":
			_put(p, _horn([Vector3(-0.09, 0.03, 0), Vector3(-0.03, 0.035, 0.012), Vector3(0.04, 0.025, -0.005), Vector3(0.12, 0.008, 0.03)], 0.034, 0.005, 6), Color(0.44, 0.34, 0.22))
			_put(p, _horn([Vector3(0.0, 0.03, 0), Vector3(0.05, 0.02, -0.05), Vector3(0.09, 0.006, -0.085)], 0.016, 0.003, 5), Color(0.44, 0.34, 0.22))
			for i in 3: _put(p, _slab([Vector2(0, -0.010), Vector2(0.05, -0.020), Vector2(0.09, 0), Vector2(0.05, 0.018), Vector2(0, 0.008)], 0.004), c.darkened(0.2), Vector3(-0.09, 0.035, 0), Vector3(-PI / 2, 0, 0) + Vector3(0.2 * i, PI + (i - 1) * 0.6, 0))
		"leg":
			_put(p, _horn([Vector3(-0.16, 0.02, 0), Vector3(-0.08, 0.075, 0.01), Vector3(-0.005, 0.10, 0)], 0.026, 0.020, 6), c.darkened(0.45))
			_put(p, _horn([Vector3(-0.01, 0.10, 0), Vector3(0.07, 0.07, 0.01), Vector3(0.13, 0.025, 0.02)], 0.017, 0.012, 6), c.darkened(0.3))
			_put(p, _horn([Vector3(0.125, 0.028, 0.02), Vector3(0.17, 0.008, 0.05), Vector3(0.20, 0.003, 0.09)], 0.010, 0.002, 5), BLACK)
			_put(p, _lump(0.022, 0.022, 0.022, 6, 6), Color(0.40, 0.42, 0.22), Vector3(-0.165, 0.018, 0))
		# --- vestiti e zaini
		"clothes":
			_put(p, _slab([Vector2(-0.14, -0.10), Vector2(0.14, -0.09), Vector2(0.15, 0.10), Vector2(-0.13, 0.11)], 0.035, 0.006), Color(0.20, 0.28, 0.28), Vector3(0, 0.022, 0), LAY)
			_put(p, _slab([Vector2(-0.13, -0.09), Vector2(0.13, -0.10), Vector2(0.13, 0.10), Vector2(-0.14, 0.09)], 0.035, 0.006), WINE.lightened(0.06), Vector3(0.005, 0.062, 0), Vector3(-PI / 2, 0.12, 0))
			_put(p, _slab(_shirt(0.0).map(func(q): return q * 0.55), 0.022, 0.006), RAG, Vector3(0, 0.096, 0), Vector3(-PI / 2, -0.15, 0))
		"oldpack": _pack(p, c.darkened(0.42))
		"sack":
			_put(p, _lathe([Vector2(0.13, 0), Vector2(0.17, 0.06), Vector2(0.145, 0.17), Vector2(0.055, 0.25), Vector2(0.045, 0.265), Vector2(0.085, 0.32), Vector2(0.06, 0.31)], 9), c.darkened(0.35))
			_put(p, _lathe([Vector2(0.056, 0.245), Vector2(0.060, 0.255), Vector2(0.054, 0.27)], 8), HIDE)
			_put(p, _horn([Vector3(0.05, 0.26, 0), Vector3(0.16, 0.24, 0.05), Vector3(0.21, 0.10, 0.08), Vector3(0.16, 0.01, 0.10)], 0.013, 0.013, 5, 0.6), HIDE)
			_put(p, _slab([Vector2(-0.04, -0.035), Vector2(0.035, -0.04), Vector2(0.04, 0.03), Vector2(-0.035, 0.04)], 0.008), RAG, Vector3(-0.02, 0.09, 0.158), Vector3(-0.15, 0, 0.1))
		"coat":
			_put(p, _slab(_shirt(0.0), 0.055, 0.012), MOSS.lightened(0.04), Vector3.ZERO, LAY)
			for i in 3: _box(p, Vector3(0.29, 0.066, 0.012), MOSS.darkened(0.3), Vector3(0, 0, -0.02 + i * 0.075))
			_box(p, Vector3(0.014, 0.078, 0.38), BLACK, Vector3(0, 0, 0.02))
			_put(p, _horn([Vector3(-0.08, 0.02, -0.21), Vector3(-0.03, 0.045, -0.16), Vector3(0.03, 0.045, -0.16), Vector3(0.08, 0.02, -0.21)], 0.026, 0.026, 6), Color(0.40, 0.31, 0.21))
		"armor":
			_put(p, _slab([Vector2(-0.15, -0.20), Vector2(0.15, -0.20), Vector2(0.17, 0.05), Vector2(0.11, 0.10), Vector2(0.12, 0.22), Vector2(0.06, 0.22), Vector2(0.0, 0.12), Vector2(-0.06, 0.22), Vector2(-0.12, 0.22), Vector2(-0.11, 0.10), Vector2(-0.17, 0.05)], 0.05, 0.0), Color(0.15, 0.17, 0.17), Vector3.ZERO, LAY)
			for i in 3: _box(p, Vector3(0.25 - i * 0.02, 0.03, 0.075), [Color(0.24, 0.27, 0.26), RUST.darkened(0.2)][i % 2], Vector3(0, 0.035, 0.15 - i * 0.085), Vector3(0.10, 0, 0))
			for s: float in [-1.0, 1.0]: _put(p, _lump(0.06, 0.035, 0.05, 9, 7, 0.08), Color(0.24, 0.27, 0.26), Vector3(s * 0.15, 0.03, -0.12))
		"buckler", "shield":
			var n := ViewModel.plate(k)
			n.rotation = Vector3(PI / 2, 0, 0)
			p.add_child(n)
		"helmet":
			_put(p, _lathe([Vector2(0.125, 0.0), Vector2(0.13, 0.05), Vector2(0.11, 0.11), Vector2(0.06, 0.15), Vector2(0.01, 0.16)], 10), GOLD.darkened(0.15))
			_put(p, _slab([Vector2(-0.10, 0.09), Vector2(0.10, 0.09), Vector2(0.075, 0.165), Vector2(-0.075, 0.165)], 0.012), GOLD.darkened(0.3), Vector3(0, 0.008, 0), Vector3(PI / 2, 0, 0))
			_box(p, Vector3(0.022, 0.012, 0.22), GOLD.darkened(0.35), Vector3(0, 0.158, 0))
			_put(p, _lathe([Vector2(0.036, 0), Vector2(0.036, 0.03)], 8), IRON, Vector3(0, 0.085, 0.108), Vector3(PI / 2, 0, 0), 0.5)
			_put(p, _lathe([Vector2(0.029, 0.03), Vector2(0.024, 0.036)], 8), Color(0.72, 0.66, 0.48), Vector3(0, 0.085, 0.108), Vector3(PI / 2, 0, 0), 0.0, 0.5)
		"hood":
			_put(p, _skin([_ring(0.13, 0.12, 0.0, 0.0), _ring(0.12, 0.11, 0.06, 0.0), _ring(0.10, 0.09, 0.14, -0.01), _ring(0.05, 0.05, 0.20, -0.04), _ring(0.012, 0.012, 0.22, -0.09)]), RAG.darkened(0.3))
			_put(p, _slab(_circle(0.07, 8, 0.9, 1.15), 0.02), BLACK, Vector3(0, 0.085, 0.092), Vector3(-0.25, 0, 0))
			_put(p, _slab([Vector2(-0.05, -0.04), Vector2(0.04, -0.03), Vector2(0.03, 0.04), Vector2(-0.04, 0.03)], 0.008), WINE, Vector3(0.098, 0.09, -0.01), Vector3(-0.1, PI / 2, 0.1))
		"bandana":
			_put(p, _slab([Vector2(-0.15, 0.06), Vector2(0.15, 0.06), Vector2(0.05, -0.05), Vector2(0.0, -0.11), Vector2(-0.06, -0.05)], 0.016, 0.012), Color(0.46, 0.15, 0.12), Vector3(0, 0.02, 0), LAY)
			for s: float in [-1.0, 1.0]: _put(p, _slab([Vector2(0, -0.012), Vector2(0.09, -0.03), Vector2(0.08, 0.02), Vector2(0, 0.012)], 0.008), Color(0.38, 0.12, 0.10), Vector3(0.14, 0.018, -0.055), Vector3(-PI / 2, s * 0.35, 0))
			_put(p, _lump(0.02, 0.016, 0.018, 4, 6), Color(0.38, 0.12, 0.10), Vector3(0.145, 0.02, -0.055))
			for i in 4: _box(p, Vector3(0.012, 0.004, 0.012), BONE, Vector3(-0.075 + i * 0.05, 0.034, -0.035), Vector3(0, 0.78, 0))
		"gasmask":
			_put(p, _lump(0.095, 0.075, 0.11, 2, 9, 0.05), Color(0.14, 0.17, 0.16), Vector3(0, 0.07, 0))
			for s: float in [-1.0, 1.0]:
				_put(p, _lathe([Vector2(0.036, 0), Vector2(0.036, 0.022)], 9), IRON, Vector3(s * 0.045, 0.115, -0.035), Vector3(0.2, 0, -s * 0.45), 0.6)
				_put(p, _lathe([Vector2(0.029, 0.022), Vector2(0.022, 0.028)], 9), Color(0.36, 0.52, 0.42), Vector3(s * 0.045, 0.115, -0.035), Vector3(0.2, 0, -s * 0.45), 0.4, 0.25)
			_put(p, _lathe([Vector2(0.034, 0), Vector2(0.034, 0.05), Vector2(0.040, 0.05), Vector2(0.040, 0.075)], 9), STEEL.darkened(0.3), Vector3(0, 0.095, 0.075), Vector3(0.75, 0, 0), 0.5)
			_put(p, _horn([Vector3(-0.09, 0.05, -0.04), Vector3(-0.15, 0.015, -0.10), Vector3(0.0, 0.01, -0.17), Vector3(0.15, 0.015, -0.10), Vector3(0.09, 0.05, -0.04)], 0.012, 0.012, 5, 0.5), HIDE)
		"glove": _hand(p, HIDE.lightened(0.10), RAG)
		"knuckle":
			_hand(p, Color(0.20, 0.17, 0.15), IRON)
			for i in 4: _put(p, _lathe([Vector2(0.010, 0), Vector2(0.001, 0.036)], 5), STEEL, Vector3(-0.042 + i * 0.027, 0.014, -0.045), Vector3.ZERO, 0.7)
			_box(p, Vector3(0.11, 0.012, 0.024), IRON, Vector3(-0.002, 0.018, -0.045), Vector3.ZERO, 0.6)
		"trousers":
			_trousers(p, Color(0.22, 0.24, 0.23))
			for s: float in [-1.0, 1.0]: _put(p, _slab([Vector2(-0.04, -0.045), Vector2(0.04, -0.045), Vector2(0.032, 0.045), Vector2(-0.032, 0.045)], 0.018, 0.006), HIDE.lightened(0.05), Vector3(s * 0.108, 0.03, 0.08), LAY)
		"cargo":
			_trousers(p, Color(0.36, 0.33, 0.21))
			for s: float in [-1.0, 1.0]:
				_box(p, Vector3(0.07, 0.03, 0.08), Color(0.30, 0.27, 0.17), Vector3(s * 0.115, 0.022, 0.06))
				_box(p, Vector3(0.074, 0.034, 0.026), Color(0.24, 0.21, 0.13), Vector3(s * 0.115, 0.022, 0.028))
		"boots":
			_boot(p, Vector3(0, 0, -0.07), 0.1, HIDE)
			_boot(p, Vector3(0.02, 0, 0.07), -0.25, HIDE)
		"crampons":
			for i in 2:
				var n := _sub(p, Vector3(0.02 * i, 0.045, -0.06 + i * 0.13), Vector3(0, 0.15 - i * 0.35, 0))
				_put(n, _slab([Vector2(-0.12, -0.028), Vector2(-0.02, -0.022), Vector2(0.08, -0.042), Vector2(0.13, -0.02), Vector2(0.13, 0.02), Vector2(0.08, 0.042), Vector2(-0.02, 0.022), Vector2(-0.12, 0.028)], 0.010), STEEL, Vector3.ZERO, LAY, 0.7)
				for j in 4:
					for s: float in [-1.0, 1.0]: _put(n, _lathe([Vector2(0.001, -0.042), Vector2(0.011, 0)], 4), IRON, Vector3(-0.10 + j * 0.065, 0, s * 0.026), Vector3.ZERO, 0.7)
				for s: float in [-1.0, 1.0]: _put(n, _horn([Vector3(0.13, 0, s * 0.012), Vector3(0.17, -0.008, s * 0.014), Vector3(0.19, -0.035, s * 0.014)], 0.009, 0.002, 4), STEEL, Vector3.ZERO, Vector3.ZERO, 0.7)
				_put(n, _horn([Vector3(-0.08, 0, -0.03), Vector3(-0.08, 0.05, -0.02), Vector3(-0.08, 0.05, 0.02), Vector3(-0.08, 0, 0.03)], 0.011, 0.011, 4, 0.4), WINE)
		"belt0": _strap(p, HIDE.lightened(0.05), 0.018)
		"belt":
			_strap(p, HIDE, 0.026)
			for s: float in [-1.0, 1.0]: _box(p, Vector3(0.035, 0.065, 0.055), HIDE.darkened(0.25), Vector3(s * 0.158, 0.028, 0.02))
			_put(p, _lathe([Vector2(0.009, 0), Vector2(0.009, 0.11)], 6), WOOD, Vector3(0.165, 0.02, 0.02))
			_box(p, Vector3(0.028, 0.026, 0.06), STEEL, Vector3(0.165, 0.13, 0.02), Vector3.ZERO, 0.7)
		"pouch":
			_strap(p, HIDE.darkened(0.1), 0.014)
			_put(p, _lump(0.10, 0.055, 0.04, 6, 8, 0.05), MOSS.lightened(0.05), Vector3(0, 0.052, 0.125))
			_put(p, _slab([Vector2(-0.09, 0.03), Vector2(0.09, 0.03), Vector2(0.06, -0.035), Vector2(-0.06, -0.035)], 0.012), MOSS.darkened(0.25), Vector3(0, 0.075, 0.158), Vector3(-0.35, 0, 0))
			_put(p, _lathe([Vector2(0.012, 0), Vector2(0.008, 0.008)], 6), GOLD, Vector3(0, 0.055, 0.170), Vector3(PI / 2, 0, 0), 0.6)
		# --- cose piccole: un po' piu' grandi del vero, se no al buio non si vedono
		"key":
			ViewModel.part(p, ViewModel.torus(0.022, 0.036), _mat(c.darkened(0.2), 0.6), Vector3(-0.075, 0, 0))
			_put(p, _lathe([Vector2(0.008, -0.045), Vector2(0.008, 0.10)], 6), c.darkened(0.2), Vector3.ZERO, Vector3(0, 0, -PI / 2), 0.6)
			for i in 2: _box(p, Vector3(0.012, 0.010, 0.038 - i * 0.012), c.darkened(0.2), Vector3(0.09 - i * 0.024, 0, 0.018), Vector3.ZERO, 0.6)
		"charm":      # una bambolina legata
			_put(p, _lump(0.028, 0.045, 0.024, 3, 6, 0.1), RAG, Vector3(0, 0.02, 0), LAY)
			_put(p, _lump(0.023, 0.023, 0.022, 5, 6, 0.1), RAG.lightened(0.1), Vector3(0, 0.022, -0.06))
			for s: float in [-1.0, 1.0]:
				_put(p, _horn([Vector3(s * 0.02, 0.018, -0.02), Vector3(s * 0.065, 0.012, -0.035)], 0.009, 0.007, 5), RAG)
				_put(p, _horn([Vector3(s * 0.012, 0.016, 0.03), Vector3(s * 0.03, 0.010, 0.085)], 0.010, 0.008, 5), RAG)
				_put(p, _lathe([Vector2(0.005, 0), Vector2(0.003, 0.005)], 5), Color(0.62, 0.18, 0.14), Vector3(s * 0.009, 0.042, -0.062), Vector3.ZERO, 0.0, 0.8)
			_box(p, Vector3(0.064, 0.052, 0.010), WINE, Vector3(0, 0.02, 0))
		"tooth":
			_cord(p)
			for i in 3: _put(p, _horn([Vector3((i - 1) * 0.03, 0.012, -0.01 + absf(i - 1) * -0.01), Vector3((i - 1) * 0.034, 0.014, 0.025), Vector3((i - 1) * 0.030, 0.008, 0.06 - absf(i - 1) * 0.016)], 0.012, 0.002, 5), BONE)
		"eye":
			_put(p, _lathe([Vector2(0.022, 0), Vector2(0.044, 0.02), Vector2(0.050, 0.047), Vector2(0.040, 0.075), Vector2(0.026, 0.088)], 9), Color(0.68, 0.66, 0.58), Vector3.ZERO, Vector3(0.5, 0, 0.2), 0.2)
			_put(p, _lathe([Vector2(0.026, 0.087), Vector2(0.014, 0.094)], 9), Color(0.20, 0.50, 0.38), Vector3.ZERO, Vector3(0.5, 0, 0.2), 0.2, 0.4)
			_put(p, _lathe([Vector2(0.013, 0.094), Vector2(0.007, 0.097)], 8), BLACK, Vector3.ZERO, Vector3(0.5, 0, 0.2))
		"compass":
			_put(p, _lathe([Vector2(0.058, 0), Vector2(0.062, 0.008), Vector2(0.060, 0.024), Vector2(0.052, 0.024), Vector2(0.050, 0.018)], 12), c.darkened(0.2), Vector3.ZERO, Vector3.ZERO, 0.6)
			_put(p, _lathe([Vector2(0.050, 0.016), Vector2(0.050, 0.019)], 12), BONE)
			_put(p, _slab([Vector2(-0.008, 0), Vector2(0.008, 0), Vector2(0, 0.042)], 0.004), Color(0.50, 0.14, 0.11), Vector3(0, 0.024, 0), Vector3(-PI / 2, 0.6, 0))
			_put(p, _slab([Vector2(-0.008, 0), Vector2(0.008, 0), Vector2(0, -0.042)], 0.004), IRON, Vector3(0, 0.024, 0), Vector3(-PI / 2, 0.6, 0))
			_put(p, _slab(_circle(0.060, 12), 0.008), c.darkened(0.3), Vector3(0, 0.055, -0.078), Vector3(-0.55, 0, 0), 0.6)
		"medal":
			_put(p, _slab([Vector2(-0.024, 0.09), Vector2(0.024, 0.09), Vector2(0.024, 0.01), Vector2(0, -0.01), Vector2(-0.024, 0.01)], 0.006), WINE.lightened(0.08), Vector3(0, 0.005, 0), LAY)
			_box(p, Vector3(0.012, 0.008, 0.085), GOLD, Vector3(0, 0.005, -0.045))
			var star := []
			for i in 10: star.append(Vector2.from_angle(i * TAU / 10 + PI / 2) * (0.046 if i % 2 == 0 else 0.024))
			_put(p, _slab(star, 0.012, 0.006), c, Vector3(0, 0.010, 0.04), LAY, 0.6)
		"rune":
			_cord(p)
			_put(p, _slab([Vector2(-0.026, -0.04), Vector2(0.022, -0.045), Vector2(0.034, 0.0), Vector2(0.018, 0.036), Vector2(-0.024, 0.032)], 0.018), Color(0.22, 0.24, 0.24), Vector3(0, 0.010, 0.02), LAY)
			for q: Array in [[0.0, 0.0, 0.055], [0.5, 0.010, 0.03], [-0.5, -0.008, 0.028]]: _box(p, Vector3(0.005, 0.004, q[2]), MINT, Vector3(q[1], 0.021, 0.022), Vector3(0, q[0], 0), 0.0, 0.8)
		"copper":
			ViewModel.part(p, ViewModel.torus(0.042, 0.062), _mat(Color(0.52, 0.27, 0.14), 0.6), Vector3(0, 0.01, 0))
			for i in 6: _put(p, _lump(0.011, 0.009, 0.011, i, 5), Color(0.28, 0.46, 0.38), Vector3(cos(i * 1.047) * 0.054, 0.019, sin(i * 1.047) * 0.054))
		"casing":
			_put(p, _lathe([Vector2(0.022, 0), Vector2(0.022, 0.006), Vector2(0.017, 0.010), Vector2(0.020, 0.016), Vector2(0.020, 0.095), Vector2(0.016, 0.095), Vector2(0.015, 0.08)], 8), c, Vector3(0, 0.02, 0.03), LAY, 0.7)
			_cord(p, 0.045, Vector3(0, 0.004, -0.11))
			_put(p, _lathe([Vector2(0.021, 0.045), Vector2(0.021, 0.056)], 8), WINE, Vector3(0, 0.02, 0.03), LAY)
		"feather":
			_put(p, _slab([Vector2(0, -0.12), Vector2(0.018, -0.09), Vector2(0.034, -0.02), Vector2(0.030, 0.06), Vector2(0.004, 0.13), Vector2(-0.022, 0.06), Vector2(-0.030, -0.03), Vector2(-0.016, -0.09)], 0.005, 0.005), Color(0.10, 0.12, 0.15), Vector3(0, 0.012, 0), LAY, 0.2)
			_put(p, _horn([Vector3(0, 0.010, 0.18), Vector3(0, 0.020, 0.06), Vector3(0.003, 0.016, -0.12)], 0.004, 0.0015, 4), BONE)
		"veil":
			var R := []
			for i in 4:
				var r: float = [0.15, 0.10, 0.055, 0.012][i]
				R.append(range(12).map(func(j): return Vector3(cos(-j * TAU / 12) * r * (1.25 if j % 2 else 0.85), [0.0, 0.028, 0.075, 0.10][i], sin(-j * TAU / 12) * r * (1.15 if j % 2 else 0.8))))
			_put(p, _skin(R), Color(0.32, 0.34, 0.34))
			for i in 6: _put(p, _lump(0.008, 0.008, 0.008, i, 4), c, Vector3(cos(i * 1.047) * 0.135, 0.012, sin(i * 1.047) * 0.13), Vector3.ZERO, 0.0, 0.8)
		"ring":
			var n := _sub(p, Vector3.ZERO, Vector3(0.35, 0, 0))
			ViewModel.part(n, ViewModel.torus(0.034, 0.048), _mat(GOLD.darkened(0.2), 0.7), Vector3.ZERO)
			_put(n, _lathe([Vector2(0.010, 0), Vector2(0.021, 0.012), Vector2(0.012, 0.030)], 6), MINT, Vector3(0, 0, 0.044), Vector3(PI / 2, 0, 0), 0.2, 0.9)
		"idol":
			_put(p, _lathe([Vector2(0.05, 0), Vector2(0.052, 0.02), Vector2(0.036, 0.03), Vector2(0.045, 0.08), Vector2(0.026, 0.10), Vector2(0.040, 0.12), Vector2(0.036, 0.16), Vector2(0.012, 0.18)], 6), Color(0.13, 0.15, 0.15))
			for s: float in [-1.0, 1.0]:
				_box(p, Vector3(0.014, 0.008, 0.006), MINT, Vector3(s * 0.013, 0.143, 0.034), Vector3(0, 0, s * 0.3), 0.0, 1.0)
				_put(p, _horn([Vector3(s * 0.042, 0.075, 0), Vector3(s * 0.05, 0.05, 0.02), Vector3(s * 0.015, 0.05, 0.046)], 0.011, 0.009, 5), Color(0.17, 0.20, 0.20))
		"claw":
			_put(p, _horn([Vector3(0, 0.02, 0.08), Vector3(0.012, 0.03, 0.03), Vector3(0.005, 0.03, -0.03), Vector3(-0.035, 0.015, -0.08), Vector3(-0.075, 0.004, -0.10)], 0.026, 0.002, 6), Color(0.20, 0.17, 0.15))
			_put(p, _lathe([Vector2(0.029, 0), Vector2(0.029, 0.022)], 7), GOLD.darkened(0.2), Vector3(0, 0.020, 0.095), Vector3(-PI / 2, 0, 0), 0.6)
			for i in 3: _box(p, Vector3(0.022, 0.004, 0.005), MINT, Vector3(0.010 - i * 0.002, 0.052 - i * 0.003, 0.035 - i * 0.022), Vector3(0, 0.3, 0), 0.0, 0.9)
		"shell":
			var path := []
			for i in 19:
				var r := lerpf(0.062, 0.008, i / 18.0)
				path.append(Vector3(cos(i * 0.75) * r, 0.032 + i * 0.0012, sin(i * 0.75) * r))
			_put(p, _horn(path, 0.031, 0.004, 6), Color(0.52, 0.48, 0.40))
			_put(p, _lathe([Vector2(0.026, 0), Vector2(0.018, 0.004)], 7), Color(0.30, 0.16, 0.14), Vector3(0.064, 0.032, -0.008), Vector3(-PI / 2, 0, 0))
		"horn":
			_put(p, _horn([Vector3(0.13, 0.045, 0), Vector3(0.06, 0.035, 0.03), Vector3(-0.02, 0.028, 0.03), Vector3(-0.09, 0.02, -0.01), Vector3(-0.13, 0.012, -0.07)], 0.045, 0.008, 8), BONE)
			_put(p, _lathe([Vector2(0.048, 0), Vector2(0.050, 0.014)], 8), GOLD.darkened(0.25), Vector3(0.128, 0.045, 0), Vector3(0.4, 0, -PI / 2 + 0.1), 0.6)
			_put(p, _lathe([Vector2(0.036, 0), Vector2(0.034, 0.003)], 8), BLACK, Vector3(0.142, 0.046, -0.006), Vector3(0.4, 0, -PI / 2 + 0.1))
		"seed":
			_put(p, _lathe([Vector2(0.008, 0), Vector2(0.036, 0.03), Vector2(0.034, 0.06), Vector2(0.004, 0.11)], 6), Color(0.46, 0.76, 0.44), Vector3.ZERO, Vector3(0.9, 0.3, 0), 0.0, 1.1)
			for i in 3: _put(p, _slab([Vector2(-0.018, 0), Vector2(0.018, 0), Vector2(0.022, 0.035), Vector2(0, 0.065), Vector2(-0.022, 0.035)], 0.005), BARK, Vector3(cos(i * 2.1) * 0.010, 0.0, sin(i * 2.1) * 0.010), Vector3(0.9, 0.3, 0) + Vector3(0.12, i * 2.1, 0))
		"nail":
			_put(p, _lathe([Vector2(0.002, -0.10), Vector2(0.015, -0.02), Vector2(0.018, 0.075)], 4), BLACK, Vector3(0, 0.018, 0), Vector3(PI / 2, 0, 0), 0.5)
			_put(p, _lathe([Vector2(0.036, 0.072), Vector2(0.032, 0.092)], 5), Color(0.10, 0.09, 0.10), Vector3(0, 0.018, 0), Vector3(PI / 2, 0, 0), 0.5)
			_put(p, _horn([Vector3(0.012, 0.03, 0.03), Vector3(-0.016, 0.026, 0.0), Vector3(0.010, 0.022, -0.03)], 0.004, 0.003, 4), Color(0.60, 0.14, 0.12), Vector3.ZERO, Vector3.ZERO, 0.0, 0.8)
		"mask", "L3":
			var bone := k == "L3"
			var c1 := BONE if bone else Color(0.30, 0.13, 0.11)
			_put(p, _slab([Vector2(-0.075, 0.09), Vector2(0.0, 0.115), Vector2(0.075, 0.09), Vector2(0.088, 0.0), Vector2(0.05, -0.085), Vector2(0.0, -0.115), Vector2(-0.05, -0.085), Vector2(-0.088, 0.0)], 0.02, 0.03), c1, Vector3(0, 0.03, 0), LAY)
			for s: float in [-1.0, 1.0]:
				_put(p, _slab([Vector2(-0.024, -0.008), Vector2(0.018, -0.016), Vector2(0.026, 0.012), Vector2(-0.012, 0.016)], 0.012), BLACK, Vector3(s * 0.036, 0.058, -0.025), Vector3(-PI / 2, 0, 0) + Vector3(0.15, -s * 0.2, 0))
				_put(p, _horn([Vector3(s * 0.06, 0.03, -0.075), Vector3(s * 0.10, 0.04, -0.11), Vector3(s * 0.115, 0.045, -0.165)], 0.020 if bone else 0.014, 0.003, 5), c1.darkened(0.2))
			if bone: for i in 4: _box(p, Vector3(0.012, 0.012, 0.024), BONE.lightened(0.15), Vector3(-0.027 + i * 0.018, 0.045, 0.068))
			else:
				_put(p, _slab([Vector2(-0.045, 0.01), Vector2(0.045, 0.01), Vector2(0.022, -0.03), Vector2(-0.022, -0.03)], 0.012), BLACK, Vector3(0, 0.052, 0.045), LAY)
				for i in 4: _put(p, _lathe([Vector2(0.007, 0), Vector2(0.001, 0.022)], 4), GOLD, Vector3(-0.03 + i * 0.02, 0.058, 0.034), Vector3(PI / 2, 0, 0), 0.6)
		# --- rune, ampolle, reperti
		"r_fire", "r_slide", "r_light", "r_heal", "r_feather", "r_bark": Magic.tablet(_sub(p, Vector3.ZERO, Vector3(-PI / 2 + 0.12, 0, 0), 1.35), k)
		"p_life": _vial(p, [Vector2(0.030, 0), Vector2(0.052, 0.025), Vector2(0.052, 0.055), Vector2(0.016, 0.09), Vector2(0.014, 0.125)], c, 0.014, 0.125)
		"p_vigor": _vial(p, [Vector2(0.030, 0), Vector2(0.034, 0.01), Vector2(0.034, 0.085), Vector2(0.014, 0.105), Vector2(0.014, 0.13)], c, 0.014, 0.13, WINE)
		"p_fury": _vial(p, [Vector2(0.050, 0), Vector2(0.052, 0.012), Vector2(0.014, 0.10), Vector2(0.014, 0.13)], c, 0.014, 0.13, BLACK)
		"p_stone": _vial(p, [Vector2(0.044, 0), Vector2(0.048, 0.015), Vector2(0.044, 0.06), Vector2(0.018, 0.075), Vector2(0.018, 0.09)], c, 0.018, 0.09, IRON)
		"p_sight": _vial(p, [Vector2(0.016, 0), Vector2(0.040, 0.03), Vector2(0.016, 0.062), Vector2(0.030, 0.085), Vector2(0.012, 0.11), Vector2(0.012, 0.13)], c, 0.012, 0.13)
		"p_mana": _vial(p, [Vector2(0.020, 0), Vector2(0.034, 0.03), Vector2(0.026, 0.09), Vector2(0.010, 0.125), Vector2(0.010, 0.15)], c, 0.010, 0.15, GOLD)
		"acid":
			_vial(p, [Vector2(0.034, 0), Vector2(0.056, 0.03), Vector2(0.050, 0.07), Vector2(0.016, 0.092), Vector2(0.016, 0.105)], Color(0.50, 0.66, 0.24), 0.016, 0.105, WINE)
			for i in 3: _box(p, Vector3(0.010, 0.080, 0.006), IRON, Vector3(cos(i * 2.1), 0, sin(i * 2.1)) * 0.056 + Vector3.UP * 0.045, Vector3(0, -i * 2.1 + PI / 2, 0), 0.5)
		"odd_brew":
			_vial(p, [Vector2(0.040, 0), Vector2(0.046, 0.012), Vector2(0.044, 0.07), Vector2(0.018, 0.09), Vector2(0.016, 0.12)], c.darkened(0.3), 0.016, 0.12)
			_put(p, _slab([Vector2(-0.028, -0.024), Vector2(0.026, -0.020), Vector2(0.028, 0.022), Vector2(-0.024, 0.026)], 0.004), BONE, Vector3(0, 0.042, 0.045), Vector3(0, 0, 0.12))
			_put(p, _horn([Vector3(0.018, 0.10, 0), Vector3(0.04, 0.085, 0.02), Vector3(0.05, 0.05, 0.03)], 0.004, 0.003, 4), HIDE)
		"odd_relic":
			_put(p, _lump(0.075, 0.06, 0.07, 14, 7, 0.28), Color(0.36, 0.32, 0.27), Vector3(0, 0.055, 0))
			_put(p, _slab(_circle(0.055, 9), 0.024), c.darkened(0.15), Vector3(0.035, 0.09, 0.02), Vector3(-1.0, 0.5, 0.3), 0.6)
			_put(p, _slab(_circle(0.025, 6), 0.030), BLACK, Vector3(0.035, 0.09, 0.02), Vector3(-1.0, 0.5, 0.3))
		"lute", "s_march", "s_war", "s_rest":
			Magic.lute(p)
			p.get_child(0).rotation = LAY
		# --- pezzi per le armi
		"m_scope":
			_put(p, _lathe([Vector2(0.026, -0.09), Vector2(0.026, -0.06), Vector2(0.017, -0.045), Vector2(0.017, 0.035), Vector2(0.030, 0.06), Vector2(0.030, 0.10)], 9), IRON, Vector3(0, 0.03, 0), LAY, 0.5)
			_put(p, _lathe([Vector2(0.026, 0.10), Vector2(0.020, 0.103)], 9), Color(0.30, 0.55, 0.55), Vector3(0, 0.03, 0), LAY, 0.3, 0.5)
			_put(p, _lathe([Vector2(0.010, 0), Vector2(0.010, 0.020)], 7), GOLD, Vector3(0, 0.045, 0), Vector3.ZERO, 0.6)
			for z: float in [-0.025, 0.03]: _box(p, Vector3(0.022, 0.03, 0.012), STEEL, Vector3(0, 0.010, z), Vector3.ZERO, 0.6)
		"m_barrel":
			_put(p, _lathe([Vector2(0.020, -0.16), Vector2(0.018, -0.12), Vector2(0.017, 0.13), Vector2(0.022, 0.135), Vector2(0.022, 0.16)], 8), STEEL.darkened(0.25), Vector3(0, 0.022, 0), LAY, 0.7)
			_put(p, _lathe([Vector2(0.013, 0.16), Vector2(0.011, 0.162)], 8), BLACK, Vector3(0, 0.022, 0), LAY)
			for i in 4: _put(p, _lathe([Vector2(0.020, 0), Vector2(0.020, 0.008)], 8), GOLD.darkened(0.3), Vector3(0, 0.022, 0.10 - i * 0.022), LAY, 0.6)
		"m_spring":
			var q := []
			for i in 41: q.append(Vector3(cos(i * PI / 4) * 0.032, sin(i * PI / 4) * 0.032 + 0.035, -0.08 + i * 0.004))
			_put(p, _horn(q, 0.0065, 0.0065, 4), c.darkened(0.1), Vector3.ZERO, Vector3.ZERO, 0.7)
		"m_grip":
			_put(p, _slab([Vector2(-0.03, -0.08), Vector2(0.025, -0.085), Vector2(0.03, -0.02), Vector2(0.018, 0.02), Vector2(0.045, 0.07), Vector2(-0.025, 0.08), Vector2(-0.022, 0.0)], 0.032, 0.006), WOOD.darkened(0.1), Vector3(0, 0.02, 0), LAY)
			_put(p, _lathe([Vector2(0.012, 0), Vector2(0.008, 0.006)], 6), MINT, Vector3(0.002, 0.040, 0.03), Vector3.ZERO, 0.2, 0.8)
			for i in 3: _box(p, Vector3(0.05, 0.042, 0.005), GOLD.darkened(0.25), Vector3(0.0, 0.02, 0.055 - i * 0.05), Vector3(0, 0.15, 0), 0.6)
		"m_edge":
			_put(p, _slab([Vector2(-0.02, -0.13), Vector2(0.022, -0.10), Vector2(0.034, -0.03), Vector2(0.026, 0.04), Vector2(0.036, 0.08), Vector2(0.0, 0.15), Vector2(-0.022, 0.05)], 0.008, 0.012), Color(0.09, 0.10, 0.13), Vector3(0, 0.018, 0), LAY, 0.6)
			_put(p, _slab([Vector2(-0.024, -0.13), Vector2(-0.012, -0.13), Vector2(-0.014, 0.05), Vector2(-0.026, 0.05)], 0.030), RAG, Vector3(0, 0.018, 0), LAY)
		"m_weight":
			_put(p, _lathe([Vector2(0.045, 0), Vector2(0.055, 0.015), Vector2(0.055, 0.065), Vector2(0.038, 0.085)], 6), Color(0.27, 0.29, 0.32), Vector3.ZERO, Vector3.ZERO, 0.4)
			ViewModel.part(p, ViewModel.torus(0.014, 0.023), _mat(IRON, 0.6), Vector3(0, 0.098, 0), Vector3(PI / 2, 0, 0))
			_box(p, Vector3(0.045, 0.012, 0.004), GOLD, Vector3(0, 0.04, 0.049))
		"m_wrap":
			_put(p, _lathe([Vector2(0.044, 0), Vector2(0.046, 0.01), Vector2(0.046, 0.035), Vector2(0.044, 0.045), Vector2(0.015, 0.045), Vector2(0.013, 0.035)], 10), HIDE.lightened(0.05))
			_put(p, _horn([Vector3(0.0, 0.022, 0.044), Vector3(0.06, 0.016, 0.055), Vector3(0.11, 0.008, 0.035), Vector3(0.15, 0.006, 0.055)], 0.018, 0.012, 5, 0.3), HIDE.lightened(0.12))
			for i in 2: ViewModel.part(p, ViewModel.torus(0.026 + i * 0.010, 0.028 + i * 0.010), _mat(HIDE.darkened(0.4)), Vector3(0, 0.0455, 0))
		"m_glyph":
			_put(p, _slab([Vector2(-0.018, -0.10), Vector2(0.018, -0.10), Vector2(0.018, 0.09), Vector2(0.0, 0.115), Vector2(-0.018, 0.09)], 0.010), STEEL.darkened(0.3), Vector3(0, 0.006, 0), LAY, 0.7)
			for q: Array in [[0.06, 0.7], [0.03, -0.7], [-0.005, 0.7], [-0.04, -0.7], [-0.07, 0.0]]: _box(p, Vector3(0.024, 0.004, 0.005), MINT, Vector3(0, 0.0125, q[0]), Vector3(0, q[1], 0), 0.0, 1.0)
		# --- tesori
		"L0":
			for i in 3:
				var n := _sub(p, Vector3([0.0, 0.05, -0.02][i], [0.0, 0.0, 0.020][i], [0.0, 0.04, 0.03][i]), Vector3([0.0, 0.0, 0.22][i], i, 0))
				_put(n, _lathe([Vector2(0.052, 0), Vector2(0.055, 0.004), Vector2(0.055, 0.012), Vector2(0.050, 0.016), Vector2(0.045, 0.012)], 11), GOLD, Vector3.ZERO, Vector3.ZERO, 0.7)
				_put(n, _lathe([Vector2(0.022, 0.010), Vector2(0.018, 0.017)], 7), GOLD.darkened(0.45), Vector3.ZERO, Vector3.ZERO, 0.6)
		"L1":
			_put(p, _lathe([Vector2(0.095, 0), Vector2(0.095, 0.035), Vector2(0.070, 0.045), Vector2(0.080, 0.16), Vector2(0.058, 0.20), Vector2(0.075, 0.24), Vector2(0.070, 0.31), Vector2(0.03, 0.34)], 6), Color(0.40, 0.29, 0.17), Vector3.ZERO, Vector3.ZERO, 0.3)
			for s: float in [-1.0, 1.0]:
				_box(p, Vector3(0.026, 0.014, 0.012), Color(0.86, 0.52, 0.22), Vector3(s * 0.026, 0.275, 0.061), Vector3(0, 0, s * 0.35), 0.0, 1.0)
				_put(p, _horn([Vector3(s * 0.055, 0.29, 0), Vector3(s * 0.11, 0.32, 0), Vector3(s * 0.12, 0.38, 0)], 0.018, 0.004, 5), GOLD, Vector3.ZERO, Vector3.ZERO, 0.6)
				_put(p, _horn([Vector3(s * 0.075, 0.15, 0), Vector3(s * 0.085, 0.10, 0.04), Vector3(s * 0.02, 0.10, 0.075)], 0.019, 0.015, 5), Color(0.34, 0.24, 0.14))
			_box(p, Vector3(0.010, 0.07, 0.010), Color(0.86, 0.52, 0.22), Vector3(0, 0.145, 0.066), Vector3.ZERO, 0.0, 0.8)
		"L2":
			for i in 6:
				var h: float = [0.36, 0.25, 0.22, 0.17, 0.14, 0.19][i]
				var r := h * 0.15 + 0.012
				var a := i * 2.2
				_put(p, _lathe([Vector2(r * 0.8, -0.02), Vector2(r, h * 0.25), Vector2(r * 0.9, h * 0.72), Vector2(0.002, h)], 6), [Color(0.07, 0.08, 0.12), Color(0.10, 0.09, 0.16)][i % 2], Vector3(cos(a), 0, sin(a)) * (0.06 if i else 0.0), Vector3(sin(a), 0, -cos(a)) * (0.42 if i else 0.0), 0.7)
			_put(p, _lump(0.13, 0.04, 0.12, 6, 8), Color(0.20, 0.19, 0.18), Vector3(0, 0.015, 0))
		"L4":
			_put(p, _lump(0.13, 0.13, 0.11, 21, 8, 0.16), Color(0.24, 0.22, 0.21), Vector3(0, 0.125, 0))
			for i in 5: _put(p, _horn([Vector3(cos(i * 1.26) * 0.05, 0.235, sin(i * 1.26) * 0.04), Vector3(cos(i * 1.26 + 0.2) * 0.118, 0.16, sin(i * 1.26 + 0.2) * 0.10), Vector3(cos(i * 1.26 + 0.1) * 0.122, 0.09, sin(i * 1.26 + 0.1) * 0.104)], 0.012, 0.004, 4), Color(0.72, 0.24, 0.14), Vector3.ZERO, Vector3.ZERO, 0.0, 1.0)
			for i in 2: _put(p, _horn([Vector3(-0.03 + i * 0.06, 0.22, 0), Vector3(-0.045 + i * 0.09, 0.28, 0.01), Vector3(-0.09 + i * 0.18, 0.305, 0.0)], 0.026, 0.017, 6), Color(0.30, 0.27, 0.25))
		"L5":
			_put(p, _horn([Vector3(0.0, 0.055, 0.15), Vector3(0.012, 0.075, 0.05), Vector3(0.0, 0.065, -0.05), Vector3(-0.035, 0.035, -0.14), Vector3(-0.09, 0.006, -0.20)], 0.055, 0.003, 7), BONE)
			_put(p, _lathe([Vector2(0.050, 0), Vector2(0.060, 0.02), Vector2(0.042, 0.05)], 7), Color(0.34, 0.16, 0.13), Vector3(0.0, 0.052, 0.135), Vector3(PI / 2, 0, 0))
		_: return false
	return true

## Anello di punti per i cappucci: largo, profondo, alto, spostato indietro.
static func _ring(x: float, z: float, y: float, back: float) -> Array:
	return range(9).map(func(j): return Vector3(cos(-j * TAU / 9) * x, y, sin(-j * TAU / 9) * z + back))
