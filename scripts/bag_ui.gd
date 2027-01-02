class_name BagUi
extends Control
## Inventario come nel concept: costruzione, equipaggiamento con le statistiche, griglia a zone. Il mondo non si ferma mentre e' aperto.

const Z := 44.0
const W := 1440.0
const H := 760.0
## Colori delle zone (Bag.BASE...): tasche verdi, zaino petrolio, ampliamenti ocra, ninnoli rosso scuro, cintura muschio.
const ZONES := [Hud.LEAF, Hud.PETROL, Hud.OCHRE, Hud.BLOOD, Hud.MOSS]
const GRID := Vector2(858, 144)       ## casella (0, 0) dello zaino
const SACK := Vector2(1240, 144)
const HELD := Rect2(1346, 24, 70, 70)       ## cio' che si impugna senza averlo messo via
const LEFT := 770.0
const HEAD := [28.0, 186.0, 332.0, 470.0]      ## titoli della colonna di sinistra
const BAR := 612.0                    ## riga sotto la griglia
const HELP := ["WASD  muoviti, arrampicati", "Shift  corri      C  accovacciati", "Clic destro  afferra o lascia la parete", "Destro tenuto  mira o para; in parete, estrae l'arma", "Spazio  salta, slancio in parete", "Clic  usa ciò che hai in mano", "Arco: tieni il clic per tendere, lascia per scoccare", "R  ricarica      V  colpo in mischia", "1 … 8  slot rapidi: li riempi tu da qui", "Q  picchetti (tieni: corda, scala, piccozza, rampino)", "G  borse porta melma (ancora G: la prossima); destro mira, sinistro tenuto dà forza", "B  rune e canti (tieni: scegli), clic per usarli", "Rotella  scorre ciò che possiedi", "E  interagisci, fruga, agganciati", "Z  sgancia corda o cordino", "X (tieni)  recupera corda, picchetto, scala; svuota la borsa in mano", "H  posa la borsa (con Tab aperto: lo zaino)", "Y  segno sulla parete", "F  torcia      K  scheda e perk      M  mappa", "T (tieni)  teletrasporto alla base"]
## Posti dell'equipaggiamento, disposti come nel disegno.
const SLOT := {
	"head": Rect2(582, 72, 62, 62), "body": Rect2(582, 140, 62, 62), "handl": Rect2(522, 149, 44, 44), "handr": Rect2(660, 149, 44, 44),
	"belt1": Rect2(571, 208, 40, 40), "belt2": Rect2(615, 208, 40, 40), "legs": Rect2(582, 254, 62, 62), "feet": Rect2(582, 322, 62, 62),
	"gun1": Rect2(488, 262, 36, 36), "gun2": Rect2(488, 304, 36, 36), "blade1": Rect2(702, 262, 36, 36), "blade2": Rect2(702, 304, 36, 36),
	"acc1": Rect2(530, 262, 36, 36), "acc2": Rect2(530, 304, 36, 36), "acc3": Rect2(530, 346, 36, 36), "acc4": Rect2(660, 262, 36, 36), "acc5": Rect2(660, 304, 36, 36), "acc6": Rect2(660, 346, 36, 36),
	"sling1": Rect2(702, 346, 36, 36), "sling2": Rect2(702, 388, 36, 36), "sling3": Rect2(702, 430, 36, 36),
}
## A cosa serve un posto vuoto dell'equipaggiamento.
const SPOT := {"head": "Caschi, cappucci, maschere.", "body": "Giacche e protezioni.", "hand": "Guanti. Nella mano sinistra sta anche lo scudo.", "belt": "Cinture e marsupi: aprono caselle e slot rapidi.", "legs": "Pantaloni.",
	"feet": "Scarponi e ramponi.", "acc": "Ninnoli e reperti: ognuno dà un piccolo vantaggio, i doppioni non valgono.", "gun": "Lenti, canne, molle: valgono per ogni arma a distanza.", "blade": "Fili, contrappesi, fasciature: valgono per ogni arma da mischia.", "sling": "Con [G] la impugni e passi dall'una all'altra. Ognuna tiene dieci unità di una cosa sola."}
const NEEDS := [["Sazietà", "Sotto un terzo la stamina cala. Mangia: il cibo cotto dà anche un vantaggio per qualche minuto."], ["Idratazione", "Sotto un terzo riprendi fiato più piano. Bevi dalla borraccia, si riempie dove c'è acqua."], ["Pasto", "Il vantaggio dell'ultima cosa mangiata, e quanto dura ancora."]]
const PACK := Rect2(577, 392, 72, 66)
const TIDY := Rect2(LEFT + 160, 30, 156, 34)      ## pulsante Riordina
const FIRE := Rect2(28, 268, 430, 54)          ## scheda Cucina: apre il menu del fuoco

