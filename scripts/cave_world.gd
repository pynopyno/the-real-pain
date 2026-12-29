class_name CaveWorld
extends Node3D
## Costruisce la caverna a blocchi attorno al giocatore, su thread separati.

const N := 16
const S := 18
const RADIUS := 3          ## blocchi di lato (16 m l'uno)
const DOWN := 5            ## verso il basso si vede piu' lontano
const UP := 3

signal ready_around

var gen: CaveGen
var focus := Vector3.ZERO
var chunks := {}          # Vector3i -> Node3D (o null se vuoto)
var _pending := {}
var _done: Array = []
var _mx := Mutex.new()
var _t := 0.0
var _gen_id := 0
var rock_mat: ShaderMaterial
var prop_mat: ShaderMaterial
var water_mat: ShaderMaterial
var digs := {}             ## blocco -> cumuli di spazzatura da scavare: {id, pos, r, pile, v: tratti di vertici, mesh}
var masks := {}            # facce del blocco attraversate da aria
var _vis_t := 0.0
var _announced := false
var quality := 1
var _tasks: Array[int] = []

func _ready() -> void:
	rock_mat = ShaderMaterial.new()
	rock_mat.shader = load("res://shaders/rock.gdshader")
	rock_mat.set_shader_parameter("tex", load("res://assets/tex/rock.png"))
	prop_mat = ShaderMaterial.new()
	prop_mat.shader = load("res://shaders/prop.gdshader")
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://shaders/water.gdshader")
	water_mat.set_shader_parameter("tex", load("res://assets/tex/rock.png"))
	if PD.is_empty():
		_bake("spike", _lathe([0.5, 0.34, 0.3, 0.17, 0.02], 1.0, 6))
		_bake("cap", _lathe([0.05, 0.05, 0.4, 0.30, 0.02], 1.0, 7))
		_bake("bone", _lathe([0.07, 0.035, 0.035, 0.08, 0.02], 1.0, 5))
		_bake("can", _lathe([0.035, 0.035, 0.002], 0.12, 7))
		_bake("bottle", _lathe([0.04, 0.045, 0.04, 0.015, 0.014], 0.28, 6))
		_bake("bag", _lathe([0.2, 0.37, 0.30, 0.16, 0.05, 0.10], 0.62, 7))
		_bake("sheet", _corrugated())
		var t := ViewModel.torus(0.2, 0.36)
		t.rings = 11; t.ring_segments = 5
		_bake("tire", t)
		_bake("plank", ViewModel.box(Vector3(0.13, 0.03, 1.2)))
		_bake("carton", ViewModel.box(Vector3(0.42, 0.3, 0.34)))
		_bake("drum", _lathe([0.28, 0.29, 0.27, 0.29, 0.28, 0.02], 0.85, 9))

## Geometria di base gia' srotolata, letta dai thread che fondono i dettagli nel blocco.
static var PD := {}

static func _bake(k: String, m: Mesh) -> void:
	var a := m.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	if a[Mesh.ARRAY_INDEX] != null and a[Mesh.ARRAY_INDEX].size() > 0:
		var v2 := PackedVector3Array(); var n2 := PackedVector3Array()
		for i in a[Mesh.ARRAY_INDEX]:
			v2.append(v[i]); n2.append(n[i])
		v = v2; n = n2
	PD[k] = [v, n]

static func _merge(k: String, t: Transform3D, c: Color, v: PackedVector3Array, n: PackedVector3Array, col: PackedColorArray) -> void:
	var d: Array = PD[k]
	v.append_array(t * d[0])
	n.append_array(Transform3D(t.basis.inverse().transposed(), Vector3.ZERO) * d[1])
	var from := col.size()
	col.resize(v.size())
	for i in range(from, v.size()): col[i] = c

