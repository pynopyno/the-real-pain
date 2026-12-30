extends Node3D
## Anteprima autonoma. Modello, controller e materiale coincidono con quelli di gioco.
const FPS:=30
const LEN:=13.0
var gait=Enemies.SpiderGait.new()
var spider:=MeshInstance3D.new()
var cam:=Camera3D.new()
var rng:=RandomNumberGenerator.new()
var pos:=0.0
var time:=0.0
var frame:=-45
var export_frames:=false
var check:=false
var view:=0
var slow:=false
var paused:=false
var light:=OmniLight3D.new()
var rim:=OmniLight3D.new()
var glow:=OmniLight3D.new()

func floor_y(x:float,z:float)->float:
	return 0.058*sin(x*3.1+z*2.7)+0.029*cos(z*4.4-x*1.65)+0.06*cos(x*2.0+z*0.7)

func stone(p:Vector3,s:Vector3,mat:Material):
	var n:=MeshInstance3D.new()
	var mesh:=SphereMesh.new()
	mesh.radial_segments=5
	mesh.rings=2
	n.mesh=mesh
	n.material_override=mat
	n.position=p
	n.scale=s
	n.rotation=Vector3(rng.randf_range(-0.3,0.3),rng.randf()*TAU,rng.randf_range(-0.22,0.22))
	add_child(n)

func terrain():
	var a:=SurfaceTool.new()
	a.begin(Mesh.PRIMITIVE_TRIANGLES)
	a.set_smooth_group(-1)
	var rows:=[]
	for i in range(-16,76):
		var row:=[]
		for j in range(-15,16):
			var x:=0.39*j+rng.randf_range(-0.12,0.12)
			var z:=0.40*i+rng.randf_range(-0.12,0.12)
			var y:=floor_y(x,z)+0.36*maxf(absf(x)-1.9,0.0)*rng.randf_range(0.55,1.55)
			row.append(Vector3(x,y,z))
		rows.append(row)
	for i in range(1,rows.size()):
		for j in range(1,rows[i].size()):
			var r=rows[i-1]
			var s=rows[i]
			for tri in [[r[j-1],r[j],s[j]],[r[j-1],s[j],s[j-1]]]:
				var c:=Color(0.128,0.154,0.156)*rng.randf_range(0.79,1.17)
				c.a=1
				a.set_color(c)
				for v in tri:a.add_vertex(v)
	a.generate_normals()
	var g:=MeshInstance3D.new()
	g.mesh=a.commit()
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=0.86
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	g.material_override=mat
	add_child(g)
	g.create_trimesh_collision()
	var dark:=StandardMaterial3D.new()
	dark.albedo_color=Color(0.102,0.13,0.135)
	dark.roughness=0.75
	var stem:=StandardMaterial3D.new()
	stem.albedo_color=Color(0.28,0.38,0.33)
	var cap:=StandardMaterial3D.new()
	cap.albedo_color=Color(0.09,0.58,0.49)
	cap.emission_enabled=true
	cap.emission=Color(0.055,0.65,0.52)
	cap.emission_energy_multiplier=1.6
	for j in 290:
		var sgn:=1.0 if j%2 else -1.0
		var x:=sgn*rng.randf_range(1.63,3.8)
		var z:=rng.randf_range(-3.0,24.0)
		var r:=rng.randf_range(0.03,0.36)*clampf((absf(x)-1.5)*1.6,0.06,2.4)
		stone(Vector3(x,floor_y(x,z)+maxf(absf(x)-1.9,0.0)*0.28,z),Vector3(r,r*0.82,r*1.31),dark)
	for j in 14:
		var base:=Vector3((1.0 if j%2 else -1.0)*rng.randf_range(1.7,2.0),0,j*1.43-1)
		for k in 5:
			var q:=base+Vector3(rng.randf_range(-0.14,0.14),0,rng.randf_range(-0.25,0.25))
			q.y=floor_y(q.x,q.z)+0.02
			var h:=rng.randf_range(0.07,0.22)
			stone(q+Vector3.UP*h*0.5,Vector3(0.017,h*0.65,0.017),stem)
			stone(q+Vector3.UP*h,Vector3(h*0.33,h*0.16,h*0.33),cap)
		var l:=OmniLight3D.new()
		l.position=base+Vector3.UP*0.26
		l.omni_range=1.16
		l.light_color=Color(0.08,0.9,0.71)
		l.light_energy=0.51
		add_child(l)

