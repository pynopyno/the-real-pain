class_name CookUi
extends Control
## Il menu del fuoco, disposto come nel disegno del concept: sei ingredienti + pentola o padella → il piatto ↓ la porzione,
## sotto la griglia 8×5 con i soli ingredienti che si hanno. Finche' non si cuoce niente lascia lo zaino: qui si sceglie soltanto.
## Funziona sullo zaino di chi gioca oppure, al campo base, sul deposito (camp).

const W := 700.0
const H := 770.0
const C := 66.0
const ING := Vector2(34, 92)          ## griglia 3×2
const POT := Rect2(288, 92, 138, 138)
const DONE := Rect2(506, 108, 106, 106)
const BOWL := Rect2(410, 298, 72, 72)
const PART := Rect2(523, 298, 72, 72)
const GRID := Vector2(86, 408)        ## 8×5
const COLS := 8
const ROWS := 5

var hud: Hud                           ## solo per i caratteri: al campo non c'e'
var game: Game
var camp: Camp
var done: Callable                     ## al campo: cosa fare chiudendo
var v := ""                            ## "pot", "pan" o ""
var put: Array = []                    ## ingredienti scelti
var bowl := false                      ## c'e' una ciotola nel suo posto
var heat := -1.0                       ## secondi sul fuoco, -1 = spento
var tip: Tip
var _m := Vector2.ZERO
var _k := 1.0
var _o := Vector2.ZERO

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	tip = Tip.on(self, _ask)

func open(with := "") -> void:
	if game and (game.player == null or not game.player.alive or game.loading()): return
	if game: game.hud.ui.close()
	put = []
	heat = -1.0
	bowl = _have("bowl") > 0
	v = with
	if v == "" or _have(v) <= 0: v = "pot" if _have("pot") > 0 else ("pan" if _have("pan") > 0 else "")
	visible = true
	if game:
		game.menu_open = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.play("rope", -14.0, 1.3)

func close() -> void:
	if not visible: return
	visible = false
	heat = -1.0
	if game:
		game.menu_open = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif done.is_valid(): done.call()

# ------------------------------------------------- zaino o deposito

## Tutte le pile: [oggetto, quanti, d, riferimento]
func _rows() -> Array:
	if camp: return camp.P().stash.map(func(s): return [s[0], int(s[1]), float(s[2]), s])
	var out := []
	for b: Bag in [game.player.bag, game.player.sack]:
		if b: for s in b.st: out.append([s.k, s.n, float(s.d), s])
	return out

func _have(k: String) -> int:
	if k == "water": return 99 if camp else game.player.sips()
	var n := 0
	for r in _rows(): if r[0] == k: n += r[1]
	return n

## Toglie uno e dice quanto valeva (foraging di chi l'ha trovato).
func _take(k: String) -> float:
	if k == "water":
		if not camp: game.player.sip(1)
		return 0.0
	for r in _rows():
		if r[0] != k: continue
		if camp: camp.take(k, 1)
		else:
			var s: Dictionary = r[3]
			game.player._one(game.player.bag if game.player.bag.st.any(func(x): return is_same(x, s)) else game.player.sack, s)
		return maxf(0.0, r[2])
	return 0.0

func _give(k: String, d := -1.0) -> void:
	if camp: camp.put(k, 1, d, true)
	else: game.player.add_item(k, 1, d)

## Cambia una pila singola sul posto: la pentola che si riempie o si svuota non si sposta.
func _turn(ref, k: String, d: float) -> void:
	if ref is Dictionary: ref.k = k; ref.d = d
	else: ref[0] = k; ref[2] = d

func _learn(xp: float) -> void:
	if camp:
		if camp.main.hero.exists(): camp.main.hero.gain("cucina", xp)
		camp.main.save()
	else: game.player.learn("cucina", xp)

func _hero() -> Hero:
	return camp.main.hero if camp else game.player.hero

func _more() -> float:
	return (1.0 + _hero().v("food")) * _hero().skill("food")

# ------------------------------------------------------------ cucina

