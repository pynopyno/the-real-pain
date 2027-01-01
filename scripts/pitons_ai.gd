extends RefCounted
## Solo esploratori. Le sonde per crateri e corde restano sul thread principale.
const NONE := Vector3.INF
const UP_SPEED := 3.65
const DOWN_SPEED := 6.8
const RAPID_SPEED := 9.2
const MAX_RISE := 7.5
const RADIAL := [Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3.FORWARD]

static func npc(m: Dictionary) -> bool:
	return m.has("g") and m.has("wpn")

## Ogni cratere è indicizzato una volta, comprese le celle adiacenti al bordo.
static func crater(gen, p: Vector3) -> bool:
	if not gen.has_meta("npc_rims"):
		var index := {}
		for h in gen.hides:
			if h.get("solid", 0) != -1: continue
			var reach: float = h.r + 0.32
			var lo := CaveGen.cell(h.pos - Vector3(reach, 9.0, reach))
			var hi := CaveGen.cell(h.pos + Vector3(reach, 0.55, reach))
			for x in range(lo.x, hi.x+1):
				for y in range(lo.y, hi.y+1):
					for z in range(lo.z, hi.z+1):
						var key := Vector3i(x, y, z)
						if not index.has(key): index[key] = []
						index[key].append(h)
		gen.set_meta("npc_rims", index)
	var table: Dictionary = gen.get_meta("npc_rims")
	for h in table.get(CaveGen.cell(p), []):
		var v: Vector3 = p - h.pos
		if v.y >= -9.0 and v.y <= 0.55 and Vector2(v.x,v.z).length() < h.r + 0.32: return true
	return false

static func safe(r, p: Vector3) -> bool:
	return p.is_finite() and not crater(r.gen, p) and r.gen.water_at(p).x <= 0.6 and not r.gen.sheltered(p) and r.gen.in_cove(p) < 0

## Rifiuta un fondo isolato anche se la testa ci sta. Una galleria stretta ha due uscite opposte.
static func spawn_ok(r, p: Vector3) -> bool:
	if not safe(r,p) or r.gen.normal(p,0.22).y < 0.66: return false
	var count := 0
	var mask := 0
	for i in RADIAL.size():
		var a: Vector3 = r.ground(p + RADIAL[i]*0.64)
		if a == NONE or absf(a.y-p.y)>0.56 or not safe(r,a): continue
		var b: Vector3 = r.ground(a + RADIAL[i]*0.85)
		if b == NONE or absf(b.y-a.y)>0.60 or not safe(r,b): continue
		count += 1
		mask |= 1 << i
	return count >= 3 or (mask & 5)==5 or (mask & 10)==10

static func hit(m: Dictionary, source: Vector3) -> void:
	if m.has("rope_path") or m.has("fall"): return
	m.side = -m.side
	m.dodge_at = source if source.is_finite() else m.pos + Vector3(sin(m.yaw),0,cos(m.yaw))
	m.dodge_time = 0.84 + 0.07 * (m.id % 5)
	m.erase("hide")
	m.erase("n_way")
	m.erase("n_best")
	m.think = 0.0

## Riparo riservato per un compagno, non un mucchio di dieci persone dietro lo stesso masso.
static func reserved(m: Dictionary, p: Vector3) -> bool:
	for ally in m.g.men:
		if ally.id == m.id: continue
		if ally.get("hide", ally.pos).distance_squared_to(p) < 1.05: return true
	return false

static func evade(r, m: Dictionary, dt: float) -> bool:
	if m.get("dodge_time",0.0) <= 0.0: return false
	m.dodge_time -= dt
	var q: Vector3 = m.dodge_at
	if m.think <= 0.0:
		m.think = 1.1
		var cover: Vector3 = r._cover(m,q)
		if cover.is_finite(): m.hide = cover
	if m.has("hide"):
		if m.pos.distance_to(m.hide) > 0.45: r.go(m,m.hide,Bal.RAIDER_RUN,dt)
		else: m.sp = 0.0
	else:
		var away: Vector3 = m.pos-q
		away.y = 0.0
		away = away.normalized() if away.length_squared()>0.01 else Vector3.FORWARD
		var dir: Vector3 = (away*0.42 + away.cross(Vector3.UP)*m.side).normalized()
		r._walk(m,dir,Bal.RAIDER_RUN,dt)
	return true

