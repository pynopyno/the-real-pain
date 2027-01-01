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
var statue_mat: ShaderMaterial
var homes := {}           ## numero della casa -> nodo (null = la sta disegnando un altro filo)
var statues := {}         ## numero della statua -> nodo, solo quelle vicine
var water_mat: ShaderMaterial
var digs := {}             ## blocco -> cio' che si rompe: {id, kind, name, snd, hp, pos, r, pile, loot, tint, v: tratti di vertici, mesh}
var masks := {}            # facce del blocco attraversate da aria
var _vis_t := 0.0
var _announced := false
var quality := 1
var _tasks: Array[int] = []

func _ready() -> void:
	rock_mat = ShaderMaterial.new()
	rock_mat.shader = load("res://shaders/rock.gdshader")
	rock_mat.set_shader_parameter("strata", preload("res://assets/strati/pietra.res"))
	rock_mat.set_shader_parameter("relief", preload("res://assets/strati/rilievo.res"))
	statue_mat = rock_mat.duplicate()
	statue_mat.set_shader_parameter("ground", 0.0)
	statue_mat.set_shader_parameter("dark", 1.0)
	prop_mat = ShaderMaterial.new()
	prop_mat.shader = load("res://shaders/prop.gdshader")
	Patina.bank(prop_mat)
	prop_mat.set_shader_parameter("rock",preload("res://assets/strati/pietra.res"))
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://shaders/water.gdshader")
	water_mat.set_shader_parameter("tex", load("res://assets/tex/rock.png"))
	if PD.is_empty():
		_bake("spike", _lathe([.50,.42,.335,.325,.28,.198,.155,.091,.014], 1., 14,.024))
		_bake("cap", _lathe([.05,.05,.083,.4,.37,.31,.214,.02], 1.,16,.021))
		_bake("bone", _lathe([0.07, 0.035, 0.035, 0.08, 0.02], 1.0, 5))
		_bake("twig", _lathe([0.022, 0.014, 0.008], 0.42, 4))
		_bake("stem", _lathe([0.012, 0.008], 0.31, 4))
		_bake("bloom", _lathe([0.012, 0.075, 0.095, 0.02], 0.10, 5))
		_bake("rag", ViewModel.box(Vector3(0.17, 0.14, 0.012)))
		_bake("leaves", _lump(0.24, 0.20, 6, 11))
		_bake("moss", _lump(0.28, 0.07, 6, 5))
		for i in 3: _bake("pebble%d" % i, _lump(0.10, 0.075, 7, 21 + i))
		_bake("tuft", _tuft())
		for i in ROCKS:
			_bake("rock%d" % i, _chisel(40 + i))
			_bake("solid%d" % i, _chisel(40 + i, true))
		for i in 6: _bake("cob%d" % i, _lump(1.0, 0.8, 8 if i < 3 else 7, 60 + i))      # sassi: un quarto dei triangoli di un masso
		# suppellettili delle case (Homes)
		_bake("jug", _lathe([0.07, 0.14, 0.17, 0.13, 0.055, 0.08, 0.01], 0.42, 16, 0.0))
		_bake("bowl", _lathe([0.05, 0.10, 0.13, 0.02], 0.07, 16, 0.0))
		_bake("basket", _lathe([0.13, 0.17, 0.18, 0.02], 0.24, 14, 0.0))
		_bake("pot", _lathe([0.09, 0.19, 0.23, 0.20, 0.22, 0.03], 0.32, 16, 0.0))
		_bake("stool", _lathe([0.20, 0.17, 0.18, 0.02], 0.38, 12, 0.008))
		for x: Array in [["beam", Vector3(0.10, 0.10, 0.5), 0.0], ["cloth", Vector3(0.46, 0.62, 0.015), -0.31], ["cord", Vector3(0.014, 1.0, 0.014), -0.5]]:
			var bm := ArrayMesh.new()
			var arr := ViewModel.box(x[1]).surface_get_arrays(0)
			var pv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for i in pv.size(): pv[i].y += x[2]
			arr[Mesh.ARRAY_VERTEX] = pv
			bm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			_bake(x[0], bm)
		Junk.bake()
	if _bugs == null: _bugs = _swarm()

static var _bugs: ArrayMesh
static func _swarm() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 9:
		for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_uv(q); st.set_uv2(Vector2(i + 1, 0)); st.add_vertex(Vector3.ZERO)
	return st.commit()

## Sasso, cuscino di muschio o chioma: mezza palla storta che poggia sull'origine.
func _lump(r: float, h: float, seg: int, sd: int) -> ArrayMesh:
	var g := RandomNumberGenerator.new()
	g.seed = sd
	var rings := []
	for i in 3:
		var a := []
		for j in seg:
			var x := (j + 0.5 * (i % 2)) * TAU / seg
			var q: float = r * [0.86, 1.0, 0.62][i] * g.randf_range(0.82, 1.12)
			a.append(Vector3(cos(x) * q, h * [-0.15, 0.38, 0.84][i] * g.randf_range(0.9, 1.1), sin(x) * q))
		rings.append(a)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for i in 2:
		for j in seg:
			var a: Vector3 = rings[i][j]; var b: Vector3 = rings[i][(j + 1) % seg]
			var c: Vector3 = rings[i + 1][(j + (1 if i % 2 else 0)) % seg]; var d: Vector3 = rings[i + 1][(j + 1 + (1 if i % 2 else 0)) % seg]
			if i % 2 == 0:
				for q: Vector3 in [a, b, c, b, d, c]: st.add_vertex(q)
			else:
				var c0: Vector3 = rings[i + 1][j]; var d0: Vector3 = rings[i + 1][(j + 1) % seg]
				for q: Vector3 in [a, b, d0, a, d0, c0]: st.add_vertex(q)
	for j in seg:
		for q: Vector3 in [rings[2][j], rings[2][(j + 1) % seg], Vector3(0, h, 0)]: st.add_vertex(q)
	st.generate_normals()
	return st.commit()

const ROCKS := 7

