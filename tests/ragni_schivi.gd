extends "res://tests/meccaniche.gd"
## BGE e Recluse (0.51): tirano da lontano, non mordono, non vengono mai incontro e scappano da chi si avvicina.
func _ready():
	await get_tree().process_frame; main.hero = Hero.new({}); main._do_host(); await w(0.2); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1001")), 0.35); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; p._safe = 0.0; var E = g.enemies; var G = g.gen
	for n in [E, E.director, E.zombies, E.raiders]: n.set_physics_process(false)
	E.nests.clear(); E.sims.clear(); E.zones.clear(); E.zombies.men.clear(); E.raiders.groups.clear(); E.raiders.men.clear(); E.critters.all.clear(); await w(0.5)
	var eff = {"web": 0, "spit": 0, "spider_bite": 0, "leap": 0}; Net.effect.connect(func(k, d): if eff.has(k): eff[k] += 1)
	var halls = G.halls.slice(1).filter(func(H): return H.r > 15); var close = 0; var steps = 0; var ran = 0; var kept = 0; var N = 0; var hits = {1: 0, 2: 0}
	for k in [1, 2]: for j in 12:
		var H = halls[j % halls.size()]; var d = Vector3.FORWARD.rotated(Vector3.UP, j * 1.7); var t = G.march(H.pos, d, 40.0); if t < 5.0: continue
		var nest = {"pos": H.pos + d * (t - 0.5), "n": G.normal(H.pos + d * (t - 0.5), 0.6), "sp": [], "max": 0, "grow": 0.0, "mad": 0.0, "f": 0.0, "hall": 1, "alert": 9.0}
		E._spawn(nest, true); var s = nest.sp[0]; E.fauna.assign(s, G, k); s.shot = 0.5; N += 1
		var q = G.drop(H.pos.lerp(nest.pos, 0.3), 40.0) + Vector3.UP * 1.1; var a0 = eff[E.Fauna.SKILLS[k]]; var d0 = s.pos.distance_to(q); var d1 = d0
		# il giocatore fermo a mezza hall, poi gli corre dietro sul pavimento a 4,5 m/s per sei secondi
		for i in 300:
			var was = s.pos; E._think(s, 0.05, [[1, q, false, false, Vector3.DOWN, "machete"]]); steps += 1
			if not s.has("leap") and s.pos.distance_to(q) < was.distance_to(q) - 0.02: close += 1
			if i == 179: d1 = s.pos.distance_to(q)
			if i >= 180: var to = (s.pos - q) * Vector3(1, 0, 1); var go = G.drop(q + to.limit_length(1.0) * 4.5 * 0.05, 8.0) + Vector3.UP * 1.1; if absf(go.y - q.y) < 0.6 and G.sdf(go) < -0.3: q = go
		ran += int(d1 >= minf(Bal.SHY[k], d0) - 0.1); kept += int(s.pos.distance_to(q) > 3.0); hits[k] += int(eff[E.Fauna.SKILLS[k]] > a0)
		E.sims.erase(s.id)
	print("  ragni ", N, " passi ", steps, " verso di te ", close, " a distanza ", ran, " non raggiunti ", kept, " hanno tirato ", hits, " ", eff)
	ok("mai un passo verso il giocatore", close == 0, close); ok("non mordono", eff.spider_bite == 0, eff); ok("si tengono lontani", ran >= N * 0.85, [ran, N]); ok("inseguiti, scappano", kept >= N * 0.85, [kept, N]); ok("tirano tutti e due", hits[1] >= 6 and hits[2] >= 6, hits)
	# le ondate non li portano addosso, il mazzo resta quello
	if E.Fauna.ready():
		var F = E.Fauna.new(); var seen = {}
		for i in 400: var c = F.draw(true); seen[c] = seen.get(c, 0) + 1
		ok("nelle ondate non ci sono", seen.keys().all(func(c): return c in F.HUNTERS) and seen.size() == 4, seen); var L = E.Fauna.new(); var n = 0
		for i in 100: n += int(L.draw() in [1, 2])
		ok("nelle tane si'", n == 13, n)
	print("FALLITI ", fails); get_tree().quit()
