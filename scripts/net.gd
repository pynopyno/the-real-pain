extends Node
## Rete e stato condiviso. L'host e' l'autorita' su mondo, tempo e spedizione;
## ogni giocatore e' l'autorita' sul movimento del proprio esploratore.

signal players_changed
signal joined
signal failed(reason: String)
signal level_started
signal sealed(on: bool)          ## le porte del passaggio: chiuse dietro a tutti, o riaperte
signal obj_added(id: int)
signal obj_removed(id: int, why: String)
signal cache_result(idx: int, content: Dictionary)
signal brazier_lit(i: int)
signal pstate(id: int, s: Array)
signal effect(kind: String, data: Array)
signal got_bag(a: Array)
signal message(text: String)
signal expedition_ended(summary: Array)
signal servers_changed
signal granted(it: String, n: int, d: float)
signal revived(pos: Vector3, bags: Dictionary, by: String)
signal foes(a: PackedFloat32Array)
signal foe_struck(kind: String, id: int, dmg: float, from: Vector3)
signal foe_parried(kind: String, id: int, from: Vector3)
signal foe_hit(kind: String, dmg: float, from: Vector3)
signal parley_request(peer: int, id: int, action: String, serial: int, ticket: int)
signal parley_result(id: int, serial: int, result: Dictionary)

const PORT := 7777
const BEACON := 7778
const VERSION := 52
const MAX_PLAYERS := 8

var my_name := "Esploratore"
var my_color := Color(0.75, 0.12, 0.08)
var my_body := 0          ## indice in Body.NAMES, cioe' la razza
var players := {}        ## id -> {name, color, status, ready, loot, depth}
var states := {}         ## id -> ultimo pacchetto di stato
var running := false
var level := 0
var size := 1.0          ## lunghezza del livello in corso, vedi Bal.SIZES
var borghi := Bal.BORGHI          ## villaggi nella roccia, li sceglie l'host
var limite_borghi := Bal.BORGHI_MAX
var cave_form := Bal.CAVE_FORM
var depth_scale := 1
var generating := false
var sandbox := false     ## vero: la lunghezza e' quella scelta e non cresce
var bots := 0            ## compagni bot, conta solo per l'host
var hope: Callable       ## solo host: vero se un bot sta andando a rialzare qualcuno (vedi Mates)
var mob := 1.0           ## difficolta' scelta dall'host (Bal.MOBS)
var swarm := 1.0         ## quanti mostri ci sono davvero: difficolta', giocatori e livelli. Lo calcola l'host
var cloud := 1           ## ritmo della nube (Bal.CLOUDS), lo decide l'host
var boss := false        ## boss garantito, oltre i tre quarti della discesa: lo decide l'host
var loot := 1            ## quota di oggetti che contengono qualcosa (Bal.LOOTS), la decide l'host
var seed_v := 0
var deep := 0.0          ## metri gia' scesi prima di questa caverna: la profondita' mostrata e' continua
var via := 0             ## da quale rifugio si e' scesi: la stessa entrata per tutti
var deep_at: Callable    ## solo host: quanto varra' deep nella caverna sotto, scendendo dal rifugio dato
var carry_over: Callable ## solo host: cio' che e' a terra in quel rifugio, gia' con le posizioni della caverna sotto
signal hinted(key: Array)      ## l'host dice quale caverna verra' per prima: la si scava intanto che si e' al campo
var _sealing := false
var objs := {}           ## id -> {kind, data}
var opened := {}
var lit := {}
var _elapsed := 0.0
var _next := 1
var _sync := 0.0
var _beacon_t := 0.0
var _udp: PacketPeerUDP
var _listen: PacketPeerUDP
var servers := {}        ## ip -> {name, n, t}

func _ready() -> void:
	multiplayer.peer_disconnected.connect(_on_left)
	multiplayer.peer_connected.connect(_patient)
	multiplayer.connected_to_server.connect(func(): _hello.rpc_id(1, my_name, my_color, my_body, VERSION))
	multiplayer.connection_failed.connect(func(): leave(); failed.emit("Nessuna risposta. Controlla IP, Radmin acceso e firewall dell'host."))
	multiplayer.server_disconnected.connect(func(): leave(); failed.emit("L'host ha chiuso la partita."))

