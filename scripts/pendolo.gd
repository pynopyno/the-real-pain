extends Node3D
## Prove in scala metrica. Il personaggio usa il vincolo, la presa e le collisioni di Player.
class Pilot extends Player:
	func _ready():
		collision_layer=2
		collision_mask=1
		cap.height=1.75
		cap.radius=.34
		col.shape=cap
		col.position.y=.875
		add_child(col)
		cam=Camera3D.new()
		add_child(cam)
		set_process(false)
		set_physics_process(false)
	func _near_wall()->bool: return false
	func load_f()->float: return .25
	func max_stamina()->float: return 100.

const T:= [6.8,4.0,6.,6.,5.3]
const TITLES:= ["Discesa e risalita","Discesa rapida","Frenata a confronto","Slancio e presa","Sguardo libero"]
const IVORY:=Color("f7ead4")
const AMBER:=Color("ffbb6c")
const ICE:=Color("83e0d1")
var camera:=Camera3D.new()
var original_title:=""
func _exit_tree():
	Engine.time_scale=1.
	Sfx.stop_loops()
	if not original_title.is_empty():DisplayServer.window_set_title(original_title)

var a:=Pilot.new()
var b:=Pilot.new()
var actors:=[]
var ropes:=[]
var surface:=ShaderMaterial.new()
var front:=Node3D.new()
var ui:=Control.new()
var title:Label
var key:Label
var sub:Label
var value:Label
var counter:Label
var tag1:Label
var tag2:Label
var progress:=ColorRect.new()
var pivot:Vector3
var release:=Vector3.ZERO
var released:=-1.
var stage:=-1
var time:=0.
var tick:=0
var peak:=0.
var autoquit:=false
var recording:=false
var paused:=false
var demo_free:=false
var note:Label
var cells:=[]
var track:=[]
var beacon:StandardMaterial3D
var target:StaticBody3D
var handhold:StaticBody3D
var lamp:=OmniLight3D.new()
var lockstep:=false

func box(parent:Node3D,at:Vector3,sz:Vector3,mat:Material)->MeshInstance3D:
	var q:=MeshInstance3D.new()
	var cube:=BoxMesh.new()
	cube.size=sz
	q.mesh=cube
	q.material_override=mat
	q.position=at
	parent.add_child(q)
	return q

func lit(c:Color,amount:float)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=c
	m.emission_enabled=true
	m.emission=c
	m.emission_energy_multiplier=amount
	return m

func solid(at:Vector3,sz:Vector3)->StaticBody3D:
	var wall:=StaticBody3D.new()
	var hit:=CollisionShape3D.new()
	hit.shape=BoxShape3D.new()
	hit.shape.size=sz
	wall.add_child(hit)
	wall.position=at
	add_child(wall)
	return wall

func spot(pos:Vector3,tint:Color,power:float,r:float)->void:
	var light:=OmniLight3D.new()
	light.position=pos
	light.light_color=tint
	light.light_energy=power
	light.omni_range=r
	add_child(light)

