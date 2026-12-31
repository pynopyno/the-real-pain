extends "res://tests/meccaniche.gd"
## Quanto restano fermi i ragni in caccia: 8 alla volta, lontani, verso un giocatore immortale dentro le gallerie.
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.start_expedition(int(dev.a.get("seed","1000")), 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; var G = g.gen; var E = g.enemies; E.raiders.groups.clear(); E.raiders.men.clear(); E.nests.clear(); E.sims.clear(); E.zones.clear(); E.director.set_physics_process(false); await w(0.5)
	var salti = [0, 0.0, 99.0, 0.0]      # quanti, il piu' lungo, il piu' vicino alla preda, il piu' lungo con la preda in vista
	Net.effect.connect(func(k, d):
		if k != "leap": return
		var l = d[1].distance_to(d[2]); var a = d[1].distance_to(p.chest()); var b = d[2].distance_to(p.chest()); salti[0] += 1; salti[1] = maxf(salti[1], l)
		if b < a - 0.6 and l > 3.6: salti[2] = minf(salti[2], b)
		for s in E.sims.values(): if s.pos == d[1] and s.see and s.get("prey", Vector3.INF) != Vector3.INF: salti[3] = maxf(salti[3], l if b < 13.5 else 0.0))
	var fermi = 0; var tot = 0; var arr = 0; var worst = 0.0
	for li in range(1, G.links.size(), int(dev.a.get("passo", "4"))):
		var l = G.links[li]; if l.pts.size() < 6: continue
		p.torch_on = false; await put(G.drop(l.pts[4]) + Vector3.UP * 0.2); p.set_physics_process(false)
		for id in Net.objs.keys(): Net._remove.rpc(id, "old")
		var q = l.pts[1]
		var n = {"pos": q, "n": Vector3.UP, "sp": [], "max": 8, "grow": 0.0, "mad": 0.0, "f": 0.5, "hall": -1, "alert": 99.0}
		for i in 8: E._spawn(n, true)
		E.nests.append(n); var last = {}; var still = {}; var came = {}; var mx = {}
		for k in int(dev.a.get("mezzi", "40")):
			for i in 30:
				await get_tree().physics_frame; p.hp = 100; p.global_position = p.global_position
			Net.states[1] = p.state()
			for s in n.sp:
				if s.pos.distance_to(p.chest()) < 3.5: came[s.id] = true
				if s.st == E.ATTACK and last.has(s.id) and s.pos.distance_to(last[s.id]) < 0.35 and s.pos.distance_to(p.chest()) > 3.5 and not s.has("leap"): still[s.id] = still.get(s.id, 0.0) + 0.5
				else: still[s.id] = 0.0
				mx[s.id] = maxf(mx.get(s.id, 0.0), still[s.id]); last[s.id] = s.pos
		for s in n.sp:
			if mx[s.id] >= 5.0: print("  fermo %.0f s  st %d size %d skill %s vede %s quit %.1f sdf %.2f su %s giocatore a %.1f (dy %.1f) wp %.1f mossa? %s" % [mx[s.id], s.st, s.size, s.get("skill", ""), s.see, s.quit, G.sdf(s.pos), s.up.snapped(Vector3.ONE * 0.1), s.pos.distance_to(p.chest()), s.pos.y - p.chest().y, s.pos.distance_to(s.get("wp", s.pos)), s.has("leap")])
		for id in mx: tot += 1; fermi += int(mx[id] >= 5.0); arr += int(came.has(id)); worst = maxf(worst, mx[id])
		if dev.a.has("mezzi"): print("  via %d %s: " % [li, l.kind], n.sp.map(func(s): return "%s%.0fm%s" % ["*" if came.has(s.id) else "", s.pos.distance_to(p.chest()), ["H", "S", "A", "F"][s.st] + ("q" if s.quit > 0 else "") + ("v" if s.see else "")]))
		E.nests.clear(); E.sims.clear(); p.set_physics_process(true)
	ok("balzi entro 28 m, mai addosso, corti se la preda e' vicina e li vede", salti[0] > 0 and salti[1] <= 28.1 and salti[2] > 7.0 and salti[3] <= 6.1, salti)
	print("  ragni %d, arrivati %d, fermi oltre 5 s %d, peggiore %.1f s" % [tot, arr, fermi, worst]); print("FALLITI ", fails + int(fermi > tot * 0.05)); get_tree().quit()
