extends "res://tests/meccaniche.gd"
## Le voragini: non si passano camminando, si passano di lato in parete (con riposo sul cordino a meta').
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.start_expedition(int(dev.a.get("seed", "1000")), 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; var G = g.gen; g.enemies.zombies.set_physics_process(false); g.enemies.set_physics_process(false); g.enemies.director.set_physics_process(false); g.enemies.raiders.set_physics_process(false)
	var n = 0; var fell = 0; var over = 0; var safe = 0; var on_safe = 0
	for l in G.links:
		on_safe += int(l.safe); safe += int(l.safe and not l.gaps.is_empty())
	print("  vie sicure con voragine %d su %d, voragini in tutto %d" % [safe, on_safe, G.links.reduce(func(a, l): return a + l.gaps.size(), 0)])
	var L = G.links.filter(func(l): return l.safe) + G.links.filter(func(l): return not l.safe)
	for l in L:
		for q in l.gaps:
			if n >= int(dev.a.get("quante", "4")): break
			var i = 0
			for k in l.pts.size(): if l.pts[k].distance_to(q) < l.pts[i].distance_to(q): i = k
			var a = l.pts[maxi(i - 1, 0)]; var b = l.pts[mini(i + 1, l.pts.size() - 1)]
			for k in l.pts.size() - 1:
				if ((l.pts[k] + l.pts[k+1]) * 0.5).distance_to(q) < 1.0: a = l.pts[k]; b = l.pts[k+1]
			var f = b - a; f.y = 0; var wide = f.length(); f = f.normalized(); n += 1
			# a piedi, dritto e lungo le due pareti: di la' non si arriva
			var walked = false; var down = 0.0
			for off in [0.0, 2.2, -2.2]:
				var s0 = G.drop(a - f * 1.5 + f.cross(Vector3.UP) * off * 0.6); await put(s0 + Vector3.UP * 0.2); p.hp = 1e6; p.bot = {"fwd": true}
				for k in 60 * 5:
					var to = b + f * 2 + f.cross(Vector3.UP) * off - p.global_position; p.yaw = atan2(-to.x, -to.z); await get_tree().physics_frame
					if a.y - p.global_position.y > 6: break
				down = maxf(down, s0.y - p.global_position.y); walked = walked or ((p.global_position - a).dot(f) > wide and p.global_position.y > b.y - 4)
			fell += int(not walked)
			# in parete, da una parte o dall'altra; quando manca il fiato paletto, cordino e riposo
			var best = "nessuna presa"; var win = false
			for sd in [1, -1]:
				if win: break
				var out = f.cross(Vector3.UP) * sd; var c = a - f * 0.3 + Vector3.UP * 0.2; var t = G.march(c, out, 9.0)
				if t < 0: continue
				await put(G.drop(c + out * maxf(t - 0.7, 0.0)) + Vector3.UP * 0.2); p.hp = 1e6; await aim(p.cam.global_position + out); await tap("grab")
				if p.mode != 1: await aim(p.cam.global_position + (out + f).normalized()); await tap("grab")
				var used = 0; var mn = 100.0
				for k in 60 * 60:
					await get_tree().physics_frame
					var along = (p.global_position - a).dot(f); mn = minf(mn, p.stamina)
					if along > wide + 0.3 and p.global_position.y > b.y - 4: win = true; break
					if p.global_position.y < a.y - 11: break
					if p.mode == 1:
						if p.stamina < 25 and used < 2:
							var h = p.ray(p.chest(), p.chest() - p.wall_n * 2.0)
							if h.is_empty(): continue
							used += 1; p.bot = {"x": 1}; g.auto_clip = true; Net.place("piton", {"pos": h.position, "n": h.normal, "q": 1.0}); await w(0.2); await tap("grab")
							for z in 60 * 12:
								await get_tree().physics_frame
								if p.stamina > 85: break
							for z in 6:
								if p.mode == 1: break
								await aim(p.cam.global_position - G.normal(p.chest(), 0.8)); await tap("grab"); await w(0.2)
							p.untie(); continue
						var r = (-p.wall_n).cross(Vector3.UP).dot(f); p.bot = {("right" if r > 0 else "left"): true, "fwd": p.global_position.y < b.y - 1.2}
					else: p.yaw = atan2(-f.x, -f.z); p.bot = {"fwd": true}
				best = "passato %s, %.1f m su %.1f, paletti %d, stamina minima %.0f, modo %d, quota %.1f" % [win, (p.global_position - a).dot(f), wide, used, mn, p.mode, p.global_position.y - b.y]
			over += int(win); print("  voragine %d (%s) larga %.1f: a piedi %s (giu' di %.0f m); %s" % [n, l.kind, wide, "SI PASSA" if walked else "no", down, best])
	print("VORAGINI %d, a piedi non si passa %d, in parete si passa %d" % [n, fell, over]); print("FALLITI ", n - fell); get_tree().quit()