func _lathe(prof: Array, h: float, seg: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := prof.size()
	for i in n - 1:
		for j in seg:
			var a0 := TAU * j / seg
			var a1 := TAU * (j + 1) / seg
			var y0 := h * i / (n - 1)
			var y1 := h * (i + 1) / (n - 1)
			var wob0 := sin(i * 2.1) * 0.05
			var wob1 := sin((i + 1) * 2.1) * 0.05
			var p := func(a: float, y: float, r: float, w: float) -> Vector3:
				return Vector3(cos(a) * r + w, y, sin(a) * r)
			var v00: Vector3 = p.call(a0, y0, prof[i], wob0)
			var v10: Vector3 = p.call(a1, y0, prof[i], wob0)
			var v01: Vector3 = p.call(a0, y1, prof[i + 1], wob1)
			var v11: Vector3 = p.call(a1, y1, prof[i + 1], wob1)
			for v in [v00, v10, v11, v00, v11, v01]:
				st.set_smooth_group(0)
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()

func _corrugated() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 8:
		var x0 := -0.5 + i / 8.0
		var x1 := x0 + 1.0 / 8.0
		var y0 := 0.03 * float(i % 2)
		var y1 := 0.03 * float((i + 1) % 2)
		var a := Vector3(x0, y0, -0.7); var b := Vector3(x1, y1, -0.7); var c := Vector3(x1, y1, 0.7); var d := Vector3(x0, y0, 0.7)
		for v in [a, b, c, a, c, d, a, c, b, a, d, c]: st.add_vertex(v)
	st.generate_normals()
	return st.commit()

func start(g: CaveGen, at: Vector3) -> void:
	clear()
	gen = g
	focus = at
	_announced = false
	_scan()

func clear() -> void:
	_gen_id += 1
	for k in chunks:
		if chunks[k]:
			chunks[k].queue_free()
	chunks.clear()
	digs.clear()
	masks.clear()
	_pending.clear()

func _exit_tree() -> void:
	for t in _tasks:
		WorkerThreadPool.wait_for_task_completion(t)

func is_loaded(p: Vector3) -> bool:
	if gen == null:
		return false
	var k := CaveGen.cell(p)
	return chunks.has(k) or not gen.has_cell(k)

func area_loaded(p: Vector3) -> bool:
	for o: Vector3 in [Vector3.ZERO, Vector3(0, -8, 0), Vector3(5, 0, 0), Vector3(-5, 0, 0), Vector3(0, 0, 5), Vector3(0, 0, -5), Vector3(0, 4, 0)]:
		if not is_loaded(p + o):
			return false
	return true

func _process(delta: float) -> void:
	if gen == null:
		return
	for i in range(_tasks.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(_tasks[i]):
			WorkerThreadPool.wait_for_task_completion(_tasks[i])
			_tasks.remove_at(i)
	_t -= delta
	if _t <= 0.0:
		_t = 0.15
		_scan()
	_vis_t -= delta
	if _vis_t <= 0.0:
		_vis_t = 0.08
		_visibility()
	var t0 := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < (2500 if _announced else 12000):
		_mx.lock()
		var r: Dictionary = {} if _done.is_empty() else _done.pop_front()
		_mx.unlock()
		if r.is_empty():
			break
		if r.id != _gen_id:
			continue
		_attach(r)
	if not _announced and area_loaded(focus):
		_announced = true
		ready_around.emit()

func _scan() -> void:
	var c := CaveGen.cell(focus)
	for k: Vector3i in chunks.keys():
		var o := k - c
		if maxi(absi(o.x), absi(o.z)) > RADIUS + 1 or o.y < -DOWN - 1 or o.y > UP + 1:
			if chunks[k]:
				chunks[k].queue_free()
			chunks.erase(k)
			digs.erase(k)
			masks.erase(k)
	var maxt := maxi(1, OS.get_processor_count() / 2)
	if _tasks.size() >= maxt * 2:
		return
	var want := []
	for x in range(-RADIUS, RADIUS + 1):
		for y in range(-DOWN, UP + 1):
			for z in range(-RADIUS, RADIUS + 1):
				var k := c + Vector3i(x, y, z)
				if gen.has_cell(k) and not chunks.has(k) and not _pending.has(k):
					var p := (Vector3(k) + Vector3.ONE * 0.5) * CaveGen.CELL
					want.append([p.distance_to(focus + Vector3.DOWN * 5.0), k])
	want.sort_custom(func(a, b): return a[0] < b[0])
	for w in want.slice(0, maxt * 2 - _tasks.size()):
		_pending[w[1]] = true
		_tasks.append(WorkerThreadPool.add_task(_work.bind(gen, w[1], _gen_id)))

func _work(g: CaveGen, k: Vector3i, id: int) -> void:
	var r := build(g, k)
	r.id = id
	r.key = k
	_mx.lock()
	_done.append(r)
	_mx.unlock()

const FACET := 3.4            ## misura tipica di una faccia piana della roccia, in metri

## Faccia piana di una cella della griglia di semi: [seme, punto sulla roccia, normale]. Dipende solo dalla posizione
## nel mondo, quindi due blocchi vicini trovano la stessa faccia e non restano fessure.
static func _facet(g: CaveGen, c: Vector3i) -> Array:
	var h := hash(c)
	var seed_p := (Vector3(c) + Vector3(0.5, 0.5, 0.5) + (Vector3(h & 255, (h >> 8) & 255, (h >> 16) & 255) / 255.0 - Vector3(0.5, 0.5, 0.5)) * 0.6) * FACET
	var p := seed_p
	var n := Vector3.ZERO
	for i in 2:
		var a := g.sdf(p + Vector3(0.6, -0.6, -0.6))
		var b := g.sdf(p + Vector3(-0.6, -0.6, 0.6))
		var e := g.sdf(p + Vector3(-0.6, 0.6, -0.6))
		var f := g.sdf(p + Vector3(0.6, 0.6, 0.6))
		var v := -(Vector3(1, -1, -1) * a + Vector3(-1, -1, 1) * b + Vector3(-1, 1, -1) * e + Vector3(1, 1, 1) * f)
		if v.length_squared() < 1e-8: break
		n = v.normalized()
		p += n * clampf((a + b + e + f) * 0.25, -2.5, 2.5)
	return [seed_p, p, n]

## Porta i vertici sulle facce piane e quelli di confine sullo spigolo.
static func _facets(g: CaveGen, org: Vector3, verts: PackedVector3Array, norms: PackedVector3Array) -> void:
	var known := {}
	for i in verts.size():
		var v := org + verts[i]
		var n := norms[i]
		var c := Vector3i((v / FACET - Vector3(0.5, 0.5, 0.5)).floor())
		var a := []
		var b := []
		var da := 1e9
		var db := 1e9
		for j in 8:
			var k := c + Vector3i(j & 1, (j >> 1) & 1, j >> 2)
			if not known.has(k): known[k] = _facet(g, k)
			var f: Array = known[k]
			var d := v.distance_squared_to(f[0])
			if d < da: db = da; b = a; da = d; a = f
			elif d < db: db = d; b = f
		var dir: Vector3 = b[0] - a[0]
		var l := dir.length()
		dir /= l
		var e: float = (db - da) / (2.0 * l)
		var t := dir - n * dir.dot(n)
		var edge := e < 0.55 and t.length_squared() > 0.3
		if edge: v += t * (e / t.length_squared())
		var m := 0.0
		var na: Vector3 = a[2]
		var nb: Vector3 = b[2]
		if n.dot(na) > 0.55: m = (a[1] - v).dot(na) / n.dot(na)
		if edge and n.dot(nb) > 0.55: m = (m + (b[1] - v).dot(nb) / n.dot(nb)) * 0.5
		verts[i] = v + n * clampf(m, -0.35, 0.18) - org

## Surface nets, poi spianata a facce (_facets). Senza cuciture tra blocchi.
static func build(g: CaveGen, k: Vector3i) -> Dictionary:
	var org := Vector3(k) * CaveGen.CELL
	var pl := g.prims_of(k)
	var sl := g.solids_of(k)
	var d := PackedFloat32Array()
	d.resize(S * S * S)
	var i := 0
	var neg := 0
	for z in S:
		for y in S:
			for x in S:
				var v := g.sdf_with(org + Vector3(x - 1, y - 1, z - 1), pl, sl)
				d[i] = v
				if v < 0.0: neg += 1
				i += 1
	if neg == 0 or neg == S * S * S:
		return {"empty": true, "mask": 0 if neg == 0 else 63}
	var mask := 0
	for u in range(1, 18):
		for w in range(1, 18):
			var b := u + w * S
			if d[1 + u * S + w * 324] < 0.0: mask |= 1
			if d[17 + u * S + w * 324] < 0.0: mask |= 2
			if d[u + S + w * 324] < 0.0: mask |= 4
			if d[u + 17 * S + w * 324] < 0.0: mask |= 8
			if d[b + 324] < 0.0: mask |= 16
			if d[b + 17 * 324] < 0.0: mask |= 32
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var vid := PackedInt32Array()
	vid.resize(S * S * S)
	for z in N + 1:
		for y in N + 1:
			i = y * S + z * S * S
			for x in N + 1:
				var a := d[i]; var b := d[i + 1]; var c := d[i + S]; var e := d[i + S + 1]
				var f := d[i + 324]; var h := d[i + 325]; var m := d[i + 324 + S]; var o := d[i + 325 + S]
				var cnt := int(a < 0) + int(b < 0) + int(c < 0) + int(e < 0) + int(f < 0) + int(h < 0) + int(m < 0) + int(o < 0)
				if cnt != 0 and cnt != 8:
					var s := Vector3.ZERO
					var w := 0
					if (a < 0) != (b < 0): s += Vector3(a / (a - b), 0, 0); w += 1
					if (c < 0) != (e < 0): s += Vector3(c / (c - e), 1, 0); w += 1
					if (f < 0) != (h < 0): s += Vector3(f / (f - h), 0, 1); w += 1
					if (m < 0) != (o < 0): s += Vector3(m / (m - o), 1, 1); w += 1
					if (a < 0) != (c < 0): s += Vector3(0, a / (a - c), 0); w += 1
					if (b < 0) != (e < 0): s += Vector3(1, b / (b - e), 0); w += 1
					if (f < 0) != (m < 0): s += Vector3(0, f / (f - m), 1); w += 1
					if (h < 0) != (o < 0): s += Vector3(1, h / (h - o), 1); w += 1
					if (a < 0) != (f < 0): s += Vector3(0, 0, a / (a - f)); w += 1
					if (b < 0) != (h < 0): s += Vector3(1, 0, b / (b - h)); w += 1
					if (c < 0) != (m < 0): s += Vector3(0, 1, c / (c - m)); w += 1
					if (e < 0) != (o < 0): s += Vector3(1, 1, e / (e - o)); w += 1
					var p := Vector3(x - 1, y - 1, z - 1) + s / w
					vid[i] = verts.size()
					verts.append(p)
					norms.append(-Vector3(b + e + h + o - a - c - f - m, c + e + m + o - a - b - f - h, f + h + m + o - a - b - c - e).normalized())
					cols.append(g.tint(org + p))
				i += 1
	_facets(g, org, verts, norms)
	var idx := PackedInt32Array()
	for z in range(1, N + 1):
		for y in range(1, N + 1):
			i = 1 + y * S + z * 324
			for x in range(1, N + 1):
				var a := d[i] < 0.0
				if a != (d[i + 1] < 0.0):
					_quad(idx, vid[i - S - 324], vid[i - 324], vid[i], vid[i - S], a)
				if a != (d[i + S] < 0.0):
					_quad(idx, vid[i - 324 - 1], vid[i - 1], vid[i], vid[i - 324], a)
				if a != (d[i + 324] < 0.0):
					_quad(idx, vid[i - 1 - S], vid[i - S], vid[i], vid[i - 1], a)
				i += 1
	if idx.is_empty():
		return {"empty": true, "mask": mask}
	# ogni triangolo ha i suoi vertici: normale piatta
	var faces := PackedVector3Array()
	var fn := PackedVector3Array()
	var fc := PackedColorArray()
	var mid := PackedFloat32Array()      # centro del triangolo: li' si calcola la luce, cosi' la faccia ha un tono solo
	var tot := idx.size()
	faces.resize(tot); fn.resize(tot); fc.resize(tot)
	for j in range(0, tot, 3):
		var ia := idx[j]; var ib := idx[j + 1]; var ic := idx[j + 2]
		var va := verts[ia]; var vb := verts[ib]; var vc := verts[ic]
		var cr := (vc - va).cross(vb - va)
		var area := cr.length()
		var nf := cr / area if area > 1e-5 else norms[ia]
		faces[j] = va; faces[j + 1] = vb; faces[j + 2] = vc
		fn[j] = nf; fn[j + 1] = nf; fn[j + 2] = nf
		fc[j] = cols[ia]; fc[j + 1] = cols[ib]; fc[j + 2] = cols[ic]
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	# dettagli fusi in due sole mesh: roccia (con stalattiti) e oggetti
	var pr := _props(g, k, org, verts, norms, cols)
	for j in pr.spike.size():
		_merge("spike", pr.spike[j], pr.col[j], faces, fn, fc)
	for j in range(tot, faces.size(), 3):
		var nf := (faces[j + 2] - faces[j]).cross(faces[j + 1] - faces[j]).normalized()
		fn[j] = nf; fn[j + 1] = nf; fn[j + 2] = nf
	mid.resize(faces.size() * 3)
	for j in range(0, faces.size(), 3):
		var m := (faces[j] + faces[j + 1] + faces[j + 2]) / 3.0
		for q in range(j * 3, j * 3 + 9, 3): mid[q] = m.x; mid[q + 1] = m.y; mid[q + 2] = m.z
	var pv := PackedVector3Array(); var pn := PackedVector3Array(); var pc := PackedColorArray()
	for t in pr.cap: _merge("cap", t, Color(0.015, 0.10, 0.62, 0.85), pv, pn, pc)
	for t in pr.rim: _merge("cap", t, Color(0.55, 0.56, 0.62, 0.75), pv, pn, pc)
	for t in pr.lure: _merge("cap", t, Color(0.75, 0.30, 0.02, 0.95), pv, pn, pc)
	for t in pr.red: _merge("cap", t, Color(0.62, 0.03, 0.015, 0.85), pv, pn, pc)
	for t in pr.bone: _merge("bone", t, Color(0.72, 0.66, 0.52, 0.0), pv, pn, pc)
	for kd in TRASH_COL:
		if pr.has(kd):
			for j in pr[kd].size():
				var c: Color = pr[kd + "_c"][j]
				var from := pv.size()
				_merge(kd, pr[kd][j], Color(c.r, c.g, c.b, 0.0), pv, pn, pc)
				var D: Dictionary = pr.digs[pr[kd + "_s"][j]]
				D.v.append(Vector2i(from, pv.size()))
				D.pos += pr[kd][j].origin
	var digs := []
	for D in pr.digs:
		if D.v.size() < 3 or D.rest or D.pile < 0 and hash([g.seed_v, D.id]) % Bal.DIG_ONE_IN != 0: continue
		D.pos = D.pos / D.v.size() + org
		D.tri = D.v.map(func(t: Vector2i): return pv.slice(t.x, t.y))      # per il contorno
		digs.append(D)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = faces
	arr[Mesh.ARRAY_NORMAL] = fn
	arr[Mesh.ARRAY_COLOR] = fc
	arr[Mesh.ARRAY_CUSTOM0] = mid
	var parr := []
	if not pv.is_empty():
		parr.resize(Mesh.ARRAY_MAX)
		parr[Mesh.ARRAY_VERTEX] = pv
		parr[Mesh.ARRAY_NORMAL] = pn
		parr[Mesh.ARRAY_COLOR] = pc
	return {"empty": false, "mask": mask, "arr": arr, "parr": parr, "warr": _water(g, k, org), "shape": shape, "lights": pr.lights, "digs": digs}

## Nastro d'acqua dei fiumi che passano nel blocco, appoggiato sul pavimento vero.
static func _water(g: CaveGen, k: Vector3i, org: Vector3) -> Array:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array()
	for key in g.river_points(k):
		var i := key >> 16
		var j := key & 0xffff
		var R: Dictionary = g.rivers[i]
		var p: PackedVector3Array = R.pts
		if CaveGen.cell(p[j]) != k: continue
		var q := PackedVector3Array()
		for o in 2:
			var a := p[maxi(j + o - 1, 0)]
			var b := p[mini(j + o + 1, p.size() - 1)]
			var s := Vector3(a.z - b.z, 0, b.x - a.x).normalized() * float(R.w) * 1.3
			var m := Vector3(p[j + o].x, g.river_y(i, j + o), p[j + o].z) - org
			q.append(m - s); q.append(m + s)
		var nn := (q[1] - q[0]).cross(q[2] - q[0]).normalized()
		if nn.y < 0.0: nn = -nn
		for t: int in [0, 1, 3, 0, 3, 2]:
			v.append(q[t]); n.append(nn); c.append(Color(0.9 if R.push else 0.35, clampf(minf(j + t / 2, p.size() - 1 - j - t / 2) / 3.0, 0.0, 1.0), 0))
			uv2.append(Vector2(t % 2, 0))
			uv.append(Vector2(float(t % 2) * float(R.w), (j + t / 2) * 2.0))
	if v.is_empty(): return []
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_COLOR] = c; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_TEX_UV2] = uv2
	return arr

