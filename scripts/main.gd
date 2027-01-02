extends Node
## Menu, lobby, profilo e passaggio da una caverna all'altra.

var game: Game
var carry := {}
var profile := {"name": "", "credits": 0, "best": 0, "ip": "", "color": 0, "sens": 1.0, "vol": 0.8, "full": false, "quality": 1, "sandbox": 0, "bots": 0, "mob": 1, "cloud": 1, "loot": 1, "boss": 0, "up": {}, "know": [], "trophies": [0, 0, 0], "hero": {}, "graves": [],
	"stash": [], "day": 0, "salt": 0, "sold": [], "taken": [], "jobs": [], "story": 0, "tale": 0}
## Cio' che e' di un combattente e di nessun altro: cambia scegliendone un altro, si perde con lui (committente, 0.62).
const MINE := {"hero": {}, "credits": 0, "up": {}, "know": [], "trophies": [0, 0, 0], "stash": [], "day": 0, "salt": 0, "sold": [], "taken": [], "jobs": [], "story": 0, "tale": 0}
const SLOTS := 3
var hero := Hero.new()         ## chi va in spedizione. Muore davvero: vedi _bury
var camp: Camp                 ## deposito, mercante, contratti
var camp_ui: CampUi
var ui: Control
var layer := CanvasLayer.new()
var _err := ""
var _summary := []
var _joining := false
var _pause: Control
var _dev: Node

const COLORS := [Color(0.55, 0.17, 0.13), Color(0.66, 0.42, 0.17), Color(0.08, 0.36, 0.42), Color(0.14, 0.48, 0.27), Color(0.62, 0.58, 0.50), Color(0.40, 0.74, 0.52)]

func _ready() -> void:
	_inputs()
	var newcomer := not FileAccess.file_exists("user://profilo.json")
	if FileAccess.file_exists("user://profilo.json"):
		var d = JSON.parse_string(FileAccess.get_file_as_string("user://profilo.json"))
		if d is Dictionary:
			for k in d: profile[k] = d[k]
	profile.erase("kit")      # fino alla 0.36 la dotazione si sceglieva
	_open_slots()
	for f: Dictionary in profile.slots:
		for s: Array in f.get("stash", []):      # i piatti di una volta
			var now := Cook.modern(s[0], float(s[2]))
			s[0] = now[0]; s[2] = now[1]
	hero = Hero.new(profile.hero)
	camp = Camp.new(self)
	camp_ui = CampUi.new(self)
	_bury()      # chi ha chiuso il gioco da morto
	Bag.pockets = up("pockets")
	layer.layer = 10
	add_child(layer)
	add_child(ItemIcon.new())
	_theme()
	_apply_opts()
	Net.level_started.connect(_on_level)
	Net.expedition_ended.connect(_on_end)
	Net.effect.connect(func(k, _d): if k.ends_with("_die"): _deed("kill", k.trim_suffix("_die")))
	Net.brazier_lit.connect(func(_i): _deed("lit"))
	Net.cache_result.connect(func(i, _c):
		if i < Bal.HEAP: _deed("cache")
		elif i >= Bal.CLEAR and i < Bal.CLEAR + 100000: _deed("village")
		elif i >= Bal.VAULT and i < Bal.TRAP: _deed("vault"))
	Net.failed.connect(func(r): _err = r; var back := "unisci" if _joining else ""; _joining = false; _menu(back))
	Net.hinted.connect(_first)
	Net.joined.connect(func(): _joining = false; if not Net.running: _lobby())
	Net.players_changed.connect(func(): if ui and ui.name == "Lobby": _lobby())
	Net.servers_changed.connect(func(): if ui and ui.name == "Menu" and _servers: _fill_servers())
	_to_menu()
	var fresh := News.due(profile, newcomer)
	save()
	if OS.get_cmdline_user_args().has("bestiario"):_open_atlas.call_deferred()
	elif not fresh.is_empty(): _news(fresh)
	if ResourceLoader.exists("res://scripts/dev.gd"):
		_dev = load("res://scripts/dev.gd").new()
		_dev.main = self
		add_child(_dev)

# ------------------------------------------------------- l'esploratore

## Cio' che succede nella caverna fa avanzare contratti e storia.
func _deed(kind: String, what := "", n := 1) -> void:
	if game == null or game.loading() or game.player == null or not game.player.alive: return
	for t in camp.event(kind, what, n): game.hud.say(t, "scroll")

func hero_down(dep: int) -> void:
	if not hero.exists(): return
	hero.d.down = true
	hero.d.best = maxi(int(hero.d.best), dep)
	save()

func hero_up() -> void:
	if hero.exists(): hero.d.down = false
	save()

func hero_back(dep: int) -> void:
	if not hero.exists(): return
	if game and game.player: _bring_home(game.player)
	hero.d.best = maxi(int(hero.d.best), dep)
	hero.d.runs = int(hero.d.runs) + 1
	camp.event("home")
	save()

## Cio' che indossa, lo zaino e cio' che ha raccolto restano suoi (concept). I tesori vanno nel deposito.
func _bring_home(p: Player) -> void:
	hero.d.gear = p.gear.on.duplicate(true)
	hero.d.quick = p.quicks.duplicate()
	for b: Bag in [p.bag, p.sack]:
		if b:
			b.stow()
			camp.unload(b)
	for g in p.mags:
		if p.mags[g] > 0 and Bal.WEAPONS[g].ammo != "foamcan": p.bag.add(Bal.WEAPONS[g].ammo, p.mags[g])
	hero.d.bag = p.bag.data()
	if p.sack: hero.d.sack = p.sack.data()
	else: hero.d.erase("sack")

## Con cosa si parte: cio' che ha riportato, e la dotazione a completare. [borsa, cio' che non entra]
func packed() -> Array:
	var b := Bag.from(hero.d.bag) if hero.d.has("bag") else Bag.new(0)
	b.gird(hero.gear().belts())
	var left := []
	if b.st.is_empty() and b.fill(_kit_list()): return [b, left]
	for s in _kit_list():
		var n: int = s.n - b.count(s.k)
		if n > 0: n = b.add(s.k, n)
		if n > 0 and b.sort(): n = b.add(s.k, n)
		if n > 0: left.append({"k": s.k, "n": n})
	return [b, left]

## Morto e non rianimato: e' perso con tutto cio' che e' suo, deposito e Officina compresi. Il suo posto si libera.
func _bury() -> void:
	if not hero.exists() or not hero.d.down: return
	profile.graves.push_front({"name": hero.d.name, "race": hero.d.get("race", "umano"), "job": hero.d.job, "lv": hero.total(), "deep": int(hero.d.best)})
	profile.graves = profile.graves.slice(0, 5)
	_empty_slot()

## I tre posti. In `profile` ci sono sempre le cose di chi e' scelto; `slots` le tiene per tutti, aggiornate a ogni salvataggio.
func _open_slots() -> void:
	var old = profile.get("slots")
	var all := []
	for i in SLOTS: all.append(old[i] if old is Array and i < old.size() and old[i] is Dictionary else {})
	profile.slots = all
	profile.slot = clampi(int(profile.get("slot", 0)), 0, SLOTS - 1)
	_keep_slot()      # un profilo di prima della 0.62 diventa il primo combattente

func _keep_slot() -> void:
	var f := {}
	for k in MINE: f[k] = profile[k]
	profile.slots[int(profile.slot)] = f

func _wear_slot(f: Dictionary) -> void:
	for k in MINE:
		var v = f.get(k, MINE[k])
		profile[k] = v if f.has(k) or not (v is Array or v is Dictionary) else v.duplicate(true)
	if int(profile.salt) == 0: profile.salt = randi() % 1000000 + 1
	Bag.pockets = up("pockets")
	_set_hero(profile.hero)

func _empty_slot() -> void:
	_wear_slot({})

func choose(i: int) -> void:
	if i == int(profile.slot): return
	_keep_slot()
	profile.slot = i
	_wear_slot(profile.slots[i])

func _others() -> bool:
	return range(SLOTS).any(func(i): return i != int(profile.slot) and not profile.slots[i].get("hero", {}).is_empty())

func _set_hero(d: Dictionary) -> void:
	profile.hero = d
	hero = Hero.new(d)
	_embody()
	save()

## Il corpo che gli altri vedono: quello della razza dell'esploratore.
func _embody() -> void:
	Net.my_body = Hero.RACES.keys().find(hero.d.get("race", "umano"))

## Senza un combattente prima lo si sceglie o lo si crea, poi si continua.
func _with_hero(f: Callable) -> void:
	if hero.exists(): f.call()
	elif _others(): _fighters(f)
	else: _create(f)