var hud: Hud
var game: Game
var help := false
var deeds := false    ## colonna di sinistra sui contratti
var tab := 0          ## costruzione: 0 attrezzi, 1 vestiti, 2 cucina, 3 alchimia, 4 armi
var tip: Tip          ## riquadro accanto al mouse
var _drag := {}       ## {s, from, r}: pila sollevata e dove tornare; da un posto addosso: {s, slot}
var _ask_n := {}      ## quanti metterne nella borsa: {to, b, s, at}
var _m := Vector2.ZERO
var _k := 1.0
var _o := Vector2.ZERO

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	tip = Tip.on(self, _ask)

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
	_ask_n = {}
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
	# sotto restano visibili vita, stamina, mani e slot rapidi
	_k = minf(1.0, minf(size.x / (W + 20.0), (size.y - 156.0) / H))
	_o = Vector2((size.x - W * _k) * 0.5, 6.0)
	_m = (get_local_mouse_position() - _o) / _k
	queue_redraw()

func _bags() -> Array:
	return [[p().bag, GRID]] + ([[p().sack, SACK]] if p().sack else [])

func _cell(q: Vector2, org: Vector2) -> Vector2i:
	return Vector2i(((q - org) / Z).floor())

## [contenitore, pila] sotto il mouse.
func _under() -> Array:
	if HELD.has_point(_m) and not p().bag.held().is_empty(): return [p().bag, p().bag.held()]
	for b in _bags():
		var s: Dictionary = b[0].at(_cell(_m, b[1]))
		if not s.is_empty(): return [b[0], s]
	return []

## Posto dell'equipaggiamento sotto il mouse, o "".
func _slot() -> String:
	for s in SLOT:
		if SLOT[s].has_point(_m): return s
	return ""

func _back() -> void:
	if _drag.is_empty(): return
	if not _drag.has("slot"):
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
	if not _ask_n.is_empty():      # prima si risponde
		if e.pressed: _answer(e.button_index == MOUSE_BUTTON_LEFT)
		return
	if e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed: _press(e.shift_pressed)
		elif not _drag.is_empty(): _release(hud.quick_at(e.position))
	elif e.button_index == MOUSE_BUTTON_RIGHT and e.pressed:
		if not _drag.is_empty(): _turn()
		elif _slot() != "":
			var x := p().unequip(_slot())
			if not x.is_empty(): p().add_item(x.k, 1, x.d)
		elif PACK.has_point(_m): p().doff()
		else:
			var u := _under()
			if u.is_empty(): return
			if _held_by_charm(u): return
			p().use_from(u[0], u[1], self)

func _unhandled_key_input(e: InputEvent) -> void:
	if not visible or not e is InputEventKey or not e.pressed or e.echo: return
	if not _ask_n.is_empty():
		if e.physical_keycode == KEY_ESCAPE: _ask_n = {}
		return
	var u := _under()
	if e.physical_keycode == KEY_R:
		if _drag.is_empty(): _tidy()
		else: _turn()
	elif not _drag.is_empty(): return
	elif e.physical_keycode == KEY_H:
		if p().sack: p().put_down()
		else: p().doff()
	elif e.physical_keycode == KEY_X:
		if not u.is_empty(): p().scrap(u[0], u[1])
	elif e.physical_keycode >= KEY_1 and e.physical_keycode <= KEY_8 and not u.is_empty(): _assign(e.physical_keycode - KEY_1, u[1].k)

func _assign(i: int, k: String) -> void:
	if p().set_quick(i, k): return
	hud.say("Slot %d: cintura migliore" % (i + 1) if i >= p().gear.quick() else "Solo cose da usare in mano", "belt", true)

## Un ninnolo non si toglie finche' c'e' qualcosa nell'angolo che tiene aperto.
func _held_by_charm(u: Array) -> bool:
	if u[1].k != "charm" or u[0].cells.get(Vector2i(u[1].x, u[1].y), -1) != Bag.PLUS or not u[0].charm_stuck(): return false
	hud.say("Svuota le caselle rosse", "pack", true)
	return true

func _turn() -> void:
	_drag.s.r = not _drag.s.r

## Unisce le pile uguali e mette tutto vicino, nello zaino e nella borsa in mano.
func _tidy() -> void:
	var done := true
	for b in _bags(): done = b[0].sort() and done
	Sfx.play("pickup" if done else "empty", -14.0, 0.9)
	if not done: hud.say("Più ordinato di così non entra", "pack", true)

func _press(quick: bool) -> void:
	if TIDY.has_point(_m):
		_tidy()
		return
	for i in 3:
		if Rect2(HEAD[i], 24, HEAD[i + 1] - HEAD[i] - 12, 40).has_point(_m): help = i == 2; deeds = i == 1; return
	for i in 3:
		if _check(i).has_point(_m):
			if i == 0:
				close()
				hud.sheet.toggle()
			else: help = i == 2; deeds = false
			return
	if not help and not deeds:
		if tab == 2 and FIRE.has_point(_m):
			if p().can_cook():
				close()
				hud.cook.open()
			else: hud.say("Serve un fuoco vicino", "fire", true)
			return
		for i in 5:
			if _tab(i).has_point(_m): tab = i; return
		for i in Bal.RECIPES.size():
			if _shown(i) and _row(i).has_point(_m): p().craft(i); return
	var at := _slot()
	if at != "":
		if p().gear.on.has(at): _drag = {"s": {"k": p().gear.on[at].k, "n": 1, "r": false, "d": p().gear.on[at].d}, "slot": at}
		return
	var u := _under()
	if u.is_empty() or _held_by_charm(u): return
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