## Spazio per piedi, torace e testa lungo tutta la traiettoria, comprese nuove schiume.
static func body_clear(r, p: Vector3) -> bool:
	return r.gen.sdf(p + Vector3.UP*0.30)<-0.14 and r.gen.sdf(p+Vector3.UP*0.91)<-0.29 and r.gen.sdf(p+Vector3.UP*1.52)<-0.18 and not r.gen.sheltered(p)

static func clear_path(r, a: Vector3, b: Vector3) -> bool:
	var steps:=maxi(1,ceili(a.distance_to(b)/0.28))
	for i in range(1,steps+1):
		if not body_clear(r,a.lerp(b,float(i)/steps)): return false
	return true

## Un segmento verticale e uno sopra il ciglio. Appoggio alto verificato sulla roccia viva.
static func prepare(r, a: Vector3, b: Vector3, shaft:=false) -> Dictionary:
	if not safe(r,b) or absf(a.y-b.y)>(Bal.ROPE_LENGTH-1.0 if shaft else MAX_RISE) or absf(a.y-b.y)<0.85: return {}
	var up := b.y > a.y
	var top := b if up else a
	var low := a if up else b
	var lip := Vector3(low.x,top.y+0.40,low.z)
	if Vector2(top.x-low.x,top.z-low.z).length() > 4.7: return {}
	var head := top + Vector3.UP*0.40
	if not clear_path(r,low,lip) or not clear_path(r,lip,head) or not clear_path(r,head,top): return {}
	# Risalendo si fissa il gancio nella parete sotto il ciglio, col tiro libero.
	var tip := lip + Vector3.DOWN*0.64
	var across := Vector3(top.x-low.x,0,top.z-low.z)
	if across.length() < 0.20: return {}
	var reach: float = r.gen.march_rock(tip,across.normalized(),across.length()+0.20)
	if reach < 0.14 or reach > across.length()+0.2: return {}
	var anchor := tip + across.normalized()*reach
	if r.gen.sdf(anchor-across.normalized()*0.16) > 0.02: return {}
	if anchor.distance_to(low+Vector3.UP)>Bal.ROPE_LENGTH: return {}
	var path := [lip,head,top] if up else [head,lip,low]
	var speed := UP_SPEED if up else DOWN_SPEED
	return {"anchor":anchor,"path":path,"speed":speed,"seconds":(low.distance_to(lip)+lip.distance_to(head)+0.4)/speed+0.32}

static func mount(r, m: Dictionary, plan: Dictionary, urgent:=false) -> bool:
	if plan.is_empty() or m.has("rope_path") or m.has("fall"): return false
	m.rope_path = plan.path.duplicate()
	var jump:bool=urgent and plan.path[-1].y<m.pos.y
	m.rope_speed = RAPID_SPEED if jump else plan.speed
	var duration:float=(plan.seconds-.32)*plan.speed/m.rope_speed+.32
	m.yaw=atan2(m.pos.x-plan.anchor.x,m.pos.z-plan.anchor.z)
	m.rope_base = m.pos
	m.crossing = {"at":m.pos,"to":m.rope_path[-1]}
	m.rope_delay = 0.09 if jump else 0.16
	m.duck=false
	m.erase("cover")
	m.erase("peeking")
	m.sp = 0.0
	m.erase("n_way")
	m.erase("n_best")
	m.erase("route")
	m.erase("ro")
	m.erase("hide")
	if Net.running: Net.send_effect("npc_piton",[m.id,plan.anchor,duration])
	return true