static func _quad(idx: PackedInt32Array, a: int, b: int, c: int, e: int, fwd: bool) -> void:
	if fwd:
		idx.append(a); idx.append(b); idx.append(c); idx.append(a); idx.append(c); idx.append(e)
	else:
		idx.append(a); idx.append(c); idx.append(b); idx.append(a); idx.append(e); idx.append(c)

static func _props(g: CaveGen, k: Vector3i, org: Vector3, v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([g.seed_v, g.level, k.x, k.y, k.z])
	var out := {"spike": [], "cap": [], "rim": [], "lure": [], "red": [], "bone": [], "col": [], "lights": [], "digs": []}
	var bio := g.biome_at(org.y)
	var fung := g._n3.get_noise_3dv(org * 1.7 + Vector3(500, 0, 0)) > 0.12
	for t in mini(70, v.size() / 8):
		var i := rng.randi_range(0, v.size() - 1)
		var p := v[i]; var nn := n[i]
		var r := rng.randf()
		var yaw := Basis(Vector3.UP, rng.randf() * TAU)
		if nn.y < -0.72 and r < 0.5:
			var h := rng.randf_range(0.5, 2.8)
			var w := rng.randf_range(0.25, 0.65)
			out.spike.append(Transform3D(Basis(Vector3.RIGHT, PI) * yaw * Basis.from_scale(Vector3(w, h, w)), p + Vector3.UP * 0.25))
			out.col.append(c[i])
		elif nn.y > 0.78:
			if r < 0.10:
				var h := rng.randf_range(0.3, 1.1)
				out.spike.append(Transform3D(yaw * Basis.from_scale(Vector3(0.6, h, 0.6)), p + Vector3.DOWN * 0.15))
				out.col.append(c[i])
			elif r < 0.16 and fung and bio != 3:
				for j in rng.randi_range(2, 6):
					var o := Vector3(rng.randf_range(-0.7, 0.7), 0, rng.randf_range(-0.7, 0.7))
					var sc := rng.randf_range(0.12, 0.36)
					var q := p + o
					q.y += clampf(-g.sdf(org + q) * -1.0, -0.4, 0.4) - 0.04
					out.cap.append(Transform3D(yaw * Basis.from_scale(Vector3.ONE * sc), q))
				if out.lights.is_empty():
					out.lights.append([p + nn * 0.6, Color(0.12, 0.32, 1.0)])
			elif r < 0.5 and bio == 3:
				# stessa forma e misura di quelli blu, solo rossi
				for j in rng.randi_range(2, 6):
					var o := Vector3(rng.randf_range(-0.7, 0.7), 0, rng.randf_range(-0.7, 0.7))
					var q := p + o
					q.y += clampf(g.sdf(org + q), -0.4, 0.4) - 0.04
					out.red.append(Transform3D(yaw * Basis.from_scale(Vector3.ONE * rng.randf_range(0.12, 0.36)), q))
				if out.lights.is_empty():
					out.lights.append([p + nn * 0.6, Color(0.9, 0.08, 0.04)])
			elif r > 0.93:
				for j in rng.randi_range(2, 5):
					var o := Vector3(rng.randf_range(-0.5, 0.5), 0.04, rng.randf_range(-0.5, 0.5))
					out.bone.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.25, 0.6)), p + o))
	_trash(g, k, org, v, n, rng, out)
	# la traccia: ciuffi di funghi blu sul pavimento delle discese sicure (RNG a parte)
	var tr := RandomNumberGenerator.new()
	tr.seed = hash([g.seed_v, k, "traccia"])
	var every := 0
	for up in 2:
		for q in g.trail_of(k + Vector3i(0, up, 0)):
			var a := tr.randf() * TAU
			var f := g.drop(q + Vector3(cos(a), 0, sin(a)) * tr.randf_range(0.2, 1.3), 12.0)
			if CaveGen.cell(f) != k: continue
			for j in tr.randi_range(3, 6):
				var o := f + Vector3(tr.randf_range(-0.45, 0.45), 0.3, tr.randf_range(-0.45, 0.45))
				for z in 4: o.y += clampf(g.sdf(o) * 0.85, -0.5, 0.5)
				if absf(g.sdf(o)) > 0.15: continue
				out.cap.append(Transform3D(Basis(Vector3.UP, tr.randf() * TAU) * Basis.from_scale(Vector3.ONE * tr.randf_range(0.12, 0.34)), o - org + Vector3.DOWN * 0.04))
			if every % 2 == 0: out.lights.append([f - org + Vector3.UP * 0.7, Color(0.12, 0.32, 1.0)])
			every += 1
	# orli dei buchi (funghi pallidi) e nicchie da scalare (funghi ambrati)
	var shown := {}
	for up in 2:
		for m in g.marks.get(k + Vector3i(0, up, 0), []):
			var f := g.drop(m[0], 4.0)
			if f.distance_to(m[0]) > 3.6 or CaveGen.cell(f) != k: continue
			for j in 2:
				var o := f + Vector3(tr.randf_range(-0.3, 0.3), 0.2, tr.randf_range(-0.3, 0.3))
				for z in 4: o.y += clampf(g.sdf(o) * 0.85, -0.5, 0.5)
				if absf(g.sdf(o)) > 0.15: continue
				out["rim" if m[1] == 1 else "lure"].append(Transform3D(Basis(Vector3.UP, tr.randf() * TAU) * Basis.from_scale(Vector3.ONE * tr.randf_range(0.14, 0.3)), o - org + Vector3.DOWN * 0.04))
			if not shown.has(m[1]):
				shown[m[1]] = true
				out.lights.append([f - org + Vector3.UP * 0.7, Color(0.7, 0.72, 0.85) if m[1] == 1 else Color(1.0, 0.45, 0.08)])
	return out

