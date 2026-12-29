extends "res://tests/meccaniche.gd"
func put(pos):
	p.untie(); p.mode=0; p.velocity=Vector3.ZERO; p.frozen=true; p.global_position=pos; p.bot={"x":1}; g.world.focus=pos
	var c=CaveGen.cell(pos)
	for x in range(-4,5): for y in range(-4,5): for z in range(-4,5):
		var k=c+Vector3i(x,y,z)
		if g.gen.has_cell(k) and not g.world.chunks.has(k) and not g.world._pending.has(k):
			var r=CaveWorld.build(g.gen,k); r.id=0; r.key=k; g.world._attach(r)
	await get_tree().physics_frame; await get_tree().physics_frame
	p.frozen=false; p.hp=100; p.stamina=100
func _process(_d):
	fr+=1
	if false: print('fr ',fr,' ',Time.get_ticks_msec(),' chunk ',g.world.chunks.size() if g and is_instance_valid(g) else 0,' pend ',g.world._pending.size() if g else 0)
var fr=0
func snap(n, pos, look, pre=null):
	print("s1 ",Time.get_ticks_msec()); await put(pos); print("s2 ",Time.get_ticks_msec()); g.hud._intro = 0; g.hud._black = 0; g.hud._msgs.clear(); p.frozen=true
	if pre:
		pre.call()
		for q in 300: g._update_balls(1.0/60)
	p.yaw = atan2(-(look-pos).x, -(look-pos).z); var d=(look-(pos+Vector3.UP*1.6)).normalized(); p.pitch=asin(d.y)
	pass
	print("s3 ",Time.get_ticks_msec())
	await get_tree().create_timer(0.5).timeout   # laghi e oggetti lontani si accendono ogni 0,25 s
	for i in 3:
		await get_tree().process_frame; print("f ",Time.get_ticks_msec())
	await dev.shot(n)
	pass