## Masso scheggiato: una sfera tagliata da piani a caso, a facce larghe. Raggio 1, un po' schiacciato.
static func _chisel(sd: int, proxy := false) -> ArrayMesh:
	var g := RandomNumberGenerator.new()
	g.seed = sd
	var cut := []
	for i in 9:
		var z := 1.0 - 2.0 * (i + 0.5) / 9.0
		var a := i * 2.4 + g.randf_range(-0.5, 0.5)
		cut.append([Vector3(cos(a) * sqrt(1.0 - z * z), z, sin(a) * sqrt(1.0 - z * z)), g.randf_range(0.55, 0.95)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var put := func(p: Vector3) -> Vector3:
		var d := p.normalized()
		var r := 1.15
		for c in cut:
			var k: float = d.dot(c[0])
			if k > 0.05: r = minf(r, c[1] / k)
		if not proxy:
			r *= 1.0 + 0.035 * sin(11.0 * d.x + sd) * cos(13.0 * d.y + 4.0 * d.z)
		return d * r * Vector3(1, 0.8, 1)
	var m := SphereMesh.new()
	m.radial_segments = 8 if proxy else 16
	m.rings = 4 if proxy else 9
	var s := m.get_mesh_arrays()
	for i: int in s[Mesh.ARRAY_INDEX]: st.add_vertex(put.call(s[Mesh.ARRAY_VERTEX][i]))
	st.generate_normals()
	return st.commit()

## Ciuffo d'erba alta: lame sottili che si piegano in fuori, visibili da tutti i lati.
func _tuft() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in 8:
		var a := i * 2.4
		var o := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-o.z, 0, o.x) * 0.016
		var h := 0.34 + 0.26 * fposmod(i * 0.618, 1.0)
		var r := o * 0.05
		var m := o * (0.07 + 0.04 * (i % 3)) + Vector3.UP * h * 0.6
		var t := o * (0.15 + 0.09 * (i % 3)) + Vector3.UP * h
		for q: Vector3 in [r - s, m - s * 0.8, m + s * 0.8, r - s, m + s * 0.8, r + s, m - s * 0.8, t, m + s * 0.8]: st.add_vertex(q)
		for q: Vector3 in [r - s, m + s * 0.8, m - s * 0.8, r - s, r + s, m + s * 0.8, m - s * 0.8, m + s * 0.8, t]: st.add_vertex(q)
	st.generate_normals()
	return st.commit()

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

func _lathe(prof: Array, h: float, seg: int, wob := 0.05) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := prof.size()
	for i in n - 1:
		for j in seg:
			var a0 := TAU * j / seg
			var a1 := TAU * (j + 1) / seg
			var y0 := h * i / (n - 1)
			var y1 := h * (i + 1) / (n - 1)
			var wob0 := sin(i * 2.1) * wob
			var wob1 := sin((i + 1) * 2.1) * wob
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
	for i in statues: statues[i].queue_free()
	statues.clear()
	for i in homes: if homes[i]: homes[i].queue_free()
	homes.clear()
	for i in coves: if coves[i]: coves[i].queue_free()
	coves.clear()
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
	if gen._ki.has(k): for e: Array in gen._ki[k]: if coves.get(e[0]) == null and (e[3] as AABB).has_point(p): return false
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

func _housed(i: int, drawn: Array, me: int) -> void:
	if me != _gen_id or gen == null: return
	var h: Dictionary = gen.homes[i]
	var wall := statue_mat.duplicate() as ShaderMaterial
	# Coordinate dell'edificio per mantenere dritti i corsi anche nelle ali ruotate.
	wall.set_shader_parameter("ground", -1.0)
	wall.set_shader_parameter("cut", 0.06 if h.has("style") else 0.76 if h.seed % 3 else 0.34)
	wall.set_shader_parameter("temple", h.get("style", "") == "tempio")
	for vault in gen.vaults:
		if vault.home == i:
			wall.set_shader_parameter("seal", h.inv * (vault.pos - h.pos))
			wall.set_shader_parameter("seal_axis", h.inv * Vector3(sin(vault.yaw),0,cos(vault.yaw)))
			break
	homes[i] = Homes.node(h, drawn, wall, prop_mat)
	add_child(homes[i])

var coves := {}                ## indice -> nodo dell'insenatura, null mentre si costruisce
func _coved(i: int, arr: Array, me: int) -> void:
	if me != _gen_id or gen == null: return
	coves[i] = CaveGen.Insenature.node(arr, rock_mat, prop_mat, water_mat)
	add_child(coves[i])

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
	for i in gen.homes.size():
		var h: Dictionary = gen.homes[i]
		var far: float = focus.distance_to(h.pos)
		if far < 80.0 and not homes.has(i):
			homes[i] = null
			var me := _gen_id
			var tint := gen.tint(h.pos)
			_tasks.append(WorkerThreadPool.add_task(func(): _housed.call_deferred(i, Homes.draw(h, tint, _merge), me)))
			if _announced: break
		elif far > 100.0 and homes.get(i):
			homes[i].queue_free()
			homes.erase(i)
	for i in gen.coves.size():
		var far: float = gen.coves[i].box.get_center().distance_to(focus) - gen.coves[i].box.size.length() * 0.5
		if far < 45.0 and not coves.has(i):
			coves[i] = null
			var me := _gen_id
			var g := gen
			_tasks.append(WorkerThreadPool.add_task(func(): _coved.call_deferred(i, CaveGen.Insenature.draw(g, i, _merge), me)))
		elif far > 70.0 and coves.get(i):
			coves[i].queue_free()
			coves.erase(i)
	for i in gen.statues.size():
		var st: Dictionary = gen.statues[i]
		var far: float = focus.distance_to(st.pos + Vector3.UP * st.h * 0.5)
		if far < 85.0 and not statues.has(i):
			statues[i] = Statues.node(st, statue_mat)
			if st.h > 7.0:
				var foot := gen.drop(st.pos + (st.inv as Basis).inverse() * Vector3(0, 0, Statues.SHAPE[st.kind][0].z * st.h + 0.7) + Vector3.UP * 1.5, 6.0)
				for j in 8: foot.y -= clampf(-gen.sdf(foot), 0.0, 0.08)      # drop() si ferma un palmo sopra
				Statues.candles(statues[i], foot - st.pos, st, i)
			add_child(statues[i])
			if _announced: break      # una per volta, o si sente
		elif far > 105.0 and statues.has(i):
			statues[i].queue_free()
			statues.erase(i)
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
		var a := g.bare(p + Vector3(0.6, -0.6, -0.6))
		var b := g.bare(p + Vector3(-0.6, -0.6, 0.6))
		var e := g.bare(p + Vector3(-0.6, 0.6, -0.6))
		var f := g.bare(p + Vector3(0.6, 0.6, 0.6))
		var v := -(Vector3(1, -1, -1) * a + Vector3(-1, -1, 1) * b + Vector3(-1, 1, -1) * e + Vector3(1, 1, 1) * f)
		if v.length_squared() < 1e-8: break
		n = v.normalized()
		p += n * clampf((a + b + e + f) * 0.25, -2.5, 2.5)
	return [seed_p, p, n]

## Quota locale della corsia, compreso il raccordo con la piazza. INF fuori dall'area.
static func _su_pendio(g: CaveGen, v: Vector3) -> float:
	if g.borghi.is_empty(): return INF
	for i: int in g._ci.get(g.cell(v),g._none):
		var via: Dictionary = g.corsie[i]
		var loc: Vector3 = (via.b as Basis).transposed()*(v-(via.a as Vector3))
		if absf(loc.x)>2.10 or loc.z< -1.2 or loc.z>via.l+0.5: continue
		var y: float=via.a.y-0.085+via.dy*clampf((loc.z-via.p)/(via.fine-via.p),0.0,1.0)
		if absf(y-v.y)<4.4: return y
	for i: int in g._hi.get(g.cell(v),g._none):
		var h: Dictionary = g.homes[i]
		if not h.has("pendio"): continue
		var q: Vector3 = (h.inv as Basis)*(v-(h.pos as Vector3)) - (h.pendio as Vector3)
		if q.y < -4.5 or q.y > 4.5: continue
		if absf(q.x)<2.32 and q.z>=-4.0 and q.z<=10.25:
			return h.pos.y + lerpf(h.piano.x,h.piano.y,clampf(q.z/h.piano.z,0.0,1.0))
		if q.z>=-4.0 and q.z<5.7 and absf(q.x+h.pendio.x)<2.1: return h.pos.y+h.piano.x
		if absf(q.z+2.35)<1.65 and absf(q.x+h.pendio.x)<6.15: return h.pos.y+h.piano.x
	return INF

## Porta i vertici sulle facce piane e quelli di confine sullo spigolo.
static func _facets(g: CaveGen, org: Vector3, verts: PackedVector3Array, norms: PackedVector3Array, doors: Array) -> void:
	var known := {}
	for i in verts.size():
		var v := org + verts[i]
		var n := norms[i]
		# Qui restano i triangoli originali di Surface Nets, senza pieghe sul piano pedonale.
		if n.y>0.22:
			var piano := _su_pendio(g,v)
			if piano!=INF:
				if absf(piano-v.y)<0.68: verts[i].y = piano-org.y
				continue
		var soft := 1.0      # attorno agli imbocchi delle insenature la roccia resta com'e': il collare deve combaciare
		if g.passo_continuo>0.0:
			# Il reticolo delle faccette è locale, quello di Surface Nets è condiviso.
			soft = smoothstep(1.25,4.0,minf(absf(v.y),absf(v.y+g.passo_continuo)))
			if n.y>0.42: soft*=0.12
		for q: Vector3 in doors: soft = minf(soft, smoothstep(1.8, 3.4, q.distance_to(v)))
		if soft <= 0.0: continue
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
		if edge: v += t * (e / t.length_squared() * soft)
		var m := 0.0
		var na: Vector3 = a[2]
		var nb: Vector3 = b[2]
		if n.dot(na) > 0.55: m = (a[1] - v).dot(na) / n.dot(na)
		if edge and n.dot(nb) > 0.55: m = (m + (b[1] - v).dot(nb) / n.dot(nb)) * 0.5
		verts[i] = v + n * clampf(m, -0.35, 0.18) * soft - org

## Spezza solo i lati lunghi. La soglia quantizzata dipende dai due estremi,
## anche tra chunk. La correzione di curvatura resta sotto 4 cm e svanisce sul piano.
static func _refine(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, uv: PackedVector2Array, idx: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	var cache := {}
	var mids := [-1, -1, -1]
	for j in range(0, idx.size(), 3):
		var num := 0
		var start := 0
		for e in 3:
			var a := idx[j + e]
			var b := idx[j + (e + 1) % 3]
			var key := mini(a,b) * 65536 + maxi(a,b)
			if not cache.has(key):
				var d := v[b] - v[a]
				var m := -1
				if roundi(d.length_squared() * 100.0) > 160:
					m = v.size()
					var normal := n[a].lerp(n[b], 0.5).normalized()
					var h := clampf(d.dot(n[b] - n[a]) * 0.09, -0.038, 0.038)
					v.append((v[a] + v[b]) * 0.5 + normal * h * (1.0 - smoothstep(0.35, 0.75, normal.y)))
					n.append(normal)
					c.append(c[a].lerp(c[b], 0.5))
					uv.append(uv[a].lerp(uv[b], 0.5))
				cache[key] = m
			mids[e] = cache[key]
			if mids[e] >= 0: num += 1
		if num == 1: start = 0 if mids[0] >= 0 else (1 if mids[1] >= 0 else 2)
		if num == 2: start = (mids.find(-1) + 1) % 3
		var a := idx[j + start]
		var b := idx[j + (start + 1) % 3]
		var d := idx[j + (start + 2) % 3]
		var x: int = mids[start]
		var y: int = mids[(start + 1) % 3]
		var z: int = mids[(start + 2) % 3]
		match num:
			0: out.append_array([a,b,d])
			1: out.append_array([a,x,d, x,b,d])
			2: out.append_array([a,x,d, x,b,y, x,y,d])
			3: out.append_array([a,x,z, x,b,y, z,y,d, x,y,z])
	return out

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
					var tn := g.tint(org + p)
					var up: float = -(c + e + m + o - a - b - f - h)
					if up > -0.8:      # muschio: verde a chiazze su pavimenti e bordi
						var mo := green(g, org + p) * smoothstep(-0.8, 1.6, up) * 0.8
						if mo > 0.0: tn = Color(lerpf(tn.r, MOSS.r, mo), lerpf(tn.g, MOSS.g, mo), lerpf(tn.b, MOSS.b, mo), tn.a)
					cols.append(tn)
				i += 1
	var idx := PackedInt32Array()
	var mouths := g.coves.filter(func(c): return c.box.grow(4.0).intersects(AABB(org, Vector3.ONE * 16.0)))
	CaveGen.Insenature.sill(mouths, org, verts)
	_facets(g, org, verts, norms, CaveGen.Insenature.doors(mouths, AABB(org, Vector3.ONE * 16.0).grow(5.0)))
	for z in range(1, N + 1):
		for y in range(1, N + 1):
			i = 1 + y * S + z * 324
			for x in range(1, N + 1):
				var a := d[i] < 0.0
				if a != (d[i + 1] < 0.0):
					_quad(idx, verts, vid[i - S - 324], vid[i - 324], vid[i], vid[i - S], a)
				if a != (d[i + S] < 0.0):
					_quad(idx, verts, vid[i - 324 - 1], vid[i - 1], vid[i], vid[i - 324], a)
				if a != (d[i + 324] < 0.0):
					_quad(idx, verts, vid[i - 1 - S], vid[i - S], vid[i], vid[i - 1], a)
				i += 1
	if not mouths.is_empty(): idx = CaveGen.Insenature.open(g, mouths, org, verts, norms, cols, idx)
	if idx.is_empty():
		return {"empty": true, "mask": mask}
	# ogni triangolo ha i suoi vertici: normale piatta
	var faces := PackedVector3Array()
	var fn := PackedVector3Array()
	var tot := idx.size()
	faces.resize(tot); fn.resize(tot)
	for j in range(0, tot, 3):
		var ia := idx[j]; var ib := idx[j + 1]; var ic := idx[j + 2]
		var va := verts[ia]; var vb := verts[ib]; var vc := verts[ic]
		var cr := (vc - va).cross(vb - va)
		var area := cr.length()
		var nf := cr / area if area > 1e-5 else norms[ia]
		faces[j] = va; faces[j + 1] = vb; faces[j + 2] = vc
		fn[j] = nf; fn[j + 1] = nf; fn[j + 2] = nf
	# dettagli fusi in due sole mesh: roccia (con stalattiti) e oggetti
	var pr := _props(g, k, org, verts, norms, cols, Ground.new(faces, fn))
	if not mouths.is_empty():
		for j in range(pr.spike.size() - 1, -1, -1):
			if CaveGen.Insenature.at_mouth(mouths, org + (pr.spike[j] as Transform3D).origin, 2.8): pr.spike.remove_at(j); pr.col.remove_at(j)
		# e niente oggetti, ossa o ciottoli: starebbero sospesi sul foro o nasconderebbero l'imbocco
		var clear := func(t: Transform3D) -> bool: return not CaveGen.Insenature.at_mouth(mouths, org + t.origin, 2.6)
		for w: String in ["cap", "rim", "red", "bone"]: pr[w] = pr[w].filter(clear)
		for w: String in ["junk", "plant"]: pr[w] = pr[w].filter(func(x): return clear.call(x[2]))
	# pietre staccate ai piedi delle pareti: le piu' grosse sono solide, le altre solo da vedere
	var loose := _scree(g, k, org, verts, norms, cols, pr)
	if not mouths.is_empty(): loose = loose.filter(func(x): return not CaveGen.Insenature.at_mouth(mouths, org + (x[1] as Transform3D).origin, 2.8))      # un sasso non tappa l'imbocco
	# La fisica conserva la triangolazione originale e i proxy degli ostacoli.
	for x in loose:
		if x[3]:
			var proxy: Array = PD[x[0].replace("rock", "solid")]
			faces.append_array(x[1] * proxy[0])
	# massi di copertura: si vede e si urta la stessa forma
	var blocks := []
	for j: int in g._bi.get(k, g._none):
		var B: Dictionary = g.boulders[j]
		if CaveGen.cell(B.pos) != k: continue
		var at := Transform3D(Basis(), B.pos - org)
		faces.append_array(at * Massi.faces(B))
		blocks.append([at * Massi.skin(B), g.tint(B.pos)])
		# pietre cadute tutt'attorno: solo da vedere
		var rb := RandomNumberGenerator.new()
		rb.seed = hash([g.seed_v, k, j, "schegge"])
		for q in rb.randi_range(4, 8):
			var sm := rb.randf_range(0.1, 0.34)
			var w: Vector3 = at.origin + Vector3.FORWARD.rotated(Vector3.UP, rb.randf() * TAU) * (B.r * rb.randf_range(0.8, 1.15) + sm * 0.3) + Vector3.UP * 0.1
			for z in 4: w.y += clampf(g.bare(org + w), -0.6, 0.6)
			if absf(g.bare(org + w)) > 0.2: continue
			var tone := rb.randf_range(0.85, 1.1)
			var tn := g.tint(B.pos)
			loose.append(["rock%d" % (rb.randi() % ROCKS), Transform3D(Basis(Vector3.UP, rb.randf() * TAU) * Basis.from_scale(Vector3(1.1, 0.8, 0.9) * sm), w), Color(tn.r * tone, tn.g * tone, tn.b * tone, tn.a), false])
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var zones := PackedVector2Array()
	var approaches := []
	for town in g.borghi:
		var center: Vector3 = town.centro
		var end: Vector3 = town.innesto
		if Geometry3D.get_closest_point_to_segment(org + Vector3.ONE*8, center, end).distance_to(org + Vector3.ONE*8) < 20.0 + town.raggio:
			approaches.append(town)
	for j in verts.size():
		var p := org + verts[j]
		var cut := 1.0 if g.home_near(p, 1.6) else 0.0
		for town in approaches:
			var near := Geometry3D.get_closest_point_to_segment(p, town.centro, town.innesto)
			var dist := minf(near.distance_to(p) - 2.6, p.distance_to(town.centro) - town.raggio)
			cut = maxf(cut, 1.0 - smoothstep(0.0, 2.3, dist))
		zones.append(Vector2(cut, 0))
	var indices := _refine(verts, norms, cols, zones, idx)
	var offset := verts.size()
	for x in loose: _merge(x[0], x[1], x[2], verts, norms, cols)
	for j in pr.spike.size():
		_merge("spike", pr.spike[j], pr.col[j], verts, norms, cols)
	for x in blocks:
		for j in range(0, x[0].size(), 3):
			var nb: Vector3 = (x[0][j + 2] - x[0][j]).cross(x[0][j + 1] - x[0][j]).normalized()
			for q in 3:
				verts.append(x[0][j + q]); norms.append(nb); cols.append(x[1])
	for j in range(offset, verts.size()):
		indices.append(j)
		norms[j] = norms[j].normalized()
		zones.append(Vector2(0, 1))
	var pv := PackedVector3Array(); var pn := PackedVector3Array(); var pc := PackedColorArray()
	var glow: Color = CaveGen.GLOW[g.epoch(org.y + 8.0)]
	for t in pr.cap: _merge("cap", t, glow, pv, pn, pc)
	for t in pr.rim: _merge("cap", t, Color(0.32, 0.60, 0.50, 0.70), pv, pn, pc)
	for t in pr.lure: _merge("cap", t, Color(0.46, 0.22, 0.05, 0.95), pv, pn, pc)
	for t in pr.red: _merge("cap", t, Color(0.26, 0.035, 0.025, 0.72), pv, pn, pc)
	for t in pr.bone: _merge("bone", t, Color(0.72, 0.66, 0.52, 0.0), pv, pn, pc)
	for x in pr.junk:
		var jd: Array = Junk.PD[x[0]]
		var from := pv.size()
		var t: Transform3D = x[2]
		pv.append_array(t * jd[0])
		pn.append_array(Transform3D(t.basis.orthonormalized(), Vector3.ZERO) * jd[1])
		pc.append_array(jd[2][x[1]])
		pr.digs[x[3]].v.append(Vector2i(from, pv.size()))
		pr.digs[x[3]].tint = jd[2][x[1]][0]
	var tags := PackedVector2Array()
	tags.resize(pv.size())
	for x in pr.plant:
		var from := pv.size()
		var pcol: Color = x[1]
		_merge(x[0], x[2], Color(pcol, 0.0) if pcol.a == 1.0 else pcol, pv, pn, pc)      # alfa piena = colore scritto senza luce propria
		var kind: String = x[0]
		var tag := Vector2(1,0) if kind.begins_with("cob") or kind.begins_with("pebble") else Vector2(0, {"twig":1,"rag":4,"cap":5,"moss":9,"leaves":9,"tuft":9}.get(kind,0))
		tags.resize(pv.size())
		for j in range(from,pv.size()): tags[j]=tag
		if x[3] >= 0: pr.digs[x[3]].v.append(Vector2i(from, pv.size()))
	for x in pr.pool:
		for i0 in 9:
			for q: Vector3 in [x[0], x[1][i0], x[1][(i0 + 1) % 9]]:
				pv.append(q); pn.append(Vector3.UP); pc.append(Color(0.04, 0.42, 0.17, 0.9))
	var digs := []
	for D in pr.digs:
		if D.v.is_empty(): continue
		D.pos += org
		# un punto per ogni pezzo: si colpisce cio' che si vede, non un cerchio attorno al centro
		D.pts = PackedVector3Array()
		for t: Vector2i in D.v:
			var box := AABB(pv[t.x], Vector3.ZERO)
			for u in range(t.x, t.y): box = box.expand(pv[u])
			D.pts.append(org + box.get_center())
			D.pr = maxf(D.get("pr", 0.24), minf(box.size.length() * 0.5, 0.6))
		if D.kind == "heap":      # il centro vero, per contorno e distanze
			var cen := Vector3.ZERO
			for q: Vector3 in D.pts: cen += q
			D.pos = cen / D.pts.size()
		D.loot = not D.rest and (D.pile >= 0 or Junk.lucky(g, D.id, D.kind))
		if D.loot: D.tri = D.v.map(func(t: Vector2i): return pv.slice(t.x, t.y))      # per il contorno
		digs.append(D)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_TEX_UV] = zones
	arr[Mesh.ARRAY_INDEX] = indices
	var parr := []
	if not pv.is_empty():
		parr.resize(Mesh.ARRAY_MAX)
		parr[Mesh.ARRAY_VERTEX] = pv
		parr[Mesh.ARRAY_NORMAL] = pn
		parr[Mesh.ARRAY_COLOR] = pc
		tags.resize(pv.size())
		parr[Mesh.ARRAY_TEX_UV] = tags
	return {"empty": false, "mask": mask, "arr": arr, "parr": parr, "shape": shape, "lights": pr.lights, "digs": digs, "bugs": pr.bugs}

## Il quadrato si taglia sulla diagonale che piega di meno: gli spigoli cadono dove la roccia gira davvero.
static func _quad(idx: PackedInt32Array, p: PackedVector3Array, a: int, b: int, c: int, e: int, fwd: bool) -> void:
	var ac := p[c] - p[a]
	var ab := p[b] - p[a]
	var ae := p[e] - p[a]
	var be := ae - ab
	var bc := ac - ab
	var m := ab.cross(ac)
	# quasi piano: una diagonale vale l'altra, e il conto lungo si salta
	if absf(ae.dot(m)) > 0.06 and m.normalized().dot(ac.cross(ae).normalized()) < ab.cross(ae).normalized().dot(bc.cross(be).normalized()) - 0.002:
		var t := a
		a = b; b = c; c = e; e = t
	if fwd:
		idx.append(a); idx.append(b); idx.append(c); idx.append(a); idx.append(c); idx.append(e)
	else:
		idx.append(a); idx.append(c); idx.append(b); idx.append(a); idx.append(e); idx.append(c)

## Frane di massi scheggiati dove il pavimento incontra la parete: [modello, posa, colore, solido]. RNG a parte.
static func _scree(g: CaveGen, k: Vector3i, org: Vector3, v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, pr: Dictionary) -> Array:
	var out := []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([g.seed_v, g.level, k, "frana"])
	var foot := PackedInt32Array()
	for i in v.size():
		if n[i].y > 0.6 and n[i].y < 0.93 and not g.gate_near(org + v[i], 1.2): foot.append(i)
	if foot.size() < 5: return out
	var road := g.trail_of(k) + g.trail_of(k + Vector3i.UP)
	for t in mini(12, 3 + foot.size() / 9):
		var i := foot[rng.randi() % foot.size()]
		var p := v[i]
		var big := rng.randf_range(0.28, 0.8)
		var many := rng.randi_range(2, 6)
		var sd := g.sdf(org + p + Vector3.UP * 0.9)
		if sd > -0.05 or sd < -1.3: continue
		var wall := g.normal(org + p + Vector3.UP * 0.9, 0.6)
		var out_dir := Vector3(wall.x, 0, wall.z).normalized()
		var wide := g.sdf(org + p + Vector3.UP * 1.2 + out_dir * 1.8) < -1.3      # nelle strettoie niente di solido
		for j in many:
			var r := big if j == 0 else big * rng.randf_range(0.18, 0.6)
			var a := rng.randf() * TAU
			var q := p + (Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.5, 1.6) * (big + 0.3) if j > 0 else Vector3.ZERO)
			var b := Basis(Vector3(cos(a), 0, sin(a)), rng.randf_range(-0.5, 0.5)) * Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(rng.randf_range(0.8, 1.25), rng.randf_range(0.65, 1.1), rng.randf_range(0.8, 1.25)) * r)
			var kind := "rock%d" % (rng.randi() % ROCKS)
			var tone := rng.randf_range(0.85, 1.12)
			if j > 0:
				for z in 3: q.y += clampf(g.bare(org + q + Vector3.UP * 0.02), -0.6, 0.6)
				if absf(g.bare(org + q)) > 0.2: continue
			var ok := true
			for o in road: ok = ok and Vector2(o.x - org.x - q.x, o.z - org.z - q.z).length() > r + 1.7
			for up in 2:
				for m in g.marks.get(k + Vector3i(0, up, 0), []): ok = ok and m[0].distance_to(org + q) > r + 1.4
			for D in pr.digs: ok = ok and (D.v.is_empty() and D.pos == Vector3.ZERO or D.pos.distance_to(q) > r * 1.2 + D.r)
			ok = ok and not g.home_near(org + q, r + 0.6) and not g.boulder_near(org + q, r + 0.5) and _su_pendio(g,org+q)==INF
			for list: Array in [g.caches, g.rests]:
				for o in list: ok = ok and o.pos.distance_squared_to(org + q) > 9.0
			if not ok or (org + q).distance_to(g.start_pos) < 4.0 or (org + q).distance_to(g.exit_pos) < 4.0: continue
			var col := c[i]
			out.append([kind, Transform3D(b, q + Vector3.UP * r * 0.18), Color(col.r * tone, col.g * tone, col.b * tone, col.a), wide and r > 0.32])
	return out