const TRASH_KINDS := ["can", "can", "bottle", "bottle", "carton", "plank", "plank", "bag", "bag", "sheet", "tire", "drum"]
const TRASH_COL := {
	"can": [Color(0.45, 0.12, 0.08), Color(0.45, 0.44, 0.42), Color(0.12, 0.25, 0.32), Color(0.35, 0.18, 0.08)],
	"bottle": [Color(0.08, 0.18, 0.09), Color(0.22, 0.13, 0.05), Color(0.35, 0.40, 0.38)],
	"carton": [Color(0.32, 0.23, 0.14), Color(0.24, 0.18, 0.12)],
	"plank": [Color(0.24, 0.17, 0.11), Color(0.32, 0.26, 0.20)],
	"bag": [Color(0.03, 0.03, 0.035), Color(0.045, 0.045, 0.05), Color(0.30, 0.29, 0.26)],
	"sheet": [Color(0.32, 0.15, 0.08), Color(0.30, 0.31, 0.32), Color(0.16, 0.26, 0.29)],
	"tire": [Color(0.03, 0.03, 0.03)],
	"drum": [Color(0.34, 0.13, 0.06), Color(0.12, 0.19, 0.24), Color(0.36, 0.28, 0.07)]}
const TRASH_LIFT := {"can": 0.03, "bottle": 0.04, "carton": 0.12, "plank": 0.03, "bag": -0.06, "sheet": 0.05, "tire": 0.06, "drum": -0.03}

