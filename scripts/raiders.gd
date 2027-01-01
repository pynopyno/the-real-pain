class_name Raiders
extends Node3D
## Pattuglie persistenti per il piano. L’host decide combattimento, morale e bottino.
const BASE := 10000            ## i numeri da qui in su, nei pacchetti, sono esploratori
const NONE := Vector3.INF
enum { CALM, HUNT, FIGHT, RUN }

var game: Game
var enemies: Enemies
var gen: CaveGen
var groups: Array[Dictionary] = []    ## {men, mood, quiet, awake, lost}
var men := {}                         ## id -> esploratore (solo host)
var vis := {}                         ## id -> Avatar
var _seen := {}
var _acc := 0.0
var _next_id := BASE
var _race_ids := []
var _wildlife := {}
const CELL := 24.0

static func _cell(p:Vector3) -> Vector3i:
	return Vector3i((p/CELL).floor())

## Una sola lista spaziale per tick, non tutte le tane per ciascun esploratore.
func _index_fauna() -> void:
	_wildlife.clear()
	for s in enemies.sims.values():
		var key:=_cell(s.pos)
		if not _wildlife.has(key): _wildlife[key]=[]
		_wildlife[key].append(s)

func _near_fauna(p:Vector3) -> Array:
	var result := []
	var key:=_cell(p)
	for i in range(-1,2):
		for j in range(-1,2):
			for k in range(-1,2):
				var cell:=key+Vector3i(i,j,k)
				if _wildlife.has(cell): result.append_array(_wildlife[cell])
	return result

static func _crowded(map:Dictionary,p:Vector3,dist:float) -> bool:
	var key:=Vector3i((p/Bal.RAIDER_APART).floor())
	for i in range(-1,2):
		for j in range(-1,2):
			for k in range(-1,2):
				var here:=key+Vector3i(i,j,k)
				if map.has(here):
					for at:Vector3 in map[here]:
						if at.distance_squared_to(p)<dist*dist: return true
	return false

var nav: Nav

const Spawn = preload("res://scripts/patrol_spawn.gd")
const Icons = preload("res://scripts/patrol_icon.gd")
const BoulderCover = preload("res://scripts/boulder_cover.gd")
const Brain = preload("res://scripts/patrol_brain.gd")
const Rules = preload("res://scripts/squad_rules.gd")
const Pitons = preload("res://scripts/pitons_ai.gd")
const ARMS = Rules.ARMS
var roll := RandomNumberGenerator.new()
var drops := RandomNumberGenerator.new()
var party_level := 1
var settled := false
var meetings := {}
var scan := 0.0

func _ready() -> void:
	gen = game.gen
	nav = Nav.new(self)
	if Net.is_host(): nav.start()
	roll.seed = hash([gen.seed_v,gen.level,"pattuglie"])
	drops.seed = hash([gen.seed_v,gen.level,"scorte"])

func _exit_tree() -> void:
	nav.stop()
	for g in groups:
		g.men.clear()
		g.erase("talk")
	men.clear()

## Una sola chiamata per spedizione/piano. Nessun rimpiazzo al risveglio delle tane.
func settle() -> void:
	if settled or not Net.is_host(): return
	settled = true
	party_level = Rules.player_level(Net.players)
	for race in Body.NAMES.size(): _race_ids.append(BASE+race)
	Spawn.place(self)

func _man_at(gr:Dictionary,p:Vector3,yaw:float,wpn:String,job:="veterano") -> void:
	# Gli ID restano fra Raiders.BASE e Mates.BASE. Anche il client deduce il corpo dallo stesso ID.
	var race:=roll.randi_range(0,Body.NAMES.size()-1)
	while _race_ids[race]>=Mates.BASE: race=(race+1)%Body.NAMES.size()
	var uid:int=_race_ids[race]
	_race_ids[race]+=Body.NAMES.size()
	var m := {"id": uid, "pos": p, "yaw": yaw, "pitch": 0.0, "wind": 0.0, "heal": 0.0, "wpn": wpn, "g": gr, "gun": roll.randf_range(0.3,1.5), "sp": 0.0, "side": 1.0 if roll.randf()<.5 else -1.0, "aim": 0.0, "t": 0.0,
		"mag": Bal.RAIDER_MAG.get(wpn, 0), "load": 0.0, "patch": 0.0, "ward": 0.0, "shell": 0.0, "draw": 0.0, "think": 0.0,
		"order":"free","duck":false,"job":job,"race":race,"leader":gr.men.is_empty(),"slot":gr.men.size(),"prey":[],"foe":{}}
	var h := clampf(-p.y/maxf(gen.depth,1.0),0,1)
	var progress := clampf(.65*h+.18*(gen.level-1)+.08*(1.0-exp(-float(gen.level-1))),0,1)
	Rules.stats(m,progress,party_level)
	_next_id += 1
	gr.men.append(m)
	men[m.id] = m

func ambush(_p:Vector3,_n:int,_nest:Dictionary) -> bool:
	return false

## Un solo tiro per coppia in vista, indipendente dalla frequenza dei frame.
func _rivalries() -> void:
	var active := groups.filter(func(g): return g.awake and g.social=="hostile" and g.men.size()>=2)
	for i in active.size():
		var a:Dictionary = active[i]
		if a.rival>=0: continue
		for j in range(i+1,active.size()):
			var b:Dictionary=active[j]
			if b.rival>=0: continue
			var key:=Vector2i(a.gid,b.gid)
			if meetings.has(key) or a.men[0].pos.distance_squared_to(b.men[0].pos)>26*26: continue
			if not sees(a.men[0].pos+Vector3.UP,b.men[0].pos+Vector3.UP): continue
			meetings[key]=true
			if roll.randf()<Rules.FEUD_CHANCE:
				a.rival=b.gid
				b.rival=a.gid
				break

func _rivals(g:Dictionary) -> Array:
	if g.rival<0: return []
	if g.rival>=groups.size() or groups[g.rival].gid!=g.rival:
		g.rival=-1
		return []
	var other:Dictionary = groups[g.rival]
	if not other.awake or other.men.is_empty() or other.social!="hostile" or g.social!="hostile":
		other.rival=-1
		g.rival=-1
		return []
	var out := []
	for x in other.men: out.append([-x.id,x.pos+Vector3.UP*(.65 if x.duck else 1.),true,false,Vector3.ZERO])
	return out

func _promote(g:Dictionary, lost:bool) -> void:
	if g.men.is_empty(): return
	for i in g.men.size():
		var x:Dictionary=g.men[i]
		x.leader=i==0
		x.slot=i
		x.flank=-1 if i%2 else 1
	if not lost or g.men.size()!=1 or g.original<2 or g.social!="hostile" or g.get("betrayed",false): return
	g.social=Rules.last_stand(roll.randf())
	if g.social=="hostile": return
	Brain.reset(g)
	g.mood=RUN if g.social=="flee" else CALM
	g.spot=0.0
	var survivor:Dictionary=g.men[0]
	survivor.prey=[]
	survivor.wind=0.0
	survivor.draw=0.0
	survivor.swing=0.0
	survivor.erase("hide")
	survivor.dodge_time=0.0
	if g.has("talk"): g.talk.stop()

