extends "res://tests/meccaniche.gd"
## Case abitate: zombie dentro, si entra e si sale la scala a piedi, i muri fermano nemici e sguardi.
func _ready():
	await get_tree().process_frame; main._do_host(); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1002")), 0.35); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; g.hud._intro = 0.0; var E = g.enemies; for s in [E, E.zombies, E.raiders, E.director]: s.set_physics_process(false)
	var G = g.gen; var full = 0; var lived = 0; var z_in = 0
	for h in G.homes:
		if h.spots.is_empty() or h.pos.length() < 60: continue
		full += 1; var n = E.zombies.men.values().filter(func(z): return Homes.inside(h, z.pos, 0.2)).size(); lived += int(n > 0); z_in += n
	print("    case ", full, " abitate ", lived, ", zombie in casa ", z_in, " su ", E.zombies.men.size()); ok("quasi tutte abitate", lived > full * 0.6 and lived < full, lived)
	ok("in casa il grosso degli zombie", z_in > E.zombies.men.size() * 0.33)
	# non se ne vanno da soli
	E.zombies.men.values().map(func(z): z.t = 0.0); var out0 = 0
	p.frozen = true; var tried = 0; var walked = 0; var climbed = 0; var stairs = 0
	for h in G.homes:
		if h.spots.is_empty() or tried >= int(dev.a.get("quante", "6")) and (h.stair == 0 or stairs >= 3): continue
		var b = h.inv.inverse()
		p.hp = 100; p.bot = {"x": 1}; p.frozen = true; g.world.focus = h.pos; p.global_position = h.pos + Vector3.UP * 2; var t = 0
		while (g.world.homes.get(G.homes.find(h)) == null or not g.world.area_loaded(h.pos)) and t < 2000: await get_tree().process_frame; t += 1
		for x in h.doors:
			var up = x[0].y > 1.0 and x[3] < 1.5
			if up and stairs >= 3: continue
			var foot = h.pos + b * (x[0] + x[1] * ((x[2] - (4 if up else 2)) * Homes.RUN + 1.2)); foot = G.drop(foot + Vector3.UP * (1.4 - (x[2] - (4 if up else 2)) * Homes.RISE), 6.0)
			p.velocity = Vector3.ZERO; p.mode = 0; p.global_position = foot + Vector3.UP * 0.3; p.frozen = false; await w(0.25)
			var to = h.pos + b * (x[0] - x[1] * 1.3); p.bot = {"fwd": true}
			var via = [h.pos + b * (x[0] + Vector3(0, 0, -0.65)), h.pos + b * (x[0] + Vector3(-h.stair * 1.9, 0, -0.65))] if up else [to]; to = via[-1]
			for i in 480:
				var d = via[0] - p.global_position; if via.size() > 1 and Vector2(d.x, d.z).length() < 0.35: via.pop_front(); d = via[0] - p.global_position
				p.yaw = atan2(-d.x, -d.z); p.pitch = 0.0
				if Vector2(d.x, d.z).length() < 0.35: break
				await get_tree().physics_frame
			var got = Vector2(to.x - p.global_position.x, to.z - p.global_position.z).length() < (1.0 if up else 0.6) and absf(p.global_position.y - to.y) < 0.5; p.bot = {"x": 1}
			if up: stairs += 1; climbed += int(got)
			else: tried += 1; walked += int(got)
			if not got: print("    fermo: ", "scala " if up else "porta ", h.pos, " manca ", h.inv * (to - p.global_position), " gradini ", x[2])
			p.frozen = true
	ok("si entra a piedi", walked == tried and tried > 0, [walked, tried]); ok("si sale la scala", climbed == stairs, [climbed, stairs])
	# muri: roccia per i nemici, vuoto nelle porte
	var bad = 0
	for h in G.homes: 
		for x in h.boxes: if G.sdf(h.pos + h.inv.inverse() * ((x[0] + x[1]) * 0.5)) < 0.0: bad += 1
	ok("i muri fermano i nemici", bad == 0, bad); print("FALLITI ", fails); get_tree().quit()