static func _props(g: CaveGen, k: Vector3i, org: Vector3, v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, gr: Ground) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([g.seed_v, g.level, k.x, k.y, k.z])
	var out := {"spike": [], "cap": [], "rim": [], "lure": [], "red": [], "bone": [], "col": [], "lights": [], "digs": [], "junk": [], "plant": [], "pool": [], "bugs": []}
	var bio := g.biome_at(org.y)
	var fung := g._n3.get_noise_3dv(org * 1.7 + Vector3(500, 0, 0)) > 0.12
	for t in mini(70, v.size() / 8):
		var i := rng.randi_range(0, v.size() - 1)
		var p := v[i]; var nn := n[i]
		var r := rng.randf()
		if g.gate_near(org + p, 0.8): continue
		if g.statue_near(org + p, 0.7): r = 0.9      # attorno alle statue niente
		var yaw := Basis(Vector3.UP, rng.randf() * TAU)
		if nn.y < -0.72 and r < 0.5:
			var h := rng.randf_range(0.5, 2.8)
			var w := rng.randf_range(0.25, 0.65)
			if _su_pendio(g,org+p)!=INF: continue
			out.spike.append(Transform3D(Basis(Vector3.RIGHT, PI) * yaw * Basis.from_scale(Vector3(w, h, w)), p + Vector3.UP * 0.25))
			out.col.append(c[i])
		elif nn.y > 0.78:
			if r < 0.10:
				var h := rng.randf_range(0.3, 1.1)
				out.spike.append(Transform3D(yaw * Basis.from_scale(Vector3(0.6, h, 0.6)), p + Vector3.DOWN * 0.15))
				out.col.append(c[i])
			elif r < 0.125 and fung and bio != 3:
				for j in rng.randi_range(1, 4):
					var sc := rng.randf_range(0.10, 0.26)
					var q := gr.at(p + Vector3(rng.randf_range(-0.7, 0.7), 0, rng.randf_range(-0.7, 0.7)))
					if not q.is_empty(): out.cap.append(Transform3D(yaw * Basis.from_scale(Vector3.ONE * sc), q[0] + Vector3.DOWN * 0.02))
				if out.lights.is_empty():
					out.lights.append([p + nn * 0.6, Color(0.10, 0.62, 0.62)])
			elif r < 0.26 and bio == 3:
				# stessa forma e misura di quelli blu, solo rossi
				for j in rng.randi_range(1, 4):
					var sc := rng.randf_range(0.10, 0.26)
					var q := gr.at(p + Vector3(rng.randf_range(-0.7, 0.7), 0, rng.randf_range(-0.7, 0.7)))
					if not q.is_empty(): out.red.append(Transform3D(yaw * Basis.from_scale(Vector3.ONE * sc), q[0] + Vector3.DOWN * 0.02))
				if out.lights.is_empty():
					out.lights.append([p + nn * 0.6, Color(0.70, 0.20, 0.15)])
			elif r > 0.93:
				for j in rng.randi_range(2, 5):
					var o := Vector3(rng.randf_range(-0.5, 0.5), 0.04, rng.randf_range(-0.5, 0.5))
					out.bone.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.25, 0.6)), p + o))
	var floors := PackedInt32Array()
	for i in v.size():
		if n[i].y > 0.76: floors.append(i)
	if not g._si.is_empty() or not g.homes.is_empty() or not g.gates.is_empty():      # niente oggetti infilati nelle basi delle statue
		var clear := PackedInt32Array()
		for i in floors:
			if not g.statue_near(org + v[i], 0.9) and not g.gate_near(org + v[i], 1.2): clear.append(i)
		floors = clear
	if floors.size() >= 6:
		_trash(g, k, org, gr, floors, v, rng, out)
		_plants(g, k, org, gr, floors, v, c, out)
	# la traccia: pochi funghi blu ai lati delle discese sicure, contro la parete e mai in mezzo alla strada (RNG a parte)
	var tr := RandomNumberGenerator.new()
	tr.seed = hash([g.seed_v, k, "traccia"])
	var every := 0
	for up in 2:
		for q in g.trail_of(k + Vector3i(0, up, 0)):
			var mid := g.drop(q, 12.0)
			var f := Vector3.INF
			var near := -9.0
			for j in 8:      # fra otto punti attorno, quello piu' vicino a una parete
				var a := (j + tr.randf()) * TAU / 8.0
				var w := gr.at(mid - org + Vector3(cos(a), 0, sin(a)) * tr.randf_range(1.5, 3.4), 1.6)
				if w.is_empty(): continue
				var sd := g.sdf(org + w[0] + Vector3.UP * 0.9)
				if sd <= near or sd >= -0.25: continue
				var road := false      # dove due discese si incrociano, nemmeno sulla linea dell'altra
				for o in g.trail_of(k) + g.trail_of(k + Vector3i.UP): road = road or Vector2(o.x - org.x - w[0].x, o.z - org.z - w[0].z).length() < 1.4
				if not road: near = sd; f = w[0]
			if f == Vector3.INF: continue
			for j in tr.randi_range(1, 3):
				var w := gr.at(f + Vector3(tr.randf_range(-0.3, 0.3), 0, tr.randf_range(-0.3, 0.3)))
				if not w.is_empty(): out.cap.append(Transform3D(Basis(Vector3.UP, tr.randf() * TAU) * Basis.from_scale(Vector3.ONE * tr.randf_range(0.10, 0.22)), w[0] + Vector3.DOWN * 0.02))
			if every % 2 == 0: out.lights.append([f + Vector3.UP * 0.5, Color(0.10, 0.62, 0.62), 0.32, 4.5])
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
				out.lights.append([f - org + Vector3.UP * 0.7, Color(0.52, 0.74, 0.62) if m[1] == 1 else Color(0.80, 0.46, 0.18)])
	return out