func ground(p: Vector3) -> Vector3:
	var q := p + Vector3.UP * 1.1
	if gen.sdf(q) > -0.32: return NONE
	var y := 0.0
	while y < 2.3:
		var d := gen.sdf(q + Vector3.DOWN * y)
		if d > -0.03: break
		y += clampf(-d * 0.6, 0.05, 0.3)
	if y >= 2.3: return NONE
	var g := q + Vector3.DOWN * y
	if gen.sdf(g + Vector3.UP * 1.55) > -0.12: return NONE
	return g

## Chi ha la torcia: lo dice il numero, cosi' e' uguale sullo schermo di tutti e non viaggia in rete.
static func has_torch(id: int) -> bool:
	return hash([id, "torcia"]) % 1000 < int(Bal.RAIDER_TORCH * 1000.0)

static func beam(m: Dictionary) -> Vector3:
	return Enemies.aim_dir(m.yaw, m.pitch if absf(m.pitch) > 0.02 else -Bal.TORCH_PATH_TILT)

func as_targets() -> Array:
	var out := []
	for g in groups:
		if g.awake:
			for m in g.men: out.append([-m.id, m.pos + Vector3.UP * (.65 if m.duck else 1.0), has_torch(m.id), false, beam(m)])
	return out

func sees(a: Vector3, b: Vector3) -> bool:
	var l := a.distance_to(b)
	var t := gen.march(a, (b - a) / maxf(l, 0.01), l - 0.4)
	return t < 0.0

func _physics_process(dt: float) -> void:
	if not Net.is_host() or not Net.running: return
	_acc += dt
	if _acc >= 0.1:
		scan-=_acc
		_acc = 0.0
		if scan<=0.0:
			scan=1.0
			_rivalries()
		_index_fauna()
	# Ogni gruppo pensa dieci volte al secondo, ma non tutti nello stesso fotogramma: se no il gioco va a scatti.
	var now := []
	for i in groups.size():
		var g := groups[i]
		if not g.has("due"): g.due = (i % 6) * 0.0167
		g.due += dt
		if g.due >= 0.0999: now.append(g)
	if now.is_empty(): return
	var tg := enemies._targets()
	var ears := tg.map(func(t): return t[1])
	tg = tg + enemies.mates.as_targets()
	for g: Dictionary in now:
		var step: float = g.due
		g.due = 0.0
		if g.men.is_empty():
			if g.has("talk"):
				g.talk.stop()
				g.erase("talk")
			continue
		_group(g, step, tg)
		if not g.awake:
			if g.has("talk"): g.talk.stop()
			continue
		if not g.has("talk"): g.talk = Chiacchiere.new(_say, _hush)
		if g.get("chat_until",0.0)>Net.elapsed() or g.social=="yield": g.talk.stop()
		else: g.talk.tick(step, g, ears)

func _say(id: int, key: String, take: int, pitch: float, db: float, far: float) -> void: Net.send_effect("npc_say", [id, key, take, pitch, db, far])
func _hush(id: int) -> void: Net.send_effect("npc_hush", [id])

## Uno sparo li' vicino: smettono di chiacchierare.
func heard(p: Vector3) -> void:
	for g in groups:
		if g.awake and g.has("talk") and not g.men.is_empty() and g.men[0].pos.distance_to(p) < 45.0: g.talk.still = 6.0

func _group(g: Dictionary, dt: float, tg: Array) -> void:
	if g.men.is_empty(): return
	var near := 1e9
	for t in tg:
		for member in g.men: near=minf(near,member.pos.distance_squared_to(t[1]))
	near=sqrt(near)
	if not g.awake:
		if near > Bal.RAIDER_WAKE: return
		g.awake = true
	elif near > Bal.RAIDER_WAKE * 1.5:
		g.awake = false
		g.mood = CALM
		Brain.reset(g)
		return
	# mostri vicini?
	var beast := false
	for m in g.men:
		m.foe = {}
		var bd := 24.0*24.0
		for s in _near_fauna(m.pos):
			if not enemies.sims.has(s.id): continue
			var d:float=s.pos.distance_squared_to(m.pos)
			if d<bd and sees(m.pos+Vector3.UP*1.3,s.pos):
				bd=d
				m.foe=s
		if not m.foe.is_empty(): beast = true
	g.quiet = 0.0 if beast else g.quiet + dt
	# finiti i mostri, chi vede un esploratore decide cosa farne
	var seen := false
	var rival_contacts:=_rivals(g)
	var candidates := tg + rival_contacts if g.social in ["hostile","flee"] else []
	var talking:bool = g.get("chat_until",0.0)>Net.elapsed()
	if talking and beast: g.chat_until=0.0
	for m in g.men:
		m.prey = []
		var bd := 50.0
		for t in candidates:
			var d: float = m.pos.distance_to(t[1])
			# al buio ti vedono solo da vicino, o se finisci nel loro fascio; la tua torcia accesa ti tradisce
			var lit: bool = t[2] or g.get("spot", 0.0) > 0.0 or Enemies.in_beam(t[1], [0, m.pos + Vector3.UP * 1.3, has_torch(m.id), false, beam(m)], 40.0)
			if d < (bd if lit else minf(bd, 20.0)) and sees(m.pos + Vector3.UP * 1.5, t[1]):
				bd = d; m.prey = t; m.half = false
			elif d < (bd if lit else minf(bd, 20.0)) and Net.states.has(t[0]):
				# dietro un masso basso spunta solo la testa: mira a quella
				var up := int(Net.states[t[0]][3])
				var head: Vector3 = Net.states[t[0]][0] + Vector3.UP * (1.58 if up < 20 else 0.88)
				if up >= 40 or not sees(m.pos + Vector3.UP * 1.5, head): continue
				bd = d; m.prey = t.duplicate(); m.prey[1] = head; m.half = true
		if not m.prey.is_empty(): seen = true
	g.spot = g.get("spot", 0.0) - dt
	g.lost = 0.0 if seen else g.lost + dt
	if g.social=="flee": g.mood=RUN
	elif g.social!="hostile" or g.lost>15.0: g.mood=CALM
	if g.mood==CALM and seen and (g.quiet>.5 or near<8.0 or g.rival>=0):
		g.mood=HUNT if roll.randf()<.40 else FIGHT
	Brain.plan(self,g,dt)
	for m in g.men.duplicate():
		if not men.has(m.id): continue
		Brain.mark(m)
		if g.social in ["trade","yield","friend"] and not beast and (talking or g.social=="yield" or near<4.0):
			m.sp=0.0
			falling(m,dt)
			continue
		if vet(m):
			var was: Vector3 = m.pos
			_man(m, g, dt, tg)
			if gen.sheltered(m.pos) and not gen.sheltered(was): m.pos = was; m.erase("ro")
		else: _drop_man(m)

