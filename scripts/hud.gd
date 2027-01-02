class_name Hud
extends CanvasLayer

var game: Game
var fear := 0.0
var toxic := 0.0
var flash := 0.0
var final := ""
var final_sub := ""
var ghost_text := ""
var _post: ColorRect
var _c: Control
var _msgs := []
var _intro := 0.0
var _black := 1.0
var ui := BagUi.new()

## Tavolozza del committente (0.27), dal nero vinaccia al petrolio. Tetra: i pieni usano questi, le scritte le versioni appena piu' chiare.
const NIGHT := Color("27191c")
const BLOOD := Color("532621")
const OCHRE := Color("7f5429")
const MINT := Color("71cd8c")
const GREEN := Color("30af62")
const LEAF := Color("277649")
const TEAL := Color("096556")
const MOSS := Color("273f32")
const PETROL := Color("0f414a")
const DEEP := Color("0a2f38")
const PANEL := Color(0.050, 0.034, 0.038)      ## NIGHT ancora piu' scuro: fondo delle finestre
const ROW := Color(0.098, 0.066, 0.073)
const BONE := Color(0.76, 0.71, 0.64)
const DIM := Color(0.76, 0.71, 0.64, 0.5)
const RED := Color(0.70, 0.31, 0.25)
const YEL := Color(0.70, 0.50, 0.28)
const SLIME := GREEN
const TOX := Color(0.44, 0.80, 0.55)
const COIN := Color(0.85, 0.63, 0.33)      ## solo per cio' che chiede una missione
const INK := Color(0.060, 0.038, 0.043, 0.74)

var f_t: Font = load("res://assets/fonts/title.woff2")
var f_b: Font = load("res://assets/fonts/body.woff2")
var f_h: Font = load("res://assets/fonts/bold.woff2")

func _ready() -> void:
	layer = 5
	_post = ColorRect.new()
	_post.set_anchors_preset(Control.PRESET_FULL_RECT)
	_post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/post.gdshader")
	_post.material = m
	add_child(_post)
	_c = Control.new()
	_c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_c.draw.connect(_draw_hud)
	add_child(_c)
	ui.hud = self
	ui.game = game
	add_child(ui)
	cook.hud = self
	cook.game = game
	add_child(cook)
	sheet.main = game.main
	sheet.game = game
	add_child(sheet)
	map.hud = self
	map.game = game
	add_child(map)

var sheet := SheetUi.new()
var map := MappaUi.new()       ## mappa della grotta
var cook := CookUi.new()      ## menu del fuoco

func intro() -> void:
	_intro = 6.5

## ic = simbolo davanti alle parole, no = simbolo barrato (manca, non si puo'). Chi scrive in rete usa "simbolo|testo".
func say(t: String, ic := "", no := false) -> void:
	if ic == "" and t.get_slice("|", 0) in SIGNS:
		ic = t.get_slice("|", 0)
		t = t.substr(ic.length() + 1)
	if not _msgs.is_empty() and _msgs[-1][0] == t and _msgs[-1][2] == ic:
		_msgs[-1][1] = 4.5
		return
	_msgs.append([t, 4.5, ic, no])
	if _msgs.size() > 5:
		_msgs.pop_front()

const SIGNS := ["skull", "heart", "door", "man", "quiet"]      ## simboli ammessi nei messaggi di rete

## Raccolto: freccia, icona, nome e quanti. Lo stesso oggetto ripreso subito si somma alla sua riga.
var _got := []      # {k, n, t, no}
func got(it: Dictionary, no := false) -> void:
	for k: String in it:
		var old := _got.filter(func(r): return r.k == k and r.no == no and r.t > 0.4)
		if old.is_empty(): _got.append({"k": k, "n": int(it[k]), "t": GOT, "no": no})
		else:
			old[0].n += int(it[k])
			old[0].t = GOT
	while _got.size() > 8: _got.pop_front()
const GOT := 4.0

## Non ci stava: si toglie dalla riga del raccolto e si segna in rosso.
func left(k: String, n: int) -> void:
	for r in _got: if r.k == k and not r.no: r.n -= n
	_got = _got.filter(func(r): return r.n > 0)
	got({k: n}, true)

func _loot(S: Vector2) -> void:
	var y := S.y - 262.0
	for i in range(_got.size() - 1, -1, -1):
		var r: Dictionary = _got[i]
		var a := clampf(r.t * 2.0, 0, 1)
		var inn := clampf((GOT - r.t) * 6.0, 0, 1)
		var nm: String = Bal.info(r.k).name
		var num := "×%d" % r.n
		var wn := f_b.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		var wq := f_h.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x
		var w := 96.0 + wn + 14.0 + wq + 14.0
		var x := S.x - 186.0 - w + (1.0 - inn) * 30.0
		var tone := RED if r.no else SLIME
		_c.draw_rect(Rect2(x, y - 20, w, 40), Color(INK, INK.a * a))
		_c.draw_rect(Rect2(x, y - 20, 3, 40), Color(tone, a))
		if r.no: _slash(Vector2(x + 24, y), Color(tone, a), 9.0)
		else:      # freccia che entra nella sacca
			var d := (1.0 - inn) * -8.0
			_c.draw_line(Vector2(x + 24, y - 12 + d), Vector2(x + 24, y + 3 + d), Color(tone, a), 4)
			_c.draw_colored_polygon(PackedVector2Array([Vector2(x + 16, y + d), Vector2(x + 32, y + d), Vector2(x + 24, y + 9 + d)]), Color(tone, a))
			_c.draw_polyline(PackedVector2Array([Vector2(x + 13, y + 6), Vector2(x + 13, y + 13), Vector2(x + 35, y + 13), Vector2(x + 35, y + 6)]), Color(tone, a), 3)
		_icon(r.k, Vector2(x + 66, y), Color(Bal.info(r.k).get("col", BONE), a), null, 0.72)
		if Camp.asked(r.k): coin(_c, Vector2(x + 82, y - 11), 7.0, a)
		_t(Vector2(x + 96, y + 8), nm, 22, Color(BONE, a * 0.85), f_b)
		_t(Vector2(x + 110 + wn, y + 10), num, 27, Color(RED if r.no else BONE, a), f_h)
		y -= 46.0

func _slash(c: Vector2, col: Color, r := 15.0) -> void:
	for s: float in [-1.0, 1.0]: _c.draw_line(c + Vector2(-r, -r * s), c + Vector2(r, r * s), col, 3.5)

var _cook_t := 0.0
func _process(dt: float) -> void:
	_cook_t = _cook_t + dt if cook.visible else 0.0
	for r in _got: r.t -= dt
	_got = _got.filter(func(r): return r.t > 0.0)
	flash = maxf(0.0, flash - dt * 0.5)
	if game.arriving: _black = 0.0      # chi scende dal passaggio non deve accorgersi di nulla
	else: _black = move_toward(_black, 1.0 if game.loading() else 0.0, dt * (4.0 if game.loading() else 0.6))
	_intro -= dt
	for i in range(_msgs.size() - 1, -1, -1):
		_msgs[i][1] -= dt
		if _msgs[i][1] <= 0.0: _msgs.remove_at(i)
	if map.visible and (Input.is_action_just_pressed("bag") or Input.is_action_just_pressed("map")): map.close()
	elif Input.is_action_just_pressed("map") and (ui.visible or game.input_ok()):
		ui.close()
		map.toggle()
	elif cook.visible and (Input.is_action_just_pressed("bag") or Input.is_action_just_pressed("interact") and _cook_t > 0.3): cook.close()
	elif Input.is_action_just_pressed("bag") and (ui.visible or game.input_ok() or DisplayServer.get_name() == "headless"): ui.toggle()
	if Input.is_action_just_pressed("sheet") and not map.visible and (sheet.visible or ui.visible or game.input_ok()):
		ui.close()
		sheet.toggle()
	var p := game.player
	var ok := p != null and p.alive
	var m: ShaderMaterial = _post.material
	m.set_shader_parameter("fear", fear if ok else 0.0)
	m.set_shader_parameter("hurt", p.hurt_fx if p else 0.0)
	m.set_shader_parameter("low", clampf(1.0 - p.stamina / 25.0, 0, 1) if ok else 0.0)
	m.set_shader_parameter("toxic", toxic)
	m.set_shader_parameter("flash", flash)
	m.set_shader_parameter("black", maxf(_black, 0.72 if final != "" else 0.0))
	_c.queue_redraw()

