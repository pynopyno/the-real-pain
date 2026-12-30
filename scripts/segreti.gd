class_name Segreti
extends Node3D
## Cio' che rende un villaggio un posto da frugare: porte chiuse, trappole, rifugio quando e' ripulito (0.36).
## Dove stanno lo decide Borghi col seme; qui si disegnano, si aprono e scattano. Lo stato e' in Net.opened (Bal.VAULT, TRAP, CLEAR + indice).

var game: Game
var gen: CaveGen
var _doors := []               ## StaticBody3D, o null se aperta
var _traps := []
var _fires := {}
var _armed := {}               ## trappole gia' calpestate da me: indice -> secondi all'uscita delle punte
var _with_key := -1            ## porta per cui sto spendendo la chiave

func _ready() -> void:
	gen = game.gen
	for v in gen.vaults:
		var b := StaticBody3D.new()
		b.collision_layer = 4
		b.collision_mask = 0
		b.position = v.pos
		b.rotation.y = v.yaw
		add_child(b)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(Homes.DOOR.x + 0.1, Homes.DOOR.y + 0.1, 0.16)
		cs.shape = sh
		cs.position.y = Homes.DOOR.y * 0.5
		b.add_child(cs)
		var slab := ViewModel.mat(Color(0.20, 0.17, 0.14), 0.95)
		Patina.surface(slab,Patina.OAK)
		var iron := ViewModel.mat(Color(0.26, 0.15, 0.08), 0.6, Color.BLACK, 0.5)
		ViewModel.part(b, ViewModel.box(Vector3(Homes.DOOR.x, Homes.DOOR.y, 0.12)), slab, Vector3(0, Homes.DOOR.y * 0.5, 0))
		for s: float in [-1.0, 1.0]:      # uguale dai due lati
			for y: float in [0.45, 1.75]: ViewModel.part(b, ViewModel.box(Vector3(Homes.DOOR.x, 0.12, 0.03)), iron, Vector3(0, y, 0.07 * s))
			ViewModel.part(b, ViewModel.box(Vector3(0.30, 0.38, 0.05)), iron, Vector3(0, 1.12, 0.08 * s))
			ViewModel.part(b, ViewModel.box(Vector3(0.05, 0.13, 0.02)), ViewModel.mat(Color.BLACK, 1.0), Vector3(0, 1.10, 0.11 * s))
		_doors.append(b)
		game._far.append([b, 60.0])
	for t in gen.traps:
		var n := Node3D.new()
		n.position = t.pos
		n.rotation.y = t.yaw
		add_child(n)
		ViewModel.part(n, ViewModel.box(Vector3(0.92, 0.05, 0.92)), ViewModel.mat(Color(0.23, 0.20, 0.17), 0.9), Vector3(0, 0.012, 0))
		var hole := ViewModel.mat(Color(0.01, 0.01, 0.01), 1.0)
		var tip := ViewModel.mat(Color(0.33, 0.24, 0.17), 0.45, Color.BLACK, 0.7)
		var sp := Node3D.new()
		sp.name = "sp"
		sp.position.y = -0.75
		n.add_child(sp)
		for x in 3:
			for z in 3:
				var q := Vector3((x - 1) * 0.29, 0, (z - 1) * 0.29)
				ViewModel.part(n, ViewModel.box(Vector3(0.09, 0.004, 0.09)), hole, q + Vector3.UP * 0.04)
				ViewModel.part(sp, ViewModel.cyl(0.0, 0.035, 0.62), tip, q + Vector3.UP * 0.31)
		sp.visible = false
		_traps.append(n)
		game._far.append([n, 40.0])
	for i in Net.opened.keys():
		if mine(i): _show(i, false)

static func mine(i: int) -> bool:
	return i >= Bal.VAULT and i < Bal.CLEAR + 100000

func shut(i: int) -> bool: return not Net.opened.has(Bal.VAULT + i)

## Quello che si puo' guardare. Restituisce [punteggio, bersaglio], come fa Game con il resto.
func aim(o: Vector3, test: Callable, bs: float, best: Dictionary) -> Array:
	for i in gen.vaults.size():
		if not shut(i) or gen.vaults[i].pos.distance_squared_to(o) > 25.0: continue
		var s: float = test.call(gen.vaults[i].pos + Vector3.UP * 1.12, 0.8, 2.6, 0.0)
		if s < bs:
			bs = s
			var key := game.player.have("key") > 0
			best = {"type": "vault", "id": i, "name": "Porta sigillata", "text": "[E] Apri con la chiave" if key else "[E] Tieni premuto: scassina (fa rumore)", "key": key}
	for i in gen.traps.size():
		if Net.opened.has(Bal.TRAP + i) or gen.traps[i].pos.distance_squared_to(o) > 16.0: continue
		var s: float = test.call(gen.traps[i].pos, 0.6, 2.8, 0.05)
		if s < bs:
			bs = s
			best = {"type": "trap", "id": i, "name": "Lastra mobile", "text": "[E] Tieni premuto: disinnesca"}
	return [bs, best]

func use_key(i: int) -> void:
	if game.player.have("key") <= 0 or not shut(i): return
	_with_key = i
	Net.open_cache(Bal.VAULT + i)

