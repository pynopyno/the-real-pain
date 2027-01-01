extends "res://tests/meccaniche.gd"
## I salti della via principale affrontati dal giocatore vero: a mani nude, con paletto e corda, poi si riparte; e le pareti da risalire.
## --seed= --da=0 --quante=3 [--taglia=0.2]
func floor_ok(): return p.is_on_floor() and p.hp > 0
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1000")), float(dev.a.get("taglia", "0.2"))); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p._safe = 1e6; var G = g.gen; g.enemies.zombies.set_physics_process(false); g.enemies.set_physics_process(false); g.enemies.director.set_physics_process(false); g.enemies.raiders.set_physics_process(false)
	# --settore=risalita|verticale prova il collegamento preciso, anche fuori
	# dalla via più breve. --carico=1 riempie lo zaino fino al limite reale.
	if dev.a.get("carico","0")=="1":
		p.bag.grow(Bag.MAX_PACK)
		for turno in 4: # il materiale appeso alla cintura non pesa
			p.bag.add("piton",maxi(0,floori((p.carry_limit()-p.weight())/0.2+0.001)))
		print("CARICO %.2f / %.2f kg" % [p.weight(),p.carry_limit()])
		if p.load_f()<0.99: get_tree().quit(2); return
	var S = []; var pts = G.path
	if dev.a.has("settore"):
		var archi = G.links.filter(func(l): return l.get("settore","")==dev.a.settore)
		if archi.is_empty(): printerr("Settore assente"); get_tree().quit(2); return
		pts=archi[0].pts
		print("SETTORE ",dev.a.settore," ",archi[0].a," -> ",archi[0].b)
	for i in range(1, pts.size() - 1): if absf(pts[i].y - pts[i-1].y) > 5.0 and Vector2(pts[i].x-pts[i-1].x, pts[i].z-pts[i-1].z).length() < 6.0: S.append(i)
	if dev.a.has("settore") and S.is_empty(): get_tree().quit(2); return
	var from = int(dev.a.get("da", "0")); var nude = 0; var roped = 0; var on = 0; var downs = 0; var ups = 0; var upok = 0
	for i in S.slice(from, from + int(dev.a.get("quante", "3"))):
		var lip = pts[i-1]; var bot = pts[i]; var h = lip.y - bot.y; var back = pts[i-2] - lip if i > 1 else Vector3.RIGHT; back.y = 0; back = back.normalized()
		if h < 0:
			ups += 1; await put(G.drop(lip + Vector3.UP*0.5) + Vector3.UP*0.2); var best = 0.0; var good = false
			for k in 5:
				var n = -back.rotated(Vector3.UP, [0.0, 0.5, -0.5, 1.0, -1.0][k]); var c = G.drop(lip) + Vector3.UP*1.3; var t = G.march(c, n, 9.0)
				if t < 0: continue
				await put(G.drop(c + n*(t-0.65)) + Vector3.UP*0.2); await aim(p.cam.global_position + n + Vector3.UP*0.2); await tap("grab"); p.bot = {"fwd": true}
				for f in 60*22:
					await get_tree().physics_frame
					best = maxf(best, p.global_position.y - G.drop(lip).y)
					if p.is_on_floor() and p.global_position.y > bot.y - 3.0: good = true; break
					if f > 60 and p.mode != 1 and p.is_on_floor(): break
				if good: break
			upok += int(good); print("  parete +%.0f m: %s, salito %.1f, stamina %.0f, peso %.0f" % [-h, good, best, p.stamina, p.weight()]); continue
		downs += 1
		# a mani nude, attaccato alla parete appena sotto l'orlo
		var c0 = lip + Vector3.DOWN*3.0; var res = "nessuna presa"
		for k in 6:
			var n = back.rotated(Vector3.UP, k * TAU / 6 + 0.4); var t = G.march(c0, n, 12.0)
			if t < 0: continue
			var at = c0 + n*(t-0.6); await put(at - Vector3.UP*1.1); await aim(at + n*2); 
			if p.mode != 1: p.global_position = at - Vector3.UP*1.1; p.velocity = Vector3.ZERO; await tap("grab")
			if p.mode != 1: continue
			p.hp = 100; p.stamina = 100; p.bot = {"back": true}; var y0 = p.global_position.y; var hold = 0.0
			for f in 60*40:
				await get_tree().physics_frame
				if not is_instance_valid(p) or p != g.player: break
				if p.mode == 1: hold = y0 - p.global_position.y
				if p.is_on_floor() or p.hp <= 0: break
			if not is_instance_valid(p) or p != g.player or p.hp <= 0: p = g.player; res = "MORTO dopo %.0f m" % hold; break
			res = "tenuta per %.0f m, vita %.0f" % [hold, p.hp]
			if p.hp > 60: nude += 1
			break
		if p.hp <= 0: p.hp = 100
		# paletto sul bordo e corda
		var r = await rope(G, lip, bot, back); roped += int(r[0])
		var go = false
		if r[0] and i + 1 < pts.size():
			var last = p.global_position; var to = pts[i+1]; p.bot = {"fwd": true}
			for f in 60*14:
				var d = to - p.global_position; d.y = 0; p.yaw = atan2(-d.x, -d.z); p.pitch = 0
				await get_tree().physics_frame
				if d.length() < 2.0: go = true; break
			on += int(go)
		print("  salto %.0f m a %d: mani nude %s | corda %s | riparte %s" % [h, lip.y, res, r[1], go]); p.bot = {"x": 1}
	print("SALTI %d: a mani nude %d, con la corda %d, ripartito %d | PARETI %d salite %d" % [downs, nude, roped, on, ups, upok]); print("FALLITI ", downs - roped + downs - on + ups - upok); get_tree().quit()
