extends "res://tests/meccaniche.gd"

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
	Net.start_expedition(1001,0.2)
	g=main.game
	while g.loading(): await get_tree().process_frame
	p=g.player
	var e=g.enemies
	e.sims.clear()
	e.bosses.b={}
	e.bosses.vis={}
	e.director.set_physics_process(false)
	var orig:Vector3=p.position+Vector3(0,0.25,4)
	var mask:=0
	var contact:=false
	for k in 162:
		if k%5==0:
			var a:=PackedFloat32Array()
			for i in 3:
				var pos:=orig+Vector3(3*i-3,0,k*0.026)
				a.append_array(PackedFloat32Array([310+i,pos.x,pos.y,pos.z,0,1,0,i*100+2]))
			a.append_array(PackedFloat32Array([Bosses.BASE+Bosses.MOTHER,orig.x,orig.y+1,orig.z+8-k*0.02,0,1,0,1000 if k<100 else 5000]))
			e._on_foes(a)
		await get_tree().process_frame
		for i in 3:
			var ctl=e._vis[310+i].gait
			if ctl.initialized and ctl.phase>0.0:mask|=1<<i
			if ctl.near_ground and ctl.pending==0:contact=true
		if e.bosses.vis.gait.initialized and e.bosses.vis.gait.phase>0:mask|=8
	ok("Tre taglie e Matriarca in movimento",mask==15,mask)
	ok("Campionamento attivo vicino al giocatore",contact)
	ok("Richiamo di attacco della Matriarca",e.bosses.vis.rear>0.95)
	var first:=Zombies.BASE+320
	var here:Vector3=p.position
	for j in 4:
		e._on_foes(PackedFloat32Array([first+j,here.x,here.y,here.z,0,0,0,100]))
	await get_tree().process_frame
	for j in 4:
		var avatar:Avatar=e.zombies.vis[first+j]
		var test_zone:float=[1.61,0.55,1.10,1.2][j]
		e.felt(["zombie",first+j,here+Vector3.UP*test_zone,Vector3.RIGHT,0.95])
		ok("Zona "+str(j),avatar._man.reaction.impulses[0].zone==[2,0,1,1][j])
	e.felt(["zombie",first,here+Vector3.UP,Vector3.BACK,0.8])
	var rig=e._vis[310].gait
	var node=e._vis[310].n
	for j in 3:
		e.felt(["spider",310,node.to_global(Vector3(0.21,0.11,0.20)),node.global_basis.x.normalized(),0.55])
	e.felt(["boss",Bosses.BASE,e.bosses.vis.n.position,Vector3.RIGHT,0.8])
	await w(0.10)
	ok("Ogni impulso, incluse raffiche",rig.impact.serial==3 and rig.impact.displacement.x>0.13 and rig.impact.leg[2]>0 and rig.impact.leg[3]==0)
	ok("Matriarca e altri ragni indipendenti",e.bosses.vis.gait.impact.serial==1 and e._vis[311].gait.impact.serial==0)
	ok("Doppio colpo zombie",e.zombies.vis[first]._man.reaction.serial==2)
	var stable:=true
	for j in 4:
		var man=e.zombies.vis[first+j]._man
		for bone in man.sk.get_bone_count():
			if not man.sk.get_bone_global_pose(bone).is_finite():stable=false
		if man.reaction.spine.length()<0.05:stable=false
	ok("Quattro scheletri con reazione",stable)
	var z={"id":first+2,"cool":0.0,"eye":10.0,"stun":0.0,"who":-Mates.BASE-50000,"pos":here,"wind":0.004}
	e.zombies._think(z,0.05,[[z.who,here+Vector3.UP*1.3+Vector3.FORWARD*0.15]])
	var zr=e.zombies.vis[first+2]._man.reaction
	await w(0.16)
	ok("Contatto da _think e richiamo braccia",zr.landed and zr.contact>0.63)
	z.wind=0.004
	e.zombies._think(z,0.05,[])
	await w(0.21)
	ok("Mancato con sbilanciamento",not zr.landed and zr.follow>0.72 and zr.contact==0)
	await w(0.225)
	ok("Fine impulsi",e.zombies.vis[first]._man.reaction.impulses.is_empty() and rig.impact.pulses.is_empty())
	for j in 3:e._on_foes(PackedFloat32Array([310+j,orig.x+j,orig.y,orig.z,0,1,0,j*100+2]))
	e._on_foes(PackedFloat32Array([Bosses.BASE,orig.x,orig.y,orig.z+8,0,1,0,1000]))

	var m=e._vis[310].gait.motion
	e._on_effect("spider_bite",[310,Vector3.BACK])
	ok("Morso sul ragno giusto",m.action==&"bite" and e._vis[311].gait.motion.action!=&"bite")
	await w(0.12)
	ok("Affondo",m.pose.y>0.28 and m.strike>0.75)
	e._on_effect("spider_aim",[310])
	e._on_effect("spit",[0,orig,orig+Vector3.BACK*7,310])
	await w(0.09)
	ok("Sputo e rinculo",m.action==&"spit" and m.pose.y< -0.15 and e._vis[310].tell==0.0)
	e._on_effect("web",[310,orig,orig+Vector3.BACK*8])
	ok("Tensione della tela",m.action==&"web")
	e._on_effect("boss_motion",["spit"])
	ok("Scarica della Matriarca",e.bosses.vis.gait.motion.action==&"spit")
	e._on_effect("boss_motion",["bite"])
	ok("Morso della Matriarca",e.bosses.vis.gait.motion.action==&"bite")
	e._on_effect("boss_motion",["leap",0.58,0.0])
	e._on_effect("leap",[0,orig,orig+Vector3.BACK*5,310,0.40])
	var airborne_frames:=0
	var first_light:=100
	var synced:=true
	var high:=0.0
	var low:=0.0
	var bounce:=0.0
	var second:=0.0
	for k in 87:
		if k%4==0:
			e._on_foes(PackedFloat32Array([310,orig.x,orig.y,orig.z+minf(5.0,k/4.8),0,1,0,12,Bosses.BASE,orig.x,orig.y,orig.z+10,0,1,0,1000]))
		await get_tree().process_frame
		if m.action==&"leap":
			high=maxf(high,m.pose.x)
			if not e.shots._trails.is_empty():
				var wake=e.shots._trails.back()
				if wake.n.visible:
					airborne_frames+=1
					first_light=mini(first_light,k)
					if wake.points.back().distance_to(e.shots._tail(e._vis[310].n))>0.001:synced=false
		if m.action==&"land":
			low=minf(low,m.pose.x)
			bounce=maxf(bounce,m.pose.x)
			if m.age>0.375:second=minf(second,m.pose.x)
	ok("Scia durante il balzo, sul modello interpolato",first_light<15 and airborne_frames>=10 and synced,[first_light,airborne_frames])
	ok("Scia dissolta",e.shots._trails.is_empty())
	ok("Slancio, compressione, rimbalzo, secondo contatto",high>0.43 and low< -0.115 and bounce>0.13 and second< -0.045,[high,low,bounce,second])
	ok("Ritorno alla camminata",m.action==&"" and e.bosses.vis.gait.motion.action==&"")
	e._die(310,orig)
	var body=e._dead.back()
	body.to=body.n.position-Vector3.UP*1.7
	var lift:=0.0
	for k in 100:
		await get_tree().process_frame
		if body.impact>=0:lift=maxf(lift,body.n.position.y-body.to.y)
	ok("Caduta sul dorso e assestamento",lift>0.075 and body.n.position.is_equal_approx(body.to),lift)
	print("TEST TRP finito, errori ",fails)
	main._drop_game()
	Net.leave()
	for kind in ["AudioStreamPlayer","AudioStreamPlayer3D","AudioStreamPlayer2D"]:
		for stream in get_tree().root.find_children("*",kind,true,false):
			stream.stop()
	for j in 100:
		await get_tree().process_frame
		OS.delay_msec(10)
	get_tree().quit(fails)
