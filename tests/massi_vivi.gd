extends "res://tests/meccaniche.gd"
## Massi di copertura dal vivo: solidi, non si attraversano, ci si gira attorno, fermano i colpi nemici; dietro i bassi spunta la testa.
## Con --foto=1 (finestra) schermate ma_cop_*.
func _ready():
	await get_tree().process_frame; main._do_host(); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1000")), 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; p._safe = 1e6; g.hud._intro = 0.0; var G = g.gen; var R = g.enemies.raiders
	for n in [g.enemies, g.enemies.zombies, R, g.enemies.director, g.enemies.critters, g.enemies.bosses]: n.set_physics_process(false)
	var B = G.boulders.duplicate(); var pick = []; for t in [false, true]: pick.append_array(B.filter(func(b): return b.tall == t).slice(0, 40).filter(func(b): return B.find(b) % 3 == 0).slice(0, 3))
	var foto = dev.a.has("foto"); var solid = 0; var walk = 0; var n = 0; var low = []; var high = []
	for b in pick:
		var d = Vector3.INF
		for k in 12:
			var v = Vector3(cos(k * TAU / 12), 0, sin(k * TAU / 12)); var far = R.ground(G.drop(b.pos + v * (b.r + 7) + Vector3.UP * 1.5, 5)); if far != Vector3.INF and absf(far.y - b.pos.y) < 0.5 and absf(G.drop(b.pos - v * (b.r + 0.7) + Vector3.UP * 1.4, 4).y - b.pos.y) < 0.3 and R.sees(far + Vector3.UP * 1.5, b.pos + v * (b.r + 0.5) + Vector3.UP * 1.3): d = v; break
		if d == Vector3.INF: continue
		n += 1; var mine = G.drop(b.pos - d * (b.r + 0.7) + Vector3.UP * 1.4, 4) + Vector3.UP * 0.2; await put(mine)
		var hit = p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p.chest(), b.pos + Vector3.UP * 0.9, 1)); solid += int(not hit.is_empty() and Massi.dist(b, hit.position) < 0.06)
		await aim(b.pos + Vector3.UP); p.bot = {"fwd": true}; await w(1.5); p.bot = {"x": 1}; walk += int(Massi.dist(b, p.global_position + Vector3.UP * 0.9) > 0.1)
		if p.mode != 0: await put(mine)
		# un esploratore di fronte: cosa vede
		var see = func(up): return [R.sees(b.pos + d * (b.r + 7) + Vector3.UP * 1.5, mine + Vector3.UP * (0.65 if up else 0.8)), R.sees(b.pos + d * (b.r + 7) + Vector3.UP * 1.5, mine + Vector3.UP * (0.68 if up else 1.38))]
		(high if b.tall else low).append([see.call(true), see.call(false)])
		if foto:
			for l in range(4): var o = OmniLight3D.new(); o.omni_range = 22; o.light_energy = 1.6; o.position = b.pos + d.rotated(Vector3.UP, l * 1.57) * 6 + Vector3.UP * 4; g.add_child(o)
			g.hud.visible = false; await put(G.drop(b.pos + d.rotated(Vector3.UP, 0.5) * (b.r + 5) + Vector3.UP * 1.5, 5) + Vector3.UP * 0.2); await aim(b.pos + Vector3.UP * 0.8); await w(0.5); await dev.shot("ma_cop_%d" % n)
	ok("solidi", solid == n and n >= 3, [solid, n]); ok("non si attraversano", walk == n, [walk, n])
	ok("accovacciati dietro un masso basso non si e' visti", low.all(func(x): return not x[0][0] and not x[0][1]), low)
	ok("dietro quello alto nemmeno in piedi", high.all(func(x): return not x[1][0] and not x[1][1]), high)
	if foto: get_tree().quit(); return
	# un esploratore vero, a sette metri dall'altra parte
	var nest = {"pos": Vector3.ZERO, "n": Vector3.UP, "sp": [], "max": 0, "grow": 0.0, "mad": 0.0, "f": 0.5, "hall": -1, "alert": 0.0}; var look = []; var hide = 0; var tried = 0
	for b in B.filter(func(x): return not x.tall).slice(0, 30):
		for k in 8:
			var v = Vector3(cos(k * TAU / 8), 0, sin(k * TAU / 8)); var at = R.ground(G.drop(b.pos + v * (b.r + 7) + Vector3.UP * 1.5, 5)); var me = R.ground(G.drop(b.pos - v * (b.r + 0.6) + Vector3.UP * 1.5, 4))
			if at == Vector3.INF or me == Vector3.INF or absf(at.y - b.pos.y) > 0.4 or absf(me.y - b.pos.y) > 0.25: continue
			var res = []
			for st in [0, 20]:
				R.groups.clear(); R.men.clear(); nest.pos = at; var gr = {"men": [], "social": "hostile", "rival": -1, "gid": 0, "original": 1, "mood": R.FIGHT, "quiet": 9.0, "awake": true, "lost": 0.0, "nest": nest}; R._man_at(gr, at, 0.0, "pistol"); var m = gr.men[0]; m.gun = 9.0
				var s = Net.states[Net.me()].duplicate(); s[0] = me; s[3] = st; Net.states[Net.me()] = s; R._group(gr, 0.01, g.enemies._targets()); res.append([not m.prey.is_empty(), m.get("half", false)])
				if st == 20:      # e lui sa ripararsi dietro lo stesso masso
					tried += 1; m.pos = at; var c = R._cover({"id": m.id, "g": gr, "pos": b.pos + v * (b.r + 1.5)}, b.pos + v * (b.r + 12) + Vector3.UP * 1.2); hide += int(c != Vector3.INF and not R.sees(c + Vector3.UP * 1.3, b.pos + v * (b.r + 12) + Vector3.UP * 1.2))
			look.append(res); break
	R.groups.clear(); R.men.clear(); var half = look.filter(func(x): return x[0][0] and x[0][1]).size(); var none = look.filter(func(x): return not x[1][0]).size()
	ok("in piedi dietro un masso basso mira alla testa", look.size() > 8 and half > look.size() * 0.5, "%d su %d" % [half, look.size()]); ok("accovacciati non ti vede", none >= look.size() * 0.9, "%d su %d" % [none, look.size()]); ok("anche lui si ripara", hide > tried * 0.6, "%d su %d" % [hide, tried])
	g.hud.visible = true; print("FALLITI ", fails); get_tree().quit()
