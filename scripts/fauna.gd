extends RefCounted
## Bestiario (0.51, modelli e comportamenti di Codex): otto specie nel budget dei ragni, aspetto in fauna_view.gd. Simulazione host. Il direttore conserva un solo budget di popolazione.
const Ronda := preload("res://scripts/ronda.gd")
enum { BASE, BGE, RECLUSE, CHUP, ROACH, LIZARD, ENTITY, CREATURE, FRIEND }
const NAMES := ["Ragno","BGE Spider","Recluse Spider","Chupcabra","Roach","Lizard Monster","Backroom Entity","Creature","Monster"]
const WEIGHTS := [12,7,6,10,20,15,8,7,15]
const SKILLS := ["","spit","web","","","spell","","",""]
const SPAN := [1.,2.05,2.25,1.65,1.42,1.9,2.72,2.5,2.85]
const HEIGHT := [0.,.32,.30,.60,.50,.44,.76,.93,1.425]
const HEALTH := [0.,0.,0.,50.,100.,44.,130.,165.,180.]      ## Lizard: un ottavo di prima (committente, 0.62)
const SPEED := [0.,0.,0.,5.2,5.7,4.,3.7,2.9,1.35]
const BITE := [0.,0.,0.,5.,3.5,16.,12.,16.,0.]
const REACH := [0.,0.,0.,1.5,1.55,1.9,1.98,2.1,1.78]
const ROOM := [0.,0.,0.,.75,.95,.85,1.15,1.1,.6]      ## mezzo ingombro: due corpi non stanno mai uno dentro l'altro
const HOLD := 8.0
const LOOT := {"sea_meat":1,"ichor":1}
const HUNTERS := [BASE,CHUP,ROACH,LIZARD]      ## chi puo' stare in un'ondata: gli altri scappano, vivono nell'acqua o aspettano un rumore
var bag := []
var water := []
var cooldown := {}
var last := {}
var moving := {}
var noise_at := Vector3.INF
var heard := 0.0

## I modelli non stanno nel repository: senza, restano i ragni di sempre con saliva e ragnatele.
static func ready() -> bool: return ResourceLoader.exists("res://assets/bestiario/8.res")

## Le ondate vengono a cercare i giocatori: chi non caccia resta nel mazzo per le tane.
func draw(hunting := false) -> int:
	if not ready(): return BASE
	if bag.is_empty() or hunting and not bag.any(func(k): return k in HUNTERS):
		for k in WEIGHTS.size():
			for j in WEIGHTS[k]: bag.append(k)
		bag.shuffle()
	if hunting:
		for i in range(bag.size() - 1, -1, -1):
			if bag[i] in HUNTERS: return bag.pop_at(i)
	return bag.pop_back()

func survey(gen, lair: int) -> void:
	for lake in gen.lakes:
		for j in 18:
			var a := j * 2.4
			var p:Vector3 = lake.pos + Vector3(cos(a),0,sin(a))*lake.r*(.28+.055*(j%10))
			_water_point(gen,p,lair)
	for r in gen.rivers:
		for j in range(1,r.pts.size()-1,6): _water_point(gen,r.pts[j],lair)
	water.shuffle()

func _water_point(gen,p:Vector3,lair:int) -> void:
	if gen.sheltered(p) or gen.off_top(p)<60.0: return
	if lair>=0 and p.distance_to(gen.halls[lair].pos)<gen.halls[lair].r+4.:return
	if gen.water_at(p-Vector3.UP*.15).x>0 and gen.sdf(p+Vector3.UP*.4)<-.7:
		water.append(p)

func floor_at(gen,p:Vector3,h:float,dist:float) -> Vector3:
	var t:float=gen.march(p,Vector3.DOWN,dist)
	if t<0. or t>dist:return Vector3.INF
	var f:=p+Vector3.DOWN*t
	var q:=f+Vector3.UP*h
	if gen.normal(f,.45).y<.56 or gen.sdf(q)>-minf(.34,h*.6) or gen.sdf(q+Vector3.UP*(h*.62))>-.22:return Vector3.INF
	if gen.water_at(f).x>.48 or gen.in_cove(q)>=0:return Vector3.INF
	return q