## Pavimento vero del blocco, triangolo per triangolo: quello che si vede, non la distanza calcolata (le facce piane se ne scostano).
class Ground:
	var f: PackedVector3Array
	var n: PackedVector3Array
	var grid := {}
	func _init(faces: PackedVector3Array, fn: PackedVector3Array) -> void:
		f = faces; n = fn
		for j in range(0, f.size(), 3):
			if n[j].y < 0.62: continue
			var a := f[j].min(f[j + 1]).min(f[j + 2]).floor()
			var b := f[j].max(f[j + 1]).max(f[j + 2]).floor()
			for x in range(int(a.x), int(b.x) + 1):
				for z in range(int(a.z), int(b.z) + 1):
					var k := Vector2i(x, z)
					if not grid.has(k): grid[k] = PackedInt32Array()
					grid[k].append(j)
	## [punto, normale] del pavimento piu' vicino in altezza, o vuoto.
	func at(p: Vector3, tall := 1.3) -> Array:
		var best := []
		var bd := tall
		for j in grid.get(Vector2i(floori(p.x), floori(p.z)), PackedInt32Array()):
			var a := f[j]
			var nn := n[j]
			var y := a.y - (nn.x * (p.x - a.x) + nn.z * (p.z - a.z)) / nn.y
			if absf(y - p.y) >= bd: continue
			var q := Vector2(p.x, p.z)
			var b := f[j + 1]
			var c := f[j + 2]
			var s0 := (b.x - a.x) * (q.y - a.z) - (b.z - a.z) * (q.x - a.x)
			var s1 := (c.x - b.x) * (q.y - b.z) - (c.z - b.z) * (q.x - b.x)
			var s2 := (a.x - c.x) * (q.y - c.z) - (a.z - c.z) * (q.x - c.x)
			if (s0 < -1e-4 or s1 < -1e-4 or s2 < -1e-4) and (s0 > 1e-4 or s1 > 1e-4 or s2 > 1e-4): continue
			bd = absf(y - p.y)
			best = [Vector3(p.x, y, p.z), nn]
		return best
	## Come at(), ma solo se tutto il cerchio appoggia: niente oggetti a meta' nella roccia.
	func flat(p: Vector3, r: float) -> Array:
		var c := at(p)
		if c.is_empty(): return c
		var nn: Vector3 = c[1]
		for i in 5:
			var o := Vector3(cos(i * TAU / 5), 0, sin(i * TAU / 5)) * r
			var q := at(c[0] + o, 0.6)
			if q.is_empty() or absf((q[0] - c[0]).dot(nn)) > 0.05: return []
		return c

