class_name Mates
extends Node3D
## Compagni bot. Li simula l'host: ripercorrono le tracce del giocatore che seguono, quindi passano ovunque passi lui,
## pareti e buchi compresi, tenendo una distanza che cambia di continuo. Sparano ai mostri; se cadono, dopo un po' si rialzano.

const BASE := 20000            ## i numeri da qui in su, nei pacchetti, sono compagni
const MAX := 7
const CAST := [["Talpa", 0, Color(0.66, 0.42, 0.17)], ["Brisa", 3, Color(0.08, 0.36, 0.42)], ["Mastro", 1, Color(0.50, 0.38, 0.22)], ["Fiato", 2, Color(0.36, 0.14, 0.15)],
	["Ruggine", 4, Color(0.04, 0.40, 0.34)], ["Spina", 2, Color(0.55, 0.17, 0.13)], ["Fosco", 0, Color(0.14, 0.48, 0.27)]]
enum { WALK, CLIMB, AIR, DOWN }

var game: Game
var enemies: Enemies
var gen: CaveGen
var list: Array[Dictionary] = []      ## solo host
var vis := {}                         ## id -> Avatar
var _seen := {}
var _acc := 0.0
var armed := false                    ## i bot tirano fuori le armi quando ne trova una un giocatore; prima usano il tubo
var _last := {}                       ## giocatore -> ultimo punto registrato

func _ready() -> void:
	gen = game.gen
	if not Net.is_host(): return
	Net.hope = _hope
	for i in mini(mini(Net.bots, MAX), Net.MAX_PLAYERS - Net.players.size()):
		list.append({"id": BASE + i, "i": i, "pos": Vector3.INF, "at": Vector3.INF, "yaw": 0.0, "pitch": 0.0, "sp": 0.0, "hp": 100.0, "down": 0.0, "mode": WALK, "wpn": "shotgun" if i % 3 == 1 else "pistol",
			"gun": 1.0, "look": 0.0, "foe": {}, "own": 0, "way": [], "gap": 4.0, "gap_t": 0.0, "side": Vector3.ZERO, "torch": false, "calm": 0.0, "save": 0, "save_t": 0.0, "work": 0.0, "used": false})

func as_targets() -> Array:
	var out := []
	for b in list:
		if b.own != 0 and b.down <= 0.0: out.append([-b.id, b.at + Vector3.UP, b.torch, false, Enemies.aim_dir(b.yaw, b.pitch)])
	return out

func _physics_process(dt: float) -> void:
	if not Net.is_host() or not Net.running or list.is_empty(): return
	_acc += dt
	if _acc < 0.05: return
	var tg := enemies._targets()
	for t in tg: armed = armed or Bal.FOE_GUNS.has(Bal.kin(Net.states[t[0]][5]))
	_hope()
	_track(tg)
	for b in list: _step(b, _acc, tg)
	_acc = 0.0

## Manda un bot da ogni giocatore a terra che si puo' ancora aiutare. Vero se qualcuno sta andando.
func _hope() -> bool:
	var going := false
	for id in Net.objs:
		if Net.objs[id].kind != "body": continue
		var o: Dictionary = Net.objs[id].data
		if Net.players.get(o.by, {}).get("status", "") != "dead" or game.toxic_y() < o.pos.y + 1.5: continue
		var best := {}
		var near := INF
		for b in list:
			if b.save == id:
				best = b
				break
			if b.save != 0 or b.used or b.own == 0: continue
			var d: float = (0.0 if b.own == o.by else 1000.0) + (b.at.distance_to(o.pos) if b.at != Vector3.INF else 500.0)
			if d < near: near = d; best = b
		if best.is_empty(): continue
		going = true
		if best.save == id: continue
		best.save = id
		best.save_t = Bal.MATE_RESCUE
		best.work = 0.0
		best.used = true
		if best.own != o.by:      # seguiva un altro: riparte dal corpo
			best.own = o.by
			best.pos = Vector3.INF
			best.at = Vector3.INF
		best.way.append([o.pos, AIR if best.way.is_empty() or best.way[-1][0].distance_to(o.pos) > 1.5 else WALK, 0.0])
		Net._say.rpc("man|%s va da %s" % [CAST[best.i][0], o.name])
	return going

