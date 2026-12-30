class_name SheetUi
extends Control
## Scheda dell'esploratore: attributi, statistiche, maestrie e scelta delle carte. In gioco si apre con K, al campo dal pulsante.

const W := 1490.0
const H := 760.0
const GREEN := Hud.LEAF

var main: Node
var game: Game                 ## null fuori dalla partita
var f_t: Font = load("res://assets/fonts/title.woff2")
var f_b: Font = load("res://assets/fonts/body.woff2")
var f_h: Font = load("res://assets/fonts/bold.woff2")
var _k := 1.0
var _o := Vector2.ZERO
var _m := Vector2.ZERO
var _t := 0.0                  ## appena aperta non accetta clic: si potrebbe star colpendo

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	Tip.on(self, _ask)

func toggle() -> void:
	if visible:
		close()
		return
	if game and (game.player == null or not game.player.alive or game.loading()): return
	visible = true
	_t = 0.25
	if game:
		game.menu_open = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.play("rope", -14.0, 1.3)

func close() -> void:
	if not visible: return
	visible = false
	main.save()
	if game:
		game.menu_open = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(dt: float) -> void:
	if not visible: return
	if game and (game.player == null or not game.player.alive):
		close()
		return
	_t -= dt
	_k = minf(1.0, minf(size.x / (W + 20.0), (size.y - (126.0 if game else 20.0)) / H))
	_o = Vector2((size.x - W * _k) * 0.5, 12.0)
	_m = (get_local_mouse_position() - _o) / _k
	queue_redraw()

func card(i: int) -> Rect2:
	return Rect2(255 + i * 335, 250, 310, 270)

func _ban(i: int) -> Rect2:
	return Rect2(card(i).position + Vector2(0, 282), Vector2(310, 40))

func _gui_input(e: InputEvent) -> void:
	if not visible or not e is InputEventMouseButton or not e.pressed: return
	accept_event()
	if e.button_index != MOUSE_BUTTON_LEFT or _t > 0.0: return
	_m = (e.position - _o) / _k
	var h: Hero = main.hero
	if not h.cards().is_empty():
		for i in 3:
			if card(i).has_point(_m):
				h.pick(i)
				_t = 0.35      # un doppio clic non deve prendere anche la carta dopo
				Sfx.play("piton_ok", -4.0, 1.5)
				main.save()
				return
			if _ban(i).has_point(_m) and h.can_ban(i):
				h.ban(i)
				_t = 0.2
				Sfx.play("snap", -10.0, 1.4)
				main.save()
				return
	elif not Rect2(0, 0, W, H).has_point(_m) or Rect2(W - 170, 20, 150, 44).has_point(_m): close()

