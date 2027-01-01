extends CanvasLayer
## Un solo scambio per pattuglia e per piano. L'host gestisce la scorta e la
## tregua. I crediti restano nel profilo locale come al banco della grotta.
const SOCIAL := ["trade", "yield", "friend"]
const REACH := 3.2
const LIMIT := 24.0
const STOCK := {
	"guerriero": ["bandage", 1], "veterano": ["bullets", 6], "sciamano": ["p_mana", 1],
	"bardo": ["p_vigor", 1], "medico": ["p_life", 1], "cuoco": ["ration", 1],
}
const STORIES := {
	"guerriero": "Lascio che si avvicinino. Qui sotto, se manchi un colpo, la roccia ti restituisce il rumore.",
	"veterano": "Sparo solo se vedo gli occhi. Una volta ho svuotato il caricatore contro due funghi.",
	"sciamano": "Se senti una voce dopo che ci siamo salutati, non risponderle. Non siamo noi.",
	"bardo": "I miei compagni mi chiedono sempre la stessa canzone. Quella di casa.",
	"medico": "Ti bruciano le dita? Scaldale piano. Ho visto troppi scalatori perdere la presa.",
	"cuoco": "Non chiedermi cosa c’è nel brodo. Finché bolle, mangia.",
}

var game: Node
var release_at := 0
var _sessions := {}       # peer -> permesso per un singolo NPC
var _next := 0
var _panel: Control
var _id := 0
var _serial := 0
var _pending := ""
var _deadline := 0.0
var _expires := 0.0
var _health := 0.0
var _data := {}

func _ready() -> void:
	layer = 11
	Net.parley_request.connect(_host)
	Net.parley_result.connect(_result)

func target(o: Vector3, d: Vector3) -> Dictionary:
	var raiders: Raiders = game.enemies.raiders
	var best := {}
	var score := 1.0
	for id in raiders.vis:
		var actor: Node3D = raiders.vis[id]
		var state: String = actor.get_meta("social", "")
		if state not in SOCIAL: continue
		var point := actor.global_position + Vector3.UP * 1.15
		var delta := point - o
		var t := delta.dot(d)
		if t < 0.0 or delta.length_squared() > 9.0: continue
		var s := (delta - d * t).length() / 0.77 + t * 0.04
		if s >= score or not raiders.sees(o, point): continue
		score = s
		best = {"type":"parley", "id":id, "score":s,
			"name":"Chiede pietà" if state == "yield" else ("Sopravvissuto" if state == "friend" else "Pattuglia neutrale"),
			"text":"[E] Parla"}
	return best

## Il peer propone solo un gesto. Rileggere il mondo prima di ogni impegno,
## anche se nel frattempo qualcuno ha sparato o ha già preso la merce.
func _host(peer: int, id: int, action: String, serial: int, ticket: int) -> void:
	if not Net.is_host(): return
	if action == "leave":
		if _valid(peer, id, ticket, Net.elapsed()): _release(peer)
		return
	var raiders: Raiders = game.enemies.raiders
	var m: Dictionary = raiders.men.get(id, {})
	var state: Array = Net.states.get(peer, [])
	var ok := not m.is_empty() and state.size() > 6 and state[0] is Vector3 and (state[6] is float or state[6] is int) and float(state[6]) > 0.0
	if ok:
		var pos: Vector3 = state[0]
		ok = pos.is_finite() and pos.distance_squared_to(m.pos) <= REACH * REACH and raiders.sees(pos + Vector3.UP * 1.25, m.pos + Vector3.UP * 1.15)
	var reply := decide(peer, m, action, ticket, Net.elapsed(), ok)
	Net.answer_parley(peer, id, serial, reply)

func _valid(peer: int, id: int, ticket: int, now: float) -> bool:
	var a: Dictionary = _sessions.get(peer, {})
	return not a.is_empty() and a.id == id and a.ticket == ticket and a.until > now and a.group.get("chat_until", 0.0) > now

