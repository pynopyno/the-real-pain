class_name CampUi
extends RefCounted
## Schermate del campo base: deposito e banco, mercante, contratti. Le regole stanno in Camp.

var m: Node
var c: Camp
var msg := ""
var tab := 0            ## banco: 0 attrezzi, 1 vestiti, 2 cucina, 3 alchimia, 4 armi, 5 smonta
var pick := ""         ## posto del corpo scelto nella schermata Vestiti, "" = tutti
var _info: Label
var _at := {}           ## dove era arrivato lo scorrimento di ogni elenco

const PAGES := [["Deposito", "stash"], ["Vestiti", "wear"], ["Mercante", "shop"], ["Contratti", "jobs"], ["Officina", "work"]]
const DIMMED := Color(Hud.BONE, 0.6)

## Casella con disegno e quantita'.
class Tile extends Button:
	var k := ""
	var n := 1
	var pale := false
	func _init() -> void:
		custom_minimum_size = Vector2(74, 74)
		draw.connect(func() -> void:
			var col: Color = Bal.info(k).get("col", Hud.BONE)
			Hud.draw_icon(self, k, size * 0.5 - Vector2(0, 4), Color(col, 0.3 if pale else 1.0), 1.0)
			if Camp.asked(k): Hud.quest(self, Rect2(Vector2.ZERO, size))
			if n > 1: draw_string(get_theme_font("font"), Vector2(0, size.y - 7), str(n), HORIZONTAL_ALIGNMENT_RIGHT, size.x - 7, 19, Hud.BONE))

## Posto del corpo: cio' che si porta, o il suo nome se e' vuoto.
class Spot extends Button:
	var k := ""
	var slot := ""
	var left := 0.0
	var d := -1.0
	var on := false
	func _init() -> void:
		custom_minimum_size = Vector2(74, 74)
		draw.connect(func() -> void:
			if on: draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), Hud.YEL, false, 2.0)
			if k != "":
				Hud.draw_icon(self, k, size * 0.5 - Vector2(0, 3), Bal.info(k).get("col", Hud.BONE), 1.0)
				if k == Sling.K: Sling.mark(self, Rect2(Vector2.ONE * 3, size - Vector2.ONE * 6), d)
				if left > 0.0: draw_rect(Rect2(8, size.y - 9, (size.x - 16) * clampf(left, 0.0, 1.0), 3), Hud.YEL)
				return
			var nm: String = {"handl": "mano sx", "handr": "mano dx", "belt1": "cintura", "belt2": "marsupio", "gun": "arma", "blade": "lama"}.get(slot, {"gun": "canna", "blade": "lama", "acc": "ninnolo", "sling": "borsa"}.get(Gear.SLOTS[slot][0], Gear.SLOTS[slot][1].to_lower()))
			draw_string(get_theme_font("font", "Label"), Vector2(0, size.y * 0.5 + 5), nm, HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, Color(Hud.BONE, 0.45)))

func _init(main: Node) -> void:
	m = main
	c = m.camp

func open(k: String) -> void:
	msg = ""
	_go(k)

func _go(k: String) -> void:
	match k:
		"stash": stash()
		"wear": wear()
		"shop": shop()
		"jobs": jobs()
		"work": m._workshop()
		_: m._lobby()

## Tasti per girare il campo. Il numero dice se c'e' qualcosa da fare.
func nav(p: Node, here := "") -> void:
	for x in PAGES:
		var n := c.ready_n() if x[1] == "jobs" else 0
		var b: Button = m._btn(p, x[0] + (" (%d)" % n if n > 0 else ""), open.bind(x[1]), 146)
		b.disabled = x[1] == here
		if n > 0: b.add_theme_color_override("font_color", Hud.SLIME)

func _head(v: Node, title: String, here: String) -> void:
	var r: HBoxContainer = m._row(v, 12)
	m._lab(r, title, 50, Hud.BONE, true).custom_minimum_size.x = 330
	m._btn(r, "Campo", func(): m._lobby(), 130)
	nav(r, here)
	var l: Label = m._lab(r, "%d crediti" % int(m.profile.credits), 28, Hud.YEL)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

