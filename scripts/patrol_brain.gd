extends RefCounted
## Decisioni di squadra sull'host. Ogni membro conserva il proprio controllo di vista.
## Un ordine dura almeno un breve intervallo, salvo colpi, resa o perdita del capo.
const NONE := Vector3.INF
const SWITCH := 2.4
const RETREAT := 5.0
const Pitons=preload("res://scripts/pitons_ai.gd")

static func pressure(g:Dictionary) -> float:
	var loss:=1.0-float(g.men.size())/maxi(1,g.original)
	var harm:=0.0
	var wounded:=0
	for m in g.men:
		var ratio:=clampf(m.hp/maxf(m.max_hp,1.0),0,1)
		harm+=1.0-ratio
		if ratio<.45: wounded+=1
	var count:=maxf(1.0,g.men.size())
	return clampf(.54*loss+.48*harm/count+.18*wounded/count+float(g.get("shock",0.0)),0,1)

static func clear_cover(m:Dictionary) -> void:
	m.duck=false
	for k in ["cover","hide","peeking","conceal","hold_for","seek_for","slot_aim"]: m.erase(k)

static func reset(g:Dictionary) -> void:
	for m in g.men:
		clear_cover(m)
		m.order="free"
		m.erase("flank_pos")
		m.check_flank=0.0
		m.swing=0.0
		m.draw=0.0
		m.wind=0.0
		m.patch=0.0
	g.anchor=0
	g.watch=[]
	g.plan="free"
	g.erase("rally")
	g.erase("exit_line")
	g.erase("exit_check")
	g.erase("contact")
	g.clock=0.0

## Dietro il reparto, non verso la minaccia. Verificare appoggio, visibilità e pendenza.
static func retreat_point(r,g:Dictionary,q:Vector3) -> Vector3:
	var root:Vector3=g.men[0].pos
	var away:=root-q
	away.y=0
	if away.length_squared()<.01: away=Vector3.BACK
	away=away.normalized()
	var best:=NONE
	var high:=1.6
	for angle:float in [0.0,.62,-.62,1.16,-1.16]:
		var dir:=away.rotated(Vector3.UP,angle)
		var prev:=root
		for i in range(1,9):
			var p:Vector3=r.ground(prev+dir*.94)
			if not Pitons.safe(r,p) or absf(p.y-prev.y)>.62 or not r.sees(prev+Vector3.UP,p+Vector3.UP): break
			prev=p
			var gain:=p.distance_to(q)-root.distance_to(q)
			if gain<1.6: continue
			var score:=gain+(3.0 if not r.sees(p+Vector3.UP*1.35,q) else 0.0)
			if score>high:
				high=score
				best=p
	return best