func scenery():
	var env:=WorldEnvironment.new()
	var e:=Environment.new()
	e.background_mode=Environment.BG_COLOR
	e.background_color=Color("090e10")
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color(.62,.73,.81)
	e.ambient_light_energy=.42
	e.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	e.fog_enabled=true
	e.fog_light_color=Color("2b4346")
	e.fog_density=.009
	env.environment=e
	add_child(env)
	surface.shader=preload("res://shaders/rock.gdshader")
	surface.set_shader_parameter("strata",preload("res://assets/strati/pietra.res"))
	surface.set_shader_parameter("relief",preload("res://assets/strati/rilievo.res"))
	surface.set_shader_parameter("dark",.115)
	var rng:=RandomNumberGenerator.new()
	rng.seed=83
	var stones:=[]
	for i in 12:stones.append(CaveWorld._chisel(i+40))
	for j in range(-2,6):
		for i in range(-5,6):
			var q:=MeshInstance3D.new()
			q.mesh=stones[rng.randi()%12]
			q.position=Vector3(2.6*i+rng.randf_range(-.65,.65),2.15*j+rng.randf_range(-.54,.54),rng.randf_range(-6.,-4.1))
			q.rotation=Vector3(rng.randf_range(-.3,.3),rng.randf()*6.,rng.randf_range(-.48,.48))
			q.scale=Vector3(rng.randf_range(2.1,3.8),rng.randf_range(1.7,3.65),rng.randf_range(1.15,2.4))
			q.material_override=surface
			add_child(q)
	add_child(front)
	box(front,Vector3(7.0,2.,-.3),Vector3(3.4,9.,2.8),surface)
	for j in range(-2,7):
		var q:=MeshInstance3D.new()
		q.mesh=stones[(j+3)%12]
		q.scale=Vector3(.34,1.3,1.28)
		q.position=Vector3(5.51,j,-.15)
		q.material_override=surface
		front.add_child(q)
	target=solid(Vector3(7.0,2.,-.3),Vector3(3.4,9.,2.8))
	handhold=solid(Vector3(0,0,-1),Vector3(10,3,2))
	var ledge:=box(self,Vector3(0,0,-1),Vector3(10,3,2),surface)
	cells.append(ledge)
	for i in range(-4,5):
		cells.append(box(self,Vector3(i,.6,-.05),Vector3(.972,1.64,.18),surface))
		cells.append(box(self,Vector3(i,1.43,-.45),Vector3(.98,.14,1.07),surface))
	var brass:=lit(Color("e4a55b"),.85)
	var jade:=lit(Color("61ccb5"),.76)
	for i in 4:
		box(front,Vector3(5.25,.25+i*.42,.75),Vector3(.09,.051,.56),jade)
	for i in 12:
		var dot:=MeshInstance3D.new()
		dot.mesh=SphereMesh.new()
		dot.scale=Vector3.ONE*.065
		dot.material_override=brass
		add_child(dot)
		track.append(dot)
	beacon=brass
	spot(Vector3(-5,2,-1.65),Color("67cfcb"),5.,6.)
	spot(Vector3(4,4,-1.1),Color("f59a54"),5.,7.)
	spot(Vector3(0,6.6,-1.3),Color("9fd7ea"),4.,7.)
	spot(Vector3(-3,4,3),Color("ffd9ad"),4.,9.)
	spot(Vector3(4,2,3),Color("f1e0c3"),3.,7.)
	lamp.light_color=Color("ffd5aa")
	lamp.light_energy=2.4
	lamp.omni_range=4.8
	lamp.shadow_enabled=true
	add_child(lamp)

func caption(x:float,y:float,w:float,h:int,color:Color,align:=0)->Label:
	var l:=Label.new()
	l.position=Vector2(x,y)
	l.size=Vector2(w,h+12)
	l.add_theme_font_override("font",preload("res://assets/fonts/bold.woff2"))
	l.add_theme_font_size_override("font_size",h)
	l.add_theme_color_override("font_color",color)
	l.add_theme_color_override("font_shadow_color",Color(0,0,0,.92))
	l.add_theme_constant_override("shadow_offset_y",2)
	l.add_theme_constant_override("shadow_outline_size",4)
	l.horizontal_alignment=align
	ui.add_child(l)
	return l

func overlay():
	var layer:=CanvasLayer.new()
	add_child(layer)
	layer.add_child(ui)
	ui.size=Vector2(1600,900)
	var shade:=ColorRect.new()
	shade.position=Vector2(0,769)
	shade.size=Vector2(1600,131)
	shade.color=Color(.016,.039,.043,.9)
	ui.add_child(shade)
	progress.position=Vector2(0,768)
	progress.color=AMBER
	ui.add_child(progress)
	counter=caption(55,36,950,24,AMBER)
	title=caption(52,68,950,53,IVORY)
	key=caption(55,797,425,42,AMBER)
	sub=caption(465,806,760,28,IVORY)
	value=caption(1200,795,340,43,ICE,2)
	tag1=caption(0,168,800,31,IVORY,1)
	tag2=caption(800,168,800,31,ICE,1)
	note=caption(868,46,675,24,IVORY,2)