func assign(s:Dictionary,gen,k:int) -> void:
	var p:Vector3=s.pos
	if k in [ENTITY,CREATURE]:
		var best:=62.0 if s.nest.has("wild") else INF
		var idx:=-1
		for i in water.size():
			var d:=p.distance_to(water[i])
			if d<best:idx=i;best=d
		if idx>=0:
			var at:Vector3=water.pop_at(idx)
			s.pos=at+Vector3.UP*.27
			s.surface=at.y
		else:
			k=[CHUP,ROACH,FRIEND].pick_random()
	if k in [CHUP,LIZARD,FRIEND]:
		var center:Vector3=p+s.up*1.35
		var found:=Vector3.INF
		for j in 12:
			var v:=center+Vector3(cos(j*2.4),0,sin(j*2.4))*(.4*j)
			if gen.sdf(v)>-.35:continue
			found=floor_at(gen,v,HEIGHT[k],65.)
			if found!=Vector3.INF and not gen.sheltered(found):break
			found=Vector3.INF
		if found==Vector3.INF:k=ROACH
		else:s.pos=found
	if k==ROACH:
		var takeoff:Vector3=p+s.up*.76
		s.pos=takeoff if gen.sdf(takeoff)<-.40 else p
		s.evade=0.
		s.dodge=Vector3.ZERO
		s.tracked=0.
		s.tracker=0
	s.species=k
	s.skill=SKILLS[k]
	if k==BASE and not ready():
		var trick:=randf()
		s.skill="web" if trick<.2 else ("spit" if trick<.4 else "")
	s.armor=200.0 if k==CREATURE else 0.
	s.origin=s.pos
	s.victim=0
	s.grab=0.
	s.memory=0.
	if k>=CHUP:
		s.size=0 if k==CHUP else (1 if k in [ROACH,ENTITY] else 2)
		s.hp=Bal.SPIDER_SIZES[s.size].hp if k in [CHUP,ROACH] else HEALTH[k]
		s.hov=HEIGHT[k]
		s.up=Vector3.UP
	elif k!=BASE:
		s.hov=HEIGHT[k]*Bal.SPIDER_SIZES[s.size].scale

func damage(s:Dictionary,dmg:float) -> bool:
	if s.get("armor",0.)>0.:
		s.armor=maxf(0.,s.armor-dmg)
		return s.armor<=0.
	s.hp-=dmg
	return false

func listen(dt:float,tg:Array) -> void:
	heard-=dt
	for id in cooldown.keys():
		cooldown[id]-=dt
		if cooldown[id]<=0.:cooldown.erase(id)
	for t in tg:
		var id:int=t[0]
		moving[id]=last.has(id) and last[id].distance_squared_to(t[1])>.0001
		last[id]=t[1]

func release(s:Dictionary) -> void:
	if s.get("victim",0)!=0:
		Net.send_effect("friend_free",[s.id,s.victim])
		s.victim=0
		s.grab=0.
		s.cool=4.

func steer(s:Dictionary,tg:Array,dt:float,e) -> void:
	s.evade-=dt
	if s.evade>0.:return
	var who:=0
	var axis:=Vector3.ZERO
	for t in tg:
		if t[0]<=0 or t.size()<6 or (not Bal.WEAPONS.has(t[5]) and not Bal.RUNES.has(t[5]) and t[5]!="staff"):continue
		var eye:Vector3=t[1]+Vector3.UP*.55
		var r:Vector3=s.pos-eye
		if r.length_squared()>45.*45. or r.dot(t[4])<=0.:continue
		if r.cross(t[4]).length()<.58+r.length()*.023 and e.raiders.sees(eye,s.pos):
			who=t[0];axis=t[4];break
	if who==0 or who!=s.tracker:s.tracked=0.
	s.tracker=who
	if who==0:return
	s.tracked+=dt
	if s.tracked<1.9999:return
	s.tracked=0.
	s.evade=.78
	s.side=-s.side
	s.dodge=(axis.cross(Vector3.UP).normalized()*s.side+axis*.38+Vector3.UP*.24).normalized()
	Net.send_effect("roach_turn",[s.id,s.side])

static func room_of(s:Dictionary) -> float:
	var k:int=s.get("species",0)
	return ROOM[k] if k>=CHUP else Bal.SPIDER_SIZES[s.size].scale*.45

## Quanto due corpi si entrano dentro, il peggiore fra i vicini: 0 se c'e' spazio.
func squeeze(s:Dictionary,p:Vector3,near:Array) -> float:
	var worst:=0.
	for o:Dictionary in near:worst=maxf(worst,room_of(s)+room_of(o)-p.distance_to(o.pos))
	return worst