var _new := {"race": "umano", "job": "guerriero", "msg": ""}

func _create(then: Callable) -> void:
	var v := _page("Crea")
	v.add_theme_constant_override("separation", 6)
	_lab(v, "Nuovo combattente", 54, Hud.BONE, true)
	_lab(v, "Deposito, Officina e crediti sono solo suoi. Se muore e nessuno lo rianima, perde tutto.", 20, Color(Hud.BONE, 0.6))
	var h := _row(v, 50)
	var a := _col(h, 470)
	a.add_theme_constant_override("separation", 8)
	var nm := LineEdit.new()
	nm.text = profile.name; nm.placeholder_text = "Come si chiama?"; nm.max_length = 18
	nm.text_changed.connect(func(t): profile.name = t)
	a.add_child(nm)
	var rr := _row(a, 6)
	for k in Hero.RACES:
		var b := _btn(rr, Hero.RACES[k].name, func(): _new.race = k; _create(then), 113)
		if k == _new.race: b.add_theme_stylebox_override("normal", _sb(Hud.BLOOD, Hud.BONE))
	var Z: Dictionary = Hero.RACES[_new.race]
	for x: Array in [[Z.gift, Hud.YEL], [Z.good, Hud.LEAF.lightened(0.2)], [Z.bad, Hud.RED]]:
		if x[0] != "": _lab(a, x[0], 19, x[1]).autowrap_mode = TextServer.AUTOWRAP_WORD
	var jr: Control
	for k in Hero.JOBS:
		var J: Dictionary = Hero.JOBS[k]
		if jr == null or jr.get_child_count() == 2: jr = _row(a, 6)
		var b := _btn(jr, J.name, func(): _new.job = k; _create(then), 232)
		if k == _new.job: b.add_theme_stylebox_override("normal", _sb(Hud.BLOOD, Hud.BONE))
	var J: Dictionary = Hero.JOBS[_new.job]
	var tx := _lab(a, J.text, 22, Hud.YEL)
	tx.autowrap_mode = TextServer.AUTOWRAP_WORD
	_lab(a, "Perk iniziale: %s. %s." % [Hero.PERKS[J.perk][2], Hero.PERKS[J.perk][3]], 20, Color(Hud.BONE, 0.8)).autowrap_mode = TextServer.AUTOWRAP_WORD
	_btn(a, "Parti con lui", func(): _empty_slot(); _set_hero(Hero.create(profile.name.strip_edges() if profile.name.strip_edges() != "" else "Senzanome", _new.job, _new.race)); then.call(), 470)
	_btn(a, "Indietro", func(): _fighters(then) if _others() else _out(), 470)
	var b := _col(h, 470)
	b.add_theme_constant_override("separation", 4)
	_lab(b, "Attributi", 30, Hud.BONE, true)
	_lab(b, "Si parte tutti così: crescono con le carte che ottieni giocando.", 20, Color(Hud.BONE, 0.6)).autowrap_mode = TextServer.AUTOWRAP_WORD
	for k in Hero.ATTR:
		var r := _row(b, 6)
		var n: int = Hero.BASE + int(J.at.get(k, 0))
		var nl := _lab(r, Hero.ATTR[k][0])
		nl.custom_minimum_size.x = 190
		nl.tooltip_text = Hero.ATTR[k][1]
		nl.mouse_filter = Control.MOUSE_FILTER_STOP
		var q := _lab(r, str(n), 24, Hud.YEL if n > Hero.BASE else Hud.BONE); q.custom_minimum_size.x = 40; q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lab(b, "Maestrie: " + ", ".join(J.m.keys().map(func(k): return "%s %d" % [Hero.MAST[k][0], J.m[k]])), 20, Color(Hud.BONE, 0.8)).autowrap_mode = TextServer.AUTOWRAP_WORD
	var c := _col(h, 300)
	_figure(c, Hero.RACES.keys().find(_new.race))
	if not profile.graves.is_empty():
		_lab(c, "Caduti", 26, Hud.BONE, true)
		for g in profile.graves.slice(0, 4): _lab(c, "%s, %s %s, %d m" % [g.name, str(Hero.RACES[g.get("race", "umano")].name).to_lower(), str(Hero.JOBS[g.job].name).to_lower(), int(g.deep)], 18, Hud.DIM)

func _out() -> void:
	if Net.active(): _new_ready()      # al campo gli altri vedono subito chi viene
	else: _to_menu()

## I tre combattenti, uno per colonna. then = cosa fare dopo averne scelto uno.
func _fighters(then := Callable()) -> void:
	_sec = ""
	var go := func(): then.call() if then.is_valid() else _out()
	var v := _page("Combattenti")
	var top := _row(v)
	_lab(top, "Combattenti", 54, Hud.BONE, true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn(top, "Indietro", _out, 160)
	_lab(v, "Ognuno ha il suo deposito, la sua Officina e i suoi crediti. Chi muore li perde.", 20, Color(Hud.BONE, 0.6))
	var h := _row(v, 60)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in SLOTS:
		var f: Dictionary = profile.slots[i] if i != int(profile.slot) else profile
		var who := Hero.new(f.get("hero", {}))
		var on: bool = i == int(profile.slot) and who.exists()
		var c := _col(h, 400)
		c.name = "Posto%d" % i
		c.add_theme_constant_override("separation", 6)
		if not who.exists():
			_gap(c, 380)
			_lab(c, "Posto libero", 30, Color(Hud.BONE, 0.4), true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_gap(c, 52)
			_btn(c, "Crea", func(): choose(i); _create(go), 400)
			continue
		_figure(c, Hero.RACES.keys().find(who.d.get("race", "umano")), Vector2(400, 380))
		for x: Array in [[who.d.name, 30, Hud.YEL if on else Hud.BONE], ["%s di livello %d" % [(who.race().name + " " + str(Hero.JOBS[who.d.job].name)).to_lower(), who.total()], 22, Hud.BONE], ["%d crediti    Record %d m" % [int(f.get("credits", 0)), int(who.d.best)], 20, Color(Hud.BONE, 0.5)]]:
			_lab(c, x[0], x[1], x[2]).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var pick := _btn(c, "Scelto" if on and not then.is_valid() else "Scegli", func(): choose(i); go.call(), 400)
		if on: pick.add_theme_stylebox_override("normal", _sb(Hud.BLOOD, Hud.BONE))
		if on: _btn(c, "Scheda" + ("" if who.d.pend.is_empty() else "  (perk!)"), _sheet, 400)
		var gone := _btn(c, "Congeda", func(): pass, 400)
		gone.pressed.connect(func():
			if gone.text == "Congeda": gone.text = "Perde tutto. Sicuro?"; return
			if i == int(profile.slot): _empty_slot()
			else: profile.slots[i] = {}; save()
			_fighters(then))
	var r := _row(v, 8)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	if Net.active(): return      # il colore gli altri lo hanno gia' visto
	_lab(r, "Colore dei vestiti", 20, Color(Hud.BONE, 0.6))
	for i in COLORS.size():
		var b := Button.new()
		b.custom_minimum_size = Vector2(52, 40)
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, _sb(COLORS[i], Hud.BONE if int(profile.color) == i else Color.TRANSPARENT))
		b.pressed.connect(func(): profile.color = i; save(); _fighters(then))
		r.add_child(b)

func _sheet() -> void:
	var s := SheetUi.new()
	s.main = self
	ui.add_child(s)
	s.toggle()

# ------------------------------------------------------- crediti, migliorie, schemi

## Livello di una miglioria.
func up(k: String) -> int:
	return clampi(int(profile.up.get(k, 0)), 0, Bal.UPGRADES[k].lv.size())

func can_buy(k: String) -> bool:
	var lv: Array = Bal.UPGRADES[k].lv
	if up(k) >= lv.size(): return false
	var c: Array = lv[up(k)]
	return int(profile.credits) >= c[0] and (c[1] < 0 or int(profile.trophies[c[1]]) > 0)

func buy(k: String) -> void:
	if not can_buy(k): return
	var c: Array = Bal.UPGRADES[k].lv[up(k)]
	profile.credits = int(profile.credits) - c[0]
	if c[1] >= 0: profile.trophies[c[1]] = int(profile.trophies[c[1]]) - 1
	profile.up[k] = up(k) + 1
	Bag.pockets = up("pockets")
	save()

func knows(what: String) -> bool:
	return not what in Bal.SCHEMAS or what in profile.know

## Impara uno schema fra quelli che mancano: roll e' uguale per tutti, cio' che si impara dipende da cosa si sa gia'.
func learn(roll: int) -> String:
	var left := Bal.SCHEMAS.filter(func(k): return not k in profile.know)
	if left.is_empty():
		profile.credits += Bal.SCHEMA_PAID
		save()
		return "Schema già noto: +%d crediti" % Bal.SCHEMA_PAID
	var k: String = left[posmod(roll, left.size())]
	profile.know.append(k)
	save()
	return "Schema: %s" % Bal.info(k).name

func save() -> void:
	if profile.has("slots"): _keep_slot()
	var f := FileAccess.open("user://profilo.json", FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(profile))

func _inputs() -> void:
	var k := {"fwd": KEY_W, "back": KEY_S, "left": KEY_A, "right": KEY_D, "jump": KEY_SPACE, "sprint": KEY_SHIFT, "crouch": KEY_C, "prone": KEY_CTRL, "interact": KEY_E,
		"untie": KEY_Z, "piton": KEY_Q, "recover": KEY_X, "light": KEY_F, "slime": KEY_G, "teleport": KEY_T, "bag": KEY_TAB, "sheet": KEY_K, "sack": KEY_H, "rune": KEY_B, "tag": KEY_Y, "map": KEY_M, "melee": KEY_V, "reload": KEY_R,
		"slot1": KEY_1, "slot2": KEY_2, "slot3": KEY_3, "slot4": KEY_4, "slot5": KEY_5, "slot6": KEY_6, "slot7": KEY_7, "slot8": KEY_8, "slot9": KEY_9, "slot10": KEY_0}
	for a in k:
		InputMap.add_action(a)
		var e := InputEventKey.new()
		e.physical_keycode = k[a]
		InputMap.action_add_event(a, e)
	var m := {"use": MOUSE_BUTTON_LEFT, "grab": MOUSE_BUTTON_RIGHT, "next": MOUSE_BUTTON_WHEEL_DOWN, "prev": MOUSE_BUTTON_WHEEL_UP}
	for a in m:
		InputMap.add_action(a)
		var e := InputEventMouseButton.new()
		e.button_index = m[a]
		InputMap.action_add_event(a, e)

func _apply_opts() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(profile.vol, 0.001)))
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if profile.full else DisplayServer.WINDOW_MODE_WINDOWED)
	var q := int(profile.quality)
	RenderingServer.global_shader_parameter_set("rock_detail", 0.0 if q == 0 else 1.0)
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if q == 0 else Viewport.SCREEN_SPACE_AA_FXAA
	get_viewport().positional_shadow_atlas_size = [1024, 2048, 4096][q]
	_scale_max = [0.7, 1.0, 1.0][q]
	get_viewport().scaling_3d_scale = _scale_max
	Engine.max_fps = 144
	if game: game.sens = profile.sens