## Il menu del fuoco, con cio' che sta nel deposito.
func fire() -> void:
	var k := CookUi.new()
	k.camp = c
	k.done = func():
		k.queue_free()
		_go.call_deferred("stash")
	m.layer.add_child(k)
	k.open()

func _foot(v: Node) -> void:
	_info = m._lab(v, msg if msg != "" else " ", 22, Hud.YEL)
	_info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS      # una scheda lunga non allarga la pagina

func _list(p: Node, id: String, w: int, h: int) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.custom_minimum_size = Vector2(w + 14, h)
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(s)
	var v: VBoxContainer = m._col(s, w)
	v.add_theme_constant_override("separation", 6)
	s.set_deferred("scroll_vertical", _at.get(id, 0))
	s.get_v_scroll_bar().value_changed.connect(func(x): _at[id] = int(x))
	return v

func _grid(p: Node, cols: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	for s in ["h_separation", "v_separation"]: g.add_theme_constant_override(s, 6)
	p.add_child(g)
	return g

## Quanti ne ho: nel deposito al campo, addosso nella grotta.
func _own(k: String) -> int:
	return m.game.player.have(k) if stall and m.game and m.game.player else c.count(k)

## about: righe coi tasti nel riquadro; left: cosa fa il clic; right: il clic destro, se c'e'.
func _tile(p: Node, k: String, n: int, d: float, about: Array, left: Callable, right := Callable(), pale := false) -> void:
	var t := Tile.new()
	t.k = k; t.n = n; t.pale = pale
	Tip.on(t, func(): return {"k": k, "n": n, "d": d, "own": _own, "acts": about})
	t.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT and right.is_valid(): right.call())
	t.pressed.connect(left)
	p.add_child(t)

## Fa una cosa e ridisegna.
func _do(f: Callable, page: String) -> void:
	var r = f.call()
	msg = r if r is String else ""
	Sfx.play("rope", -12.0, 1.2)
	_go.call_deferred(page)

# ------------------------------------------------------------------ deposito

func stash() -> void:
	var v: VBoxContainer = m._page("Deposito")
	_head(v, "Deposito", "stash")
	var h: HBoxContainer = m._row(v, 34)
	var a: VBoxContainer = m._col(h, 400)
	m._lab(a, "Con sé", 30, Hud.BONE, true)
	if m.hero.exists():
		var l := _list(a, "con", 400, 510)
		var g: Gear = m.hero.gear()
		if not g.on.is_empty():
			m._lab(l, "Addosso", 20, DIMMED)
			var w := _grid(l, 5)
			for s in g.on: _tile(w, g.on[s].k, 1, g.on[s].d, ["[Clic] nel deposito"], func(): _do(c.undress.bind(s), "stash"))
		for x in [["bag", "Zaino"], ["sack", "Borsa"]]:
			var b := c.bag(x[0])
			if b == null: continue
			m._lab(l, "%s: %d caselle libere" % [x[1], b.cells.size() - b._taken().size()], 20, DIMMED)
			var w := _grid(l, 5)
			for i in b.st.size(): _tile(w, b.st[i].k, b.st[i].n, b.st[i].d, ["[Clic] nel deposito"], func(): _do(c.store.bind(x[0], i), "stash"))
		m._btn(a, "Deposita materiali e cibo", func(): _do(c.store_scraps, "stash"), 400)
		var e: Label = m._lab(a, "La dotazione scelta al campo si aggiunge alla partenza.", 18, DIMMED)
		e.autowrap_mode = TextServer.AUTOWRAP_WORD
	else: m._btn(a, "Scegli un combattente", func(): m._with_hero(func(): m._new_ready(); stash()), 400)
	var b2: VBoxContainer = m._col(h, 486)
	m._lab(b2, "Deposito   %d / %d" % [m.profile.stash.size(), Camp.SLOTS], 30, Hud.BONE, true)
	var q := _grid(_list(b2, "dep", 480, 510), 6)
	for i in m.profile.stash.size():
		var s: Array = m.profile.stash[i]
		var worn: bool = Bal.info(s[0]).has("wear")
		_tile(q, s[0], int(s[1]), float(s[2]), ["[Clic] nello zaino", "[Clic destro] indossa" if worn else ""], func(): _do(c.pack.bind(i), "stash"), (func(): _do(c.dress.bind(i), "stash")) if worn else Callable())
	m._btn(b2, "Riordina", func(): _do(c.sort, "stash"), 486)
	m._lab(b2, "Resta qui anche se l'esploratore muore.", 18, DIMMED)
	var d: VBoxContainer = m._col(h, 430)
	m._lab(d, "Banco", 30, Hud.BONE, true)
	var tr := _grid(d, 3)
	for i in 6:
		var tb: Button = m._btn(tr, ["Attrezzi", "Vestiti", "Cucina", "Alchimia", "Armi", "Smonta"][i], func(): tab = i; _do(func(): return "", "stash"), 139)
		tb.disabled = tab == i
		if i == 5: _lit(tb)
	var r := _list(d, "banco%d" % tab, 430, 430)
	if tab == 5: _junk(r)
	if tab == 2: m._btn(r, "Accendi il fuoco e cucina", fire, 424)
	for i in Bal.RECIPES.size():
		var R := c.recipe(i)
		if BagUi._sheet(Bal.RECIPES[i].out) != tab: continue
		if not m.knows(R.out):
			m._lab(r, "Schema da trovare", 20, Hud.DIM)
			continue
		var need := ",  ".join(R.need.keys().map(func(k): return "%s %d" % [Bal.info(k).name, R.need[k]] if k == "water" else "%s %d/%d" % [Bal.info(k).name, c.count(k), R.need[k]]))
		var bt: Button = m._btn(r, R.get("name", Bal.info(R.out).name) + ("  ×%d" % R.n if R.has("n") else ""), func(): _do(c.make.bind(i), "stash"), 424)
		bt.alignment = HORIZONTAL_ALIGNMENT_LEFT
		bt.disabled = not c.can_make(i)
		_wrap(m._lab(r, need, 17, DIMMED if c.can_make(i) else Hud.DIM), 420)
		Tip.on(bt, func(): return {"k": R.out, "n": R.get("n", 1), "need": R.need, "own": c.count})
	m._lab(d, "Usa solo ciò che sta nel deposito." if tab < 5 else "I materiali vanno nel deposito.", 18, DIMMED)
	_foot(v)

