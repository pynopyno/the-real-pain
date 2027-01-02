class_name Outline
extends Node
## Contorno grigio attorno a cio' che si puo' frugare, scavare o raccogliere, solo da vicino, e ai picchetti piantati.
## Ogni cosa diventa una mesh unica con le normali raccordate: un passaggio segna la sagoma, l'altro la disegna gonfiata.

const JUNK := 0.55        ## i rifiuti sono dappertutto: segno piu' leggero
const FAR := 2.3          ## metri a cui comincia a vedersi
const NEAR := 2.0         ## e a cui e' pieno
const DIM := 0.40
const PITON := 8.0        ## i picchetti piantati si vedono da piu' lontano, per ritrovare la via, color ambra: il grigio sulla roccia chiara si perde (0.45)
const AMBER := Color(0.95, 0.58, 0.20)
const FAINT := 0.60       ## quanto si vede senza guardarlo
const AIMED := 0.80       ## quella che si sta guardando a portata di mano

var game: Game
var shown := {}           ## chiave -> {n: MeshInstance3D, pos, part}
var _hull: ShaderMaterial
var _t := 0.0
var _want := {}

func _ready() -> void:
	_hull = ShaderMaterial.new()
	_hull.shader = load("res://shaders/outline.gdshader")
	_hull.render_priority = 1
	var mask := ShaderMaterial.new()
	mask.shader = load("res://shaders/outline_mask.gdshader")
	mask.next_pass = _hull
	_mask = mask

var _mask: ShaderMaterial

func _process(dt: float) -> void:
	var p := game.player
	if p == null or not is_instance_valid(p) or not p.alive:
		_clear()
		return
	var o := p.chest()
	_t -= dt
	if _t <= 0.0:
		_t = 0.15
		_want = near(o)
		for k in shown.keys():
			if not _want.has(k) or not is_instance_valid(shown[k].n) or shown[k].part != _want[k].part: _drop(k)
	for k in _want:      # una nuova per fotogramma, per non fare scatti
		if shown.has(k) or not is_instance_valid(_want[k].node): continue
		_make(k, _want[k])
		break
	var aim := _aimed(p.target)
	for k in shown:
		var s: Dictionary = shown[k]
		if not is_instance_valid(s.n): continue
		var to: float = AIMED if k == aim else FAINT * (1.0 - smoothstep(PITON - 1.5, PITON, o.distance_to(s.pos))) if s.piton else DIM * (1.0 - smoothstep(NEAR, FAR, _dist(o, s.pos)))
		if k[0] == "d": to *= JUNK
		s.glow = move_toward(s.glow, to, dt * 3.0)
		s.n.set_instance_shader_parameter("glow", s.glow)

static func _aimed(t: Dictionary) -> String:
	match t.get("type", ""):
		"cache": return "c%d" % t.id
		"drop", "bag", "pot", "piton": return "o%d" % t.id
		"heap", "dig": return "d%d" % t.dig
		"stone", "herb": return "d%d" % t.id
	return ""

## Distanza dal corpo, non dagli occhi: cio' che sta ai tuoi piedi e' vicino.
static func _dist(o: Vector3, q: Vector3) -> float:
	return Vector3(q.x - o.x, minf(q.y - o.y + 1.1, 0.0) + maxf(q.y - o.y, 0.0), q.z - o.z).length()

## Cio' che contiene ancora qualcosa entro FAR metri.
func near(o: Vector3) -> Dictionary:
	var out := {}
	var g := game.gen
	for i in g.caches.size():
		if not Net.opened.has(i) and _dist(o, g.caches[i].pos) < FAR and game._cache_nodes[i].get_child_count() > 0:
			out["c%d" % i] = {"node": game._cache_nodes[i], "pos": g.caches[i].pos, "part": 0.0}
	for id in Net.objs:
		var ob: Dictionary = Net.objs[id]
		if ob.kind in ["drop", "bag", "pot"] and game._nodes.has(id) and _dist(o, ob.data.pos) < FAR:
			out["o%d" % id] = {"node": game._nodes[id], "pos": ob.data.pos, "part": 0.0}
		elif ob.kind == "piton" and game._nodes.has(id) and o.distance_to(ob.data.pos) < PITON:
			out["o%d" % id] = {"node": game._nodes[id], "pos": ob.data.pos, "part": 0.0, "piton": true}
	var c := CaveGen.cell(o)
	for x in range(-1, 2): for y in range(-1, 2): for z in range(-1, 2):
		var k := c + Vector3i(x, y, z)
		for D in game.world.digs.get(k, []):
			if D.loot and not Net.opened.has(D.id) and _dist(o, D.pos) < FAR:
				out["d%d" % D.id] = {"node": game.world.chunks.get(k), "pos": D.pos, "part": D.get("gone", 0.0), "dig": D}
	return out