# ------------------------------------------------------------------ interfaccia

var th := Theme.new()

func _sb(c: Color, border := Color.TRANSPARENT, pad := 14.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.border_color = border
	s.set_border_width_all(2 if border.a > 0 else 0)
	s.content_margin_left = pad; s.content_margin_right = pad
	s.content_margin_top = pad * 0.5; s.content_margin_bottom = pad * 0.5
	return s

func _theme() -> void:
	th.default_font = load("res://assets/fonts/body.woff2")
	th.default_font_size = 24
	var bone := Hud.BONE
	th.set_color("font_color", "Label", bone)
	for t in ["Button", "LineEdit"]:
		th.set_color("font_color", t, bone)
		th.set_stylebox("normal", t, _sb(Hud.ROW))
		th.set_stylebox("focus", t, _sb(Color.TRANSPARENT, Color(bone, 0.6)))
	th.set_color("font_hover_color", "Button", Color.WHITE)
	th.set_color("font_disabled_color", "Button", Color(bone, 0.3))
	th.set_stylebox("hover", "Button", _sb(Hud.BLOOD))
	th.set_stylebox("pressed", "Button", _sb(Hud.BLOOD.darkened(0.3)))
	th.set_stylebox("disabled", "Button", _sb(Hud.PANEL))
	th.set_color("font_placeholder_color", "LineEdit", Color(bone, 0.35))

func _page(n: String) -> VBoxContainer:
	if ui:
		ui.name = "old"
		ui.queue_free()
	ui = Control.new()
	ui.name = n
	ui.theme = th
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(ui)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/menu.gdshader")
	sm.set_shader_parameter("tex_h", load("res://assets/tex/rock.png"))
	bg.material = sm
	ui.add_child(bg)
	var mg := MarginContainer.new()
	mg.set_anchors_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right"]: mg.add_theme_constant_override("margin_" + s, 90)
	for s in ["top", "bottom"]: mg.add_theme_constant_override("margin_" + s, 50)
	ui.add_child(mg)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	mg.add_child(v)
	return v

func _lab(p: Node, t: String, sz := 24, c := Hud.BONE, title := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	if title: l.add_theme_font_override("font", load("res://assets/fonts/title.woff2"))
	p.add_child(l)
	return l

func _btn(p: Node, t: String, f: Callable, w := 0) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size = Vector2(w, 48)
	b.pressed.connect(f)
	p.add_child(b)
	return b

func _row(p: Node, sep := 12) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	p.add_child(h)
	return h

func _col(p: Node, w: int) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = w
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	return v

## Riquadro sopra il menu con cio' che e' cambiato: verde aggiunto o migliorato, rosso tolto o piu' duro.
func _news(list: Array) -> void:
	var veil := ColorRect.new()
	veil.name = "Novita"
	veil.color = Color(0, 0, 0, 0.75)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(veil)
	var mid := CenterContainer.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.add_child(mid)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _sb(Hud.PANEL, Color(Hud.BONE, 0.25), 24.0))
	mid.add_child(box)
	var v := _col(box, 900)
	_lab(v, "Novità", 54, Hud.BONE, true)
	for e in list:
		_lab(v, "Versione " + e.v, 28, Hud.YEL)
		for n in e.notes:
			var r := _row(v, 14)
			var c := Hud.MINT if n[0] == "+" else Hud.RED
			_lab(r, "+" if n[0] == "+" else "−", 24, c).custom_minimum_size.x = 18
			var l := _lab(r, n[1], 24, c)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn(v, "Chiudi", veil.queue_free).grab_focus()

var _servers: VBoxContainer

func _open_atlas() -> void:
	if _joining or game or not ui.visible or not Enemies.Fauna.ready():return
	var demo:=preload("res://scripts/atlante.tscn").instantiate()
	demo.set_meta("menu",true)
	ui.hide()
	demo.tree_exited.connect(func():
		if is_instance_valid(ui) and game==null:ui.show())
	add_child(demo)

## Prototipo di Codex: discesa continua con un rifugio ogni chilometro. Da soli, senza nemici ne' profilo.
func _practice_abyss() -> void:
	if _joining or game or not ui.visible: return
	var demo := preload("res://scripts/abisso/prova.tscn").instantiate()
	demo.set_meta("menu", true)
	demo.set_meta("tema", ui.theme)
	ui.hide()
	demo.tree_exited.connect(func():
		if is_instance_valid(ui) and game == null: ui.show())
	add_child(demo)

func _practice_rope() -> void:
	if _joining or game or not ui.visible: return
	var demo := preload("res://scripts/pendolo.tscn").instantiate()
	demo.set_meta("menu",true)
	ui.hide()
	demo.tree_exited.connect(func():
		if is_instance_valid(ui) and game==null: ui.show())
	add_child(demo)

var _sec := ""      ## sezione aperta del menu: "" = voci principali, poi eroe, unisci, extra, opzioni

func _to_menu() -> void:
	_menu("")

## Una schermata sola: a sinistra cambiano le voci, a destra resta il tuo esploratore.
func _menu(sec: String) -> void:
	_sec = sec
	_servers = null
	_drop_game()
	_bury()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Net.listen_servers(true)
	_embody()
	var v := _page("Menu")
	_idols()
	_lab(v, "The Real Pain", 130, Hud.BONE, true)
	var h := _row(v, 130)
	var a := _col(h, 480)
	a.add_theme_constant_override("separation", 6)
	match sec:
		"unisci": _menu_join(a)
		"extra": _menu_extra(a)
		"opzioni":
			_head(a, "Opzioni")
			_options(a)
		_: _menu_home(a)
	if sec != "":
		_gap(a, 14)
		_voice(a, "Indietro", _to_menu)
	if _err != "":
		var l := _lab(a, _err, 22, Hud.RED)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
	var f := _col(h, 300)
	_figure(f, Net.my_body, Vector2(300, 540))
	var who := _lab(f, "%s, %s di livello %d" % [hero.d.name, (hero.race().name + " " + str(Hero.JOBS[hero.d.job].name)).to_lower(), hero.total()] if hero.exists() else "Nessun combattente al campo", 22, Hud.YEL if hero.exists() else Color(Hud.BONE, 0.5))
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var got := _lab(f, "%d crediti    Record %d m" % [profile.credits, profile.best], 20, Color(Hud.BONE, 0.5))
	got.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

## Voce del menu: solo testo, il fondo compare passandoci sopra.
func _voice(p: Node, t: String, f: Callable, sz := 32) -> Button:
	var b := _btn(p, t, f)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", sz)
	for st in ["normal", "disabled"]:
		var flat := _sb(Color.TRANSPARENT)
		flat.content_margin_left = 0.0      # in riga col titolo; passandoci sopra il testo rientra
		b.add_theme_stylebox_override(st, flat)
	return b

func _head(p: Node, t: String) -> void:
	_lab(p, t, 44, Hud.BONE, true)
	_gap(p, 6)

func _gap(p: Node, y: int) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = y
	p.add_child(c)

func _menu_home(a: Node) -> void:
	_voice(a, "Ospita una partita", func(): _with_hero(_do_host))
	_voice(a, "Connessione in corso…" if _joining else "Unisciti a una partita", _menu.bind("unisci"))
	if hero.exists() or _others(): _voice(a, "Combattenti" + ("" if not hero.exists() or hero.d.pend.is_empty() else "  (perk!)"), _fighters)
	else: _voice(a, "Crea un combattente", func(): _create(_to_menu))
	_voice(a, "Bestiario e prove", _menu.bind("extra"))
	_voice(a, "Opzioni", _menu.bind("opzioni"))
	_voice(a, "Esci", func(): save(); get_tree().quit())
	_gap(a, 20)
	_voice(a, "Novità della %s" % ProjectSettings.get_setting("application/config/version", ""), func(): _news(News.since("")), 20)

func _menu_join(a: Node) -> void:
	_head(a, "Unisciti")
	_lab(a, "Partite trovate in rete", 20, Color(Hud.BONE, 0.6))
	_servers = _col(a, 460)
	_fill_servers()
	_gap(a, 12)
	_lab(a, "Oppure con l'IP Radmin dell'host", 20, Color(Hud.BONE, 0.6))
	var ip := LineEdit.new()
	ip.placeholder_text = "es. 26.12.34.56"
	ip.text = profile.ip
	ip.text_changed.connect(func(t): profile.ip = t)
	ip.text_submitted.connect(func(t): _with_hero(func(): _do_join(t)))
	a.add_child(ip)
	_btn(a, "Connessione in corso…" if _joining else "Unisciti", func(): var t := ip.text; _with_hero(func(): _do_join(t))).disabled = _joining

func _menu_extra(a: Node) -> void:
	_head(a, "Bestiario e prove")
	for x: Array in [["Bestiario", _open_atlas, "I mostri da vicino."], ["Corda", _practice_rope, "Dondolo, picchetti e salita, senza rischi."], ["Abisso", _practice_abyss, "La discesa senza fine, da soli e senza mostri."]]:
		_voice(a, x[0], x[1]).disabled = _joining or x[0] == "Bestiario" and not Enemies.Fauna.ready()
		_lab(a, x[2], 20, Color(Hud.BONE, 0.5))

## Le statue della grotta, in penombra dietro il menu.
func _idols() -> void:
	var c := SubViewportContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.stretch = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(c)
	ui.move_child(c, 1)
	var sv := SubViewport.new()
	sv.own_world_3d = true
	sv.transparent_bg = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	c.add_child(sv)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.30, 0.28, 0.24)
	stone.roughness = 0.9
	Patina.surface(stone,Patina.STONE,3.8)
	for x: Array in [["angelo", 7.4, Vector3(5.6, -3.1, -9.6), -0.35], ["incappucciato", 4.6, Vector3(1.4, -3.1, -11.5), 0.1], ["monaci", 3.6, Vector3(7.6, -3.1, -7.6), -0.7], ["teschio", 3.0, Vector3(-6.6, -3.1, -8.6), 0.6]]:
		var i := MeshInstance3D.new()
		i.mesh = Statues.mesh_of(x[0], "clean")
		i.material_override = stone
		i.transform = Transform3D(Basis(Vector3.UP, x[3]).scaled(Vector3.ONE * x[1]), x[2])
		sv.add_child(i)
	var cam := Camera3D.new()
	cam.fov = 45
	sv.add_child(cam)
	# lumini dal basso, tinta ambra; un filo di luce fredda dall'alto stacca le sagome
	for l: Array in [[Vector3(3.6, -2.4, -6.6), Color(0.95, 0.66, 0.42), 1.5, 8.0], [Vector3(-5.4, -2.6, -6.8), Color(0.95, 0.66, 0.42), 0.8, 5.0], [Vector3(2.0, 5.5, -13.0), Color(0.19, 0.69, 0.38), 1.6, 12.0]]:
		var o := OmniLight3D.new()
		o.position = l[0]
		o.light_color = l[1]
		o.light_energy = l[2]
		o.omni_range = l[3]
		sv.add_child(o)
	var tw := c.create_tween().set_loops()
	tw.tween_property(cam, "position", Vector3(0.25, 0.05, 0), 7.0).set_trans(Tween.TRANS_SINE)
	tw.tween_property(cam, "position", Vector3(-0.25, -0.05, 0), 7.0).set_trans(Tween.TRANS_SINE)

