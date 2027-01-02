extends "res://tests/meccaniche.gd"
## Mappa 2D della caverna, in scala: sezione vista di lato e pianta dall'alto (con finestra).
## --seed= --taglia= (0 = primo livello di spedizione). Finisce in user://mappa_<seed>_<taglia>.png
const COL := {"galleria": Color("7fb2ff"), "fiume": Color("35d0e0"), "pozzo": Color("ff9a3c"), "abisso": Color("ff5140"), "buco": Color("ff5fa8"), "strettoia": Color("c9a6ff"), "camino": Color("9be36b")}
const NOME := {"galleria": "galleria, con salti e voragini", "fiume": "fiume", "pozzo": "pozzo", "abisso": "abisso (salta una fascia)", "buco": "buco a strapiombo", "strettoia": "strettoia", "camino": "camino, si risale"}
class Foglio extends Control:
	var G; var E; var K; var N; var ax := Vector3.RIGHT; var ay := Vector3.BACK; var s := 2.0; var o := Vector2.ZERO; var o2 := Vector2.ZERO; var W := 0.0; var DP := 0.0; var titolo := ""; var f; var fb; var sotto := 0.0
	func side(p): return o + Vector2(p.dot(ax), -p.y) * s
	func top(p): return o2 + Vector2(p.dot(ax), p.dot(ay)) * s
	func txt(p, t, z, c, b=false, al=HORIZONTAL_ALIGNMENT_LEFT, w=-1): draw_string(fb if b else f, p, t, al, w, z, c)
	var disc: Texture2D
	## Cerchi da una texture sola: le caverne intere hanno decine di migliaia di forme.
	func blob(a, b, ra, rb, c):
		var n = maxi(1, ceili(a.distance_to(b) / maxf(minf(ra, rb) * 0.25, 0.7)))
		for i in n + 1:
			var t = float(i) / n; var r = lerpf(ra, rb, t) * 1.02; draw_texture_rect(disc, Rect2(a.lerp(b, t) - Vector2(r, r), Vector2(r, r) * 2), false, c)
	func _draw():
		draw_rect(Rect2(Vector2.ZERO, size), Color("0b0a0d"))
		var ord = range(G._pa.size()); ord.sort_custom(func(i, j): return G._pa[i].dot(ay) < G._pa[j].dot(ay))
		for v in 2:
			var P = side if v == 0 else top
			if v == 1: ord.sort_custom(func(i, j): return G._pa[i].y < G._pa[j].y)
			for lay in 2:
				for i in ord:
					var a = G._pa[i]; var b = a + G._ab[i]
					var c = Color("6d6157") if lay == 0 else Color("2a2430").lerp(Color("453b45"), clampf(a.dot(ay)/W + 0.5, 0, 1) if v == 0 else clampf(1.0 + a.y/DP, 0, 1))
					var e = 1.6 if lay == 0 else 0.0
					blob(P.call(a), P.call(b), G._ra[i]*s + e, G._rb[i]*s + e, c)
			for l in G.lakes: draw_circle(P.call(l.pos), l.r*s*0.8, Color(0.1, 0.45, 0.75, 0.55), true, -1, true)
			for l in G.links:
				var pts = PackedVector2Array(); for q in l.pts: pts.append(P.call(q))
				if pts.size() > 1: draw_polyline(pts, Color(COL[l.kind], 0.95 if l.kind != "galleria" else 0.55), 2.2 if l.kind != "galleria" else 1.6, true)
			var way = PackedVector2Array(); for q in G.path: way.append(P.call(q))
			draw_polyline(way, Color("ffffff"), 3.4, true); draw_polyline(way, Color("2f6bff"), 2.0, true)
			for n in E.nests: mark(P.call(n.pos), Color("ffe04a"), 4.0 + n.max*0.5)
			for g in E.raiders.groups: mark(P.call(g.men[0].pos), Color("b05cff"), 5.0)
			for n in G.niches: diam(P.call(n.lip), Color("ffb020"), 5.0)
			for l in G.links:
				for vo in l.gaps: diam(P.call(vo), Color("ff3b3b"), 5.0)
			for c in G.caches: if not c.has("rich"): draw_rect(Rect2(P.call(c.pos) - Vector2(2.5, 2.5), Vector2(5, 5)), Color("8de07a"))
			for r in G.rests: draw_circle(P.call(r.pos), 5, Color("ff7a2a"), true, -1, true)
			for k in G.tops.size() + G.fins.size():
				var su = k < G.tops.size(); var p = P.call(G.tops[k] if su else G.fins[k - G.tops.size()])
				draw_arc(p, 13, 0, TAU, 32, Color("ff7a2a") if su else Color("ff3b3b"), 3.5, true); txt(p + Vector2(18, -9), ("ENTRATA %d" % (k + 1)) if su else ("RIFUGIO %d" % (k - G.tops.size() + 1)), 24, Color.WHITE, true)
		var st = 50 if DP < 600 else 100; var y = 0
		while y <= DP + 20:
			var p = Vector2(26, o.y + y*s); txt(p + Vector2(0, 7), "-%d m" % y, 19, Color(1, 1, 1, 0.65)); draw_line(p + Vector2(82, 0), Vector2(size.x - 330, p.y), Color(1, 1, 1, 0.06), 1); y += st
		txt(Vector2(26, 52), titolo, 36, Color.WHITE, true)
		txt(Vector2(26, 84), "Vista di lato: si scende dalle entrate ai rifugi", 21, Color(1, 1, 1, 0.7))
		txt(Vector2(26, sotto), "Vista dall'alto, stessa scala", 21, Color(1, 1, 1, 0.7))
		var x = size.x - 305; y = 120; txt(Vector2(x, y), "Legenda", 25, Color.WHITE, true); y += 38
		draw_line(Vector2(x, y-7), Vector2(x+34, y-7), Color.WHITE, 4); draw_line(Vector2(x, y-7), Vector2(x+34, y-7), Color("2f6bff"), 2); txt(Vector2(x+46, y), "una delle vie piu' brevi", 19, Color.WHITE); y += 30
		var cnt = {}
		for l in G.links: cnt[l.kind] = cnt.get(l.kind, 0) + 1
		for k in COL:
			if cnt.has(k): draw_line(Vector2(x, y-7), Vector2(x+34, y-7), COL[k], 4); txt(Vector2(x+46, y), "%s: %d" % [NOME[k], cnt[k]], 19, Color.WHITE); y += 30
		y += 10; mark(Vector2(x+17, y-7), Color("ffe04a"), 6); txt(Vector2(x+46, y), "tane di ragni: %d" % E.nests.size(), 19, Color.WHITE); y += 30
		mark(Vector2(x+17, y-7), Color("b05cff"), 6); txt(Vector2(x+46, y), "esploratori nemici: %d" % E.raiders.groups.size(), 19, Color.WHITE); y += 30
		diam(Vector2(x+17, y-7), Color("ffb020"), 6); txt(Vector2(x+46, y), "nicchie da scalare: %d" % G.niches.size(), 19, Color.WHITE); y += 30
		diam(Vector2(x+17, y-7), Color("ff3b3b"), 6); txt(Vector2(x+46, y), "voragini: %d" % G.links.reduce(func(a, z): return a + z.gaps.size(), 0), 19, Color.WHITE); y += 30
		draw_rect(Rect2(x+13, y-11, 8, 8), Color("8de07a")); txt(Vector2(x+46, y), "casse e cadaveri", 19, Color.WHITE); y += 30
		draw_circle(Vector2(x+17, y-7), 6, Color("ff7a2a")); txt(Vector2(x+46, y), "ristori: %d" % G.rests.size(), 19, Color.WHITE); y += 30
		draw_circle(Vector2(x+17, y-7), 8, Color(0.1, 0.45, 0.75)); txt(Vector2(x+46, y), "laghi: %d" % G.lakes.size(), 19, Color.WHITE); y += 44
		for t in ["%d sale grandi" % G.halls.size(), "%d sale nei tunnel" % G.rooms.size(), "%d m di profondita'" % DP, "%d m di larghezza" % W, "seed %d" % G.seed_v]: txt(Vector2(x, y), t, 19, Color(1, 1, 1, 0.75)); y += 27
	func mark(p, c, r): draw_circle(p, r + 1.5, Color.BLACK, true, -1, true); draw_circle(p, r, c, true, -1, true)
	func diam(p, c, r): draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r-1), p + Vector2(r+1, 0), p + Vector2(0, r+1), p + Vector2(-r-1, 0)]), c)