func _ready():
	original_title=get_window().title
	DisplayServer.window_set_title("The Real Pain   /   Corda e parete     1–5 Scene    Spazio Pausa    R Ripeti    F Prova libera    Esc Esci")
	autoquit="--once" in OS.get_cmdline_user_args()
	recording="--record" in OS.get_cmdline_user_args()
	lockstep="--check" in OS.get_cmdline_user_args()
	add_child(a)
	add_child(b)
	for i in 2:
		var body:=Body.make(0,Color(.65,.24,.085) if i==0 else Color(.17,.57,.53))
		actors.append(body)
		add_child(body)
		var cord:=MeshInstance3D.new()
		cord.material_override=lit(Color("db9e56"),.31)
		ropes.append(cord)
		add_child(cord)
	scenery()
	overlay()
	if not recording:
		var help:=caption(201,865,1198,19,Color("bdd4d2"),1)
		help.text="1–5   Scene      /      F   Prova libera      /      Spazio   Pausa      /      R   Ripeti      /      Esc   Esci"
	add_child(camera)
	camera.fov=36.
	camera.make_current()
	scene(0)

func init_pilot(p:Pilot,top:Vector3,offset:Vector3,v:Vector3):
	p.untie()
	p.mode=Player.M.WALK
	p.cap.height=1.75
	p.col.position.y=.875
	p.crouched=false
	p.stamina=100.
	p.yaw=0.
	p.bot={"x":1}
	p.position=top+offset-Vector3.UP*1.085
	p.velocity=v
	p.tie={"piv":PackedVector3Array([top]),"max":8.,"len":offset.length(),"kind":"cord","id":-1}
	p._taut=true

func scene(id:int):
	time=0.
	Engine.time_scale=1.
	stage=id
	released=-1.
	peak=0.
	tick=0
	title.text=TITLES[id]
	counter.text="THE REAL PAIN     /     0%d   DI   05"%(id+1)
	tag1.position.x=0 if id==2 else 52
	tag1.horizontal_alignment=1 if id==2 else 0
	tag1.text=""
	tag2.text=""
	note.text=""
	front.visible=id==3
	target.collision_layer=1 if id==3 else 0
	handhold.collision_layer=1 if id==4 else 0
	for q in cells:q.visible=id==4
	for q in track:q.visible=false
	actors[1].visible=id==2
	ropes[1].visible=id==2
	ropes[0].visible=id!=4
	pivot=Vector3(0,8,0)
	if id<=1:init_pilot(a,pivot,Vector3.DOWN*1.1,Vector3.ZERO)
	elif id==2:
		pivot=Vector3(-3.55,5.,0)
		init_pilot(a,pivot,Vector3.DOWN*5.,Vector3.RIGHT*4.6)
		init_pilot(b,Vector3(3.55,5.,0),Vector3.DOWN*5.,Vector3.RIGHT*4.6)
	elif id==3:
		pivot=Vector3(0,5.,0)
		init_pilot(a,pivot,Vector3(1.65,-sqrt(25.-1.65*1.65),0),Vector3.ZERO)
	else:
		init_pilot(a,Vector3.ZERO,Vector3.DOWN,Vector3.ZERO)
		a.untie()
		a.mode=Player.M.CLIMB
		a.position=Vector3(-1.85,-.37,.52)
		a.wall_n=Vector3.BACK
		a.cam.rotation.y=0.
		a.velocity=Vector3.ZERO
func rope_step(p:Pilot,iv:Vector2,sprint:bool,dt:float):
	p.bot={"sprint":sprint,"x":1}
	var was:=p.pitch
	p.pitch=.6 if iv.y>0. else 0.      # qui si guarda di fianco: il tasto basta
	p._rope_move(iv,Vector3.ZERO,dt)
	p.pitch=was
	p._apply_tie(dt)
	p.move_and_slide()
	p._finish_line()