## Il tuo esploratore, come lo vedranno gli altri.
func _figure(p: Node, look: int, room := Vector2(230, 430)) -> void:
	var c := SubViewportContainer.new()
	c.custom_minimum_size = room
	c.stretch = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(c)
	var sv := SubViewport.new()
	sv.own_world_3d = true
	sv.transparent_bg = true
	sv.msaa_3d = Viewport.MSAA_4X
	c.add_child(sv)
	var b := Body.make(look, COLORS[clampi(int(profile.color), 0, COLORS.size() - 1)])
	b.rotation.y = 0.35
	sv.add_child(b)
	var cam := Camera3D.new()
	cam.fov = 30
	cam.position = Vector3(0, 1.0, -4.3)
	cam.rotation.y = PI
	sv.add_child(cam)
	for d in [[Vector3(-0.5, 2.6, 0), 1.3, Color(1, 0.9, 0.78)], [Vector3(-0.3, -2.2, 0), 0.5, Color(0.5, 0.65, 1.0)]]:
		var l := DirectionalLight3D.new()
		l.rotation = d[0]
		l.light_energy = d[1]
		l.light_color = d[2]
		sv.add_child(l)
	b.breathe = true

func _options(p: Node) -> void:
	for d in [["Volume", "vol", 0.0, 1.0], ["Sensibilità mouse", "sens", 0.2, 3.0]]:
		var r := _row(p)
		_lab(r, d[0], 22).custom_minimum_size.x = 180
		var s := HSlider.new()
		s.custom_minimum_size = Vector2(220, 30)
		s.min_value = d[2]; s.max_value = d[3]; s.step = 0.05; s.value = profile[d[1]]
		s.value_changed.connect(func(x): profile[d[1]] = x; _apply_opts())
		r.add_child(s)
	_btn(p, "Grafica: " + ["bassa", "media", "alta"][int(profile.quality)], _swap_low)
	_btn(p, "Schermo intero: " + ("sì" if profile.full else "no"), _swap_full)

func _swap_full() -> void:
	profile.full = not profile.full
	_refresh_opts()

func _swap_low() -> void:
	profile.quality = (int(profile.quality) + 1) % 3
	if game:
		game.apply_quality(int(profile.quality))
	_refresh_opts()

func _refresh_opts() -> void:
	_apply_opts()
	save()
	if _pause:
		_toggle_pause()
		_toggle_pause()
	else:
		_menu("opzioni")

func _fill_servers() -> void:
	for c in _servers.get_children(): c.queue_free()
	var n := 0
	for ip in Net.servers:
		var s: Dictionary = Net.servers[ip]
		if Time.get_ticks_msec() - s.t < 6000:
			n += 1
			_btn(_servers, "%s   (%d)   %s" % [s.name, s.n, ip], func(): _with_hero(func(): _do_join(ip)))
	if n == 0:
		_lab(_servers, "Nessuna, per ora. L'IP funziona sempre.", 20, Color(Hud.BONE, 0.4))

func _ident() -> void:
	Net.my_name = profile.name.strip_edges() if profile.name.strip_edges() != "" else "Senzanome"
	if hero.exists(): Net.my_name = hero.d.name
	_embody()
	Net.my_color = COLORS[clampi(int(profile.color), 0, COLORS.size() - 1)]
	save()

func _do_host() -> void:
	_ident()
	_err = Net.host()
	if _err != "": _to_menu()
	else: _lobby()

