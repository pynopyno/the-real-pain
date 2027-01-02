extends "res://tests/meccaniche.gd"
## Mappa dell'abisso: piu' caverne vere cucite una sotto l'altra, in un'immagine sola (con finestra).
## --seed= --tratti=3. A sinistra la sezione di lato, a destra i giri di rifugi visti dall'alto. Finisce in user://abisso_<seed>.png
const COL := {"galleria": Color("7fb2ff"), "fiume": Color("35d0e0"), "pozzo": Color("ff9a3c"), "abisso": Color("ff5140"), "buco": Color("ff5fa8"), "strettoia": Color("c9a6ff"), "camino": Color("9be36b")}
const TINTE := [Color("453b45"), Color("273f32"), Color("0f414a"), Color("532621"), Color("096556")]
class Foglio extends Control:
	var T = []; var ax = Vector3.RIGHT; var ay = Vector3.BACK; var s := 1.0; var o := Vector2.ZERO; var xr := 0.0; var f; var fb; var disc; var R := 1.0; var fondo := 0.0; var seme := 0
	func side(p): return o + Vector2(p.dot(ax), -p.y) * s
	func txt(p, t, z, c, b=false): draw_string(fb if b else f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, z, c)
	func blob(a, b, ra, rb, c):
		var n = maxi(1, ceili(a.distance_to(b) / maxf(minf(ra, rb) * 0.25, 0.7)))
		for i in n + 1:
			var t = float(i) / n; var r = lerpf(ra, rb, t) * 1.02; draw_texture_rect(disc, Rect2(a.lerp(b, t) - Vector2(r, r), Vector2(r, r) * 2), false, c)
	func tondo(p, r, c): draw_circle(p, r + 2, Color.BLACK, true, -1, true); draw_circle(p, r, c, true, -1, true)
	func _draw():
		draw_rect(Rect2(Vector2.ZERO, size), Color("0b0a0d"))
		for n in T.size():
			var t = T[n]; var G = t.g; var D = t.d; var tinta = TINTE[n % TINTE.size()]
			var ord = range(G._pa.size()); ord.sort_custom(func(i, j): return G._pa[i].dot(ay) < G._pa[j].dot(ay))
			for lay in 2:
				for i in ord:
					var a = G._pa[i]; var e = 1.4 if lay == 0 else 0.0
					blob(side(a + D), side(a + G._ab[i] + D), G._ra[i]*s + e, G._rb[i]*s + e, Color("6d6157") if lay == 0 else tinta.darkened(clampf(0.35 - a.dot(ay) / R * 0.35, 0, 0.6)))
			for l in G.lakes: draw_circle(side(l.pos + D), l.r*s*0.8, Color(0.1, 0.45, 0.75, 0.55), true, -1, true)
			for l in G.links:
				var pts = PackedVector2Array(); for q in l.pts: pts.append(side(q + D))
				if pts.size() > 1: draw_polyline(pts, Color(COL[l.kind], 0.5 if l.kind != "galleria" else 0.3), 1.5, true)
			for h in G.homes: draw_rect(Rect2(side(h.pos + D) - Vector2(2.5, 2.5), Vector2(5, 5)), Color("d9b98a"))
		for n in T.size():
			var t = T[n]; var G = t.g; var way = PackedVector2Array(); for q in G.path: way.append(side(q + t.d))
			draw_polyline(way, Color.WHITE, 5.0, true); draw_polyline(way, Color("2f6bff"), 3.0, true)
		var y = 0
		while o.y + y * s < fondo:
			var p = Vector2(26, o.y + y*s); var km = y % 1000 == 0
			txt(p + Vector2(0, 8), ("%d km" % (y / 1000)) if km and y > 0 else "%d m" % y, 28 if km else 19, Color(1, 1, 1, 0.95 if km else 0.5), km); draw_line(p + Vector2(95, 0), Vector2(xr - 60, p.y), Color(1, 1, 1, 0.22 if km else 0.05), 1.5); y += 250
		tondo(side(T[0].g.tops[0] + T[0].d), 9, Color("ff7a2a")); txt(side(T[0].g.tops[0] + T[0].d) + Vector2(18, -12), "PARTENZA", 26, Color.WHITE, true)
		for n in T.size():
			var t = T[n]; var G = t.g; var r = 190.0; var c = Vector2(xr + r + 10, 0)
			var my = 0.0
			for k in G.fins.size():
				var p = side(G.fins[k] + t.d); my += p.y / G.fins.size(); tondo(p, 9 if k == t.via else 7, Color("2f6bff") if k == t.via else Color("ff3b3b")); txt(p + Vector2(11, -7), str(k + 1), 20, Color.WHITE, true)
			c.y = my; draw_circle(c, r, tinta_(n), true, -1, true); draw_arc(c, r, 0, TAU, 96, Color(1, 1, 1, 0.35), 1.5, true)
			txt(c + Vector2(-r, -r - 42), "Giro di rifugi a %d km" % (n + 1), 27, Color.WHITE, true); txt(c + Vector2(-r, -r - 16), "%d rifugi, visti dall'alto" % G.fins.size(), 19, Color(1, 1, 1, 0.7))
			var q = r * 0.9 / 560.0
			for k in G.fins.size():
				var p = c + Vector2(G.fins[k].dot(ax), G.fins[k].dot(ay)) * q; tondo(p, 11 if k == t.via else 8, Color("2f6bff") if k == t.via else Color("ff3b3b")); txt(p + Vector2(14, 7), str(k + 1), 21, Color.WHITE, true)
		for i in 60: draw_rect(Rect2(0, fondo - 300 + i * 5, xr - 40, 5), Color(0.043, 0.039, 0.051, i / 60.0))
		txt(Vector2(o.x - 190, fondo - 25), "… e continua, un chilometro alla volta", 26, Color(1, 1, 1, 0.85), true)
		txt(Vector2(26, 52), "The Real Pain, l'abisso", 38, Color.WHITE, true); txt(Vector2(26, 86), "Vista di lato dei primi %d chilometri, seme %d" % [T.size(), seme], 21, Color(1, 1, 1, 0.7))
		y = 130; txt(Vector2(xr, y), "Legenda", 25, Color.WHITE, true); y += 36
		for v in [["una delle vie possibili", Color("2f6bff")], ["pozzo", COL.pozzo], ["abisso, salta una fascia", COL.abisso], ["buco a strapiombo", COL.buco], ["strettoia", COL.strettoia], ["camino, si risale", COL.camino], ["fiume", COL.fiume], ["galleria", COL.galleria]]: draw_line(Vector2(xr, y - 7), Vector2(xr + 32, y - 7), v[1], 4); txt(Vector2(xr + 44, y), v[0], 20, Color.WHITE); y += 28
		for v in [["rifugio", Color("ff3b3b")], ["rifugio scelto in questo esempio", Color("2f6bff")], ["lago", Color(0.1, 0.45, 0.75)], ["case", Color("d9b98a")]]: tondo(Vector2(xr + 16, y - 7), 7, v[1]); txt(Vector2(xr + 44, y), v[0], 20, Color.WHITE); y += 28
	func tinta_(n): return TINTE[n % TINTE.size()].darkened(0.3)