## Arrivato accanto al corpo, si china finche' non lo rialza.
func _rescue(b: Dictionary, dt: float) -> void:
	b.save_t -= dt
	var gone: bool = not Net.objs.has(b.save) or Net.players.get(Net.objs[b.save].data.by, {}).get("status", "") != "dead"
	if gone or b.save_t <= 0.0 or game.toxic_y() < Net.objs[b.save].data.pos.y + 1.5:
		b.save = 0
		if not gone: Net._check_progress()
		return
	if b.pos == Vector3.INF or b.pos.distance_to(Net.objs[b.save].data.pos) > 2.5: return
	b.work += dt
	if b.work < Bal.REVIVE_TIME: return
	var body: int = b.save
	b.save = 0
	Net.raise_up(body, CAST[b.i][0])

## Allunga la strada di chi segue ogni giocatore.
func _track(tg: Array) -> void:
	var on := []
	for t in tg: on.append(t[0])
	for b in list:
		if not b.own in on and b.save == 0 and not on.is_empty():      # tutti a terra: restano dove sono
			b.own = on[b.i % on.size()]
			b.pos = Vector3.INF
	# si dividono tra i giocatori: se uno ne ha due piu' di un altro, l'ultimo cambia compagno
	if on.size() > 1:
		var n := {}
		for id in on: n[id] = 0
		for b in list: if b.save == 0: n[b.own] += 1
		var few: int = on[0]
		for id in on: if n[id] < n[few]: few = id
		for k in range(list.size() - 1, -1, -1):
			if list[k].save == 0 and n[list[k].own] - n[few] > 1:
				list[k].own = few
				list[k].pos = Vector3.INF
				list[k].at = Vector3.INF
				break
	for id in on:
		var s: Array = Net.states[id]
		var p: Vector3 = s[0]
		var q: Vector3 = _last.get(id, Vector3.INF)
		var jump := q == Vector3.INF or q.distance_to(p) > 12.0
		if not jump and q.distance_to(p) < 0.6: continue
		_last[id] = p
		var m := int(s[3]) % 10
		var k := CLIMB if m == Player.M.CLIMB or m == Player.M.LADDER else WALK
		if k == WALK and gen.water_at(p).x <= 0.0 and enemies.raiders.ground(p + Vector3.UP * 0.2) == Raiders.NONE: k = AIR
		var wn: Vector3 = s[10]
		for b in list:
			if b.own != id: continue
			if jump: b.pos = Vector3.INF
			else: b.way.append([p, k, atan2(wn.x, wn.z)])

func _step(b: Dictionary, dt: float, tg: Array) -> void:
	if b.own == 0: return
	var boss: Array = Net.states.get(b.own, [])
	if b.pos == Vector3.INF:
		if b.save != 0 and Net.objs.has(b.save): _appear(b, Net.objs[b.save].data.pos)
		elif not boss.is_empty(): _appear(b, boss[0])
		else: return
	if not boss.is_empty(): b.torch = bool(boss[4])
	b.gun -= dt
	b.gap_t -= dt
	b.sp = 0.0
	if b.down > 0.0:
		b.down -= dt
		b.mode = DOWN
		if b.down > 0.0: return
		b.mode = WALK
		b.hp = 60.0
		b.calm = 0.0
		Net._say.rpc("heart|%s si rialza" % CAST[b.i][0])
	if b.save != 0: _rescue(b, dt)
	b.calm += dt
	if b.calm > 8.0: b.hp = minf(100.0, b.hp + dt * 2.0)
	if b.gap_t <= 0.0:
		b.gap_t = randf_range(6.0, 16.0)
		b.gap = randf_range(Bal.MATE_GAP.x, Bal.MATE_GAP.y)
		var a := randf() * TAU
		b.side = Vector3(cos(a), 0, sin(a)) * randf_range(0.4, 1.3)
	_fight(b, dt)
	# chi si ritrova gia' piu' avanti sulla strada (il giocatore e' tornato indietro) taglia il giro
	for j in range(b.way.size() - 1, 0, -1):
		if b.pos.distance_squared_to(b.way[j][0]) < 1.7:
			b.way = b.way.slice(j)
			break
	var left := 0.0
	var q: Vector3 = b.pos
	for w in b.way:
		left += q.distance_to(w[0])
		q = w[0]
	if left > Bal.MATE_LOST:
		# rimasto troppo indietro: ricompare piu' avanti sulla strada, dove nessuno guarda
		var cut := 0.0
		for j in range(b.way.size() - 1, 0, -1):
			cut += b.way[j][0].distance_to(b.way[j - 1][0])
			if cut > 25.0 and b.way[j][1] == WALK and not enemies.director._watched(b.way[j][0] + Vector3.UP, tg):
				b.pos = b.way[j][0]
				b.way = b.way.slice(j)
				break
	# in aria non ci si ferma: si arriva almeno al prossimo appoggio
	var flying: bool = b.mode == AIR and not b.way.is_empty() and left > 2.2
	var want: float = b.gap + (6.0 if not b.foe.is_empty() else 0.0)
	if b.save != 0: want = 0.3
	if left > want or flying:
		var far: float = left - want
		var fast := clampf(far / 14.0, 0.0, 1.0)
		var step := 0.0
		if not b.way.is_empty():
			match b.way[0][1]:
				WALK: b.sp = lerpf(2.6, 6.8, fast)
				CLIMB: b.sp = lerpf(1.3, 3.2, fast)
				AIR: b.sp = 5.0
			step = b.sp * dt
		while step > 0.0 and not b.way.is_empty():
			var w: Array = b.way[0]
			var d: float = b.pos.distance_to(w[0])
			b.mode = w[1]
			if b.mode == CLIMB: b.yaw = w[2]
			elif b.foe.is_empty() and Vector2(w[0].x - b.pos.x, w[0].z - b.pos.z).length() > 0.05:
				b.yaw = lerp_angle(b.yaw, atan2(b.pos.x - w[0].x, b.pos.z - w[0].z), minf(1.0, dt * 9.0))
			if d > step:
				b.pos = b.pos.move_toward(w[0], step)
				step = 0.0
			else:
				b.pos = w[0]
				step -= d
				b.way.pop_front()
	elif b.foe.is_empty() and b.mode == WALK:
		# fermo: si guarda attorno
		b.look -= dt
		if b.look <= 0.0:
			b.look = randf_range(1.5, 4.0)
			b.face = b.yaw + randf_range(-1.4, 1.4)
		b.yaw = lerp_angle(b.yaw, b.get("face", b.yaw), minf(1.0, dt * 2.5))
	if b.foe.is_empty(): b.pitch = move_toward(b.pitch, 0.0, dt * 2.0)
	# ognuno cammina un poco di lato, se c'e' pavimento: non si sovrappongono
	var to: Vector3 = b.pos
	if b.mode == WALK:
		var g := enemies.raiders.ground(b.pos + b.side + Vector3.UP * 0.3)
		if g != Raiders.NONE and absf(g.y - b.pos.y) < 1.0: to = g
		else:
			g = enemies.raiders.ground(b.pos + Vector3.UP * 0.3)
			if g != Raiders.NONE: to = g
	b.at = to if b.at == Vector3.INF or b.at.distance_to(to) > 6.0 else b.at.lerp(to, minf(1.0, dt * 9.0))