func _drop_man(m: Dictionary) -> void:
	men.erase(m.id)
	m.g.men.erase(m)
	_promote(m.g,false)

## Chi e' nato su una sporgenza scende subito dove si cammina. Falso: di li' non esce nessuno, va tolto.
func vet(m: Dictionary) -> bool:
	if m.has("vetted"): return true
	if not m.has("vet"):
		m.vet = nav.check(m.pos)
		m.vet_at = m.pos
		return true
	for t in enemies._targets():      # con la preda accanto non se ne va: prima si combatte
		if m.pos.distance_to(t[1]) < 4.0: return true
	var r := nav.take(m.vet)
	if r.is_empty(): return true
	m.vetted = true
	if r.ok or m.pos.distance_to(m.vet_at) > 3.0: return true
	if Pitons.npc(m):
		# La verifica può indicare una casella lontana. Non saltare attraverso un muro.
		if r.to!=NONE and Pitons.safe(self,r.to):
			if not m.has("n_ask"): _ask_way(m,r.to)
		elif not m.has("fall"):
			Pitons.escape(self,m,Vector3.FORWARD.rotated(Vector3.UP,m.yaw))
		return true
	if r.to == NONE: return enemies.director._watched(m.pos + Vector3.UP, enemies._targets())      # sotto gli occhi di qualcuno non si sparisce
	if m.has("lair"): return true      # dalle case si salta giu' quando serve
	m.fall = r.to
	return true

# ------------------------------------------------------------- muoversi

## Verso una meta anche lontana: dritto finche' si va avanti; se ci si ferma si chiede la strada e la si segue passo per passo, saltando giu' dove serve.
func go(m: Dictionary, goal: Vector3, sp: float, dt: float, push := Vector3.ZERO) -> void:
	if falling(m, dt): return
	m.n_cd = m.get("n_cd", 0.0) - dt
	if m.has("n_ask"):
		var r := nav.take(m.n_ask)
		if not r.is_empty():
			m.erase("n_ask")
			m.n_cd = 1.5 if r.ok else 4.0
			if Pitons.npc(m) and goal.distance_to(m.n_goal)>4.5:
				m.erase("n_way")
				m.n_cd=0.0
			elif r.way.is_empty(): m.erase("n_way")
			else:
				m.n_way = r.way
				m.n_i = 0
				m.n_to = m.n_goal
	if m.has("n_way"):
		if goal.distance_to(m.n_to) > 3.0 and m.n_cd <= 0.0 and not m.has("n_ask"): _ask_way(m, goal)
		if _follow(m, sp, dt): return
		m.erase("n_way")
		m.erase("n_best")
	var flat := Vector3(goal.x - m.pos.x, 0, goal.z - m.pos.z)
	if flat.length() > 0.1: _walk(m, (flat.normalized() + push).normalized() if (flat.normalized() + push).length() > 0.05 else flat.normalized(), sp, dt)
	# si avvicina? altrimenti e' uno spigolo, un muro o un salto
	var d := Nav._far(m.pos, goal)
	if not m.has("n_best") or m.n_goal2.distance_to(goal) > 3.0 or d < m.n_best - 0.4:
		m.n_best = d
		m.n_goal2 = goal
		m.n_t = 0.0
	else: m.n_t += dt
	if m.n_t > 1.0 and d > 1.2 and Pitons.npc(m):
		if Pitons.escape(self,m,flat): return
		if m.n_t > 2.8:
			m.erase("ro")
			m.erase("route")
			m.erase("hide")
			m.side = -m.side
			m.n_t = 0.0
			m.n_cd = 0.0
	if m.n_t > 0.6 and d > 1.2 and m.n_cd <= 0.0 and not m.has("n_ask"): _ask_way(m, goal)

func _ask_way(m: Dictionary, goal: Vector3) -> void:
	m.n_goal = goal
	m.n_ask = nav.ask(m.pos, goal)

## Un tratto della strada. Falso quando e' finita.
func _follow(m: Dictionary, sp: float, dt: float) -> bool:
	var left := sp * dt
	while left > 0.0:
		if m.n_i >= m.n_way.size(): return false
		var n: Array = m.n_way[m.n_i]
		var to: Vector3 = n[0]
		if Pitons.npc(m):
			if not Pitons.safe(self,to): return false
			if n[1]:
				if Pitons.mount(self,m,Pitons.prepare(self,m.pos,to)): return true
				if absf(to.y-m.pos.y)>1.7: return false
			elif m.pos.distance_squared_to(to)>1.8*1.8: return false
		if n[1]:
			m.fall = to
			m.n_i += 1
			return true
		var v := Vector3(to.x - m.pos.x, 0, to.z - m.pos.z)
		if v.length() > 2.5 or absf(to.y - m.pos.y) > 2.0: return false      # spinto fuori strada
		var fo := gen.foam_near(m.pos + Vector3.UP + v.normalized() * 0.8, 0.6) if not gen.foams.is_empty() else 0
		if fo != 0:
			Net.hit_foam(fo, 40.0 * dt)
			return true
		var k := 1.0 if v.length_squared()<0.0001 else minf(1.0, left/v.length())
		if Pitons.npc(m):
			var step: Vector3 = m.pos.lerp(to,k)
			if Pitons.crater(gen,step) or gen.sheltered(step) or gen.sdf(step+Vector3.UP*1.05)>-0.25: return false
			if ground(step)==NONE: return false
		m.pos = m.pos.lerp(to, k)      # fra due caselle il passaggio e' gia' provato
		var g := ground(m.pos)
		if g != NONE and absf(g.y - m.pos.y) < 0.6: m.pos = g
		m.sp = sp
		left -= v.length()
		if k >= 1.0: m.n_i += 1
	return true

## Un salto giu' in corso, o un gradone da salire: prima fuori dal bordo, poi in basso.
func falling(m: Dictionary, dt: float) -> bool:
	if m.has("rope_path"): return Pitons.advance(self,m,dt)
	if not m.has("fall"): return false
	var to: Vector3 = m.fall
	if not m.has("fall_v") and to.y > m.pos.y + 0.3:      # si issa: prima su, poi avanti
		m.pos.y = minf(to.y, m.pos.y + 2.4 * dt)
		return true
	var v := Vector2(to.x - m.pos.x, to.z - m.pos.z)
	var s := v.limit_length(5.0 * dt)
	m.pos.x += s.x
	m.pos.z += s.y
	if v.length() > 0.5: return true
	m.fall_v = m.get("fall_v", 1.0) + Bal.GRAVITY * dt
	m.pos.y = maxf(to.y, m.pos.y - m.fall_v * dt)
	if m.pos.y > to.y + 0.02: return true
	m.pos = to
	m.erase("fall")
	m.erase("fall_v")
	return false