func _release(bar: int) -> void:
	var s: Dictionary = _drag.s
	if bar >= 0:      # lasciato su uno slot rapido
		_back()
		_assign(bar, s.k)
		return
	var at := _slot()
	var to := _pouch_here()
	if not to.is_empty() and Sling.UNITS.has(s.k) and not _drag.has("slot"):
		_pour(to)
		return
	if _drag.has("slot"):
		_move_worn(s, at)
		return
	if at != "":
		if not Gear.takes(at, s.k): _back()
		elif Gear.SLOTS[at][0] in ["acc", "belt"] and p().gear.worn(s.k):
			hud.say("Già indossato", s.k, true)
			_back()
		else:
			var d: float = s.d
			if s.n > 1: s.n -= 1; _back()      # di una pila se ne indossa uno
			_drag = {}
			p().equip(at, s.k, d)
		return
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
		if not t.is_empty() and t.k == s.k and t.n < most and Bag.same(s.k, t.d, s.d):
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

## La borsa porta melma sotto il mouse, addosso o nello zaino: {k, d}, {} se non c'e'.
func _pouch_here() -> Dictionary:
	var at := _slot()
	if at in Sling.SLOTS: return p().gear.on.get(at, {})
	var u := _under()
	return u[1] if not u.is_empty() and u[1].k == Sling.K else {}

## Lasciato su una borsa: uno entra subito, di una pila si chiede quanti.
func _pour(to: Dictionary) -> void:
	var s: Dictionary = _drag.s
	var b: Bag = _drag.from
	_back()
	if not Sling.takes(to.d, s.k): hud.say("Prima svuotala: in mano, [X] tenuto", Sling.K, true)
	elif Sling.space(to.d, s.k) <= 0: hud.say("Già piena", Sling.K, true)
	elif s.n == 1: p().fill_sling(to, b, s, 1)
	else: _ask_n = {"to": to, "b": b, "s": s, "at": Vector2(clampf(_m.x - 105, 8, W - 218), clampf(_m.y - 104, 8, H - 100))}

const MANY := [1, 5, 10]
func _choice(i: int) -> Rect2:
	return Rect2(_ask_n.at + Vector2(10 + i * 66, 40), Vector2(58, 42))

func _answer(left: bool) -> void:
	for i in 3:
		if left and _choice(i).has_point(_m): p().fill_sling(_ask_n.to, _ask_n.b, _ask_n.s, MANY[i])
	_ask_n = {}

## "Quanti?" accanto al mouse. Cio' che non c'e' o non entra si vede spento: si mette quanto si puo'.
func _ask_box() -> void:
	if _ask_n.is_empty(): return
	var r := Rect2(_ask_n.at, Vector2(210, 92))
	draw_rect(r, Color(Hud.NIGHT, 0.97))
	draw_rect(r, Hud.OCHRE, false, 2.0)
	_txt(r.position + Vector2(10, 27), "Quanti ne metti?", 20, Hud.BONE, hud.f_h)
	var most := mini(_ask_n.s.n, Sling.space(_ask_n.to.d, _ask_n.s.k))
	_end(r.end.x - 10, r.position.y + 26, "max %d" % most, 16, Hud.DIM, hud.f_b)
	for i in 3:
		var c := _choice(i)
		var over := c.has_point(_m)
		draw_rect(c, Hud.BLOOD if over else Hud.ROW)
		var t := str(MANY[i])
		_txt(c.get_center() + Vector2(-hud.f_h.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x * 0.5, 9), t, 24, Color(Hud.BONE, 1.0 if MANY[i] <= most or over else 0.45), hud.f_h)

## Un capo sollevato da un posto addosso: in un altro posto, in una casella, a terra. Altrimenti resta dov'era.
func _move_worn(s: Dictionary, at: String) -> void:
	var from: String = _drag.slot
	var g := p().gear
	if at != "":
		if at != from and Gear.takes(at, s.k):
			var other: Dictionary = g.on.get(at, {})
			g.on[at] = g.on[from]
			if other.is_empty(): g.on.erase(from)
			else: g.on[from] = other
			p().geared()
		_drag = {}
		return
	var inside := Rect2(0, 0, W, H).has_point(_m)
	for b in _bags():
		var c := _corner(b[1])
		if not b[0].cells.has(_cell(_m, b[1])): continue
		_drag = {}
		p().unequip(from)
		if b[0].fits(s.k, c.x, c.y, s.r): b[0].st.append({"k": s.k, "n": 1, "x": c.x, "y": c.y, "r": s.r, "d": s.d})
		else: p().add_item(s.k, 1, s.d)
		return
	_drag = {}
	if not inside:
		p().unequip(from)
		p().toss(s.k, 1, s.d)

func _tab(i: int) -> Rect2:
	return Rect2(28 + [0, 88, 256, 339, 176][i], 70, [84, 84, 79, 91, 76][i], 28)