const DIG_BITS := 7

static func _dig(out: Dictionary, k: Vector3i, kind: String, pos: Vector3, r: float, pile := -1, rest := false) -> int:
	# il numero dipende solo da blocco e ordine: uguale su ogni PC
	var z: int = out.digs.size()
	var i := Junk.info(kind)
	out.digs.append({"id": Bal.DIG + (((k.x + 512) << 10 | (k.y + 512)) << 10 | (k.z + 512)) * (1 << DIG_BITS) + z, "kind": kind, "name": i[0], "snd": i[1], "hp": i[2], "pos": pos, "r": r, "pile": pile, "rest": rest, "tint": Color(0.3, 0.27, 0.22), "v": []})
	return z

static func _upright(nn: Vector3, yaw: float) -> Basis:
	return Basis(Quaternion(Vector3.UP, nn)) * Basis(Vector3.UP, yaw)

## Cumuli misti, uno diverso dall'altro, e oggetti da soli. Pezzi: [tipo, variante, posa, numero del cumulo].
static func _trash(g: CaveGen, k: Vector3i, org: Vector3, gr: Ground, floors: PackedInt32Array, v: PackedVector3Array, rng: RandomNumberGenerator, out: Dictionary) -> void:
	var dens := smoothstep(-0.25, 0.45, g._n3.get_noise_3dv(org * 1.3 + Vector3(-900, 0, 300)))
	var wide := minf(1.0, floors.size() / 60.0)
	var spots := []
	for r in g.rests:
		if CaveGen.cell(r.pos) != k: continue
		var a0 := rng.randf() * TAU
		for i in 3: spots.append([r.pos - org + CaveGen._dir(a0 + i * 2.1) * 2.6, 0.0, 0.55, 8, -1, true])
	for h in g.heaps:
		if CaveGen.cell(h) != k: continue
		# tanti cumuli accostati, non uno enorme: ognuno si rompe per conto suo
		for i in 6: spots.append([h - org + (CaveGen._dir(i * TAU / 5.0) * 1.35 if i < 5 else Vector3.ZERO), 0.0, 0.8, 18])
	for i in g.piles.size():
		if CaveGen.cell(g.piles[i]) == k: spots.append([g.piles[i] - org, 0.0, 0.85, 28, i])
	for j in int(round((0.3 + dens * 2.0) * Bal.TRASH * wide + rng.randf() * 0.6)):
		spots.append([v[floors[rng.randi() % floors.size()]], 0.0, rng.randf_range(0.35, 0.75), rng.randi_range(5, 10 + int(dens * 6))])
	for s: Array in spots:
		var z := _dig(out, k, "heap", s[0], s[2], s[4] if s.size() > 4 else -1, s.size() > 5)
		var theme: Array = Junk.THEMES[rng.randi() % Junk.THEMES.size()]
		var tall: float = {18: 0.7, 28: 0.5}.get(s[3], 0.16)
		for j in s[3]:
			var a := rng.randf() * TAU
			var d := lerpf(s[1], s[2], pow(rng.randf(), 1.3))
			var kind: String = theme[rng.randi() % theme.size()]
			var yaw := rng.randf() * TAU
			var tilt := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))
			var up := rng.randf()
			var sc := rng.randf_range(0.85, 1.15)
			var c := rng.randi() % (Junk.PD[kind][2].size() as int)
			var q := gr.flat(s[0] + Vector3(cos(a) * d, 0, sin(a) * d), minf(0.16, Junk.KINDS[kind][3]))
			if q.is_empty(): continue
			var pile: float = (1.0 - d / s[2]) * tall * up if s[1] == 0.0 else 0.0
			var b := _upright(q[1], yaw)
			if pile > 0.08: b = b * Basis(Vector3.RIGHT, tilt.x * 0.5) * Basis(Vector3.BACK, tilt.y * 0.5)      # solo chi sta sopra agli altri pende
			out.junk.append([kind, c, Transform3D(b * Basis.from_scale(Vector3.ONE * sc), q[0] + q[1] * pile), z])
	var sum := 0.0
	for x in Junk.ALONE: sum += Junk.ALONE[x]
	for j in int(round((0.9 + dens * 2.6) * Bal.TRASH * wide + rng.randf() * 0.7)):
		var x := rng.randf() * sum
		var kind := "bucket"
		for t in Junk.ALONE:
			x -= Junk.ALONE[t]
			if x <= 0.0:
				kind = t
				break
		var yaw := rng.randf() * TAU
		var c := rng.randi() % (Junk.PD[kind][2].size() as int)
		var r: float = Junk.KINDS[kind][3]
		var q := []
		for t in 5:
			q = gr.flat(v[floors[rng.randi() % floors.size()]], r)
			if not q.is_empty(): break
		var z := _dig(out, k, kind, Vector3.ZERO, maxf(r, 0.28))
		if q.is_empty(): continue
		out.digs[z].pos = q[0]
		out.junk.append([kind, c, Transform3D(_upright(q[1], yaw) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.95, 1.15)), q[0]), z])

