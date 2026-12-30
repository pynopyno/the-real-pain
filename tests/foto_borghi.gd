extends "res://tests/foto_varieta.gd"
## Eseguire esclusivamente su una copia con nome applicazione diverso. Luce di lavoro facoltativa.
func _ready():
	await get_tree().process_frame
	main._ident()
	if Net.host(0)!="":
		get_tree().quit(2)
		return
	Net._udp.close()
	Net._udp=null
	main._borghi_ui()
	await w(0.35)
	await dev.shot("regole")
	main._lobby()
	Net.borghi=Vector4i(100,100,20,100)
	Net.limite_borghi=-1
	Net.cloud=3
	Net.start_expedition(int(dev.a.get("seed","1001")),0.2)
	g=main.game
	while g.loading(): await get_tree().process_frame
	p=g.player
	p.bot={"x":1}
	still()
	p.frozen=true
	g.hud.visible=false
	var cam=Camera3D.new()
	cam.fov=78
	g.add_child(cam)
	cam.make_current()
	for c in p.cam.get_children():
		if c is Node3D: c.visible=false
	var n=0
	for v in g.gen.borghi:
		if v.posti==0 or (v.piazza!=dev.a.get("piazza",v.piazza)): continue
		var b=v.base
		var o=v.centro
		var r=v.raggio
		var eye=o+b*Vector3(0,2.1,r-0.65)
		p.global_position=eye-Vector3.UP*1.6
		g.world.focus=eye
		cam.global_position=eye
		cam.look_at(o+Vector3.UP*1.4)
		var count=0
		while count<1100 and (not g.world.area_loaded(eye) or not v.ali.all(func(i):return g.world.homes.get(i)!=null)):
			await get_tree().process_frame
			count+=1
		var light=OmniLight3D.new()
		g.add_child(light)
		light.global_position=o+Vector3.UP*4.2
		light.omni_range=30
		light.light_energy=float(dev.a.get("luce","0"))
		await w(0.55)
		print("Borgo ",n," ",v)
		await dev.shot("borgo%d"%n)
		var h=g.gen.homes[v.ali[1]]
		var base=h.inv.inverse()
		var porta=h.pos+base*Vector3((h.nx/2)*Homes.M,0,0)
		cam.global_position=porta+base*Vector3(1.45,1.56,5.25)
		cam.look_at(porta+Vector3.UP*0.91)
		await w(0.4)
		await dev.shot("ingresso%d"%n)
		n+=1
		light.queue_free()
		if n>=int(dev.a.get("quante","2")): break
	get_tree().quit()