## Un posto a pochi passi dove q non vede: per ricaricare e fasciarsi. NONE se non c'e'.
func _cover(m: Dictionary, q: Vector3) -> Vector3:
	var best := NONE
	var bd := 1e9
	for i in 14:
		var a: float = i * 2.4 + (m.id % 17) * 0.36
		var r := 1.8 + i * 0.6
		var g := ground(m.pos + Vector3(cos(a) * r, 0.5, sin(a) * r))
		if not Pitons.safe(self,g) or Pitons.reserved(m,g): continue
		var d: float = g.distance_to(m.pos) + maxf(0.0, m.pos.distance_to(q) - g.distance_to(q)) * 1.5      # non verso il nemico
		if d >= bd or sees(g + Vector3.UP * 1.3, q) or not sees(m.pos + Vector3.UP * 1.1, g + Vector3.UP * 1.1): continue
		bd = d
		best = g
	# dietro un masso, dalla parte opposta a chi spara
	for i: int in gen._bi.get(CaveGen.cell(m.pos), PackedInt32Array()):
		var B: Dictionary = gen.boulders[i]
		var away := Vector3(B.pos.x - q.x, 0, B.pos.z - q.z).normalized()
		var g := ground(B.pos + away * (B.r + 0.6) + Vector3.UP * 0.5)
		if not Pitons.safe(self,g) or Pitons.reserved(m,g): continue
		var d: float = g.distance_to(m.pos) * 0.8
		if d >= bd or d > 9.0 or sees(g + Vector3.UP * 1.3, q): continue
		bd = d
		best = g
	return best

## Ferito: si ripara, si ferma e si fascia. Vero se in questo istante pensa a questo.
func _mend_self(m: Dictionary, q: Vector3, eye: Vector3, dt: float) -> bool:
	if m.patch > 0.0:
		if q!=NONE and sees(eye,q):
			m.patch=0.0
			return false
		m.patch -= dt
		if m.patch <= 0.0:
			m.bands -= 1
			m.hp = minf(_full(m), m.hp + Bal.RAIDER_PATCH_HP)
			m.erase("hide")
		return true
	if m.bands <= 0 or m.hp > _full(m) * Bal.RAIDER_HURT:
		m.bare = 0.0
		return false
	if q==NONE or not sees(eye,q):
		m.patch = Bal.RAIDER_PATCH
		Net.send_effect("patch", [m.id])
		return true
	return false

static func _full(m: Dictionary) -> float:
	return m.get("max_hp",Bal.RAIDER_HP)

## Riparo o aggiramento solo se la destinazione è raggiungibile a piedi.
func _flank(m:Dictionary,q:Vector3,side:Vector3) -> Vector3:
	if m.slot==0 or m.slot%3==0: return NONE
	var now:=Net.elapsed()
	if now >= m.get("check_flank",0.0):
		m.check_flank=now+1.4
		m.flank_pos=NONE
		var forward:Vector3=(q-m.pos).normalized()
		for width:float in [4.5,2.4]:
			var p:=ground(m.pos + side*width + forward*3.0)
			if p==NONE or not Pitons.safe(self,p) or Pitons.reserved(m,p):continue
			if not sees(m.pos+Vector3.UP,p+Vector3.UP):continue
			m.flank_pos=p
			break
	return m.get("flank_pos",NONE)

func rock_for(m:Dictionary,q:Vector3) -> Dictionary:
	return BoulderCover.choose(self,m,q)

func _help(m:Dictionary,g:Dictionary,dt:float) -> void:
	m.aid-=dt
	if m.aid>0.0 or m.job not in ["medico","bardo","cuoco"]: return
	m.aid=1.0
	for ally in g.men:
		if ally.id==m.id or ally.pos.distance_squared_to(m.pos)>36.0: continue
		if not sees(m.pos+Vector3.UP,ally.pos+Vector3.UP): continue
		if m.job=="bardo" and g.mood in [FIGHT,HUNT] and ally.ward<=0.0:
			ally.ward=9.0
			ally.shell=6.0
			m.aid=15.0
			Net.send_effect("shell",[ally.id])
			return
		if m.job=="medico" and m.bands>0 and ally.hp<_full(ally)*.52:
			m.bands-=1
			ally.hp=minf(_full(ally),ally.hp+24)
			m.aid=9.0
			Net.send_effect("mend",[m.pos+Vector3.UP,ally.pos+Vector3.UP])
			return
		if m.job=="cuoco" and g.mood==CALM and g.quiet>5 and ally.hp<_full(ally)*.8 and not m.has("fed"):
			m.fed=true
			ally.hp=minf(_full(ally),ally.hp+12)
			return

func _hit_actor(id:int,amount:float,source:Vector3,kind:="bullet") -> void:
	if id<=-Mates.BASE: enemies.mates.hurt(-id,amount)
	elif id<=-BASE: hurt(-id,amount,2,source)
	elif id>0: Net.hit_player(id,kind,amount,source)

## Un colpo ha anticipo e recupero. Se il bersaglio si sposta, il colpo manca.
func _blade(m:Dictionary,target:Vector3,id:int,beast:bool,dt:float) -> void:
	var eye:Vector3=m.pos+Vector3.UP*1.2
	var reach:float=Bal.MELEE[m.wpn].get("reach",2.0)
	var delta:=target-eye
	var dist:=delta.length()
	m.yaw=lerp_angle(m.yaw,atan2(-delta.x,-delta.z),.55)
	m.sp=0.0
	if m.swing>0.0:
		m.swing-=dt
		if m.swing>0.0:return
		if m.lock_on!=id or m.beast!=beast or dist>reach+.16 or not sees(eye,target) or m.thrust.dot(delta.normalized())<.52:return
		var dmg:=Rules.damage(m,dist)
		Net.send_effect("esito_mischia",[m.id,"carne"])
		if beast:enemies._on_struck("spider",id,dmg,eye)
		else:_hit_actor(id,dmg,eye,"raider_melee")
		return
	if dist<=reach and sees(eye,target) and m.gun<=0 and m.aim>=0:
		m.swing=.32 if m.wpn=="blade" else .42
		m.lock_on=id
		m.beast=beast
		m.thrust=delta.normalized()
		m.gun=m.swing+Bal.MELEE[m.wpn].cool
		m.taglio=(int(m.get("taglio",-1))+1)%3
		Net.send_effect("swing",[m.id,eye,.86,m.taglio,m.wpn,m.swing])
	elif dist>reach*.80:
		var side:Vector3=delta.cross(Vector3.UP).normalized()*m.flank
		var goal:=target-Vector3.UP*.95
		if dist>7 and m.order=="flank":
			var flank:=_flank(m,target,side)
			if flank!=NONE: goal=flank
		go(m,goal,Bal.RAIDER_RUN*m.speed,dt)
	else:
		_walk(m,delta.cross(Vector3.UP).normalized()*m.flank,Bal.RAIDER_WALK,dt)