## Il caposquadra comunica solo contatti visti. Chi non vede può muoversi ma non sparare.
static func plan(r,g:Dictionary,dt:float) -> void:
	g.shock=maxf(0.0,g.get("shock",0.0)-dt*.035)
	g.clock=g.get("clock",0.0)-dt
	g.turn=g.get("turn",0.0)-dt
	g.hold=g.get("hold",0.0)-dt
	if g.social!="hostile" or g.mood not in [Raiders.HUNT,Raiders.FIGHT]:
		if g.get("plan","free")!="free": reset(g)
		return
	var observed:=[]
	var ready:=[]
	var lowest:=INF
	for m in g.men:
		if m.prey.is_empty(): continue
		var distance:float=m.pos.distance_to(m.prey[1])
		if distance<lowest:
			lowest=distance
			observed=m.prey
		if m.wpn in Bal.MELEE or m.hp<m.max_hp*.38 or m.load>0.0 or m.gun>.55 or m.patch>0.0 or m.get("dodge_time",0.0)>0.0 or m.has("rope_path"): continue
		if r.sees(m.pos+Vector3.UP*1.5,m.prey[1]) and clear_lane(m,m.prey[1]): ready.append(m.id)
	if not observed.is_empty():
		g.contact=observed[1]
		g.focus=observed[0]
		for m in g.men:
			if m.prey.is_empty():
				m.last=g.contact
				m.who=g.focus
	if not g.has("contact"): return
	if g.clock>0 and (g.get("anchor",0)==0 or g.anchor in ready): return
	g.clock=.45
	var morale:=pressure(g)
	g.strain=morale
	var previous:String=g.get("plan","free")
	var order:="advance"
	if g.hold>0 and previous in ["withdraw","cornered"]:
		order=previous
	elif morale>=.46 and g.men.size()>=2 and g.lost<4:
		var line:=escape_line(r,g,g.men[0].pos,g.contact)
		var rally:Vector3=line.low if not line.is_empty() else retreat_point(r,g,g.contact)
		g.rally=rally
		g.hold=RETREAT
		order="withdraw" if rally!=NONE else "cornered"
		# Una sola richiesta di tregua possibile per una banda messa al muro.
		if order=="cornered" and g.focus>0 and not g.get("betrayed",false) and not g.get("asked",false) and morale>.66:
			g.asked=true
			if r.roll.randf()<.45:
				g.social="yield"
				g.mood=Raiders.CALM
				reset(g)
				for m in g.men:
					m.prey=[]
					m.dodge_time=0.0
				return
	elif g.lost>1.0: order="search"
	elif morale>.28: order="guard"
	# Una vedetta per nucleo da cinque sulle spedizioni grandi. Rotazione sul recupero.
	var before:Array=g.get("watch",[])
	var watch:=[]
	var count:=ceili(g.men.size()/5.0) if g.men.size()>=8 else 1
	for i in count:
		var team:=[]
		for x in g.men:
			if (count==1 or floori(x.slot/5.0)==i) and x.id in ready: team.append(x.id)
		if team.is_empty(): continue
		var chosen:int=team[0]
		for id in team:
			if (id in before)==(g.turn>0.0):
				chosen=id
				break
		watch.append(chosen)
	g.watch=watch
	g.anchor=watch[0] if not watch.is_empty() else 0
	if g.turn<=0.0: g.turn=SWITCH
	g.plan=order
	for m in g.men:
		if order!=previous: clear_cover(m)
		if order=="withdraw":
			m.order="watch" if m.id in watch else "withdraw"
		elif order=="cornered": m.order="guard"
		elif order=="search": m.order="search" if m.slot<2 else "guard"
		elif m.id in watch: m.order="watch"
		elif order=="guard" or m.job in ["medico","sciamano"]: m.order="guard"
		elif g.anchor!=0 and m.slot%3!=0: m.order="flank"
		else: m.order="advance"

## Evita di scaricare un colpo attraverso un compagno che attraversa la linea.
static func clear_lane(m:Dictionary,q:Vector3) -> bool:
	var a:Vector3=m.pos+Vector3.UP*1.5
	for x in m.g.men:
		if x.id==m.id: continue
		var center:Vector3=x.pos+Vector3.UP*(.68 if x.get("duck",false) else 1.14)
		var b:=Geometry3D.get_closest_point_to_segment(center,a,q)
		if b.distance_squared_to(center)<.55*.55: return false
	return true

static func withdraw(r,m:Dictionary,dt:float) -> bool:
	if m.get("order","")!="withdraw" or not m.g.get("rally",NONE).is_finite(): return false
	m.wind=0.0
	m.draw=0.0
	m.swing=0.0
	var dest:Vector3=m.g.rally
	if dest.y<m.pos.y-2.0:
		# La verticale è stata scartata. Non inseguire un punto sotto i piedi.
		var away:Vector3=m.pos-m.g.contact
		away.y=0.
		if away.length_squared()>.01:r._walk(m,away.normalized(),Bal.RAIDER_RUN*m.speed,dt)
		return true
	var side:Vector3=(dest-m.g.contact).cross(Vector3.UP).normalized()*m.flank
	var p:Vector3=r.ground(dest+side*(.78+.38*(m.slot%4)))
	if Pitons.safe(r,p) and absf(p.y-dest.y)<.8: dest=p
	if m.pos.distance_to(dest)<1.1:
		m.order="guard"
		return false
	var was:Vector3=m.pos
	r.go(m,dest,Bal.RAIDER_RUN*m.speed,dt)
	var step:Vector3=m.pos-was
	if step.length_squared()>.001: m.yaw=lerp_angle(m.yaw,atan2(-step.x,-step.z),.45)
	return true