## Rifiuti: qualcosa ovunque, e cumuli dove il rumore e' alto o attorno ai ristori.
static func _trash(g: CaveGen, k: Vector3i, org: Vector3, v: PackedVector3Array, n: PackedVector3Array, rng: RandomNumberGenerator, out: Dictionary) -> void:
	var floors := PackedInt32Array()
	for i in v.size():
		if n[i].y > 0.76: floors.append(i)
	if floors.size() < 6: return
	var dens := smoothstep(-0.25, 0.45, g._n3.get_noise_3dv(org * 1.3 + Vector3(-900, 0, 300)))
	var spots := []
	for r in g.rests:
		if CaveGen.cell(r.pos) == k: spots.append([r.pos - org, 1.3, 3.4, 34])
	for h in g.heaps:
		if CaveGen.cell(h) == k: spots.append([h - org, 0.0, 2.6, 70])
	for i in g.piles.size():
		if CaveGen.cell(g.piles[i]) == k: spots.append([g.piles[i] - org, 0.0, 1.5, 40, i])
	for j in int(round((1.0 + dens * 5.0) * Bal.TRASH * minf(1.0, floors.size() / 60.0) + rng.randf() * 0.6)):
		spots.append([v[floors[rng.randi() % floors.size()]], 0.0, rng.randf_range(0.7, 2.2), rng.randi_range(5, 10 + int(dens * 14))])
	for z in spots.size():
		var s: Array = spots[z]
		# il numero dipende solo da blocco e ordine: uguale su ogni PC
		out.digs.append({"id": Bal.DIG + ((((k.x + 512) << 10 | (k.y + 512)) << 10 | (k.z + 512)) << 6 | z), "pos": Vector3.ZERO, "r": clampf(s[2] * 0.7, 0.6, 1.2), "pile": s[4] if s.size() > 4 else -1, "rest": s[1] > 0.0, "v": []})
		for j in s[3]:
			var a := rng.randf() * TAU
			var d := lerpf(s[1], s[2], pow(rng.randf(), 0.8 if s[1] > 0.0 else 1.5))
			var p: Vector3 = s[0] + Vector3(cos(a) * d, 0.5, sin(a) * d)
			# appoggia sul pavimento
			var ok := false
			for q in 7:
				var sd := g.sdf(org + p)
				if absf(sd) < 0.05: ok = true; break
				p.y += clampf(sd * 0.85, -0.6, 0.6)
			if not ok: continue
			var kind: String = TRASH_KINDS[rng.randi() % TRASH_KINDS.size()]
			if (kind == "drum" or kind == "tire") and rng.randf() < 0.55: kind = "can"
			var nn := g.normal(org + p)
			if nn.y < 0.6: continue
			var b := Basis(Quaternion(Vector3.UP, nn)) * Basis(Vector3.UP, rng.randf() * TAU)
			if kind in ["can", "bottle"] and rng.randf() < 0.85: b = b * Basis(Vector3.RIGHT, PI / 2)
			elif kind == "drum" and rng.randf() < 0.5: b = b * Basis(Vector3.RIGHT, PI / 2); p += nn * 0.26
			else: b = b * Basis(Vector3.RIGHT, rng.randf_range(-0.16, 0.16))
			var pile: float = (1.0 - d / s[2]) * (1.5 if s[3] == 70 else (0.7 if s[3] == 40 else 0.22)) if s[1] == 0.0 else 0.0
			var sc := rng.randf_range(0.8, 1.25)
			var cl: Array = TRASH_COL[kind]
			var c: Color = cl[rng.randi() % cl.size()]
			if not out.has(kind): out[kind] = []; out[kind + "_c"] = []; out[kind + "_s"] = []
			out[kind].append(Transform3D(b * Basis.from_scale(Vector3(sc, sc, sc)), p + nn * (TRASH_LIFT[kind] + pile * rng.randf())))
			out[kind + "_s"].append(z)
			out[kind + "_c"].append(c.darkened(rng.randf() * 0.4))

