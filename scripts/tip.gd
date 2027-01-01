class_name Tip
extends Control
## Riquadro accanto al mouse: cos'e' un oggetto, i suoi numeri, a cosa serve. Uno per ogni cosa che lo vuole: Tip.on(controllo, chiedi).
## chiedi() risponde {} (niente), {k, n, d, need, acts} per un oggetto o {title, text} per il resto.
##   need = ingredienti da mostrare (ricetta), acts = righe gialle coi tasti, own = quanti ne ho di k.

const WIDE := 372.0
const PAD := 14.0
const MAKES := 6               ## cose costruibili mostrate al massimo
const WEAR := {"head": "In testa", "body": "Sul corpo", "hand": "Alle mani", "legs": "Alle gambe", "feet": "Ai piedi", "belt": "In vita", "acc": "Accessorio", "shield": "Mano sinistra",
	"gun": "Pezzo per armi a distanza", "blade": "Pezzo per armi da mischia"}

static var f_t: Font = load("res://assets/fonts/title.woff2")
static var f_b: Font = load("res://assets/fonts/body.woff2")
static var f_h: Font = load("res://assets/fonts/bold.woff2")

var over: Control
var ask: Callable
var shown := {}                ## cosa si legge adesso
var _tall := 0.0
var _draws := false

static func on(c: Control, f: Callable) -> Tip:
	var t := Tip.new()
	t.over = c
	t.ask = f
	t.top_level = true
	t.z_index = 100
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.visible = false
	c.add_child(t)
	c.mouse_entered.connect(t.set_process.bind(true))
	c.mouse_exited.connect(t.hush)
	c.visibility_changed.connect(t.hush)
	return t

## Godot accende _process da solo quando il nodo entra in scena: si guarda il mouse solo mentre e' sopra.
func _ready() -> void:
	set_process(false)

func hush() -> void:
	visible = false
	shown = {}
	set_process(false)

func _process(_dt: float) -> void:
	if not over.is_visible_in_tree() or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		visible = false
		return
	tell(ask.call(), over.get_global_mouse_position())

func tell(what: Dictionary, m: Vector2) -> void:
	shown = what
	visible = not what.is_empty()
	if not visible: return
	_draws = false
	_tall = _body()
	size = Vector2(WIDE, _tall)
	var s := get_viewport_rect().size
	var p := m + Vector2(22, 18)
	if p.x + WIDE > s.x - 6.0: p.x = m.x - WIDE - 14.0
	global_position = Vector2(maxf(6.0, p.x), clampf(p.y, 6.0, maxf(6.0, s.y - _tall - 6.0)))
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Hud.NIGHT)
	draw_rect(Rect2(Vector2.ZERO, size), Color(Hud.OCHRE, 0.9), false, 2.0)
	_draws = true
	_body()

# ------------------------------------------------------------------ righe

func _str(p: Vector2, t: String, sz: int, col: Color, f: Font) -> void:
	if _draws: draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

func _para(y: float, t: String, sz: int, col: Color) -> float:
	if t == "": return y
	if _draws: draw_multiline_string(f_b, Vector2(PAD, y + sz), t, HORIZONTAL_ALIGNMENT_LEFT, WIDE - PAD * 2.0, sz, -1, col)
	return y + f_b.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, WIDE - PAD * 2.0, sz).y + 6.0