func _ready():
	pass
	await get_tree().process_frame
	main._do_host(); Net.start_expedition(int(dev.a.get("seed","1000"))); g=main.game
	while g.loading(): await get_tree().process_frame
	p=g.player; p.torch_on=true; var G=g.gen
	var want=dev.a.get("only","").split(",",false)
	var sh=-1; var ab=-1; var sq=-1
	for i in G._pa.size():
		if G._fl[i]==0.0 and sh<0 and G._ab[i].y<-30: sh=i
		if G._ra[i]>14.9 and G._fl[i]==0.0: ab=i
		if absf(G._ra[i]-1.65)<0.01 and sq<0: sq=i
	print("indici ",sh," ",ab," ",sq)
	if "bivacco" in want: await snap("bivacco", G.drop(G.start_pos+Vector3(-3,1,-3))+Vector3.UP*0.1, G.rests[0].pos+Vector3.UP*0.6)
	if "ristoro" in want:
		for r in G.rests.slice(1,4):
			var q=G.drop(r.pos+Vector3(2.6,1.5,2.2)); await snap("ristoro%d"%G.rests.find(r), q, r.pos+Vector3.UP*0.4)
	if "pozzo" in want:
		var top=G._pa[sh]; var t=G.march(top+Vector3.DOWN*6, Vector3(1,0,0), 30); var at=top+Vector3(t-1.0,-7,0)
		Net.place("piton", {"pos":top+Vector3(t-0.2,-1.5,0),"n":Vector3(-1,0,0),"q":1.0}); await w(0.2); Net.place("rope", {"piton":1}); await w(0.2)
		await snap("pozzo", at, top+Vector3(-1,-26,0), func(): 
			pass
			for k in 5: g._on_effect("slime",[top+Vector3(0,-14-k*9,0), Vector3(randf_range(-9,9),0,randf_range(-9,9)),1]))
		p.frozen=true; await w(1)
	if "abisso" in want: 
		var c=G._pa[ab]+G._ab[ab]*0.35; var t=G.march(c, Vector3(1,0,0), 60); await snap("abisso", c+Vector3(t-1.5,0,0), c+Vector3(-10,-30,0), func():
			for k in 9: g._on_effect("slime",[c+Vector3(0,-6-k*5,0), Vector3(randf_range(-22,22),0,randf_range(-22,22)),1]))
	if "strettoia" in want: await snap("strettoia", G.drop(G._pa[sq])+Vector3.UP*0.05, G._pa[sq]+G._ab[sq]*0.9)
	if "corpo" in want:
		for i in G.caches.size():
			if G.caches[i].kind=="corpse" and i%3==0: await snap("corpo", G.drop(G.caches[i].pos+Vector3(2,1.2,1.2)), G.caches[i].pos+Vector3.UP*0.2); break
	if "braciere" in want:
		g._on_lit(0); await snap("braciere", G.drop(G.braziers[0]+Vector3(6,2,4)), G.braziers[0]+Vector3.UP*2)
	if "hall" in want:
		for i in [5, 12, 20]:
			var H=G.halls[i]; var d=Vector3(cos(H.h),0,sin(H.h)); await snap("hall%d"%i, G.drop(Vector3(H.pos.x,H.floor+3,H.pos.z)-d*H.r*0.95)+Vector3.UP*0.1, H.pos+d*H.r*0.5-Vector3.UP*2)
	if "lago" in want:
		# dal centro, a galla, guardando la riva piu' lontana
		for i in 3:
			var L=G.lakes[i*3]; await snap("lago%d"%i, L.pos+Vector3.UP*(0.2-Bal.SWIM_DEPTH), L.pos+Vector3(5.0,-0.6,1.0))
	if "cascata" in want:
		for L in G.lakes:
			if L.fall.is_empty(): continue
			var d=(L.pos-L.fall[2]); d.y=0; await snap("cascata", G.drop(L.fall[2]+d.normalized()*7.0+Vector3.UP*2)+Vector3.UP*0.1, L.fall[1].lerp(L.fall[2],0.5)); break
	if "fiume" in want:
		for R in G.rivers:
			if not R.push: continue
			var i=int(R.pts.size()*0.5); await snap("fiume", G.drop(R.pts[i])+Vector3.UP*0.1, R.pts[i+3]-Vector3.UP*0.5); break
	if "nascosto" in want:
		for q in [G.heaps[0]]:
			var H=G.halls[0]
			for x in G.halls: if x.pos.distance_to(q)<H.pos.distance_to(q): H=x
			var d=(H.pos-q); d.y=0; await snap("nascosto", G.drop(q+d.normalized()*6.0+Vector3.UP*2)+Vector3.UP*0.1, q+Vector3.UP)
	if "gallerie" in want:
		for k in [0.3,0.55,0.85]:
			var i=int(G.path.size()*k); while i<G.path.size()-2 and absf(G.path[i+1].y-G.path[i].y)>12: i+=1
			await snap("galleria%d"%int(k*100), G.drop(G.path[i]), G.path[i+1])
	if "nube" in want:
		Net._elapsed=12*60; var y=g.toxic_y(); var best=0
		for i in G.path.size(): if absf(G.path[i].y-(y-9))<absf(G.path[best].y-(y-9)): best=i
		await snap("nube", G.drop(G.path[best]), Vector3(G.path[best].x+3,y,G.path[best].z+3)); Net._elapsed=0
	if "parete" in want:
		var c=G._pa[sh]+G._ab[sh]*0.4; var t=G.march(c, Vector3(1,0,0), 30); await put(c+Vector3(t-0.7,-1,0)); await aim(c+Vector3(t,0.8,0)); await tap("grab"); p.bot={"fwd":true}; await w(1.0); p.bot={"x":1}; g.hud._msgs.clear()
		await tap("use"); pass; await w(0.3); await dev.shot("parete")
		# avatar in parete e appeso
		var pos=p.global_position; var n=p.wall_n; p.hammer={}
		Net.players[7]={"name":"Marta","color":Color(0.85,0.47,0.08),"status":"cave","ready":false,"loot":0,"depth":0.0}
		var side=n.cross(Vector3.UP)
		var s=[pos+side*2.6-n*0.0+Vector3.UP*0.4, 0.0,0.2,1,true,"piton",80.0,0,PackedVector3Array(),0.5,n]; Net.states[7]=s; g._on_state(7,s); await w(0.6)
		g._scam.global_position=pos+n*3.4+side*1.2+Vector3.UP*1.6; g._scam.look_at(pos+side*1.6+Vector3.UP*1.1); g._scam.make_current(); await w(0.3); await dev.shot("compagno")
	get_tree().quit()