## Fuoco di copertura in corsa, solo se ancora ostile e con la pistola libera.
## Un colpo prima dell'aggancio, mai con le mani impegnate sulla corda.
func _cover_shot(m:Dictionary,q:Vector3) -> void:
	if m.g.social!="hostile" or m.wpn!="pistol" or m.prey.is_empty() or m.prey[0]<=0: return
	if m.gun>0.0 or m.mag<=0 or m.load>0. or m.patch>0. or m.aim<.6 or m.get("dodge_time",0.)>0.:return
	if m.get("last_cover_shot",-INF)+3.0>Net.elapsed():return
	var eye:Vector3=m.pos+Vector3.UP*1.5
	var d:=eye.distance_to(q)
	if d>22. or d<1. or not sees(eye,q) or not Brain.clear_lane(m,q):return
	m.last_cover_shot=Net.elapsed()
	m.yaw=atan2(eye.x-q.x,eye.z-q.z)
	_spend(m,1.55)
	var hit:=roll.randf()<.17*float(m.accuracy)
	_bang(m,eye,q,hit)
	if hit:_hit_actor(m.prey[0],Rules.damage(m,d),eye)

func _man(m: Dictionary, g: Dictionary, dt: float, tg: Array) -> void:
	m.gun -= dt
	m.t -= dt
	m.think -= dt
	m.shell -= dt
	if m.shell <= 0.0: m.ward = 0.0
	if m.aim<0.0: m.aim=minf(0.0,m.aim+dt)
	if falling(m, dt): return
	var urgent:bool=g.mood==RUN or (g.mood!=CALM and g.get("plan","")!="cornered" and m.hp<35.0 and m.bands<=0 and not g.men.any(func(x):return x.wpn=="staff" and x.id!=m.id))
	if urgent or g.get("plan","")=="withdraw":
		var threat:Vector3=m.prey[1] if not m.prey.is_empty() else g.get("contact",m.get("last",NONE))
		if Brain.rappel(self,m,threat,dt):return
	if Pitons.evade(self,m,dt): return
	if m.patch<=0.0 and not m.duck: _help(m,g,dt)
	var blade:bool=m.wpn in Bal.MELEE and m.wpn!="staff"
	if not m.foe.is_empty() and not enemies.sims.has(m.foe.id): m.foe={}
	if not m.prey.is_empty() and m.prey[0]<=-BASE and m.prey[0]>-Mates.BASE:
		var rival:Dictionary=men.get(-m.prey[0],{})
		if rival.is_empty() or rival.g.social!="hostile":
			m.prey=[]
			m.wind=0.0
			m.swing=0.0
			m.draw=0.0
	if m.load>0.0:
		m.load-=dt
		if m.load<=0.0: m.mag=Bal.RAIDER_MAG[m.wpn]
	var retreat:=urgent
	if retreat:
		Brain.clear_cover(m)
		m.wind=0.0
		m.draw=0.0
		m.swing=0.0
	else:
		if Brain.withdraw(self,m,dt): return
		if Brain.shelter(self,m,dt): return
		if m.wpn=="staff" and m.patch<=0.0: _shaman(m,g,dt)
	var W: Dictionary = Bal.FOE_GUNS.get(m.wpn, Bal.FOE_GUNS.pistol)
	var eye: Vector3 = m.pos + Vector3.UP * 1.5
	var dir := Vector3.ZERO
	var sp := 0.0
	var look := NONE
	var aimed: bool = not retreat and not blade and m.gun <= 0.0 and m.load <= 0.0 and m.patch <= 0.0 and m.wpn != "staff"
	var arrow: bool = m.wpn in Bal.RAIDER_ARROW
	var goal := NONE      # meta da raggiungere con giudizio; altrimenti si va solo verso dir
	if not retreat and not m.foe.is_empty() and (g.mood == CALM or m.pos.distance_to(m.foe.pos) < 9.0):
		# mutanti: spara arretrando
		var q: Vector3 = m.foe.pos
		if blade:
			_blade(m,q,m.foe.id,true,dt)
			return
		look = q
		var d := eye.distance_to(q)
		if d < 7.0: dir = m.pos - q; sp = Bal.RAIDER_WALK * 1.3
		if aimed and sees(eye, q) and Brain.clear_lane(m,q):
			_spend(m, randf_range(0.7, 1.3) if m.wpn == "pistol" else randf_range(1.2, 1.9))
			var hit:bool = randf() < m.accuracy*(Bal.RAIDER_HIT.x if d < Bal.RAIDER_NEAR else Bal.RAIDER_HIT.y)
			var bite: float = Bal.RAIDER_ARROW[m.wpn] * 1.6 if arrow else _power(W, d)
			if arrow: Net.send_effect("hex", [eye + (q - eye).normalized() * 0.6, q, 2, 0.0])
			else: _bang(m, eye, q, hit)
			if hit:
				Net.send_effect("felt", ["spider", m.foe.id, q, (q - eye).normalized(), clampf(bite / 45.0, 0.4, 1.3)])
				enemies._on_struck("spider", m.foe.id, bite, eye)
	elif g.mood != CALM:
		var T: Array = m.prey
		if not T.is_empty(): m.last = T[1]; m.who = T[0]
		elif m.get("who",0)>0 and g.mood!=RUN and g.lost<3.0 and m.order=="search":
			m.last=enemies.director.trail_to(m.who,eye,m.get("last",m.pos))
		var q: Vector3 = m.get("last", m.pos)
		var d := eye.distance_to(q)
		look = q
		var mood:int=RUN if retreat else g.mood
		var mending := mood != RUN and _mend_self(m, T[1] if not T.is_empty() else NONE, eye, dt)
		if mood==RUN:
			m.wind=0.0
			m.draw=0.0
			m.swing=0.0
		if T.is_empty(): m.swing=0.0
		if mood!=RUN and m.order=="guard" and blade and not T.is_empty() and d>4.0 and g.get("plan","") in ["guard","cornered"]:
			if mending: return
			var flank_dir:Vector3=(q-m.pos).cross(Vector3.UP).normalized()*m.flank
			var leader:Vector3=g.men[0].pos
			if leader.distance_to(m.pos)>4.5: go(m,leader,Bal.RAIDER_WALK,dt)
			else: _walk(m,flank_dir,Bal.RAIDER_WALK*.55,dt)
			return
		if blade and not T.is_empty() and mood!=RUN and not mending and not (m.hp<_full(m)*Bal.RAIDER_HURT and m.bands>0 and d>3):
			_blade(m,q,T[0],false,dt)
			return
		m.pressure=m.pressure+dt if not T.is_empty() else 0.0
		var side: Vector3 = (q - m.pos).cross(Vector3.UP).normalized() * m.side
		if m.t <= 0.0: m.t = randf_range(1.0, 2.6); m.side = -m.side
		var best: float = {"shotgun": 6.0, "staff": 14.0, "bow": 15.0, "crossbow": 16.0}.get(m.wpn, 11.0)
		# ferito o scarico, si toglie di mezzo
		var shy: bool = mood != RUN and not T.is_empty() and ((m.pressure>.7 and m.gun>.55) or m.load > 0.0 or m.hp < _full(m) * Bal.RAIDER_HURT and m.bands > 0)
		if shy and m.think<=0.0 and not m.has("cover"):
			m.think = 1.2
			var c := _cover(m, q)
			if c != NONE: m.hide = c
		elif not shy and mood!=RUN and m.load<=0 and m.patch<=0 and not m.has("cover"): m.erase("hide")
		if mending or m.get("peeking",false): sp=0.0
		elif m.order=="watch" and not T.is_empty() and not shy and mood!=RUN and d>4.0:
			dir=side
			sp=.5
		elif m.order=="guard" and T.is_empty() and not m.has("hide") and mood!=RUN:
			var lead:Vector3=g.men[0].pos
			if m.pos.distance_to(lead)>6.0:
				goal=lead
				sp=Bal.RAIDER_WALK
			else:
				dir=side
				sp=.75

		elif m.has("hide") and mood != RUN:
			goal = m.hide
			if m.pos.distance_to(goal) > 0.5: sp = Bal.RAIDER_RUN
		else: match mood:
			HUNT:
				# si accanisce: ti viene addosso e ti insegue anche quando sparisci
				if d > best or T.is_empty(): goal = q; sp = Bal.RAIDER_RUN
				else: dir = side; sp = Bal.RAIDER_WALK
			FIGHT:
				if d < best: dir = m.pos - q + side * 3.0; sp = Bal.RAIDER_WALK
				elif d > best + 9.0 or T.is_empty(): goal = q; sp = Bal.RAIDER_WALK * 1.3
				else: dir = side; sp = Bal.RAIDER_WALK * 0.7
			RUN:
				if d < 55.0:
					_cover_shot(m,q)
					# scappa dentro una galleria e la percorre; se non ha via d'uscita si volta e combatte
					var e := _way_out(m, q)
					if e != NONE: goal = e; sp = Bal.RAIDER_RUN
					elif g.social!="flee" and d < 25.0 and m.hp >= 35.0: g.mood = FIGHT
					else: dir = m.pos - q; sp = Bal.RAIDER_RUN
				look = NONE
		if m.order=="flank" and not mending and mood!=RUN and not m.has("hide") and d>best+3.0 and not T.is_empty():
			var fl:=_flank(m,q,(q-m.pos).cross(Vector3.UP).normalized()*m.flank)
			if fl!=NONE:
				goal=fl
				sp=Bal.RAIDER_RUN
		m.aim = m.aim + dt if not T.is_empty() and m.aim>=0.0 else minf(m.aim, 0.0)
		if m.wind > 0.0: sp = 0.0      # lancia da fermo
		if m.draw > 0.0:
			# arco o balestra gia' puntati: parte dove sei adesso, chi si sposta la scampa
			m.draw -= dt
			sp = 0.0
			if m.draw <= 0.0 and not T.is_empty() and sees(eye, q) and Brain.clear_lane(m,q):
				_spend(m, randf_range(0.6, 1.2))
				var a := eye + (q - eye).normalized() * 0.6
				var off := Vector3(randf_range(-1, 1), randf_range(-0.6, 0.6), randf_range(-1, 1)) * d * 0.035
				var amount:=Rules.damage(m,d)
				Net.send_effect("hex", [a, q + off + (q - a).normalized() * 6.0, 2, amount if T[0]>0 else 0.0])
				if T[0]<0 and randf()<.5*m.accuracy: _hit_actor(T[0],amount,eye)
		elif arrow and mood != RUN and m.aim > 0.6 and aimed and not T.is_empty() and d < 32.0:
			m.draw = Bal.RAIDER_DRAW
			Net.send_effect("draw", [m.id])
		elif not arrow and not T.is_empty() and mood!=RUN and m.aim>.9 and aimed and Brain.clear_lane(m,q) and sees(eye,q) and d < (W.far if m.wpn == "shotgun" else 55.0):
			_spend(m, randf_range(1.3, 2.2) if m.wpn == "pistol" else randf_range(2.2, 3.2))
			var hit:bool = randf() < m.accuracy*(Bal.RAIDER_HIT.x if d < Bal.RAIDER_NEAR else Bal.RAIDER_HIT.y)
			if m.get("half", false) and randf() > Bal.HALF_COVER: hit = false
			_bang(m, eye, q, hit)
			if hit: _hit_actor(T[0],Rules.damage(m,d),eye)
	elif _mend_self(m, NONE, eye, dt): sp = 0.0      # a cose fatte si rimette in sesto
	else:
		# nessuno in vista: pattugliano, il primo sceglie la strada e gli altri gli stanno dietro
		sp = Bal.RAIDER_WALK * 0.8
		var i:int=m.slot
		if i == 0:
			goal=Brain.route(self,m,g,dt)
			if goal==NONE: goal=Enemies.Ronda.next(enemies,m,dt,m.pos+Vector3.UP*1.2,Enemies.Ronda.FLOOR)
		else:
			goal = Brain.follow(self,m,g)
			if goal==NONE or m.pos.distance_to(goal)<.36: goal=NONE
			elif m.pos.distance_to(goal) > 6.0: sp = Bal.RAIDER_RUN * 0.8
	sp *= m.speed
	dir.y = 0.0
	m.sp = 0.0
	if goal != NONE and sp > 0.0:
		var was: Vector3 = m.pos
		go(m, goal, sp, dt)
		dir = m.pos - was
	elif sp > 0.0 and dir.length() > 0.1: _walk(m, dir.normalized(), sp, dt)
	var f: Vector3 = look - eye if look != NONE else dir
	if Vector2(f.x, f.z).length() > 0.05:
		m.yaw = lerp_angle(m.yaw, atan2(-f.x, -f.z), 0.45)
		m.pitch = atan2(f.y, Vector2(f.x, f.z).length()) if look != NONE else 0.0