## Smonta e' l'unica scheda che disfa invece di costruire: accesa, ambra, diversa dalle altre (0.48, richiesta del committente).
func _lit(b: Button) -> void:
	for x in [["normal", Hud.OCHRE, 7], ["hover", Hud.OCHRE.lightened(0.18), 11], ["pressed", Hud.YEL, 11], ["disabled", Hud.YEL, 11]]:
		var s: StyleBoxFlat = m._sb(x[1], Hud.YEL.lightened(0.3))
		s.shadow_color = Color(Hud.YEL, 0.38)
		s.shadow_size = x[2]
		b.add_theme_stylebox_override(x[0], s)
	for q in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: b.add_theme_color_override(q, Hud.BONE.lightened(0.6))
	b.add_theme_color_override("font_disabled_color", Hud.PANEL)

## Smontare: ogni pila del deposito, dello zaino e della borsa, con cio' che se ne ricava.
func _junk(p: Node) -> void:
	var l := c.junk()
	if l.is_empty(): _wrap(m._lab(p, "Niente da smontare, né nel deposito né nello zaino.", 20, DIMMED), 420)
	for j: Array in l:
		var r: HBoxContainer = m._row(p, 6)
		r.mouse_filter = Control.MOUSE_FILTER_PASS
		_tile(r, j[2], j[3], j[4], ["[Clic] smontane uno"], func(): _do(c.scrap.bind(j[0], j[1], 1), "stash"))
		var x: VBoxContainer = m._col(r, 166)
		x.add_theme_constant_override("separation", 2)
		var nm: Label = m._lab(x, Bal.info(j[2]).name, 18)
		nm.custom_minimum_size.x = 166
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var y := Control.new()      # i materiali, con la loro icona
		y.custom_minimum_size = Vector2(166, 34)
		y.draw.connect(func():
			var at := 14.0
			for q: String in Bal.SCRAP[j[2]]:
				Hud.draw_icon(y, q, Vector2(at, 17), Bal.info(q).get("col", Hud.BONE), 0.5)
				y.draw_string(y.get_theme_font("font", "Label"), Vector2(at + 15, 24), "×%d" % Bal.SCRAP[j[2]][q], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Hud.SLIME)
				at += 54.0)
		x.add_child(y)
		if j[0] != "": m._lab(x, "nello zaino" if j[0] == "bag" else "nella borsa", 15, DIMMED)
		m._btn(r, "Smonta", func(): _do(c.scrap.bind(j[0], j[1], 1), "stash"), 92)
		if j[3] > 1: m._btn(r, "Tutti", func(): _do(c.scrap.bind(j[0], j[1], j[3]), "stash"), 68)