func _appear(b: Dictionary, p: Vector3) -> void:
	b.way.clear()
	b.mode = WALK
	b.pos = p
	b.at = Vector3.INF
	for k in 12:
		var a := randf() * TAU
		var g := enemies.raiders.ground(gen.drop(p + Vector3(cos(a), 0, sin(a)) * randf_range(1.5, 4.0) + Vector3.UP, 6.0) + Vector3.UP * 0.3)
		if g != Raiders.NONE and enemies.raiders.sees(g + Vector3.UP, p + Vector3.UP):
			b.pos = g
			break
	b.way.append([p, WALK, 0.0])

func _fight(b: Dictionary, dt: float) -> void:
	var eye: Vector3 = b.at + Vector3.UP * 1.5 if b.at != Vector3.INF else b.pos + Vector3.UP * 1.5
	b.eye = b.get("eye", 0.0) - dt
	if b.eye <= 0.0:
		b.eye = randf_range(0.25, 0.4)
		b.foe = _pick(eye)
	if b.foe.is_empty(): return
	if b.foe.hp <= 0.0 or (b.foe.has("g") and b.foe.g.get("social","hostile")!="hostile"):
		b.foe = {}
		return
	b.calm = 0.0
	var beast: bool = b.foe.has("skill")
	var q: Vector3 = b.foe.pos + (b.foe.up * 0.1 if beast else Vector3.UP * 1.1)
	var v := q - eye
	var d := v.length()
	if b.mode != CLIMB: b.yaw = lerp_angle(b.yaw, atan2(-v.x, -v.z), minf(1.0, dt * 10.0))
	b.pitch = lerpf(b.pitch, atan2(v.y, Vector2(v.x, v.z).length()), minf(1.0, dt * 10.0))
	var W: Dictionary = Bal.FOE_GUNS[b.wpn]
	if not armed:
		if b.gun > 0.0 or d > Bal.HAMMER_REACH + 0.3: return
		b.gun = randf_range(0.8, 1.2)
		Net.send_effect("swing", [b.id, eye, randf_range(0.9, 1.1), randi() % 3])
		Net.send_effect("blow", [_kind(b.foe), b.foe.id, q, v.normalized(), 0.8])
		enemies._on_struck(_kind(b.foe), b.foe.id, Bal.MELEE.machete.dmg, eye)
		return
	if b.gun > 0.0 or (b.wpn == "shotgun" and d > 14.0) or not enemies.raiders.sees(eye, q): return
	b.gun = randf_range(0.8, 1.5) if b.wpn == "pistol" else randf_range(1.5, 2.3)
	var hit := randf() < (Bal.MATE_HIT.x if d < Bal.RAIDER_NEAR else Bal.MATE_HIT.y)
	enemies.raiders._bang(b, eye, q, hit)
	if hit: Net.send_effect("felt", [_kind(b.foe), b.foe.id, q, v.normalized(), 0.6])
	if hit: enemies._on_struck(_kind(b.foe), b.foe.id, Raiders._power(W, d) * Bal.MATE_DAMAGE, eye)

