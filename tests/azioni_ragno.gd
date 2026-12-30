extends "res://tests/passo_ragno.gd"
## Sei brevi riprese con regia deterministica. I tempi dilatati rendono leggibile il contatto.
const PART:=3.5
const TOTAL:=21.0
const STILL:=[14,31,37,42,49,56,66,119,144,151,156,163,232,248,255,262,273,331,354,361,371,391,455,474,486,510,550,570,584,592,610]
var clip:=-1
var local_time:=0.0
var cue:=false
var vfx:=Shots.new()

func floor_y(x:float,z:float)->float:
	return super.floor_y(x,z)*0.28

func _ready():
	super._ready()
	add_child(vfx)
	vfx.set_physics_process(false)
	vfx.set_process(false)
	DisplayServer.window_set_title("The Real Pain   /   1-6 Azione    0 Sequenza    Spazio Pausa    R Rallentatore    Invio Ripeti")

func record():
	var id:=frame-1
	if id<0 or id>=int(TOTAL*FPS):return
	if export_frames or id in STILL:
		var img=get_viewport().get_texture().get_image()
		if img.save_png("user://frames/%04d.png"%id)!=OK:get_tree().quit(2)
	if id>=int(TOTAL*FPS)-1:
		print("RENDER AZIONI OK ",id+1)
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

func _clear_fx():
	for child in vfx.get_children():child.queue_free()
	vfx._trails.clear()
	vfx._webs.clear()
	vfx._spits.clear()

func _process(dt):
	if paused:return
	if export_frames or check:dt=1.0/FPS
	if slow:dt*=0.35
	if frame>=0:time+=dt
	var index:=mini(5,int(time/PART)) if view==0 else view-1
	var u:=time-float(index)*PART if view==0 else time
	if index!=clip:
		clip=index
		_clear_fx()
		spider.basis=Basis.IDENTITY
		gait=Enemies.SpiderGait.new()
		cue=false
		pos=2.3+index*3.25
		local_time=0.0
	var rate:=0.52
	var aim:=0.0
	var focus:=Vector3(0,0.5,pos)
	var offset:=Vector3(3.2,0.8,2.1)
	var h:=0.0
	var travel:=0.0
	var flash:=0.0
	var eye:=2.05
	var act=gait.motion
	cam.fov=39
	match clip:
		0:
			# Caduta da una sporgenza e due contatti.
			var f:=clampf(u/1.26,0,1)
			h=2.55*(1.0-f*f)
			if not cue and u>0:
				act.leap(1.26*rate,2.55)
				cue=true
			focus.y=0.48+h*0.86
			offset=Vector3(3.24-u*0.18,0.61,2.34)
			cam.fov=41
		1:
			rate=0.48
			travel=0.76*smoothstep(0.0,0.89,u)
			aim=0.92*smoothstep(0.48,1.10,u)*(1.0-smoothstep(1.40,1.48,u))
			if not cue and u>=1.40:
				act.bite(Vector3.BACK)
				cue=true
			eye+=aim*1.35
			focus.z+=0.92+0.13*aim
			focus.y=0.52
			offset=Vector3(2.62-0.35*u,0.68,3.84-0.13*u)
			cam.fov=42
		2,4:
			rate=0.46
			var web:=clip==4
			aim=smoothstep(0.0,0.48,u)*(1.0-smoothstep(1.32,1.38,u))
			eye+=aim*2.6
			if u>=1.34 and not cue:
				act.fire(web)
				cue=true
				var m:=Vector3(0,0.65,pos+0.23)
				if web:vfx.web(11,m,m+Vector3(0,0.3,6))
				else:vfx.spit(2,m,m+Vector3(0,0.18,7))
			var elapsed:=maxf(0.0,(u-1.34)*rate)
			flash=1.0-smoothstep(0,0.17,elapsed) if cue else 0.0
			focus.z+=0.33+0.61*smoothstep(1.25,1.95,u)
			focus.y=0.67
			offset=Vector3(-3.85,1.22,2.15) if web else Vector3(3.6,0.95,1.38)
			cam.fov=42
			if not vfx._spits.is_empty():
				var bolt=vfx._spits[0]
				bolt.n.position=bolt.a+Vector3(0,0.35,14.0)*elapsed
				bolt.l.light_energy=1.1*(1.0-smoothstep(0.08,0.34,elapsed))
				bolt.n.visible=elapsed<0.44
			if not vfx._webs.is_empty():
				var w=vfx._webs[0]
				var q:=minf(1,elapsed*3.1)
				w.a=Vector3(0,0.59,pos+0.28)+Vector3(0,act.pose.x,act.pose.y)
				vfx._draw_web(w,w.a+Vector3(0,0.24,6.0)*maxf(q,0.025))
				if elapsed>0.72:_clear_fx()
		3:
			rate=0.55
			var f:=clampf((u-0.53)/1.52,0,1)
			if not cue and u>=0.53:
				act.leap(rate*1.52)
				vfx.trail(2,spider.position,spider.position+Vector3.BACK*4.32,rate*1.52,spider)
				cue=true
			travel=4.32*clampf((f-0.15)/0.85,0,1)
			focus.z+=1.17+2.03*smoothstep(0.55,2.23,u)
			focus.y=0.61
			offset=Vector3(4.94,1.34,0.76)
			cam.fov=42
		5:
			rate=0.61
			eye=0
			var f:=clampf(u/1.47,0,1)
			h=1.6*(1.0-f*f)
			spider.basis=Basis(Vector3.BACK,PI*smoothstep(0.0,1.26,u))
			focus.y=0.52+0.75*h
			offset=Vector3(2.15,1.22+0.2*u,2.98)
			cam.fov=42
	var center:=Vector3(0,0.32+floor_y(0,pos+travel)+h,pos+travel)
	spider.position=center
	if clip!=5:
		gait.tick(spider,dt*rate,true,aim)
		vfx._update_trails(dt*rate)
	else:
		var impact:float=(u-1.47)*rate
		var b:=Enemies.SpiderGait.Motion.corpse(spider,gait.rest,u*rate,impact,dt*rate)
		spider.position.y+=0.09+b
	spider.set_instance_shader_parameter("eyes",Bal.SPIDER_EYES[2]*eye)
	light.position=center+Vector3(1.4,2.51,1.9)
	rim.position=center+Vector3(-1.26,1.5,-1.7)
	glow.position=center+Vector3(0,0.16,0.45)
	glow.light_energy=0.0 if clip==5 else 0.04+0.25*flash+0.05*aim
	cam.position=focus+offset
	cam.look_at(focus)
	frame+=1
	if time>=(TOTAL if view==0 else PART) and not (export_frames or check):
		time=0.0
		clip=-1