## Il piatto pronto: l'ultima pentola o padella piena. [k, n, d, ref] o vuoto.
var _last := ""
func full() -> Array:
	var out := []
	for r in _rows():
		if Cook.FULL.values().has(r[0]) and Cook.portions(r[2]) > 0 and (out.is_empty() or r[0] == _last and out[0] != _last): out = r
	return out

## Cio' che si vede nella griglia: [k, quanti liberi, percento di foraging], una casella per tipo.
func shelf() -> Array:
	var out := []
	for k: String in Cook.ING:
		var n := _have(k)
		if n <= 0: continue
		var lv := 0.0
		if k != "water":
			for r in _rows(): if r[0] == k: lv += maxf(0.0, r[2]) * r[1] / n
		out.append([k, n - put.count(k), lv])
	return out

## Media del foraging degli ingredienti scelti.
func _grade() -> int:
	if put.is_empty(): return 0
	var s := 0.0
	for x in shelf(): s += x[2] * put.count(x[0])
	return roundi(s / put.size())

func add(k: String) -> bool:
	if heat >= 0.0 or put.size() >= Cook.SLOTS or _have(k) <= put.count(k): return _no("")
	if v != "" and not Cook.fits(k, v): return _no("Non va in padella" if v == "pan" else "Non va in pentola")
	put.append(k)
	Sfx.play("pickup", -16.0, 1.2)
	return true

func pick(to: String) -> void:
	if heat >= 0.0: return
	if _have(to) <= 0:
		_no("")
		return
	v = to
	put = put.filter(func(k): return Cook.fits(k, v))      # cio' che non e' adatto torna giu'
	Sfx.play("ladder", -18.0, 1.4)

func ready_to() -> bool:
	return v != "" and _have(v) > 0 and put.size() >= Cook.LEAST and heat < 0.0

func boil() -> void:
	if not ready_to():
		_no("")
		return
	heat = 0.0
	Sfx.play("splat", -14.0, 0.6)

func _finish() -> void:
	heat = -1.0
	for k in Cook.ING: if put.count(k) > _have(k): return
	for r in _rows():
		if r[0] != v: continue
		var lv := 0.0
		for k in put: lv += _take(k) / put.size()
		_last = Cook.FULL[v]
		_turn(r[3], _last, Cook.pack(v, put, roundi(lv)))
		for k: String in put: if k.begins_with("l_"): _give("vial")      # per ultimo: riordinando lo zaino le pile rinascono
		break
	_learn(5.0 * put.size())
	put = []
	v = "pot" if _have("pot") > 0 else ("pan" if _have("pan") > 0 else "")
	Sfx.play("piton_ok", -8.0, 1.3)

## Una porzione nella ciotola.
func portion() -> bool:
	var f := full()
	if f.is_empty() or not bowl or _have("bowl") <= 0: return _no("")
	_take("bowl")
	var n := Cook.portions(f[2]) - 1
	var one := Cook.leave(f[2], 1)
	if n > 0: _turn(f[3], f[0], Cook.leave(f[2], n))
	else: _turn(f[3], Cook.EMPTY[f[0]], -1.0)
	_give("dish", one)
	if camp: camp.main.save()
	if n == 0 and v == "": v = Cook.EMPTY[f[0]]
	bowl = _have("bowl") > 0
	Sfx.play("splat", -14.0, 0.9)
	return true

func _no(t: String) -> bool:
	Sfx.play("empty", -14.0)
	if t != "" and game: game.hud.say(t, "", true)
	return false

# ------------------------------------------------------------ mouse

func _slot(i: int) -> Rect2: return Rect2(ING + Vector2(i % 3, i / 3) * (C + 6), Vector2(C, C))
func _cell(i: int) -> Rect2: return Rect2(GRID + Vector2(i % COLS, i / COLS) * C, Vector2(C, C)).grow(-3.0)
func _chip(i: int) -> Rect2: return Rect2(POT.position + Vector2(i * 72, POT.size.y + 8), Vector2(66, 48))
func _go() -> Rect2: return Rect2(434, 134, 62, 54)