const MOSS := Color(0.07, 0.18, 0.11)
const GRASS := [Color(0.12, 0.27, 0.17), Color(0.17, 0.30, 0.20), Color(0.08, 0.23, 0.17)]
const LEAF := [Color(0.07, 0.20, 0.12), Color(0.11, 0.23, 0.15), Color(0.05, 0.18, 0.14)]
const BLOOM := [Color(0.46, 0.13, 0.11), Color(0.06, 0.40, 0.36), Color(0.55, 0.32, 0.12)]

## Quanto e' verde un punto, da 0 a 1: a zone, uguale per muschio, erba e cespugli.
static func green(g: CaveGen, p: Vector3) -> float:
	return smoothstep(0.08, 0.42, g._n3.get_noise_3dv(p * 1.5 + Vector3(0, -700, 900)))

## Muschio, erba alta, cespugli, sassi, pietre da raccogliere, fiori luminosi con gli insetti, pozze di melma.
static func _plants(g: CaveGen, k: Vector3i, org: Vector3, gr: Ground, floors: PackedInt32Array, v: PackedVector3Array, c: PackedColorArray, out: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([g.seed_v, g.level, k, "verde"])
	var wide := minf(1.0, floors.size() / 60.0)
	var pick := func() -> int: return floors[rng.randi() % floors.size()]
	var bushes := 0
	for j in int(9 * wide) + 1:
		var p := v[pick.call()]
		var m := green(g, org + p)
		var x := rng.randf()
		if m < 0.25: continue
		if x < 0.22 and bushes < 2:
			var q := gr.flat(p, 0.22)
			var z := _dig(out, k, "bush", p, 0.5)
			bushes += 1
			if q.is_empty(): continue
			out.digs[z].pos = q[0]
			out.digs[z].tint = LEAF[0]
			var leaf: Color = LEAF[rng.randi() % 3]
			for t in rng.randi_range(4, 6):
				var a := rng.randf() * TAU
				var o := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.04, 0.26)
				var sc := rng.randf_range(0.7, 1.15)
				out.plant.append(["twig", Color(0.17, 0.11, 0.06), Transform3D(_upright(q[1], a) * Basis(Vector3.BACK, -0.5) * Basis.from_scale(Vector3(1, sc, 1)), q[0]), z])
				out.plant.append(["leaves", leaf.darkened(rng.randf() * 0.3), Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(sc, sc * rng.randf_range(0.7, 1.0), sc)), q[0] + o + Vector3.UP * rng.randf_range(0.12, 0.42)), z])
			if Junk.lucky(g, out.digs[z].id, "bush"):      # un brandello impigliato: chi guarda bene lo vede
				out.plant.append(["rag", Color(0.50, 0.40, 0.32), Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, 0.5), q[0] + Vector3(0.1, 0.52, 0.1)), z])
		elif x < 0.75:
			var z := _dig(out, k, "grass", p, 0.7)
			out.digs[z].tint = GRASS[0]
			var col: Color = GRASS[rng.randi() % 3]
			for t in rng.randi_range(3, 7):
				var a := rng.randf() * TAU
				var q := gr.at(p + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.8))
				var sc := rng.randf_range(0.6, 1.35)
				var dk := rng.randf() * 0.35
				if q.is_empty(): continue
				out.plant.append(["tuft", col.darkened(dk), Transform3D(Basis(Vector3.UP, a * 3.0) * Basis.from_scale(Vector3(1, sc, 1)), q[0] + Vector3.DOWN * 0.02), z])
		else:
			var z := _dig(out, k, "moss", p, 0.6)
			out.digs[z].tint = MOSS
			for t in rng.randi_range(2, 4):
				var q := gr.at(p + Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6)))
				var sc := Vector3(rng.randf_range(0.5, 1.3), rng.randf_range(0.5, 1.0), rng.randf_range(0.5, 1.3))
				if not q.is_empty(): out.plant.append(["moss", MOSS.darkened(rng.randf() * 0.3), Transform3D(_upright(q[1], rng.randf() * TAU) * Basis.from_scale(sc), q[0]), z])
	# sassolini del colore della roccia, a manciate
	for j in int(5 * wide) + 1:
		var i: int = pick.call()
		for t in rng.randi_range(2, 5):
			var q := gr.at(v[i] + Vector3(rng.randf_range(-0.7, 0.7), 0, rng.randf_range(-0.7, 0.7)))
			var sc := rng.randf_range(0.25, 0.75)
			var col := c[i].darkened(rng.randf_range(0.1, 0.45))
			if not q.is_empty(): out.plant.append(["pebble%d" % (rng.randi() % 3), Color(col.r, col.g, col.b), Transform3D(_upright(q[1], rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * sc), q[0]), -1])
	# pietre da lancio: piu' grosse e chiare
	if rng.randf() < Bal.STONES * wide:
		var q := gr.flat(v[pick.call()], 0.1)
		var z := _dig(out, k, "stone", Vector3.ZERO, 0.3)
		if not q.is_empty():
			out.digs[z].pos = q[0]
			out.plant.append(["pebble%d" % (rng.randi() % 3), Color(0.46, 0.44, 0.40), Transform3D(_upright(q[1], rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * 1.5), q[0]), z])
	# sassi sciolti di ogni misura, a gruppi: bassi e senza urto, non fermano nessuno. RNG a parte
	var sr := RandomNumberGenerator.new()
	sr.seed = hash([g.seed_v, g.level, k, "sassi"])
	for j in roundi(Bal.PEBBLES * wide):
		var i := floors[sr.randi() % floors.size()]
		var top := lerpf(0.10, 0.36, pow(sr.randf(), 1.8))      # pochi grossi, molti piccoli
		for t in sr.randi_range(3, 7):
			var q := gr.at(v[i] + Vector3(sr.randfn(0.0, 0.55), 0, sr.randfn(0.0, 0.55)))
			if q.is_empty() or g.statue_near(org + q[0], 0.4): continue
			var r := top * (1.0 if t == 0 else sr.randf_range(0.25, 0.7))
			var tone := sr.randf_range(0.50, 1.0)
			var b: Basis = _upright(q[1], sr.randf() * TAU) * Basis.from_scale(Vector3(sr.randf_range(0.8, 1.3), sr.randf_range(0.55, 0.95), sr.randf_range(0.8, 1.3)) * r)
			out.plant.append(["cob%d" % (sr.randi() % 3 + (0 if t == 0 else 3)), Color(c[i].r * tone, c[i].g * tone, c[i].b * tone), Transform3D(b, q[0]), -1])
	# da mangiare: funghi spenti color terra e radici, pochi (RNG a parte)
	var er := RandomNumberGenerator.new()
	er.seed = hash([g.seed_v, g.level, k, "cibo"])
	for kind: String in ["shroom", "root"]:
		if er.randf() > (Bal.SHROOMS if kind == "shroom" else Bal.ROOTS) * wide: continue
		var q := gr.flat(v[floors[er.randi() % floors.size()]], 0.15)
		if q.is_empty() or g.statue_near(org + q[0], 0.4): continue
		var z := _dig(out, k, kind, q[0], 0.35)
		out.digs[z].tint = Color(0.40, 0.28, 0.18) if kind == "shroom" else LEAF[2]
		for t in er.randi_range(3, 5):
			var a := er.randf() * TAU
			var w := gr.at(q[0] + Vector3(cos(a), 0, sin(a)) * er.randf_range(0.03, 0.17))
			if w.is_empty(): continue
			var sc := er.randf_range(0.10, 0.19)
			if kind == "shroom": out.plant.append(["cap", Color(0.52, 0.36, 0.22).darkened(er.randf() * 0.3), Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, er.randf_range(-0.2, 0.2)) * Basis.from_scale(Vector3(sc * 0.8, sc, sc * 0.8)), w[0]), z])
			else:
				out.plant.append(["spike", Color(0.40, 0.33, 0.22), Transform3D(_upright(w[1], a) * Basis(Vector3.RIGHT, 0.5) * Basis.from_scale(Vector3(sc * 0.35, sc * 0.9, sc * 0.35)), w[0]), z])
				out.plant.append(["leaves", LEAF[2].darkened(er.randf() * 0.2), Transform3D(Basis(Vector3.UP, a) * Basis.from_scale(Vector3(0.45, 0.22, 0.45)), w[0] + Vector3.UP * sc * 0.8), z])
	# vene di minerale: tre pietre accostate coi noduli in vista, si staccano una per colpo. Basse e senza urto: non chiudono la via
	var mr := RandomNumberGenerator.new()
	mr.seed = hash([g.seed_v, g.level, k, "vene"])
	if mr.randf() < Bal.VEINS * wide:
		var q := gr.flat(v[floors[mr.randi() % floors.size()]], 0.2)
		if not q.is_empty() and not g.statue_near(org + q[0], 0.8) and (g.start_pos - org).distance_to(q[0]) > 7.0:
			var x := mr.randf()
			var kind := "v_iron"
			for u: String in Bal.VEIN_KINDS:
				kind = u
				x -= Bal.VEIN_KINDS[u]
				if x <= 0.0: break
			var ore: Color = {"v_iron": Color(0.62, 0.30, 0.10, 0.10), "v_salt": Color(0.74, 0.70, 0.56, 0.10), "v_gem": Color(0.20, 0.72, 0.50, 0.45)}[kind]
			var z := _dig(out, k, kind, q[0], 0.5)
			out.digs[z].tint = Color(ore.r, ore.g, ore.b)
			var yaw := mr.randf() * TAU
			for t in 3:
				var a := yaw + t * TAU / 3.0
				var w := gr.at(q[0] + Vector3(cos(a), 0, sin(a)) * 0.21)
				if w.is_empty(): continue
				var r := mr.randf_range(0.24, 0.31)
				var mid: Vector3 = w[0] + Vector3.UP * r * 0.55
				out.plant.append(["cob%d" % t, Color(0.17, 0.16, 0.17), Transform3D(Basis(Vector3.UP, mr.randf() * TAU) * Basis.from_scale(Vector3(r, r * 1.25, r)), mid), z])
				for j in 4:      # i noduli sporgono di lato e in cima
					var n := Vector3(cos(a + (j - 1) * 0.8), 0.35 + mr.randf() * 0.5, sin(a + (j - 1) * 0.8)).normalized() if j < 3 else Vector3(0.1, 1, 0.1).normalized()
					var at := mid + n * Vector3(r, r * 1.25, r) * 0.80
					if kind == "v_gem": out.plant.append(["spike", ore, Transform3D(_upright(n, mr.randf() * TAU) * Basis.from_scale(Vector3(0.05, mr.randf_range(0.14, 0.26), 0.05)), at), z])
					else: out.plant.append(["cob%d" % (3 + j % 3), ore, Transform3D(_upright(n, mr.randf() * TAU) * Basis.from_scale(Vector3(1.0, 0.6, 1.0) * mr.randf_range(0.07, 0.12)), at), z])
	# aiuole luminose, rare e piccole
	if floors.size() > 20 and rng.randf() < Bal.GLADES:
		var q := gr.at(v[pick.call()])
		if not q.is_empty() and (g.start_pos - org).distance_to(q[0]) > 10.0:
			var col: Color = BLOOM[rng.randi() % 3]
			var many := 0
			for t in rng.randi_range(7, 13):
				var a := rng.randf() * TAU
				var w := gr.at(q[0] + Vector3(cos(a), 0, sin(a)) * sqrt(rng.randf()) * 1.5)
				var sc := rng.randf_range(0.6, 1.3)
				if w.is_empty(): continue
				many += 1
				var b := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.18) * Basis.from_scale(Vector3(1, sc, 1))
				out.plant.append(["stem", Color(0.10, 0.20, 0.10), Transform3D(b, w[0]), -1])
				out.plant.append(["bloom", Color(col.r, col.g, col.b, 0.22), Transform3D(Basis(Vector3.UP, a * 2.0) * Basis(Vector3.RIGHT, 0.3) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.8, 1.25)), w[0] + b * Vector3(0, 0.30, 0)), -1])
			if many > 3:
				out.lights.append([q[0] + Vector3.UP * 0.7, col])
				out.bugs.append([q[0], col])
	for p: Vector3 in g.pools:
		if CaveGen.cell(p) != k: continue
		var o := gr.at(p - org, 2.0)
		if o.is_empty(): continue
		out.lights.append([o[0] + Vector3.UP * 0.6, Color(0.30, 0.95, 0.52)])
		var ring := []
		for i in 9:
			var w := gr.at(o[0] + Vector3(cos(i * TAU / 9), 0, sin(i * TAU / 9)) * rng.randf_range(0.55, 0.95), 0.7)
			ring.append((w[0] if not w.is_empty() else o[0]) + Vector3.UP * 0.02)
		out.pool.append([o[0] + Vector3.UP * 0.07, ring])
		for i in 6:
			var a := rng.randf() * TAU
			var w := gr.at(o[0] + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.2, 0.9), 0.7)
			if not w.is_empty(): out.plant.append(["moss", Color(0.06, 0.52, 0.22, 0.8), Transform3D(Basis(Vector3.UP, a) * Basis.from_scale(Vector3(0.5, 1.8, 0.5) * rng.randf_range(0.5, 1.1)), w[0]), -1])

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
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r.arr)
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
	for l in r.lights:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.light_color = l[1]
		o.light_energy = l[2] if l.size() > 2 else 0.55
		o.omni_range = l[3] if l.size() > 3 else 6.5
		o.distance_fade_enabled = true
		o.distance_fade_begin = 30.0
		root.add_child(o)
	for b in r.bugs:
		var i := MeshInstance3D.new()
		i.mesh = _bugs
		var bm := ShaderMaterial.new()
		bm.shader = load("res://shaders/bugs.gdshader")
		i.material_override = bm
		i.custom_aabb = AABB(Vector3(-1.6, -0.2, -1.6), Vector3(3.2, 1.9, 3.2))
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		i.visibility_range_end = 40.0
		i.position = b[0]
		bm.set_shader_parameter("tint", b[1])
		root.add_child(i)
	root.visible = not _announced
	add_child(root)
	chunks[k] = root