# ------------------------------------------------------------------- vestiti

## Colonne di posti attorno alla figura.
const SEATS := [["acc1", "acc2", "acc3", "gun1", "gun2"], ["head", "handl", "belt1", "legs"], ["body", "handr", "belt2", "feet"], ["acc4", "acc5", "acc6", "blade1", "blade2"]]

func wear() -> void:
	var v: VBoxContainer = m._page("Vestiti")
	_head(v, "Vestiti", "wear")
	if not m.hero.exists():
		_wrap(m._lab(v, "Prima serve un esploratore da vestire.", 22, DIMMED), 700)
		m._btn(v, "Scegli un combattente", func(): m._with_hero(func(): m._new_ready(); wear()), 400)
		_foot(v)
		return
	var h: HBoxContainer = m._row(v, 30)
	var a: VBoxContainer = m._col(h, 560)
	m._lab(a, m.hero.d.name, 30, Hud.BONE, true)
	var f: HBoxContainer = m._row(a, 6)
	for i in SEATS.size():
		if i == 2: m._figure(f, Hero.RACES.keys().find(m.hero.d.race))
		var q: VBoxContainer = m._col(f, 74)
		q.add_theme_constant_override("separation", 8)
		q.alignment = BoxContainer.ALIGNMENT_CENTER
		for s: String in SEATS[i]: _spot(q, s)
	var sl: HBoxContainer = m._row(a, 8)
	sl.alignment = BoxContainer.ALIGNMENT_CENTER
	for s: String in Sling.SLOTS: _spot(sl, s)
	_wrap(m._lab(a, "Clic su un posto vuoto: vedi solo ciò che ci sta. Clic su un capo: lo togli, e va nel deposito.", 18, DIMMED), 550)
	var b: VBoxContainer = m._col(h, 420)
	m._lab(b, "Da indossare" if pick == "" else Gear.SLOTS[pick][1], 30, Hud.BONE, true)
	var l := _list(b, "armadio", 420, 480)
	var w := c.wardrobe(pick)
	if w.is_empty(): _wrap(m._lab(l, "Niente per questo posto, né nel deposito né nello zaino.", 20, DIMMED), 410)
	for j: Array in w:
		var r: HBoxContainer = m._row(l, 8)
		r.mouse_filter = Control.MOUSE_FILTER_PASS
		var put_on := func(): _do(c.dress.bind(j[1], j[0], pick), "wear")
		_tile(r, j[2], j[3], j[4], ["[Clic] indossa"], put_on)
		var x: VBoxContainer = m._col(r, 226)
		x.add_theme_constant_override("separation", 0)
		m._lab(x, Bal.info(j[2]).name + ("" if j[0] == "" else "  (zaino)" if j[0] == "bag" else "  (borsa)"), 19)
		_wrap(m._lab(x, Gear.tell(j[2]), 16, Hud.SLIME), 226)
		m._btn(r, "Indossa", put_on, 96)
	if pick != "": m._btn(b, "Mostra tutto", func(): pick = ""; _do(func(): return "", "wear"), 420)
	var d: VBoxContainer = m._col(h, 330)
	m._lab(d, "Statistiche", 30, Hud.BONE, true)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 20)
	g.add_theme_constant_override("v_separation", 2)
	d.add_child(g)
	var rows: Array = m.hero.sheet()
	for i: int in [0, 1, 18, 2, 3, 4, 19, 5, 6, 7, 8, 9, 11, 12, 14, 15, 17, 21]:
		m._lab(g, rows[i][0], 18, Color(Hud.BONE, 0.75)).custom_minimum_size.x = 220
		var t: Label = m._lab(g, rows[i][1], 18)
		t.custom_minimum_size.x = 80
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_foot(v)

