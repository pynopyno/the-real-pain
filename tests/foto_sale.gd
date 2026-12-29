extends "res://tests/foto_buio.gd"
## Schermate di sale lungo i tunnel, buchi, nicchie, ragnatele e sputi (con finestra). Finiscono in user://
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.start_expedition(int(dev.a.get("seed","1001")), float(dev.a.get("taglia", "0.2"))); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; var E = g.enemies; var G = g.gen; E.director.set_physics_process(false); p.torch_fuel = 999.0
	for s in E.sims.values(): s.nest.sp.erase(s)
	E.sims.clear(); E.raiders.groups.clear(); E.raiders.men.clear()
	var R = G.rooms.filter(func(x): return x.has("fwd")); R.sort_custom(func(a, b): return a.r < b.r)
	for i in 3:
		var X = R[[3, R.size()/2, R.size()-3][i]]; await stand(G.drop(X.pos - X.fwd*X.r*0.9) + Vector3.UP*0.1); look(X.pos + Vector3.UP)
		p.torch_on = true; await w(0.6); await shot("s_sala%d" % i); g.dev_bright(true) if g.has_method("dev_bright") else null
	var i2 = 0
	for l in G.links:
		if l.kind != "buco" or i2 >= 3: continue
		var A = l.pts[0]; var e = Vector3.ZERO
		for k in 12:
			var q = A + Vector3.RIGHT.rotated(Vector3.UP, k*TAU/12)*5.2 + Vector3.UP
			if G.sdf(q) < -1.0 and G.march(q, (A-q).normalized(), 5.0) < 0: e = q
		if e == Vector3.ZERO: continue
		await stand(G.drop(e) + Vector3.UP*0.1); look(A + Vector3.DOWN*2.0); p.torch_on = i2 != 1; await w(0.7); await shot("s_buco%d" % i2); i2 += 1
	i2 = 0
	for n in G.niches:
		if i2 >= 2: break
		var f = G.drop(Vector3(n.from.x, n.from.y, n.from.z)) + Vector3.UP*0.1
		if not E.raiders.sees(f + Vector3.UP*1.6, n.lip + (f - n.lip).normalized()): continue
		await stand(f); look(n.lip); p.torch_on = false; await w(0.7); await shot("s_nicchia%d" % i2); p.torch_on = true; await w(0.4); await shot("s_nicchia%d_torcia" % i2); i2 += 1
	# tiri, in una hall
	var H = G.halls[3]; await stand(G.drop(H.pos) + Vector3.UP*0.1); await w(0.5); p.torch_on = true; var D = Vector3.RIGHT; var bl = 0.0
	for i in 24:
		var d = Vector3.RIGHT.rotated(Vector3.UP, i*TAU/24); var m = 40.0
		for a in [-0.25, 0.0, 0.25]: var r = G.march(p.chest(), d.rotated(Vector3.UP, a), 40.0); m = minf(m, r if r >= 0 else 40.0)
		if m > bl: bl = m; D = d
	var X2 = D.cross(Vector3.UP); var n = {"pos": p.chest(), "n": Vector3.UP, "sp": [], "max": 0, "grow": 0.0, "mad": 0.0, "f": 0.5, "hall": 3, "alert": 20.0}
	E.nests.append(n); E.set_physics_process(false)
	for i in 3: E._spawn(n); n.sp[i].size = i; n.sp[i].hov = 0.32*Bal.SPIDER_SIZES[i].scale; n.sp[i].pos = G.drop(p.chest() + D*7.0 + X2*(i-1)*2.6) + Vector3.UP*n.sp[i].hov; n.sp[i].up = Vector3.UP
	look(p.chest() + D*7 - Vector3.UP*1.2); print("spazio ", bl)
	for i in 30: E._broadcast(); await get_tree().process_frame
	E.shots.web(n.sp[1].id, n.sp[1].pos + Vector3.UP*0.4, p.chest() + X2*1.3); await w(0.3); E._broadcast(); await shot("s_ragnatela"); p.torch_on = false; await w(0.6)
	for i in 3: E.shots.spit(i, n.sp[i].pos + Vector3.UP*0.5, p.chest() + X2*(i-1)*1.9 + Vector3.UP*0.3 - D*4)
	await w(0.2); E._broadcast(); await shot("s_sputi"); await w(1.0); look(p.chest() - D*4); await shot("s_macchie"); get_tree().quit()