func _do_join(ip: String) -> void:
	profile.ip = ip
	_ident()
	_err = Net.join(ip)
	_joining = _err == ""
	_menu("unisci")

## Sempre la stessa: borraccia, la dotazione di base, quella della professione e cio' che da' l'Officina.
func _kit_list() -> Array:
	var sum := {"flask": 1}
	var more := [{}, Hero.JOBS[hero.d.job].kit if hero.exists() else {}, Bal.STOCKS[up("stock")], Bal.SUPPLIES[up("points")]]      # se non entra tutto, stoffa e legno prima: con quelli si fa lo zaino
	for k in Bal.ITEMS:
		if int(Bal.ITEMS[k].kit) > 0: more[0][k] = int(Bal.ITEMS[k].kit)
	for x: Dictionary in more:
		for k in x: sum[k] = sum.get(k, 0) + x[k]
	return sum.keys().map(func(k): return {"k": k, "n": sum[k]})

## Il mio zaino di partenza, come lo vedono gli altri al campo.
func _show_pack() -> void:
	Net.show_pack({"job": (hero.race().name + " " + str(Hero.JOBS[hero.d.job].name).to_lower()) if hero.exists() else "Nessun combattente", "lv": hero.total() if hero.exists() else 0,
		"belts": hero.gear().belts(), "bag": packed()[0].data()})

func kit_fits() -> bool:
	return packed()[1].is_empty()