func _process(dt: float) -> void:
	if not visible: return
	if game and (game.player == null or not game.player.alive or not game.player.can_cook()):
		close()
		return
	if heat >= 0.0:
		heat += dt
		if heat >= Cook.BOIL: _finish()
	bowl = bowl and _have("bowl") > 0
	_k = minf(1.0, minf(size.x / (W + 20.0), (size.y - 20.0) / H))
	_o = Vector2((size.x - W * _k) * 0.5, maxf(6.0, (size.y - H * _k) * 0.5 - (40.0 if game else 0.0)))
	_m = (get_local_mouse_position() - _o) / _k
	queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if not visible or not e is InputEventMouseButton: return
	accept_event()
	if not e.pressed or not e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]: return
	press((e.position - _o) / _k, e.shift_pressed)

func press(m: Vector2, many := false) -> void:
	if Rect2(W - 58, 14, 44, 44).has_point(m): close(); return
	var s := shelf()
	for i in mini(s.size(), COLS * ROWS):
		if _cell(i).has_point(m):
			while add(s[i][0]) and many and put.size() < Cook.SLOTS and _have(s[i][0]) > put.count(s[i][0]): pass
			return
	for i in Cook.SLOTS:
		if _slot(i).has_point(m) and i < put.size() and heat < 0.0:
			put.remove_at(i)
			Sfx.play("pickup", -16.0, 0.9)
			return
	for i in 2: if _chip(i).has_point(m): pick(["pot", "pan"][i]); return
	if POT.has_point(m): pick("pan" if v == "pot" and _have("pan") > 0 else "pot")
	elif _go().has_point(m): boil()
	elif DONE.has_point(m):
		var f := full()
		if f.is_empty(): boil()
		elif game:      # in mano, da posare per tutti
			game.player.use_from(game.player.bag if game.player.bag.st.any(func(x): return is_same(x, f[3])) else game.player.sack, f[3], game.hud.ui)
			close()
	elif BOWL.has_point(m):
		if _have("bowl") > 0: bowl = not bowl; Sfx.play("pickup", -16.0, 1.1)
		else: _no("")
	elif PART.has_point(m): portion()

# ------------------------------------------------------------ disegno