## Riparo a due posizioni. Prima si raggiunge la pietra, poi si spara soltanto
## dopo essersi alzati/spostati e avere verificato di nuovo la visuale.
static func shelter(r,m:Dictionary,dt:float) -> bool:
	var g:Dictionary=m.g
	if g.mood not in [Raiders.FIGHT,Raiders.HUNT] or g.social!="hostile" or m.order=="withdraw":
		if m.has("cover"): clear_cover(m)
		return false
	if not g.has("contact") or g.lost>2.8 or (m.wpn in Bal.MELEE and m.wpn!="staff"):
		if m.has("cover"): clear_cover(m)
		return false
	var q:Vector3=m.prey[1] if not m.prey.is_empty() else g.contact
	if m.pos.distance_squared_to(q)<12.25:
		clear_cover(m)
		return false
	if not m.has("cover"):
		if m.think>0.0 or m.draw>0.0 or m.wind>0.0 or m.patch>0.0: return false
		if m.order!="guard" and m.load<=0 and m.gun<.65 and m.hp>m.max_hp*.55: return false
		m.think=1.1 + (m.id%3)*.14
		var b:Dictionary=r.rock_for(m,q)
		if b.is_empty(): return false
		m.cover=b
		m.hide=b.hide
		m.seek_for=3.0
		m.hold_for=.35
		m.peeking=false
		m.slot_aim=q
	var c:Dictionary=m.cover
	if q.distance_squared_to(m.slot_aim)>3.0*3.0 or g.lost>2.3:
		clear_cover(m)
		return false
	if m.peeking and (m.load>0.0 or (m.gun>.55 and m.draw<=0 and m.wind<=0)):
		m.peeking=false
		m.hold_for=.5
		m.seek_for=2.3
	var dest:Vector3=c.peek if m.peeking else c.hide
	m.duck=false
	if m.pos.distance_to(dest)>.38:
		m.seek_for-=dt
		if m.seek_for<0:
			clear_cover(m)
			m.think=.8
			return false
		r.go(m,dest,Bal.RAIDER_RUN*m.speed,dt)
		return true
	m.sp=0.
	if m.peeking:
		m.seek_for-=dt
		if m.seek_for<0 or (m.prey.is_empty() and m.seek_for<1.6):
			clear_cover(m)
			return false
		if m.prey.is_empty(): return true
		return false
	m.duck=c.low
	var eye:Vector3=m.pos+Vector3.UP*(.83 if c.low else 1.5)
	if r.sees(eye,q):
		clear_cover(m)
		return false
	m.hold_for-=dt
	if r._mend_self(m,q,eye,dt) or m.load>0.0 or m.gun>.18 or m.hold_for>0.0: return true
	m.duck=false
	m.peeking=true
	m.seek_for=2.6
	return true

## In colonna si segue la traccia effettiva del compagno. Un appiglio valido
## viene provato a turno. Se è occupato si aspetta poco e si cerca un'alternativa.
static func mark(m:Dictionary) -> void:
	if m.has("rope_path") or m.has("fall"): return
	if not m.has("track"): m.track=[]
	if m.track.is_empty() or m.pos.distance_squared_to(m.track[0])>1.0:
		m.track.push_front(m.pos)
		if m.track.size()>9: m.track.pop_back()

