extends SceneTree
## Le stanze fra una caverna e l'altra: ci sono sempre, attorno e' roccia, ci si arriva camminando e dentro e' tutto libero.
## -- primo ultimo taglia
func _init():
	var a = OS.get_cmdline_user_args(); var bad = 0; var alti = 0; var porte = 0
	for s in range(int(a[0]), int(a[1]) + 1):
		for l in [1, 2]:
			var t0 = Time.get_ticks_msec()
			var g = CaveGen.new(s, l, float(a[2]) if a.size() > 2 else 0.2)
			var why = []
			if g.gates.size() != g.fins.size() + (g.tops.size() if l > 1 else 0): why.append("stanze %d" % g.gates.size())
			for G in g.gates:
				var hall = g.tops[G.n] if G.up else g.fins[G.n]
				# dal centro della sala alla porta, mezzo metro per volta
				var y = g.drop(hall + Vector3.UP, 6.0).y; var far = Vector2(G.o.x - hall.x, G.o.z - hall.z).length(); var step = 0.0
				for i in int(far / 0.5) + 1:
					var p = hall.lerp(G.o, i * 0.5 / far); p.y = y + 1.5
					if g.sdf(p) > -0.3: why.append("chiuso a %.1f m di %.1f (sdf %.2f)" % [i * 0.5, far, g.sdf(p)]); break
					var q = g.drop(p, 6.0).y; step = maxf(step, absf(q - y)); y = q
				alti += int(step > 0.5); porte += 1
				if step > 1.1: why.append("gradino %.1f" % step)
				if absf(y - G.o.y) > 0.3: why.append("pavimento %.2f" % (y - G.o.y))
				for h in g.homes:
					for i in int(far / 0.7):
						var p = G.o.lerp(hall, i * 0.7 / far); p.y = G.o.y + 1.0
						if Homes.inside(h, p, 1.2): why.append("casa"); break
				for m in g.boulders:
					if Passaggio.near(G, m.get("pos", m.get("o", Vector3.INF)), 0.5): why.append("masso")
				for c in g.coves:
					for p in c.pts:
						if Passaggio.near(G, p, 0.0): why.append("insenatura"); break
				if g.water_at(G.o).x > 0.0 or g.water_at(G.door).x > 0.0: why.append("acqua")
			bad += int(not why.is_empty())
			print("seme %d grotta %d  %d ms  %s" % [s, l, Time.get_ticks_msec() - t0, "ok" if why.is_empty() else ", ".join(why)])
	print("porte %d, con un gradino oltre mezzo metro %d" % [porte, alti]); print("FALLITI ", bad); quit()