func _txt(p: Vector2, t: String, sz := 18, col := Hud.BONE, f: Font = Tip.f_b, w := -1.0, al := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(f, p, t, al, w, sz, col)

func _box(r: Rect2, on := false, col := Hud.ROW) -> void:
	draw_rect(r, col)
	draw_rect(r, Hud.OCHRE if on or r.has_point(_m) else Color(Hud.BONE, 0.22), false, 2.0)

func _ic(k: String, c: Vector2, sc: float, a := 1.0) -> void:
	Hud.draw_icon(self, k, c, Color(Bal.info(k).get("col", Hud.BONE), a), sc)

func _arrow(a: Vector2, b: Vector2, col: Color, w := 5.0) -> void:
	var d := (b - a).normalized()
	draw_line(a, b - d * 12.0, col, w)
	draw_colored_polygon(PackedVector2Array([b, b - d * 16.0 + d.orthogonal() * 11.0, b - d * 16.0 - d.orthogonal() * 11.0]), col)

func _no_sign(c: Vector2, r := 14.0) -> void:
	draw_line(c + Vector2(-r, r), c + Vector2(r, -r), Color(Hud.RED, 0.8), 3.0)

func _draw() -> void:
	if not visible or game and game.player == null: return
	if camp: draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.6))
	draw_set_transform(_o, 0.0, Vector2.ONE * _k)
	draw_rect(Rect2(0, 0, W, H), Color(Hud.PANEL, 0.97))
	draw_rect(Rect2(0, 0, W, H), Color(Hud.OCHRE, 0.5), false, 2.0)
	_ic("fire", Vector2(54, 40), 0.8)
	_txt(Vector2(84, 52), "Cucina", 34, Hud.BONE, Tip.f_t)
	_txt(Vector2(W - 58, 48), "×", 40, Hud.BONE if Rect2(W - 58, 14, 44, 44).has_point(_m) else Hud.DIM, Tip.f_h, 44, HORIZONTAL_ALIGNMENT_CENTER)
	# ingredienti scelti
	for i in Cook.SLOTS:
		var r := _slot(i)
		_box(r)
		if i < put.size(): _ic(put[i], r.get_center(), 1.05)
	_txt(Vector2(252, 176), "+", 44, Hud.DIM, Tip.f_h)
	# pentola o padella
	_box(POT, v != "")
	if v != "": _ic(v, POT.get_center(), 2.3)
	else: for i in 2:
		_ic(["pot", "pan"][i], POT.get_center() + Vector2(-30 + i * 60, 0), 1.0, 0.25)
		_no_sign(POT.get_center() + Vector2(-30 + i * 60, 0), 20.0)
	for i in 2:
		var k: String = ["pot", "pan"][i]
		var n := _have(k)
		_box(_chip(i), v == k and n > 0)
		_ic(k, _chip(i).get_center(), 0.75, 1.0 if n > 0 else 0.22)
	# il fuoco: la freccia si riempie
	var can := ready_to()
	_arrow(Vector2(436, 161), Vector2(496, 161), Color(Hud.BONE, 0.2) if not can else Hud.YEL, 7.0)
	if heat >= 0.0: _arrow(Vector2(436, 161), Vector2(436 + 60.0 * maxf(0.3, heat / Cook.BOIL), 161), Hud.YEL, 7.0)
	if can or heat >= 0.0: _ic("fire", Vector2(464, 128 + sin(Time.get_ticks_msec() * 0.008) * 2.0), 0.55)
	if can: _txt(Vector2(434, 196), "Cuoci", 18, Hud.YEL, Tip.f_h, 62, HORIZONTAL_ALIGNMENT_CENTER)
	# il piatto
	var f := full()
	_box(DONE, not f.is_empty())
	if not f.is_empty():
		_ic(f[0], DONE.get_center(), 1.7)
		_quarters(DONE.position + Vector2(9, DONE.size.y - 15), Cook.portions(f[2]))
		_txt(Vector2(DONE.position.x - 50, DONE.position.y - 10), Cook.title(f[2]), 17, Hud.BONE, Tip.f_h, DONE.size.x + 100, HORIZONTAL_ALIGNMENT_CENTER)
	elif put.size() >= Cook.LEAST and v != "": _ic(Cook.FULL[v], DONE.get_center(), 1.7, 0.25)
	_arrow(Vector2(559, 224), Vector2(559, 290), Hud.DIM if f.is_empty() or not bowl else Hud.YEL)
	# ciotola vuota → porzione
	var nb := _have("bowl")
	_box(BOWL, bowl)
	_ic("bowl", BOWL.get_center(), 1.1, 1.0 if bowl else 0.25)
	if nb <= 0: _no_sign(BOWL.get_center())
	else: _txt(BOWL.end + Vector2(-68, -5), "×%d" % nb, 16, Hud.BONE, Tip.f_h, 64, HORIZONTAL_ALIGNMENT_RIGHT)
	_arrow(Vector2(488, 334), Vector2(517, 334), Hud.DIM, 4.0)
	_box(PART, bowl and not f.is_empty())
	if bowl and not f.is_empty(): _ic("dish", PART.get_center(), 1.1)
	_sum(f)
	# cio' che si ha
	var s := shelf()
	for i in COLS * ROWS:
		var r := _cell(i)
		draw_rect(r, Color(Hud.ROW, 0.6))
		draw_rect(r, Color(Hud.BONE, 0.10), false, 1.5)
		if i >= s.size(): continue
		var ok: bool = s[i][1] > 0 and (v == "" or Cook.fits(s[i][0], v))
		if r.has_point(_m) and ok: draw_rect(r, Hud.OCHRE, false, 2.0)
		_ic(s[i][0], r.get_center() - Vector2(0, 3), 0.95, 1.0 if ok else 0.22)
		if v != "" and not Cook.fits(s[i][0], v): _no_sign(r.get_center())
		_txt(r.end + Vector2(-60, -4), "∞" if s[i][0] == "water" and camp else str(s[i][1]), 16, Hud.BONE if ok else Hud.DIM, Tip.f_h, 56, HORIZONTAL_ALIGNMENT_RIGHT)
		if s[i][2] >= 0.5:
			var t := "+%d%%" % roundi(s[i][2])
			draw_rect(Rect2(r.position, Vector2(Tip.f_h.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 7.0, 17)), Color(Hud.NIGHT, 0.9))
			_txt(r.position + Vector2(4, 14), t, 14, Hud.SLIME, Tip.f_h)
	if s.is_empty(): _txt(Vector2(86, 446), "Nessun ingrediente: carne, zampe, funghi, radici, muschio, liquidi.", 18, Hud.DIM, Tip.f_b, COLS * C, HORIZONTAL_ALIGNMENT_CENTER)
	draw_set_transform(Vector2.ZERO)