func _shown(i: int) -> bool:
	return _sheet(Bal.RECIPES[i].out) == tab

## In quale scheda sta una ricetta.
static func _sheet(k: String) -> int:
	if k in ["pot", "pan", "bowl", "vial"]: return 2
	if k in ["pickaxe", "slimebag", "boom"]: return 0
	if k == "serum" or Bal.hot(k): return 3
	if k in Bal.HAND_ITEMS and (Bal.WEAPONS.has(k) or Bal.MELEE.has(k)) or k in ["bullets", "shells", "foamcan", "arrow"] or Bal.info(k).get("wear", "") in ["gun", "blade"]: return 4
	return int(k != "armor" and k != "pack" and (k == "charm" or Bal.info(k).has("wear")))

## Riga di una ricetta nella sua scheda.
func _row(i: int) -> Rect2:
	var n := 0
	for j in i: n += int(_sheet(Bal.RECIPES[j].out) == _sheet(Bal.RECIPES[i].out))
	return Rect2(28, 104 + n * 37, 430, 33)

func _check(i: int) -> Rect2:
	return Rect2(LEFT + i * 118, BAR, 112, 26)

func _txt(pos: Vector2, t: String, sz := 20, col := Hud.BONE, f: Font = null) -> void:
	draw_string(f if f else hud.f_b, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

func _end(x: float, y: float, t: String, sz: int, col: Color, f: Font) -> void:
	_txt(Vector2(x - f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x, y), t, sz, col, f)

func _draw() -> void:
	var pl := p()
	if pl == null: return
	draw_set_transform(_o, 0.0, Vector2.ONE * _k)
	draw_rect(Rect2(0, 0, W, H), Color(Hud.PANEL, 0.97))
	for x: float in [472.0, LEFT - 16.0]: draw_line(Vector2(x, 20), Vector2(x, H - 20), Color(Hud.BONE, 0.14), 2.0)
	for i in 3: _txt(Vector2(HEAD[i], 56), ["Costruisci", "Contratti", "Comandi"][i], 29, Hud.BONE if i == (2 if help else int(deeds)) else Hud.DIM, hud.f_t)
	if deeds: _deeds()
	elif help:
		for i in HELP.size(): _txt(Vector2(28, 106 + i * 34), HELP[i], 20)
	else:
		for i in 5:
			draw_rect(_tab(i), Hud.BLOOD if tab == i else Hud.ROW)
			_txt(_tab(i).position + Vector2(10, 21), ["Attrezzi", "Vestiti", "Cucina", "Alchimia", "Armi"][i], 19, Hud.BONE if tab == i else Hud.DIM, hud.f_h)
		for i in Bal.RECIPES.size():
			if _shown(i): _recipe(i, pl)
		if tab in [2, 3]: _txt(Vector2(28, 350 if tab == 2 else 430), ("Pentola o padella, sei ingredienti, quattro porzioni." if tab == 2 else "Il fuoco è acceso: si distilla.") if pl.can_cook() else "Serve un fuoco vicino: bivacco, falò o braciere acceso.", 18, Hud.SLIME if pl.can_cook() else Hud.YEL)
		if tab == 2:
			draw_rect(FIRE, Hud.BLOOD if pl.can_cook() else Hud.ROW)
			if FIRE.has_point(_m): draw_rect(FIRE, Hud.OCHRE, false, 2.0)
			hud._icon("fire", FIRE.position + Vector2(32, 27), Color(Hud.YEL, 1.0 if pl.can_cook() else 0.35), self, 0.9)
			_txt(FIRE.position + Vector2(64, 35), "Cucina al fuoco" if pl.can_cook() else "Serve un fuoco vicino", 24, Hud.BONE if pl.can_cook() else Hud.DIM, hud.f_h)
	_worn(pl)
	_txt(Vector2(LEFT, 56), "Inventario", 32, Hud.BONE, hud.f_t)
	var over := TIDY.has_point(_m)
	draw_rect(TIDY, Hud.BLOOD if over else Hud.ROW)
	draw_rect(TIDY, Color(Hud.OCHRE, 1.0 if over else 0.6), false, 2.0)
	for q: Rect2 in [Rect2(0, 0, 11, 5), Rect2(0, 7, 5, 11), Rect2(7, 7, 11, 5), Rect2(13, 0, 5, 5), Rect2(7, 14, 11, 4)]:      # cose accostate
		draw_rect(Rect2(TIDY.position + Vector2(11, 8) + q.position, q.size), Hud.YEL)
	_txt(TIDY.position + Vector2(40, 24), "Riordina", 21, Hud.BONE, hud.f_h)
	_end(TIDY.end.x - 10, TIDY.position.y + 23, "[R]", 17, Hud.DIM, hud.f_b)
	_txt(Vector2(TIDY.end.x + 18, 54), "[H] posa la borsa" if pl.sack else ("[H] togli lo zaino" if pl.bag.kind else ""), 18, Hud.DIM)
	if pl.bag.kind == 0: _txt(Vector2(LEFT, 84), "Non hai uno zaino: %s e te lo fai." % Bal.list(Bal.FIRST_PACK.need), 19, Hud.YEL)
	_locked(pl.bag)
	_grid(pl.bag, GRID)
	var h := pl.bag.held()
	if not h.is_empty():
		_txt(Vector2(SACK.x, 66), "In mano", 24, Hud.BONE, hud.f_t)
		draw_rect(HELD, Hud.ROW)
		draw_rect(HELD, Color(Hud.OCHRE, 1.0 if HELD.has_point(_m) else 0.6), false, 2.0)
		hud._icon(h.k, HELD.get_center(), Bal.info(h.k).get("col", Hud.BONE), self, 1.1)
		if h.n > 1: _end(HELD.end.x - 5, HELD.end.y - 6, str(h.n), 19, Hud.BONE, hud.f_h)
	if pl.sack:
		_txt(SACK + Vector2(0, -16), "Borsa in mano", 26, Hud.BONE, hud.f_t)
		_txt(SACK + Vector2(0, Z * 4 + 22), "[Shift+Clic] sposta", 17, Hud.DIM)
		_grid(pl.sack, SACK)
	_needs(pl)
	for i in 3:
		var c := _check(i)
		var on: bool = [false, not help and not deeds, help][i]
		draw_rect(Rect2(c.position + Vector2(0, 4), Vector2(16, 16)), Hud.BONE, false, 2.0)
		if on: draw_rect(Rect2(c.position + Vector2(4, 8), Vector2(8, 8)), Hud.YEL)
		_txt(c.position + Vector2(24, 19), ["Scheda [K]", "Costruisci", "Comandi"][i], 18, Hud.YEL if c.has_point(_m) or i == 0 and not pl.hero.d.get("pend", []).is_empty() else Color(Hud.BONE, 0.8))
	_end(LEFT + 440, BAR + 20, "%.1f/%d kg" % [pl.weight(), int(pl.carry_limit())], 24, Hud.load_col(pl, Hud.BONE), hud.f_h)
	if pl.loot_value() > 0: _txt(Vector2(LEFT + 470, BAR + 19), "Bottino: %d crediti" % pl.loot_value(), 19, Hud.YEL)
	_info(pl)
	_ask_box()

## Contratti in corso: si riscuotono al campo.
func _deeds() -> void:
	var c: Camp = game.main.camp
	var y := 104.0
	for j in [c.tale()] + c.P().jobs:
		if j.is_empty(): continue
		var have := p().have(j.what) + c.count(j.what) if j.kind == "bring" else int(j.have)
		var done := have >= int(j.n)
		_txt(Vector2(28, y), j.get("name", j.get("who", "")), 18, Hud.DIM)
		_txt(Vector2(28, y + 26), Camp.ask(j), 22, Hud.SLIME if done else Hud.BONE, hud.f_h)
		_end(458, y + 26, "%d/%d" % [mini(have, int(j.n)), int(j.n)], 22, Hud.SLIME if done else Hud.BONE, hud.f_h)
		_txt(Vector2(28, y + 50), Camp.pay(j), 18, Hud.YEL)
		y += 92.0
	_txt(Vector2(28, y), "Si riscuotono al campo base.", 18, Hud.DIM)

## Fame, sete e temperatura, sotto la borsa in mano.
func _needs(pl: Player) -> void:
	var o := Vector2(SACK.x, 392)
	_txt(o, "Bisogni", 26, Hud.BONE, hud.f_t)
	for i in 2:
		var v: float = [pl.hunger, pl.thirst][i]
		var y := o.y + 18 + i * 44
		_txt(Vector2(o.x, y + 14), ["Sazietà", "Idratazione"][i], 17, Color(Hud.BONE, 0.8))
		_end(o.x + 172, y + 14, "%d%%" % ceili(v), 17, Hud.RED if v < 10.0 else (Hud.YEL if v < Bal.NEED_LOW else Hud.BONE), hud.f_h)
		draw_rect(Rect2(o.x, y + 20, 172, 8), Hud.NIGHT)
		draw_rect(Rect2(o.x, y + 20, 172 * v / 100.0, 8), [Hud.OCHRE, Hud.TEAL][i])
	var y := o.y + 106
	_txt(Vector2(o.x, y + 14), "Temperatura", 17, Color(Hud.BONE, 0.8))
	_end(o.x + 172, y + 14, "gelo" if pl.temp <= -85.0 else ("freddo" if pl.cold() > 0.0 else ("arsura" if pl.temp >= 85.0 else ("caldo" if pl.hot() > 0.0 else "buona"))), 17, Hud.YEL if pl.cold() + pl.hot() > 0.0 else Hud.BONE, hud.f_h)
	draw_rect(Rect2(o.x, y + 20, 172, 8), Hud.NIGHT)
	var x := 86.0 * clampf(pl.temp / 100.0, -1.0, 1.0)
	draw_rect(Rect2(o.x + 86 + minf(x, 0.0), y + 20, absf(x), 8), Hud.PETROL.lightened(0.2) if x < 0.0 else Hud.BLOOD.lightened(0.15))
	draw_line(Vector2(o.x + 86, y + 17), Vector2(o.x + 86, y + 31), Color(Hud.BONE, 0.6), 2.0)
	if pl.fed > 0.0:
		_txt(Vector2(o.x, y + 78), Cook.name_of(pl.meal, pl.meal_d), 16, Hud.SLIME)
		_end(o.x + 172, y + 56, "%d:%02d" % [int(pl.fed) / 60, int(pl.fed) % 60], 18, Hud.SLIME, hud.f_h)

## Cosa c'e' sotto il mouse, o cosa si puo' fare.
func _info(pl: Player) -> void:
	var y := BAR + 58
	if not hud._msgs.is_empty(): _txt(Vector2(LEFT, H - 14), hud._msgs[-1][0], 18, Hud.YEL)
	if not _drag.is_empty():
		var s: Dictionary = _drag.s
		var z := Vector2(Bag.size_of(s.k, s.r)) * Z
		for b in _bags():
			var c := _corner(b[1])
			if b[0].cells.has(c): draw_rect(Rect2(b[1] + Vector2(c) * Z, z), Color(Hud.GREEN, 0.35) if b[0].fits(s.k, c.x, c.y, s.r) else Color(Hud.RED, 0.35))
		_stack(s, _m - z * 0.5, 0.75)
		_txt(Vector2(LEFT, y), "[R] gira    fuori dal riquadro: lascia a terra", 19, Hud.DIM)
		if s.k in Bag.HANGS: _txt(Vector2(LEFT, y + 28), "Appeso alla cintura non pesa.", 19, Hud.DIM)
		return
	_txt(Vector2(LEFT, y), "Trascina gli oggetti. Fuori dal riquadro li lasci a terra.", 19, Hud.DIM)

## Cosa dice il riquadro accanto al mouse.
func _ask() -> Dictionary:
	var pl := p()
	if pl == null or not _drag.is_empty() or not _ask_n.is_empty(): return {}
	var u := _under()
	var at := _slot()
	if not u.is_empty():
		var s: Dictionary = u[1]
		var I := Bal.info(s.k)
		var acts := []
		if I.has("wear"): acts.append("[Clic destro] indossa")
		elif Sling.UNITS.has(s.k): acts.append("[Clic destro] nella borsa porta melma")
		elif s.k in Bal.HAND_ITEMS: acts.append("[Clic destro] in mano    [1…%d] slot rapido" % pl.gear.quick())
		elif I.has("use"): acts.append("[Clic destro] %s" % I.use)
		if s.k in ["pot", "pan"]: acts.append("[Clic destro] cucina, vicino a un fuoco")
		if Bal.SCRAP.has(s.k): acts.append("[X] svuota" if s.k.begins_with("l_") or Cook.EMPTY.has(s.k) else "[X] smonta")
		return {"hung": u[0] == pl.bag and pl.bag.hung(s), "k": s.k, "n": s.n, "d": s.d, "own": pl.have, "acts": acts}
	if at != "":
		if pl.gear.on.has(at): return {"k": pl.gear.on[at].k, "d": pl.gear.on[at].d, "own": pl.have, "acts": ["[Clic destro] toglilo"]}
		return {"title": Gear.SLOTS[at][1], "text": SPOT[Gear.SLOTS[at][0]]}
	if PACK.has_point(_m):
		if pl.bag.kind == 0: return {"title": "Nessuno zaino", "text": "Costruiscilo o indossa quello di un morto: apre molte più caselle."}
		return {"title": "Zaino, grandezza %d di %d" % [pl.bag.kind, Bag.MAX_PACK], "text": "Si allarga costruendone un altro. Clic destro per toglierlo e posarlo."}
	if not help and not deeds:
		for i in Bal.RECIPES.size():
			if not _shown(i) or not _row(i).has_point(_m): continue
			var r := pl.recipe(i)
			if not game.main.knows(r.out): return {"title": r.get("name", Bal.info(r.out).name if r.out != "pack" else "Zaino"), "text": "Non sai ancora costruirlo: serve lo schema. Si trova strada facendo o si compra dal mercante."}
			return {"k": r.out, "n": r.get("n", 1), "need": r.need, "own": pl.have, "acts": ["[Clic] costruisci"] if pl.can_craft(i) else []}
	for i in 3:
		if Rect2(SACK.x, 392 + [18, 62, 106][i], 176, 40).has_point(_m) and i == 2 and pl.fed > 0.0: return {"title": Cook.name_of(pl.meal, pl.meal_d), "text": "\n".join(Cook.bonus(pl.meal_fx)) + "\nUn altro piatto lo sostituisce."}
		if Rect2(SACK.x, 392 + [18, 62, 106][i], 176, 40).has_point(_m) and (i < 2 or pl.fed > 0.0): return {"title": NEEDS[i][0], "text": NEEDS[i][1]}
	if Rect2(LEFT + 340, BAR, 104, 26).has_point(_m): return {"title": "Peso", "text": load_text(pl)}
	var c := _cell(_m, GRID)
	if not Rect2i(-2, 0, 10, 10).has_point(c): return {}
	var zone := _zone(c)
	if not pl.bag.cells.has(c): return {"title": "Casella chiusa", "text": ["", "Si apre con uno zaino.", "Si apre ingrandendo lo zaino.", "Si apre ingrandendo lo zaino, poi con un ninnolo.", "Si apre con una cintura o un marsupio."][zone]}
	if zone == Bag.BELT: return {"title": "Cintura", "text": "Armi e attrezzi appesi qui non pesano. Il resto ci va solo se altrove non entra, e pesa."}
	if zone == Bag.CHARM and pl.bag.charms() <= Bag._corner(c): return {"title": "Casella chiusa", "text": "Si apre mettendo un ninnolo in una casella ocra."}
	return {}

## Da dove viene il peso, quanto rallenta adesso e che altro rallenta: cosi' a zaino vuoto non si da' la colpa ai chili.
static func load_text(pl: Player) -> String:
	var t := "Zaino e tasche: %.1f kg\n" % pl.bag.weight()
	if pl.sack: t += "Borsa in mano: %.1f kg\n" % pl.sack.weight()
	t += "Addosso: %.1f kg\nAlla cintura: non pesa\n" % pl.gear.weight()
	var a := roundi((1.0 - pl.load_walk()) * 100.0)
	var b := roundi((1.0 - pl.load_climb()) * 100.0)
	t += ("Cammini il %d%% più piano" % a if a > 0 else "Cammini a passo pieno, fino a %d kg" % int(pl.carry_limit() * Bal.LOAD_FREE)) + (", scali il %d%% più piano." % b if b > 0 else ".")
	var l := []
	if pl.cold() > 0.0: l.append("il freddo")
	if pl.curse > 0.0: l.append("una maledizione")
	if pl.hero.v("speed") <= -0.01: l.append("razza o vestiti")
	if not l.is_empty(): t += "\nTi rallenta anche: %s." % ", ".join(l)
	var e := []
	if pl.hunger < Bal.NEED_LOW: e.append("fame")
	if pl.fatigue > 25.0: e.append("fatica")
	if not e.is_empty(): t += "\nMeno stamina per: %s." % ", ".join(e)
	if pl.thirst < Bal.NEED_LOW: t += "\nHai sete: riprendi fiato più piano."
	return t

## Equipaggiamento e statistiche, colonna di mezzo.
func _worn(pl: Player) -> void:
	_txt(Vector2(488, 52), "Equipaggiamento", 26, Hud.BONE, hud.f_t)
	for id in SLOT:
		var r: Rect2 = SLOT[id]
		var ok: bool = not _drag.is_empty() and (Gear.takes(id, _drag.s.k) or id in Sling.SLOTS and pl.gear.on.has(id) and Sling.space(pl.gear.on[id].d, _drag.s.k) > 0)
		draw_rect(r, Hud.MOSS if ok else Hud.NIGHT)
		draw_rect(r, Color(Hud.BONE, 0.8 if r.has_point(_m) or ok else 0.35), false, 2.0)
		if pl.gear.on.has(id) and _drag.get("slot", "") != id:
			var x: Dictionary = pl.gear.on[id]
			hud._icon(x.k, r.get_center(), Bal.info(x.k).get("col", Hud.BONE), self, r.size.x / 58.0)
			if Camp.asked(x.k): Hud.quest(self, r)
			if x.k == Sling.K: Sling.mark(self, r, x.d)
			elif x.d > 0: draw_rect(Rect2(r.position + Vector2(4, r.size.y - 7), Vector2((r.size.x - 8) * x.d / float(Bal.info(x.k).uses), 3)), Hud.YEL)
		elif r.size.x > 40:
			var nm: String = Gear.SLOTS[id][1].split(" ")[0].to_lower()
			_txt(r.get_center() + Vector2(-hud.f_b.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x * 0.5, 5), nm, 14, Color(Hud.BONE, 0.35))
		elif id in Sling.SLOTS: hud._icon(Sling.K, r.get_center(), Color(Hud.BONE, 0.16), self, 0.55)
		elif Gear.SLOTS[id][0] in ["gun", "blade"]: hud._icon("pistol" if Gear.SLOTS[id][0] == "gun" else "machete", r.get_center(), Color(Hud.BONE, 0.16), self, 0.55)
	draw_rect(PACK, Hud.NIGHT)
	draw_rect(PACK, Color(Hud.BONE, 0.8 if PACK.has_point(_m) else 0.35), false, 2.0)
	if pl.bag.kind > 0: hud._icon("pack", PACK.get_center(), Hud.BONE, self, 1.2)
	else: _txt(PACK.get_center() + Vector2(-15, 5), "zaino", 14, Color(Hud.BONE, 0.35))
	draw_line(Vector2(488, 470), Vector2(LEFT - 30, 470), Color(Hud.BONE, 0.14), 2.0)
	_txt(Vector2(488, 498), "Statistiche", 26, Hud.BONE, hud.f_t)
	var y := 522.0
	var rows := pl.hero.sheet()
	for i: int in [0, 1, 18, 3, 4, 19, 5, 8, 21, 9, 11, 12]:
		_txt(Vector2(488, y), rows[i][0], 17, Color(Hud.BONE, 0.75))
		_end(LEFT - 30, y, rows[i][1], 17, Hud.BONE, hud.f_h)
		y += 21

func _recipe(i: int, pl: Player) -> void:
	var r := pl.recipe(i)
	var ok := pl.can_craft(i)
	var b := _row(i)
	draw_rect(b, Hud.BLOOD if ok and b.has_point(_m) else Color(Hud.ROW, 1.0 if ok else 0.45))
	var nm: String = r.name if r.has("name") else Bal.info(r.out).name
	if not game.main.knows(r.out):
		_txt(b.position + Vector2(10, 23), nm, 19, Color(Hud.BONE, 0.25), hud.f_h)
		_txt(Vector2(b.end.x - 160, b.position.y + 23), "schema da trovare", 18, Color(Hud.YEL, 0.5))
		return
	if r.get("n", 1) > 1: nm = "%d %s" % [r.n, nm]
	_txt(b.position + Vector2(10, 23), nm, 19, (Hud.YEL if r.out == "pack" and pl.bag.kind == 0 else Hud.BONE) if ok else Color(Hud.BONE, 0.4), hud.f_h)
	var x := b.end.x - 8.0
	var ks: Array = r.need.keys()
	ks.reverse()
	for k in ks:      # simbolo e "quanti ne hai / quanti ne servono"
		var have := pl.have(k)
		var t := "%d/%d" % [have, r.need[k]]
		x -= hud.f_b.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		_txt(Vector2(x, b.position.y + 23), t, 17, Hud.SLIME if have >= r.need[k] else Hud.RED)
		x -= 16
		hud._icon(k, Vector2(x, b.position.y + 17), Bal.info(k).get("col", Hud.BONE), self, 0.5)
		if Camp.asked(k): Hud.coin(self, Vector2(x + 11, b.position.y + 8), 5.0)
		x -= 20

## Zona di una casella nel disegno completo, anche se non e' ancora aperta.
static func _zone(c: Vector2i) -> int:
	var mid := c.x >= 0 and c.x < 6
	if c.y < 2: return Bag.BASE if mid else Bag.BELT
	if c.y < 8: return Bag.PACK if mid else Bag.PLUS
	return Bag.PLUS if mid else Bag.CHARM

## Le caselle ancora da aprire, spente.
func _locked(b: Bag) -> void:
	for x in range(-2, 8):
		for y in 10:
			var c := Vector2i(x, y)
			if b.cells.has(c): continue
			draw_rect(Rect2(GRID + Vector2(c) * Z, Vector2.ONE * Z).grow(-2.5), Color(ZONES[_zone(c)], 0.45), false, 1.5)

func _grid(b: Bag, org: Vector2) -> void:
	var open := b.charms()
	for c: Vector2i in b.cells:
		var r := Rect2(org + Vector2(c) * Z, Vector2.ONE * Z).grow(-1.0)
		if b.cells[c] == Bag.CHARM and open <= Bag._corner(c):      # manca il ninnolo
			draw_rect(r.grow(-1.5), Color(ZONES[Bag.CHARM], 0.9), false, 1.5)
			continue
		draw_rect(r, Color(ZONES[b.cells[c]], 0.72))
	for s in b.st: if s.x < Bag.HELD: _stack(s, org + Vector2(s.x, s.y) * Z, 1.0)

func _stack(s: Dictionary, pos: Vector2, a: float) -> void:
	var r := Rect2(pos, Vector2(Bag.size_of(s.k, s.r)) * Z).grow(-3.0)
	var I := Bal.info(s.k)
	var col: Color = I.get("col", Hud.BONE)
	draw_rect(r, Color(Hud.PANEL, 0.86 * a))
	draw_rect(r, Color(col, 0.55 * a), false, 1.5)
	var z := Bag.size_of(s.k, s.r)
	hud._icon(s.k, r.get_center(), Color(col, a), self, 0.72 if maxi(z.x, z.y) == 1 else (1.4 if mini(z.x, z.y) > 1 else 0.95))
	if s.k == Sling.K: Sling.mark(self, r, s.d, a)
	if Camp.asked(s.k): Hud.quest(self, r, a)
	if s.n > 1 or I.get("stack", 1) > 1: _end(r.end.x - 4, r.end.y - 4, str(s.n), 16, Color(Hud.BONE, a), hud.f_h)
	if Cook.FULL.values().has(s.k): for i in Cook.PORTIONS: draw_rect(Rect2(r.position + Vector2(5 + i * 19, r.size.y - 9), Vector2(16, 5)), Color(Hud.YEL if i < Cook.portions(s.d) else Color(Hud.BONE, 0.2), a))
	if s.d > 0 and I.has("uses"): draw_rect(Rect2(r.position + Vector2(3, r.size.y - 5), Vector2((r.size.x - 6) * s.d / float(I.uses), 3)), Hud.YEL)