func _attach(r: Dictionary) -> void:
	var k: Vector3i = r.key
	_pending.erase(k)
	masks[k] = r.mask
	if r.empty:
		chunks[k] = null
		return
	var root := StaticBody3D.new()
	root.collision_layer = 1
	root.collision_mask = 0
	root.position = Vector3(k) * CaveGen.CELL
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r.arr, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = rock_mat
	root.add_child(mi)
	var cs := CollisionShape3D.new()
	cs.shape = r.shape
	root.add_child(cs)
	if not r.parr.is_empty():
		var pm := ArrayMesh.new()
		pm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r.parr)
		var pi := MeshInstance3D.new()
		pi.mesh = pm
		pi.material_override = prop_mat
		pi.visibility_range_end = 64.0
		pi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if quality > 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(pi)
		if not r.digs.is_empty():
			digs[k] = r.digs
			for D in r.digs:
				D.mesh = pm
				if Net.opened.has(D.id): clear_dig(D.id)
	if not r.warr.is_empty():
		var wm := ArrayMesh.new()
		wm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r.warr)
		var wi := MeshInstance3D.new()
		wi.mesh = wm
		wi.material_override = water_mat
		wi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(wi)
	for l in r.lights:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.light_color = l[1]
		o.light_energy = 0.55
		o.omni_range = 6.5
		o.distance_fade_enabled = true
		o.distance_fade_begin = 30.0
		root.add_child(o)
	root.visible = not _announced
	add_child(root)
	chunks[k] = root