## Ricerca limitata solo quando il percorso a piedi è bloccato o c'è una fuga in verticale.
static func escape(r, m: Dictionary, dir: Vector3) -> bool:
	if m.has("rope_path") or m.has("fall") or m.get("pit_again",0.0)>Net.elapsed(): return false
	m.pit_again = Net.elapsed() + 1.8 + (m.id%7)*0.09
	dir.y = 0.0
	dir = dir.normalized() if dir.length_squared()>0.04 else Vector3.FORWARD
	for theta: float in [0.0,0.74,-0.74,1.42,-1.42]:
		var aim := dir.rotated(Vector3.UP,theta*m.side)
		for dist: float in [1.6,2.7,4.0]:
			var stem: Vector3 = m.pos + aim*dist
			# Prima una via in discesa, poi una cengia sopra l'ostacolo.
			var ridge: Vector3 = r.ground(stem)
			if ridge!=NONE and absf(ridge.y-m.pos.y)<0.55: continue
			for h: float in [0.55,7.8,4.8,2.8]:
				var probe := stem + Vector3.UP*h
				if r.gen.sdf(probe)>-0.30: continue
				var depth: float = r.gen.march(probe,Vector3.DOWN,8.0 if h < 1.0 else h-0.56)
				if depth<0.0: continue
				var land: Vector3 = r.ground(probe+Vector3.DOWN*(depth-0.28))
				if land==NONE or not spawn_ok(r,land) or reserved(m,land): continue
				if mount(r,m,prepare(r,m.pos,land),m.g.get("mood",-1)==Raiders.RUN or m.get("order","")=="withdraw"): return true
	return false

static func advance(r, m: Dictionary, dt: float) -> bool:
	if not m.has("rope_path"): return false
	if m.rope_delay > 0.0:
		m.rope_delay -= dt
		return true
	m.sp=m.rope_speed
	var step: float = m.rope_speed*dt
	while step>0.0 and not m.rope_path.is_empty():
		var dest: Vector3 = m.rope_path[0]
		var next: Vector3 = m.pos.move_toward(dest,step)
		if not clear_path(r,m.pos,next):
			# Schiuma nel percorso: resta appeso e la rompe.
			var foam: int = r.gen.foam_near(next+Vector3.UP,1.45)
			if foam!=0:
				Net.hit_foam(foam,40.0*dt)
				return true
			# Geometria mutata, ripiega lungo la traiettoria già percorsa.
			var back: Array = m.get("rope_back",[])
			m.rope_path = back.duplicate()
			m.erase("rope_back")
			if back.is_empty(): m.rope_path=[m.rope_base]
			return true
		if not m.has("rope_back"): m.rope_back=[]
		m.rope_back.push_front(m.pos)
		step -= minf(step,m.pos.distance_to(dest))
		m.pos = next
		if m.pos.is_equal_approx(dest): m.rope_path.pop_front()
	if m.rope_path.is_empty():
		for k in ["rope_path","rope_back","rope_speed","rope_delay","rope_base"]: m.erase(k)
		m.n_cd = 0.0
	return true

## Corda transitoria. Nessun oggetto raccoglibile e nessun consumo di risorse della partita.
static func draw(r, id: int, anchor: Vector3, seconds: float) -> void:
	if not r.vis.has(id): return
	var v: Node3D = r.vis[id]
	var holder := Node3D.new()
	v.add_child(holder)
	holder.top_level = true
	holder.global_transform = Transform3D.IDENTITY
	var pin:=Node3D.new()
	holder.add_child(pin)
	ViewModel.build_piton(pin)
	var n: Vector3 = r.gen.normal(anchor,0.16)
	pin.position = anchor+n*0.04
	pin.basis = Basis(Quaternion(Vector3.UP,n))
	pin.scale = Vector3.ONE*1.5
	var rope := MeshInstance3D.new()
	holder.add_child(rope)
	rope.mesh = ViewModel.cyl(0.018,0.018,1.0)
	rope.material_override = ViewModel.mat(Color(0.61,0.37,0.15))
	var point:=pin.position+n*0.13
	var tw:=holder.create_tween()
	tw.tween_method(func(_t: float):
		var start:=v.global_position + Vector3.UP*0.99
		var delta:=start-point
		if delta.length()<0.01: return
		rope.position = (start+point)*0.5
		rope.basis = Basis(Quaternion(Vector3.UP,delta.normalized()))
		rope.scale = Vector3(1,delta.length(),1)
	,0.0,1.0,seconds)
	tw.tween_callback(holder.queue_free)
