class_name BagUi
extends Control
## Zaino, borsa e costruzione. Il mondo non si ferma mentre e' aperto.

const Z := 54.0
const W := 1490.0
const H := 760.0
const ZONES := [Color(0.20, 0.42, 0.24, 0.55), Color(0.17, 0.30, 0.47, 0.55), Color(0.55, 0.32, 0.10, 0.55), Color(0.55, 0.32, 0.10, 0.55), Color(0.55, 0.32, 0.10, 0.55), Color(0.55, 0.32, 0.10, 0.55)]
const GRID := Vector2(620, 100)       ## casella (0, 0) dello zaino
const SACK := Vector2(1105, 100)
const HELP := ["WASD  muoviti, arrampicati", "Shift  corri      C  accovacciati", "Tasto destro  afferra o lascia la parete", "Spazio  salta, slancio in parete", "Clic  usa ciò che hai in mano", "R  ricarica      V  colpo in mischia", "1, 2  armi      Q  picchetti      3  machete", "Q (tieni)  picchetti, corda, scala, piccozza, rampino", "G  accessori: melma, pietre, schiuma (tieni: scegli)", "4 piccozza   5 corda   6 scala   7 razione", "8 benda   9 schiuma   0 lampada", "Rotella  scorre ciò che possiedi", "E  interagisci, fruga, agganciati", "Z  sgancia corda o cordino", "X (tieni)  recupera corda, picchetto, scala", "H  posa la borsa (con Tab aperto: lo zaino)", "F  torcia      K  scheda e perk", "T (tieni)  teletrasporto alla base"]

var hud: Hud
var game: Game
var help := false
var _drag := {}       ## {s, from, x, y, r}: pila sollevata e dove tornare
var _m := Vector2.ZERO
var _k := 1.0
var _o := Vector2.ZERO

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

func p() -> Player:
	return game.player

func toggle() -> void:
	if visible: close()
	elif p() and p().alive and not game.loading():
		visible = true
		game.menu_open = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		Sfx.play("rope", -14.0, 1.3)

func close() -> void:
	if not visible: return
	_back()
	visible = false
	game.menu_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(_dt: float) -> void:
	if not visible: return
	if p() == null or not p().alive:
		_drag = {}
		close()
		return
	# in alto: vita, stamina e mani restano visibili
	_k = minf(1.0, minf(size.x / (W + 20.0), (size.y - 126.0) / H))
	_o = Vector2((size.x - W * _k) * 0.5, 12.0)
	_m = (get_local_mouse_position() - _o) / _k
	queue_redraw()

func _bags() -> Array:
	return [[p().bag, GRID]] + ([[p().sack, SACK]] if p().sack else [])

func _cell(q: Vector2, org: Vector2) -> Vector2i:
	return Vector2i(((q - org) / Z).floor())

## [contenitore, pila] sotto il mouse.
func _under() -> Array:
	for b in _bags():
		var s: Dictionary = b[0].at(_cell(_m, b[1]))
		if not s.is_empty(): return [b[0], s]
	return []

func _back() -> void:
	if _drag.is_empty(): return
	var s: Dictionary = _drag.s
	s.r = _drag.r
	_drag.from.st.append(s)
	_drag = {}

func _gui_input(e: InputEvent) -> void:
	if not visible or p() == null: return
	if e is InputEventMouseMotion: _m = (e.position - _o) / _k
	if not e is InputEventMouseButton: return
	accept_event()
	_m = (e.position - _o) / _k
	if e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed: _press(e.shift_pressed)
		elif not _drag.is_empty(): _release()
	elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
		if not _drag.is_empty(): _turn()
		else:
			var u := _under()
			if not u.is_empty(): p().use_from(u[0], u[1], self)

func _unhandled_key_input(e: InputEvent) -> void:
	if not visible or not e is InputEventKey or not e.pressed or e.echo: return
	if e.physical_keycode == KEY_R:
		if _drag.is_empty(): p().bag.sort()
		else: _turn()
	elif e.physical_keycode == KEY_H and _drag.is_empty():
		if p().sack: p().put_down()
		else: p().doff()
	elif e.physical_keycode == KEY_X and _drag.is_empty():
		var u := _under()
		if not u.is_empty(): p().scrap(u[0], u[1])

func _turn() -> void:
	_drag.s.r = not _drag.s.r

func _press(quick: bool) -> void:
	if Rect2(28, 24, 200, 44).has_point(_m): help = false; return
	if Rect2(240, 24, 160, 44).has_point(_m): help = true; return
	if Rect2(W - 190, 20, 170, 44).has_point(_m):
		close()
		hud.sheet.toggle()
		return
	if not help:
		for i in Bal.RECIPES.size():
			if _row(i).has_point(_m): p().craft(i); return
	var u := _under()
	if u.is_empty(): return
	var s: Dictionary = u[1]
	if quick and p().sack:
		var to: Bag = p().sack if is_same(u[0], p().bag) else p().bag
		_take(u[0], s)
		s.n = to.add(s.k, s.n, s.d)
		if s.n > 0: u[0].st.append(s)
		return
	_take(u[0], s)
	_drag = {"s": s, "from": u[0], "r": s.r}