## Toglie dalla vista una parte del cumulo, o tutto: i suoi vertici finiscono in un punto solo, senza rifare la mesh.
func clear_dig(id: int, part := 1.0) -> void:
	var D := dig(id)
	if D.is_empty(): return
	if part < 1.0 and D.v.size() < 4: return      # un oggetto solo: si rompe tutto o niente
	D.gone = part
	for j in ceili(D.v.size() * part):
		var t: Vector2i = D.v[j]
		var z := PackedByteArray()
		z.resize((t.y - t.x) * 12)
		D.mesh.surface_update_vertex_region(0, t.x * 12, z)

## L'oggetto con quel numero, vuoto se il suo blocco non e' caricato.
func dig(id: int) -> Dictionary:
	var c := (id - Bal.DIG) >> DIG_BITS
	for D in digs.get(Vector3i((c >> 20) - 512, (c >> 10 & 1023) - 512, (c & 1023) - 512), []):
		if D.id == id: return D
	return {}

## Ciuffi d'erba ancora in piedi attorno a un punto.
func grass_near(p: Vector3, r: float) -> Array:
	return digs.get(CaveGen.cell(p), []).filter(func(D): return D.kind in ["grass", "moss"] and not Net.opened.has(D.id) and D.pos.distance_to(p) < r).map(func(D): return D.id)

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
	# le insenature non fanno parte dei blocchi: da vicino si guarda anche oltre i loro imbocchi
	for j in coves:
		var cv: Dictionary = gen.coves[j]
		var near: bool = cv.box.grow(26.0).has_point(cam.global_position)
		if coves[j]: coves[j].visible = near
		if near: for e: Vector3 in cv.mouths:
			var ek := CaveGen.cell(e)
			if not seen.has(ek): seen[ek] = true; q.append([ek, 0])
	var first := q.size()
	var i := 0
	while i < q.size():
		var k: Vector3i = q[i][0]
		var went: int = q[i][1]
		i += 1
		if not masks.has(k):
			if i > first: continue
		var m: int = masks.get(k, 63)
		for d in 6:
			if (i > first and not (m & (1 << d))) or (went & (1 << (d ^ 1))):
				continue
			var t: Vector3i = k + DIRS[d]
			if not seen.has(t):
				seen[t] = true
				q.append([t, went | (1 << d)])
	for j in homes:
		if homes[j] == null: continue
		var h: Dictionary = gen.homes[j]
		var on := false
		for u: Vector3 in [Vector3(0, 1, 0.8), Vector3((h.nx - 1) * Homes.M, 1, 0.8), Vector3((h.nx - 1) * Homes.M * 0.5, Homes.tall(h), -h.nz * Homes.M * 0.5), Vector3((h.nx - 1) * Homes.M * 0.5, 1, -h.nz * Homes.M * 0.5)]:
			on = on or seen.has(CaveGen.cell(h.pos + (h.inv as Basis).inverse() * u))
		if h.has("borgo") and not on:      # ali e piazze sono larghe: si guarda stanza per stanza, o i quattro angoli
			var bb := (h.inv as Basis).inverse()
			for hc: Vector2i in h.up: on = on or seen.has(CaveGen.cell(h.pos + bb * (Homes.at(hc) + Vector3.UP)))
			var rc: Rect2 = h.rect
			for e: Vector2 in [rc.position, rc.end, Vector2(rc.position.x, rc.end.y), Vector2(rc.end.x, rc.position.y)]: on = on or seen.has(CaveGen.cell(h.pos + bb * Vector3(e.x, 1.0, e.y)))
		homes[j].visible = on
	for j in statues:
		var st: Dictionary = gen.statues[j]
		var on := false
		for h: float in [0.1, 0.5, 0.95]: on = on or seen.has(CaveGen.cell(st.pos + Vector3.UP * st.h * h))
		statues[j].visible = on
	for k in chunks:
		var n: Node3D = chunks[k]
		if n:
			var v := seen.has(k)
			if n.visible != v:
				n.visible = v
