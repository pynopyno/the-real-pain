class_name MappaUi
extends Control
## La mappa della grotta (tasto M): vista di lato e dall'alto, gia' tutta scoperta (0.63, committente, "per adesso").
## Spiccano chi gioca, i compagni e i rifugi; vie, laghi, case e campi sono appena accennati. Nemici e casse non si vedono.
## Le forme si preparano una volta per caverna su un worker e diventano due maglie per vista: nitide a ogni ingrandimento.

const VIE := {"galleria": Color(0.76, 0.71, 0.64, 0.13), "fiume": Color(0.16, 0.48, 0.55, 0.38), "pozzo": Color(0.62, 0.42, 0.22, 0.34), "abisso": Color(0.70, 0.31, 0.25, 0.38),
	"buco": Color(0.56, 0.28, 0.24, 0.30), "strettoia": Color(0.62, 0.58, 0.54, 0.20), "camino": Color(0.19, 0.55, 0.34, 0.32)}
const LAGO := Color(0.10, 0.34, 0.42, 0.55)
const CASA := Color(0.62, 0.50, 0.36, 0.42)
const CAMPO := Color(0.62, 0.40, 0.20, 0.75)
const ZOOM := 6.0

var hud: Hud
var game: Game
var _gen: CaveGen                      ## di quale caverna sono le maglie
var _mesh: Array[ArrayMesh] = []       ## lato, alto
var _ax := Vector3.RIGHT
var _ay := Vector3.BACK
var _box := [Rect2(), Rect2()]         ## ingombro delle due viste, in metri
var _view: Array[Control] = []
var _task := -1
var _out := []
var _zoom := 1.0
var _off := Vector3.ZERO               ## spostamento della vista trascinando, in metri

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	for v in 2:      # un riquadro ritagliato per vista, sotto le scritte: ingrandendo non si sporcano a vicenda
		var c := Control.new()
		c.clip_contents = true
		c.show_behind_parent = true
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.draw.connect(func() -> void:
			c.draw_rect(Rect2(Vector2.ZERO, c.size), Hud.PANEL)
			if not ready_(): return
			c.draw_mesh(_mesh[v], null, _place(v).translated(-c.position))
			if _zoom > 1.0:      # fondo sotto titolo, quote e legenda
				for q: Rect2 in [Rect2(0, 0, c.size.x, 76), Rect2(0, c.size.y - 76, c.size.x, 76), Rect2(0, 0, 92.0 if v == 0 else 0.0, c.size.y)]: c.draw_rect(q, Color(Hud.PANEL, 0.88)))
		add_child(c)
		_view.append(c)

func _exit_tree() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task)

func toggle() -> void:
	if visible: close()
	elif not game.loading():
		_prepare()
		_off = Vector3.ZERO
		_zoom = 1.0
		visible = true
		game.menu_open = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		Sfx.play("rope", -14.0, 1.3)

func close() -> void:
	if not visible: return
	visible = false
	game.menu_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func ready_() -> bool: return not _mesh.is_empty() and _gen == game.gen

func _prepare() -> void:
	if _gen == game.gen or _task >= 0: return
	_gen = game.gen
	_mesh = []
	var g := _gen
	var res := []
	_out = res
	_task = WorkerThreadPool.add_task(func() -> void: res.append_array(build(g)))

func _process(_dt: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_ax = _out[0]; _ay = _out[1]; _box = _out[2]
		for a: Array in _out[3]:
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a[0])
			m.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, a[1])
			_mesh.append(m)
		_out = []
	if not visible: return
	if game.loading(): close()
	else:
		_prepare()      # se intanto si e' scesi di sotto
		for v in 2:
			_view[v].position = Vector2(0.0 if v == 0 else size.x * 0.5, 0)
			_view[v].size = Vector2(size.x * 0.5, size.y)
			_view[v].queue_redraw()
		queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_zoom = clampf(_zoom * (1.25 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8), 1.0, ZOOM)
		if _zoom == 1.0: _off = Vector3.ZERO
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT and _zoom > 1.0:
		var v := 0 if e.position.x < size.x * 0.5 else 1
		var d: Vector2 = -e.relative / _scale()
		_off += _ax * d.x + (Vector3.DOWN if v == 0 else _ay) * d.y
	accept_event()

# ------------------------------------------------- forme, fuori dal filo principale

static func flat(p: Vector3, v: int, ax: Vector3, ay: Vector3) -> Vector2:
	return Vector2(p.dot(ax), -p.y if v == 0 else p.dot(ay))