func _take(b: Bag, s: Dictionary) -> void:
	for i in b.st.size():
		if is_same(b.st[i], s):
			b.st.remove_at(i)
			return

func _corner(org: Vector2) -> Vector2i:
	var z := Vector2(Bag.size_of(_drag.s.k, _drag.s.r))
	return Vector2i(((_m - z * Z * 0.5 - org) / Z).round())

func _release() -> void:
	var s: Dictionary = _drag.s
	for b in _bags():
		var c := _corner(b[1])
		if b[0].fits(s.k, c.x, c.y, s.r):
			s.x = c.x; s.y = c.y
			b[0].st.append(s)
			_drag = {}
			Sfx.play("pickup", -18.0, 1.1)
			return
		var t: Dictionary = b[0].at(_cell(_m, b[1]))
		var most: int = Bal.info(s.k).get("stack", 1)
		if not t.is_empty() and t.k == s.k and t.n < most:
			var m := mini(s.n, most - t.n)
			t.n += m; s.n -= m
			if s.n > 0: _back()
			_drag = {}
			return
	if not Rect2(0, 0, W, H).has_point(_m):
		_drag = {}
		p().toss(s.k, s.n, s.d)
		return
	_back()

func _row(i: int) -> Rect2:
	return Rect2(28, 82 + i * 40, 430, 36)