func _make(k: String, w: Dictionary) -> void:
	var tri := PackedVector3Array()
	if w.has("dig"):
		var D: Dictionary = w.dig
		for j in range(ceili(D.tri.size() * float(w.part)), D.tri.size()): tri.append_array(D.tri[j])
	var list := [] if w.has("dig") else parts(w.node)
	var n := MeshInstance3D.new()
	n.material_override = _mask
	var nid := n.get_instance_id()
	# posa e saldatura di un corpo intero costano una trentina di ms: in un altro filo
	WorkerThreadPool.add_task(func(): _done.call_deferred(nid, hull(tri if list.is_empty() else faces(list))))
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.node.add_child(n)
	if w.has("piton"): n.set_instance_shader_parameter("tint", AMBER)
	shown[k] = {"n": n, "pos": w.pos, "part": w.part, "glow": 0.0, "piton": w.has("piton")}

static func _done(id: int, arr: Array) -> void:
	var n := instance_from_id(id) as MeshInstance3D
	if n == null or arr[Mesh.ARRAY_VERTEX].is_empty(): return
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	n.mesh = m

static var _arrays := {}      ## mesh -> superfici lette una volta sola: i modelli dei corpi sono cinque

## Cosa serve per rifare i triangoli di tutto cio' che sta sotto un nodo, nel suo spazio. Va letto nel filo principale, il conto no.
static func parts(root: Node3D) -> Array:
	var out := []
	var inv := root.global_transform.affine_inverse()
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or not m.visible: continue      # il nodo intero puo' essere spento perche' lontano
		var xf: Array[Transform3D] = []
		var sk := m.get_node_or_null(m.skeleton) as Skeleton3D if m.skin else null
		if sk:
			for i in m.skin.get_bind_count():
				var bone := m.skin.get_bind_bone(i)
				if m.skin.get_bind_name(i) != &"": bone = sk.find_bone(m.skin.get_bind_name(i))
				xf.append(inv * sk.global_transform * sk.get_bone_global_pose(maxi(bone, 0)) * m.skin.get_bind_pose(i))
		else: xf.append(inv * m.global_transform)
		if sk and not _arrays.has(m.mesh): _arrays[m.mesh] = range(m.mesh.get_surface_count()).map(func(i): return m.mesh.surface_get_arrays(i))
		out.append([_arrays[m.mesh] if sk else range(m.mesh.get_surface_count()).map(func(i): return m.mesh.surface_get_arrays(i)), xf, sk != null])
	return out

static func faces(list: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for P in list:
		var xf: Array[Transform3D] = P[1]
		for a: Array in P[0]:
			if a.is_empty() or a[Mesh.ARRAY_VERTEX] == null: continue
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			if P[2]:
				var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
				var ws: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
				var per := bones.size() / v.size()
				var w := PackedVector3Array()
				w.resize(v.size())
				for i in v.size():
					var q := Vector3.ZERO
					for j in per:
						var k := ws[i * per + j]
						if k > 0.0: q += (xf[bones[i * per + j]] * v[i]) * k
					w[i] = q
				v = w
			else: v = xf[0] * v
			if a[Mesh.ARRAY_INDEX] == null: out.append_array(v)
			else:
				for i: int in a[Mesh.ARRAY_INDEX]: out.append(v[i])
	return out

## Vertici uguali, normale uguale: senza questo gli spigoli netti si aprirebbero.
static func hull(tri: PackedVector3Array) -> Array:
	var sum := {}
	var key: Array[Vector3i] = []
	key.resize(tri.size())
	for i in range(0, tri.size() - 2, 3):
		var fn := (tri[i + 2] - tri[i]).cross(tri[i + 1] - tri[i]).normalized()
		for j in 3:
			var q := Vector3i((tri[i + j] * 500.0).round())
			key[i + j] = q
			sum[q] = sum.get(q, Vector3.ZERO) + fn
	var nn := PackedVector3Array()
	nn.resize(tri.size())
	for i in tri.size(): nn[i] = sum.get(key[i], Vector3.UP).normalized()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = tri
	arr[Mesh.ARRAY_NORMAL] = nn
	return arr

func _drop(k: String) -> void:
	if is_instance_valid(shown[k].n): shown[k].n.queue_free()
	shown.erase(k)

func _clear() -> void:
	for k in shown.keys(): _drop(k)