## Un colpo in meno; finito il caricatore si ricarica.
func _spend(m: Dictionary, wait: float) -> void:
	m.gun = wait
	m.mag -= 1
	if m.mag > 0: return
	m.load = Bal.RAIDER_LOAD[m.wpn]
	m.think = 0.0
	Net.send_effect("reload", [m.id])

## Lo sciamano: prima un bagliore, poi l'incantesimo verso dove sei in quel momento. Fra un lancio e l'altro cura i suoi.
func _shaman(m: Dictionary, g: Dictionary, dt: float) -> void:
	var eye: Vector3 = m.pos + Vector3.UP * 1.5
	var foe: Dictionary = m.foe
	var T: Array = m.prey
	m.heal -= dt
	if m.wind > 0.0:
		m.wind -= dt
		if m.wind > 0.0: return
		var q := NONE
		if not T.is_empty(): q = T[1]
		elif not foe.is_empty(): q = foe.pos
		if q==NONE or eye.distance_to(q)>Bal.HEX_REACH+2.0 or not sees(eye,q) or not Brain.clear_lane(m,q): return
		var amount:=Rules.damage(m,eye.distance_to(q),m.spell)
		var player_target:bool=not T.is_empty() and T[0]>0
		if m.spell == 2:      # frana: tutto cio' che ha davanti
			Net.send_effect("landslide", [eye, (q - eye).normalized(),amount if player_target else 0.0])
			if not T.is_empty() and T[0]<0: _hit_actor(T[0],amount,eye)
			if T.is_empty(): enemies._on_struck("spider", foe.id, Bal.HEX_SLIDE.y * 2.0, eye)
			return
		var a := eye + (q - eye).normalized() * 0.7
		Net.send_effect("hex", [a, q + (q - a).normalized() * 3.0 if foe.is_empty() or not T.is_empty() else q, m.spell, amount if player_target else -1.0])
		if T.is_empty():
			Net.send_effect("felt",["spider",foe.id,q,(q-eye).normalized(),0.85])
			enemies._on_struck("spider", foe.id, Bal.HEX_DMG[0] * 1.6, eye)
		elif T[0]<0 and randf()<.6: _hit_actor(T[0],amount,eye)
		return
	if m.gun > 0.0 or m.aim < 0.0: return
	if m.heal <= 0.0:
		for x in g.men:
			if x.hp < _full(x) * 0.65 and (x != m or g.men.size() == 1 or m.hp < 40.0) and x.pos.distance_to(m.pos) < 12.0 and sees(eye, x.pos + Vector3.UP):
				x.hp = minf(_full(x), x.hp + Bal.HEX_HEAL)
				m.heal = 8.0 if x != m else 14.0
				m.gun = 1.2
				Net.send_effect("mend", [eye, x.pos + Vector3.UP * (1.0 if x != m else 0.2)])
				return
		# scorza su chi e' sotto tiro
		if m.get("bark", 0.0) < Net.elapsed():
			for x in g.men:
				if x.ward <= 0.0 and not x.prey.is_empty() and x.hp < _full(x) and x.pos.distance_to(m.pos) < 12.0:
					x.ward = Bal.HEX_BARK
					x.shell = 12.0
					m.bark = Net.elapsed() + 16.0
					m.gun = 1.0
					Net.send_effect("shell", [x.id])
					return
	var q: Vector3 = T[1] if g.mood != CALM and not T.is_empty() else (foe.pos if not foe.is_empty() else NONE)
	if g.mood == RUN or q == NONE or eye.distance_to(q) > Bal.HEX_REACH or not sees(eye, q): return
	m.wind = Bal.HEX_WIND
	m.gun = randf_range(Bal.HEX_COOL.x, Bal.HEX_COOL.y)
	m.spell = 2 if eye.distance_to(q) < Bal.HEX_SLIDE.x - 1.0 else int(randf() < 0.35 and not T.is_empty())
	Net.send_effect("hex_wind", [m.id, m.spell])
	if g.has("talk"): g.talk.danger(m, "lancio")