func _lobby() -> void:
	_bury()
	_show_pack()
	_scout_first()
	Net.listen_servers(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var v := _page("Lobby")
	var top := _row(v)
	_lab(top, "Campo base", 50, Hud.BONE, true).custom_minimum_size.x = 330
	camp_ui.nav(top)
	var cr := _lab(top, "%d crediti" % int(profile.credits), 28, Hud.YEL)
	cr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cr.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if not _summary.is_empty():
		var t := []
		for s in _summary:
			t.append("%s %s" % [s[0], ("è tornato con tesori per %d crediti da %d m" % [s[2], int(s[3])]) if s[1] == "out" else "è morto a %d m" % int(s[3])])
		_lab(v, ".   ".join(t) + ".", 22, Hud.YEL)
	var h := _row(v, 90)
	var a := _col(h, 480)
	var pr := _row(a)
	_lab(pr, "Party", 30, Hud.BONE, true)
	var team := GridContainer.new()      # due colonne: in otto non si esce dallo schermo
	team.columns = 2
	team.add_theme_constant_override("h_separation", 24)
	a.add_child(team)
	for id in Net.players:
		var r := _row(team)
		var c := ColorRect.new(); c.custom_minimum_size = Vector2(8, 30); c.color = Net.players[id].color; r.add_child(c)
		_lab(r, Net.players[id].name + ("   (host)" if id == 1 else ""))
	var sp := Control.new(); sp.custom_minimum_size.y = 14; a.add_child(sp)
	if Net.is_host():
		var ad: Array = Net.my_addresses()
		if not ad[0].is_empty():
			_lab(a, "Dai questo IP Radmin agli amici", 20, Color(Hud.BONE, 0.6))
			_btn(a, "%s   (copia)" % ad[0][0], func(): DisplayServer.clipboard_set(ad[0][0]))
		else:
			_lab(a, "Radmin VPN non rilevato", 24, Hud.RED)
			var l := _lab(a, "Accendilo ed entra nella stessa rete degli amici. In LAN puoi usare: " + ", ".join(ad[1]), 20, Color(Hud.BONE, 0.6))
			l.autowrap_mode = TextServer.AUTOWRAP_WORD
		_btn(a, "Inizia la spedizione", func(): _go(0.0))
		var bn := clampi(int(profile.bots), 0, mini(Mates.MAX, Net.MAX_PLAYERS - Net.players.size()))
		_btn(a, "Regole: %s, %s" % [Bal.MOB_NAMES[clampi(int(profile.mob), 0, Bal.MOBS.size() - 1)], "senza bot" if bn == 0 else "%d bot" % bn], _rules_page)
	else:
		_lab(a, "L'host decide quando partire.", 22, Color(Hud.BONE, 0.6))
	_btn(a, "Lascia il campo", func(): _summary = []; _err = ""; Net.leave(); _to_menu())
	var b := _col(h, 640)
	_lab(b, "Combattente", 30, Hud.BONE, true)
	b.add_theme_constant_override("separation", 1)
	if hero.exists():
		var hr := _row(b, 14)
		_lab(hr, "%s, %s di livello %d" % [hero.d.name, (hero.race().name + " " + str(Hero.JOBS[hero.d.job].name)).to_lower(), hero.total()], 24, Hud.YEL).custom_minimum_size.x = 330
		_btn(hr, "Scheda" + ("" if hero.d.pend.is_empty() else "  (perk!)"), _sheet, 150)
		_btn(hr, "Cambia", _fighters, 120)
		_lab(b, "Porta con sé: %s. Lo zaino si fa con 3 stoffa e 1 legno." % Bal.list(Hero.JOBS[hero.d.job].kit) if not hero.d.has("bag") else "Ha ancora tutto ciò che ha riportato. La dotazione completa ciò che manca.", 20, Color(Hud.BONE, 0.6))
	else:
		_btn(b, "Scegli un combattente" if _others() else "Crea un combattente", func(): _with_hero(_new_ready))
		_lab(b, "Parti a mani nude con le sole tasche. Lo zaino si fa con 3 stoffa e 1 legno.", 20, Color(Hud.BONE, 0.6))
	var left: Array = packed()[1]
	if not left.is_empty(): _lab(b, "Non entra tutto: %s resta a terra al bivacco." % Bal.list(left.reduce(func(d, s): d[s.k] = d.get(s.k, 0) + s.n; return d, {})), 20, Hud.RED)
	_lab(b, "Zaini di partenza", 30, Hud.BONE, true)
	var many := Net.players.size()
	var room := Vector2(640, 300) if many == 1 else (Vector2(305, 250) if many <= 4 else Vector2(305, 96))      # in otto non si esce dallo schermo
	var bags := GridContainer.new()
	bags.columns = 1 if many == 1 else 2
	bags.add_theme_constant_override("h_separation", 26)
	b.add_child(bags)
	for id in Net.players:
		var P: Dictionary = Net.players[id]
		var x := _col(bags, room.x)
		x.add_theme_constant_override("separation", 2)
		var K: Dictionary = P.get("pack", {})
		_lab(x, "%s   %s%s" % [P.name, K.get("job", "…"), " %d" % K.lv if K.get("lv", 0) > 0 else ""], 19, P.color.lightened(0.35)).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if K.is_empty(): continue
		var B := Bag.from(K.bag)
		B.gird(int(K.belts))
		var pv := PackView.new(B, room)
		pv.mine = id == Net.me()
		x.add_child(pv)
	if not camp.tale().is_empty(): _lab(b, "Compito: %s" % Camp.ask(camp.tale()), 20, Hud.SLIME if camp.ready(camp.tale()) else Color(Hud.BONE, 0.6))

func _new_ready() -> void:
	_ident()
	Net.rename(Net.my_name, Net.my_body)
	_lobby()

## Migliorie permanenti e schemi imparati. Ognuno ha i suoi.
func _workshop() -> void:
	var v := _page("Officina")
	camp_ui._head(v, "Officina", "work")
	var h := _row(v, 90)
	var a := _col(h, 760)
	_lab(a, "Migliorie", 30, Hud.BONE, true)
	for k in Bal.UPGRADES:
		var u: Dictionary = Bal.UPGRADES[k]
		var n := up(k)
		var r := _row(a)
		var t := _col(r, 430)
		t.add_theme_constant_override("separation", 0)
		_lab(t, "%s   %d / %d" % [u.name, n, u.lv.size()])
		_lab(t, u.text, 20, Color(Hud.BONE, 0.6))
		if n >= u.lv.size():
			_lab(r, "Al massimo", 22, Hud.YEL)
			continue
		var c: Array = u.lv[n]
		_btn(r, "%d crediti" % c[0] + ("" if c[1] < 0 else " e 1 trofeo"), func(): buy(k); _workshop(), 300).disabled = not can_buy(k)
		if c[1] >= 0: _lab(t, "Serve il trofeo: " + Bal.BOSS_NAMES[c[1]], 20, Hud.YEL)
	_lab(a, "I crediti arrivano dai contratti e dai tesori che vendi al mercante.", 20, Color(Hud.BONE, 0.6))
	var b := _col(h, 480)
	_lab(b, "Trofei", 30, Hud.BONE, true)
	for i in 3: _lab(b, "%s: %d" % [Bal.BOSS_NAMES[i], int(profile.trophies[i])], 22, Hud.BONE if int(profile.trophies[i]) > 0 else Hud.DIM)
	_lab(b, "Schemi   %d / %d" % [profile.know.filter(func(k): return k in Bal.SCHEMAS).size(), Bal.SCHEMAS.size()], 30, Hud.BONE, true)
	var two := GridContainer.new()
	two.columns = 2
	two.add_theme_constant_override("h_separation", 24)
	b.add_child(two)
	for k in Bal.SCHEMAS: _lab(two, Bal.info(k).name if knows(k) else "Da trovare", 22, Hud.BONE if knows(k) else Hud.DIM)

func _go(sz: float) -> void:
	if not hero.exists():
		_with_hero(_new_ready)
		return
	_summary = []
	_rules()
	Net.start_expedition(_seed1 if sz == 0.0 else 0, sz)

## Le regole dell'host, dal profilo alla partita.
func _rules() -> void:
	Net.bots = int(profile.bots)
	Net.mob = Bal.MOBS[clampi(int(profile.mob), 0, Bal.MOBS.size() - 1)]
	Net.cloud = clampi(int(profile.cloud), 0, Bal.CLOUDS.size() - 1)
	Net.loot = clampi(int(profile.loot), 0, Bal.LOOTS.size() - 1)
	Net.boss = int(profile.boss) > 0
	Net.borghi = Vector4i(int(profile.get("v_hall", Bal.BORGHI.x)), int(profile.get("v_gal", Bal.BORGHI.y)), int(profile.get("v_min", Bal.BORGHI.z)), int(profile.get("v_max", Bal.BORGHI.w)))
	Net.limite_borghi = int(profile.get("v_limit", Bal.BORGHI_MAX))
	Net.depth_scale = _depth_scale()
	Net.cave_form = _cave_form()

func _rule(k: String, n: int) -> void:
	profile[k] = n
	save()
	_rules_page()

## Le scelte dell'host, fuori dalla schermata del campo. Una riga per regola.
func _rules_page() -> void:
	var v := _page("Regole")
	_lab(v, "Regole della spedizione", 50, Hud.BONE, true)
	_lab(v, "Le sceglie l'host, valgono dalla prossima partenza.", 22, Color(Hud.BONE, 0.6))
	_gap(v, 12)
	var a := _col(v, 900)
	a.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var line := func(name: String, text: String, f: Callable, note: String) -> void:
		var r := _row(a, 18)
		_lab(r, name, 24).custom_minimum_size.x = 190
		_btn(r, text, f, 230)
		_lab(r, note, 20, Color(Hud.BONE, 0.5))
	var mb := clampi(int(profile.mob), 0, Bal.MOBS.size() - 1)
	line.call("Difficoltà", Bal.MOB_NAMES[mb], func(): _rule("mob", (mb + 1) % Bal.MOBS.size()), "Mostri al %d%%. Più siete e più siete esperti, più ce ne sono." % roundi(Net.count_foes(Bal.MOBS[mb]) * 100.0))
	var room := mini(Mates.MAX, Net.MAX_PLAYERS - Net.players.size())
	var bt := clampi(int(profile.bots), 0, room)
	var br := _row(a, 18)
	_lab(br, "Compagni bot", 24).custom_minimum_size.x = 190
	_btn(br, "−", func(): _rule("bots", bt - 1), 56).disabled = bt == 0
	var bl := _lab(br, str(bt)); bl.custom_minimum_size.x = 82; bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_btn(br, "+", func(): _rule("bots", bt + 1), 56).disabled = bt >= room
	var cl := clampi(int(profile.cloud), 0, Bal.CLOUDS.size() - 1)
	line.call("Nube", Bal.CLOUD_NAMES[cl], func(): _rule("cloud", (cl + 1) % Bal.CLOUDS.size()), "Quanto tempo lascia prima di scendere.")
	var lt := clampi(int(profile.loot), 0, Bal.LOOTS.size() - 1)
	line.call("Materiali", "%d%%" % roundi(Bal.LOOTS[lt] * 100.0), func(): _rule("loot", (lt + 1) % Bal.LOOTS.size()), "Quanti oggetti, rompendoli, danno qualcosa.")
	line.call("Boss", "certo" if int(profile.boss) > 0 else "a sorte", func(): _rule("boss", 1 - int(profile.boss)), "Certo: ce n'è sempre uno, in fondo.")
	var cap := int(profile.get("v_limit", Bal.BORGHI_MAX))
	line.call("Villaggi", "nessuno" if cap == 0 else ("massimo %d" % cap if cap > 0 else "automatici"), _borghi_ui, "Quanti e dove.")
	line.call("Caverna", "rifugi ogni %d m" % roundi(Bal.KM * minf(Bal.SPAN * _depth_scale(), Bal.CAVE_MAX)), _cave_ui, "Forma, imbocchi e vicoli ciechi.")
	_gap(v, 12)
	_btn(v, "Torna al campo", _lobby, 230).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

# --------------------------------------------------------------------- partita

func _drop_game() -> void:
	_generation += 1
	Net.generating = false
	camp_ui.leave()
	if _pause:
		_pause.queue_free(); _pause = null
	if game:
		game.queue_free()
		game = null
	Sfx.stop_loops()
	hero.at_camp()

func _on_level() -> void:
	_joining = false
	if Net.level == 1 or Net.body_of(Net.me()) == 0: _bury()      # chi non e' stato rianimato e non giace nel passaggio
	if Net.level == 1 and not hero.exists() and (_dev == null or _dev.a.is_empty()):      # l'host e' partito prima che ne creassi uno
		_set_hero(Hero.create(Net.my_name, Hero.JOBS.keys()[randi() % Hero.JOBS.size()]))
	if hero.exists() and (Net.level == 1 or (game and game.player and game.player.alive)): camp.event("level", "", Net.level)
	if Net.level == 1: carry = {}
	elif game and game.player and (game.player.alive or Net.body_of(Net.me()) != 0):      # anche chi giace nel passaggio: lo si puo' rialzare di sotto
		var p := game.player
		carry = {"bag": p.bag, "sack": p.sack, "gear": p.gear, "quicks": p.quicks, "hp": p.hp, "fed": p.fed, "meal": p.meal, "meal_d": p.meal_d, "meal_fx": p.meal_fx, "brews": p.brews, "hunger": p.hunger, "thirst": p.thirst, "temp": p.temp, "fatigue": p.fatigue, "fuel": p.torch_fuel, "sling": p.sling, "mana": p.mana, "hand": p.hand, "torch": p.torch_on, "mags": p.mags}
		for k: String in STAY: carry[k] = p.get(k)
		var G := game.gen.gate_of(false, Net.via)      # Net.via e' gia' quello da cui si scende
		if not G.is_empty() and Passaggio.inside(G, p.global_position, -0.3): carry.room = {"pos": (G.xf as Transform3D).affine_inverse() * p.global_position, "yaw": p.yaw - G.yaw, "pitch": p.pitch}
	_drop_game()
	if ui:
		ui.queue_free(); ui = null
	Net.listen_servers(false)
	var prepared: CaveGen = _ahead.get("map") if _ahead.get("key", []) == _key(Net.level) else null
	if prepared != null or _digging.is_empty(): _ahead = {}
	if prepared == null and Net.size >= .45 and (_dev == null or not _dev.a.has("script") or _dev.a.has("async")):
		prepared = await _prepare_map()
		if not prepared: return
		if ui:
			ui.queue_free(); ui = null
	game = Game.new()
	game.gen = prepared
	game.main = self
	game.sens = profile.sens
	add_child(game)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_seed1 = 0
	_look_ahead()

func load_player(p: Player) -> void:
	hero.drug({})
	if carry.is_empty():
		p.gear = hero.gear()
		Sling.supply(p.gear)
		p.geared()
		var pk := packed()
		p.bag = pk[0]
		if hero.d.has("sack"): p.sack = Bag.from(hero.d.sack)
		if hero.d.has("quick"): p.quicks = hero.d.quick.map(func(k): return "" if Cook.OLD.has(k) else k)
		p.fill_flask()
		p.fill_quick()
		for s in pk[1]: p.toss.call_deferred(s.k, s.n, s.get("d", -1.0))      # al bivacco, quando il livello c'e'
		var arms := Bal.QUICK.filter(func(k): return (Bal.MELEE.has(k) or Bal.WEAPONS.has(k)) and p.count(k) > 0)
		p.hand = Bal.HAND_ITEMS.find(arms[0] if not arms.is_empty() else "fist")
		p.hp = p.max_hp()
		p.stamina = p.max_stamina()
		p.mana = p.top_mana()
	else:
		p.mana = minf(p.top_mana(), carry.get("mana", 0.0) + p.top_mana() * 0.5)
		p.bag = carry.bag; p.sack = carry.sack; p.gear = carry.gear; p.quicks = carry.quicks; p.geared(); p.meal_d = carry.meal_d; p.digest(carry.meal_fx, carry.meal, carry.fed); p.hp = carry.hp; p.torch_fuel = carry.fuel
		p.brews = carry.get("brews", {}); p._mix()
		p.hunger = carry.hunger; p.thirst = minf(100.0, carry.thirst + 30.0); p.temp = carry.temp * 0.5; p.fill_flask()      # al bivacco c'e' da bere
		p.fatigue = maxf(0.0, carry.fatigue - 25.0)   # riposo al bivacco gratuito
		for k: String in STAY: p.set(k, carry[k])
		p.sling = carry.sling; p.hand = carry.hand; p.torch_on = carry.torch; p.mags = carry.mags

func bank(v: int, d: int) -> void:
	profile.credits += v
	profile.best = maxi(profile.best, d)
	save()

func _on_end(sum: Array) -> void:
	_summary = sum
	carry = {}
	camp.next_day()
	await get_tree().create_timer(5.0).timeout
	if Net.active() and not Net.running:
		_drop_game()
		_lobby()

func _toggle_pause() -> void:
	if _pause:
		_pause.queue_free(); _pause = null
		game.menu_open = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		save()
		return
	game.menu_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_pause = ColorRect.new()
	_pause.color = Color(0.01, 0.01, 0.012, 0.86)
	_pause.theme = th
	_pause.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_pause)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.add_child(cc)
	var v := _col(cc, 440)
	_lab(v, "Pausa", 64, Hud.BONE, true)
	_lab(v, "Il mondo non si ferma. Tab apre inventario e comandi.", 21, Color(Hud.BONE, 0.6))
	_btn(v, "Riprendi", _toggle_pause)
	_options(v)
	_btn(v, "Abbandona la partita", func(): _err = ""; Net.leave(); _to_menu())

