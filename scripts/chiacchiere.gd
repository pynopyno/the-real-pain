class_name Chiacchiere
extends RefCounted
## Le voci di una pattuglia di esploratori (0.58, da un'idea di Codex): si parlano, si rispondono, ridono, si zittiscono;
## lo sciamano borbotta il rito. Quando ti vedono uno da' l'allarme, poi minacciano, e la formula precede l'incantesimo.
## Una per gruppo, solo host. Decide chi, cosa e quale delle tre varianti; say() e hush() lo mandano a tutti uguale.

const ACTS := ["parla", "risponde", "ride", "allerta", "minaccia", "silenzio", "rito", "lancio"]
const OMIT := {"npc_goblin_ride": 1, "npc_mago_ride": 2, "npc_esploratore_ride": 0}      ## le risate piu' buffe restano fuori
const NEAR := 16.0       ## fin dove si sentono parlare
const RITE := 23.0
const LOUD := 28.0       ## allarmi, minacce e formule

var say: Callable        ## (id, chiave, variante, intonazione, volume, portata)
var hush: Callable       ## (id)
var now := {}            ## chi sta parlando: {id, act, far}
var left := 0.0
var gap := 0.0
var wait := randf_range(3.0, 9.0)
var turns := []          ## battute ancora da dire: [id, cosa]
var pair := []
var spotted := false
var alert_cd := 0.0
var threat_cd := 0.0
var still := 0.0         ## si tace ancora per tanto: c'e' stato rumore
var _last := {}

func _init(say_: Callable, hush_: Callable) -> void:
	say = say_
	hush = hush_

static func role(m: Dictionary, act: String) -> String:
	if act in ["rito", "lancio"]: return "mago" if m.wpn == "staff" else ""
	if Body.NAMES[Raiders.look_of(m.id)] == "goblin": return "goblin"
	return "mago" if m.wpn == "staff" else "esploratore"

func _start(m: Dictionary, act: String) -> void:
	var key := "npc_" + role(m, act) + "_" + act
	if not Sfx.has_voice(key): return
	var pool := [0, 1, 2]
	pool.erase(OMIT.get(key, -1))
	pool.erase(_last.get(key, -1))
	var v: int = pool.pick_random()
	_last[key] = v
	var urgent := act in ["allerta", "minaccia", "lancio"]
	var pitch := 1.0 if act == "lancio" else randf_range(0.962, 1.016)
	now = {"id": m.id, "act": act, "urgent": urgent, "far": LOUD if urgent else (RITE if act == "rito" else NEAR)}
	left = Sfx.take_len(key, v) / pitch
	say.call(m.id, key, v, pitch, (-3.0 if urgent else (-10.0 if act == "ride" else -8.0)) - randf(), now.far)

func stop() -> void:
	if not now.is_empty(): hush.call(now.id)
	now = {}
	left = 0.0
	gap = 0.0
	turns.clear()
	pair.clear()

## Cio' che non aspetta il suo turno. La formula interrompe tutto, la minaccia non interrompe un allarme.
func danger(m: Dictionary, act: String) -> void:
	if m.hp <= 0.0: return
	if act != "lancio" and now.get("act", "") == "lancio": return
	if act == "allerta":
		if alert_cd > 0.0: return
		alert_cd = 9.0
		threat_cd = maxf(threat_cd, 3.0)
	if act == "minaccia":
		if threat_cd > 0.0 or now.get("urgent", false): return
		threat_cd = randf_range(8.0, 14.0)
	still = 5.0
	stop()
	_start(m, act)

func _plan(near: Array, priests: Array) -> void:
	if randf() < 0.45: return
	if not priests.is_empty() and (near.is_empty() or randf() < 0.22):
		turns.append([priests.pick_random().id, "rito"])
		return
	if near.is_empty(): return
	var a: Dictionary = near.pick_random()
	var others := near.filter(func(n): return n.id != a.id and n.pos.distance_to(a.pos) < 8.0)
	if others.is_empty():
		if randf() < 0.32: turns.append([a.id, "ride"])
		return
	var b: Dictionary = others.pick_random()
	pair = [a, b]
	turns = [[a.id, "parla"], [b.id, "risponde"]]
	var r := randf()
	if r < 0.24:
		var joker := a if role(a, "ride") == "goblin" or randf() < 0.5 else b
		var other := b if joker == a else a
		turns.append([joker.id, "ride"])
		if role(other, "silenzio") == "esploratore" and randf() < 0.55: turns.append([other.id, "silenzio"])
	elif r < 0.36 and role(b, "silenzio") == "esploratore": turns.append([b.id, "silenzio"])

## ears: dove sono i giocatori. Va chiamato anche quando il gruppo si addormenta: cosi' tace.
func tick(dt: float, g: Dictionary, ears: Array) -> void:
	wait -= dt; alert_cd -= dt; threat_cd -= dt; left -= dt; still -= dt
	if not g.awake or ears.is_empty() or g.men.is_empty():
		spotted = false
		wait = maxf(wait, 4.0)
		stop()
		return
	var alive := {}
	var far := {}
	var near := []
	var priests := []
	var witness := {}
	var calm: bool = g.mood == Raiders.CALM and g.quiet > 4.0 and still <= 0.0
	for m: Dictionary in g.men:
		alive[m.id] = m
		var d := INF
		for e: Vector3 in ears: d = minf(d, m.pos.distance_to(e))
		far[m.id] = d
		if d < NEAR: near.append(m)
		if d < RITE and m.wpn == "staff": priests.append(m)
		if not m.get("prey", []).is_empty() and (witness.is_empty() or d < far[witness.id]): witness = m
		if m.get("wind", 0.0) > 0.0 or not m.get("foe", {}).is_empty(): calm = false
	var rising := not witness.is_empty() and not spotted
	spotted = not witness.is_empty()
	if left <= 0.0 and not now.is_empty():
		now = {}
		if turns.is_empty(): pair.clear()
		else: gap = randf_range(0.28, 0.62)
	if not now.is_empty():
		if not alive.has(now.id) or far[now.id] > now.far or now.act == "lancio" and alive[now.id].get("wind", 0.0) <= 0.0: stop()
	if spotted and far[witness.id] < LOUD:
		if rising: danger(witness, "allerta")
		elif g.mood in [Raiders.HUNT, Raiders.FIGHT]: danger(witness, "minaccia")
	if now.get("urgent", false): return
	if not calm or spotted:
		wait = maxf(wait, 5.0)
		stop()
		return
	for m: Dictionary in pair:
		if not alive.has(m.id) or far[m.id] > NEAR or pair[0].pos.distance_to(pair[1].pos) > 9.0:
			stop()
			return
	if not now.is_empty(): return
	if turns.is_empty():
		if wait > 0.0 or near.is_empty() and priests.is_empty(): return
		wait = randf_range(16.0, 32.0)
		_plan(near, priests)
	gap -= dt
	if turns.is_empty() or gap > 0.0: return
	var t: Array = turns.pop_front()
	if alive.has(t[0]): _start(alive[t[0]], t[1])