static func _kind(foe: Dictionary) -> String:
	return "boss" if foe.has("boss") else "zombie" if foe.has("zed") else ("spider" if foe.has("skill") else "raider")

## Il mostro piu' vicino in vista. Gli esploratori nemici solo se sono gia' ostili: niente rogne cercate.
func _pick(eye: Vector3) -> Dictionary:
	var near := []
	for id in enemies.sims:
		var s: Dictionary = enemies.sims[id]
		var d: float = s.pos.distance_to(eye)
		if d < Bal.MATE_SIGHT and s.quit <= 0.0: near.append([d, s, s.pos + s.up * 0.3])
	for id in enemies.zombies.men:
		var z: Dictionary = enemies.zombies.men[id]
		var d: float = z.pos.distance_to(eye)
		if d < Bal.MATE_SIGHT: near.append([d, z, z.pos + Vector3.UP * 1.1])
	for g in enemies.raiders.groups:
		if not g.awake or not g.mood in [Raiders.HUNT, Raiders.FIGHT]: continue
		for m in g.men:
			var d: float = m.pos.distance_to(eye)
			if d < Bal.MATE_SIGHT * 1.4: near.append([d, m, m.pos + Vector3.UP * 1.1])
	var boss := enemies.bosses.foe()
	if not boss.is_empty():
		var d: float = boss.pos.distance_to(eye)
		if d < Bal.MATE_SIGHT * 1.4: near.append([d, boss, boss.pos + Vector3.UP * 1.1])
	near.sort_custom(func(x, y): return x[0] < y[0])
	for n in near.slice(0, 4):
		if enemies.raiders.sees(eye, n[2]): return n[1]
	return {}

func hurt(id: int, dmg: float) -> void:
	for b in list:
		if b.id != id or b.down > 0.0: continue
		b.hp -= dmg
		b.calm = 0.0
		if b.hp <= 0.0:
			b.hp = 0.0
			b.down = Bal.MATE_DOWN
			b.foe = {}
			Net._say.rpc("skull|%s è a terra" % CAST[b.i][0])

# ------------------------------------------------------------- rete e corpi

func packet(c: Vector3) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for b in list:
		if b.own == 0 or b.at == Vector3.INF or b.at.distance_squared_to(c) > 90.0 * 90.0: continue
		out.append_array([b.id, b.at.x, b.at.y, b.at.z, b.yaw, b.pitch, b.sp, int(b.wpn == "shotgun") + 2 * int(b.torch) + 4 * int(b.mode) + 32 * int(b.hp / 10.0) + 1024 * int(not armed)])
	return out

func see(a: PackedFloat32Array) -> void:
	var id := int(a[0])
	var f := int(a[7])
	var m := (f / 4) % 8
	var s := [Vector3(a[1], a[2], a[3]), a[4], a[5], Player.M.CLIMB if m == CLIMB else (10 if m == AIR else 0), f & 2 != 0 and m != DOWN, "machete" if f & 1024 else ("shotgun" if f & 1 else "pistol"), (f / 32 % 32) * 10.0, 0, PackedVector3Array(), a[6], Vector3(sin(a[4]), 0, cos(a[4]))]
	var who: Array = CAST[clampi(id - BASE, 0, CAST.size() - 1)]
	if not vis.has(id):
		var v := Avatar.new()
		v.ext = s
		v.mate = true
		v.position = s[0]
		add_child(v)
		v.setup(id, who[2], who[0], who[1])
		vis[id] = v
	vis[id].ext = s
	vis[id].down = m == DOWN
	vis[id].apply(s)
	_seen[id] = 0.0

func _process(dt: float) -> void:
	for id in _seen.keys():
		_seen[id] += dt
		if _seen[id] > 1.0:
			vis[id].queue_free()
			vis.erase(id)
			_seen.erase(id)