func _input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE and game:
		if game.hud.cook.visible: game.hud.cook.close()
		elif game.hud.ui.visible: game.hud.ui.close()
		elif game.hud.sheet.visible: game.hud.sheet.close()
		elif game.hud.map.visible: game.hud.map.close()
		elif camp_ui.stall: camp_ui.leave()
		else: _toggle_pause()
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE and ui and ui.visible:      # indietro di una schermata
		if ui.has_node("Novita"): ui.get_node("Novita").queue_free()
		elif ui.get_children().any(func(c): return c is SheetUi and c.visible): pass      # si chiude da sola
		elif ui.name == "Regole": _lobby()
		elif ui.name in ["Combattenti", "Crea"]: _out()
		elif ui.name == "Menu" and _sec != "": _to_menu()
	elif e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_F3:
		perf_on = not perf_on
	elif e is InputEventMouseButton and e.pressed and game and not _pause and not game.menu_open and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ------------------------------------------------------- risoluzione dinamica

var _scale_max := 1.0
var _fps_t := 0.0
var _gpu := 0.0
var _slow := 0
var perf_on := false

## Se la scheda video non sta nei 60 fps si abbassa la risoluzione 3D, mai l'interfaccia.
func _process(dt: float) -> void:
	if game == null or game.loading() or _dev and _dev.a.size() > 0:
		return
	var vp := get_viewport()
	var rid := vp.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	_gpu = lerpf(_gpu, RenderingServer.viewport_get_measured_render_time_gpu(rid), 0.1)
	_fps_t += dt
	if _fps_t < 0.7:
		return
	_fps_t = 0.0
	var sc := vp.scaling_3d_scale
	if _gpu > 15.0 and sc > 0.5:
		vp.scaling_3d_scale = maxf(0.5, sc - 0.08)
		_slow = 0
	elif _gpu < 9.0 and sc < _scale_max:
		_slow += 1
		if _slow > 3: vp.scaling_3d_scale = minf(_scale_max, sc + 0.05)

func perf_text() -> String:
	var vp := get_viewport()
	var here := ""
	if game and game.player and is_instance_valid(game.player):      # per ritrovare un punto da una schermata
		var q: Vector3 = game.player.global_position
		here = "   caverna %d-%d (%.2f)   punto %d %d %d" % [Net.seed_v, Net.level, Net.size, roundi(q.x), roundi(q.y), roundi(q.z)]
	return here.strip_edges() + "   " + "%d fps   GPU %.1f ms   CPU %.1f ms   risoluzione %d%%   disegni %d   %s" % [Engine.get_frames_per_second(), _gpu, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, int(vp.scaling_3d_scale * 100), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_video_adapter_name()]

## Se si chiude mentre un filo scava non lo si puo' aspettare: ci metterebbe anche mezzo minuto.
func _exit_tree() -> void:
	if _job and _job.is_alive(): OS.kill(OS.get_process_id())
	elif _job and _job.is_started(): _job.wait_to_finish()
	if _dig and _dig.is_alive(): OS.kill(OS.get_process_id())
	elif _dig and _dig.is_started(): _dig.wait_to_finish()

func _notification(w: int) -> void:
	if w == NOTIFICATION_WM_CLOSE_REQUEST: save()

func _depth_scale() -> int:
	return clampi(int(profile.get("cave_scale",1)),1,5)

func _cave_form() -> Vector3i:
	return Vector3i(clampi(int(profile.get("cave_var",Bal.CAVE_FORM.x)),1,5),
		int(bool(profile.get("cave_mouth",true))),int(bool(profile.get("cave_blind",true))))

func _cave_ui() -> void:
	var v := _page("Caverna")
	_lab(v, "Forma della caverna", 48, Hud.BONE, true)
	_lab(v, "Valori dell'host per la prossima spedizione", 22, Hud.YEL)
	var form := _cave_form()
	var row := _row(v,60)
	var controls := _col(row,700)
	var info := _col(row,600)
	var fields := []
	for item in [["Metri fra i rifugi",_depth_scale()],["Variabilità locale",form.x]]:
		var line := _row(controls,16)
		_lab(line,item[0],23).custom_minimum_size = Vector2(220,48)
		var bar := HSlider.new()
		bar.min_value = 1
		bar.max_value = 5
		bar.step = 1
		bar.tick_count = 5
		bar.custom_minimum_size = Vector2(335,48)
		line.add_child(bar)
		bar.value = item[1]
		fields.append(bar)
		var label := _lab(line,"×%d" % int(bar.value),26,Hud.YEL)
		bar.value_changed.connect(func(x): label.text = "×%d" % int(x))
	var doors := CheckBox.new()
	doors.text = "Ingressi alti, obliqui e pozzi centrali"
	doors.button_pressed = form.y > 0
	controls.add_child(doors)
	var ends := CheckBox.new()
	ends.text = "Varia i vicoli ciechi"
	ends.button_pressed = form.z > 0
	controls.add_child(ends)
	_lab(info,"Rifugi",28,Hud.BONE,true)
	var desc := _lab(info,"",23,Hud.YEL)
	var update := func(_x=0.):
		var one := minf(Bal.size_of_level(1) * fields[0].value, Bal.CAVE_MAX)
		desc.text = "Un giro di rifugi ogni %d m" % roundi(Bal.KM*one)
	fields[0].value_changed.connect(update)
	update.call()
	var hint := _lab(info,"Più profondità aggiunge fasce e sale. Le mappe più estese richiedono più tempo e memoria durante la generazione.",21,Hud.BONE)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	_lab(v,"La variabilità cambia lunghezza e larghezza delle gallerie, dimensione e quota delle sale.",22)
	_lab(v,"I passaggi verticali sono facoltativi. Una galleria può finire in acqua, in un riparo, con una scorta o nel nulla.",22)
	_lab(v,"Disattivando le varianti dei vicoli tornano le diramazioni classiche con bottino.",20,Color(Hud.BONE,.7))
	var presets := _row(v)
	for p in [["Classica",1,1,false,false],["Mista",1,3,true,true],["Abissi",5,5,true,true]]:
		_btn(presets,p[0],func():
			fields[0].value = p[1]
			fields[1].value = p[2]
			doors.button_pressed = p[3]
			ends.button_pressed = p[4],196)
	var footer := _row(v)
	_btn(footer,"Salva",func():
		profile.cave_scale = int(fields[0].value)
		profile.cave_var = int(fields[1].value)
		profile.cave_mouth = doors.button_pressed
		profile.cave_blind = ends.button_pressed
		save()
		_rules_page(),196)
	_btn(footer,"Annulla",_rules_page,190)

