extends Node
## godot --headless --path . -- --script=res://tests/pitons_ai.gd
var main
var dev
var failed:=0
const Pitons=preload("res://scripts/pitons_ai.gd")
class Step extends RefCounted:
	var hides:=[]
	var blocked:=false
	func sdf(p: Vector3)->float:
		# Piano y=0 e mensola alta 3m che inizia ad x=0.8.
		var d:=maxf(-p.y,minf(p.x-0.8,3.0-p.y))
		return maxf(d,p.y-3.85) if blocked else d
	func march_rock(p:Vector3,d:Vector3,l:float)->float:
		var t:=0.0
		while t<l:
			if sdf(p+t*d)>-0.02: return t
			t+=0.02
		return -1.0
	func march(p:Vector3,d:Vector3,l:float)->float: return march_rock(p,d,l)
	func water_at(_p:Vector3)->Vector4:return Vector4.ZERO
	func normal(_p:Vector3,_e:float)->Vector3:return Vector3.UP
	func sheltered(_p:Vector3)->bool:return false
	func in_cove(_p:Vector3)->int:return -1
	func foam_near(_p:Vector3,_r:float)->int:return 0
class Rig extends RefCounted:
	var gen:=Step.new()
	func ground(p:Vector3)->Vector3:
		var y:=3.0 if p.x>=0.8 else 0.0
		return Vector3(p.x,y,p.z) if absf(p.y-y)<0.7 else Vector3.INF
func check(cond:bool,msg:String)->void:
	if not cond:
		failed+=1
		printerr("FALLITO ",msg)
func _ready():
	var r:=Rig.new()
	var m:={"id":10005,"pos":Vector3.ZERO,"side":1.0,"yaw":0.0,"wpn":"staff","g":{"men":[]}}
	check(Pitons.spawn_ok(r,Vector3.ZERO),"piano")
	check(Pitons.escape(r,m,Vector3.RIGHT),"scelta del picchetto")
	var peak:=0.0
	for i in 40:
		var prev:Vector3=m.pos
		if not Pitons.advance(r,m,0.1): break
		peak=maxf(peak,m.pos.y)
		check(prev.distance_to(m.pos)<=0.366,"nessun teletrasporto")
		check(Pitons.body_clear(r,m.pos),"nessuna compenetrazione")
	check(peak>3.0 and absf(m.pos.y-3.0)<0.01 and not m.has("rope_path"),"sulla mensola")
	# Venti membri, un solo passaggio autorizzato per volta.
	var party={"men":[m]}
	m.slot=0
	m.yaw=0.
	m.flank=1
	var queue_ok:=true
	for i in range(1,20):
		var member={"id":10005+i,"pos":Vector3.ZERO,"slot":i,"side":1.0,"flank":1,"yaw":0.0}
		party.men.append(member)
		Raiders.Brain.follow(r,member,party)
		queue_ok=queue_ok and member.has("rope_path")
		for tick in 35:
			if not Pitons.advance(r,member,.1):break
		queue_ok=queue_ok and member.pos.distance_to(m.pos)<.01 and not member.has("rope_path")
	check(queue_ok,"colonna di 20, appiglio verificato da ogni scalatore")
	print("colonna di 20 sulla mensola di 3 m = ",queue_ok)
	var down:=Pitons.prepare(r,m.pos,Vector3.ZERO)
	check(Pitons.mount(r,m,down),"secondo picchetto")
	for i in 40:
		if not Pitons.advance(r,m,0.1): break
	check(m.pos.distance_to(Vector3.ZERO)<0.01,"discesa")
	r.gen.blocked=true
	check(Pitons.prepare(r,Vector3.ZERO,Vector3(1.6,3,0)).is_empty(),"soffitto")
	r.gen.remove_meta("npc_rims")
	r.gen.hides=[{"solid":-1,"pos":Vector3.UP*5.0,"r":2.5}]
	check(not Pitons.spawn_ok(r,Vector3.ZERO),"fondo del cratere")
	check(not Pitons.npc({"id":3}),"zombie")
	Pitons.hit(m,Vector3.BACK*6)
	check(m.side==-1.0 and m.dodge_time>0.8,"reazione")
	var body:=Node3D.new()
	add_child(body)
	body.position=Vector3(10,0,-12)
	var pin_at:=Vector3(8,3,-10)
	Pitons.draw({"vis":{10005:body},"gen":r.gen},10005,pin_at,0.2)
	check(body.get_child(0).get_child(0).global_position.distance_to(pin_at)<0.08,"posizione del picchetto in mondo")
	body.queue_free()
	var walk:=Raiders.new()
	walk.gen=CaveGen.new(1031,1,0.2)
	var craters:=0
	var usable:=0
	var sample:=Vector3.INF
	for h in walk.gen.hides:
		if h.solid!=-1:continue
		craters+=1
		check(not Pitons.spawn_ok(walk,h.pos),"bordo reale")
	for h in walk.gen.halls:
		var floor_at:=walk.ground(walk.gen.drop(h.pos,65)+Vector3.UP*0.3)
		if Pitons.spawn_ok(walk,floor_at):
			usable+=1
			sample=floor_at
	check(craters>0 and usable>0,"controlli su livello reale")
	if sample.is_finite():
		m.pos=sample
		m.side=1.0
		m.dodge_time=0.0
		m.sp=0.0
		Pitons.hit(m,sample+Vector3.BACK*6)
		for frame in 5:
			if walk.falling(m,0.1): continue
			Pitons.evade(walk,m,0.1)
		check(sample.distance_to(m.pos)>0.1,"evita il secondo colpo su terreno reale")
	print("pitons crateri=",craters," hall utili=",usable," FALLITI ",failed)
	walk.free()
	get_tree().quit(0 if failed==0 else 1)