func _spot(p: Node, s: String) -> void:
	var on: Dictionary = m.hero.gear().on
	var t := Spot.new()
	t.slot = s
	t.on = pick == s
	if on.has(s):
		t.k = on[s].k
		t.d = float(on[s].d)
		t.left = float(on[s].d) / float(Bal.info(t.k).uses) if Bal.info(t.k).has("uses") else 0.0
		Tip.on(t, func(): return {"k": t.k, "d": on[s].d, "own": _own, "acts": ["[Clic] toglilo", "[Clic destro] cosa ci sta"]})
	else: Tip.on(t, func(): return {"title": Gear.SLOTS[s][1], "text": BagUi.SPOT[Gear.SLOTS[s][0]], "acts": ["[Clic] cosa ci sta"]})
	var only := func(): pick = "" if pick == s else s; _do(func(): return "", "wear")
	t.pressed.connect(func() -> void:
		if on.has(s): _do(c.undress.bind(s), "wear")
		else: only.call())
	t.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT: only.call())
	p.add_child(t)

# ------------------------------------------------------------------ mercante

func shop() -> void:
	var v: VBoxContainer = m._page("Mercante")
	_head(v, "Mercante", "shop")
	var h: HBoxContainer = m._row(v, 34)
	var a: VBoxContainer = m._col(h, 430)
	m._lab(a, "Sempre sul banco", 30, Hud.BONE, true)
	var l := _list(a, "banco", 430, 600)
	for x in Camp.COUNTER: _ware(l, x[0], x[1], func(): _do(c.buy.bind(x[0], x[1]), "shop"), false)
	var b: VBoxContainer = m._col(h, 430)
	m._lab(b, "Arrivati oggi", 30, Hud.BONE, true)
	var o := c.offers()
	for i in o.size(): _ware(b, o[i], 1, func(): _do(c.buy_offer.bind(i), "shop"), i in c._sold())
	var t: Label = m._lab(b, "Cambiano a ogni spedizione. Ciò che compri va nel deposito." + ("" if c.deal() <= 0.0 else " Il carisma ti fa risparmiare il %d%%." % roundi(c.deal() * 100.0)), 18, DIMMED)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD
	var d: VBoxContainer = m._col(h, 456)
	m._lab(d, "Vendi", 30, Hud.BONE, true)
	var sp := c.spare_loot()
	m._btn(d, "Tutti i tesori: +%d crediti" % sp[1] if sp[0] > 0 else "Nessun tesoro da vendere", func(): _do(c.sell_loot, "shop"), 456).disabled = sp[0] == 0
	var g := _grid(_list(d, "vendi", 456, 490), 5)
	for i in m.profile.stash.size():
		var s: Array = m.profile.stash[i]
		var w := c.worth(s[0], int(s[1]))
		var odd: bool = s[0] in ["odd_brew", "odd_relic"]
		_tile(g, s[0], int(s[1]), float(s[2]), ["[Clic destro] fatti dire cos'è: %d crediti" % c.ask_price() if odd else "", "[Clic] vendi per %d crediti" % w if w > 0 else "Non la compra: il campo la dà già."], func(): if w > 0: _do(c.sell.bind(i), "shop"), (func(): _do(c.appraise.bind(i), "shop")) if odd else Callable(), w <= 0)
	m._lab(d, "I tesori chiesti da un contratto restano da parte.", 18, DIMMED)
	_foot(v)

func _ware(p: Node, k: String, n: int, f: Callable, gone: bool) -> void:
	var r: HBoxContainer = m._row(p, 10)
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(46, 48)
	var kk := "sack" if k == "schema" else k
	ic.draw.connect(func():
		Hud.draw_icon(ic, kk, Vector2(23, 24), Color(Bal.info(kk).get("col", Hud.BONE), 0.3 if gone else 1.0), 0.8)
		if Camp.asked(k): Hud.coin(ic, Vector2(38, 10), 7.0, 0.3 if gone else 1.0))
	r.add_child(ic)
	var nm: String = "Schema da imparare" if k == "schema" else Bal.info(k).name
	m._lab(r, nm + ("  ×%d" % n if n > 1 else ""), 22, Hud.DIM if gone else Hud.BONE).custom_minimum_size.x = 226
	var b: Button = m._btn(r, "Preso" if gone else "%d" % c.cost(k, n), f, 128)
	b.disabled = gone or int(m.profile.credits) < c.cost(k, n)
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	for x: Control in [ic, b]:
		Tip.on(x, func(): return {"title": "Schema da imparare", "text": "Impari a costruire qualcosa che non sai ancora fare."} if k == "schema" else {"k": k, "n": n, "own": _own})