func _txt(pos: Vector2, t: String, sz := 20, col := Hud.BONE, f: Font = null) -> void:
	draw_string(f if f else f_b, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

func _end(x: float, y: float, t: String, sz: int, col: Color, f: Font) -> void:
	_txt(Vector2(x - f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x, y), t, sz, col, f)

## Cosa dice il riquadro accanto al mouse.
func _ask() -> Dictionary:
	var h: Hero = main.hero
	if not h.exists() or not h.cards().is_empty(): return {}
	for i in Hero.ATTR.size():
		if Rect2(20, 146 + i * 34, 220, 34).has_point(_m): return {"title": Hero.ATTR.values()[i][0], "text": Hero.ATTR.values()[i][1] + "."}
	for i in Hero.MAST.size():
		var k: String = Hero.MAST.keys()[i]
		if not Rect2(680, 144 + i * 37, 790, 36).has_point(_m): continue
		return {"title": "%s, livello %d" % [Hero.MAST[k][0], h.level(k)], "text": "Si allena %s." % Hero.MAST[k][1] + (" Esperienza +%d%% per la professione." % roundi(h.boost(k) * 100.0) if h.boost(k) > 0.0 else "")}
	var seen: Array = h.d.perks.filter(func(id): return Hero.PERKS.has(id))
	for i in mini(seen.size(), 15):
		if Rect2(690 + (i % 3) * 262, 530 + int(i / 3.0) * 30, 255, 30).has_point(_m): return {"title": Hero.PERKS[seen[i]][2], "text": Hero.PERKS[seen[i]][3] + "."}
	if game == null:
		var on: Array = h.gear().on.values()
		for i in mini(on.size(), 7):
			if Rect2(20, 162 + Hero.ATTR.size() * 34 + 40 + i * 25, 230, 25).has_point(_m): return {"k": on[i].k, "d": on[i].d}
	return {}

func _draw() -> void:
	var h: Hero = main.hero
	draw_set_transform(_o, 0.0, Vector2.ONE * _k)
	draw_rect(Rect2(0, 0, W, H), Color(Hud.PANEL, 0.98))
	if not h.exists():
		_txt(Vector2(28, 56), "Nessun esploratore", 38, Hud.BONE, f_t)
		return
	_txt(Vector2(28, 58), str(h.d.name), 40, Hud.BONE, f_t)
	_txt(Vector2(28, 88), "%s, %s   ·   livello %d" % [h.race().name, str(Hero.JOBS[h.d.job].name).to_lower(), h.total()], 21, Hud.YEL)
	if not h.cards().is_empty():
		_cards(h)
		return
	_txt(Vector2(690, 88), h.race().gift, 18, Color(Hud.BONE, 0.8))
	_end(W - 24, 52, "Chiudi  [K]" if game else "Chiudi", 24, Hud.BONE if Rect2(W - 170, 20, 150, 44).has_point(_m) else Hud.DIM, f_h)
	_txt(Vector2(28, 138), "Attributi", 30, Hud.BONE, f_t)
	var y := 170.0
	for k in Hero.ATTR:
		_txt(Vector2(28, y), Hero.ATTR[k][0], 22, Hud.BONE, f_h)
		_end(230, y, str(h.at(k)), 24, Hud.YEL if h.at(k) > Hero.BASE else Hud.BONE, f_h)
		y += 34
	if game == null:      # al campo: cosa indossera' alla prossima spedizione
		_txt(Vector2(28, y + 24), "Indossa", 30, Hud.BONE, f_t)
		var on: Array = h.gear().on.values()
		for i in mini(on.size(), 7): _txt(Vector2(28, y + 54 + i * 25), Bal.info(on[i].k).name, 19, Color(Hud.BONE, 0.85))
		if on.size() > 7: _txt(Vector2(28, y + 54 + 175), "e altri %d" % (on.size() - 7), 19, Hud.DIM)
	_txt(Vector2(290, 138), "Statistiche", 30, Hud.BONE, f_t)
	y = 168.0
	for r in h.sheet():
		_txt(Vector2(290, y), r[0], 19, Color(Hud.BONE, 0.8))
		_end(620, y, r[1], 19, Hud.BONE, f_h)
		y += 24
	_txt(Vector2(690, 138), "Maestrie", 30, Hud.BONE, f_t)
	y = 170.0
	for k in Hero.MAST: 
		_mastery(h, k, y)
		y += 37
	_txt(Vector2(690, 520), "Perk", 30, Hud.BONE, f_t)
	var seen: Array = h.d.perks.filter(func(id): return Hero.PERKS.has(id))
	for i in mini(seen.size(), 15):
		var p := Vector2(690 + (i % 3) * 262, 552 + int(i / 3.0) * 30)
		_txt(p, Hero.PERKS[seen[i]][2], 20, Hero.RAR_COL[Hero.PERKS[seen[i]][1]], f_h)
	if seen.size() > 15: _txt(Vector2(690, 552 + 150), "e altri %d" % (seen.size() - 15), 20, Hud.DIM)

## Barra del concept: quattro livelli e il quinto, giallo, con la scelta.
func _mastery(h: Hero, k: String, y: float) -> void:
	_txt(Vector2(690, y), Hero.MAST[k][0], 22, Hud.BONE, f_h)
	var lv := h.level(k)
	var on := lv % Hero.STEP
	var full := on == 0 and lv > 0 and h.part(k) <= 0.0
	var x := 910.0
	for i in Hero.STEP:
		var w := 62.0 if i < Hero.STEP - 1 else 150.0
		var r := Rect2(x, y - 18, w, 22)
		draw_rect(r, Hud.ROW)
		if i < on or full: draw_rect(r, GREEN if i < Hero.STEP - 1 else Hud.OCHRE)
		elif i == on: draw_rect(Rect2(r.position, Vector2(w * h.part(k), 22)), Hud.MOSS.lightened(0.18))
		draw_rect(r, Color(Hud.BONE, 0.45), false, 2.0)
		x += w + 3
	_txt(Vector2(x + 12, y), str(lv), 24, Hud.YEL if lv > 0 else Hud.DIM, f_h)

func _cards(h: Hero) -> void:
	var P: Dictionary = h.d.pend[0]
	var more: int = h.d.pend.size() - 1
	_txt(Vector2(255, 170), "Scegli una carta", 46, Hud.BONE, f_t)
	_txt(Vector2(255, 208), "%s, livello %d%s" % [Hero.MAST[P.m][0], h.level(P.m), "" if more == 0 else "   ·   poi ancora %d" % more], 22, Hud.YEL)
	for i in 3:
		var c: String = P.cards[i]
		var r := card(i)
		var col: Color = Hero.RAR_COL[Hero.rarity(c)]
		draw_rect(r, Color(col.r * 0.22, col.g * 0.22, col.b * 0.22) if r.has_point(_m) else Hud.ROW)
		draw_rect(r, col, false, 4.0 if r.has_point(_m) else 2.0)
		_txt(r.position + Vector2(20, 38), Hero.RARITY[Hero.rarity(c)], 20, col, f_h)
		draw_multiline_string(f_t, r.position + Vector2(20, 88), Hero.title(c), HORIZONTAL_ALIGNMENT_LEFT, 270, 32, 2, Hud.BONE)
		draw_multiline_string(f_b, r.position + Vector2(20, 168), Hero.text(c), HORIZONTAL_ALIGNMENT_LEFT, 270, 21, 4, Color(Hud.BONE, 0.85))
		if h.can_ban(i): _txt(_ban(i).position + Vector2(20, 27), "Bandisci: non esce più", 20, Hud.RED if _ban(i).has_point(_m) else Hud.DIM)
