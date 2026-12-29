extends "res://tests/meccaniche.gd"
## Aggrapparsi mentre si cade: frenata costante, fino a meta' stamina, niente danno.
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.start_expedition(int(dev.a.get("seed", "1000")), 1.0); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; var G = g.gen; g.enemies.zombies.set_physics_process(false); g.enemies.set_physics_process(false); g.enemies.director.set_physics_process(false); g.enemies.raiders.set_physics_process(false)
	var sh = []
	for i in G._pa.size(): if G._fl[i] == 0.0 and G._ab[i].y < -30: sh.append(i)
	for v0 in [2.0, 6.0, 12.0, 16.0, 24.0]:
		var good = 0; var tried = 0; var cost = []; var dist = []; var time = []; var bad = 0; var hurt = 0
		for k in 24:
			if tried >= 6: break
			var i = sh[k % sh.size()]; var c = G._pa[i] + G._ab[i]*(0.1 + 0.05*(k % 5)); var d = Vector3.RIGHT.rotated(Vector3.UP, k*1.3); var t = G.march(c, d, 40)
			if t < 2 or G.march(c + d*(t-0.8), Vector3.DOWN, 30) >= 0: continue
			await put(c + d*(t-0.8) - Vector3.UP*1.1); p.bot = {"x": 1}; p.velocity = Vector3.DOWN*v0; p.mode = 0; p.stamina = 100; p.hp = 100; p.fatigue = 0
			var d2 = d; p.yaw = atan2(-d2.x, -d2.z); p.pitch = 0; await get_tree().physics_frame; p.velocity = Vector3.DOWN*v0
			p.bot["tap_grab"] = true; await get_tree().physics_frame; await get_tree().physics_frame; p.bot.erase("tap_grab")
			if p.mode != 1: continue
			tried += 1; var y = p.global_position.y; var tm = 0.0; var last = p._brake
			while p.mode == 1 and p._brake > 0 and tm < 4:
				await get_tree().physics_frame; tm += 1.0/60
				if p.mode == 1 and last - p._brake > Bal.GRAB_BRAKE/60.0 + 0.01: bad += 1
				last = p._brake
			if p.mode == 1: good += 1; cost.append(roundi(100 - p.stamina)); dist.append(snappedf(y - p.global_position.y, 0.1)); time.append(snappedf(tm, 0.01))
			if p.hp < 100: hurt += 1
		print("    a %.0f m/s: fermo %d/%d, stamina persa %s, striscia %s m, in %s s" % [v0, good, tried, cost, dist, time])
		ok("si ferma", tried > 0 and good >= tried*(0.6 if v0 < 20 else 0.3)); ok("mai oltre meta' stamina", cost.is_empty() or cost.max() <= 53, cost); ok("rallenta costante, senza danno", bad == 0 and hurt <= tried - good)
	print("FALLITI ", fails); get_tree().quit()
