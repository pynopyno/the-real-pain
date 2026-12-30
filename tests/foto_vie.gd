extends "res://tests/visita_borghi.gd"
func _ready():
	await super._ready()
	if not is_instance_valid(p): return
	p.frozen=true
	p.bot={"x":1}
	p.torch_on=false
	g.hud.visible=false
	titolo.visible=false
	for c in p.cam.get_children():
		if c is Node3D: c.visible=false
	var cam=Camera3D.new()
	cam.fov=75
	g.add_child(cam)
	cam.make_current()
	var v=punti[cursor]
	print("FOTO ",v.forma," ",v.posti," ",v.centro," ",v.base," ",v.vie)
	var b=v.base
	var o=v.centro
	var viste=[]
	if v.forma=="loggia":
		var h=g.gen.halls[v.sito]
		var vista=v.vista
		var occhio=Vector3(h.pos.x,h.floor+2.4,h.pos.z)
		print("HALL ",occhio," loggia ",vista)
		viste.append([occhio,vista,"parete"])
		viste.append([vista+b*Vector3(1,-3.95,12),vista+Vector3.UP*0.4,"sotto"])
		viste.append([vista+b*Vector3(0,1.66,-3.5),occhio,"affaccio"])
		viste.append([o+b*Vector3(0,1.66,v.raggio-3.5),vista+Vector3.UP*1.35,"strada"])
	else:
		var t=v.vie.back()
		viste.append([t.a+t.b*Vector3(0.1,1.63,-0.65),t.a+t.b*Vector3(0,1.31,7.0),"varco"])
		viste.append([t.a+t.b*Vector3(0,1.66,3.2),t.a+t.b*Vector3(0,1.36,8.0),"interno"])
		viste.append([t.a+t.b*Vector3(0,1.65,7.65),t.a+t.b*Vector3(0,1.26,-1.0),"versop"])
	for el in viste:
		var eye=el[0]
		var look=el[1]
		g.world.focus=eye
		cam.global_position=eye
		cam.look_at(look)
		var frames=0
		while not g.world.area_loaded(eye) and frames<3000:
			await get_tree().process_frame
			frames+=1
		luce.global_position=eye+Vector3.UP*0.23
		luce.light_energy=2.2
		luce.omni_range=19
		var f=OmniLight3D.new()
		g.add_child(f)
		f.light_color=Color(0.95,0.73,0.49)
		f.light_energy=2.6
		f.omni_range=16
		f.global_position=look+Vector3.UP*0.45
		if el[2] in ["parete","sotto"]: f.global_position+=b.z*2.7
		await w(0.55)
		await dev.shot(el[2])
		f.queue_free()
	get_tree().quit()