## Risposta dell'host: uguale per tutti, il conto lo paga solo chi l'ha fatto.
func open(i: int, by: int) -> void:
	_show(i, true)
	var p := game.player
	var me: bool = by == Net.me() and p != null and p.alive
	if i >= Bal.CLEAR:
		game.hud.say("Villaggio ripulito: ora è un rifugio", "fire")
	elif i >= Bal.TRAP:
		if not me: return
		if _armed.has(i - Bal.TRAP): return
		var it := {"metal": 1}
		if randf() < 0.35: it["parts"] = 1
		game.hud.got(it)
		for k in it: p.add_item(k, it[k])
		p.learn("crafting", 10.0)
	elif me:
		if _with_key == i - Bal.VAULT: p.drop_one("key")
		else: p.learn("crafting", 15.0)
		_with_key = -1

func _show(i: int, live: bool) -> void:
	if i >= Bal.CLEAR:
		_refuge(i - Bal.CLEAR, live)
	elif i >= Bal.TRAP:
		if i - Bal.TRAP >= _traps.size(): return
		var n: Node3D = _traps[i - Bal.TRAP]
		if not live: n.position.y -= 0.03
		else: n.create_tween().tween_property(n, "position:y", n.position.y - 0.03, 0.2)
	elif i - Bal.VAULT < _doors.size():
		var d: StaticBody3D = _doors[i - Bal.VAULT]
		if d == null: return
		_doors[i - Bal.VAULT] = null
		d.collision_layer = 0
		if not live:
			d.position.y -= Homes.DOOR.y + 0.1
			return
		Sfx.at("rocks", d.position + Vector3.UP, 0.0, 0.7)
		d.create_tween().tween_property(d, "position:y", d.position.y - Homes.DOOR.y - 0.1, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

## Le punte escono: lo vedono e lo sentono tutti.
func spring(i: int) -> void:
	if i < 0 or i >= _traps.size(): return
	var sp: Node3D = _traps[i].get_node("sp")
	sp.visible = true
	Sfx.at("clank", gen.traps[i].pos, 0.0, 0.8)
	var tw := sp.create_tween()
	tw.tween_property(sp, "position:y", 0.0, 0.07)
	tw.tween_interval(1.6)
	tw.tween_property(sp, "position:y", -0.75, 0.9)
	tw.tween_callback(func(): sp.visible = false)

## Un focolare in piazza: ci si siede, ci si scalda, ci si cucina.
func _refuge(i: int, live: bool) -> void:
	if i >= gen.borghi.size() or _fires.has(i): return
	var q: Vector3 = gen.borghi[i].get("fuoco", Vector3.INF)
	if q == Vector3.INF: return
	var n := Node3D.new()
	n.position = q
	add_child(n)
	for j in 7: ViewModel.part(n, ViewModel.box(Vector3(0.22, 0.16, 0.16)), ViewModel.mat(Color(0.19, 0.17, 0.15), 0.95), Vector3(cos(j * TAU / 7), 0.12, sin(j * TAU / 7)) * Vector3(0.48, 0.5, 0.48), Vector3(0, j * 1.3, 0))
	for j in 4: ViewModel.part(n, ViewModel.cyl(0.04, 0.05, 0.6), ViewModel.mat(Color(0.10, 0.06, 0.04)), Vector3(0, 0.10, 0), Vector3(PI / 2 - 0.25, j * 1.571, 0))
	ViewModel.flame(n, Vector3(0, 0.40, 0), Vector2(0.65, 0.85))
	game._omni(n, Vector3(0, 0.8, 0), Color(1, 0.55, 0.22), 2.0, 12.0).add_to_group("glow")
	_fires[i] = n
	game.fires[Bal.CLEAR + i] = q
	game.lamps[Bal.CLEAR + i] = q
	game._far.append([n, 90.0])
	if live: Sfx.at("splat", q, -2.0, 0.5)

## Si guarda solo sotto i miei piedi: chi calpesta la lastra sente lo scatto e ha un attimo per togliersi.
func _physics_process(dt: float) -> void:
	var p := game.player
	if p == null or not p.alive or p.frozen: return
	for i in _armed.keys():
		if _armed[i] <= 0.0: continue
		_armed[i] -= dt
		if _armed[i] > 0.0: continue
		Net.send_effect("trap", [i])
		Net.open_cache(Bal.TRAP + i)
		if _over(p, i, 0.68, 1.0) and p.struck(Bal.TRAP_DMG, gen.traps[i].pos - Vector3.UP, 0.0, false, "trafitto da una trappola"): p.wound(Bal.TRAP_BLEED)
	if not p.is_on_floor(): return
	for i in gen.traps.size():
		if not _armed.has(i) and not Net.opened.has(Bal.TRAP + i) and _over(p, i, 0.44, 0.4):
			_armed[i] = Bal.TRAP_WAIT
			Sfx.at("clip", gen.traps[i].pos, 2.0, 0.6)

func _over(p: Player, i: int, r: float, h: float) -> bool:
	var q: Vector3 = (p.global_position - gen.traps[i].pos).rotated(Vector3.UP, -gen.traps[i].yaw)
	return absf(q.x) < r and absf(q.z) < r and q.y > -0.4 and q.y < h
