extends "res://tests/meccaniche.gd"
## Contorno di cio' che si puo' prendere. Con --dove=cartella (e finestra) scatta le foto.
func snap(n):
	if not dev.a.has("dove"): return
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(dev.a.dove + "/co_" + n + ".png")
func _ready():
	await get_tree().process_frame; main._do_host(); Net.start_expedition(int(dev.a.get("seed", "1001")), 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; g.enemies.zombies.set_physics_process(false); g.enemies.set_physics_process(false); g.enemies.director.set_physics_process(false); g.enemies.raiders.set_physics_process(false); g.hud._intro = 0
	var O = g.outline; var G = g.gen; var slow = 0
	# a 2 metri si', a 3 no
	ok("distanza dal corpo", Outline._dist(Vector3(0, 1.1, 0), Vector3(2, 0, 0)) < 2.05 and Outline._dist(Vector3(0, 1.1, 0), Vector3(2.4, 0, 0)) > Outline.FAR)
	var mk = 0; for k in g.world.digs: mk += g.world.digs[k].filter(func(d): return d.pile < 0).size()
	print("  cumuli utili attorno ", mk)
	for kind in ["crate", "corpse", "heap"]:
		var at = null; var id = -1
		var pts = G.piles if kind == "heap" else G.caches.map(func(c): return c.pos if c.kind == kind else Vector3.INF)
		for i in pts.size():
			if pts[i] == Vector3.INF: continue
			for k in 8:
				var q = G.drop(pts[i] + Vector3(cos(k * 0.8), 0.6, sin(k * 0.8)) * 1.6, 4)
				if absf(q.y - pts[i].y) < 0.4 and G.sdf(q + Vector3.UP) < -0.6 and G.sdf(q.lerp(pts[i], 0.5) + Vector3.UP) < -0.4: at = q; id = i; break
			if at: break
		ok(kind + " trovato", at != null)
		if at == null: continue
		await put(at + Vector3.UP * 0.1); await w(1.0); p.torch_on = true; await aim(pts[id] + Vector3.UP * 0.25); await w(0.8)
		var key = "c%d" % id if kind != "heap" else "d%d" % g.world.pile_dig(id)
		ok(kind + " ha il contorno, pieno se guardato", O.shown.has(key) and O.shown[key].glow > 0.35 and (O.shown[key].n.mesh != null), [key, O.shown.keys(), p.target]); await snap(kind)
		if O.shown.has(key) and O.shown[key].n.mesh:
			var node = O.shown[key].n.get_parent(); var n0 = O.shown[key].n.mesh.surface_get_arrays(0)[0].size(); var t0 = Time.get_ticks_usec()
			if kind != "heap": Outline.parts(node)      # il resto va in un altro filo
			slow = maxi(slow, Time.get_ticks_usec() - t0); print("    %d vertici, %.1f ms" % [n0, (Time.get_ticks_usec() - t0) / 1000.0])
		if kind == "heap":
			Net.open_cache(Bal.HEAP + id); await w(0.4); ok("frugato, ancora da scavare: resta", O.shown.has(key)); g.world.clear_dig(g.world.pile_dig(id), 0.5); await w(0.5); ok("si adegua a meta' scavo", O.shown.has(key) and O.shown[key].part == 0.5)
			Net.open_cache(int(key.substr(1)))
		else: Net.open_cache(id)
		await w(0.5); ok(kind + " vuoto: niente contorno", not O.shown.has(key)); await snap(kind + "_vuoto")
	await put(G.start_pos + Vector3.UP * 0.3); await w(0.3); var f = p.global_position; Net.drop_items(f + Vector3(1.9, -0.0, 0), {"cloth": 1}); await w(0.6); ok("oggetto a terra", O.shown.keys().any(func(k): return k[0] == "o"), [Net.objs.values().map(func(x): return [x.kind, x.data.get("pos")]), p.chest(), p.alive, O.shown.keys()])
	# picchetti: sottile, da piu' lontano, tolto con lui
	var hit = {}; var eye = p.cam.global_position
	for k in 64:      # pareti, soffitto, e se manca altro il pavimento un po' piu' in la'
		var h = p.ray(eye, eye + Vector3(cos(k * TAU / 16), [0.05, 0.35, 0.7, -0.4][k / 16], sin(k * TAU / 16)) * 7.0)
		if not h.is_empty() and h.position.distance_to(eye) > 2.6 and h.position.distance_to(eye) < 6.0: hit = h; break
	ok("roccia per il picchetto", not hit.is_empty()); Net.place("piton", {"pos": hit.position, "n": hit.normal, "q": 1.0}); await aim(hit.position + hit.normal * 0.1); await w(1.2)
	var pk = Net.objs.keys().filter(func(i): return Net.objs[i].kind == "piton")[-1]; var ps = O.shown.get("o%d" % pk, {})
	ok("picchetto col contorno oltre i 2 metri", not ps.is_empty() and ps.n.mesh != null and ps.glow > 0.35 and ps.n.get_instance_shader_parameter("tint") == Outline.AMBER, [ps, hit.position.distance_to(eye)]); await snap("picchetto")
	await aim(hit.position + Vector3.UP * 1.5); await w(0.5); ok("non mirato piu' tenue", ps.glow <= Outline.FAINT + 0.01, ps.glow); Net.take(pk); await w(0.5); ok("tolto: niente contorno", not O.shown.has("o%d" % pk), Net.objs.has(pk))
	Net.place("piton", {"pos": hit.position, "n": hit.normal, "q": 1.0}); await w(0.5)
	if dev.a.has("dove"): await put(G.drop(hit.position + hit.normal * 1.9 + Vector3.UP * 0.2) + Vector3.UP * 0.1); await w(0.6); await aim(hit.position + Vector3.UP * 0.7); await w(0.8); await snap("picchetto_vicino")
	await put(G.halls[0].pos if G.halls[0].pos.distance_to(f) > 20 else G.halls[1].pos); await w(0.5); ok("lontano non resta niente di prima", O.shown.values().all(func(s): return s.pos.distance_to(p.chest()) < Outline.FAR + 0.5)); ok("nessuno scatto", slow < 8000, slow)
	print("FALLITI ", fails); get_tree().quit()
