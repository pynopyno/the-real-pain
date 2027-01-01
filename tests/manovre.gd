extends Node
## Scenari controllati. 20 NPC, due tiratori per nucleo, compagni e bersaglio in vista.
const Brain=preload("res://scripts/patrol_brain.gd")
const Rules=preload("res://scripts/squad_rules.gd")
var main
var dev
var failed:=0
class FlatCave extends RefCounted:
	var blocked:=false
	var hides:=[]
	func sheltered(_p:Vector3)->bool:return false
	func in_cove(_p:Vector3)->int:return -1
	func water_at(_p:Vector3)->Vector4:return Vector4.ZERO
class Rig extends RefCounted:
	var gen:=FlatCave.new()
	var roll:=RandomNumberGenerator.new()
	func ground(p:Vector3)->Vector3:
		if gen.blocked:return Vector3.INF
		return Vector3(p.x,0,p.z)
	func sees(_a:Vector3,_b:Vector3)->bool:return true
func check(t:bool,msg:String)->void:
	if not t: failed+=1
	print("OK " if t else "FAIL ",msg)
func _ready():
	var r:=Rig.new()
	var g:={"social":"hostile","men":[],"original":20,"mood":Raiders.FIGHT,"lost":0.0}
	var q:=Vector3(0,1,-9)
	for i in 20:
		var x:={"id":10000+i,"slot":i,"pos":Vector3((i-10)*1.8,0,0),"wpn":"pistol" if i%5<2 else "axe",
			"job":"veterano" if i%5<2 else "guerriero","hp":100.0,"max_hp":100.0,"g":g,"load":0.0,"patch":0.0,"gun":0.0,
			"prey":[1,q,true,false,Vector3.ZERO],"wind":0.0,"draw":0.0,"flank":1,"swing":0.0,"order":"free"}
		g.men.append(x)
	Brain.plan(r,g,.1)
	check(g.watch.size()==4 and g.plan=="advance","20 persone in quattro nuclei, quattro vedette")
	var prev:Array=g.watch.duplicate()
	Brain.plan(r,g,2.6)
	check(prev.all(func(id):return id not in g.watch),"alternanza dei tiratori")
	var shooter:Dictionary=g.men[10]
	var ally:Dictionary=g.men[11]
	var feet:Vector3=ally.pos
	ally.pos=Vector3(0,0,-3)
	check(not Brain.clear_lane(shooter,q),"niente fuoco attraverso un compagno")
	ally.pos=feet
	check(Brain.clear_lane(shooter,q),"linea libera dopo il passaggio")
	for member in g.men: member.prey=[]
	g.lost=2.0
	Brain.plan(r,g,1.0)
	check(g.plan=="search" and g.men.filter(func(m):return m.order=="search").size()==2,"due esploratori all'ultimo contatto")
	g.lost=0.0
	g.men.resize(9)
	for m in g.men:
		m.hp=44.0
		m.prey=[1,q,true,false,Vector3.ZERO]
	Brain.plan(r,g,1.0)
	check(g.plan=="withdraw" and g.rally.is_finite() and g.rally.distance_to(q)>g.men[0].pos.distance_to(q) and g.watch.size()==2,"ritirata con retroguardia, nove superstiti")
	g.hold=0.0
	g.betrayed=true
	r.gen.blocked=true
	Brain.plan(r,g,1.0)
	check(g.plan=="cornered" and g.social=="hostile" and not g.rally.is_finite(),"in trappola dopo un tradimento")
	g.betrayed=false
	g.hold=0.0
	for i in 100:
		r.roll.seed=i
		if r.roll.randf()<.45:
			r.roll.seed=i
			break
	Brain.plan(r,g,1.0)
	check(g.social=="yield" and g.men.all(func(x):return x.prey.is_empty() and x.wind<=0 and x.swing<=0),"resa interrompe tutti gli attacchi")
	g.men.clear()
	print("MANOVRE FALLITI ",failed)
	get_tree().quit(int(failed>0))