func view(p:Pilot,i:int,dt:float):
	var body:Body=actors[i]
	var wall:=p.mode==Player.M.CLIMB or p.mode==Player.M.MANTLE
	var free:=p.tie.is_empty()
	body.position=p.position
	var yaw:=0. if stage==4 else (-1.57 if wall else -2.63)
	body.rotation=Vector3(0.,yaw,0.)
	var move:=p.velocity.rotated(Vector3.UP,-yaw)
	if not free:
		var root:Vector3=p.tie.piv[0]
		var slope:=atan2(p.chest().x-root.x,root.y-p.chest().y)
		var rot:=Basis(Vector3.BACK,slope*.77)
		body.basis=rot*body.basis
		body.position=p.chest()-rot*Vector3.UP*1.085
	elif stage==3:
		var angle:=atan2(release.x,5.-release.y)
		var age:=time-released
		var arc:=angle*cos(age*1.49)*exp(-.22*age)
		ropes[0].mesh=Game.tube(PackedVector3Array([pivot,pivot+Vector3(sin(arc),-cos(arc),0)*5.]),.025)
	var mode:="hang" if not free else ("climb" if wall else "walk")
	if stage==3 and free and not wall: mode="hang"
	if stage==4 and p.mode==Player.M.WALK:body.rotation.y=-signf(p.velocity.x)*PI/2.
	body.pose(dt,mode,move,p.crouched,0.,0.,"")
	if not free:
		var grip:=body.to_global((body.palm("_L")+body.palm("_R"))*.5)+Vector3.UP*.055
		var harness:=p.chest()+Vector3(0.,0.,.26)
		var path:=PackedVector3Array([p.tie.piv[0],grip,harness])
		if stage<=1 and p.tie.len<7.98:path.append(harness+Vector3.DOWN*(8.-p.tie.len))
		ropes[i].mesh=Game.tube(path,.022)