## Cio' che nel passaggio deve restare com'era, oltre allo zaino.
const STAY := ["stamina", "venom", "bleed", "wet", "crouched"]

# ------------------------------------------------ la caverna sotto, scavata mentre si gioca
var _ahead := {}      ## {key, map}
var _dig: Thread

func _key(l: int) -> Array:
	return [Net.seed_v if l == Net.level else Bal.below(Net.seed_v), l, Net.size_at(l), Net.borghi, Net.limite_borghi, Net.cave_form]

func _look_ahead() -> void:
	var id := _generation
	var l := Net.level + 1
	var under := Net.deep + game.gen.depth
	Net.deep_at = func(_k: int) -> float: return under
	Net.carry_over = Callable()
	if _dev and _dev.a.has("script") and not _dev.a.has("async"):      # le prove fanno a meno del filo
		Net.tell_map(l)
		return
	await get_tree().create_timer(4.0).timeout
	while _dig: await get_tree().process_frame      # ne sta ancora finendo una di prima
	if id != _generation or not Net.running: return
	var map := await _dig_map(_key(l))
	if id != _generation or not Net.running or map == null: return
	# se nel rifugio c'e' qualcuno la profondita' non salta: le due stanze possono stare a quote diverse di qualche metro
	Net.deep_at = func(k: int) -> float:
		var A := game.gen.gate_of(false, k) if game else {}
		var B := map.gate_of(true, k)
		return under if A.is_empty() or B.is_empty() else Net.deep - A.o.y + B.o.y
	Net.carry_over = func(k: int) -> Dictionary: return game.carry_over(map, k) if game else {}
	Net.tell_map(l)

## Scava una caverna in un filo lento e la mette da parte in _ahead. Un filo per volta.
func _dig_map(k: Array) -> CaveGen:
	var box := {}
	_digging = k
	CaveGen.gentle = game != null
	_dig = Thread.new()
	_dig.start(func():
		var g := CaveGen.new(k[0], k[1], k[2], k[3], k[4], k[5])
		Bottega.scout(g)
		box.map = g, Thread.PRIORITY_LOW)
	while _dig.is_alive(): await get_tree().process_frame
	_dig.wait_to_finish()
	_dig = null
	_digging = []
	if not box.has("map"): return null
	box.map._main_id = OS.get_thread_caller_id()
	_ahead = {"key": k, "map": box.map}
	return box.map

var _digging := []      ## la chiave di quella che si sta scavando
var _seed1 := 0         ## il seme della prossima spedizione, gia' deciso al campo

## La prima caverna si scava mentre si e' al campo base: quando si parte e' pronta, o quasi. Gli ospiti fanno lo stesso.
func _scout_first() -> void:
	if not Net.active() or not multiplayer.is_server() or Net.running or (_dev and _dev.a.has("script") and not _dev.a.has("campo")): return
	if _seed1 == 0: _seed1 = randi() % 1000000 + 1
	_rules()
	var k := [_seed1, 1, minf(Bal.size_of_level(1) * Net.depth_scale, Bal.CAVE_MAX), Net.borghi, Net.limite_borghi, Net.cave_form]
	Net.tell_first(k)
	_first(k)

func _first(k: Array) -> void:
	_wanted = k
	while _dig: await get_tree().process_frame
	if Net.running or _wanted != k or _ahead.get("key", []) == k: return
	_dig_map(k)
var _wanted := []

# Solo dati nel worker. La scena e l'indice della schiuma restano sul thread principale.
var _generation := 0
var _job: Thread
func _prepare_map() -> CaveGen:
	var id := _generation
	var dest := {}
	var key := Net.seed_v
	var lv := Net.level
	var sz := Net.size
	var villages := Net.borghi
	var cap := Net.limite_borghi
	var form := Net.cave_form
	var mine := _key(lv)
	var screen := _page("Discesa")
	_lab(screen,"Preparazione della discesa",46,Hud.BONE,true)
	_lab(screen,"Seme %d   /   Circa %d m fino ai rifugi" % [key,roundi(Bal.KM*sz)],25,Hud.YEL)
	var clock := _lab(screen,"Scavo delle gallerie",22)
	var start := Time.get_ticks_msec()
	Net.generating = true
	while _digging == mine:      # la stava gia' scavando dal campo: si aspetta quella
		await get_tree().process_frame
		if id != _generation: return null
		if is_instance_valid(clock): clock.text = "Scavo delle gallerie   ·   %d s" % int((Time.get_ticks_msec()-start)/1000.)
	if _ahead.get("key", []) == mine:
		Net.generating = false
		var ready: CaveGen = _ahead.map
		_ahead = {}
		return ready if Net.running else null
	CaveGen.gentle = false
	# un filo tutto suo: dentro, la generazione usa gia' WorkerThreadPool e da li' si aspetterebbe da sola
	_job = Thread.new()
	var job := _job
	job.start(func():
		var g := CaveGen.new(key,lv,sz,villages,cap,form)
		Bottega.scout(g)
		dest.map = g)
	while job.is_alive():
		await get_tree().process_frame
		if id == _generation and is_instance_valid(clock):
			clock.text = "Scavo delle gallerie   ·   %d s" % int((Time.get_ticks_msec()-start)/1000.)
	job.wait_to_finish()
	if id != _generation: return null
	Net.generating = false
	if not Net.running or not dest.has("map"): return null
	dest.map._main_id = OS.get_thread_caller_id()
	return dest.map


func _borghi_ui() -> void:
	var v := _page("Borghi")
	_lab(v, "Villaggi nella roccia", 54, Hud.BONE, true)
	_lab(v, "Impostazioni dell’host   /   Si applicano dalla prossima spedizione.", 23, Hud.YEL)
	var row := _row(v, 18)
	var a := _col(row, 770)
	var b := _col(row, 500)
	var fields := {}
	var stato := _lab(b, "", 32, Hud.BONE, true)
	var nota := _lab(b, "", 22, Hud.BONE)
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD
	var update := func():
		var n := int(fields.v_limit.value)
		var off: bool = n == 0 or (fields.v_hall.value == 0 and fields.v_gal.value == 0)
		stato.text = "Disattivati" if off else ("Senza limite" if n < 0 else "Fino a %d per caverna" % n)
		nota.text = "Restano le case originali del gioco." if off else "Con il 100% si prova ogni sito idoneo. Laghi, dislivelli, ostacoli e incroci possono ridurre il totale.\n\nLa capienza indica i posti letto. Nelle gallerie puoi incontrare anche gruppi di una o due case."
	for entry in [["v_limit", "Limite per caverna", -1, 100, Bal.BORGHI_MAX], ["v_hall", "Hall", 0, 100, Bal.BORGHI.x], ["v_gal", "Tunnel", 0, 100, Bal.BORGHI.y], ["v_min", "Posti minimi", 20, 100, 20], ["v_max", "Posti massimi", 20, 100, 100]]:
		var k: String = entry[0]
		var line := _row(a, 16)
		_lab(line, entry[1], 24).custom_minimum_size = Vector2(192, 48)
		var slider := HSlider.new()
		slider.min_value = entry[2]
		slider.max_value = entry[3]
		slider.step = 1
		slider.custom_minimum_size = Vector2(392, 48)
		fields[k] = slider
		line.add_child(slider)
		var label := _lab(line, "", 24, Hud.YEL)
		var fmt := func(x: float):
			label.text = ("Auto" if x < 0 else str(int(x))) + ("%" if k in ["v_hall","v_gal"] else "")
		slider.value = int(profile.get(k, entry[4]))
		fmt.call(slider.value)
		slider.value_changed.connect(func(x):
			fmt.call(x)
			if k == "v_min" and x > fields.v_max.value: fields.v_max.value = x
			if k == "v_max" and x < fields.v_min.value: fields.v_min.value = x
			update.call())
	update.call()
	_lab(v, "Sposta il limite tutto a sinistra per la modalità Auto. A zero non si genera nessun nuovo insediamento.", 21, Hud.BONE)
	var presets := _row(v)
	for p in [["Spenti",0,0,0], ["Rari",2,20,5], ["Misti",-1,45,15], ["Solo hall",-1,100,0], ["Saturi",-1,100,100]]:
		_btn(presets, p[0], func():
			fields.v_limit.value = p[1]
			fields.v_hall.value = p[2]
			fields.v_gal.value = p[3], 196)
	var foot := _row(v)
	_btn(foot, "Salva", func():
		for k in fields: profile[k] = int(fields[k].value)
		if int(profile.v_hall) + int(profile.v_gal) == 0: profile.v_limit = 0
		save()
		_rules_page(), 196)
	_btn(foot, "Annulla", _rules_page, 200)