static func follow(r,m:Dictionary,g:Dictionary) -> Vector3:
	var i:int=m.slot
	var prev:Dictionary=g.men[i-1]
	if prev.has("rope_path") and prev.has("crossing") and prev.pos.distance_to(prev.rope_base)>2.3:
		if m.pos.distance_to(prev.rope_base)>.48: return prev.rope_base
		if Pitons.mount(r,m,Pitons.prepare(r,m.pos,prev.crossing.to,true)): return m.pos
	if prev.has("rope_path") or prev.has("fall"):
		return prev.get("rope_base",prev.pos) if m.pos.distance_to(prev.get("rope_base",prev.pos))>1.4 else NONE
	if absf(m.pos.y-prev.pos.y)>.9 and prev.has("crossing") and prev.crossing.to.distance_to(prev.pos)<9.0:
		var from:Vector3=prev.crossing.at
		var to:Vector3=prev.crossing.to
		if m.pos.distance_to(from)>.48: return from
		if Pitons.mount(r,m,Pitons.prepare(r,m.pos,to,true)): return m.pos
	# I sottogruppi seguono un apripista diverso per non puntare tutti allo stesso punto.
	var first:=floori(i/5.0)*5 if g.men.size()>=8 else 0
	if i==first: first=maxi(0,first-5)
	var a:Dictionary=g.men[first]
	var back := -Enemies.aim_dir(a.yaw,0.0)
	var right := Vector3.RIGHT.rotated(Vector3.UP,a.yaw)
	var wide:Vector3=a.pos+back*(1.85*ceilf((i-first)*.5))+right*m.flank*(1.6 if i!=first+5 else .65)
	var dest:Vector3=r.ground(wide)
	if Pitons.safe(r,dest) and absf(dest.y-a.pos.y)<.9 and absf(dest.y-m.pos.y)<1.5 and r.sees(a.pos+Vector3.UP,dest+Vector3.UP) and r.sees(m.pos+Vector3.UP,dest+Vector3.UP):
		return dest
	if m.pos.distance_to(prev.pos)<1.55: return NONE
	var tr:Array=prev.get("track",[])
	if tr.size()>1:
		for j in range(1,tr.size()):
			if m.pos.distance_squared_to(tr[j])>.7 and r.sees(m.pos+Vector3.UP,tr[j]+Vector3.UP): return tr[j]
	return prev.pos

static func route(r,m:Dictionary,g:Dictionary,dt:float) -> Vector3:
	if g.men.size()<8: return NONE
	if g.get("travel",false)==false:
		g.travel=true
		var priority:=-INF
		for link in r.gen.links:
			if link.kind=="fiume": continue
			var pts:PackedVector3Array=link.pts
			if pts.size()<3: continue
			for i in pts.size():
				var d:float=m.pos.distance_to(pts[i])
				if d>17.0 or not r.sees(m.pos+Vector3.UP,pts[i]): continue
				var jump:=0
				for sign_dir:int in [1,-1]:
					if i+sign_dir>=0 and i+sign_dir<pts.size() and absf(pts[i+sign_dir].y-pts[i].y)>3.0: jump=sign_dir
				var score:float=(10.0 if jump!=0 else 8.0 if link.kind=="buco" else 0.0)-d
				if score<=priority: continue
				priority=score
				g.path=pts
				g.index=i
				g.dir=jump if jump!=0 else (1 if i<pts.size()*.5 else -1)
				g.stall=0.0
	if not g.has("path"): return NONE
	# La testa aspetta la coda su un passaggio verticale, con scadenza.
	if g.get("pause_left",0.0)>0.0:
		g.pause_left-=dt
		if g.men.any(func(x):return x.has("rope_path") or x.pos.distance_squared_to(m.pos)>225.0): return m.pos
		g.pause_left=0.0
	g.stall+=dt
	if g.has("line"):
		if g.stall<19.0: return passage(r,m,g)
		g.erase("line")
	var idx:int=g.index
	if g.stall>10 or idx<0 or idx>=g.path.size():
		g.erase("path")
		return NONE
	var q:Vector3=g.path[idx]
	if r.gen.sheltered(q) or q.distance_to(r.gen.start_pos)<65:
		g.erase("path")
		return NONE
	var nxt:int=idx+g.dir
	if nxt>=0 and nxt<g.path.size() and absf(q.y-g.path[nxt].y)>7.5 and g.get("attempt",-1)!=idx:
		g.attempt=idx
		var up:bool=q.y<g.path[nxt].y
		var passage_points:=shaft(r,g.path[nxt] if up else q,q if up else g.path[nxt],m.pos)
		if not passage_points.is_empty():
			g.line={"start":passage_points.low if up else passage_points.high,"end":passage_points.high if up else passage_points.low}
			return passage(r,m,g)
	var d:float=r.gen.march(q,Vector3.DOWN,12.0)
	if d<0:
		g.index+=g.dir
		return NONE
	var floor_at:Vector3=r.ground(q+Vector3.DOWN*(d-.3))
	if not Pitons.safe(r,floor_at) or m.pos.distance_to(floor_at)<1.25:
		g.index+=g.dir
		g.stall=0.0
		return NONE
	if absf(floor_at.y-m.pos.y)>.9 and Vector2(floor_at.x-m.pos.x,floor_at.z-m.pos.z).length()<4.6 and not m.has("rope_path"):
		if Pitons.mount(r,m,Pitons.prepare(r,m.pos,floor_at)):
			g.pause_left=minf(12.,g.men.size()*.8)
			return m.pos
	return floor_at