func _quarters(p: Vector2, n: int) -> void:
	for i in Cook.PORTIONS: draw_rect(Rect2(p + Vector2(i * 23, 0), Vector2(19, 6)), Hud.YEL if i < n else Color(Hud.BONE, 0.2))

## Bonus sommati: di cio' che si sta componendo, o del piatto gia' pronto.
func _sum(f: Array) -> void:
	var d: float = Cook.pack(v if v != "" else "pot", put, _grade()) if not put.is_empty() else (f[2] if not f.is_empty() else -1.0)
	if d < 0.0:
		_txt(Vector2(34, 268), "Scegli almeno due ingredienti", 17, Hud.DIM)
		return
	var F := Cook.food(d)
	var y := 262.0
	if not put.is_empty(): _txt(Vector2(34, y), Cook.title(d), 19, Hud.BONE, Tip.f_h, 250)
	else: _txt(Vector2(34, y), "Ogni porzione, 5 minuti", 17, Hud.DIM)
	var l := Cook.bonus(F.fx, _more())
	for i in l.size(): _txt(Vector2(34, y + 22 + i * 19), l[i], 16, Hud.SLIME, Tip.f_b, 350)

func _ask() -> Dictionary:
	if not visible: return {}
	var own := func(k): return _have(k)
	var s := shelf()
	for i in mini(s.size(), COLS * ROWS):
		if _cell(i).has_point(_m): return {"k": s[i][0], "d": s[i][2], "own": own, "acts": ["[Clic] aggiungi    [Shift+Clic] fino a sei"] if v == "" or Cook.fits(s[i][0], v) else ["Non va in padella" if v == "pan" else "Non va in pentola"]}
	for i in put.size():
		if _slot(i).has_point(_m): return {"k": put[i], "own": own, "acts": ["[Clic] togli"]}
	for i in 2:
		if _chip(i).has_point(_m): return {"k": ["pot", "pan"][i], "own": own, "acts": ["[Clic] usa questa"] if _have(["pot", "pan"][i]) > 0 else ["Non ce l'hai"]}
	if POT.has_point(_m) and v == "": return {"title": "Pentola o padella", "text": "Ne serve una vuota. Si costruisce, si trova fra i rifiuti o si compra."}
	if _go().has_point(_m): return {"title": "Cuoci", "text": "Gli ingredienti si sommano: ognuno porta il suo bonus a tutte e quattro le porzioni."}
	var f := full()
	if DONE.has_point(_m): return {"title": "Il piatto", "text": "Compare qui quando è cotto."} if f.is_empty() else {"k": f[0], "d": f[2], "own": own, "acts": ["[Clic] prendi in mano, per posarla a terra"] if game else []}
	if BOWL.has_point(_m): return {"k": "bowl", "own": own, "acts": ["[Clic] mettila o toglila"] if _have("bowl") > 0 else ["Non ce l'hai"]}
	if PART.has_point(_m): return {"title": "Porzione", "text": "Con una ciotola vuota qui accanto, prendi un quarto del piatto."} if f.is_empty() or not bowl else {"k": "dish", "d": Cook.leave(f[2], 1), "own": own, "acts": ["[Clic] prendi la porzione"]}
	return {}
