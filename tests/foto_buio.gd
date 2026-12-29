extends "res://tests/meccaniche.gd"
## Schermate al buio: funghi guida, torcia, occhi, vampata, esploratori, pieghe (con finestra). Finiscono in user://
func look(at):
	var d = (at - p.cam.global_position).normalized(); p.yaw = atan2(-d.x,-d.z); p.pitch = asin(clampf(d.y,-1,1))
func stand(at): await put(at); p.frozen = true; p.global_position = at
func shot(n): p.hurt_fx = 0; p.shake = 0; p.hp = 100; g.hud._intro = 0.0; await dev.shot(n)
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.start_expedition(int(dev.a.get("seed","1001")), float(dev.a.get("taglia", "1"))); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; var E = g.enemies; var G = g.gen; E.director.set_physics_process(false); p.torch_fuel = 999.0
	var L = G.links.filter(func(l): return l.safe and l.kind == "galleria" and l.pts.size() > 6)
	for i in 2:
		var pts = L[i*4+1].pts; await stand(G.drop(pts[2]) + Vector3.UP*0.1); look(G.drop(pts[4]) + Vector3.UP); p._select(i)
		p.torch_on = false; await w(0.6); await shot("b%d_spenta" % i); p.torch_on = true; await w(0.6); await shot("b%d_accesa" % i)
	p.torch_on = false
	# sala con ragni delle tre taglie
	var H = G.halls[3]; await stand(G.drop(H.pos) + Vector3.UP*0.1); await w(0.5)
	var n = {"pos": p.chest(), "n": Vector3.UP, "sp": [], "max": 0, "grow": 0.0, "mad": 0.0, "f": 1.0, "hall": 3, "alert": 20.0}
	E.nests.push_front(n)
	for i in 6: E._spawn(n)
	E.set_physics_process(false); var D = Vector3.RIGHT; var bl = 0.0
	for i in 24:
		var d = Vector3.RIGHT.rotated(Vector3.UP, i*TAU/24); var m = 40.0
		for a in [-0.25, 0.0, 0.25]: var r = G.march(p.chest(), d.rotated(Vector3.UP, a), 40.0); m = minf(m, r if r >= 0 else 40.0)
		if m > bl: bl = m; D = d
	var X = D.cross(Vector3.UP); var step = minf(bl - 4.0, 13.0) / 6.0; print("spazio ", bl); look(p.chest() + D*8 - Vector3.UP*1.2)
	for i in 6:
		var s = n.sp[i]; s.size = i % 3; s.hov = 0.32*Bal.SPIDER_SIZES[s.size].scale; s.pos = G.drop(p.chest() + D*(3.5 + i*step) + X*(i%3-1)*(1.0+i*0.25)) + Vector3.UP*s.hov; s.up = Vector3.UP
	for i in 30: E._broadcast(); await get_tree().process_frame
	await shot("b_occhi"); p.torch_on = true; await w(0.5); E._broadcast(); await shot("b_occhi_torcia"); p.torch_on = false; await w(0.2)
	p._select(1); await w(0.5); E._broadcast(); p._gun_t = 0; p.mags.shotgun = 5; p._fire(Bal.WEAPONS.shotgun, "shotgun"); p.shake = 0; await get_tree().process_frame; await get_tree().process_frame; await shot("b_vampata")
	# esploratori con la loro torcia
	E.sims.clear(); var R = E.raiders; var q = p.global_position; for k in [0, 1]: R.ambush(q + D*minf(bl-2, 9) + X*(k*2-1)*2.0 + Vector3.UP, 1, n)
	R.set_physics_process(false)
	for gr in R.groups.slice(-2): for m in gr.men: m.yaw = atan2(D.x, D.z) + (0.6 if gr == R.groups[-1] else 0.12)
	for i in 40: E._broadcast(); await get_tree().process_frame
	look(q + D*9 + Vector3.UP*1.0); await w(0.3); E._broadcast(); await shot("b_esploratori")
	# piega nel soffitto vista da sotto
	var c = 0
	for k in G.nooks:
		for x in G.nooks[k]:
			if c >= 2 or (x[2].y > 0) != (c == 0): continue
			var at = G.drop(x[1]) + Vector3.UP*0.1; var side = Vector3(3,0,0); if G.march(x[1], side.normalized(), 4) >= 0 and G.march(x[1], side.normalized(), 4) < 3.4: continue
			await stand(G.drop(x[1] + side) + Vector3.UP*0.1); p.torch_on = true; look(x[0]); await w(0.6); await shot("b_piega%d" % c); c += 1
	# parete con arma
	p.torch_on = false; p.set_physics_process(false); p.mode = 1; p.wall_n = p.cam.global_basis.z; p._select(0); await w(0.8); await shot("b_parete")
	get_tree().quit()