## Al pozzo si usa la corda intera, solo se fondo, ciglio e ancoraggio sono verificabili.
static func shaft(r,lip:Vector3,bottom:Vector3,origin:Vector3) -> Dictionary:
	if absf(lip.y-bottom.y)>Bal.ROPE_LENGTH or lip.y-bottom.y<6.0:return {}
	var low:Vector3=r.ground(r.gen.drop(bottom,8.0)+Vector3.UP*.3)
	if not Pitons.safe(r,low) or absf(low.y-bottom.y)>7.0: return {}
	var along:=origin-lip
	along.y=0.0
	along=along.normalized() if along.length_squared()>.01 else Vector3.RIGHT
	for i in 12:
		var dir:=along.rotated(Vector3.UP,i*TAU/12.0)
		for radius:float in [3.15,3.8,4.4]:
			var top:Vector3=r.ground(lip+dir*radius-Vector3.UP*.95)
			if not Pitons.safe(r,top) or absf(top.y-lip.y)>2.7 or not Pitons.spawn_ok(r,top): continue
			if not Pitons.prepare(r,top,low,true).is_empty(): return {"high":top,"low":low}
	return {}

static func passage(r,m:Dictionary,g:Dictionary) -> Vector3:
	var t:Dictionary=g.line
	var origin:Vector3=t.start
	var dest:Vector3=t.end
	if m.pos.distance_to(dest)<1.55:
		g.erase("line")
		g.pause_left=clampf(float(g.men.size())*1.65,7.0,28.0)
		g.index+=g.dir*2
		g.stall=0.0
		return m.pos
	if m.pos.distance_to(origin)>.48: return origin
	if Pitons.mount(r,m,Pitons.prepare(r,m.pos,dest,true)):return m.pos
	g.erase("line")
	g.erase("path")
	return NONE


## In fuga si cerca prima un pozzo vicino o un salto oltre la cengia.
## La decisione è comune. La verifica del punto di aggancio è individuale.
static func reachable(r,from:Vector3,to:Vector3) -> bool:
	if from.distance_squared_to(to)>8.0*8.0 or absf(from.y-to.y)>2.0: return false
	var steps:=maxi(1,ceili(from.distance_to(to)/.52))
	var prev:=from
	for i in range(1,steps+1):
		var p:Vector3=r.ground(from.lerp(to,float(i)/steps))
		if not Pitons.safe(r,p) or absf(p.y-prev.y)>.58 or not Pitons.body_clear(r,p): return false
		prev=p
	return absf(prev.y-to.y)<.45

static func good_exit(r,high:Vector3,low:Vector3,q:Vector3) -> bool:
	if high.y-low.y<2.1 or q.y<low.y+1.6: return false
	if low.distance_to(q)<high.distance_to(q)+.7: return false
	return Pitons.spawn_ok(r,low)