func _ready():
	rng.seed=341
	export_frames=OS.get_cmdline_user_args().has("--frames")
	check=OS.get_cmdline_user_args().has("--check")
	get_viewport().msaa_3d=Viewport.MSAA_4X
	var world:=WorldEnvironment.new()
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color(0.02,0.034,0.04)
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color(0.49,0.57,0.62)
	env.ambient_light_energy=0.24
	env.ssao_enabled=true
	env.ssao_radius=0.54
	env.ssao_intensity=3.0
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.glow_enabled=true
	env.glow_intensity=0.34
	env.fog_enabled=true
	env.fog_density=0.017
	env.fog_light_color=Color(0.055,0.107,0.12)
	world.environment=env
	add_child(world)
	terrain()
	spider.mesh=Enemies._spider_mesh()
	var mat:=ShaderMaterial.new()
	mat.shader=load("res://shaders/creature.gdshader")
	spider.material_override=mat
	spider.custom_aabb=AABB(Vector3(-2,-1,-2),Vector3(4,3,4))
	add_child(spider)
	spider.set_instance_shader_parameter("eyes",Bal.SPIDER_EYES[2]*2.3)
	add_child(cam)
	cam.current=true
	for l in [light,rim,glow]: add_child(l)
	light.light_color=Color(1.0,0.824,0.67)
	light.light_energy=3.0
	light.omni_range=7
	light.shadow_enabled=true
	light.light_size=0.06
	light.shadow_bias=0.014
	light.shadow_normal_bias=0.8
	rim.light_color=Color(0.38,0.73,0.94)
	rim.light_energy=3.25
	rim.omni_range=6.0
	glow.light_color=Color(1,0.14,0.025)
	glow.light_energy=0.055
	glow.omni_range=0.6
	if export_frames or check:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://frames"))
		RenderingServer.frame_post_draw.connect(record)
	else:
		frame=0
		DisplayServer.window_set_title("The Real Pain   /   1–4 Vista     0 Regia     Spazio Pausa     R Rallentatore")

func record():
	var id:=frame-1
	if id<0 or id>=int(LEN*FPS):return
	if export_frames or id in [6,88,122,225,308,356]:
		var img=get_viewport().get_texture().get_image()
		var err=img.save_png("user://frames/%04d.png"%id)
		if err!=OK:
			print("Errore salvataggio ",err)
			get_tree().quit(2)
	if id>=int(LEN*FPS)-1:
		print("RENDER OK ",id+1)
		get_tree().quit()

func _input(e):
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode>=KEY_0 and e.keycode<=KEY_4:view=e.keycode-KEY_0
		if e.keycode==KEY_R:slow=not slow
		if e.keycode==KEY_SPACE:paused=not paused
		if e.keycode==KEY_ESCAPE:get_tree().quit()

func _physics_process(_dt):
	if not paused:gait.sample_floor(get_world_3d().direct_space_state)

func _process(dt):
	if paused:return
	if export_frames or check:dt=1.0/FPS
	if slow:dt*=0.35
	if frame>=0:time+=dt
	var t:=time
	var speed:=1.65 if t<3.6 else (0.67 if t<6.9 else (1.14 if t<9.9 else 2.4))
	speed*=1.0-smoothstep(10.95,11.38,t)
	pos+=dt*speed
	var center:=Vector3(0,floor_y(0,pos)+0.32,pos)
	spider.position=center
	var forward:=Vector3(0,(floor_y(0,pos+0.2)-floor_y(0,pos-0.2))*1.6,1.0).normalized()
	var right:=Vector3(1,(floor_y(0.2,pos)-floor_y(-0.2,pos))*1.6,0).normalized()
	spider.basis=Basis(right,forward.cross(right).normalized(),forward).orthonormalized()
	gait.tick(spider,dt)
	var rear:=smoothstep(11.45,11.86,t)*(1.0-smoothstep(12.32,12.85,t))
	spider.set_instance_shader_parameter("rear",rear)
	light.position=center+Vector3(1.6,2.55,1.63)
	rim.position=center+Vector3(-1.26,1.5,-1.7)
	glow.position=center+Vector3(0,0.135,0.45)
	var shot:=view if view else (1 if t<3.6 else (2 if t<6.9 else (3 if t<9.9 else 4)))
	var focus:=Vector3(0,0.35+floor_y(0,pos)*0.23,pos+0.10)
	cam.fov=41 if shot==1 else 39
	match shot:
		1:cam.position=focus+Vector3(2.84-0.14*minf(3.6,t),1.52,2.60)
		2:cam.position=focus+Vector3(0,4.87,0.09)
		3:cam.position=focus+Vector3(3.38,0.75,0.59)
		4:cam.position=focus+Vector3(-0.48,0.57,3.13)
	cam.look_at(focus)
	frame+=1
	if time>=LEN and not (export_frames or check):
		time=0.0
		pos=0.0
		gait=Enemies.SpiderGait.new()
