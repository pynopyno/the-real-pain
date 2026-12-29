extends "res://tests/foto.gd"
func _ready():
	await get_tree().process_frame
	if dev.a.has("q"): main.profile.quality=int(dev.a.q); main._apply_opts()
	main._do_host(); Net.start_expedition(1000); g=main.game
	while g.loading(): await get_tree().process_frame
	p=g.player; var G=g.gen; g.hud._black=0
	var vp=get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp,true); var RI=RenderingServer
	var spots=[["bivacco",G.start_pos+Vector3.UP*0.1,G.path[1]]]
	for i in G._pa.size():
		if G._fl[i]==0.0 and G._ab[i].y<-30: spots.append(["pozzo",G.drop(G._pa[i-1]+Vector3.UP),G._pa[i]+G._ab[i]]); break
	for i in G._pa.size():
		if G._ra[i]>14.9 and G._fl[i]==0.0: spots.append(["abisso",G._pa[i]+G._ab[i]*0.3,G._pa[i]+G._ab[i]]); break
	var k=int(G.path.size()*0.55); spots.append(["galleria",G.drop(G.path[k]),G.path[k+1]])
	for s in spots:
		await put(s[1]); p.frozen=true; g.world.focus=s[1]
		for i in 25:
			if g.world._pending.is_empty(): break
			await get_tree().process_frame
		var d=(s[2]-(s[1]+Vector3.UP*1.6)).normalized(); p.yaw=atan2(-d.x,-d.z); p.pitch=asin(d.y)
		for i in 4: await get_tree().process_frame
		var t=Time.get_ticks_msec()
		for i in 4: await get_tree().process_frame
		t=(Time.get_ticks_msec()-t)/4
		var f=func(a,b): return RI.viewport_get_render_info(vp,a,b)
		print("PERF %-9s disegni %4d + ombre %4d | triangoli %5dk + ombre %5dk | blocchi caricati %d | fotogramma software %d ms"%[s[0],f.call(0,2),f.call(1,2),f.call(0,1)/1000,f.call(1,1)/1000,g.world.chunks.size(),t])
	get_tree().quit()
