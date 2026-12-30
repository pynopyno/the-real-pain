extends "res://tests/foto_varieta.gd"
var cam
var key
func view(eye, at, name_, energy, shade, dist_=14.0):
	p.global_position=eye-Vector3.UP*1.5
	g.world.focus=eye
	cam.global_position=eye
	cam.look_at(at,Vector3.BACK if absf(eye.direction_to(at).y)>.999 else Vector3.UP)
	key.global_position=eye + Vector3.UP*0.57 - cam.global_basis.z*.38 + cam.global_basis.x*.62
	key.light_color=shade
	key.omni_range=dist_
	key.light_energy=energy
	var ct=0
	while ct<480 and not g.world.area_loaded(eye):
		await get_tree().process_frame
		ct+=1
	await w(.55)
	await dev.shot("str_"+name_)
func _ready():
	await get_tree().process_frame
	var peer:=ENetMultiplayerPeer.new()
	peer.set_bind_ip("127.0.0.1")
	if peer.create_server(0,1)!=OK:
		get_tree().quit(2)
		return
	multiplayer.multiplayer_peer=peer
	Net.players={1:Net._new_player("Prova",Net.my_color,Net.my_body)}
	Net.cloud=Bal.CLOUD_OFF
	Net.borghi=Vector4i(100,100,20,100)
	Net.limite_borghi=-1
	Net.start_expedition(1001,0.2)
	g=main.game
	while g.loading(): await get_tree().process_frame
	p=g.player
	p.bot={"x":1}
	still()
	p.frozen=true
	g.hud._intro=0
	p.torch_on=true
	await w(.75)
	await dev.shot("str_inizio")
	g.hud.visible=false
	for i in mini(3,g.gen.links.size()):
		var link=g.gen.links[i]
		var j=link.pts.size()/2
		if j+1>=link.pts.size():continue
		p.global_position=link.pts[j]-Vector3.UP*1.52
		g.world.focus=p.global_position
		var clock=0
		while not g.world.area_loaded(p.global_position) and clock<450:
			await get_tree().process_frame
			clock+=1
		await aim(link.pts[j+1]-Vector3.UP*.43)
		await w(.4)
		await dev.shot("str_gioco%d"%i)
	p.torch_on=false
	cam=Camera3D.new()
	cam.fov=71
	g.add_child(cam)
	cam.make_current()
	for c in p.cam.get_children():
		if c is Node3D: c.visible=false
	key=OmniLight3D.new()
	key.shadow_enabled=true
	g.add_child(key)
	var warm=Color(1.0,.87,.7)
	var cool=Color(.74,.87,1.)
	var G=g.gen
	print("case ",G.homes.size()," borghi ",G.borghi.size()," vault ",G.vaults.size())
	for i in mini(3,G.links.size()):
		var l=G.links[i]
		var j=l.pts.size()/2
		if j+1>=l.pts.size():continue
		var eye=l.pts[j]
		await view(eye,l.pts[j+1]-Vector3.UP*.38,"via%d"%i,4.0,warm)
		var target=eye+(l.pts[j+1]-eye).rotated(Vector3.UP,1.05)
		await view(eye,target,"parete%d"%i,2.4,cool)
		if i==1:
			var dir=eye.direction_to(target)
			dir.y=0
			dir=dir.normalized()
			var right=dir.cross(Vector3.UP)
			var fl=G.drop(eye+dir*3.25+right*.04,8)
			var ray=PhysicsRayQueryParameters3D.create(fl+Vector3.UP*1.1,fl-Vector3.UP*1.2,1)
			var hit=cam.get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty(): fl=hit.position
			var person=Body.make(0, Color(.48,.16,.09))
			g.add_child(person)
			person.global_position=fl
			person.rotation.y=atan2(-dir.x,-dir.z)-.47
			for f in 18: person.pose(.033,"walk",Vector3(0,0,-1.3),false,.05,0.,"")
			var rim=OmniLight3D.new()
			g.add_child(rim)
			rim.global_position=fl+dir*.82+Vector3.UP*2.-right*1.14
			rim.light_color=Color(1.,.63,.32)
			rim.omni_range=7.
			rim.light_energy=2.
			await view(eye-right*.66,eye+dir*4.4+right*.48-Vector3.UP*.42,"esploratore",1.9,cool)
			person.queue_free()
			rim.queue_free()
			var spider=MeshInstance3D.new()
			spider.mesh=Enemies._spider
			spider.material_override=g.enemies._mat
			g.add_child(spider)
			spider.global_position=fl+Vector3.UP*.16
			spider.rotation.y=atan2(dir.x,dir.z)+PI-.12
			await view(fl+Vector3.UP*.76-dir*2.32+right*.48,fl+Vector3.UP*.43,"ragno",1.65,Color(.97,.87,.74))
			spider.queue_free()
			if dev.a.has("breve"):
				get_tree().quit()
				return
	for i in [3,5,11,17]:
		if i>=G.links.size(): continue
		var l=G.links[i]
		var j=l.pts.size()/2
		if j+1>=l.pts.size():continue
		var eye=l.pts[j]
		await view(eye,l.pts[j+1]-Vector3.UP*.23,"abisso%d"%i,3.8,Color(1.,.94,.85))
	var count=0
	for h in G.homes:
		if h.get("style","")!="tempio": continue
		var b=h.inv.inverse()
		await view(h.pos+b*Vector3(1.,1.7,5.),h.pos+Vector3.UP*2.35,"tempio%d"%count,7.5,warm)
		await view(h.pos+b*Vector3(.32,1.52,1.55),h.pos+b*Vector3(-.68,1.86,-1.5),"rilievo%d"%count,2.3,warm)
		count+=1
		if count>=2: break
	for v in G.vaults:
		var b=Basis(Vector3.UP,v.yaw)
		await view(v.pos+b*Vector3(.19,1.38,2.02),v.pos+Vector3.UP*1.12,"segreto%d"%count,.85,warm)
		count+=1
		if count>=4:break
	count=0
	for v in G.borghi:
		if v.posti==0 or v.ali.size()<2: continue
		var b=v.base
		var o=v.centro
		var r=v.raggio
		await view(o+b*Vector3(0,2.1,r-.65),o+Vector3.UP*1.4,"borgo%d"%count,9.,cool,26.)
		var h=G.homes[v.ali[1]]
		var base=h.inv.inverse()
		var porta=h.pos+base*Vector3((h.nx/2)*Homes.M,0,0)
		await view(porta+base*Vector3(1.45,1.56,5.25),porta+Vector3.UP*.91,"casa%d"%count,5.,warm)
		count+=1
		if count>=3: break
	var triangles=0
	var phys=0
	var chunks=0
	for root in g.world.chunks.values():
		if root==null:continue
		for child in root.get_children():
			if child is MeshInstance3D and child.material_override==g.world.rock_mat:
				triangles+=child.mesh.surface_get_array_index_len(0)/3
				chunks+=1
			if child is CollisionShape3D and child.shape is ConcavePolygonShape3D:
				phys+=child.shape.get_faces().size()/3
	print("Geometria visibile ",triangles," fisica ",phys," blocchi ",chunks)
	if ItemIcon.sheet: ItemIcon.sheet.get_image().save_png("user://str_icone.png")
	get_tree().quit()