func neighbours(e,s:Dictionary) -> Array:
	var out:=[]
	for r in e._roll:
		var o:Dictionary=r[1]
		if o!=s and e.sims.has(o.id) and s.pos.distance_squared_to(o.pos)<9.:out.append(o)
	return out

## Il punto q, se quella specie ci puo' stare: INF altrimenti.
func place(e,s:Dictionary,q:Vector3) -> Vector3:
	var k:int=s.species
	if k==ROACH:return q if e.gen.sdf(q)<=-.39 else Vector3.INF
	if k in [ENTITY,CREATURE]:
		q.y=s.surface
		if e.gen.water_at(q-Vector3.UP*.24).x<=0.:return Vector3.INF
		q.y+=.27
		return q if e.gen.sdf(q)<=-.46 else Vector3.INF
	var from:Vector3=s.pos
	q=floor_at(e.gen,q+Vector3.UP*.48,s.hov,s.hov+1.25)
	return q if q!=Vector3.INF and absf(q.y-from.y)<=.68 else Vector3.INF

## Chi e' troppo stretto si scosta, anche mentre morde o aspetta.
func apart(e,s:Dictionary,dt:float,near:Array) -> void:
	var push:=Vector3.ZERO
	for o:Dictionary in near:
		var v:Vector3=s.pos-o.pos
		var over:=room_of(s)+room_of(o)-v.length()
		if over<=0.:continue
		if s.species!=ROACH:v.y=0.
		if v.length()<.05:v=Vector3(cos(s.id*2.4),.3*sin(s.id*1.7) if s.species==ROACH else 0.,sin(s.id*2.4))
		push+=v.normalized()*over
	if push.length()<.02:return
	for angle:float in [0.,.8,-.8,1.6,-1.6]:
		var q:=place(e,s,s.pos+push.normalized().rotated(Vector3.UP,angle)*minf(push.length(),dt*3.2))
		if q==Vector3.INF:continue
		s.pos=q
		return