static func escape_line(r,g:Dictionary,origin:Vector3,q:Vector3) -> Dictionary:
	if not (r is Raiders) or not q.is_finite(): return {}
	var now:=Net.elapsed()
	if g.has("exit_line"):
		var t:Dictionary=g.exit_line
		if t.until>now and q.y>t.low.y+1.6 and t.low.distance_to(q)>t.high.distance_to(q):
			return t
		g.erase("exit_line")
	if g.get("exit_check",0.)>now: return {}
	g.exit_check=now+1.1
	# Indice costruito una volta per piano solo alla prima fuga.
	if not r.gen.has_meta("npc_shaft_heads"):
		var bins:={}
		for link in r.gen.links:
			if link.kind!="buco": continue
			var pts:PackedVector3Array=link.pts
			for i in range(1,pts.size()):
				var a:=pts[i-1]
				var b:=pts[i]
				if absf(a.y-b.y)<6.0 or Vector2(a.x-b.x,a.z-b.z).length()>1.5:continue
				var head:=a if a.y>b.y else b
				var foot:=b if a.y>b.y else a
				var cell:=CaveGen.cell(head)
				if not bins.has(cell):bins[cell]=[]
				bins[cell].append([head,foot])
		r.gen.set_meta("npc_shaft_heads",bins)
	var index:Dictionary=r.gen.get_meta("npc_shaft_heads")
	var key:=CaveGen.cell(origin)
	for dx in range(-1,2):
		for dy in range(-1,2):
			for dz in range(-1,2):
				for pair in index.get(key+Vector3i(dx,dy,dz),[]):
					if origin.distance_squared_to(pair[0])>13.*13. or absf(origin.y-pair[0].y)>4.7: continue
					var points:=shaft(r,pair[0],pair[1],origin)
					if points.is_empty() or points.high.distance_to(q)<origin.distance_to(q)-.9: continue
					if not good_exit(r,points.high,points.low,q) or not reachable(r,origin,points.high): continue
					points.until=now+5.+.6*g.men.size()
					g.exit_line=points
					return points
	# Una cengia può anche non appartenere al grafo dei pozzi.
	var away:=origin-q
	away.y=0.
	if away.length_squared()<.04: return {}
	away=away.normalized()
	for angle:float in [0.,.65,-.65,1.3,-1.3]:
		for reach:float in [2.,3.2,4.4]:
			var p:=origin+away.rotated(Vector3.UP,angle)*reach+Vector3.UP*.5
			if r.gen.sdf(p)>-.32:continue
			var depth:float=r.gen.march(p,Vector3.DOWN,Bal.ROPE_LENGTH)
			if depth<2.6:continue
			var land:Vector3=r.ground(p-Vector3.UP*(depth-.24))
			if not land.is_finite() or not good_exit(r,origin,land,q) or Pitons.prepare(r,origin,land,true).is_empty(): continue
			g.exit_line={"high":origin,"low":land,"until":now+5.+.6*g.men.size()}
			return g.exit_line
	return {}

## La retroguardia scende per ultima. Non fermare la fuga per una schivata
## ogni volta che arriva un proiettile. Le corde normali mantengono la loro velocità.
static func rappel(r,m:Dictionary,q:Vector3,dt:float) -> bool:
	var g:Dictionary=m.g
	if m.get("skip_exit",0.)>Net.elapsed():return false
	var line:=escape_line(r,g,m.pos,q)
	if line.is_empty():return false
	var edge:Vector3=line.high
	var landing:Vector3=line.low
	if m.pos.distance_squared_to(edge)>100. or absf(m.pos.y-edge.y)>2.0:return false
	if m.get("order","")=="watch":
		for x in g.men:
			if x.id!=m.id and x.order=="withdraw" and not x.has("rope_path") and x.pos.distance_squared_to(edge)<100. and x.get("skip_exit",0.)<=Net.elapsed():
				return false
	var d:float=m.pos.distance_to(edge)
	if m.get("run_edge",NONE)!=edge:
		if not reachable(r,m.pos,edge):
			m.skip_exit=Net.elapsed()+1.3
			return false
		m.run_edge=edge
		m.run_for=0.
		m.erase("n_way")
	if d>.36:
		m.run_for+=dt
		if m.run_for>3.0:
			m.erase("run_edge")
			m.skip_exit=Net.elapsed()+2.
			return false
	if d>.36:r._cover_shot(m,q)
	clear_cover(m)
	m.dodge_time=0.
	m.swing=0.
	m.wind=0.
	m.draw=0.
	m.patch=0.
	if d>.36:
		r.go(m,edge,minf(Bal.RAIDER_RUN*m.speed,d/maxf(.01,dt)),dt)
		return true
	for x in g.men:
		if x.has("rope_path") and x.rope_base.distance_to(edge)<1. and x.pos.y>edge.y-2.1:
			m.sp=0.
			return true
	# Ultimo mezzo passo fino al punto di ancoraggio, senza teletrasporto.
	var plan:=Pitons.prepare(r,edge,landing,true)
	if not plan.is_empty() and d>.005:
		if not Pitons.clear_path(r,m.pos,edge):return false
		plan.path.push_front(edge)
		plan.seconds+=d/float(plan.speed)
	if not plan.is_empty() and good_exit(r,m.pos,landing,q) and Pitons.mount(r,m,plan,true):
		m.erase("run_edge")
		return true
	m.skip_exit=Net.elapsed()+1.3
	m.erase("run_edge")
	return false
