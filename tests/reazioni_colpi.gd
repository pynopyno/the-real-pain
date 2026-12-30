extends "res://tests/passo_ragno.gd"
## Riprese di prova con gli Avatar e la mesh procedurale di gioco.
const PART:=3.5
const TOTAL:=21.0
var clip:=-1
var wake:=Shots.new()
var prev:=-1.0
var crew:Array[Avatar]=[]
var beam:=MeshInstance3D.new()
var spark:=OmniLight3D.new()
var trail_age:=1.0
var flecks:=[]
var headlight:=OmniLight3D.new()

func floor_y(x:float,z:float)->float:
	return super.floor_y(x,z)*0.12

func _ready():
	super._ready()
	add_child(wake)
	wake.set_physics_process(false)
	wake.set_process(false)
	DisplayServer.window_set_title("The Real Pain   /   1-6 Scena    0 Sequenza    Invio Ripeti    Spazio Pausa    R Rallentatore")
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color(1.0,0.68,0.3)
	mat.emission_enabled=true
	mat.emission=Color(1,0.43,0.1)
	mat.emission_energy_multiplier=3
	beam.mesh=BoxMesh.new()
	beam.material_override=mat
	beam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	add_child(spark)
	spark.light_color=Color(1.0,0.47,0.18)
	spark.omni_range=1.5
	add_child(headlight)
	headlight.light_color=Color(0.61,0.76,0.91)
	headlight.omni_range=5
	for i in 12:
		var chip:=MeshInstance3D.new()
		chip.mesh=BoxMesh.new()
		chip.material_override=mat
		add_child(chip)
		flecks.append([chip,Vector3.ZERO])

func record():
	var id:=frame-1
	if id<0 or id>=int(TOTAL*FPS):return
	if export_frames or (check and id%105 in [9,24,33,45,57,65,74,89]):
		if get_viewport().get_texture().get_image().save_png("user://frames/%04d.png"%id)!=OK:get_tree().quit(2)
	if id>=int(TOTAL*FPS)-1:
		print("RENDER COLPI OK ",id+1)
		get_tree().quit()

func _input(e):
	if export_frames or check:return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode>=KEY_0 and e.keycode<=KEY_6:
			view=e.keycode-KEY_0
			time=0.0
			clip=-1
			paused=false
		if e.keycode==KEY_ENTER:
			time=maxi(0,clip)*PART if view==0 else 0.0
			clip=-1
			paused=false
		if e.keycode==KEY_R:slow=not slow
		if e.keycode==KEY_SPACE:paused=not paused
		if e.keycode==KEY_ESCAPE:get_tree().quit()

func actor(which:int,where:Vector3,yaw:float,infected:=true)->Avatar:
	var v:=Avatar.new()
	v.zed=infected
	v.mate=not infected
	v.position=where
	v.ext=[where,yaw,0.0,0,false,"zed" if infected else "",100.0,0,PackedVector3Array(),0.0,Vector3.BACK]
	add_child(v)
	v.setup(30000+which,Body.ZED if infected else Color(0.51,0.19,0.08),"",which)
	v._yaw=yaw
	v.apply(v.ext)
	v.set_process(false)
	for k in 16:v._process(0.02)
	crew.append(v)
	return v

func start_clip(i:int):
	clip=i
	for r in wake._trails:r.n.queue_free()
	wake._trails.clear()
	prev=-1.0
	trail_age=1.0
	for v in crew:
		v.hide()
		v.queue_free()
	crew.clear()
	pos=3.0+2.55*i
	gait=Enemies.SpiderGait.new()
	spider.visible=i==0 or i==5
	spider.position=Vector3(0,0.32,pos)
	spider.set_instance_shader_parameter("hit",0.0)
	var c:=Vector3(0,0,pos)
	match i:
		1:actor(0,c,-0.48)
		2:actor(1,c,0.61)
		3:
			actor(2,c+Vector3.BACK*0.73,0.0)
			actor(0,c-Vector3.BACK*0.73,PI,false)
		4:actor(3,c,-0.67)

func crossed(t:float,u:float)->bool:
	return prev<t and u>=t

func mark(at:Vector3,dir:Vector3,trace:=true):
	trail_age=0.0
	spark.position=at-dir*0.10
	beam.position=at-dir*1.35
	beam.look_at(at,Vector3.UP)
	beam.scale=Vector3(0.009,0.009,2.7)
	beam.visible=trace
	for item in flecks:
		item[0].position=at
		item[1]=Vector3(rng.randf_range(-1,1),rng.randf_range(-0.4,1.4),rng.randf_range(-1,1))-dir*0.65

func flash(dt:float):
	trail_age+=dt
	var power:=1.0-smoothstep(0.012,0.10,trail_age)
	spark.light_energy=power*1.7
	if trail_age>0.042:beam.hide()
	for item in flecks:
		var n:MeshInstance3D=item[0]
		n.visible=trail_age<0.205
		if n.visible:
			item[1].y-=dt*6.0
			n.position+=item[1]*dt
			n.scale=Vector3.ONE*0.015*(1.0-smoothstep(0.014,0.21,trail_age))

