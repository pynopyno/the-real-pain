extends "res://tests/meccaniche.gd"
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.start_expedition(int(dev.a.get("seed","1000")), 0.5); g=main.game
	while g.loading(): await get_tree().process_frame
	p=g.player; Net.cloud=3; for x in [g.enemies, g.enemies.director, g.enemies.raiders, g.enemies.zombies]: x.set_physics_process(false)
	var G=g.gen; var rng=RandomNumberGenerator.new(); rng.seed=5
	var tot=0; var stuck=0; var lost=0; var sum=0.0; var top=0
	var sh=[]
	for i in G._pa.size(): if G._fl[i]==0.0 and G._ab[i].y<-30: sh.append(i)
	for k in int(dev.a.get("prove", "48")):
		var i=sh[k%mini(6,sh.size())]; var c=G._pa[i]+G._ab[i]*rng.randf_range(0.2,0.85); var a=rng.randf()*TAU; var d=Vector3(cos(a),0,sin(a)); var t=G.march(c,d,40)
		if t<2: continue
		await put(c+d*(t-0.65)-Vector3.UP*1.1)
		await aim(c+d*(t+1)); await tap("grab")
		# prima finisce la frenata della caduta, poi si misura la salita
		while p.mode==1 and p._brake>0: await get_tree().physics_frame
		if p.mode!=1: continue
		tot+=1; var y=p.global_position.y; p.bot={"fwd":true}; var end="ok"; var ly=y; var st=0
		for f in 300:
			p.stamina=100; await get_tree().physics_frame
			if p.mode==0 and p.is_on_floor(): end="cima"; break
			if p.mode==0 and p._air_t>0.6: end="perso"; break
			if f%60==59:
				if absf(p.global_position.y-ly)<0.25 and p.mode==1: st+=1
				ly=p.global_position.y
		var dy=p.global_position.y-y
		if end=="cima": top+=1
		elif end=="perso": lost+=1
		elif st>=2:
			stuck+=1; print("  incastro ",p.global_position," n ",p.wall_n," dy %.2f roccia %d sdf %.2f"%[dy,p.rock,G.sdf(p.chest())])
		sum+=dy; p.bot={"x":1}
	print("prove ",tot," incastri ",stuck," persi ",lost," in cima a cenge ",top," salita media %.1f m in 5 s"%(sum/tot)); get_tree().quit()