## [asse, asse, [ingombri], [[forme, vie] di lato, [forme, vie] dall'alto]]
static func build(g: CaveGen) -> Array:
	var ax := Vector3.RIGHT
	var best := 0.0
	for k in 18:      # il lato piu' largo sta in orizzontale
		var a := Vector3.RIGHT.rotated(Vector3.UP, k * PI / 18.0)
		var mn := INF
		var mx := -INF
		for q in g._pa:
			var d := q.dot(a)
			mn = minf(mn, d); mx = maxf(mx, d)
		if mx - mn > best: best = mx - mn; ax = a
	var ay := ax.cross(Vector3.UP)
	var boxes := []
	var views := []
	var n := g._pa.size()
	for v in 2:
		var order := range(n)
		var key := PackedFloat32Array()
		for i in n: key.append(g._pa[i].dot(ay) if v == 0 else g._pa[i].y)
		order.sort_custom(func(i: int, j: int) -> bool: return key[i] < key[j])
		var lo := key[order[0]]
		var hi := key[order[-1]]
		var V := PackedVector2Array()
		var C := PackedColorArray()
		var box := Rect2(flat(g._pa[0], v, ax, ay), Vector2.ZERO)
		for lay in 2:      # prima il bordo di tutte, poi il pieno: le sale vicine si fondono
			for i: int in order:
				var a := flat(g._pa[i], v, ax, ay)
				var b := flat(g._pa[i] + g._ab[i], v, ax, ay)
				var near := inverse_lerp(lo, hi, key[i])
				var c := Color(0.27, 0.215, 0.20) if lay == 0 else Color(0.085, 0.066, 0.072).lerp(Color(0.165, 0.130, 0.130), near)
				_pill(a, b, g._ra[i] + (1.7 if lay == 0 else 0.0), g._rb[i] + (1.7 if lay == 0 else 0.0), c, V, C)
				if lay == 0: box = box.expand(a - Vector2.ONE * g._ra[i]).expand(a + Vector2.ONE * g._ra[i]).expand(b)
		for l: Dictionary in g.lakes: _pill(flat(l.pos, v, ax, ay), flat(l.pos, v, ax, ay), l.r * 0.8, l.r * 0.8, LAGO, V, C)
		for h: Dictionary in g.homes:
			var q := flat(h.pos, v, ax, ay)
			_pill(q, q, 2.0, 2.0, CASA, V, C)
		var LV := PackedVector2Array()
		var LC := PackedColorArray()
		for l: Dictionary in g.links:
			var c: Color = VIE.get(l.kind, VIE.galleria)
			for j in l.pts.size() - 1:
				LV.append(flat(l.pts[j], v, ax, ay)); LV.append(flat(l.pts[j + 1], v, ax, ay))
				LC.append(c); LC.append(c)
		var both := []
		for p: Array in [[V, C], [LV, LC]]:
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = p[0]
			arr[Mesh.ARRAY_COLOR] = p[1]
			both.append(arr)
		boxes.append(box)
		views.append(both)
	return [ax, ay, boxes, views]

## Due cerchi e cio' che sta in mezzo.
static func _pill(a: Vector2, b: Vector2, ra: float, rb: float, c: Color, V: PackedVector2Array, C: PackedColorArray) -> void:
	var u := (b - a).angle() if a.distance_squared_to(b) > 0.01 else 0.0
	var ring := PackedVector2Array()
	for j in 7: ring.append(b + Vector2.from_angle(u - PI * 0.5 + PI * j / 6.0) * rb)
	for j in 7: ring.append(a + Vector2.from_angle(u + PI * 0.5 + PI * j / 6.0) * ra)
	for j in range(1, 13):
		V.append(ring[0]); V.append(ring[j]); V.append(ring[j + 1])
		C.append(c); C.append(c); C.append(c)

# ------------------------------------------------- disegno

func _half() -> Vector2: return Vector2(size.x * 0.5 - 90.0, size.y - 190.0)

func _scale() -> float:
	var h := _half()
	var s := INF
	for b: Rect2 in _box: s = minf(s, minf(h.x / b.size.x, h.y / b.size.y))
	return s * _zoom

## Da metri a schermo, per la vista v: intera al centro della sua meta', ingrandendo si stringe su chi gioca.
func _place(v: int) -> Transform2D:
	var s := _scale()
	var mid: Vector2 = _box[v].get_center()
	if _zoom > 1.0: mid = mid.lerp(flat(game.focus_pos() + _off, v, _ax, _ay), clampf((_zoom - 1.0) / 0.8, 0.0, 1.0))
	return Transform2D(0.0, Vector2.ONE * s, 0.0, _pane(v).get_center() - mid * s)

func _pane(v: int) -> Rect2:
	var h := _half()
	return Rect2(Vector2(100.0 if v == 0 else size.x * 0.5 + 45.0, 90.0), h)