func _release(peer: int) -> void:
	var a: Dictionary = _sessions.get(peer, {})
	if not a.is_empty():
		var g: Dictionary = a.group
		if g.get("speaker", 0) == peer:
			g.speaker = 0
			g.chat_until = 0.0
		_sessions.erase(peer)

func _interrupt(peer: int, a: Dictionary) -> void:
	# Il seriale zero è riservato alla revoca dell'host. Il ticket distingue
	# due conversazioni successive anche se il giocatore parla allo stesso NPC.
	_release(peer)
	Net.answer_parley(peer, a.id, 0, {"interrupted":a.ticket})

func _process(_dt: float) -> void:
	if not _sessions.is_empty():
		for peer in _sessions.keys():
			var a: Dictionary = _sessions[peer]
			if a.until <= Net.elapsed() or Net.players.get(peer, {}).get("status", "") != "cave":
				_release(peer)
			elif a.group.get("chat_until", 0.0) <= Net.elapsed() or not game.enemies.raiders.men.has(a.id) or a.group.get("social","") not in SOCIAL:
				_interrupt(peer, a)
	if _id == 0: return
	if _pending != "" and Net.elapsed() >= _deadline:
		_pending = ""
		_end("Nessuna risposta.")
		return
	if _panel == null: return
	var p: Player = game.player
	var v: Node3D = game.enemies.raiders.vis.get(_id)
	if not is_instance_valid(p) or not p.alive or p.hp < _health or not is_instance_valid(v) or v.get_meta("social", "") not in SOCIAL or Net.elapsed() >= _expires or p.global_position.distance_to(v.global_position) > REACH:
		close()

func decide(peer: int, m: Dictionary, action: String, ticket: int, now: float, reachable: bool) -> Dictionary:
	var no := {"error":"Il contatto si è interrotto."}
	if not reachable or m.is_empty() or m.hp <= 0 or not m.g.awake: return no
	var g: Dictionary = m.g
	if g.get("social", "") not in SOCIAL: return no
	for member in g.men:
		if not member.get("foe", {}).is_empty() or member.get("wind", 0.0) > 0.0:
			return {"error":"Ora stiamo combattendo!"}
	if action == "ask":
		if g.get("speaker", 0) not in [0,peer] and g.get("chat_until",0.0) > now:
			return {"error":"Sto parlando con un altro. Aspetta."}
		_release(peer)
		_next += 1
		ticket = _next
	elif not _valid(peer, m.id, ticket, now) or g.get("speaker", 0) != peer:
		return no
	elif action == "spare" and g.social == "yield":
		g.social = "friend"
		g.mood = 0
	elif action == "buy" and g.social in ["trade","friend"] and not g.get("sold", false):
		g.sold = true
	else: return no
	g.speaker = peer
	g.chat_until = now + LIMIT
	_sessions[peer] = {"id":m.id, "ticket":ticket, "until":g.chat_until, "group":g}
	var job: String = m.get("job", "guerriero")
	if not STOCK.has(job): job = "guerriero"
	var kin := Body.fix(int(m.get("race",0)))
	var reply := {"ticket":ticket,"state":g.social,"job":job,"kin":kin,"chief":m.get("leader",false),"members":g.men.size(),
		"stock":STOCK[job],"sold":g.get("sold",false),"paid":action == "buy"}
	if action == "buy": _release(peer)
	return reply

func open(id: int) -> void:
	if _id or not game.input_ok() or not game.player.alive: return
	_id = id
	_health = game.player.hp
	_request("ask")

func _request(action: String) -> void:
	if _pending != "" or not _id: return
	if action == "buy" and int(game.main.profile.credits) < _price():
		return
	_serial += 1
	_pending = action
	_deadline = Net.elapsed() + 6.0
	Net.parley(_id, action, _serial, _data.get("ticket",0))

func _price() -> int:
	return game.main.camp.cost(_data.stock[0], _data.stock[1])