## Toglie dalla vista una parte del cumulo, o tutto: i suoi vertici finiscono in un punto solo, senza rifare la mesh.
func clear_dig(id: int, part := 1.0) -> void:
	var c := (id - Bal.DIG) >> 6
	for D in digs.get(Vector3i((c >> 20) - 512, (c >> 10 & 1023) - 512, (c & 1023) - 512), []):
		if D.id != id: continue
		D.gone = part
		for j in ceili(D.v.size() * part):
			var t: Vector2i = D.v[j]
			var z := PackedByteArray()
			z.resize((t.y - t.x) * 12)
			D.mesh.surface_update_vertex_region(0, t.x * 12, z)

## Il cumulo che corrisponde a un mucchio da frugare, 0 se non c'e'.
func pile_dig(i: int) -> int:
	for D in digs.get(CaveGen.cell(gen.piles[i]), []):
		if D.pile == i and not Net.opened.has(D.id): return D.id
	return 0

const DIRS := [Vector3i(-1, 0, 0), Vector3i(1, 0, 0), Vector3i(0, -1, 0), Vector3i(0, 1, 0), Vector3i(0, 0, -1), Vector3i(0, 0, 1)]

## Disegna solo i blocchi raggiungibili "a vista": dalla camera si passa di blocco in blocco
## attraverso le facce aperte, senza mai tornare indietro. Cio' che sta dietro la roccia sparisce.
func _visibility() -> void:
	if not _announced:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var c := CaveGen.cell(cam.global_position)
	var seen := {c: true}
	var q: Array = [[c, 0]]
	var i := 0
	while i < q.size():
		var k: Vector3i = q[i][0]
		var went: int = q[i][1]
		i += 1
		if not masks.has(k):
			if i > 1: continue
		var m: int = masks.get(k, 63)
		for d in 6:
			if (i > 1 and not (m & (1 << d))) or (went & (1 << (d ^ 1))):
				continue
			var t: Vector3i = k + DIRS[d]
			if not seen.has(t):
				seen[t] = true
				q.append([t, went | (1 << d)])
	for k in chunks:
		var n: Node3D = chunks[k]
		if n:
			var v := seen.has(k)
			if n.visible != v:
				n.visible = v