func bug(at:Vector3,dir:Vector3,force:float):
	var point:=spider.to_global(at)
	gait.receive_hit(spider,point,dir.normalized(),force)
	mark(point,dir.normalized())

func hurt(v:Avatar,zone:int,d:Vector3,force:float):
	var local:Vector3=v._man.head if zone==2 else (v._man.chest if zone==1 else Vector3(-0.11,0.51,-0.14))
	var at:=v._body.to_global(local)
	# Le sfere di collisione per la testa sono a quota fissa per le quattro razze.
	var probe:=at
	if zone==2:probe.y=v.position.y+1.61
	v.flinch(d.normalized(),force,probe)
	mark(at,d.normalized())

func _process(dt):
	if paused:return
	if export_frames or check:dt=1.0/FPS
	if slow:dt*=0.35
	if frame>=0:time+=dt
	var i:=mini(5,int(time/PART)) if view==0 else view-1
	var u:=time-float(i)*PART if view==0 else time
	if clip!=i:start_clip(i)
	var rate:=0.59
	var focus:=Vector3(0,0.87,pos)
	var offset:=Vector3(-0.25,0.36,-3.22)
	cam.fov=39
	match clip:
		0:
			focus.y=0.47
			offset=Vector3(1.98-0.26*u,1.32,3.54)
			if crossed(0.58,u):bug(Vector3(0.13,0.12,0.32),Vector3(-0.3,-0.08,-1),1.2)
			if crossed(1.75,u):bug(Vector3(-0.29,0.12,-0.42),Vector3(1,0.02,-0.15),0.83)
			if crossed(2.07,u):bug(Vector3(0.30,0.13,-0.42),Vector3(-1,-0.05,0.1),1.12)
		1:
			offset=Vector3(-0.98+u*0.19,0.17,-3.08)
			if crossed(0.57,u):hurt(crew[0],1,Vector3(-1,0,0.36),1.03)
			if crossed(1.97,u):hurt(crew[0],2,Vector3(-0.16,0,1),1.14)
		2:
			focus.y=0.70
			offset=Vector3(0.52,0.21,-2.61)
			if crossed(0.62,u):hurt(crew[0],0,Vector3(1,0,0.34),1.15)
			if crossed(1.84,u):hurt(crew[0],1,Vector3(0.35,0,1),0.78)
			if crossed(2.19,u):hurt(crew[0],1,Vector3(-0.71,0,0.39),0.87)
		3:
			focus.y=0.96
			offset=Vector3(3.63,0.16,-0.82+0.29*u)
			var wind:=(u>=0.15 and u<0.99) or (u>=1.77 and u<2.61)
			crew[0].ext[5]="lunge" if wind else "zed"
			if crossed(0.99,u) or crossed(2.61,u):crew[0].zed_strike(true)
			if crossed(1.115,u) or crossed(2.735,u):
				crew[1].flinch(Vector3.FORWARD,0.62)
				mark(crew[1]._body.to_global(crew[1]._man.head)+Vector3.BACK*0.09,Vector3.FORWARD,false)
		4:
			focus.y=0.86
			offset=Vector3(-0.61,0.20,-3.2)
			crew[0].ext[5]="lunge" if u>=0.15 and u<0.98 else "zed"
			if crossed(0.98,u):crew[0].zed_strike(false)
			if crossed(2.28,u):hurt(crew[0],1,Vector3(-0.83,0.05,0.72),1.18)
		5:
			offset=Vector3(4.27,1.24,1.30)
			var f:=clampf((u-0.35)/1.70,0,1)
			spider.position.z=pos-1.6+3.2*clampf((f-0.15)/0.85,0,1)
			focus.y=0.63
			focus.z=pos+1.66*(smoothstep(0.10,1.0,f)-0.5)
			if crossed(0.35,u):
				gait.motion.leap(1.70*rate)
				wake.trail(2,spider.position,spider.position+Vector3.BACK*3.2,1.70*rate,spider)
			if crossed(1.10,u):bug(Vector3(0.16,0.61,0.12),Vector3(-1,0,-0.2),1.2)
			if crossed(2.66,u):bug(Vector3(0.23,0.11,-0.45),Vector3(-1,0.1,0.16),1.15)
	if spider.visible:
		gait.tick(spider,dt*rate)
		wake._update_trails(dt*rate)
		spider.set_instance_shader_parameter("hit",0.8*(1.0-smoothstep(0,0.18,trail_age)))
	for v in crew:v._process(dt*rate)
	flash(dt*rate)
	cam.position=focus+offset
	cam.look_at(focus)
	var cent:=spider.position if spider.visible else focus
	light.position=cent+Vector3(1.45,2.36,1.93 if spider.visible else -1.87)
	light.light_energy=3.1 if spider.visible else 5.2
	rim.position=cent+Vector3(-1.3,1.92,-1.56 if spider.visible else 1.8)
	rim.light_energy=3.6
	glow.visible=spider.visible
	glow.position=cent+Vector3(0,0.15,0.46)
	headlight.position=focus+offset*0.61+Vector3.UP*0.62
	headlight.light_energy=0.12 if spider.visible else 1.3
	prev=u
	frame+=1
	if time>=(TOTAL if view==0 else PART) and not (export_frames or check):
		time=0.0
		clip=-1