func _t(pos: Vector2, s: String, sz := 22, col := BONE, f: Font = null, al := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	if f == null: f = f_b
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	if al == HORIZONTAL_ALIGNMENT_CENTER: pos.x -= w * 0.5
	elif al == HORIZONTAL_ALIGNMENT_RIGHT: pos.x -= w
	_c.draw_string(f, pos + Vector2(1.5, 1.5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(0, 0, 0, col.a * 0.8))
	_c.draw_string(f, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

func _draw_hud() -> void:
	var S := _c.size
	var C := HORIZONTAL_ALIGNMENT_CENTER
	if game.main.perf_on:
		_t(Vector2(36, 24), game.main.perf_text(), 18, YEL)
	if game.loading() and not game.arriving:
		_t(S * 0.5, "Scendi nel buio…", 40, DIM, f_t, C)
		return
	if final != "":
		_t(S * 0.5 + Vector2(0, -20), final, 110, RED if "MORTO" in final else BONE, f_t, C)
		_t(S * 0.5 + Vector2(0, 40), final_sub, 26, BONE, f_b, C)
		return
	if _intro > 0.0:
		var a := clampf(minf(_intro, 6.5 - _intro) * 0.8, 0, 1)
		_t(Vector2(S.x * 0.5, S.y * 0.30), CaveGen.BIOME_NAME[game.gen.biome_at(0)], 84, Color(BONE, a), f_t, C)
		_t(Vector2(S.x * 0.5, S.y * 0.30 + 42), _refuges(), 25, Color(BONE, a * 0.8), f_b, C)
	var y := S.y - 200.0
	for i in range(-1 if ui.visible or sheet.visible else _msgs.size() - 1, -1, -1):
		var m: Array = _msgs[i]
		var a := clampf(m[1], 0, 1)
		if m[2] == "":
			_t(Vector2(S.x * 0.5, y), m[0], 24, Color(BONE, a), f_b, C)
			y -= 30
			continue
		var w := f_b.get_string_size(m[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var at := Vector2(S.x * 0.5 - w * 0.5 - (26.0 if w > 0.0 else 0.0), y - 8)
		_c.draw_rect(Rect2(at.x - 24, at.y - 19, w + 62, 38), Color(INK, INK.a * a))
		_icon(m[2], at, Color(RED.lightened(0.15) if m[3] else BONE, a), null, 0.68)
		if m[3]: _c.draw_line(at + Vector2(-15, 15), at + Vector2(15, -15), Color(RED, a), 3.5)
		_t(Vector2(at.x + 26, y), m[0], 24, Color(BONE, a), f_b)
		y -= 42
	if not ui.visible and not sheet.visible: _loot(S)
	_gauge(S)
	_team(S)
	_boss(S)
	var p := game.player
	if p == null or not p.alive:
		if game.spect != 0 and Net.players.has(game.spect):
			_t(Vector2(S.x * 0.5, 60), "Segui " + Net.players[game.spect].name, 28, BONE, f_b, C)
			_t(Vector2(S.x * 0.5, 88), "Click: cambia esploratore", 20, DIM, f_b, C)
		if Net.my_status() == "dead": _t(Vector2(S.x * 0.5, S.y - 60), "Un compagno può rianimarti", 24, BONE, f_b, C)
		return
	_bars(S, p)
	_hands(S, p)
	_fallen(S)
	_tremors(S, p)
	if not ui.visible and not sheet.visible and not cook.visible: _center(S, p)

## Nome e vita del boss, quando e' sveglio e vicino.
func _boss(S: Vector2) -> void:
	var b := game.enemies.bosses.shown()
	if b.is_empty(): return
	var w := 520.0
	var o := Vector2((S.x - w) * 0.5, 74)
	_t(Vector2(S.x * 0.5, 64), b.name, 34, BONE, f_t, HORIZONTAL_ALIGNMENT_CENTER)
	_c.draw_rect(Rect2(o, Vector2(w, 12)), INK)
	_c.draw_rect(Rect2(o, Vector2(w * b.hp, 12)), OCHRE if b.stun else BLOOD.lightened(0.10))

## L'uomo talpa sente i passi nella roccia: cerchi che pulsano dove sono i mostri, solo da fermo e coi piedi (o le mani) sulla pietra.
var _still := 0.0
var _felt := []
func _tremors(S: Vector2, p: Player) -> void:
	var r := p.hero.v("sense")
	if r <= 0.0: return
	var now := p.moving < 0.2 and (p.is_on_floor() or p.mode == Player.M.CLIMB)
	_still = clampf(_still + get_process_delta_time() * (0.9 if now else -4.0), 0.0, 1.0)
	if _still <= 0.0: return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	if Engine.get_process_frames() % 10 == 0 or _felt.is_empty(): _felt = game.magic.near(p.chest(), r)
	for f in _felt:
		if cam.is_position_behind(f.pos): continue
		var q := cam.unproject_position(f.pos) * S / get_viewport().get_visible_rect().size
		var far: float = p.chest().distance_to(f.pos) / r
		var beat := fmod(Time.get_ticks_msec() * 0.0009 + far * 1.7, 1.0)
		for k: float in [0.0, 0.5]:      # due onde sfalsate: una si vede sempre
			var b := fmod(beat + k, 1.0)
			_c.draw_arc(q, lerpf(5.0, 38.0 - far * 18.0, b), 0, TAU, 24, Color(YEL, (1.0 - b) * _still * (1.0 - far * 0.55)), 3.0)
		_c.draw_circle(q, 3.5, Color(YEL, 0.8 * _still))

## Dove giacciono i compagni da rianimare, anche attraverso la roccia.
func _fallen(S: Vector2) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	for id in Net.objs:
		if Net.objs[id].kind != "body" or Net.players.get(Net.objs[id].data.by, {}).get("status", "") != "dead": continue
		var at: Vector3 = Net.objs[id].data.pos + Vector3.UP * 0.8
		var m := cam.global_position.distance_to(at)
		if m < 3.0 or cam.is_position_behind(at): continue
		var q := cam.unproject_position(at) * S / get_viewport().get_visible_rect().size
		_c.draw_line(q + Vector2(-7, 0), q + Vector2(7, 0), RED, 4)
		_c.draw_line(q + Vector2(0, -7), q + Vector2(0, 7), RED, 4)
		_t(q + Vector2(0, 30), "%s  %d m" % [Net.objs[id].data.name, int(m)], 20, BONE, f_b, HORIZONTAL_ALIGNMENT_CENTER)

func _bars(S: Vector2, p: Player) -> void:
	var x := 36.0
	var w := 300.0
	var y := S.y - 96.0
	_c.draw_rect(Rect2(x, y, w, 26), INK)
	_c.draw_rect(Rect2(x, y, w * p.hp / p.max_hp(), 26), BLOOD.lightened(0.10))
	if p.venom > 0.0:      # la parte che il veleno si portera' via
		var lost := minf(p.venom, p.hp)
		_c.draw_rect(Rect2(x + w * (p.hp - lost) / p.max_hp(), y, w * lost / p.max_hp(), 26), LEAF)
	if p.bleed > 0.0:
		var out := minf(p.bleed, p.hp)
		_c.draw_rect(Rect2(x + w * (p.hp - out) / p.max_hp(), y + 17, w * out / p.max_hp(), 9), RED)
	_t(Vector2(x + 8, y + 20), "Avvelenato" if p.venom > 0.0 else ("Sanguini" if p.bleed > 0.0 else "Vita"), 20, BONE, f_h)
	if p.armor > 0.0:
		_c.draw_rect(Rect2(x, y - 14, w, 10), INK)
		_c.draw_rect(Rect2(x, y - 14, w * p.armor / Bal.ARMOR, 10), PETROL.lightened(0.15))
	y += 32
	_c.draw_rect(Rect2(x, y, w, 26), INK)
	var low := p.stamina < 20.0 and fmod(Time.get_ticks_msec() * 0.001, 0.4) < 0.2
	_c.draw_rect(Rect2(x, y, w * p.stamina / p.top_stamina(), 26), BONE if low else OCHRE)
	var mx := p.max_stamina() / p.top_stamina()
	if mx < 0.995:   # parte bloccata dalla fatica
		var r := Rect2(x + w * mx, y, w * (1.0 - mx), 26)
		_c.draw_rect(r, Color(NIGHT, 0.95))
		var hx := r.position.x + 4
		while hx < r.end.x - 3:
			_c.draw_line(Vector2(hx, r.end.y - 3), Vector2(minf(hx + 8, r.end.x), r.position.y + 3), Color(OCHRE, 0.55), 1.5)
			hx += 8
	_t(Vector2(x + 8, y + 20), "Stamina", 20, BONE, f_h)
	if p.mana < p.top_mana() - 0.5 or p.count("lute") > 0 or Bal.RUNES.keys().any(func(k): return p.have(k) > 0):      # chi non tocca la magia non la vede
		_c.draw_rect(Rect2(x, y + 32, w, 18), INK)
		_c.draw_rect(Rect2(x, y + 32, w * p.mana / p.top_mana(), 18), PETROL.lightened(0.12))
		_t(Vector2(x + 8, y + 47), "Mana  %d" % int(p.mana), 16, BONE, f_h)
	var kg := p.weight()
	_t(Vector2(x + w + 16, y + 46), "%.1f / %d kg" % [kg, int(p.carry_limit())], 20, load_col(p, DIM))
	_moodles(Vector2(x, S.y - (120.0 if p.armor > 0.0 else 106.0)), p)

## Colore del peso: tenue finche' non rallenta, poi ambra, poi rosso.
static func load_col(p: Player, calm: Color) -> Color:
	return RED if p.load_f() > Bal.LOAD_HARD else YEL if p.load_f() > Bal.LOAD_FREE else calm

## Bonus e malus in atto, sopra le barre come nel concept: niente in corso, niente riquadri. Dieci per riga, dal basso.
func _moodles(o: Vector2, p: Player) -> void:
	var l := []      # [simbolo, colore, scritta]
	if p.fed > 0.0: l.append([p.meal, SLIME, "%d:%02d" % [int(p.fed) / 60, int(p.fed) % 60]])
	for k in p.brews: l.append([k, Bal.info(k).col, "%d:%02d" % [int(p.brews[k].t) / 60, int(p.brews[k].t) % 60]])
	for k in p.songs: l.append([k, YEL, "%d s" % ceili(p.songs[k].t)])
	if p.ward > 0.0: l.append(["r_bark", SLIME, str(ceili(p.ward))])
	if p.feather > 0.0: l.append(["r_feather", SLIME, "%d s" % ceili(p.feather)])
	if p.hunger < Bal.NEED_LOW: l.append(["hungry", RED if p.hunger < 10.0 else YEL, "fame"])
	if p.thirst < Bal.NEED_LOW: l.append(["thirsty", RED if p.thirst < 10.0 else YEL, "sete"])
	if p.temp < -Bal.TEMP_LOW: l.append(["cold", RED if p.temp <= -85.0 else PETROL.lightened(0.45), "freddo"])
	if p.temp > Bal.TEMP_LOW: l.append(["hot", RED if p.temp >= 85.0 else YEL, "caldo"])
	if p.venom > 0.0: l.append(["venom", MINT, str(ceili(p.venom))])
	if p.bleed > 0.0: l.append(["blood", RED, str(ceili(p.bleed))])
	if toxic > 0.35: l.append(["gasmask", TOX, "nube"])
	if fear > 0.45: l.append(["eye", RED, "paura"])
	if p.fatigue > 25.0: l.append(["tired", YEL, "fatica"])
	if p.load_f() > Bal.LOAD_HARD: l.append(["pack", RED if p.load_f() > 1.0 else YEL, "peso"])
	if p.hp < p.max_hp() * 0.35: l.append(["bandage", RED, "ferito"])
	if p.torch_fuel <= 0.0: l.append(["battery", RED, "buio"])
	for i in l.size():
		var r := Rect2(o + Vector2((i % 10) * 50.0, -46.0 - int(i / 10.0) * 50.0), Vector2(46, 46))
		_c.draw_rect(r, INK)
		_c.draw_rect(r, Color(l[i][1], 0.7), false, 1.5)
		_icon(l[i][0], r.get_center() - Vector2(0, 6), l[i][1], null, 0.62)
		_t(Vector2(r.get_center().x, r.end.y - 4), l[i][2], 13, BONE, f_b, HORIZONTAL_ALIGNMENT_CENTER)

## Slot rapido i, in coordinate dello schermo.
func _quick_rect(i: int) -> Rect2:
	return Rect2(_c.size.x * 0.5 + (i - Gear.QUICK_MAX * 0.5) * 48.0 + 1.0, _c.size.y - 58.0, 46, 46)

## Quale slot rapido c'e' in quel punto, -1 nessuno.
func quick_at(q: Vector2) -> int:
	for i in Gear.QUICK_MAX:
		if _quick_rect(i).has_point(q): return i
	return -1

## Come nel concept: le due mani, sotto gli slot della cintura, melma e torcia accanto alle barre.
func _hands(S: Vector2, p: Player) -> void:
	var b := 72.0
	var x := S.x * 0.5 - b - 2.0
	var y := S.y - 58.0 - b - 22.0
	var it := p.item()
	var n := p.count(it)
	var col := BONE if n > 0 else Color(BONE, 0.3)
	var two := p.two()
	_c.draw_rect(Rect2(x, y, b, b), INK)
	_c.draw_rect(Rect2(x + b + 4, y, b, b), INK)
	if p.sack: _icon("sack", Vector2(x + b * 0.5, y + b * 0.5), MOSS.lightened(0.35))
	elif it == Sling.K and two: _icon(it, Vector2(x + b * 0.5, y + b * 0.5), BONE)
	elif two: _icon(it, Vector2(x + b * 0.5, y + b * 0.5), DIM)
	elif p.shield() != "":
		var h: Dictionary = p.gear.on.handl
		_icon(h.k, Vector2(x + b * 0.5, y + b * 0.46), BONE)
		_c.draw_rect(Rect2(x + 6, y + b - 9, (b - 12) * clampf(h.d / float(Bal.info(h.k).uses), 0.0, 1.0), 3), YEL)
	else: _palm(Vector2(x + b * 0.5, y + b * 0.52), 1.0)
	var xr := x + b + 4
	var load := Sling.kind(p.pouch())
	if it == Sling.K:
		if load != "": _icon(load, Vector2(xr + b * 0.5, y + b * 0.46), SLIME if load == "slime" else BONE)
		else: _palm(Vector2(xr + b * 0.5, y + b * 0.52), -1.0)
	elif it != "fist" and (n > 0 or it != "piton"): _icon(it, Vector2(xr + b * 0.5, y + b * 0.46), col)
	else: _palm(Vector2(xr + b * 0.5, y + b * 0.52), -1.0)
	var cnt := str(n)
	if p.gun() != "":
		var W: Dictionary = Bal.WEAPONS[it]
		var in_it: int = p.mags.get(it, p.count(W.ammo))
		cnt = "%d/%d" % [in_it, p.count(W.ammo)] if W.mag > 0 else str(in_it)
		if in_it == 0: col = RED
	elif it == "flask": cnt = str(p.sips())
	elif Bal.info(it).has("uses") and p.bag.uses(it) > 0: cnt = str(p.bag.uses(it))
	elif Cook.FULL.values().has(it): cnt = "%d/4" % Cook.portions(p.bag.first(it).get("d", -1.0))
	if it == "fist": cnt = ""
	if it == Sling.K: cnt = Sling.label(p.pouch())
	_t(Vector2(xr + b - 5, y + b - 6), cnt, 21, col, f_h, HORIZONTAL_ALIGNMENT_RIGHT)
	if p.charge > 0.0:      # runa che si carica: barra appena sopra gli slot rapidi. Spenta la carica, accesa la forza che avrebbe lasciandola ora
		var rk := p.rune()
		var tone := Magic.tint(rk)
		var bar := Rect2(S.x * 0.5 - 144.0, S.y - 74.0, 288.0, 9.0)
		_c.draw_rect(bar.grow(2.0), Color(NIGHT, 0.85))
		_c.draw_rect(Rect2(bar.position, Vector2(bar.size.x * p.charge, bar.size.y)), Color(tone, 0.35))
		_c.draw_rect(Rect2(bar.position, Vector2(bar.size.x * Magic.worth(p.charge), bar.size.y)), tone.lightened(0.25) if p.charge >= 1.0 else Color(tone, 0.85))
		if p.charge >= 1.0: _c.draw_rect(bar.grow(3.0), BONE, false, 2.0)
		_icon(rk, bar.position + Vector2(-20, 4), tone, null, 0.55)
	if p.heave > 0.0:      # potenza del lancio
		var bar := Rect2(S.x * 0.5 - 144.0, S.y - 74.0, 288.0, 9.0)
		_c.draw_rect(bar.grow(2.0), Color(NIGHT, 0.85))
		_c.draw_rect(Rect2(bar.position, Vector2(bar.size.x * p.heave, bar.size.y)), Sling.tint(load).lightened(0.15))
		if p.heave >= 1.0: _c.draw_rect(bar.grow(3.0), BONE, false, 2.0)
	for i in Gear.QUICK_MAX:
		var r := _quick_rect(i)
		if i >= p.gear.quick():
			if ui.visible: _c.draw_rect(r, Color(BONE, 0.12), false, 1.5)      # si aprono con una cintura migliore
			continue
		var k: String = p.quicks[i]
		var m := 0 if k == "" else (p.sips() if k == "flask" else p.count(k))
		_c.draw_rect(r, INK)
		if k == it and p.count(k) > 0: _c.draw_rect(r, YEL, false, 2.0)
		elif ui.visible: _c.draw_rect(r, Color(BONE, 0.3), false, 1.5)
		if k != "": _icon(k, r.get_center() + Vector2(2, 2), Color(BONE, 1.0 if m > 0 else 0.16), null, 0.72)
		_t(r.position + Vector2(4, 14), str(i + 1), 14, DIM)
		if m > 1: _t(r.end - Vector2(4, 4), str(m), 15, BONE, f_h, HORIZONTAL_ALIGNMENT_RIGHT)
	b = 58.0
	x = 352.0
	y = S.y - 96.0
	_c.draw_rect(Rect2(x, y, b, b), INK)
	var frac := p.torch_fuel / p.torch_max
	_icon("torch", Vector2(x + b * 0.5, y + b * 0.5), Color(0.86, 0.72, 0.50) if p.torch_on else Color(BONE, 0.35), null, 0.85)
	_c.draw_rect(Rect2(x + 6, y + b - 7, (b - 12) * frac, 4), OCHRE if frac > 0.12 else RED)
	_t(Vector2(x + 5, y + 15), "F", 15, DIM)
	if p.count("battery") > 0: _t(Vector2(x + b - 5, y + 15), "+%d" % p.count("battery"), 15, DIM, f_b, HORIZONTAL_ALIGNMENT_RIGHT)
	x += b + 6
	# borsa di melma, come nel concept
	var bx := x
	_c.draw_rect(Rect2(bx, y, b, b), INK)
	var c := Vector2(bx + b * 0.5, y + b * 0.60)
	var shape := func(k: float) -> PackedVector2Array:
		var pts := PackedVector2Array()
		for i in 25:
			var a := TAU * i / 24.0
			var v := Vector2(sin(a) * 20, -cos(a) * 19)
			if v.y < 0: v.x *= lerpf(1.0, 0.42, pow(-v.y / 19.0, 1.5))
			v.y = maxf(v.y, 19 - 38 * k)
			pts.append(c + v)
		return pts
	var own := p.slings()
	var seen: String = p.sling if own.has(p.sling) else (own[0] if not own.is_empty() else "")
	var inside: float = p.gear.on[seen].d if seen != "" else 0.0
	_c.draw_colored_polygon(shape.call(1.0), Color(MOSS, 0.7 if seen != "" else 0.2))
	if Sling.units(inside) > 0.6: _c.draw_colored_polygon(shape.call(Sling.units(inside) / Sling.ROOM), Sling.tint(Sling.kind(inside)))
	_c.draw_polyline(shape.call(1.0), Color(0.03, 0.03, 0.03), 3.0)
	_c.draw_colored_polygon(PackedVector2Array([c + Vector2(-10, -29), c + Vector2(10, -29), c + Vector2(6, -21), c + Vector2(-6, -21)]), Color(0.03, 0.03, 0.03))
	_t(Vector2(bx + 5, y + 15), "G", 15, DIM)
	if Sling.kind(inside) in ["stone", "boom"]: _t(Vector2(bx + b - 5, y + b - 6), Sling.label(inside), 18, BONE, f_h, HORIZONTAL_ALIGNMENT_RIGHT)
	if own.size() > 1:      # quante borse addosso, e quale e' scelta
		for i in own.size(): _c.draw_circle(Vector2(bx + b - 8 - (own.size() - 1 - i) * 9, y + 9), 3.0, BONE if own[i] == seen else Color(BONE, 0.28))

## Mano vuota: palmo e dita. side = da che parte sta il pollice.
func _palm(c: Vector2, side: float) -> void:
	var col := Color(BONE, 0.28)
	_c.draw_arc(c + Vector2(0, 8), 10, 0, TAU, 20, col, 3)
	for i in 4: _c.draw_line(c + Vector2(-9 + i * 6, -2), c + Vector2(-10 + i * 6.6, -19 + absf(i - 1.5) * 3), col, 4)
	_c.draw_line(c + Vector2(9 * side, 8), c + Vector2(17 * side, -4), col, 4)

## o = su cosa disegnare, sc = scala. Chi chiama deve avere la trasformazione identita', salvo BagUi.
func _icon(k: String, c: Vector2, col: Color, o: CanvasItem = null, sc := 1.0) -> void:
	draw_icon(_c if o == null else o, k, c, col, sc)

## Il disegno di un oggetto, su qualunque superficie (anche nelle schermate del campo).
## Moneta: lo chiede una missione.
static func coin(o: CanvasItem, c: Vector2, r := 8.0, a := 1.0) -> void:
	o.draw_circle(c, r + 2.0, Color(NIGHT, a))
	o.draw_circle(c, r, Color(COIN, a))
	o.draw_arc(c, r * 0.68, 0.0, TAU, 20, Color(BLOOD, a * 0.8), maxf(1.0, r * 0.16))
	o.draw_line(c - Vector2(0, r * 0.34), c + Vector2(0, r * 0.34), Color(BLOOD, a), maxf(1.5, r * 0.26))

## Casella di un oggetto che si ha e che una missione chiede: bordo e moneta in alto a sinistra.
static func quest(o: CanvasItem, r: Rect2, a := 1.0) -> void:
	o.draw_rect(r, Color(COIN, 0.16 * a))
	o.draw_rect(r.grow(-1.0), Color(COIN, a), false, 2.5)
	coin(o, r.position + Vector2(11, 11), 7.0, a)

static func draw_icon(o: CanvasItem, k: String, c: Vector2, col: Color, sc := 1.0) -> void:
	if ItemIcon.paint(o, k, c, col, sc): return
	var tone:=col.get_luminance()
	col=col.lerp(Color(tone*1.04,tone,tone*.94,col.a),.22)
	if k == "fist":      # un pugno chiuso
		for i in 4: o.draw_rect(Rect2(c + Vector2(-14 + i * 7, -9) * sc, Vector2(6, 10) * sc), col)
		o.draw_rect(Rect2(c + Vector2(-14, 2) * sc, Vector2(27, 10) * sc), col)
		return
	if Magic.GLYPH.has(k):      # una tavoletta col segno
		var pts := PackedVector2Array()
		for v: Vector2 in [Vector2(-13, -17), Vector2(9, -18), Vector2(14, -12), Vector2(13, 17), Vector2(-11, 18), Vector2(-15, 11), Vector2(-13, -17)]: pts.append(c + v * sc)
		o.draw_polyline(pts, Color(col, col.a * 0.65), 2.0 * sc)
		var G: Array = Magic.GLYPH[k]
		for i in range(0, G.size(), 2): o.draw_line(c + G[i] * 9.0 * sc, c + G[i + 1] * 9.0 * sc, col, 3.0 * sc)
		return
	var L := func(a: Vector2, b: Vector2, w: float) -> void: o.draw_line(c + a * sc, c + b * sc, col, w * sc)
	var A := func(a: Vector2, r: float, w: float) -> void: o.draw_arc(c + a * sc, r * sc, 0, TAU, 22, col, w * sc)
	var B := func(a: Vector2, z: Vector2) -> void: o.draw_rect(Rect2(c + a * sc, z * sc), col)
	match k:
		"staff":
			L.call(Vector2(-12, 22), Vector2(6, -10), 4)
			L.call(Vector2(6, -10), Vector2(4, -22), 3)
			L.call(Vector2(6, -10), Vector2(17, -17), 3)
			B.call(Vector2(7, -21), Vector2(5, 6))
		"pistol":
			L.call(Vector2(-16, -6), Vector2(16, -6), 8)
			L.call(Vector2(10, -4), Vector2(14, 12), 7)
		"shotgun":
			L.call(Vector2(-24, -6), Vector2(12, -2), 4)
			L.call(Vector2(-12, -1), Vector2(0, 0), 5)
			L.call(Vector2(10, -2), Vector2(25, 6), 8)
		"foam":
			B.call(Vector2(-6, -8), Vector2(24, 13))
			L.call(Vector2(-22, -2), Vector2(-6, -2), 5)
			L.call(Vector2(10, 4), Vector2(14, 16), 6)
			A.call(Vector2(-24, 10), 4, 2); A.call(Vector2(-16, 14), 6, 2)
		"foamcan":
			B.call(Vector2(-8, -8), Vector2(16, 24)); B.call(Vector2(-3, -16), Vector2(6, 6))
		"bullets":
			for i in 3: B.call(Vector2(-14 + i * 11, -10), Vector2(6, 20))
		"shells":
			for i in 2: B.call(Vector2(-12 + i * 14, -11), Vector2(10, 16)); L.call(Vector2(-12 + i * 14, 9), Vector2(-2 + i * 14, 9), 4)
		"piton":
			L.call(Vector2(-14, 16), Vector2(10, -10), 5)
			A.call(Vector2(14, -14), 7, 3)
		"rope":
			for i in 3: A.call(Vector2(0, i * 5 - 5), 17, 3)
		"ladder":
			for s in [-9, 9]: L.call(Vector2(s, -22), Vector2(s, 22), 3)
			for i in 5: L.call(Vector2(-9, -16 + i * 8), Vector2(9, -16 + i * 8), 3)
		"ration":
			for q: Array in [[-14, -14, 14, -14], [14, -14, 14, 14], [14, 14, -14, 14], [-14, 14, -14, -14], [-14, -6, 14, -6]]: L.call(Vector2(q[0], q[1]), Vector2(q[2], q[3]), 3)
		"bandage":
			L.call(Vector2(-13, 0), Vector2(13, 0), 8)
			L.call(Vector2(0, -13), Vector2(0, 13), 8)
		"battery":
			B.call(Vector2(-10, -10), Vector2(20, 24)); B.call(Vector2(-4, -16), Vector2(8, 5))
		"torch":
			B.call(Vector2(-20, -6), Vector2(20, 12))
			B.call(Vector2(0, -10), Vector2(7, 20))
			for i in 3: L.call(Vector2(11, (i - 1) * 5), Vector2(23, (i - 1) * 11), 2)
		"wood":
			for i in 3: L.call(Vector2(-16, -9 + i * 9), Vector2(16, -13 + i * 9), 6)
		"rubber":
			A.call(Vector2.ZERO, 12, 8)
		"parts":
			B.call(Vector2(-10, -10), Vector2(20, 20))
			for i in 3: L.call(Vector2(-17, -7 + i * 7), Vector2(17, -7 + i * 7), 2)
		"metal":
			A.call(Vector2.ZERO, 9, 5)
			for i in 6: L.call(Vector2.RIGHT.rotated(i * PI / 3) * 10, Vector2.RIGHT.rotated(i * PI / 3) * 17, 6)
		"flask":
			B.call(Vector2(-9, -8), Vector2(18, 25)); B.call(Vector2(-4, -17), Vector2(8, 6))
		"water", "thirsty":
			o.draw_polyline(PackedVector2Array([c + Vector2(0, -17) * sc, c + Vector2(10, 4) * sc, c + Vector2(6, 13) * sc, c + Vector2(-6, 13) * sc, c + Vector2(-10, 4) * sc, c + Vector2(0, -17) * sc]), col, 3 * sc)
		"hungry", "bowl", "dish", "pot", "pan", "potful", "panful":
			o.draw_arc(c + Vector2(0, -1) * sc, 14 * sc, 0, PI, 14, col, 4 * sc); L.call(Vector2(-18, -1), Vector2(18, -1), 4)
			if k in ["dish", "potful", "panful"]:
				for i in 3: L.call(Vector2(-7 + i * 7, -7), Vector2(-4 + i * 7, -17), 3)
		"cold":
			for i in 3: L.call(Vector2.UP.rotated(i * PI / 3) * 16, Vector2.DOWN.rotated(i * PI / 3) * 16, 3)
		"hot", "fire":
			o.draw_colored_polygon(PackedVector2Array([c + Vector2(1, -18) * sc, c + Vector2(10, -1) * sc, c + Vector2(6, 11) * sc, c + Vector2(-6, 11) * sc, c + Vector2(-10, 0) * sc, c + Vector2(-4, -5) * sc]), col)
			if k == "fire": L.call(Vector2(-15, 17), Vector2(15, 12), 4); L.call(Vector2(-15, 12), Vector2(15, 17), 4)
		"leg":
			for i in 1: L.call(Vector2(-15, 10 - i * 8), Vector2(-1, -9 - i * 5), 5); L.call(Vector2(-1, -9 - i * 5), Vector2(15, 13 - i * 8), 3)
		"fungus":
			o.draw_arc(c + Vector2(0, 0), 11 * sc, PI, TAU, 12, col, 9 * sc); L.call(Vector2(0, 0), Vector2(0, 16), 7)
		"root":
			for i in 3: L.call(Vector2(0, -2), Vector2(-9 + i * 9, 17), 4); L.call(Vector2(0, -2), Vector2(-9 + i * 9, -16), 3)
		"meat":
			L.call(Vector2(-16, 12), Vector2(-4, 3), 4); A.call(Vector2(4, -3), 8, 10); A.call(Vector2(-17, 13), 2, 5)
		"cloth":
			for i in 3: L.call(Vector2(-15, -10 + i * 9), Vector2(15, -7 + i * 9), 7)
		"fiber":
			for i in 5: L.call(Vector2((i - 2) * 2, 4), Vector2((i - 2) * 8, -17 + absi(i - 2) * 3), 3)
			for i in 3: L.call(Vector2((i - 1) * 2, 4), Vector2((i - 1) * 7, 17), 3)
			L.call(Vector2(-7, 4), Vector2(7, 4), 5)
		"powder":
			for i in 4: B.call(Vector2(-15 + i * 4, 10 - i * 6), Vector2(30 - i * 8, 5))
		"p_life", "p_vigor", "p_fury", "p_stone", "p_sight", "p_mana", "acid", "odd_brew", "vial", "l_piss", "l_blood", "l_oil", "l_sap":      # ampolla, col suo segno dentro
			L.call(Vector2(-6, -18), Vector2(6, -18), 4)
			for s in [-1, 1]:
				L.call(Vector2(s * 4, -17), Vector2(s * 4, -8), 3); L.call(Vector2(s * 4, -8), Vector2(s * 14, 6), 3); L.call(Vector2(s * 14, 6), Vector2(s * 10, 18), 3)
			L.call(Vector2(-10, 18), Vector2(10, 18), 3)
			match k:
				"p_life": L.call(Vector2(0, 1), Vector2(0, 13), 4); L.call(Vector2(-6, 7), Vector2(6, 7), 4)
				"p_vigor": L.call(Vector2(3, -2), Vector2(-3, 7), 3); L.call(Vector2(-3, 7), Vector2(4, 6), 3); L.call(Vector2(4, 6), Vector2(-2, 15), 3)
				"p_fury": for s in [0, 6]: L.call(Vector2(-6, 7 + s), Vector2(0, 1 + s), 3); L.call(Vector2(0, 1 + s), Vector2(6, 7 + s), 3)
				"p_stone": B.call(Vector2(-5, 2), Vector2(10, 11))
				"p_sight": A.call(Vector2(0, 7), 6, 2); A.call(Vector2(0, 7), 1.5, 3)
				"p_mana": for i in 3: L.call(Vector2(0, 7) + Vector2.from_angle(i * PI / 3) * 6, Vector2(0, 7) - Vector2.from_angle(i * PI / 3) * 6, 2)
				"acid": for q in [Vector2(-4, 10), Vector2(4, 12), Vector2(1, 3)]: A.call(q, 1.5, 3)
				_: L.call(Vector2(-4, 1), Vector2(4, 1), 3); L.call(Vector2(4, 1), Vector2(0, 8), 3); B.call(Vector2(-2, 11), Vector2(4, 4))
		"lute":
			A.call(Vector2(-6, 8), 7, 8); L.call(Vector2(-2, 3), Vector2(14, -16), 4); L.call(Vector2(10, -19), Vector2(18, -13), 4)
		"s_march", "s_war", "s_rest":      # una nota; sotto, che canto e'
			A.call(Vector2(-5, 6), 3, 6); L.call(Vector2(0, 6), Vector2(0, -17), 3)
			match k:
				"s_march": for x in [4, 11]: L.call(Vector2(x, -13), Vector2(x + 6, -6), 3); L.call(Vector2(x + 6, -6), Vector2(x, 1), 3)
				"s_war": L.call(Vector2(5, -16), Vector2(17, -2), 3); L.call(Vector2(17, -16), Vector2(5, -2), 3)
				_: o.draw_arc(c + Vector2(11, -7) * sc, 7 * sc, -PI * 0.5, PI * 0.9, 12, col, 3 * sc)
		"odd_relic":
			for i in 5: L.call(Vector2.UP.rotated(i * TAU / 5) * 17, Vector2.UP.rotated((i + 1) * TAU / 5) * 17, 3)
			L.call(Vector2(-4, -6), Vector2(4, -6), 3); L.call(Vector2(4, -6), Vector2(0, 2), 3); B.call(Vector2(-2, 6), Vector2(4, 4))
		"ring":
			A.call(Vector2(0, 5), 10, 4); B.call(Vector2(-5, -16), Vector2(10, 9))
		"idol":
			B.call(Vector2(-7, -17), Vector2(14, 12)); B.call(Vector2(-10, -3), Vector2(20, 14)); B.call(Vector2(-13, 13), Vector2(26, 5))
		"claw", "nail":
			L.call(Vector2(-10, -14), Vector2(4, -4), 7 if k == "claw" else 4); L.call(Vector2(4, -4), Vector2(9, 16), 4)
			if k == "nail": L.call(Vector2(-14, -8), Vector2(-5, -18), 4)
		"shell":
			A.call(Vector2.ZERO, 14, 3); A.call(Vector2(3, 3), 8, 3); A.call(Vector2(5, 5), 2, 4)
		"horn":
			L.call(Vector2(-15, -10), Vector2(-4, 8), 4); L.call(Vector2(-4, 8), Vector2(8, 8), 7); L.call(Vector2(8, 8), Vector2(15, -8), 11)
		"seed":
			A.call(Vector2(0, 4), 7, 5); for i in 3: L.call(Vector2(0, -7), Vector2(-9 + i * 9, -18), 3)
		"mask":
			L.call(Vector2(-13, -14), Vector2(13, -14), 4); L.call(Vector2(-13, -14), Vector2(-9, 8), 4); L.call(Vector2(13, -14), Vector2(9, 8), 4); L.call(Vector2(-9, 8), Vector2(0, 17), 4); L.call(Vector2(9, 8), Vector2(0, 17), 4)
			for s in [-1, 1]: B.call(Vector2(s * 6 - 3, -5), Vector2(6, 4))
		"exotic", "serum":
			for i in 5: L.call(Vector2.ZERO, Vector2.UP.rotated(i * TAU / 5) * 16, 4)
			if k == "serum": A.call(Vector2.ZERO, 18, 2)
		"pick":
			L.call(Vector2(0, 20), Vector2(0, -14), 5)
			L.call(Vector2(-14, -8), Vector2(2, -17), 5); L.call(Vector2(2, -17), Vector2(12, -14), 5)
		"hook":
			A.call(Vector2(0, 12), 11, 3)
			L.call(Vector2(0, 2), Vector2(0, -20), 4)
			for s in [-1, 1]: L.call(Vector2(0, -20), Vector2(s * 13, -10), 4)
		"bow":
			for q: Array in [[8, -24, -6, -14], [-6, -14, -10, 0], [-10, 0, -6, 14], [-6, 14, 8, 24]]: L.call(Vector2(q[0], q[1]), Vector2(q[2], q[3]), 4)
			L.call(Vector2(8, -24), Vector2(8, 24), 1.5)
			L.call(Vector2(-18, 0), Vector2(14, 0), 2.5)
		"crossbow":
			L.call(Vector2(0, -20), Vector2(0, 23), 6); L.call(Vector2(-20, -8), Vector2(0, -16), 4); L.call(Vector2(20, -8), Vector2(0, -16), 4)
			L.call(Vector2(-20, -8), Vector2(0, 2), 1.5); L.call(Vector2(20, -8), Vector2(0, 2), 1.5)
		"arrow":
			for i in 2:
				var x := -7.0 + i * 14
				L.call(Vector2(x, 20), Vector2(x, -14), 2.5); L.call(Vector2(x - 5, -12), Vector2(x, -22), 3); L.call(Vector2(x + 5, -12), Vector2(x, -22), 3)
				for s in [-1, 1]: L.call(Vector2(x, 14), Vector2(x + s * 5, 21), 3)
		"axe":
			L.call(Vector2(-8, 24), Vector2(4, -22), 4); L.call(Vector2(2, -14), Vector2(12, -18), 10)
			for q: Array in [[12, -26, 19, -14], [19, -14, 15, -3], [15, -3, 6, -10], [12, -26, 5, -19]]: L.call(Vector2(q[0], q[1]), Vector2(q[2], q[3]), 4)
		"maul":
			L.call(Vector2(-3, 24), Vector2(1, -10), 5); L.call(Vector2(-16, -14), Vector2(18, -17), 15)
		"spear":
			L.call(Vector2(-16, 22), Vector2(10, -13), 4); L.call(Vector2(8, -10), Vector2(18, -24), 8); L.call(Vector2(3, -13), Vector2(15, -5), 3)
		"m_scope":
			L.call(Vector2(-14, 8), Vector2(12, -8), 9); A.call(Vector2(14, -9), 9, 3)
		"m_barrel":
			L.call(Vector2(-18, 10), Vector2(18, -10), 8); A.call(Vector2(18, -10), 7, 3)
		"m_spring":
			for i in 5: L.call(Vector2(-10, 18 - i * 8), Vector2(10, 12 - i * 8), 3)
			for i in 4: L.call(Vector2(10, 12 - i * 8), Vector2(-10, 10 - i * 8), 2)
		"m_grip":
			L.call(Vector2(-8, -18), Vector2(10, -18), 5); L.call(Vector2(-2, -16), Vector2(4, 18), 12)
		"m_edge":
			L.call(Vector2(-12, 20), Vector2(4, -20), 4); L.call(Vector2(-4, 20), Vector2(14, -12), 2); L.call(Vector2(4, -20), Vector2(14, -12), 3); L.call(Vector2(-12, 20), Vector2(-4, 20), 3)
		"m_weight":
			A.call(Vector2(0, -14), 6, 3); L.call(Vector2(0, -6), Vector2(0, 18), 22)
		"m_wrap":
			for i in 4: L.call(Vector2(-12, 14 - i * 10), Vector2(12, 6 - i * 10), 6)
		"m_glyph":
			A.call(Vector2.ZERO, 18, 2.5); L.call(Vector2(0, -12), Vector2(0, 12), 3); L.call(Vector2(0, -6), Vector2(8, 1), 3); L.call(Vector2(0, 2), Vector2(-8, 8), 3)
		"veil":
			L.call(Vector2(-16, -16), Vector2(16, -16), 3)
			for i in 4: L.call(Vector2(-14 + i * 9, -14), Vector2(-17 + i * 11, 18 - (i % 2) * 6), 4)
		"machete":
			L.call(Vector2(-5, 22), Vector2(-2, 9), 7); L.call(Vector2(-2, 9), Vector2(3, -14), 8); L.call(Vector2(4, -10), Vector2(6, -21), 11)
		"stone", "boom":
			A.call(Vector2(-2, 3), 11, 5); L.call(Vector2(-6, -2), Vector2(6, -4), 5)
		"club":
			L.call(Vector2(-3, 22), Vector2(0, -4), 5); L.call(Vector2(0, -4), Vector2(2, -22), 11)
			for i in 3: L.call(Vector2(-9, -8 - i * 5), Vector2(11, -9 - i * 5), 2)
		"blade":
			L.call(Vector2(0, 20), Vector2(0, 8), 7); L.call(Vector2(0, 8), Vector2(3, -20), 5); L.call(Vector2(-8, 8), Vector2(8, 8), 3)
		"buckler":
			for i in 3: B.call(Vector2(-17 + i * 12, -17 + absi(i - 1) * 3), Vector2(10, 34 - absi(i - 1) * 6))
			L.call(Vector2(-18, 0), Vector2(18, 0), 3)
		"shield":
			for q: Array in [[-15, -19, 15, -19], [15, -19, 15, 6], [15, 6, 0, 21], [0, 21, -15, 6], [-15, 6, -15, -19]]: L.call(Vector2(q[0], q[1]), Vector2(q[2], q[3]), 5)
			L.call(Vector2(-13, -7), Vector2(13, -7), 4)
		"armor":
			B.call(Vector2(-13, -12), Vector2(26, 28)); B.call(Vector2(-20, -14), Vector2(9, 10)); B.call(Vector2(11, -14), Vector2(9, 10))
		"lamp":
			B.call(Vector2(-7, -8), Vector2(14, 20)); A.call(Vector2(0, -13), 6, 2)
			for s in [-1, 1]: L.call(Vector2(s * 12, 0), Vector2(s * 19, 0), 2)
		"slimebag", "slime":
			A.call(Vector2(0, 4), 13, 4); B.call(Vector2(-7, -18), Vector2(14, 7)); B.call(Vector2(-7, 0), Vector2(14, 10))
		"venom":
			o.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -19) * sc, c + Vector2(10, 2) * sc, c + Vector2(-10, 2) * sc]), col); o.draw_circle(c + Vector2(0, 6) * sc, 11 * sc, col)
		"tired":
			for q: Array in [[-14, -13, 2, -13], [2, -13, -14, 5], [-14, 5, 2, 5], [6, 0, 17, 0], [17, 0, 6, 13], [6, 13, 17, 13]]: L.call(Vector2(q[0], q[1]), Vector2(q[2], q[3]), 3)
		"helmet":
			o.draw_arc(c + Vector2(0, 4) * sc, 14 * sc, PI, TAU, 14, col, 6 * sc); L.call(Vector2(-20, 6), Vector2(20, 6), 4); B.call(Vector2(-4, -17), Vector2(8, 7))
		"hood", "bandana":
			o.draw_arc(c + Vector2(0, 0), 13 * sc, PI * 0.85, TAU + PI * 0.15, 16, col, 6 * sc); L.call(Vector2(-13, 6), Vector2(-16, 16), 6); L.call(Vector2(13, 6), Vector2(16, 16), 6)
		"gasmask":
			A.call(Vector2(-8, -6), 6, 3); A.call(Vector2(8, -6), 6, 3); A.call(Vector2(0, 9), 6, 5)
		"glove", "knuckle":
			B.call(Vector2(-10, -2), Vector2(18, 18)); L.call(Vector2(8, 8), Vector2(15, 0), 5)
			for i in 4: L.call(Vector2(-8 + i * 5, 0), Vector2(-8 + i * 5, -13), 4)
			if k == "knuckle":
				for i in 4: o.draw_circle(c + Vector2(-8 + i * 5, -16) * sc, 2.6 * sc, col)
		"coat":
			B.call(Vector2(-12, -14), Vector2(24, 12)); B.call(Vector2(-12, 0), Vector2(24, 7)); B.call(Vector2(-12, 9), Vector2(24, 7))
			for s in [-1, 1]: L.call(Vector2(s * 12, -11), Vector2(s * 21, 6), 8)
		"trousers", "cargo":
			B.call(Vector2(-11, -18), Vector2(22, 10))
			for s in [-1, 1]:
				L.call(Vector2(s * 7, -10), Vector2(s * 8, 19), 8)
				if k == "cargo": B.call(Vector2(s * 13 - 4, -1), Vector2(8, 9))
		"boots", "crampons":
			for s in [-1, 1]:
				B.call(Vector2(s * 11 - 9, -12), Vector2(9, 20)); B.call(Vector2(s * 11 - 9, 4), Vector2(17, 7))
				if k == "crampons":
					for i in 3: L.call(Vector2(s * 11 - 7 + i * 6, 11), Vector2(s * 11 - 7 + i * 6, 17), 3)
		"belt0", "belt", "pouch":
			L.call(Vector2(-21, 0), Vector2(21, 0), 6); A.call(Vector2.ZERO, 6, 3)
			if k == "belt":
				for s in [-1, 1]: B.call(Vector2(s * 15 - 4, 2), Vector2(8, 11))
			if k == "pouch": B.call(Vector2(-10, -4), Vector2(20, 16))
		"charm":
			L.call(Vector2(0, -18), Vector2(0, -5), 2); A.call(Vector2(0, 4), 8, 3); L.call(Vector2(-3, 13), Vector2(-5, 20), 2); L.call(Vector2(3, 13), Vector2(5, 20), 2)
		"tooth":
			L.call(Vector2(-6, -12), Vector2(-2, 14), 6); L.call(Vector2(6, -12), Vector2(-1, 14), 6)
		"eye":
			A.call(Vector2.ZERO, 14, 3); A.call(Vector2.ZERO, 4, 7)
		"compass":
			A.call(Vector2.ZERO, 14, 3); L.call(Vector2(-5, 7), Vector2(5, -8), 4)
		"medal":
			A.call(Vector2(0, 6), 8, 5); L.call(Vector2(-7, -17), Vector2(-2, -3), 4); L.call(Vector2(7, -17), Vector2(2, -3), 4)
		"rune":
			A.call(Vector2.ZERO, 14, 3); L.call(Vector2(0, -9), Vector2(0, 9), 3); L.call(Vector2(0, -5), Vector2(6, 1), 3)
		"copper":
			A.call(Vector2.ZERO, 12, 5)
		"casing":
			L.call(Vector2(0, -12), Vector2(0, 12), 10); L.call(Vector2(-8, 14), Vector2(8, 14), 4)
		"feather":
			L.call(Vector2(-10, 16), Vector2(10, -16), 3); L.call(Vector2(-4, 8), Vector2(10, -10), 9)
		"clothes":
			B.call(Vector2(-10, -14), Vector2(20, 30))
			for s in [-1, 1]: L.call(Vector2(s * 9, -11), Vector2(s * 20, 2), 8)
		"crate":
			for q: Array in [[-17, -12, 17, -12], [17, -12, 17, 14], [17, 14, -17, 14], [-17, 14, -17, -12], [-17, -3, 17, -3]]: L.call(Vector2(q[0], q[1]), Vector2(q[2], q[3]), 3)
			B.call(Vector2(-4, -6), Vector2(8, 8))
		"key":
			A.call(Vector2(-9, -9), 7, 4); L.call(Vector2(-4, -4), Vector2(15, 15), 4); L.call(Vector2(10, 10), Vector2(15, 5), 4); L.call(Vector2(4, 4), Vector2(8, 0), 4)
		"trap":
			B.call(Vector2(-18, 11), Vector2(36, 6))
			for i in 3: o.draw_colored_polygon(PackedVector2Array([c + Vector2(-17 + i * 12, 10) * sc, c + Vector2(-7 + i * 12, 10) * sc, c + Vector2(-12 + i * 12, -15) * sc]), col)
		"blood":
			for q: Array in [[0.0, 2.0, 11.0], [-12.0, -9.0, 5.0], [12.0, -6.0, 5.0]]:
				o.draw_circle(c + Vector2(q[0], q[1] + 3) * sc, q[2] * 0.85 * sc, col); o.draw_colored_polygon(PackedVector2Array([c + Vector2(q[0] - q[2] * 0.75, q[1]) * sc, c + Vector2(q[0] + q[2] * 0.75, q[1]) * sc, c + Vector2(q[0], q[1] - q[2] * 1.6) * sc]), col)
		"skull":
			o.draw_circle(c + Vector2(0, -4) * sc, 14 * sc, col); B.call(Vector2(-8, 6), Vector2(16, 11))
			for s in [-1, 1]: o.draw_circle(c + Vector2(s * 5.5, -3) * sc, 3.6 * sc, Color(PANEL, col.a))
			for i in 2: o.draw_line(c + Vector2(-3 + i * 6, 11) * sc, c + Vector2(-3 + i * 6, 17) * sc, Color(PANEL, col.a), 2 * sc)
		"heart":
			for s in [-1, 1]: o.draw_circle(c + Vector2(s * 7, -5) * sc, 8 * sc, col)
			o.draw_colored_polygon(PackedVector2Array([c + Vector2(-14, -1) * sc, c + Vector2(14, -1) * sc, c + Vector2(0, 17) * sc]), col)
		"man":
			o.draw_circle(c + Vector2(0, -10) * sc, 7 * sc, col); B.call(Vector2(-11, 1), Vector2(22, 16))
		"door":
			for q: Array in [[-11, 18, -11, -18], [-11, -18, 11, -18], [11, -18, 11, 18]]: L.call(Vector2(q[0], q[1]), Vector2(q[2], q[3]), 4)
			L.call(Vector2(0, 14), Vector2(0, -6), 4); L.call(Vector2(0, -8), Vector2(-6, 0), 4); L.call(Vector2(0, -8), Vector2(6, 0), 4)
		"quiet":
			L.call(Vector2(-14, 1), Vector2(-4, 11), 5); L.call(Vector2(-4, 11), Vector2(15, -11), 5)
		"up":
			for i in 2: L.call(Vector2(-13, 4 + i * 11), Vector2(0, -9 + i * 11), 5); L.call(Vector2(0, -9 + i * 11), Vector2(13, 4 + i * 11), 5)
		"alert":
			B.call(Vector2(-3, -17), Vector2(6, 22)); B.call(Vector2(-3, 10), Vector2(6, 6))
		"scroll":
			for q: Array in [[-12, -16, 12, -16], [12, -16, 12, 16], [12, 16, -12, 16], [-12, 16, -12, -16]]: L.call(Vector2(q[0], q[1]), Vector2(q[2], q[3]), 3)
			for i in 3: L.call(Vector2(-6, -8 + i * 8), Vector2(6, -8 + i * 8), 3)
		"lungs":
			L.call(Vector2(0, -17), Vector2(0, -4), 4)
			for s in [-1, 1]: L.call(Vector2(s * 7, -5), Vector2(s * 10, 13), 9)
		"oldpack", "sack", "pack":
			B.call(Vector2(-13, -10), Vector2(26, 27)); A.call(Vector2(0, -12), 7, 3)
		_:      # bottino
			for i in 4: L.call(Vector2.UP.rotated(i * PI / 2) * 15, Vector2.UP.rotated((i + 1) * PI / 2) * 15, 4)
			B.call(Vector2(-4, -4), Vector2(8, 8))

## Ventaglio di Q o B: si punta col mouse, si rilascia il tasto per scegliere.
func _fan(c: Vector2, p: Player) -> void:
	var opts := p.fan()
	var half := absf(Player.wheel_angle(1, opts.size()) - Player.wheel_angle(0, opts.size())) * 0.5 - 0.02
	for i in opts.size():
		var a := Player.wheel_angle(i, opts.size())
		var on: bool = p.wheel.pick == opts[i]
		var n := p.count(opts[i])
		var pts := PackedVector2Array()
		for k in 9: pts.append(c + Vector2.from_angle(a - half + half * k / 4.0) * (218.0 if on else 206.0))
		for k in range(8, -1, -1): pts.append(c + Vector2.from_angle(a - half + half * k / 4.0) * 92.0)
		_c.draw_colored_polygon(pts, Color(BLOOD, 0.94) if on and n > 0 else Color(PANEL, 0.88))
		pts.append(pts[0])
		_c.draw_polyline(pts, Color(BONE, 0.8 if on else 0.25), 2.0)
		var q := c + Vector2.from_angle(a) * 152.0
		_icon(opts[i], q, Color(BONE, 1.0 if n > 0 else 0.22))
		_t(q + Vector2(0, 40), str(n), 18, BONE if n > 0 else DIM, f_h, HORIZONTAL_ALIGNMENT_CENTER)
	var v: Vector2 = p.wheel.v
	_c.draw_circle(c + v * 0.7, 5.0, YEL)
	var nm: String = Bal.info(p.wheel.pick).name if p.wheel.pick != "" else "Punta col mouse, poi rilascia"
	if p.wheel.pick != "" and p.count(p.wheel.pick) == 0: nm += "  (non ce l'hai)"
	_t(c + Vector2(0, 112 if opts.size() < 7 else 256), nm, 24, BONE, f_h, HORIZONTAL_ALIGNMENT_CENTER)

## Il simbolo di cio' che si guarda.
const AIMED := {"rope": "rope", "ladder": "ladder", "body": "heart", "bag": "pack", "cache": "crate", "vault": "key", "trap": "trap", "heap": "crate", "pool": "slime", "stone": "stone", "herb": "root",
	"brazier": "fire", "altar": "rune", "rest": "tired", "exit": "door", "shop": "pouch", "water": "water", "vein": "pickaxe"}
func _center(S: Vector2, p: Player) -> void:
	var c := S * 0.5
	if p.wheel_open():
		_fan(c, p)
		return
	var C := HORIZONTAL_ALIGNMENT_CENTER
	if not p.hammer.is_empty():
		var w := 260.0
		var o := c + Vector2(-w / 2, 70)
		var z := p.hammer_width()
		_c.draw_rect(Rect2(o, Vector2(w, 14)), Color(0.02, 0.02, 0.02, 0.8))
		_c.draw_rect(Rect2(o + Vector2(w * (0.5 - z), 0), Vector2(w * z * 2, 14)), Color(YEL, 0.45))
		_c.draw_rect(Rect2(o + Vector2(w * (0.5 - z * 0.5), 0), Vector2(w * z, 14)), Color(BONE, 0.9))
		var x := o.x + w * p.hammer_x()
		_c.draw_rect(Rect2(x - 2, o.y - 7, 4, 28), RED)
		for i in 3:      # com'e' andato ogni colpo: chiaro al centro, giallo quasi, rosso fuori
			var done: bool = i < p.hammer.marks.size()
			var tone := Color(BONE, 0.25)
			if done:
				var m: Array = p.hammer.marks[i]
				tone = BONE if m[1] >= 1.0 else (YEL if m[1] > 0.0 else RED)
				_c.draw_rect(Rect2(o.x + w * m[0] - 1.5, o.y + 16, 3, 8), tone)
			_c.draw_circle(c + Vector2(-20 + i * 20, 108), 6 if done else 4, tone)
		_t(c + Vector2(0, 142), "Roccia friabile: centro stretto" if p.hammer.kind == 2 else "[Click] quando passa al centro", 20, YEL if p.hammer.kind == 2 else DIM, f_b, C)
	else:
		var g := p.gun()
		if g != "" and (p.mode != Player.M.CLIMB or p.drawn):
			# in scala vera: i colpi finiscono dentro il mirino
			var rr := 5.0 + tan(p.spread(Bal.WEAPONS[g])) / tan(deg_to_rad(p.cam.fov * 0.5)) * S.y * 0.5
			for i in 4:
				var d := Vector2.RIGHT.rotated(i * PI / 2)
				_c.draw_line(c + d * rr, c + d * (rr + 7), Color(BONE if p.can_shoot(g) else RED, 0.45 + 0.4 * p.focus), 2.0 + p.focus)
			if p.pull > 0.0:      # arco: il cerchio si chiude quando e' teso del tutto
				_c.draw_arc(c, 20.0, -PI / 2, -PI / 2 + TAU * p.pull, 32, YEL if p.pull >= 1.0 else Color(BONE, 0.7), 3.0)
			if p.reloading > 0.0:
				_icon(Bal.WEAPONS[g].ammo, c + Vector2(0, 78), DIM, null, 0.6)
				_c.draw_arc(c + Vector2(0, 78), 24.0, -PI / 2, -PI / 2 + TAU * (1.0 - clampf(p.reloading * p.reload_k() / Bal.WEAPONS[g].reload, 0.0, 1.0)), 30, BONE, 3.0)
		var way := p.toss_path()
		for i in way.size():      # dove arriverebbe il lancio
			if p.cam.is_position_behind(way[i]) or i < 2: continue
			var q := p.cam.unproject_position(way[i]) * S / get_viewport().get_visible_rect().size
			if i == way.size() - 1: _c.draw_arc(q, 9.0, 0, TAU, 20, Color(BONE, 0.85), 2.0)
			elif i % 2 == 0: _c.draw_circle(q, 2.0, Color(BONE, 0.5))
		_c.draw_circle(c, 2.2, Color(BONE, 0.8))
		if p.hug_time > 0.0:      # stretto da Monster: il cerchio si svuota finche' non lascia
			var h := c + Vector2(0, 112)
			_c.draw_circle(h, 34.0, Color(NIGHT, 0.7))
			_icon("fist", h, BONE, null, 0.8)
			_c.draw_arc(h, 34.0, -PI / 2, -PI / 2 + TAU * clampf(p.hug_time / 8.0, 0.0, 1.0), 40, RED, 4.0)
			_t(h + Vector2(0, 62), "%d s" % ceili(p.hug_time), 22, BONE, null, HORIZONTAL_ALIGNMENT_CENTER)
		if p.guarding:      # due archi ai lati del mirino
			for a: float in [0.0, PI]: _c.draw_arc(c, 22.0, a - 0.6, a + 0.6, 12, Color(BONE if p.shield() != "" else DIM, 0.7), 2.5)
		if p.guard_fx > 0.0: _c.draw_arc(c, 22.0 + (1.0 - p.guard_fx) * 40.0, 0, TAU, 40, Color(YEL, p.guard_fx), 4.0)
		if p.spell_t > 0.0:      # la magia ha preso: segno piu' grande, del suo colore, che si apre
			var far := 13.0 + (1.0 - p.spell_t) * 9.0
			var tone := Color(RED if p.hit_head else p.spell_col.lerp(BONE, 0.55), minf(1.0, p.spell_t * 2.0))
			for i in 4:
				var d := Vector2.RIGHT.rotated(PI / 4 + i * PI / 2)
				_c.draw_line(c + d * far, c + d * (far + (20 if p.hit_head else 14)), Color(0, 0, 0, tone.a * 0.75), 10)
				_c.draw_line(c + d * far, c + d * (far + (20 if p.hit_head else 14)), tone, 5)
			_c.draw_arc(c, far + 8.0, 0, TAU, 32, Color(p.spell_col, p.spell_t * 0.5), 2.0)
		elif p.hit_t > 0.0:
			for i in 4:
				var d := Vector2.RIGHT.rotated(PI / 4 + i * PI / 2)
				_c.draw_line(c + d * 7, c + d * (17 if p.hit_head else 13), RED if p.hit_head else BONE, 3)
	if p.hold.what != "" and p.hold.t > 0.0:
		_c.draw_arc(c, 26, -PI / 2, -PI / 2 + TAU * p.hold.t / p.hold.need, 40, BONE, 5)
		var nm := {"teleport": "Teletrasporto: non potrai tornare", "vault": "Scassini…", "trap": "Disinneschi…", "recover": "Recuperi…", "empty": "Svuoti la borsa…", "seize": "Lo prendi…", "revive": "Lo rianimi…", "bandage": "Ti fasci…", "serum": "Ti inietti il siero…"}
		_t(c + Vector2(0, 58), nm.get(p.hold.what, "Studi…" if p.hold.what in ["odd_brew", "odd_relic"] else "Bevi…" if p.hold.what in ["flask"] or Bal.POTIONS.has(p.hold.what) else "Mangi…"), 22, BONE, f_b, C)
	elif p.hammer.is_empty():
		if ghost_text != "":
			_t(c + Vector2(0, 44), ghost_text, 22, BONE, f_b, C)
		elif not p.target.is_empty() and not p.target.get("mute", false):      # cio' che si rompe a vuoto non lo dice
			var ic: String = p.target.get("icon", AIMED.get(p.target.type, ""))
			var tone := BONE
			if p.target.type == "drop" and Net.objs.has(p.target.id) and not Net.objs[p.target.id].data.items.is_empty():
				ic = Net.objs[p.target.id].data.items.keys()[0]
				tone = Bal.info(ic).get("col", BONE)
			if ic != "":
				var tw := f_h.get_string_size(p.target.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
				_icon(ic, c + Vector2(-tw * 0.5 - 28, 40), tone, null, 0.66)
			if ic != "" and p.target.type == "drop" and Net.objs[p.target.id].data.items.keys().any(Camp.asked):
				coin(_c, c + Vector2(f_h.get_string_size(p.target.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x * 0.5 + 20, 40), 9.0)
			_t(c + Vector2(0, 48), p.target.name, 25, BONE, f_h, C)
			_t(c + Vector2(0, 74), p.target.text, 21, DIM, f_b, C)
	var y := S.y - 172.0
	var info := ""
	if not p.tie.is_empty():
		var out: float = p.tie_used() + p.tie.piv[p.tie.piv.size() - 1].distance_to(p.chest())
		info = ("Corda  %d / %d m" if p.tie.kind == "rope" else "Cordino  %d / %d m") % [mini(int(ceil(out)),int(p.tie.max)), int(p.tie.max)]
		if p.hang() and out>p.tie.max+.105: info += "  +%d cm" % roundi((out-p.tie.max)*100.)
		if p.hang(): info += "      %s   [Shift+S] veloce   [A/D] dondola   [Spazio] spinta   [Z] sgancia" % ("[W] sali   [S] scendi" if p.looks_up() else "[W] avanti, guarda su per salire   [S] scendi")
	if p.mode == Player.M.CLIMB:
		info = Bal.ROCK_NAME[p.rock] + ("      " + info if info != "" else "")
		if p.rock == 2: info += "      Muoviti o cede!"
	if p.sitting:
		info = ("Al fuoco: ti scaldi e la fatica cala.  [Tab] zaino" if p.can_cook() else "Riposi: la fatica cala") if p.rest_left() > 0.0 and p.fatigue > 0.0 else "Più di così non recuperi qui"
		info += "      [Spazio] alzati"
	if info != "":
		_t(Vector2(S.x * 0.5, y), info, 21, RED if p.mode == Player.M.CLIMB and p.rock >= 2 else BONE, f_b, C)

## A che profondita' stanno i prossimi rifugi.
func _refuges() -> String:
	var ys := Array(game.gen.fins).map(func(p): return int(Net.deep - p.y))
	return "%d rifugi, fra %d e %d m" % [ys.size(), ys.min(), ys.max()]

## Profondimetro: tu, i compagni, la nube che scende e i rifugi.
func _gauge(S: Vector2) -> void:
	var x := S.x - 58.0
	var y0 := 70.0
	var h := S.y - 210.0
	var dep := game.gen.depth + Bal.REFUGE_RISE
	var at := func(wy: float) -> float: return y0 + clampf(-wy / dep, 0, 1) * h
	_c.draw_line(Vector2(x, y0), Vector2(x, y0 + h), Color(BONE, 0.35), 2)
	for i in range(ceili(Net.deep / 100.0), int((Net.deep + dep) / 100.0) + 1):
		var yy: float = at.call(Net.deep - i * 100.0)
		var maj := i % 5 == 0
		_c.draw_line(Vector2(x - (9 if maj else 4), yy), Vector2(x, yy), Color(BONE, 0.45 if maj else 0.25), 2)
		if maj: _t(Vector2(x + 8, yy + 6), str(i * 100), 16, Color(BONE, 0.4))
	var ty := game.toxic_y()
	var fy: float = at.call(ty)
	if ty < 0: _c.draw_rect(Rect2(x - 5, y0, 10, fy - y0), Color(TOX, 0.75))
	for f in game.gen.fins: _c.draw_rect(Rect2(x - 8, at.call(f.y) - 1, 16, 3), RED)
	for id in Net.states:
		if id != Net.me() and Net.players.has(id) and Net.players[id].status == "cave":
			_c.draw_circle(Vector2(x, at.call(Net.states[id][0].y)), 5, Net.players[id].color.lightened(0.25))
	var py := game.focus_pos().y
	var my: float = at.call(py)
	_c.draw_colored_polygon(PackedVector2Array([Vector2(x - 4, my), Vector2(x - 17, my - 8), Vector2(x - 17, my + 8)]), BONE)
	_t(Vector2(x - 24, my + 9), "%d m" % game.depth_now(), 27, BONE, f_h, HORIZONTAL_ALIGNMENT_RIGHT)
	var el := Net.elapsed()
	var g := Bal.grace_seconds(Net.size, Net.cloud)
	var R := HORIZONTAL_ALIGNMENT_RIGHT
	if Net.cloud == Bal.CLOUD_OFF: _t(Vector2(S.x - 28, 40), "Nube spenta", 21, DIM, f_b, R)
	elif el < g:
		_t(Vector2(S.x - 28, 40), "La nube scende tra %d:%02d" % [int(g - el) / 60, int(g - el) % 60], 21, TOX, f_b, R)
	else:
		var d := ty - py
		_t(Vector2(S.x - 28, 40), ("Nube tossica %d m sopra" % int(d)) if d > 1 else "SEI NELLA NUBE", 21, TOX if d > 40 else RED, f_h if d < 40 else f_b, R)

func _team(_S: Vector2) -> void:
	var y := 44.0
	var alive := 0
	var rdy := 0
	for id in Net.players:
		var q: Dictionary = Net.players[id]
		if q.status == "cave":
			alive += 1; rdy += int(q.ready and (not Net.players[Net.me()].ready or q.get("via", 0) == Net.players[Net.me()].get("via", 0)))
		if id == Net.me(): continue
		var tag: String = {"cave": "", "dead": "morto", "out": "in superficie", "wait": "in attesa", "lobby": ""}[q.status]
		_c.draw_rect(Rect2(36, y - 15, 5, 18), q.color)
		_t(Vector2(50, y), q.name, 22, BONE if q.status == "cave" else DIM)
		var nx := 50 + f_b.get_string_size(q.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 12
		if tag != "": _t(Vector2(nx, y), tag, 19, DIM)
		elif Net.states.has(id):
			_c.draw_rect(Rect2(nx, y - 11, 70, 7), INK)
			_c.draw_rect(Rect2(nx, y - 11, 70 * Net.states[id][6] / 100.0, 7), RED.darkened(0.15))
		y += 30
	if game.player and game.player.alive and not game.main.hero.d.get("pend", []).is_empty():      # freccia gialla: c'e' una carta da scegliere
		_c.draw_colored_polygon(PackedVector2Array([Vector2(46, y - 14), Vector2(56, y - 1), Vector2(50, y - 1), Vector2(50, y + 8), Vector2(42, y + 8), Vector2(42, y - 1), Vector2(36, y - 1)]), YEL)
		_t(Vector2(66, y + 6), "Perk disponibile!  [K]", 22, YEL, f_h)
		y += 34
	if rdy > 0: _t(Vector2(36, y + 6), "Nel rifugio: %d / %d" % [rdy, alive] if rdy < alive or Net.gathered() else "La via di sotto si sta aprendo", 22, YEL, f_h)
