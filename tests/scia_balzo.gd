extends "res://tests/passo_ragno.gd"
## Stesso codice di gioco, tre riprese di cui due al rallentatore.
const CUT:=2.8
const COUNT:=252
var shots:=Shots.new()
var clip:=-1
var started:=false

func floor_y(x:float,z:float)->float:
	return super.floor_y(x,z)*0.16

func _ready():
	super._ready()
	add_child(shots)
	shots.set_physics_process(false)
	shots.set_process(false)
	DisplayServer.window_set_title("Balzo   /   1-3 Vista    0 Sequenza    Spazio Pausa    R Rallentatore")

func record():
	var id:=frame-1
	if id<0 or id>=COUNT:return
	if export_frames or id%84 in [12,22,29,34,41,49,56,67]:
		if get_viewport().get_texture().get_image().save_png("user://frames/%04d.png"%id)!=OK:get_tree().quit(2)
	if id>=COUNT-1:
		print("SCIA OK ",id+1)
		get_tree().quit()

func _input(e):
	if export_frames or check:return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode>=KEY_0 and e.keycode<=KEY_3:
			view=e.keycode-KEY_0
			time=0.0
			clip=-1
			paused=false
		if e.keycode==KEY_R:slow=not slow
		if e.keycode==KEY_SPACE:paused=not paused
		if e.keycode==KEY_ESCAPE:get_tree().quit()

func _process(dt):
	if paused:return
	if export_frames or check:dt=1.0/FPS
	if slow:dt*=0.35
	if frame>=0:time+=dt
	var i:=mini(2,int(time/CUT)) if view==0 else view-1
	var u:=time-i*CUT if view==0 else time
	var kind:int=[1,2,0][i]
	var k:float=Bal.SPIDER_SIZES[kind].scale
	var rate:float=[1.0,0.42,0.29][i]
	var distance:float=[7.2,8.0,5.0][i]
	var length:=distance/Bal.SPIDER_LEAP+0.085
	var takeoff:=0.64 if i==0 else 0.32
	var origin:=Vector3(0,0.32*k,4.0+float(i)*4.0)
	if clip!=i:
		for r in shots._trails:r.n.queue_free()
		shots._trails.clear()
		gait=Enemies.SpiderGait.new()
		spider.scale=Vector3.ONE*k
		spider.position=origin
		spider.set_instance_shader_parameter("eyes",Bal.SPIDER_EYES[kind]*2.6)
		clip=i
		started=false
	var f:=clampf((u-takeoff)*rate/length,0,1)
	var progress:=clampf((f-0.15)/0.85,0,1)
	if u>=takeoff and not started:
		gait.motion.leap(length)
		shots.trail(kind,origin,origin+Vector3.BACK*distance,length,spider)
		started=true
	spider.position=origin+Vector3.BACK*distance*progress
	spider.position.y+=floor_y(0,spider.position.z)
	gait.tick(spider,dt*rate)
	var focus:=origin+Vector3.UP*(0.30*k)+Vector3.BACK*distance*(0.23+0.54*smoothstep(0.10,1.0,f))
	cam.fov=42
	var offset:Vector3=[Vector3(6.7,2.1,1.15),Vector3(-8.1,3.55,2.1),Vector3(4.44,1.23,1.06)][i]
	cam.position=focus+offset
	cam.look_at(focus)
	var c:=spider.position
	var side:=signf(offset.x)
	light.position=c+Vector3(1.38*side,2.58,1.87)*k
	light.light_energy=2.2*k*k
	light.omni_range=7*k
	rim.position=c+Vector3(-1.3*side,1.74,-1.47)*k
	rim.light_energy=2.1*k*k
	rim.omni_range=6*k
	glow.position=c+Vector3(0,0.17,0.44)*k
	glow.light_color=Bal.SPIDER_EYES[kind]
	glow.light_energy=0.056*k*k
	glow.omni_range=k*0.68
	shots._update_trails(dt*rate)
	frame+=1
	if time>=(3*CUT if view==0 else CUT) and not (export_frames or check):
		time=0
		clip=-1