func _ready():
	await get_tree().process_frame
	var F = Foglio.new(); var seme = int(dev.a.get("seed", "1000")); F.seme = seme; var via = 0; var D = Vector3.ZERO; var s0 = seme
	for n in int(dev.a.get("tratti", "3")):
		var G = CaveGen.new(s0, n + 1, Bal.size_of_level(n + 1))
		if n > 0:      # si cuce sulla stanza del rifugio: lo scarto dev'essere lo stesso per tutti
			var prima = F.T[-1]; var sc = []
			for k in G.tops.size(): sc.append(prima.g.fins[k] + prima.d - G.tops[k])
			D = sc[prima.via]; ok("rifugi e entrate combaciano, tratto %d" % (n + 1), G.tops.size() == prima.g.fins.size() and sc.all(func(x): return x.distance_to(D) < 25.0), sc.map(func(x): return snappedf(x.distance_to(D), 0.1)))
			G.enter(prima.via)
		via = 0; for k in G.fins.size(): if G.fins[k].distance_to(G.path[-1]) < G.fins[via].distance_to(G.path[-1]): via = k
		F.T.append({"g": G, "d": D, "via": via}); s0 = Bal.below(s0); print("  tratto %d: %d sale, %d entrate, %d rifugi, via %d" % [n + 1, G.halls.size(), G.tops.size(), G.fins.size(), via + 1]); await get_tree().process_frame
	var lo = 1e9; var hi = -1e9; var giu = 0.0; var su = -1e9
	for t in F.T: for q in t.g._pa: var z = q + t.d; lo = minf(lo, z.x); hi = maxf(hi, z.x); giu = minf(giu, z.y); su = maxf(su, z.y); F.R = maxf(F.R, absf(z.z))
	F.f = load("res://assets/fonts/body.woff2"); F.fb = load("res://assets/fonts/bold.woff2")
	var im = Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for x in 128: for y in 128: im.set_pixel(x, y, Color(1, 1, 1, clampf(63.0 - Vector2(x - 63.5, y - 63.5).length(), 0, 1)))
	im.generate_mipmaps(); F.disc = ImageTexture.create_from_image(im); F.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	F.s = 1.0; F.o = Vector2(170 - lo, 150 + su); F.xr = 170 + hi - lo + 90; F.fondo = F.o.y - giu + 190; F.size = Vector2(F.xr + 440, F.fondo + 20)
	var V = SubViewport.new(); V.size = Vector2i(F.size); V.render_target_update_mode = SubViewport.UPDATE_ALWAYS; V.msaa_2d = Viewport.MSAA_4X; add_child(V); V.add_child(F)
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var nome = "user://abisso_%d.png" % seme; V.get_texture().get_image().save_png(nome); print("mappa ", V.size, " ", ProjectSettings.globalize_path(nome)); print("FALLITI ", fails); get_tree().quit()