func _txt(p: Vector2, t: String, sz: int, c: Color, f: Font = null) -> void:
	draw_string(f if f else hud.f_b, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)

func _draw() -> void:
	if not ready_():
		_txt(size * 0.5 - Vector2(20, 0), "…", 50, Hud.DIM)
		return
	var g := game.gen
	_depths()
	for v in 2:
		var T := _place(v)
		var R := _pane(v).grow(10)
		for r in g.rests: _dot(T * flat(r.pos, v, _ax, _ay), 3.5, CAMPO, R)
		for k in g.fins.size():
			var q: Vector2 = T * flat(g.fins[k], v, _ax, _ay)
			_dot(q, 7.0, Hud.RED.lightened(0.12), R)
			if R.has_point(q): _txt(q + Vector2(11, 7), str(k + 1), 21, Hud.BONE, hud.f_h)
		for id in Net.states:
			if id != Net.me() and Net.players.has(id) and Net.players[id].status == "cave": _dot(T * flat(Net.states[id][0], v, _ax, _ay), 7.0, Net.players[id].color.lightened(0.25), R)
		_me(T * flat(game.focus_pos(), v, _ax, _ay), v, R)
	_key()

func _dot(q: Vector2, r: float, c: Color, R: Rect2) -> void:
	if not R.has_point(q): return
	draw_circle(q, r + 2.0, Color(0, 0, 0, 0.8 * c.a), true, -1, true)
	draw_circle(q, r, c, true, -1, true)

## Chi gioca: una freccia dove guarda, con un cerchio attorno per trovarla subito.
func _me(q: Vector2, v: int, R: Rect2) -> void:
	if not R.has_point(q): return
	var d := Vector2.RIGHT
	if game.player:
		var f := Vector3(-sin(game.player.yaw), 0, -cos(game.player.yaw))
		d = flat(f, v, _ax, _ay)
		if v == 0: d = Vector2(1.0 if d.x >= 0.0 else -1.0, 0)
		d = d.normalized()
	var n := d.orthogonal()
	draw_arc(q, 19.0, 0, TAU, 40, Color(Hud.MINT, 0.55), 2.0, true)
	draw_colored_polygon(PackedVector2Array([q + d * 16, q - d * 10 + n * 11, q - d * 10 - n * 11]), Color.BLACK)
	draw_colored_polygon(PackedVector2Array([q + d * 13, q - d * 8 + n * 8, q - d * 8 - n * 8]), Hud.MINT)

## Quote a sinistra, e la nube quando scende.
func _depths() -> void:
	var T := _place(0)
	var R := _pane(0)
	var step := 100 if _zoom < 2.0 else 50 if _zoom < 4.0 else 10
	var inv := T.affine_inverse()
	var a := int(ceilf((Net.deep + (inv * R.position).y) / step))
	for i in range(maxi(0, a), int((Net.deep + (inv * R.end).y) / step) + 1):
		var y := (T * Vector2(0, i * step - Net.deep)).y
		var maj := i * step % 500 == 0
		draw_line(Vector2(R.position.x - 8, y), Vector2(R.end.x, y), Color(Hud.BONE, 0.10 if maj else 0.04), 1.0)
		_txt(Vector2(28, y + 6), "%d m" % (i * step), 18, Color(Hud.BONE, 0.6 if maj else 0.32))
	var ty := game.toxic_y()
	if ty < 0.0:
		var y := clampf((T * Vector2(0, -ty)).y, R.position.y, R.end.y)
		draw_rect(Rect2(R.position, Vector2(R.size.x, y - R.position.y)), Color(Hud.TOX, 0.07))
		draw_line(Vector2(R.position.x, y), Vector2(R.end.x, y), Color(Hud.TOX, 0.7), 2.0)

func _key() -> void:
	_txt(Vector2(100, 56), "%d m" % game.depth_now(), 34, Hud.BONE, hud.f_h)
	_txt(Vector2(_pane(1).position.x, 56), "dall'alto", 21, Hud.DIM)
	var y := size.y - 42.0
	var x := 100.0
	for k: Array in [["tu", Hud.MINT, 1.0], ["rifugio", Hud.RED.lightened(0.12), 1.0], ["campo", CAMPO, 0.5], ["lago", LAGO, 0.5], ["case", CASA, 0.5]]:
		draw_circle(Vector2(x, y - 6), 6.0 if k[2] == 1.0 else 4.5, k[1], true, -1, true)
		_txt(Vector2(x + 13, y), k[0], 19, Color(Hud.BONE, 0.85 * k[2]))
		x += 42.0 + hud.f_b.get_string_size(k[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	_txt(Vector2(_pane(1).position.x, y), "Rotella  ingrandisci      Trascina  sposta      M  chiudi", 19, Color(Hud.BONE, 0.42))
