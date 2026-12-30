class_name ItemIcon
extends Node
## Le icone degli oggetti sono fotografie dei loro modelli (ItemModel), scattate una volta sola all'avvio in un foglio unico.
## Cosi' un modello cambiato cambia anche l'icona. Finche' il foglio non c'e' (o senza scheda video) restano i disegni di Hud.

const CELL := 128
const COLS := 12
const SIZE := 50.0            ## lato sullo schermo con sc = 1
const ALIAS := {"pack": "oldpack"}
## Tutti il liuto: a distinguere i canti e' la nota disegnata. La melma e' un liquido, il sorso d'acqua non si raccoglie.
const DRAWN := ["s_march", "s_war", "s_rest", "water"]

static var sheet: Texture2D
static var cells := {}        ## oggetto -> riquadro nel foglio

func _ready() -> void:
	if sheet != null or DisplayServer.get_name() == "headless":
		queue_free()
		return
	var all: Array = Bal.ITEMS.keys() + Bal.THINGS.keys() + range(Bal.LOOT.size()).map(func(i): return "L%d" % i)
	all = all.filter(func(k): return not k in DRAWN)
	var rows := ceili(all.size() / float(COLS))
	var S := Vector2i(COLS, rows) * CELL
	var a := _view(S)
	a.own_world_3d = true
	a.msaa_3d = Viewport.MSAA_4X
	add_child(a)
	var e := WorldEnvironment.new()
	e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR
	e.environment.background_color = Color.BLACK
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color(0.80, 0.84, 0.86)
	e.environment.ambient_light_energy = 0.48
	a.add_child(e)
	for q: Array in [[Vector3(-0.83, -0.75, 0), 1.57, Color(1.0, 0.94, 0.84)], [Vector3(-0.2, 1.2, 0), 0.6, Color(0.66, 0.86, 0.90)]]:
		var l := DirectionalLight3D.new()
		l.rotation = q[0]
		l.light_energy = q[1]
		l.light_color = q[2]
		a.add_child(l)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = rows
	cam.position = Vector3(COLS * 0.5, rows * -0.5, 10)
	a.add_child(cam)
	for i in all.size():
		var at := Vector2i(i % COLS, i / COLS)
		var n := MeshInstance3D.new()
		n.mesh = ItemModel.mesh(all[i])
		n.transform = pose(n.mesh, Vector2(at) + Vector2(0.5, 0.5))
		a.add_child(n)
	var b := _view(S)
	add_child(b)
	var r := ColorRect.new()
	r.size = S
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/icon.gdshader")
	m.set_shader_parameter("src", a.get_texture())
	r.material = m
	b.add_child(r)
	for i in 3: await RenderingServer.frame_post_draw
	var img := b.get_texture().get_image()
	if img != null and not img.is_empty():
		img.generate_mipmaps()
		for i in all.size(): cells[all[i]] = Rect2(Vector2(i % COLS, i / COLS) * CELL, Vector2.ONE * CELL)
		sheet = ImageTexture.create_from_image(img)
	queue_free()

func _view(s: Vector2i) -> SubViewport:
	var v := SubViewport.new()
	v.size = s
	v.transparent_bg = true
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	return v

## Come sta in posa: chi e' alto si guarda quasi di fronte, chi e' sdraiato dall'alto, chi e' lungo di traverso. Riempie la casella.
static func pose(m: Mesh, mid: Vector2) -> Transform3D:
	var s := m.get_aabb().size
	var up := s.y > maxf(s.x, s.z) * 0.9
	var turn := 0.45
	if s.z > s.x * 1.9: turn = -0.80
	elif s.x > s.z * 1.9: turn = 0.72
	var b := Basis(Vector3.RIGHT, 0.38 if up else 1.02) * Basis(Vector3.UP, turn)
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for i in m.get_surface_count():
		for v: Vector3 in m.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			var q := b * v
			lo = lo.min(Vector2(q.x, q.y))
			hi = hi.max(Vector2(q.x, q.y))
	var k := 0.88 / maxf(hi.x - lo.x, hi.y - lo.y)
	var c := (lo + hi) * 0.5 * k
	return Transform3D(b.scaled(Vector3.ONE * k), Vector3(mid.x - c.x, -mid.y - c.y, 0))

## Disegna l'icona, se c'e'. Il colore chiesto conta solo per la trasparenza e per gli allarmi.
static func paint(o: CanvasItem, k: String, c: Vector2, col: Color, sc: float) -> bool:
	k = ALIAS.get(k, k)
	if sheet == null or not cells.has(k): return false
	if o.texture_filter != CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS: o.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS      # rimpicciolite senza sgranare
	var tone := Color.WHITE
	for w: Color in [Hud.RED, Hud.RED.lightened(0.15), Hud.YEL]:
		if Color(col, 1.0).is_equal_approx(w) and not Color(Bal.info(k).get("col", Color.WHITE), 1.0).is_equal_approx(w): tone = Color(1.25, 0.45, 0.38) if w != Hud.YEL else Color(1.25, 0.88, 0.45)
	o.draw_texture_rect_region(sheet, Rect2(c - Vector2.ONE * SIZE * 0.5 * sc, Vector2.ONE * SIZE * sc), cells[k], Color(tone, col.a))
	return true