func _physics_process(dt:float):
	if paused:
		Sfx.loop("slide",0.)
		return
	time+=dt
	tick+=1
	if time>T[stage] and not demo_free:
		print("SCENA ",stage," t ",time," picco ",peak," modo ",a.mode," pos ",a.position)
		if stage==4 and autoquit:
			set_physics_process(false)
			Sfx.stop_loops()
			get_tree().quit()
			return
		scene((stage+1)%5)
	var t:=time
	var slow:=(stage==0 and t>3.01 and t<3.89) or (stage==1 and t>1.70 and t<2.62) or (stage==3 and t>3.51 and t<4.2 and not demo_free)
	Engine.time_scale=.38 if slow else 1.
	if stage!=2:tag1.text="Rallentatore   ×0,38" if slow else ""
	progress.size=Vector2(1600*clampf(time/T[stage],0.,1.),3)
	if stage<=1:
		var fast:=stage==1
		var back:=t>.38 and t<(2.12 if fast else 3.55)
		var up:=not fast and t>4.48 and t<6.4
		rope_step(a,Vector2(0,float(up)-float(back)),fast,dt)
		var zoom:=smoothstep(.42,1.91 if fast else 3.16,t)
		var focus:=lerpf(3.42,maxf(0.,a.chest().y-.15)-(.81 if fast else .55),zoom)
		camera.position=Vector3(0.,focus,lerpf(15.8,5.95,zoom))
		camera.look_at(Vector3(0,focus,0))
		var y:=a.chest().y
		peak=maxf(peak,-y)
		key.text=("SHIFT  +  S" if fast else "S") if back else ("W" if up else "Rilascio" if t>.5 else "In presa")
		value.text="%.2f m/s"%absf(a.velocity.y)
		note.text="CORDINO   /   8 m      /      PICCO   %.0f cm"%(peak*100.)
		sub.text="Partenza graduale" if t<.84 else ("Risalita" if up else ("Arresto progressivo" if t>=6.4 else ("Fine corsa e ritorno" if peak>.006 else "Scorrimento della corda")))
		for j in 12:
			track[j].visible=zoom>.74
			track[j].position=Vector3((1. if j>5 else -1.)*(.44+(j%6)*.265),0.,0.)
			track[j].scale=Vector3(.158,.016,.018)
	elif stage==2:
		var side:=-signf(b.velocity.x) if t>.32 and absf(b.velocity.x)>.04 else 0.
		rope_step(a,Vector2.ZERO,false,dt)
		rope_step(b,Vector2(side,0),false,dt)
		camera.position=Vector3(0.,1.11,14.45)
		camera.look_at(Vector3(0.,1.11,0.))
		tag1.text="Senza comandi"
		tag2.text="Freno attivo"
		key.text="A" if side<0. else ("D" if side>0. else "Nessun tasto")
		sub.text="A destra, comando opposto al moto"
		value.text="%.1f   /   %.1f m/s"%[absf(a.velocity.x),absf(b.velocity.x)]
		view(b,1,dt)
	elif stage==3:
		camera.position=Vector3(.88,1.12,13.35)
		camera.look_at(Vector3(.88,1.12,0.))
		note.text="PROVA LIBERA    /    A   D   Z   /   TASTO DESTRO" if demo_free else "DISTACCO   /   Z"
		if released<0.:
			var side:=-1. if a.velocity.x<=0. else 1.
			if demo_free:side=float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
			rope_step(a,Vector2(side,0),false,dt)
			key.text="A" if side<0. else ("D" if side>0. else "Inerzia")
			sub.text="Frenata" if a.line_motion.braking>.01 else "Asseconda il movimento"
			if (Input.is_key_pressed(KEY_Z) if demo_free else a.chest().x>1.92 and a.velocity.x>4.):
				released=time
				release=a.chest()
				a.untie()
				Sfx.at("clip",a.chest(),-6.,1.3)
				print("STACCO ",time," ",release," ",a.velocity)
		elif a.mode!=Player.M.CLIMB:
			key.text="Z"
			sub.text="Volo per inerzia"
			a.velocity.y-=Bal.GRAVITY*dt
			a.move_and_slide()
			if (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) if demo_free else a.position.x>4.72) and a.position.x>3.74 and a.chest().y> -2.35:
				a.cam.rotation.y=-PI/2.
				a._try_grab()
				if a.mode==Player.M.CLIMB:print("PRESA ",time," ",a.chest())
			if a.position.y< -4. and demo_free:scene(3)
		else:
			key.text="Tasto destro"
			sub.text="Presa sulla parete"
		if released>0.:
			for i in 12:
				var age:=time-released
				if age>=i*.045 and not track[i].visible and a.mode!=Player.M.CLIMB:
					track[i].visible=true
					track[i].position=a.chest()
					track[i].scale=Vector3.ONE*.064
		value.text="%.2f m/s"%absf(a.velocity.x)
	else:
		var side:=1. if t<3.55 else -1.
		a.yaw=PI*sin(t*2.35)
		a.bot={"right":side>0.,"left":side<0.}
		a.cam.rotation.y=a.yaw
		if a.mode==Player.M.CLIMB and t>=2.36:
			a._mantle={"t":0.,"a":a.position,"mid":Vector3(a.position.x,1.64,.52),"b":Vector3(a.position.x,1.54,-.54),"climb":true,"axis":a.wall_axis(a.wall_n),"shift":0.}
			a.mode=Player.M.MANTLE
		if a.mode==Player.M.MANTLE:a._do_mantle(dt)
		else:
			var dir:=a.wall_axis(a.wall_n) if a.mode==Player.M.CLIMB else a._walk_basis(side).x
			if t>=3.55:
				a.yaw=0.
				a.cam.rotation.y=0.
				dir=a._walk_basis(side).x
			a.velocity=dir*side*1.12
			a.move_and_slide()
		camera.position=Vector3(.52,1.32,9.15)
		camera.look_at(Vector3(0,1.22,0))
		key.text="D" if side>0. else "A"
		sub.text="Destra rispetto al muro" if side>0. else "Ritorno a sinistra"
		value.text="Vista  %+.0f°"%rad_to_deg(a.yaw)
		for j in 12:
			track[j].visible=true
			track[j].position=a.position+Vector3.UP*1.43+Vector3(-sin(a.yaw),.0,-cos(a.yaw))*(.32+.061*j)
			track[j].scale=Vector3.ONE*.041
	view(a,0,dt)
	lamp.position=a.chest()+Vector3(-1.1,1.42,1.85)
	var sound:=a.line_sound()
	Sfx.loop("slide",sound.x,sound.y)
	if lockstep and tick in [26,101,135,182,239,271,321]:print("CHECK ",stage," ",tick," ",a.position)

func _input(e):
	if recording:return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_ESCAPE:
			if has_meta("menu"):queue_free()
			else:get_tree().quit()
			return
		if e.keycode==KEY_SPACE:paused=not paused
		if e.keycode==KEY_R:scene(stage)
		if e.keycode==KEY_F:
			paused=false
			demo_free=not demo_free
			scene(3)
		if e.keycode>=KEY_1 and e.keycode<=KEY_5:
			demo_free=false
			paused=false
			scene(e.keycode-KEY_1)