func me() -> int:
	return multiplayer.get_unique_id()

func active() -> bool:
	return multiplayer.multiplayer_peer is ENetMultiplayerPeer

func is_host() -> bool:
	return active() and multiplayer.is_server()

func elapsed() -> float:
	return _elapsed

func my_status() -> String:
	return players.get(me(), {}).get("status", "lobby")

# ------------------------------------------------------------- connessione

## Un livello lungo tiene fermo il gioco per qualche secondo mentre nasce: non va scambiato per una caduta di linea.
func _patient(id: int) -> void:
	if not active(): return
	var e := (multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(id)
	if e: e.set_timeout(64, 90000, 150000)      # generare le mappe piu' grandi ferma il gioco anche 40 secondi, di piu' sui PC lenti

func host(port := PORT) -> String:
	var p := ENetMultiplayerPeer.new()
	if p.create_server(port, MAX_PLAYERS - 1) != OK:
		return "Porta %d gia' in uso: hai un'altra partita aperta?" % port
	multiplayer.multiplayer_peer = p
	players = {1: _new_player(my_name, my_color, my_body)}
	_udp = PacketPeerUDP.new()
	_udp.set_broadcast_enabled(true)
	players_changed.emit()
	return ""

func join(addr: String) -> String:
	addr = addr.strip_edges()
	var port := PORT
	if ":" in addr:
		port = int(addr.get_slice(":", 1))
		addr = addr.get_slice(":", 0)
	var p := ENetMultiplayerPeer.new()
	if addr == "" or p.create_client(addr, port) != OK:
		return "Indirizzo non valido."
	multiplayer.multiplayer_peer = p
	return ""

func leave() -> void:
	if active():
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_udp = null
	players.clear(); states.clear(); objs.clear(); opened.clear(); lit.clear()
	running = false
	generating = false
	players_changed.emit()

func _new_player(n: String, c: Color, b: int) -> Dictionary:
	return {"name": n, "color": c, "body": Body.fix(b), "status": "lobby", "ready": false, "loot": 0, "depth": 0.0}

## Zaino di partenza da far vedere al campo: {job, lv, belts, bag}.
func show_pack(k: Dictionary) -> void:
	if active() and players.has(me()) and players[me()].get("pack", {}) != k: _pack_req.rpc_id(1, k)

@rpc("any_peer", "call_local", "reliable")
func _pack_req(k: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or not players.has(id): return
	players[id].pack = k
	_push()

## Nuovo esploratore creato mentre si e' gia' al campo.
func rename(n: String, b: int) -> void:
	if active(): _rename_req.rpc_id(1, n, b)

## Razza di un giocatore; chi non c'e' (bot, nemici) e' umano.
func race(id: int) -> Dictionary:
	return Hero.race_at(players[id].body if players.has(id) else 0)

@rpc("any_peer", "call_local", "reliable")
func _rename_req(n: String, b: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or not players.has(id): return
	players[id].name = n.left(18)
	players[id].body = Body.fix(b)
	_push()

@rpc("any_peer", "reliable")
func _hello(n: String, c: Color, b: int, v: int) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if v != VERSION:
		_refuse.rpc_id(id, "Versione del gioco diversa da quella dell'host.")
		return
	players[id] = _new_player(n.left(18), c, b)
	if running:
		# puo' ancora calarsi finche' la nube non ha preso il bivacco iniziale
		players[id].status = "cave" if level == 1 and _elapsed < Bal.grace_seconds(size, cloud) else "wait"
		swarm = count_foes()      # da adesso ne arrivano di piu'
		_full.rpc_id(id, players, seed_v, level, _elapsed, objs, opened, lit, size, sandbox, swarm, cloud, loot, boss, borghi, limite_borghi, cave_form, depth_scale, deep, via)
	_push()
	_say.rpc("man|" + n.left(18) + " si è unito")

@rpc("authority", "reliable")
func _refuse(r: String) -> void:
	leave()
	failed.emit(r)

@rpc("authority", "reliable")
func _full(pl: Dictionary, s: int, l: int, e: float, o: Dictionary, op: Dictionary, li: Dictionary, sz: float, sb: bool, mb: float, cl: int, lt: int, bs: bool, dens: Vector4i, tetto: int, form: Vector3i, mult: int, dp: float, k: int) -> void:
	deep = dp
	via = k
	borghi = dens
	limite_borghi = tetto
	cave_form = form
	depth_scale = clampi(mult,1,5)
	boss = bs
	loot = clampi(lt, 0, Bal.LOOTS.size() - 1)
	size = sz; sandbox = sb; swarm = mb; cloud = clampi(cl, 0, Bal.CLOUDS.size() - 1)
	players = pl; seed_v = s; level = l; _elapsed = e; objs = o; opened = op; lit = li
	running = true
	level_started.emit()

## Un gruppo piu' numeroso e piu' esperto trova piu' mostri. Conta chi e' in partita, non i bot.
func count_foes(pick := mob) -> float:
	return foes_for(pick, players.values().filter(func(q): return not q.status in ["dead", "out"]).map(func(q): return int(q.get("pack", {}).get("lv", 0))))

static func foes_for(pick: float, levels: Array) -> float:
	if levels.is_empty(): return pick
	var sum := 0.0
	for l: int in levels: sum += maxi(0, l - Bal.FOES_FROM)
	var grown := minf(sum / levels.size() * Bal.FOES_LEVEL, Bal.FOES_GROWN)
	return minf(pick * (1.0 + Bal.FOES_EACH * (levels.size() - 1)) * (1.0 + grown), Bal.FOES_MAX)

func _push() -> void:
	_players.rpc(players)

@rpc("authority", "call_local", "reliable")
func _players(p: Dictionary) -> void:
	var first := not players.has(me())
	players = p
	players_changed.emit()
	if first:
		joined.emit()

func _on_left(id: int) -> void:
	states.erase(id)
	if multiplayer.is_server() and players.has(id):
		_say.rpc("door|" + players[id].name + " si è disconnesso")
		players.erase(id)
		if running: swarm = count_foes()
		_push()
		_check_progress()

@rpc("authority", "call_local", "reliable")
func _say(t: String) -> void:
	message.emit(t)

# -------------------------------------------------------------- spedizione

## fixed = 0: spedizione, livelli sempre piu' lunghi. Se no sandbox, tutti lunghi cosi'.
func start_expedition(s := 0, fixed := 1.0) -> void:
	sandbox = fixed > 0.0
	size = minf(fixed * clampi(depth_scale, 1, 5), Bal.CAVE_MAX)
	for id in players:
		players[id].status = "cave"
		players[id].loot = 0
		players[id].depth = 0.0
		players[id].map = 0
	_sealing = false
	_begin(s if s != 0 else randi() % 1000000 + 1, 1, 0)

func _begin(s: int, l: int, k: int) -> void:
	for id in players:
		players[id].ready = false
		if l > 1 and players[id].status == "wait":
			players[id].status = "cave"
	var keep: Dictionary = carry_over.call(k) if l > 1 and carry_over.is_valid() else {}
	_push()
	_level.rpc(s, l, size_at(l), sandbox, count_foes(), cloud, loot, boss, borghi, limite_borghi, cave_form, depth_scale, deep_at.call(k) if l > 1 and deep_at.is_valid() else 0.0, k, keep)

func size_at(l: int) -> float:
	return size if sandbox else minf(Bal.size_of_level(l) * depth_scale, Bal.CAVE_MAX)

@rpc("authority", "call_local", "reliable")
func _level(s: int, l: int, sz: float, sb: bool, mb: float, cl: int, lt: int, bs: bool, dens: Vector4i, tetto: int, form: Vector3i, mult: int, dp: float, k: int, keep: Dictionary) -> void:
	deep = dp
	via = k
	borghi = dens
	limite_borghi = tetto
	cave_form = form
	depth_scale = clampi(mult,1,5)
	boss = bs
	loot = clampi(lt, 0, Bal.LOOTS.size() - 1)
	size = sz; sandbox = sb; swarm = mb; cloud = clampi(cl, 0, Bal.CLOUDS.size() - 1)
	seed_v = s; level = l; _elapsed = 0.0
	objs.clear(); opened.clear(); lit.clear(); states.clear()
	for id: int in keep: objs[id] = keep[id]
	running = true
	level_started.emit()

## La caverna sotto e' pronta su questo computer.
func tell_map(l: int) -> void:
	if active(): _map_req.rpc_id(1, l)

@rpc("any_peer", "call_local", "reliable")
func _map_req(l: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or not players.has(id): return
	players[id].map = l
	_push()
	_check_progress()

@rpc("authority", "call_local", "reliable")
func _seal(on: bool) -> void:
	sealed.emit(on)

## Tutti i vivi sono nello stesso rifugio e hanno la caverna sotto.
func gathered() -> bool:
	var alive := players.values().filter(func(q): return q.status == "cave")
	return not alive.is_empty() and alive.all(func(q): return q.ready and int(q.get("via", 0)) == int(alive[0].get("via", 0)) and int(q.get("map", 0)) == level + 1)

func tell_first(key: Array) -> void:
	if active() and multiplayer.is_server() and not running and players.size() > 1: _hint.rpc(key)

@rpc("authority", "call_remote", "reliable")
func _hint(key: Array) -> void:
	hinted.emit(key)

## La porta si chiude, poi si riconta: se intanto qualcuno e' rimasto fuori (rialzato, appena entrato) si riapre.
func _descend() -> void:
	if _sealing: return
	_sealing = true
	var l := level
	_seal.rpc(true)
	await get_tree().create_timer(Bal.SEAL_TIME).timeout
	_sealing = false
	if not running or level != l or not multiplayer.is_server(): return
	if gathered(): _begin(Bal.below(seed_v), level + 1, int(players.values().filter(func(q): return q.status == "cave")[0].get("via", 0)))
	else: _seal.rpc(false)

func set_ready(v: bool, k := 0) -> void:
	_ready_req.rpc_id(1, v, k)

@rpc("any_peer", "call_local", "reliable")
func _ready_req(v: bool, k: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if players.has(id) and players[id].status == "cave":
		players[id].ready = v
		players[id].via = k
		_push()
		_check_progress()

## "out" = teletrasportato, "dead" = morto
func leave_cave(status: String, loot: int, dep: float) -> void:
	_leave_req.rpc_id(1, status, loot, dep)

@rpc("any_peer", "call_local", "reliable")
func _leave_req(status: String, loot: int, dep: float) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not players.has(id) or players[id].status != "cave" or not (status in ["out", "dead"]):
		return
	players[id].status = status
	players[id].loot = loot
	players[id].depth = dep
	states.erase(id)
	_push()
	_say.rpc(("door|%s è in superficie" if status == "out" else "skull|%s è morto") % players[id].name)
	_check_progress()

## Il corpo di un giocatore morto, 0 se non c'e'.
func body_of(who: int) -> int:
	for i in objs:
		if objs[i].kind == "body" and objs[i].data.by == who: return i
	return 0

## Rialza chi giace li'.
func revive(body: int) -> void:
	_revive_req.rpc_id(1, body)

@rpc("any_peer", "call_local", "reliable")
func _revive_req(body: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or not objs.has(body) or objs[body].kind != "body": return
	if not players.has(id) or players[id].status != "cave" or not states.has(id): return
	if states[id][0].distance_to(objs[body].data.pos) > Bal.REVIVE_REACH: return
	raise_up(body, players[id].name)

## Solo host: in piedi, con indosso gli zaini che nessuno ha ancora preso.
func raise_up(body: int, by: String) -> void:
	var who: int = objs[body].data.by
	if not running or not players.has(who) or players[who].status != "dead": return
	var bags := {}
	for i in objs.keys():
		if objs[i].kind == "bag" and objs[i].data.by == who and objs[i].data.has("worn"):
			bags[objs[i].data.worn] = objs[i].data.bag
			_remove.rpc(i, "take")
	var pos: Vector3 = objs[body].data.pos
	_remove.rpc(body, "take")
	players[who].status = "cave"
	players[who].ready = false
	_push()
	_revived.rpc_id(who, pos, bags, by)
	_say.rpc("heart|%s ha rianimato %s" % [by, players[who].name])

@rpc("authority", "call_local", "reliable")
func _revived(pos: Vector3, bags: Dictionary, by: String) -> void:
	revived.emit(pos, bags, by)

func _check_progress() -> void:
	if not running:
		return
	var alive := 0
	var rdy := 0
	for id in players:
		if players[id].status == "cave":
			alive += 1
			rdy += int(players[id].ready)
	if alive == 0 and hope.is_valid() and hope.call(): return
	if alive == 0:
		var sum := []
		for id in players:
			var p: Dictionary = players[id]
			if p.status in ["out", "dead"]:
				sum.append([p.name, p.status, p.loot, p.depth])
			p.status = "lobby"
			p.ready = false
		running = false
		_push()
		_end.rpc(sum)
	elif rdy == alive and gathered():
		_descend()

@rpc("authority", "call_local", "reliable")
func _end(sum: Array) -> void:
	running = false
	expedition_ended.emit(sum)

# ----------------------------------------------------------- oggetti mondo

func place(kind: String, data: Dictionary) -> void:
	_place_req.rpc_id(1, kind, data)

@rpc("any_peer", "call_local", "reliable")
func _place_req(kind: String, data: Dictionary) -> void:
	var id := multiplayer.get_remote_sender_id()
	if not multiplayer.is_server() or not (kind in ["piton", "rope", "ladder", "slime", "drop", "foam", "lamp", "fire", "bag", "hook", "body", "pot", "tag"]):
		return
	if kind == "tag":
		if not _tag_ok(id, data): return
		data = {"pos": data.pos, "n": data.n, "race": players[id].body, "job": data.job}
		players[id].tag = _elapsed
	if kind == "rope":
		if not objs.has(data.piton) or rope_on(data.piton) != 0:
			_grant.rpc_id(id, "rope", 1)
			return
	data.by = id
	if kind == "foam":
		for p in states:      # nessuno resta murato vivo
			if p != id and players.has(p) and players[p].status == "cave" and (states[p][0] + Vector3.UP).distance_to(data.pos) < Bal.FOAM_R + 0.1:
				_note.rpc_id(id, "Troppo vicino a un compagno.")
				return
		data.hp = Bal.FOAM_HP
	if kind in ["foam", "lamp", "fire"]: data.t0 = _elapsed
	if kind == "hook":      # rampino: un appiglio sicuro con la corda gia' appesa, buono una volta sola
		_add.rpc(_next, "piton", {"pos": data.pos, "n": data.n, "q": 1.0, "by": id, "hook": true})
		_add.rpc(_next + 1, "rope", {"piton": _next, "by": id})
		_next += 2
		return
	_add.rpc(_next, kind, data)
	_next += 1

## Un segno sulla parete: uno ogni TAG_REST secondi a testa, a portata di mano.
func _tag_ok(id: int, d: Dictionary) -> bool:
	if not players.has(id) or not states.has(id) or players[id].status != "cave": return false
	if not d.get("pos") is Vector3 or not d.get("n") is Vector3 or not d.get("job") is String: return false
	if not d.pos.is_finite() or not d.n.is_normalized() or absf(d.n.y) > 0.8: return false
	var ago: float = _elapsed - float(players[id].get("tag", -INF))      # negativo: era il livello prima
	if ago >= 0.0 and ago < Bal.TAG_REST - 1.5: return false
	return (states[id][0] + Vector3.UP).distance_to(d.pos) < Bal.TAG_REACH + 2.5

## La schiuma cede a morsi, colpi e tempo.
func hit_foam(id: int, dmg: float) -> void:
	_foam_req.rpc_id(1, id, dmg)

@rpc("any_peer", "call_local", "reliable")
func _foam_req(id: int, dmg: float) -> void:
	if not multiplayer.is_server() or not objs.has(id) or objs[id].kind != "foam": return
	objs[id].data.hp -= clampf(dmg, 0.0, 200.0)
	if objs[id].data.hp <= 0.0: _remove.rpc(id, "break")

func _old_foam() -> void:
	for id in objs.keys():
		if objs[id].kind == "foam" and _elapsed - objs[id].data.t0 > Bal.FOAM_LIFE: _remove.rpc(id, "melt")
		elif objs[id].kind == "lamp" and _elapsed - objs[id].data.t0 > Bal.LAMP_LIFE: _remove.rpc(id, "melt")
		elif objs[id].kind == "fire" and _elapsed - objs[id].data.t0 > Bal.FIRE_LIFE: _remove.rpc(id, "melt")

@rpc("authority", "call_local", "reliable")
func _add(id: int, kind: String, data: Dictionary) -> void:
	objs[id] = {"kind": kind, "data": data}
	obj_added.emit(id)

@rpc("authority", "call_local", "reliable")
func _remove(id: int, why: String) -> void:
	if objs.has(id):
		obj_removed.emit(id, why)
		objs.erase(id)

func rope_on(piton: int) -> int:
	for i in objs:
		if objs[i].kind == "rope" and objs[i].data.piton == piton:
			return i
	return 0

func users_of(id: int, except := 0) -> int:
	var n := 0
	for p in states:
		if p != except and states[p][7] == id:
			n += 1
	return n

func take(id: int) -> void:
	_take_req.rpc_id(1, id)

@rpc("any_peer", "call_local", "reliable")
func _take_req(id: int) -> void:
	var who := multiplayer.get_remote_sender_id()
	if not objs.has(id):
		return
	var k: String = objs[id].kind
	if users_of(id, who) > 0 or (k == "piton" and rope_on(id) != 0):
		_note.rpc_id(who, "È in uso: non si può recuperare.")
		return
	if k in ["foam", "lamp", "fire", "body", "tag"]: return
	var data: Dictionary = objs[id].data
	if k == "rope" and objs.has(data.piton) and states.has(who) and (states[who][0] + Vector3.UP).distance_to(objs[data.piton].data.pos) > Bal.ROPE_UNTIE + 1.5:
		_note.rpc_id(who, "La corda si toglie solo da dove è legata.")
		return
	if k == "rope" and objs.has(data.piton) and objs[data.piton].data.has("hook"):
		_remove.rpc(id, "break")
		_remove.rpc(data.piton, "break")
		_note.rpc_id(who, "Il rampino cede: era buono una volta sola.")
		return
	_remove.rpc(id, "take")
	if k == "bag":
		_give_bag.rpc_id(who, data.bag)
		return
	if k == "piton" and data.has("hook"): return
	if k == "drop":
		for it in data.items:
			_grant.rpc_id(who, it, data.items[it], data.get("dur", {}).get(it, -1))
	elif k == "pot": _grant.rpc_id(who, data.k, 1, data.d)
	else:
		_grant.rpc_id(who, k, 1)

## Una porzione dalla pentola a terra. Chi chiede ha gia' dato la sua ciotola: se la pentola e' finita gli torna.
func serve(id: int) -> void:
	_serve_req.rpc_id(1, id)

@rpc("any_peer", "call_local", "reliable")
func _serve_req(id: int) -> void:
	if not multiplayer.is_server(): return
	var who := multiplayer.get_remote_sender_id()
	var left := Cook.portions(objs[id].data.d) if objs.has(id) and objs[id].kind == "pot" else 0
	if left <= 0:
		_grant.rpc_id(who, "bowl", 1)
		return
	var data: Dictionary = objs[id].data.duplicate()
	_grant.rpc_id(who, "dish", 1, Cook.leave(data.d, 1))
	data.d = Cook.leave(data.d, left - 1)
	if left == 1:
		data.k = Cook.EMPTY[data.k]
		data.d = -1.0
	_remove.rpc(id, "serve")
	_add.rpc(id, "pot", data)

@rpc("authority", "call_local", "reliable")
func _note(t: String) -> void:
	message.emit(t)

@rpc("authority", "call_local", "reliable")
func _grant(it: String, n: int, d := -1.0) -> void:
	granted.emit(it, n, d)

@rpc("authority", "call_local", "reliable")
func _give_bag(a: Array) -> void:
	got_bag.emit(a)

## Un picchetto ha ceduto sotto lo strappo: la corda appesa cade sul fondo.
func break_piton(id: int, fall_to: Vector3) -> void:
	_break_req.rpc_id(1, id, fall_to)

@rpc("any_peer", "call_local", "reliable")
func _break_req(id: int, fall_to: Vector3) -> void:
	if not objs.has(id) or objs[id].kind != "piton":
		return
	var r := rope_on(id)
	if r != 0:
		_remove.rpc(r, "break")
		_add.rpc(_next, "drop", {"pos": fall_to, "items": {"rope": 1}, "by": 0})
		_next += 1
	_remove.rpc(id, "break")

func open_cache(i: int) -> void:
	_open_req.rpc_id(1, i)

@rpc("any_peer", "call_local", "reliable")
func _open_req(i: int) -> void:
	if opened.has(i):
		return
	_opened.rpc(i, multiplayer.get_remote_sender_id())

@rpc("authority", "call_local", "reliable")
func _opened(i: int, by: int) -> void:
	opened[i] = by
	cache_result.emit(i, {"by": by})

func light_brazier(i: int) -> void:
	_lit_req.rpc_id(1, i)

@rpc("any_peer", "call_local", "reliable")
func _lit_req(i: int) -> void:
	if not lit.has(i):
		_lit.rpc(i)

@rpc("authority", "call_local", "reliable")
func _lit(i: int) -> void:
	lit[i] = true
	brazier_lit.emit(i)

func send_effect(kind: String, data: Array) -> void:
	_effect.rpc(kind, data)

@rpc("any_peer", "call_local", "reliable")
func _effect(kind: String, data: Array) -> void:
	if kind in ["friend_hold","friend_free","roach_turn","shell_break","lizard_cast","npc_say","npc_hush","npc_piton"] and multiplayer.get_remote_sender_id()!=1:return
	effect.emit(kind, data)

## Nessun prezzo, oggetto o id del giocatore arriva dal client.
func parley(id: int, action: String, serial: int, ticket: int) -> void:
	_parley_req.rpc_id(1, seed_v, level, id, action, serial, ticket)

@rpc("any_peer", "call_local", "reliable")
func _parley_req(seed_id: int, floor_id: int, id: int, action: String, serial: int, ticket: int) -> void:
	if not is_host() or not running or generating or seed_id != seed_v or floor_id != level: return
	var peer := multiplayer.get_remote_sender_id()
	if players.get(peer, {}).get("status", "") != "cave": return
	if serial <= 0 or action not in ["ask", "spare", "buy", "leave"]: return
	parley_request.emit(peer, id, action, serial, ticket)

func answer_parley(peer: int, id: int, serial: int, result: Dictionary) -> void:
	if is_host() and (peer == me() or peer in multiplayer.get_peers()):
		_parley_ack.rpc_id(peer, seed_v, level, id, serial, result)

@rpc("authority", "call_local", "reliable")
func _parley_ack(seed_id: int, floor_id: int, id: int, serial: int, result: Dictionary) -> void:
	if running and seed_id == seed_v and floor_id == level:
		parley_result.emit(id, serial, result)

# ----------------------------------------------------------------- nemici

## Ragni vicini a un giocatore: 8 numeri l'uno (id, posizione, normale, stato).
func send_foes(id: int, a: PackedFloat32Array) -> void:
	if id == me(): foes.emit(a)
	elif id in multiplayer.get_peers(): _foes.rpc_id(id, a)

@rpc("authority", "unreliable_ordered", "call_remote", 3)
func _foes(a: PackedFloat32Array) -> void:
	foes.emit(a)

## L'host decide il morso, il client colpito applica il danno.
func hit_player(id: int, kind: String, dmg: float, from: Vector3) -> void:
	if id == me(): foe_hit.emit(kind, dmg, from)
	elif id in multiplayer.get_peers(): _foe_hit.rpc_id(id, kind, dmg, from)

## Solo host: lascia a terra degli oggetti.
func drop_items(pos: Vector3, items: Dictionary) -> void:
	_add.rpc(_next, "drop", {"pos": pos, "items": items, "by": 0})
	_next += 1

## Il giocatore colpisce un nemico: la vita la tiene l'host.
func strike(kind: String, id: int, dmg: float, from: Vector3) -> void:
	_strike_req.rpc_id(1, kind, id, dmg, from)

@rpc("any_peer", "call_local", "reliable")
func _strike_req(kind: String, id: int, dmg: float, from: Vector3) -> void:
	if multiplayer.is_server():
		foe_struck.emit(kind, id, clampf(dmg, 0.0, 400.0), from)

## Parata perfetta: chi ha colpito resta scoperto.
func parry(kind: String, id: int, from: Vector3) -> void:
	_parry_req.rpc_id(1, kind, id, from)

@rpc("any_peer", "call_local", "reliable")
func _parry_req(kind: String, id: int, from: Vector3) -> void:
	if multiplayer.is_server(): foe_parried.emit(kind, id, from)

@rpc("authority", "reliable")
func _foe_hit(kind: String, dmg: float, from: Vector3) -> void:
	foe_hit.emit(kind, dmg, from)

## [pos, yaw, pitch, modo, torcia, oggetto, vita, id_legame, pivot, velocita]
func send_state(s: Array) -> void:
	states[me()] = s
	_state.rpc(s)

@rpc("any_peer", "unreliable_ordered", "call_remote", 1)
func _state(s: Array) -> void:
	var id := multiplayer.get_remote_sender_id()
	states[id] = s
	pstate.emit(id, s)

@rpc("authority", "call_remote", "unreliable_ordered", 2)
func _time(e: float) -> void:
	if absf(e - _elapsed) > 0.5:
		_elapsed = e

# -------------------------------------------- ricerca partite in Radmin/LAN

func _process(dt: float) -> void:
	if running and not generating:
		_elapsed += dt
	if is_host():
		_sync -= dt
		if _sync <= 0.0:
			_sync = 2.0
			if running:
				_time.rpc(_elapsed)
				_old_foam()
		_beacon_t -= dt
		if _beacon_t <= 0.0 and _udp:
			_beacon_t = 1.5
			var msg := ("TRP|%d|%s|%d" % [VERSION, my_name, players.size()]).to_utf8_buffer()
			for a in ["255.255.255.255", "26.255.255.255"]:
				_udp.set_dest_address(a, BEACON)
				_udp.put_packet(msg)
	if _listen:
		while _listen.get_available_packet_count() > 0:
			var m := _listen.get_packet().get_string_from_utf8().split("|")
			if m.size() == 4 and m[0] == "TRP":
				servers[_listen.get_packet_ip()] = {"name": m[2].left(18), "n": int(m[3]), "t": Time.get_ticks_msec()}
				servers_changed.emit()

func listen_servers(on: bool) -> void:
	if on and _listen == null:
		_listen = PacketPeerUDP.new()
		if _listen.bind(BEACON) != OK:
			_listen = null
	elif not on and _listen:
		_listen.close()
		_listen = null

## Indirizzo Radmin (26.x.x.x) se presente, poi gli altri IPv4 locali.
func my_addresses() -> Array:
	var rad := []
	var oth := []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254"):
			if a.begins_with("26."):
				rad.append(a)
			else:
				oth.append(a)
	return [rad, oth]
