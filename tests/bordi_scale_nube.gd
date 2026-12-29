extends "res://tests/meccaniche.gd"
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.start_expedition(int(dev.a.get("seed","1000")), float(dev.a.get("taglia", "1"))); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; await w(1)
	# dal bordo del pozzo: paletto a terra, corda, calata oltre lo spigolo, risalita e mantle
	var done = 0
	for i in g.gen._pa.size():
		if not (g.gen._fl[i] == 0.0 and g.gen._ab[i].y < -30): continue
		var top = g.gen._pa[i]; var from = g.gen._pa[i-1] + g.gen._ab[i-1]; var pre = g.gen._pa[i-1]
		var back = (Vector3(pre.x-from.x,0,pre.z-from.z)).normalized()
		# cerca pavimento vicino all'imbocco
		var st = g.gen.drop(from + back*1.0 + Vector3.UP*0.5, 6.0)
		if st.y < from.y - 5: print('skip bordo ',i); continue
		await put(st + Vector3.UP*0.4)
		if not p.is_on_floor(): print('skip aria ',i); continue
		done += 1
		var fl = p.ray(p.global_position+back*0.8+Vector3.UP, p.global_position+back*0.8-Vector3.UP*2)
		if fl.is_empty(): print('skip fl ',i); continue
		p.bag.put("piton", 9); p.bag.put("rope", 2)
		Net.place("piton", {"pos":fl.position,"n":fl.normal,"q":1.0}); await w(0.1); var pid=0
		for k in Net.objs: if Net.objs[k].kind=="piton": pid=k
		Net.place("rope", {"piton":pid}); await w(0.1); var rid = Net.rope_on(pid)
		p.grab_rope(rid, 0.5); await w(0.2)
		back = Vector3(p.global_position.x-top.x,0,p.global_position.z-top.z).normalized(); p.yaw = atan2(back.x, back.z); p.bot={"fwd":true}; var y0 = p.global_position.y
		for k in 60*6:
			await get_tree().physics_frame
			if p.hang(): break
		p.bot={"x":1}; await w(1)
		if not p.hang(): print("  (pozzo ", i, " non appeso, y ", y0-p.global_position.y, ")"); p.untie(); continue
		p.bot={"back":true}; await w(4); p.bot={"x":1}; await w(0.5)
		var yb = p.global_position.y; var pv = p.tie.piv.size()
		p.hp = 1e6; p.stamina = 100; p.yaw = atan2(-back.x,-back.z); p.bot={"fwd":true}
		var got=false
		for k in 60*22:
			p.hp = 1e6; p.stamina = 100
			await get_tree().physics_frame
			if p.is_on_floor() and p.global_position.y > y0-1.6: got=true; break
		ok("pozzo %d: bordo, calata %.1f m, risalita e mantle" % [i, y0-yb], got, "pivot %d  y finale %.1f vita %.0f modo %d" % [pv, p.global_position.y-y0, p.hp, p.mode])
		p.untie(); p.bot={"x":1}
		if done >= 9: break
	# scala
	for r in 40:
		var i = randi() % (g.gen.path.size()-1); var q = g.gen.path[i]
		await put(g.gen.drop(q)+Vector3.UP*0.3)
		if not p.is_on_floor(): continue
		var found=false
		for a in 12:
			p.yaw=a*0.52; p.pitch=0.75; await get_tree().process_frame; await get_tree().physics_frame
			var gh = g.ladder_ghost(p)
			if gh.ok and gh.b.y-gh.a.y > 2.5: found=true; Net.place("ladder", {"a":gh.a,"b":gh.b}); break
		if found:
			await w(0.2); var lid=0
			for k in Net.objs: if Net.objs[k].kind=="ladder": lid=k
			var L=Net.objs[lid].data; p.grab_ladder(lid); var y=p.global_position.y; p.bot={"fwd":true}; await w(3); ok("scala: sale", p.global_position.y>y+1.5, "%.1f di %.1f" % [p.global_position.y-y, L.b.y-L.a.y]); break
	# cadute
	p.untie(); p.bot={"x":1}; p.mode=0
	# lancio melma e paura
	p.torch_on=false; p.fear=0; await w(10); ok("al buio la paura sale", p.fear>3, p.fear); await tap("slime"); await w(0.1); await tap("use"); await w(2); ok("melma attaccata", g._balls.size()==1 and g._balls[0].stuck)
	# nube
	Net._elapsed = 39.9*60; p.hp=100; await w(3); ok("la nube fa danno", p.hp<95, p.hp)
	Net._elapsed = 0
	print("FALLITI ", fails); get_tree().quit()