## Titoletto e simboli con accanto una scritta, che vanno a capo da soli. list = [[simbolo, scritta, colore]]
func _icons(y: float, head: String, list: Array) -> float:
	if list.is_empty(): return y
	_str(Vector2(PAD, y + 15), head, 15, Hud.DIM, f_h)
	y += 22.0
	var x := PAD
	for e: Array in list:
		var w := 32.0 + f_b.get_string_size(e[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 12.0
		if x > PAD and x + w - 12.0 > WIDE - PAD:
			x = PAD
			y += 30.0
		if _draws and e[0] != "": Hud.draw_icon(self, e[0], Vector2(x + 13, y + 13), Bal.info(e[0]).get("col", Hud.BONE) if e[0] != "pack" else Hud.BONE, 0.5)
		_str(Vector2(x + (30.0 if e[0] != "" else 0.0), y + 19), e[1], 17, e[2], f_b)
		x += w
	return y + 34.0

## Disegna, o misura soltanto: torna l'altezza.
func _body() -> float:
	var y := PAD
	if shown.has("title"):
		_str(Vector2(PAD, y + 20), shown.title, 23, Hud.BONE, f_h)
		return _para(y + 30.0, shown.get("text", ""), 18, Color(Hud.BONE, 0.8)) + PAD - 4.0
	var k: String = shown.k
	var n: int = shown.get("n", 1)
	var d: float = shown.get("d", -1.0)
	var pack := k == "pack"
	var I: Dictionary = {"name": "Zaino", "kg": 0.0, "text": "Apre altre caselle. Rifacendolo diventa più grande."} if pack else Bal.info(k)
	if _draws:
		draw_rect(Rect2(PAD, y, 54, 54), Hud.ROW)
		Hud.draw_icon(self, k, Vector2(PAD + 27, y + 27), I.get("col", Hud.BONE), 0.95)
	var nm: String = (I.name if pack else Cook.name_of(k, d)) + ("  ×%d" % n if n > 1 else "")
	var sz := 23
	while sz > 16 and f_h.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > WIDE - PAD * 2.0 - 66.0: sz -= 1
	_str(Vector2(PAD + 66, y + 21), nm, sz, Hud.BONE, f_h)
	var sub := [] if pack else ["in cintura non pesa"] if shown.get("hung", false) else ["%.1f kg" % (float(I.kg) * n) if float(I.kg) * n >= 0.05 else "leggerissimo"]
	if I.has("val"): sub.append("vale %d crediti" % (int(I.val) * n))
	if I.has("wear"): sub.append(WEAR.get(I.wear, "Si indossa").to_lower())
	_str(Vector2(PAD + 66, y + 46), "  ·  ".join(sub), 17, Hud.DIM, f_b)
	y += 64.0
	if not pack and Camp.asked(k):
		if _draws: Hud.coin(self, Vector2(PAD + 9, y + 9), 7.0)
		_str(Vector2(PAD + 26, y + 15), "Lo chiede una missione", 17, Hud.COIN, f_h)
		y += 26.0
	if I.has("uses") and d >= 0.0:      # quanto regge ancora
		var most := float(I.uses)
		if _draws:
			draw_rect(Rect2(PAD, y + 4, 200, 8), Hud.ROW)
			draw_rect(Rect2(PAD, y + 4, 200 * clampf(d / most, 0.0, 1.0), 8), Hud.RED if d < most * 0.25 else Hud.YEL)
		_str(Vector2(PAD + 212, y + 15), "%d/%d %s" % [ceili(d), int(most), "sorsi" if k == "flask" else ("danni" if k in ["armor", "buckler", "shield"] else "colpi")], 16, Hud.BONE, f_b)
		y += 24.0
	var cooked := Cook.EMPTY.has(k) and d > 0.0
	if cooked:      # il piatto: porzioni, bonus sommati, cosa c'e' dentro
		var F := Cook.food(d)
		var me: Hero = Camp._here.main.hero if Camp._here != null and is_instance_valid(Camp._here.main) else Hero.new({})
		var more: float = (1.0 + me.v("food")) * me.skill("food")
		var bits := []
		if k != "dish": bits.append("%d porzioni su 4" % Cook.portions(d) if Cook.portions(d) > 1 else "l'ultima porzione")
		if F.food > 0.0: bits.append("sazia %d" % roundi(F.food * more))
		if F.drink > 0.0: bits.append("disseta %d" % roundi(F.drink))
		y = _para(y, ", ".join(bits).left(1).to_upper() + ", ".join(bits).substr(1) + ".", 18, Hud.BONE)
		y = _para(y, "Per 5 minuti: " + ", ".join(Cook.bonus(F.fx, more)) + ".", 18, Hud.SLIME)
		var n2 := Cook.tally(Cook.list(d))
		y = _icons(y, "Dentro", n2.keys().map(func(q): return [q, "×%d" % n2[q], Hud.BONE]))
	elif not pack and Cook.ING.has(k):
		y = _para(y, "In %s: %s%s." % [" e ".join(Cook.ING[k].in.map(func(q): return {"pot": "pentola", "pan": "padella"}[q])), ", ".join(Cook.bonus(Cook.ING[k].fx, 1.0 + maxf(d, 0.0) / 100.0)), " (+%d%% foraging)" % roundi(d) if d >= 0.5 else ""], 18, Hud.SLIME)
	var facts := numbers(k)
	if not facts.is_empty():
		var x := PAD
		for f: Array in facts:
			var w := f_b.get_string_size(f[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 7.0 + f_h.get_string_size(f[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			if x > PAD and x + w > WIDE - PAD:
				x = PAD
				y += 24.0
			_str(Vector2(x, y + 16), f[0], 16, Hud.DIM, f_b)
			_str(Vector2(x + w - f_h.get_string_size(f[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x, y + 16), f[1], 18, Hud.BONE, f_h)
			x += w + 20.0
		y += 28.0
	if k == Sling.K: y = _para(y, Sling.tell(d) + ".", 18, Hud.SLIME)
	var fx := "" if pack or k == "dish" else Gear.tell(k)
	if fx != "": y = _para(y, fx.left(1).to_upper() + fx.substr(1) + ".", 18, Hud.SLIME)
	y = _para(y, I.get("text", ""), 18, Color(Hud.BONE, 0.85))
	var own: Callable = shown.get("own", Callable())
	var lv: int = Bal.WEAPONS[k].get("lv", 0) if Bal.WEAPONS.has(k) else 0
	if lv > 0:
		var ready: bool = _level() >= lv
		y = _para(y, "Armi a distanza %d%s" % [lv, "" if ready else ": non sai ancora usarla"], 18, Hud.SLIME if ready else Hud.RED)
	if Bal.WEAPONS.has(k):
		var am: String = Bal.WEAPONS[k].ammo
		y = _icons(y, "Spara", [[am, Bal.info(am).name + ("  %d" % own.call(am) if own.is_valid() else ""), Hud.BONE]])
	if shown.has("need"):
		y = _icons(y, "Servono", shown.need.keys().map(func(q):
			var have: int = own.call(q) if own.is_valid() else 0
			return [q, "%s %d/%d" % [Bal.info(q).name, have, shown.need[q]], Hud.SLIME if have >= int(shown.need[q]) else Hud.RED]))
	elif not pack:
		y = _icons(y, "Serve per", _makes(k))
		if Bal.SCRAP.has(k): y = _icons(y, "Svuotato dà" if Cook.EMPTY.has(k) or k.begins_with("l_") else "Smontato dà", Bal.SCRAP[k].keys().map(func(q): return [q, "×%d" % Bal.SCRAP[k][q], Hud.BONE]))
	for a: String in shown.get("acts", []):
		if a == "": continue
		_str(Vector2(PAD, y + 16), a, 17, Hud.YEL, f_b)
		y += 23.0
	return y + PAD - 6.0

## Cio' che si costruisce con k; gli schemi ancora da trovare si contano soltanto.
static func _makes(k: String) -> Array:
	var out := []
	var seen := []
	var dark := 0
	for r: Dictionary in Bal.RECIPES + [Bal.FIRST_PACK]:
		if not r.need.has(k) or r.out in seen: continue
		seen.append(r.out)
		if Camp._here != null and is_instance_valid(Camp._here.main) and not Camp._here.main.knows(r.out): dark += 1
		else: out.append([r.out, r.get("name", "Zaino" if r.out == "pack" else Bal.info(r.out).name), Hud.BONE])
	var more := out.size() - MAKES
	out = out.slice(0, MAKES)
	if more > 0: out.append(["", "e altre %d cose" % more if more > 1 else "e un'altra cosa", Hud.DIM])
	if dark > 0: out.append(["", "%d schemi da trovare" % dark if dark > 1 else "uno schema da trovare", Hud.DIM])
	return out

## Livello di Armi a distanza di chi guarda.
static func _level() -> int:
	if Camp._here == null or not is_instance_valid(Camp._here.main) or not Camp._here.main.hero.exists(): return Bal.NOBODY
	return Camp._here.main.hero.level("fuoco")

## I numeri di armi, rune e scudi: [[nome, valore]]
static func numbers(k: String) -> Array:
	var out := []
	if Bal.WEAPONS.has(k):
		var w: Dictionary = Bal.WEAPONS[k]
		if w.dmg > 0.0:
			out.append(["Danno", "%d" % w.dmg if w.pellets < 2 else "%d × %d" % [w.pellets, w.dmg]])
			out.append(["Testa", "×%s" % String.num(w.head, 1)])
		if w.mag > 1: out.append(["Caricatore", str(w.mag)])
		if w.reload > 0.0: out.append(["Ricarica", "%s s" % String.num(w.reload, 1)])
	elif Bal.MELEE.has(k):
		out.append(["Danno", "%d" % Bal.MELEE[k].dmg])
		out.append(["Un colpo ogni", "%s s" % String.num(Bal.MELEE[k].cool, 1)])
	elif Bal.RUNES.has(k):
		if Bal.RUNES[k].has("dmg"): out.append(["Danno", "%d" % Bal.RUNES[k].dmg])
		out.append(["Carica", "%s s" % String.num(Bal.RUNES[k].cast, 1)])
	elif k == "acid": out.append(["Danno", "%d" % Bal.ACID.dmg])
	elif k == "stone": out.append_array([["Danno", "%d" % Bal.STONE_DAMAGE], ["Borsa", "2 unità"]])
	elif k == "boom": out.append_array([["Danno", "%d" % Bal.BOOM_DAMAGE], ["Raggio", "%d m" % Bal.BOOM_R], ["Borsa", "1 unità"]])
	var b: float = Bal.info(k).get("block", 0.0) if k != "pack" else 0.0
	if b > 0.0: out.append(["Para", "%d%%" % roundi(b * 100.0)])
	return out
