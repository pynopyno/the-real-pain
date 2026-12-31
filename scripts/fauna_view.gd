extends RefCounted
const F=preload("res://scripts/fauna.gd")
const IRIS=["f6af83","bbff39","6ae6ff","ff542e","ffba45","9c7fff","f7fbff","5dffbc","aec7d2"]
const DYE=["ffffff","be9a73","cbb7ac","b99582","afc3b9","a2a687","a6b0bd","b2c5bd","d7e6eb"]
const RATES=[1.,2.15,2.4,1.9,.42,1.3,1.12,1.58,.69]
const FLAP=11.4      ## battiti d'ala al secondo
const STRIDE=1.5     ## Lizard: strada di un ciclo di corsa, in unita' del modello
static var materials:Dictionary={}
static var models:Dictionary={}

static func bind(v:Dictionary,k:int) -> void:
	var n:MeshInstance3D=v.n
	if not models.has(k):
		models[k]=load("res://assets/bestiario/%d.res"%k)
		var m:=ShaderMaterial.new()
		m.shader=preload("res://shaders/fauna.gdshader")
		if k!=8:m.set_shader_parameter("skin",load("res://assets/bestiario/%d.%s"%[k,"jpg" if k in [1,5,7] else "png"]))
		m.set_shader_parameter("species",k)
		m.set_shader_parameter("iris",Color(IRIS[k]))
		m.set_shader_parameter("pigment",Color(DYE[k]))
		materials[k]=m
	n.mesh=models[k]
	n.material_override=materials[k]
	v.species=k
	v.scale=F.SPAN[k]*(Bal.SPIDER_SIZES[v.size].scale if k<=2 else 1.)
	n.scale=Vector3.ONE*v.scale
	v.phase=randf()
	v.lunge=0.
	v.reach=0.
	v.bank=0.
	v.walk=0.
	v.pace=0.
	v.flap=randf()
	v.voice=randf_range(1.,9.)
	v.old_frame=-1
	v.wings=[]
	v.shell=k==7
	if k==4:
		for sign_ in [-1,1]:
			var hinge:=Node3D.new()
			n.add_child(hinge)
			hinge.position=Vector3(sign_*.094,.24,.055)
			var wing:=MeshInstance3D.new()
			var shape:=SphereMesh.new()
			shape.radial_segments=12;shape.rings=5
			wing.mesh=shape
			wing.position=Vector3(sign_*.29,0,-.16)
			wing.rotation.y=sign_*.49
			wing.scale=Vector3(.74,.009,.265)
			var mat:=StandardMaterial3D.new()
			mat.albedo_color=Color(.47,.57,.53,.52)
			mat.roughness=.21
			mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
			wing.material_override=mat
			hinge.add_child(wing)
			v.wings.append(hinge)

static func cry(v:Dictionary,pitch:=1.,db:=-4.) -> void:
	Sfx.hush(v.get("id",0))
	Sfx._own[v.get("id",0)]=Sfx.at("fauna%d"%v.species,v.n.global_position,db,pitch*randf_range(.94,1.07),36.)

## Il verso di un'azione, coi suoni di prima se quello nuovo manca. Poi per un po' non c'e' attesa.
static func act(v:Dictionary,key:String,pitch:=1.) -> void:
	v.voice=maxf(v.get("voice",0.),randf_range(3.,6.))
	if not Sfx.voice(v.get("id",0),key,v.n.global_position):cry(v,pitch)

static func who(v:Dictionary) -> String:return Sfx.AB_FAMILY[v.species]

## Il richiamo d'attesa: mai durante un affondo, una presa, la mira o un colpo appena preso.
static func murmur(v:Dictionary,dt:float) -> void:
	v.voice=v.get("voice",randf_range(1.,9.))-dt
	if v.voice>0.:return
	if v.get("lunge",0.)>0. or v.get("reach",0.)>0. or v.tell>0. or v.hit>0.:
		v.voice=2.
		return
	v.voice=randf_range(7.,15.)
	if not Sfx.idle(v.get("id",0),who(v)+"_idle",v.n.global_position) and v.species!=0:cry(v,.83,-13.)

static func tick(v:Dictionary,dt:float,speed:float) -> void:
	var k:int=v.species
	var n:MeshInstance3D=v.n
	murmur(v,dt)
	v.walk=lerpf(v.walk,clampf(speed*.48,0.,1.),1.-exp(-dt*9.))
	v.pace=lerpf(v.pace,speed,1.-exp(-dt*6.))
	var rate:float=RATES[k]*(1. if k==4 else .16+.84*v.walk)
	if k==5:rate=clampf(v.pace/(STRIDE*v.scale),.2,1.9)      # le zampe fanno la strada che fa il corpo
	v.phase=fposmod(v.phase+dt*rate,1.)
	v.lunge=maxf(0.,v.lunge-dt)
	v.reach=move_toward(v.reach,float(v.get("hug",false)),dt*3.)
	v.bank=move_toward(v.bank,0.,dt*1.35)
	var bite:=maxf(v.reach,sin(v.lunge*PI/.45))
	n.set_instance_shader_parameter("pose",Vector4(v.phase*TAU,v.walk,bite,clampf(v.tell*4.,0.,1.)))
	n.set_instance_shader_parameter("hit",v.hit)
	n.set_instance_shader_parameter("shell",float(v.shell))
	n.set_instance_shader_parameter("turn",v.bank)
	if k==4:      # in volo battono solo le ali: il ciclo del modello e' una camminata e scuoterebbe tutto il corpo
		v.flap=fposmod(v.flap+dt*FLAP,1.)
		for wing in v.wings:wing.rotation.z=signf(wing.position.x)*(.32+.51*sin(v.flap*TAU))
		return
	var count:=n.get_blend_shape_count()+1
	if count==1:return
	var x:float=v.phase*count
	var j:=int(x)
	if v.old_frame!=j:
		for i in count-1:n.set_blend_shape_value(i,0.)
		v.old_frame=j
	if j>0:n.set_blend_shape_value(j-1,1.-(x-j))
	if j+1<count:n.set_blend_shape_value(j,x-j)