func step(e,s:Dictionary,dt:float,tg:Array) -> void:
	var k:int=s.species
	var near:=neighbours(e,s)
	if s.victim==0 and not near.is_empty():apart(e,s,dt,near)
	var p:Vector3=s.pos
	if s.victim!=0:
		s.grab-=dt
		if s.grab<=0. or not Net.players.has(s.victim) or Net.players[s.victim].status!="cave":release(s)
		return
	if k==ROACH:steer(s,tg,dt,e)
	var angry:bool=s.get("angry",0.)>0.
	var best:=INF if k==CHUP and s.met else (Bal.ANGRY_SENSE if angry else (45. if k==ROACH else 32.))
	var prey:=[]
	var goal:Vector3=s.origin
	s.memory-=dt
	if s.quit>0.:
		s.quit-=dt
		s.memory=0.
		if s.quit<=0.:s.met=false;s.lost=0.;s.chase=0.
	for t in tg:
		if s.quit>0.:break
		var d:=p.distance_to(t[1])
		if k==CHUP and t[0]<0 and s.met:continue
		if k==FRIEND and (t[0]<=0 or cooldown.has(t[0]) or (d>REACH[k] and (d>17. or not moving.get(t[0],false)))):continue
		if d<best:prey=t;best=d
	s.st=0
	var pace:=1.0
	var roam:=false
	if prey.is_empty():s.see=false
	if not prey.is_empty():
		goal=prey[1]
		s.see=e.raiders.sees(p,goal)
		s.met=true
		s.st=2
		if k==FRIEND:
			s.memory=3.;s.heard=goal
		if not s.see and prey[0]>0 and k!=FRIEND:
			s.look=s.get("look",0.)-dt
			if s.look<=0.:
				s.wp=e.director.trail_to(prey[0],p,goal)
				s.look=.42
			goal=s.get("wp",goal)
	elif s.nest.has("way") and (s.quit>0. or s.age>40. and not s.met):
		# in ondata, e ha rinunciato o non ha trovato nessuno: rifa' la strada al contrario, e il direttore lo toglie quando nessuno lo vede
		s.look=s.get("look",0.)-dt
		if s.look<=0.:
			s.look=.4
			s.wp=e.director.way_back(s,s.nest,p)
		goal=s.get("wp",goal)
	elif k==FRIEND and s.quit<=0. and heard>0. and noise_at.distance_to(p)<28.:goal=noise_at
	elif k==FRIEND and s.quit<=0. and s.memory>0.:goal=s.heard
	elif s.nest.has("wild") and s.quit<=0.:goal=s.nest.pos
	else:
		# nessuna preda: gira, a terra, in volo o nel suo specchio d'acqua
		roam=true
		pace=.7 if s.quit>0. else (.8 if k==FRIEND else Bal.ROAM_PACE)
		goal=Ronda.next(e,s,dt,p+Vector3.UP*(.35 if k!=ROACH else 0.),Ronda.AIR if k==ROACH else (Ronda.WATER if k in [ENTITY,CREATURE] else Ronda.FLOOR))
		if goal==Vector3.INF:return
	# preda che non si raggiunge (in parete, o sulla riva): gira li' attorno invece di aspettarla fermo
	s.loaf=s.get("loaf",0.)-dt
	if s.loaf>0. and s.st==2 and best>REACH[k]:
		var turn:Vector3=Ronda.next(e,s,dt,p+Vector3.UP*.35,Ronda.WATER if k in [ENTITY,CREATURE] else Ronda.FLOOR)
		if turn!=Vector3.INF:goal=turn;roam=true;pace=.6
	# in acqua non puo' inseguire chi lo colpisce dalla riva: si allontana invece di restare a farsi colpire
	if k in [ENTITY,CREATURE] and angry and not prey.is_empty() and best>7.:goal=p+(p-prey[1])
	# in ondata, finche' non vede la preda segue la strada come i ragni, invece di puntare dritto contro la roccia
	if s.nest.has("way") and s.quit<=0. and k in [CHUP,ROACH,LIZARD] and (prey.is_empty() or not s.see) and not (s.age>40. and not s.met):
		s.track=s.get("track",0.)-dt
		if s.track<=0.:
			s.track=.4
			s.road=e.director.way_on(s,s.nest,p)
		goal=s.get("road",goal)
	# nessuno insegue per sempre, come i ragni (Enemies._weary): seminato, o dopo troppo tempo, lascia perdere. Ferirlo lo rianima
	if s.met and s.quit<=0.:
		s.chase+=dt
		s.lost=0. if s.see else s.lost+dt
		if s.lost>Bal.SPIDER_LOST or s.chase>s.grit:s.quit=1e9 if s.nest.has("wild") else Bal.SPIDER_REST
	# il lizard si ferma a lanciare, sempre coi piedi a terra
	if k==LIZARD and s.quit<=0. and not prey.is_empty() and prey[0]>0 and e._shoot(s,prey,best,dt):return
	var dodging:bool=k==ROACH and s.evade>0.
	if not dodging and not prey.is_empty() and best<REACH[k] and s.see:
		if s.cool>0.:return
		var id:int=prey[0]
		s.cool=1.65 if k!=CREATURE else 2.15
		if k==FRIEND:
			s.victim=id;s.grab=HOLD
			cooldown[id]=HOLD+4.
			Net.send_effect("friend_hold",[s.id,id])
			return
		Net.send_effect("spider_bite",[s.id,(goal-p).normalized()])
		if id<=-Mates.BASE:e.mates.hurt(-id,BITE[k])
		elif id<0:e.raiders.hurt(-id,BITE[k],0)
		else:Net.hit_player(id,"fauna_"+str(k),BITE[k],p)
		return
	if not dodging and goal.distance_to(p)<.25:
		s.erase("ro")
		if s.st==2:s.loaf=3.
		return
	var v:=goal-p
	if k==ROACH:
		if dodging:v=s.dodge
		else:v.y+=.23+sin(s.t*3.)*.28
	else:v.y=0.
	if s.st==2 and not roam and k!=ROACH and v.length()<.6:s.loaf=3.      # le sta proprio sotto
	if v.length()<.05:return
	var stride:=minf(v.length(),dt*(10. if dodging else SPEED[k]*pace))
	var tight:=squeeze(s,p,near) if not near.is_empty() else -1.
	for angle:float in [0.,.74,-.74,1.38,-1.38]:
		var dir:=v.normalized().rotated(Vector3.UP,angle*s.side)
		var q:=place(e,s,p+dir*stride)
		if q==Vector3.INF:continue
		if tight>-1. and squeeze(s,q,near)>maxf(0.,tight):continue      # non si entra addosso a un altro
		s.pos=q
		return
	if s.st==2 and not roam:s.loaf=3.
	if roam:s.erase("ro");s.ro_t=.3;s.head=-v.normalized()
	if dodging:s.dodge=-s.dodge