## Il bagliore in cima al bastone, prima del lancio.
func glow(id: int, spell: int) -> void:
	if not vis.has(id): return
	var l := OmniLight3D.new()
	l.light_color = Magic.MINT if spell == 1 else Color(0.80, 0.40, 0.16)
	l.light_energy = 0.0
	l.omni_range = 10.0
	l.position = Vector3(0.2, 1.9, -0.4)
	vis[id].add_child(l)
	Sfx.at("hatch", vis[id].position + Vector3.UP, 0.0, 0.6, 60.0)
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 4.0, Bal.HEX_WIND)
	tw.tween_callback(l.queue_free)

## Segni che si vedono addosso: si fascia, ricarica, tende l'arco, si copre di scorza.
func sign_of(kind: String, id: int) -> void:
	if not vis.has(id): return
	var at: Vector3 = vis[id].position + Vector3.UP * 1.2
	match kind:
		"patch": Sfx.at("break_leaf", at, 0.0, 0.7, 30.0)
		"reload": Sfx.at("reload", at, -2.0, 0.9, 35.0)
		"draw": Sfx.at("snap", at, -6.0, 0.45, 35.0)
		"shell": Sfx.at("break_wood", at, -4.0, 0.6, 40.0)
	if kind in ["reload", "draw"]: return
	game.magic._ring(at, Magic.MINT, 1.0)
	game.magic._flash(at, Magic.MINT, 1.2 if kind == "patch" else 2.2)

## Prossimo punto di una galleria che porta lontano da q, o NONE se non ce n'e'.
func _way_out(m: Dictionary, q: Vector3) -> Vector3:
	var w: PackedVector3Array = m.get("route", PackedVector3Array())
	if w.is_empty():
		if m.get("tried", 0.0) > Net.elapsed(): return NONE
		m.tried = Net.elapsed() + 2.0
		var eye: Vector3 = m.pos + Vector3.UP * 1.3
		var bs := 4.0
		for l in gen.links:
			var pts: PackedVector3Array = l.pts
			for i in pts.size():
				if absf(pts[i].y - m.pos.y) > 7.0 or pts[i].distance_squared_to(m.pos) > 900.0: continue
				for s: int in [1, -1]:
					var out := PackedVector3Array([pts[i]])
					var j := i + s
					while j >= 0 and j < pts.size() and out.size() < 9:
						if absf(pts[j].y - pts[j - s].y) > Pitons.MAX_RISE: break
						out.append(pts[j]); j += s
					if out.size() < 3: continue
					var gain: float = out[out.size() - 1].distance_to(q) - m.pos.distance_to(q) - pts[i].distance_to(m.pos) * 0.5
					# l'imbocco non deve stare addosso alla minaccia
					if pts[i].distance_to(q) < pts[i].distance_to(m.pos) * 0.8 or gain <= bs or not sees(eye, pts[i]): continue
					bs = gain; w = out
		m.ri2 = 0
		m.route = w
		if w.is_empty():
			if Pitons.escape(self,m,m.pos-q): return m.pos
			return NONE
	var k: int = m.ri2
	if Vector2(w[k].x - m.pos.x, w[k].z - m.pos.z).length() < 1.8: k += 1; m.ri2 = k
	# fermo da un po': quella via non va
	if m.pos.distance_to(m.get("at", Vector3.INF)) > 0.8: m.at = m.pos; m.at_t = Net.elapsed()
	if k >= w.size() or Net.elapsed() - m.at_t > 1.5:
		m.route = PackedVector3Array()
		m.at_t = Net.elapsed()
		return NONE
	return w[k]

## Quanto toglierebbe la nostra stessa arma, tutti i pallini a segno.
static func _power(W: Dictionary, d: float) -> float:
	return W.dmg * W.pellets * Player.falloff(W, d)