func _ready():
	await get_tree().process_frame
	var tg = float(dev.a.get("taglia", "0")); main._do_host(); Net.start_expedition(int(dev.a.get("seed", "1000")), tg)
	if dev.a.has("livello"): Net.level = int(dev.a.livello); main._go(0.0); await get_tree().process_frame
	g = main.game
	while g.loading(): await get_tree().process_frame
	var G = g.gen; var F = Foglio.new(); F.G = G; F.E = g.enemies; F.K = COL; F.N = NOME
	F.f = load("res://assets/fonts/body.woff2") if ResourceLoader.exists("res://assets/fonts/body.woff2") else ThemeDB.fallback_font; F.fb = load("res://assets/fonts/bold.woff2")
	# il lato piu' largo sta in orizzontale
	var best = 0.0; var lo = Vector3.ZERO; var hi = Vector3.ZERO
	for k in 36:
		var a = Vector3.RIGHT.rotated(Vector3.UP, k*PI/36); var mn = 1e9; var mx = -1e9
		for q in G._pa: mn = minf(mn, q.dot(a)); mx = maxf(mx, q.dot(a))
		if mx - mn > best: best = mx - mn; F.ax = a; lo.x = mn; hi.x = mx
	F.ay = F.ax.cross(Vector3.UP); lo.z = 1e9; hi.z = -1e9
	for q in G._pa: lo.y = minf(lo.y, q.y); hi.y = maxf(hi.y, q.y); lo.z = minf(lo.z, q.dot(F.ay)); hi.z = maxf(hi.z, q.dot(F.ay))
	var im = Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for x in 128: for y in 128: im.set_pixel(x, y, Color(1, 1, 1, clampf(63.0 - Vector2(x - 63.5, y - 63.5).length(), 0, 1)))
	im.generate_mipmaps(); F.disc = ImageTexture.create_from_image(im); F.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	F.W = best; F.DP = -lo.y; F.s = clampf(1750.0/best, 1.6, 4.0)
	F.titolo = "The Real Pain, " + ("primo livello di spedizione" if tg == 0 else "livello intero" if tg == 1 else "taglia %.2f" % tg)
	var m = 25.0*F.s; F.o = Vector2(130 + m - lo.x*F.s, 130 + m + hi.y*F.s); var h1 = 130 + 2*m + (hi.y - lo.y)*F.s
	F.sotto = h1 + 40; F.o2 = Vector2(F.o.x, h1 + 60 + m - lo.z*F.s)
	F.size = Vector2(130 + 2*m + best*F.s + 330, h1 + 80 + 2*m + (hi.z - lo.z)*F.s)
	var V = SubViewport.new(); V.size = Vector2i(F.size); V.render_target_update_mode = SubViewport.UPDATE_ALWAYS; V.msaa_2d = Viewport.MSAA_4X; add_child(V); V.add_child(F)
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var n = "user://mappa_%d_%s.png" % [G.seed_v, str(tg)]; V.get_texture().get_image().save_png(n); print("mappa ", V.size, " ", ProjectSettings.globalize_path(n)); get_tree().quit()
