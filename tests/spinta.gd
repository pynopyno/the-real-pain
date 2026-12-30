extends "res://tests/meccaniche.gd"
## Spinta con Spazio dalla parete: si va all'indietro lungo lo sguardo, dalla presa e appesi alla corda.
func flat(v): return Vector2(v.x, v.z).normalized()
func _ready():
	await get_tree().process_frame; main._do_host(); Net.start_expedition(int(dev.a.get("seed", "1000")), 1.0); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p._safe = 1e6; var G = g.gen; for s in [g.enemies, g.enemies.zombies, g.enemies.director, g.enemies.raiders]: s.set_physics_process(false)
	p.yaw = 0.0; p.pitch = 0.0; ok("dritto: dritto indietro", p.shove(Vector3.BACK).is_equal_approx(Vector3.BACK))
	p.yaw = 0.7; ok("di sbieco: stesso angolo", absf(p.shove(Vector3.BACK).angle_to(Vector3.BACK) - 0.7) < 0.01)
	p.yaw = 1.5; ok("quasi di taglio: comunque in fuori", p.shove(Vector3.BACK).z > 0.2); p.yaw = PI; ok("di spalle: via dalla parete", p.shove(Vector3.BACK) == Vector3.BACK)
	p.yaw = 0.0; p.pitch = -1.4; ok("guardando i piedi non si vola in alto", p.shove(Vector3.BACK).y < 0.75, p.shove(Vector3.BACK)); p.pitch = 0.0
	var sh = []; for i in G._pa.size(): if G._fl[i] == 0.0 and G._ab[i].y < -30: sh.append(i)
	for how in ["presa", "corda"]:
		var n = 0; var worst = 0.0; var far = 0
		for k in 40:
			if n >= 5: break
			var i = sh[k % sh.size()]; var c = G._pa[i] + G._ab[i] * (0.1 + 0.05 * (k % 5)); var d = Vector3.RIGHT.rotated(Vector3.UP, k * 1.3); var t = G.march(c, d, 40)
			if t < 3.5 or G.march(c + d * (t - 0.8), Vector3.DOWN, 30) >= 0: continue
			await put(c + d * (t - 0.8) - Vector3.UP * 1.1); p.bot = {"x": 1}; p.velocity = Vector3.ZERO; p.yaw = atan2(-d.x, -d.z); p.pitch = 0.0; p.bot["tap_grab"] = true; await get_tree().physics_frame; await get_tree().physics_frame; p.bot.erase("tap_grab")
			if p.mode != 1: continue
			await w(0.6); if p.mode != 1 or absf(p.wall_n.y) > 0.5: continue
			var wn = p.wall_n
			if how == "corda":
				Net.place("piton", {"pos": p.chest() + Vector3.UP * 2.5 + wn * 0.1, "n": wn, "q": 1.0}); await w(0.1); p.clip_cord(Net.objs.keys().filter(func(x): return Net.objs[x].kind == "piton")[-1]); p._let_go(); await w(0.25)
				if not p.hang() or not p._near_wall(): p.untie(); continue
				p.velocity = Vector3.ZERO; wn = G.normal(p.chest(), 0.8)
			p.yaw = atan2(wn.x, wn.z) + (0.6 if n % 2 else -0.6); await get_tree().process_frame; p.stamina = 100.0
			var want = flat(p.shove(p.wall_n if how == "presa" else wn)); var look = flat(Basis(Vector3.UP, p.yaw).z); if want.dot(look) < 0.999: continue
			var a = p.global_position; p.bot["tap_jump"] = true; await get_tree().physics_frame; await get_tree().physics_frame; p.bot.erase("tap_jump"); var v = p.velocity; await w(0.25)
			n += 1; worst = maxf(worst, absf(flat(v).angle_to(look))); far += int((p.global_position - a).dot(wn) > 0.3); p.untie()
		ok(how + ": parte nella direzione opposta allo sguardo", n >= 3 and worst < 0.2, [n, rad_to_deg(worst)]); ok(how + ": si stacca", far >= n - 1, [far, n])
	print("FALLITI ", fails); get_tree().quit()