func _walk(m: Dictionary, dir: Vector3, sp: float, dt: float) -> void:
	if m.has("rope_path"): return
	var human := Pitons.npc(m)
	if human:
		var separation := Vector3.ZERO
		for other in m.g.men:
			if other.id == m.id: continue
			var sep: Vector3 = m.pos - other.pos
			if sep.length_squared() >= 1.15: continue
			sep.y=0.0
			if sep.length_squared()<0.0001: sep = Vector3.RIGHT if other.id < m.id else Vector3.LEFT
			separation += sep.normalized()*0.48
		if (dir+separation).length_squared()>0.05: dir=(dir+separation).normalized()
		dt = minf(dt,0.65/maxf(sp,0.01))
	for a: float in [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9]:
		var d := dir.rotated(Vector3.UP, a * m.side)
		var ahead:=ground(m.pos + d * 0.9)
		if ahead == NONE: continue       # guarda avanti: niente salti nel vuoto
		if human and (Pitons.crater(gen,ahead) or m.pos.y-ahead.y>0.79): continue
		var g := ground(m.pos + d * sp * dt)
		if g == NONE or g.y - m.pos.y > 0.6 or gen.water_at(g).x > 1.0: continue
		if human and (not Pitons.safe(self,g) or m.pos.y-g.y>0.72): continue
		m.pos = g
		m.sp = sp
		return
	if human:
		m.sp = 0.0
		if sp>0.75 and Pitons.escape(self,m,dir): return
	# murato dalla schiuma: la sfonda a calci
	var fo := gen.foam_near(m.pos + Vector3.UP + dir * 0.8, 1.3)
	if fo != 0: Net.hit_foam(fo, 40.0 * dt)

func _bang(m: Dictionary, eye: Vector3, q: Vector3, hit: bool) -> void:
	var W: Dictionary = Bal.FOE_GUNS[m.wpn]
	var ends := PackedVector3Array()
	var d := (q - eye).normalized()
	for i in W.pellets:
		var miss: Vector3 = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * (W.spread if hit else maxf(W.spread, 0.09))
		var e: Vector3 = (d + miss).normalized()
		var t := gen.march(eye, e, 60.0)
		ends.append(q if hit and i == 0 else eye + e * (t if t >= 0.0 else 60.0))
	Net.send_effect("shot", [eye + d * 0.8 + Vector3.DOWN * 0.15, ends, m.wpn, 0, PackedVector3Array([q]) if hit else PackedVector3Array()])

## Solo host. by: 0 = mostro, 1 = giocatore o compagno, 2 = rivale.
func hurt(id: int, dmg: float, by: int, from := Vector3.INF) -> void:
	if not men.has(id): return
	var m: Dictionary = men[id]
	if dmg<=0.0: return
	var g:Dictionary=m.g
	Brain.clear_cover(m)
	g.shock=minf(.25,g.get("shock",0.0)+minf(.10,dmg/maxf(1.0,m.max_hp)*.22))
	g.clock=0.0
	if by==1:
		if from.is_finite():
			for member in g.men: member.last=from
			g.contact=from
			g.focus=enemies.nearest_to(from)
		if g.social in ["trade","yield","friend"]:
			g.betrayed=true
			g.hold=0.0
		if g.social!="flee":g.social="hostile"
		g.chat_until=0.0
		g.mood=RUN if g.social=="flee" else FIGHT
		g.lost=0.0
	m.patch=0.0
	m.draw=0.0
	m.wind=0.0
	m.swing=0.0
	if m.ward > 0.0:
		var took := minf(m.ward, dmg)
		m.ward -= took
		dmg -= took
		if dmg <= 0.0:
			Pitons.hit(m,from)
			return
	m.hp -= dmg
	if by == 1 and from != Vector3.INF:      # anche dal buio: per un po' sanno dov'e' chi li ha colpiti, e rispondono
		g.spot = 6.0
		g.lost = 0.0
		var who := enemies.nearest_to(from)
		for x in g.men: if x.get("prey", []).is_empty(): x.last = from; x.who = who
	if m.hp > 0.0:
		Pitons.hit(m,from)
		m.gun = maxf(m.gun, Bal.RAIDER_STAGGER)      # perde la mira
		m.aim = 0.0
		m.wind = 0.0      # l'incantesimo si spezza
		var away: Vector3 = m.pos - from if from != Vector3.INF else Vector3.ZERO
		away.y = 0.0
		if away.length() > 0.05 and not m.has("fall"): _walk(m, away.normalized(), clampf(dmg * 0.012, 0.15, 0.6), 1.0)
		return
	men.erase(id)
	g.men.erase(m)
	if m.leader:
		g.shock=minf(.4,g.get("shock",0.0)+.16)
		g.hold=0.0
	_promote(g,by==1)
	Net.send_effect("raider_die", [id])
	Net.send_effect("corpse", [m.pos, Rules.COATS[Rules.JOBS.find(m.job)], look_of(m.id), m.yaw])
	var it:=Rules.loot(m,drops)
	for k:String in it.keys():      # le armi da fuoco seguono i tre gradini, migliori piu' si scende
		if Bal.FOE_GUNS.has(k):
			it.erase(k)
			it[Bal.better(k,drops.randf(),gen.level,clampf(m.pos.y/gen.halls[-1].pos.y,0.0,1.0))]=1
	if not it.is_empty(): Net.drop_items(m.pos+Vector3.UP*.1,it)

# ------------------------------------------------------------- rete e corpi

const COAT := Body.FOE

func packet(c: Vector3) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var near := []
	for g in groups:
		if not g.awake: continue
		for m in g.men:
			var d: float = m.pos.distance_squared_to(c)
			if d < 90.0 * 90.0: near.append([d, m])
	near.sort_custom(func(a, b): return a[0] < b[0])
	for x in near:      # Enemies divide in pacchetti da 38
		var m: Dictionary = x[1]
		var flags:=Rules.pack(m) | (int(m.duck)<<21) | (int(m.has("rope_path"))<<22)
		if m.g.men.size()<=1: flags=flags & ~128
		out.append_array([m.id, m.pos.x, m.pos.y, m.pos.z, m.yaw, m.pitch, m.sp, flags])
	return out

func see(a: PackedFloat32Array) -> void:
	var id := int(a[0])
	var state:=Rules.unpack(int(a[7]))
	var duck:bool=bool(int(a[7]) & (1<<21))
	var s := [Vector3(a[1], a[2], a[3]), a[4], a[5], Player.M.LADDER if int(a[7]) & (1<<22) else (20 if duck else 0), has_torch(id), state.wpn, 100.0, 0, PackedVector3Array(), a[6], Vector3.BACK]
	if not vis.has(id):
		var v := Avatar.new()
		v.ext = s
		v.position = s[0]
		add_child(v)
		v.setup(id, Rules.COATS[Rules.JOBS.find(state.job)], "", look_of(id))
		vis[id] = v
	var avatar:Avatar=vis[id]
	avatar.set_meta("duck",duck)
	avatar.set_meta("social",state.social)
	avatar.set_meta("job",state.job)
	avatar.set_meta("leader",state.leader)
	avatar.set_meta("level",state.level)
	avatar.ext=s
	Icons.update(avatar,state.social,state.leader)
	avatar.apply(s)
	_seen[id] = 0.0

## Uno dei quattro popoli, uguale per tutti i giocatori.
static func look_of(id: int) -> int:
	return id % Body.NAMES.size()

func gone(id: int) -> void:
	if vis.has(id):
		Sfx.hush("r%d" % id)
		vis[id].queue_free()
		vis.erase(id)
		_seen.erase(id)

func _process(dt: float) -> void:
	for id in _seen.keys():
		Sfx.follow("r%d" % id, vis[id].position + Vector3.UP * 1.5)
		_seen[id] += dt
		if _seen[id] > 1.0: gone(id)