func who(g_, q):
	var o = ""
	for i in g_.prims_of(g_.cell(q)):
		var c = Geometry3D.get_closest_point_to_segment(q, g_._pa[i], g_._pa[i] + g_._ab[i])
		if c.distance_to(q) < max(g_._ra[i], g_._rb[i]) * 1.3 + 1.0: o += " [%d r%.1f fl%.2f te%.0f dy%.1f d%.1f]" % [i, g_._ra[i], g_._fl[i], g_._te[i], c.y - q.y, c.distance_to(q)]
	return o
func rope(G, lip, bot, back):
	p.hp = 1e6; p.stamina = 100
	var e = lip + back*1.0
	for k in 14: if G.drop(e + Vector3.UP*0.2, 6.0).y < lip.y - 4.0: e += back*0.5
	var f = G.drop(e + back*0.6, 6.0); await put(f + Vector3.UP*0.2)
	var id0 = Net._next; Net.place("piton", {"pos": f + Vector3.UP*0.02, "n": Vector3.UP, "q": 1.0}); await w(0.3); Net.place("rope", {"piton": id0}); await w(0.3)
	var rid = Net.rope_on(id0)
	if rid == 0: return [false, "non legata"]
	p.grab_rope(rid, 1.0); await w(0.2); p.yaw = atan2(back.x, back.z); p.bot = {"fwd": true}
	var end = "tempo"; var good = false; var t = 0.0; var side = 0.0
	for k in 60*45:
		await get_tree().physics_frame; t += 1.0/60
		if not is_instance_valid(p) or p != g.player or p.hp <= 0:
			p = g.player; p.alive = true; p.hp = 100; p.visible = true; p.col.disabled = false; return [false, "morto"]
		if p.hang() and not p.is_on_floor() and p.global_position.y < f.y - 0.6 and p.bot.has("fwd"): p.bot = {"back": true}
		if not is_instance_valid(p) or p.hp <= 0: return [false, "morto"]
		if k == 60*30: print("   DOVE ", p.global_position, " terra ", p.is_on_floor(), " prim ", who(G, p.global_position), " n ", G.normal(p.global_position, 0.5))
		if k == 60*30: end += " fermo a %.1f sotto l'orlo, %.1f di lato, modo %d, corda %.1f, stam %.0f" % [lip.y - p.global_position.y, Vector2(p.global_position.x-lip.x, p.global_position.z-lip.z).length(), p.mode, p.tie.get("len", -1), p.stamina]
		if p.is_on_floor() and p.global_position.y < bot.y + 4.0: good = true; end = "a terra in %.0f s" % t; break
		if p.tie.is_empty(): end = "sganciato"; break
	p.bot = {"x": 1}; p.untie(); await w(0.8); good = good and p.hp > 80; var n = p.count("rope"); Net.take(rid); await w(0.2)
	return [good, "%s vita %.0f recuperata %s" % [end, p.hp, p.count("rope") > n]]
