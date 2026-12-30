extends "res://tests/visita_borghi.gd"
## Eseguire con il profilo separato del tour e --fixed-fps 60.
var errori := 0
var prove := 0
func _ready():
	await super._ready()
	if not is_instance_valid(p): return
	p.bot={"x":1}
	var sito=int(dev.a.get("solo","0"))
	for i in punti.size():
		var v=punti[i]
		if not v.fossa or (sito and sito!=i+1): continue
		await visita(i-cursor)
		var a=v.pendio
		p.frozen=true
		var fondo=v.centro+v.base*(a+Vector3(0,-3.0,7.77))
		var attesa=0
		while not g.world.area_loaded(fondo) and attesa<3000:
			attesa+=1
			await get_tree().process_frame
		if attesa>=3000:
			errori+=1
			print("Caricamento incompleto ",i)
			continue
		await get_tree().physics_frame
		print("Sito ",i+1," ",v.piazza," letti ",v.letti," discesa ",a)
		if dev.a.has("foto"):
			await foto(v)
			continue
		for x in [0.0,-0.52,0.52]:
			var inizio=a+Vector3(x,-0.085,-2.62)
			var fine=a+Vector3(x,-3.0,7.77)
			await sposta(v,inizio)
			await vai(v,fine)
			await vai(v,inizio)
		# Attraversamento trasversale della vecchia scala e corsia centrale.
		var da=Vector3(signf(a.x)*5.45,-0.085,v.raggio-2.18)
		await sposta(v,da)
		await vai(v,Vector3(0,-0.085,da.z))
		await vai(v,Vector3(0,-0.09,v.raggio+4.0))
	print("Camminate ",prove," fallite ",errori)
	Net.leave()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit(0 if not errori and (prove or dev.a.has("foto")) else 1)

func sposta(v,q):
	p.frozen=true
	p.bot={"x":1}
	p.velocity=Vector3.ZERO
	p.mode=0
	p.global_position=v.centro+v.base*q+Vector3.UP*0.18
	p.frozen=false
	await w(0.35)

func vai(v,q):
	var meta=v.centro+v.base*q
	p.bot={"fwd":true}
	var aria=0
	var max_aria=0
	for j in 290:
		var d=meta-p.global_position
		p.yaw=atan2(-d.x,-d.z)
		p.pitch=0
		if Vector2(d.x,d.z).length()<0.21: break
		await get_tree().physics_frame
		aria=0 if p.is_on_floor() else aria+1
		max_aria=maxi(max_aria,aria)
	p.bot={"x":1}
	prove+=1
	if p.global_position.distance_to(meta)>0.42 or p.mode!=0 or max_aria>3:
		errori+=1
		print("OSTACOLO ",cursor+1," verso ",q," scarto ",v.base.inverse()*(meta-p.global_position)," aria ",max_aria," modo ",p.mode)

func foto(v):
	p.frozen=true
	p.torch_on=false
	g.hud.visible=false
	titolo.visible=false
	for c in p.cam.get_children():
		if c is Node3D: c.visible=false
	var cam=Camera3D.new()
	cam.fov=75
	g.add_child(cam)
	cam.make_current()
	var a=v.pendio
	luce.global_position=v.centro+v.base*(a+Vector3(0,2.4,-1.0))
	luce.light_energy=2.3
	var l=OmniLight3D.new()
	g.add_child(l)
	l.global_position=v.centro+v.base*(a+Vector3(-1.0,-1.15,7.6))
	l.light_energy=1.5
	l.omni_range=10
	l.light_color=Color(0.56,0.92,0.78)
	for vista in [[Vector3(0.45,1.66,-1.94),Vector3(-0.2,-1.85,4.0),"discesa"],[Vector3(0,-1.32,7.6),Vector3(0,0.42,-1),"ritorno"],[Vector3(1.75,1.7,-5.7),Vector3(1.6,0.27,0.4),"passaggio"]]:
		cam.global_position=v.centro+v.base*(a+vista[0])
		cam.look_at(v.centro+v.base*(a+vista[1]))
		await w(0.65)
		await dev.shot(vista[2])
	l.queue_free()
	cam.queue_free()