# ------------------------------------------------------ mercante nella grotta

var stall: Control             ## aperto in partita

func cave(i: int) -> void:
	if stall: leave()
	var g: Game = m.game
	var p := g.player
	g.menu_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	stall = ColorRect.new()
	stall.color = Color(Hud.PANEL, 0.96)
	stall.theme = m.th
	stall.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.layer.add_child(stall)
	p.tree_exiting.connect(leave)
	var mg := MarginContainer.new()
	mg.set_anchors_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right"]: mg.add_theme_constant_override("margin_" + s, 90)
	for s in ["top", "bottom"]: mg.add_theme_constant_override("margin_" + s, 50)
	stall.add_child(mg)
	var v: VBoxContainer = m._col(mg, 1400)
	v.add_theme_constant_override("separation", 12)
	var r: HBoxContainer = m._row(v, 12)
	m._lab(r, "Mercante", 50, Hud.BONE, true).custom_minimum_size.x = 330
	m._btn(r, "Riparti  [Esc]", leave, 200)
	var l: Label = m._lab(r, "%d crediti" % int(m.profile.credits), 28, Hud.YEL)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var redo := func(f: Callable) -> void:
		var x = f.call()
		msg = x if x is String else ""
		Sfx.play("rope", -12.0, 1.2)
		if stall: cave.call_deferred(i)
	var h: HBoxContainer = m._row(v, 34)
	var a: VBoxContainer = m._col(h, 430)
	m._lab(a, "Sempre sul telo", 30, Hud.BONE, true)
	var q := _list(a, "telo", 430, 600)
	for x in Camp.COUNTER: _ware(q, x[0], x[1], func(): redo.call(_take.bind(p, x[0], x[1])), false)
	var b: VBoxContainer = m._col(h, 430)
	m._lab(b, "Trovati quaggiù", 30, Hud.BONE, true)
	var key := "grotta%d.%d.%d" % [Net.seed_v, Net.level, i]
	var gone: Array = g.bottega.sold.get_or_add(i, [])
	var o := c.offers(key)
	for j in o.size(): _ware(b, o[j], 1, func(): redo.call(func():
		var had := int(m.profile.credits)
		var say = _take(p, o[j], 1)
		if int(m.profile.credits) != had or o[j] == "schema" and say.begins_with("Schema"): gone.append(j)
		return say), j in gone)
	m._lab(b, "Ciò che compri va nello zaino.", 18, DIMMED)
	var d: VBoxContainer = m._col(h, 456)
	m._lab(d, "Vendi", 30, Hud.BONE, true)
	var w := _grid(_list(d, "svendi", 456, 560), 5)
	for B: Bag in [p.bag, p.sack]:
		if B == null: continue
		for s: Dictionary in B.st:
			var pay := c.cave_worth(s.k, s.n)
			var odd: bool = s.k in ["odd_brew", "odd_relic"]
			var about := ["[Clic destro] fatti dire cos'è: %d crediti" % c.ask_price() if odd else "", "[Clic] vendi per %d crediti" % pay if pay > 0 else "Non la compra."]
			_tile(w, s.k, s.n, s.d, about, func(): if pay > 0: redo.call(_give.bind(B, s, pay)), (func(): redo.call(_ask.bind(p, B, s))) if odd else Callable(), pay <= 0)
	_wrap(m._lab(d, "Quaggiù i tesori valgono il %d%%: al campo te li pagano interi." % roundi(Bal.CAVE_CUT * 100.0), 18, DIMMED), 456)
	_foot(v)