func _txt(pos: Vector2, t: String, sz := 20, col := Hud.BONE, f: Font = null) -> void:
	draw_string(f if f else hud.f_b, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

func _draw() -> void:
	var pl := p()
	if pl == null: return
	draw_set_transform(_o, 0.0, Vector2.ONE * _k)
	draw_rect(Rect2(0, 0, W, H), Color(0.025, 0.022, 0.022, 0.95))
	_txt(Vector2(28, 56), "Costruisci", 34, Hud.BONE if not help else Hud.DIM, hud.f_t)
	_txt(Vector2(250, 56), "Comandi", 34, Hud.BONE if help else Hud.DIM, hud.f_t)
	_txt(Vector2(W - 180, 54), "Scheda  [K]", 26, Hud.YEL if Rect2(W - 190, 20, 170, 44).has_point(_m) or not pl.hero.d.get("pend", []).is_empty() else Hud.DIM, hud.f_h)
	if help:
		for i in HELP.size(): _txt(Vector2(28, 112 + i * 34), HELP[i], 21)
	else:
		for i in Bal.RECIPES.size(): _recipe(i, pl)
	_txt(GRID + Vector2(0, -44), "Zaino" if pl.bag.kind else "Tasche", 34, Hud.BONE, hud.f_t)
	_txt(GRID + Vector2(110, -46), "[R] riordina" + ("    [H] posa la borsa" if pl.sack else ("    [H] togli lo zaino" if pl.bag.kind else "")), 18, Hud.DIM)
	if pl.bag.kind == 0: _txt(GRID + Vector2(0, 220), "Non hai uno zaino: %s e te lo fai." % Bal.list(Bal.FIRST_PACK.need), 20, Hud.YEL)
	_grid(pl.bag, GRID)
	if pl.sack:
		_txt(SACK + Vector2(0, -44), "Borsa in mano", 30, Hud.BONE, hud.f_t)
		_grid(pl.sack, SACK)
	var kg := pl.weight()
	_txt(Vector2(GRID.x, 520), "%d/%d Kg" % [ceili(kg), int(pl.carry_limit())], 28, Hud.RED, hud.f_h)
	_txt(Vector2(GRID.x + 150, 518), "Bottino %d crediti" % pl.loot_value(), 21, Hud.YEL)
	if not hud._msgs.is_empty(): _txt(Vector2(GRID.x, H - 24), hud._msgs[-1][0], 20, Hud.BONE)
	if not _drag.is_empty():
		var z := Vector2(Bag.size_of(_drag.s.k, _drag.s.r)) * Z
		for b in _bags():
			var c := _corner(b[1])
			if b[0].cells.has(c): draw_rect(Rect2(b[1] + Vector2(c) * Z, z), Color(0.4, 0.9, 0.4, 0.25) if b[0].fits(_drag.s.k, c.x, c.y, _drag.s.r) else Color(0.9, 0.2, 0.2, 0.25))
		_stack(_drag.s, _m - z * 0.5, 0.75)
		_txt(Vector2(GRID.x, 566), "[R] gira    fuori dal riquadro: lascia a terra", 20, Hud.DIM)
		return
	var u := _under()
	if u.is_empty():
		_txt(Vector2(GRID.x, 566), "Trascina gli oggetti. Fuori dal riquadro li lasci a terra.", 20, Hud.DIM)
		return
	var I := Bal.info(u[1].k)
	_txt(Vector2(GRID.x, 572), I.name, 28, Hud.BONE, hud.f_h)
	_txt(Vector2(GRID.x, 602), I.get("text", ""), 20, Color(Hud.BONE, 0.8))
	var l := "%.1f kg" % (I.kg * u[1].n)
	if u[1].d > 0: l += "    ancora %d usi" % u[1].d
	if I.has("val"): l += "    vale %d crediti" % I.val
	_txt(Vector2(GRID.x, 632), l, 20, Hud.DIM)
	l = ""
	if u[1].k in Bal.HAND_ITEMS: l = "[Clic destro] prendi in mano    "
	elif I.has("use"): l = "[Clic destro] %s    " % I.use
	if Bal.SCRAP.has(u[1].k): l += "[X] smonta: " + Bal.list(Bal.SCRAP[u[1].k]) + "    "
	if pl.sack: l += "[Shift+Clic] sposta"
	_txt(Vector2(GRID.x, 664), l, 20, Hud.YEL)

func _recipe(i: int, pl: Player) -> void:
	var r := pl.recipe(i)
	var ok := pl.can_craft(i)
	var b := _row(i)
	draw_rect(b, Color(0.45, 0.09, 0.06, 0.9) if ok and b.has_point(_m) else Color(0.09, 0.075, 0.07, 1.0 if ok else 0.4))
	var nm: String = r.name if r.has("name") else Bal.info(r.out).name
	if not game.main.knows(r.out):
		_txt(b.position + Vector2(10, 25), nm, 20, Color(Hud.BONE, 0.25), hud.f_h)
		_txt(Vector2(b.end.x - 170, b.position.y + 25), "schema da trovare", 18, Color(Hud.YEL, 0.5))
		return
	if r.get("n", 1) > 1: nm = "%d %s" % [r.n, nm]
	_txt(b.position + Vector2(10, 25), nm, 20, (Hud.YEL if r.out == "pack" and pl.bag.kind == 0 else Hud.BONE) if ok else Color(Hud.BONE, 0.4), hud.f_h)
	var x := b.end.x - 8.0
	var ks: Array = r.need.keys()
	ks.reverse()
	for k in ks:      # simbolo e "quanti ne hai / quanti ne servono"
		var have := pl.have(k)
		var t := "%d/%d" % [have, r.need[k]]
		x -= hud.f_b.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		_txt(Vector2(x, b.position.y + 25), t, 17, Hud.SLIME if have >= r.need[k] else Color(0.9, 0.4, 0.3, 0.8))
		x -= 16
		hud._icon(k, Vector2(x, b.position.y + 18), Bal.info(k).get("col", Hud.BONE), self, 0.5)
		x -= 20
	if b.has_point(_m) and _under().is_empty():
		_txt(Vector2(28, H - 22), "Servono: " + Bal.list(r.need), 20, Hud.YEL)

func _grid(b: Bag, org: Vector2) -> void:
	for c: Vector2i in b.cells:
		var r := Rect2(org + Vector2(c) * Z, Vector2.ONE * Z).grow(-1.5)
		draw_rect(r, ZONES[1 if b.kind == 10 else b.cells[c]])
		draw_rect(r, Color(0, 0, 0, 0.5), false, 1.0)
	for s in b.st: _stack(s, org + Vector2(s.x, s.y) * Z, 1.0)

func _stack(s: Dictionary, pos: Vector2, a: float) -> void:
	var r := Rect2(pos, Vector2(Bag.size_of(s.k, s.r)) * Z).grow(-3.0)
	var I := Bal.info(s.k)
	var col: Color = I.get("col", Hud.BONE)
	draw_rect(r, Color(0.07, 0.065, 0.06, 0.92 * a))
	draw_rect(r, Color(col, 0.55 * a), false, 1.5)
	var z := Bag.size_of(s.k, s.r)
	hud._icon(s.k, r.get_center(), Color(col, a), self, 0.85 if maxi(z.x, z.y) == 1 else (1.7 if mini(z.x, z.y) > 1 else 1.15))
	if s.n > 1 or I.get("stack", 1) > 1:
		var t := str(s.n)
		_txt(r.end - Vector2(hud.f_h.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 4, 5), t, 18, Color(Hud.BONE, a), hud.f_h)
	if s.d > 0 and I.has("uses"):
		draw_rect(Rect2(r.position + Vector2(3, r.size.y - 6), Vector2((r.size.x - 6) * s.d / float(I.uses), 3)), Hud.YEL)