func _result(id: int, serial: int, data: Dictionary) -> void:
	if serial == 0:
		if _id == id and _data.has("ticket") and data.get("interrupted", 0) == _data.ticket:
			_pending = ""
			_data = {}
			_end("La pattuglia interrompe il dialogo.")
		return
	if id != _id or serial != _serial or _pending == "": return
	var choice := _pending
	_pending = ""
	if data.has("error"):
		_end(data.error)
		return
	_data = data
	if not is_instance_valid(game.player) or not game.player.alive:
		close()
		return
	if choice == "buy" and data.paid:
		var price := _price()
		var msg: String = game.main.camp_ui._take(game.player, data.stock[0], data.stock[1])
		if msg == "": msg = "%s ×%d    −%d crediti" % [Bal.info(data.stock[0]).name, data.stock[1], price]
		_end(msg)
		return
	if choice == "ask" and (not game.input_ok() or game.player.hp < _health):
		close()
		return
	_expires = Net.elapsed() + LIMIT - 0.3
	_show()

func _input(e: InputEvent) -> void:
	if _panel and e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()

func _end(msg: String) -> void:
	close()
	if msg != "": game.hud.say(msg)

func close() -> void:
	if not _id: return
	if _panel:
		_panel.queue_free()
		_panel = null
		# Il clic sull'ultima risposta non deve partire come un colpo di pistola.
		release_at = Time.get_ticks_msec() + 100
		game.menu_open = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	# Se il pagamento è già in volo attendiamo l'esito anche a finestra chiusa.
	if _pending == "buy": return
	if _data.has("ticket") and Net.active() and Net.running:
		Net.parley(_id, "leave", _serial, _data.ticket)
	_id = 0
	_pending = ""
	_data = {}

func _show(story := false) -> void:
	if _panel: _panel.queue_free()
	var main: Node = game.main
	game.menu_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_panel = ColorRect.new()
	_panel.color = Color(0.01,0.008,0.007,0.36)
	_panel.theme = main.th
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_panel)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.add_child(center)
	var card := PanelContainer.new()
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(Hud.PANEL, 0.97)
	bg.border_width_top = 3
	bg.border_color = Hud.YEL
	bg.set_content_margin_all(26)
	card.add_theme_stylebox_override("panel",bg)
	center.add_child(card)
	var v: VBoxContainer = main._col(card, 550)
	var role: String = Hero.JOBS[_data.job].name
	var kin: String = Hero.race_at(_data.kin).name
	var rank := "CAPOPATTUGLIA    ·    " if _data.chief and _data.members > 1 else ""
	main._lab(v, rank + kin.to_upper(), 18, Hud.YEL)
	main._lab(v, role, 36, Hud.BONE, true)
	var plea: bool = _data.state == "yield"
	var text := "Abbassa l’arma. Se ti servono provviste, possiamo metterci d’accordo."
	if plea:
		text = "Basta, ti prego. Non mi resta nessuno. Lasciami vivere e ti darò una mano."
		if _data.members>1: text="Ci arrendiamo. Lasciaci andare e divideremo con te le provviste."
	elif _data.sold: text = "È finito tutto. Buona discesa."
	elif _data.state == "friend": text = "Non cerco vendetta. Ho ancora qualcosa nello zaino. Ti può servire?"
	if story:
		text = STORIES[_data.job]
		if _data.chief and _data.members > 1:
			text = "Guido io questa squadra. Siamo in %d. " % _data.members + text
	var speech: Label = main._lab(v, "«" + text + "»", 23, Hud.BONE)
	speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if plea:
		main._btn(v, "Vi risparmio. Facciamo pace." if _data.members>1 else "Ti risparmio. Facciamo pace.", _request.bind("spare"))
	else:
		main._btn(v, "Torniamo agli affari." if story else "Chi sei?", _show.bind(not story))
		if not story and not _data.sold:
			var price := _price()
			var balance := int(main.profile.credits)
			main._lab(v, "Un solo scambio con il gruppo     ·     Hai %d crediti" % balance, 18, Hud.YEL)
			var offer := "Compra %s ×%d   ·   %d crediti" % [Bal.info(_data.stock[0]).name, _data.stock[1], price]
			var buy: Button = main._btn(v, offer, _request.bind("buy"))
			buy.disabled = balance < price
	main._btn(v, "Mi allontano   [Esc]", close)