func leave() -> void:
	if stall == null: return
	stall.queue_free()
	stall = null
	msg = ""
	if m.game:
		var p: Player = m.game.player
		if p and p.tree_exiting.is_connected(leave): p.tree_exiting.disconnect(leave)
		m.game.menu_open = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _take(p: Player, k: String, n: int) -> String:
	var x := c.cost(k, n)
	if int(m.profile.credits) < x: return "Non hai abbastanza crediti."
	m.profile.credits = int(m.profile.credits) - x
	var say := ""
	if k == "schema": say = m.learn(randi())
	else: p.add_item(k, n, 0.0 if Cook.ING.has(k) else -1.0)      # comprato, non trovato
	m.save()
	return say

func _give(b: Bag, s: Dictionary, pay: int) -> void:
	b.st = b.st.filter(func(x): return not is_same(x, s))
	m.profile.credits = int(m.profile.credits) + pay
	m.save()

func _ask(p: Player, b: Bag, s: Dictionary) -> String:
	var x := c.ask_price()
	if int(m.profile.credits) < x: return "Servono %d crediti." % x
	m.profile.credits = int(m.profile.credits) - x
	p._one(b, s)
	var it := Lore.reveal(s.k, maxf(Bal.APPRAISE_WIT, m.hero.v("lore")))
	for k in it: p.add_item(k, it[k])
	m.save()
	return "È: %s." % Bal.list(it)

# ----------------------------------------------------------------- contratti

func jobs() -> void:
	var v: VBoxContainer = m._page("Contratti")
	_head(v, "Contratti", "jobs")
	var h: HBoxContainer = m._row(v, 60)
	var a: VBoxContainer = m._col(h, 640)
	var t := c.tale()
	if t.is_empty(): _para(a, "Il debito", Camp.STORY_END, 640)
	else:
		_para(a, "%d. %s" % [int(m.profile.story) + 1, t.name], t.text, 640)
		_job(a, t, func(): _do(c.deliver.bind(-1), "jobs"))
	var sp := Control.new(); sp.custom_minimum_size.y = 6; a.add_child(sp)
	m._lab(a, "I tuoi contratti   %d / %d" % [m.profile.jobs.size(), Camp.JOBS_MAX], 30, Hud.BONE, true)
	for i in m.profile.jobs.size(): _job(a, m.profile.jobs[i], func(): _do(c.deliver.bind(i), "jobs"), func(): _do(c.drop.bind(i), "jobs"))
	if m.profile.jobs.is_empty(): m._lab(a, "Nessuno. Prendine dalla bacheca: valgono finché non li finisci.", 20, DIMMED)
	var b: VBoxContainer = m._col(h, 700)
	m._lab(b, "Bacheca", 30, Hud.BONE, true)
	for j in c.board():
		var r: HBoxContainer = m._row(b, 14)
		var x: VBoxContainer = m._col(r, 530)
		x.add_theme_constant_override("separation", 0)
		m._lab(x, Camp.ask(j), 24)
		m._lab(x, "%s.  %s" % [j.who, j.text], 18, DIMMED)
		m._lab(x, Camp.pay(j), 20, Hud.YEL)
		m._btn(r, "Accetta", func(): _do(c.accept.bind(j), "jobs"), 150).disabled = m.profile.jobs.size() >= Camp.JOBS_MAX
	_wrap(m._lab(b, "Si rinnova a ogni spedizione. Uccisioni, casse e bracieri contano per tutto il gruppo, chiunque li faccia.", 18, DIMMED), 700)
	_foot(v)

func _wrap(l: Label, w: int) -> void:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size.x = w

func _para(p: Node, title: String, t: String, w: int) -> void:
	m._lab(p, title, 34, Hud.BONE, true)
	_wrap(m._lab(p, t, 22, Color(Hud.BONE, 0.8)), w)

func _job(p: Node, j: Dictionary, f: Callable, quit := Callable()) -> void:
	var r: HBoxContainer = m._row(p, 10)
	var x: VBoxContainer = m._col(r, 370)
	x.add_theme_constant_override("separation", 0)
	m._lab(x, "%s   %d/%d" % [Camp.ask(j), c.got(j), int(j.n)], 24, Hud.SLIME if c.ready(j) else Hud.BONE)
	_wrap(m._lab(x, Camp.pay(j), 20, Hud.YEL), 370)
	m._btn(r, "Consegna" if j.kind == "bring" else "Riscuoti", f, 126).disabled = not c.ready(j)
	if quit.is_valid(): m._btn(r, "Rinuncia", quit, 118)
