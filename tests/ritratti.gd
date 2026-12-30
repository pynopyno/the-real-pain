extends "res://tests/meccaniche.gd"
func _ready():
	await get_tree().process_frame
	for c in main.find_children("*", "", true, false):
		if c is CanvasItem or c is CanvasLayer: c.visible = false
	var stage = Node3D.new()
	get_tree().root.add_child(stage)
	var camera=Camera3D.new()
	camera.fov=30
	stage.add_child(camera)
	camera.make_current()
	var env=WorldEnvironment.new()
	var a=Environment.new()
	a.background_mode=Environment.BG_COLOR
	a.background_color=Color(.084,.100,.105)
	a.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	a.ambient_light_color=Color(.77,.83,.88)
	a.ambient_light_energy=.39
	env.environment=a
	stage.add_child(env)
	for def in [[Vector3(-.72,2.38,0),Color(1.,.84,.68),2.1],[Vector3(-.54,-.58,0),Color(.47,.77,.93),2.36],[Vector3(.32,3.8,0),Color(.83,.73,.60),.32]]:
		var light=DirectionalLight3D.new()
		light.rotation=def[0]
		light.light_color=def[1]
		light.light_energy=def[2]
		light.shadow_enabled=true
		light.shadow_bias=.015
		light.shadow_normal_bias=.65
		light.directional_shadow_max_distance=7.
		stage.add_child(light)
	var prefix=dev.a.get("fase","dopo")+"_"
	for i in 5:
		var b=Body.make(i%4,Body.ZED if i==4 else Color(.45,.17,.095))
		stage.add_child(b)
		b.rotation.y=-.44 if i!=1 else .68
		for f in 24:
			b.pose(.033,"walk",Vector3.ZERO,false,0.,0.,"")
			await get_tree().process_frame
		var hd=b.to_global(b.head)
		print(i," head ",hd)
		var focus=hd+Vector3(0.,-.025,-.03)
		camera.position=focus+Vector3(0,.026,-[.79,.96,1.42,.97,.79][i])
		camera.look_at(focus)
		await w(.17)
		await dev.shot(prefix+str(i))
		b.queue_free()
		await get_tree().process_frame
	var hand=ViewModel.hand(0,"aperta")
	stage.add_child(hand)
	camera.position=Vector3(.16,.27,-.157)
	camera.look_at(Vector3(0,.008,.01))
	await w(.25)
	await dev.shot(prefix+"mano")
	hand.queue_free()
	var spider=MeshInstance3D.new()
	spider.mesh=Enemies._spider_mesh()
	var mt=ShaderMaterial.new()
	mt.shader=load("res://shaders/creature.gdshader")
	Patina.bank(mt)
	spider.material_override=mt
	stage.add_child(spider)
	camera.position=Vector3(1.69,1.18,2.93)
	camera.look_at(Vector3(0,.06,-.12))
	await w(.25)
	await dev.shot(prefix+"ragno")
	get_tree().quit()
