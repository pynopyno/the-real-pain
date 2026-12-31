extends "res://tests/meccaniche.gd"
## Ragni e vermi: tane, luce, inseguimento, morso, preavviso, schivata.
func look2(at):
	var d = (at - p.cam.global_position).normalized(); p.yaw = atan2(-d.x,-d.z); p.rotation.y = 0; p.pitch = asin(clampf(d.y,-1,1)); p.cam.global_rotation = Vector3(p.pitch, p.yaw, 0)
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.start_expedition(int(dev.a.get("seed","1000")), float(dev.a.get("taglia", "1"))); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; var G = g.gen; var E = g.enemies; E.zombies.men.clear(); await w(0.5)
	if dev.a.get("parte", "") != "armi" and dev.a.get("parte", "") != "esplo": E.raiders.groups.clear(); E.raiders.men.clear()
	if not dev.a.get("parte", "") in ["incontri", "spalle", "resa"]: E.director.set_physics_process(false)
	var ups = E.nests.map(func(n): return n.pos.y); print("  tane %d, ragni %d, zone vermi %d, prima tana a %s m" % [E.nests.size(), E.sims.size(), E.zones.size(), ups.max()])
	ok("bivacco sicuro", E.nests.all(func(n): return n.pos.distance_to(G.start_pos) > 60))
	# movimento sulla superficie, per molti ragni
	var bad = 0; var tot = 0
	for id in E.sims:
		if tot >= 20: break
		if not E.sims[id].species in [0, 1, 2, 5]: continue      # gli altri non strisciano sulla roccia
		tot += 1; var s = E.sims[id].duplicate(); var a = s.pos
		for i in 200: E.crawl(s, Vector3(sin(id), cos(id*2.0), sin(id*3.0)).normalized() if i < 100 else Vector3.DOWN, 0.23)
		if G.sdf(s.pos) > 0.3 or G.sdf(s.pos) < -1.6: bad += 1; print("    staccato: specie ", s.species, " taglia ", s.size, " hov ", s.hov, " sdf ", G.sdf(s.pos), " partenza ", G.sdf(a))
	ok("restano aderenti alla roccia", bad == 0, "%d su %d fuori" % [bad, tot])
	var part = dev.a.get("parte", "")
	if part in ["", "lotta"]:      # il corpo a corpo si misura contro i ragni di sempre
		for q in E.sims.values(): E.fauna.assign(q, G, 0); q.pos = q.nest.pos; q.up = q.nest.n; q.hp = Bal.SPIDER_SIZES[q.size].hp; q.hov = E.HOVER * Bal.SPIDER_SIZES[q.size].scale
	if part in ["", "caccia"]:
		# caccia vera: 6 tane, giocatore fermo sul pavimento della hall
		var bites = 0; var safe = 0; var tried = 0
		for nest in E.nests.slice(0, 6):
			var H = G.halls[0]
			for h in G.halls: if h.pos.distance_to(nest.pos) < H.pos.distance_to(nest.pos): H = h
			var at = G.drop(Vector3(H.pos.x, H.floor+2, H.pos.z) + Vector3(cos(H.h),0,sin(H.h))*H.r*0.5) + Vector3.UP*0.2
			tried += 1
			p.torch_on = false; await put(at); Net.send_effect("slime", [p.chest(), Vector3.DOWN*3, 0]); await w(0.3); p.bot = {"x":1}; p.hp = 100
			var mn = 99.0
			for i in 60*6:
				await get_tree().physics_frame
				for s in nest.sp: mn = min(mn, s.pos.distance_to(p.chest()))
			if p.hp >= 100: safe += 1
			var st = nest.sp.map(func(s): return s.st)
			for b in g._balls: b.t = 0.0
			p.hp = 100; var t = 0.0
			while t < 20 and p.hp >= 100: await get_tree().physics_frame; t += 1.0/60
			if p.hp < 100: bites += 1
			var dd = 99.0
			for s in nest.sp: dd = min(dd, s.pos.distance_to(p.chest()))
			print("    tana %s: %d ragni, distanza %.0f; nella melma minimo %.1f m %s; al buio %s" % [Vector3i(nest.pos), nest.sp.size(), nest.pos.distance_to(at), mn, st, ("morso dopo %.1f s" % t) if p.hp < 100 else "nessun morso, il piu' vicino a %.1f m" % dd])
			if p.hp < 100:
				pass
			p.torch_on = false
		ok("nella luce della melma nessun morso", safe == tried, "%d/%d" % [safe, tried]); ok("al buio mordono", bites >= tried*0.7, "%d/%d" % [bites, tried])
		p.torch_on = true
	if part in ["", "lotta"]:
		# combattimento: mirando e colpendo il ragno muore, senza la luce
		var kills = 0; var fights = 0; var lost = 0.0
		for nest in E.nests.slice(0, 5):
			if nest.sp.is_empty(): continue
			fights += 1; p.hp = 100; p.torch_on = false
			var H = G.halls[0]
			for h in G.halls: if h.pos.distance_to(nest.pos) < H.pos.distance_to(nest.pos): H = h
			await put(G.drop(Vector3(H.pos.x, H.floor+2, H.pos.z) + Vector3(cos(H.h),0,sin(H.h))*H.r*0.5) + Vector3.UP*0.2)
			# si prova il martello, contro piccoli e medi (un grosso ne regge dieci): chi sputa sta lontano apposta, e chi ha la tana troppo distante non sente
			for q in nest.sp: q.size = mini(q.size, 1); E.fauna.assign(q, G, 0); q.skill = ""; q.quit = 0.0; q.hp = Bal.SPIDER_SIZES[q.size].hp; q.hov = E.HOVER * Bal.SPIDER_SIZES[q.size].scale
			if nest.pos.distance_to(p.position) > Bal.SPIDER_SENSE: fights -= 1; continue
			var had = nest.sp.size(); var t = 0.0; var hits = 0
			while t < 25 and nest.sp.size() == had and p.alive:
				await get_tree().physics_frame; t += 1.0/60
				var q = null; var bd = 3.0
				for id in E._vis:
					var dd = E._vis[id].n.position.distance_to(p.cam.global_position)
					if dd < bd: bd = dd; q = E._vis[id].n.position
				if q != null:
					var v = (q - p.cam.global_position).normalized(); p.yaw = atan2(-v.x, -v.z); p.pitch = asin(clampf(v.y,-1,1))
					if p._blow_t <= 0.0: await tap("melee"); hits += 1
				p.hp = maxf(p.hp, 20)
			if nest.sp.size() < had: kills += 1
			print("    scontro: %d ragni, %.0f s, %d colpi, vita rimasta %.0f, fiato %.0f" % [had, t, hits, p.hp, p.stamina])
		ok("il martello uccide i ragni", fights > 0 and kills >= fights*0.6, "%d/%d" % [kills, fights])
		p.torch_on = true
	if part in ["", "vermi"]:
		# vermi: appeso in parete in una zona infestata
		var hits = 0; var dodge = 0; var n = 0; var warned = 0
		for z in E.zones.slice(0, 8):
			for h in z.holes:
				if absf(h[1].y) > 0.35: continue
				await put(h[0] + h[1]*0.65 - Vector3.UP*1.1); await aim(h[0]); await tap("grab")
				if p.mode == 1: break
			if p.mode != 1: continue
			n += 1; z.ag = 0.5; z.cool = 0; p.hp = 100
			for k in 3: Net.send_effect("snd", ["hammer%d" % k, p.chest(), 1.0])
			var t = 0.0; p.bot = {"x":1}
			while E._worms.is_empty() and t < 20: await get_tree().physics_frame; t += 1.0/60; p.stamina = 100
			if E._worms.is_empty(): continue
			warned += int(z.warned)
			await w(Bal.WORM_WARN + 0.3)
			if p.hp < 100 and p.mode != 1: hits += 1
			p.velocity = Vector3.ZERO; p.frozen = true; await w(3.2); p.frozen = false
			# seconda volta: ci si sposta appena la roccia cede
			await put(z.holes[0][0] + z.holes[0][1]*0.65 - Vector3.UP*1.1)
		ok("il verme fa staccare chi resta fermo", n > 0 and hits >= n*0.7, "%d/%d, preavviso %d" % [hits, n, warned])
		# schivata: verme generato addosso, il giocatore cammina via
		await put(G.start_pos + Vector3.UP*0.5); p.hp = 100
		Net.send_effect("worm", [p.global_position + Vector3.DOWN*0.1, Vector3.UP, 1]); p.bot = {"fwd":true}; await w(2.2); p.bot = {"x":1}; ok("spostandosi lo si schiva", p.hp >= 100, p.hp)
		var zi = E.zones.size()-1
		if zi >= 0:
			E._worms.clear(); Net.send_effect("worm", [p.global_position + Vector3.FORWARD*1.2, Vector3.UP, 1, zi]); await w(Bal.WORM_WARN + 0.2); p.hp = 100
			for i in 3: Net.strike("worm", zi, Bal.HAMMER_DAMAGE, p.chest())
			await w(0.1); ok("tre colpi uccidono il verme", E.zones[zi].hp <= 0)
	if part == "armi":
		# colpi necessari per taglia, sparando davvero
		E.set_physics_process(false); E.raiders.set_physics_process(false)
		p.bag = Bag.new(3); for k in ["pistol", "shotgun"]: p.bag.add(k, 1)
		var N = E.nests[0]; await put(N.pos + N.n*4.0); p.set_physics_process(false); p.global_position = N.pos + N.n*4.0 - Vector3.UP*1.6; p.torch_on = true
		for size in 3:
			for head in [false, true]:
				for gn in ["pistol", "shotgun"]:
					E._spawn(N); var s = N.sp[-1]; s.size = size; s.hov = 0.32*Bal.SPIDER_SIZES[size].scale; s.hp = Bal.SPIDER_SIZES[size].hp; s.pos = N.pos; for k in 8: E.crawl(s, Vector3(0.1,1,0), 0.05)
					for o in N.sp.duplicate(): if o != s: E.sims.erase(o.id); N.sp.erase(o)
					for id in E._vis.keys(): E._vis[id].n.queue_free(); E._vis.erase(id)
					p._select(Bal.HAND_ITEMS.find(gn)); p.focus = 1.0; p.mags = {"pistol": 7, "shotgun": 3}; p.bag.put("bullets", 99); p.bag.put("shells", 99); var shots = 0; var t = 0.0
					while E.sims.has(s.id) and t < 15:
						E._broadcast(); await get_tree().process_frame; t += 1.0/60
						if not E._vis.has(s.id): continue
						var n = E._vis[s.id].n; var at = n.transform * (Vector3(0,0.12,0.42) if head else Vector3(0,0.16,-0.55))
						var v = (at - p.cam.global_position).normalized(); p.yaw = atan2(-v.x,-v.z); p.pitch = asin(clampf(v.y,-1,1))
						if t > 0.6 and p._gun_t <= 0 and p.mags[gn] > 0 and p.reloading <= 0:
							var m0 = p.mags[gn]; await tap("use"); if p.mags[gn] < m0: shots += 1
					if E.sims.has(s.id) and s.hp >= Bal.SPIDER_SIZES[size].hp: print("      mai colpito: muro a ", G.march(p.cam.global_position, (s.pos - p.cam.global_position).normalized(), 40.0), " ragno a ", s.pos.distance_to(p.cam.global_position))
					print("    ragno %d %s %s: %d colpi%s" % [size, "testa" if head else "corpo", gn, shots, "" if not E.sims.has(s.id) else "  VIVO %.0f" % s.hp])
		p.mags.pistol = 0; p.bag.put("bullets", 5); p._select(0); await tap("reload"); await w(6.5); p.set_physics_process(true); ok("ricarica", p.mags.pistol == 5 and p.count("bullets") == 0, p.mags)
	if part == "esplo":
		var R = E.raiders; print("  gruppi %d, esploratori %d" % [R.groups.size(), R.men.size()]); var done = 0; var stats = {"spari": 0, "a_segno": 0, "danno": 0.0}; var moods = {}
		Net.foe_hit.connect(func(k, d, f): if k == "bullet": stats.a_segno += 1; stats.danno += d)
		Net.effect.connect(func(k, d): if k == "shot" and d[3] == 0: stats.spari += 1)
		for gr in R.groups.slice(0, 5):
			var m = gr.men[0]; var n0 = gr.men.size(); var a0 = m.pos; await put(gr.men[0].pos + Vector3.UP*0.3); p.torch_on = true; var s0 = stats.spari; var kills = E.sims.size(); var t = 0.0; var hp = 0.0; var far = 0.0; var mood = -1; var tm = 0.0; stats.a_segno = 0; stats.danno = 0.0; var inw = 0
			while t < 22 and not gr.men.is_empty():
				await get_tree().physics_frame; t += 1.0/60; p.hp = 100
				for x in gr.men:
					far = max(far, x.pos.distance_to(a0)); if G.sdf(x.pos + Vector3.UP) > -0.1: inw += 1
				if gr.mood != 0 and mood < 0: mood = gr.mood; tm = t
			print("    gruppo di %d, ragni %d: spari %d, ragni uccisi %d, umore %s dopo %.0f s, colpito %d volte per %.0f, spostati %.0f m, vivi %d, nel muro %d" % [n0, gr.nest.max, stats.spari - s0, kills - E.sims.size(), ["nessuno","accanito","attacca","scappa"][max(mood,0)], tm, stats.a_segno, stats.danno, far, gr.men.size(), inw]); done += int(stats.spari > s0)
		ok("i gruppi sparano ai mutanti", done >= mini(4, R.groups.size()), done)
		# un giocatore li uccide e lasciano lo zaino
		var gr = null
		for x in R.groups: if not x.men.is_empty(): gr = x
		var m = gr.men[0]; E.director.set_process(false); var o0 = Net.objs.size(); gr.awake = true; await put(m.pos + Vector3.UP*0.3); Net.strike("raider", m.id, 50, p.chest()); await w(0.1); ok("se gli spari reagisce", gr.mood in [1, 2], gr.mood); m.hp = minf(m.hp, 50.0); m.ward = 0.0; Net.strike("raider", m.id, 60, p.chest()); await w(0.2); ok("muore e lascia lo zaino", not R.men.has(m.id) and Net.objs.size() > o0, [R.men.has(m.id), m.hp, o0, Net.objs.size()])
	if part in ["", "incontri"]:
		# le fasi da sole: un'ora per profondita', senza caverna
		var D = E.director; var rate = []
		for f in [0.1, 0.5, 1.0]:
			for pace in [1.0, Bal.MEET_STEEP, Bal.MEET_WALK]:
				var c = Director.fresh(); var ev = []; var kinds = {}; var sum_n = 0
				for i in 36000:
					Director.step(c, 0.1, f, pace); kinds[c.kind] = kinds.get(c.kind, 0) + 1
					if c.queue > 0: sum_n += c.queue; ev.append([i*0.1, c.queue]); c.queue = 0
				var gap = 0.0; var big = 0; var short = 0
				for i in range(1, ev.size()): var g2 = ev[i][0]-ev[i-1][0]; gap = maxf(gap, g2); big = maxi(big, ev[i][1]); short += int(g2 < 10)
				for k in kinds: kinds[k] = "%d%%" % (kinds[k]/360)
				rate.append(sum_n/60.0); print("    prof %.1f %s: %.1f nemici al minuto, vuoto piu' lungo %.0f s, branco piu' grosso %d, arrivi entro 10 s dal precedente %d%%, fasi %s" % [f, {1.0: "altrove", Bal.MEET_STEEP: "in verticale", Bal.MEET_WALK: "via a piedi"}[pace], sum_n/60.0, gap, big, 100*short/ev.size(), kinds])
		ok("piu' nemici scendendo", rate[6] > rate[0]*1.2, rate); ok("pochi in verticale", rate[1] < rate[2]*0.4 and rate[7] < rate[8]*0.4); ok("di piu' sulla via a piedi", rate[2] > rate[0]*1.15 and rate[8] > rate[6]*1.15)
		# nei tunnel veri: quanto ci mettono ad arrivare addosso
		var L = G.links.filter(func(l): return l.safe and l.kind == "galleria"); var arr = 0; var res = []; var born = 0
		for i in 8:
			var pts = L[(i*7+3) % L.size()].pts; var at = G.drop(pts[pts.size()/2]) + Vector3.UP*0.2; await put(at); p.torch_on = false; p.hp = 100
			for s in E.sims.values(): if s.nest.has("wild"): E.sims.erase(s.id); s.nest.sp.erase(s)
			var m0 = D.met; D._t.clear(); D._t[Net.me()] = {"kind": "pack", "left": 60.0, "next": 99.0, "queue": 4, "tries": 0}
			var t = 0.0; var first = -1.0; var b0 = -1.0
			while t < 35 and first < 0:
				await get_tree().physics_frame; t += 1.0/60; p.velocity = Vector3.ZERO
				if b0 < 0 and D.met > m0: b0 = t
				if p.hp < 100: first = t
			if b0 >= 0: born += 1
			if first >= 0: arr += 1
			var near = 99.0; for s in E.sims.values(): near = minf(near, s.pos.distance_to(p.chest()))
			res.append("nati %.1f morso %.0f (min %.0f m)" % [b0, first, near])
		print("    ", res); ok("nascono nei tunnel", born == 8, born); ok("arrivano addosso", arr >= 6, "%d/8" % arr)
		p.hp = 100; await put(G.start_pos + Vector3.UP*0.3); var m1 = D.met; D._t.clear(); await w(40); ok("niente incontri al bivacco", D.met == m1)
	if part in ["", "spalle"]:
		# cammina in un tunnel: chi arriva da dietro nasce dove nessuno guarda, e raggiunge
		var D = E.director; var L = G.links.filter(func(l): return l.safe and l.kind == "galleria" and l.pts.size() > 5); var ok_n = 0; var seen = 0; var hit = 0; var cnt = 0; for k in G.nooks: cnt += G.nooks[k].size()
		for i in 6:
			var pts = L[(i*5+2) % L.size()].pts; await put(G.drop(pts[1]) + Vector3.UP*0.2); p.torch_on = false; p.set_physics_process(false); D._t[Net.me()] = {"kind": "calm", "left": 999.0, "next": 0.0, "queue": 0, "tries": 0}
			for s in E.sims.values(): if s.nest.has("wild"): E.sims.erase(s.id); s.nest.sp.erase(s)
			for j in range(1, mini(pts.size()-1, 6)):
				for k in 10: p.global_position = pts[j].lerp(pts[j+1], k/10.0) - Vector3.UP*0.5; look2(pts[j+1]); await get_tree().physics_frame; await get_tree().physics_frame
			D._t[Net.me()] = {"kind": "steady", "left": 99.0, "next": 99.0, "queue": 1, "tries": 1, "back": true}; p.hp = 100; var m0 = D.met; var b0 = D.met_behind; var t = 0.0; var near = 99
			while t < 25 and p.hp >= 100:
				await get_tree().physics_frame; t += 1.0/60
				if D.met > m0 and near == 99:
					near = 0; var w0 = E.nests[0].way[0]; ok_n += int(D.met_behind > b0); var v = w0 - p.chest()
					if v.normalized().dot(-p.cam.global_basis.z) > 0.1 and E.raiders.sees(w0, p.chest()): seen += 1
			hit += int(p.hp < 100 or E.sims.values().any(func(q): return q.nest.has("wild") and q.pos.distance_to(p.chest()) < 3.5)); print("      ", E.sims.values().filter(func(q): return q.nest.has("wild")).map(func(q): return [q.species, int(q.pos.distance_to(p.chest())), "vede" if q.see else "", "mollato" if q.quit > 0 else "", int(q.stuck)]), " vita ", p.hp);   # qui il giocatore e' sospeso a mezz'aria
			p.set_physics_process(true)
		print("    pieghe %d; alle spalle %d/6, nati in vista %d, arrivati %d" % [cnt, ok_n, seen, hit]); ok("arrivano da dietro", ok_n >= 4, ok_n); ok("mai nati in vista", seen == 0); ok("raggiungono", hit >= 4, hit)
	if part in ["", "tiri"]:
		# ragnatele e sputi, in una sala: a segno su chi sta fermo, schivabili, tagliabili
		var H = G.halls[0]
		for h in G.halls: if h.band > 0 and h.r > H.r and not h.lake: H = h
		for q in E.sims.values(): q.nest.sp.erase(q)
		E.sims.clear(); E.nests.clear(); var eff = {"web": 0, "spit": 0, "spider_aim": 0}; Net.effect.connect(func(k, d): if eff.has(k): eff[k] += 1)
		var c = G.drop(H.pos) + Vector3.UP*0.2; var dir = Vector3.ZERO; var bl = 0.0
		for i in 16:
			var d = Vector3(cos(i*TAU/16), 0.0, sin(i*TAU/16)); var m = G.march(c + Vector3.UP, d, 30); if m < 0: m = 30.0
			if m > bl: bl = m; dir = d
		for kind in ["web", "spit"]:
			var got = 0; var cutn = 0; var dod = 0; var pull = 0.0; var N = 5
			for mode in ["fermo", "schiva", "taglia"]:
				if kind == "spit" and mode == "taglia": continue
				for i in N:
					p.untie(); p.frozen = false; p.velocity = Vector3.ZERO; await put(c); p.hp = 100; p.torch_on = false
					var q = G.drop(c + dir*minf(bl - 2, 9.0) + Vector3.UP); var nest = {"pos": q, "n": Vector3.UP, "sp": [], "max": 0, "grow": 0.0, "mad": 0.0, "f": 0.0, "hall": -1, "alert": 9.0}
					E.nests.append(nest); E._spawn(nest, true); var s = nest.sp[0]; s.skill = kind; s.shot = 0.1; s.pos = q + Vector3.UP*s.hov; s.off = Vector3.ZERO
					var a0 = eff[kind]; var t = 0.0; var d0 = 0.0; var hit = false
					while eff[kind] == a0 and t < 6: await get_tree().physics_frame; t += 1.0/60; s.cool = 0.0; if mode == "schiva" and eff.spider_aim > 0 and s.aim > 0 and s.aim < 0.35: p.bot = {"right": true} if i % 2 else {"left": true}; p.yaw = atan2(-dir.x, -dir.z)
					d0 = p.chest().dot(dir); t = 0.0
					while t < 1.9:
						await get_tree().physics_frame; t += 1.0/60; s.cool = 9.0; s.shot = 9.0
						if E.shots.held(): hit = true
						if p.hp < 100 and kind == "spit": hit = true
						if mode == "taglia" and hit and E.shots.held() and p._blow_t <= 0: await tap("melee"); if not E.shots.held(): cutn += 1; break
					if mode == "fermo":
						got += int(hit)
						if kind == "web": pull += p.chest().dot(dir) - d0
					if mode == "schiva": dod += int(not hit)
					p.bot = {"x":1}; E.sims.erase(s.id); E.nests.erase(nest); await w(0.7)
			print("    %s: a segno da fermo %d/%d, schivati %d/%d%s" % [kind, got, N, dod, N, (", tirato di %.1f m, tagliate %d/%d" % [pull/N, cutn, N]) if kind == "web" else ""])
			ok(kind + " colpisce chi sta fermo", got >= N - 1, got); ok(kind + " si schiva", dod >= 3, dod)
			if kind == "web": ok("tira verso il ragno", pull/N > 2.0, pull/N); ok("il martello la taglia", cutn >= N - 1, cutn)
	if part in ["", "resa"]:
		# nessuno insegue per sempre: chi resta sul posto, e chi scappa dietro l'angolo
		var D = E.director; var L = G.links.filter(func(l): return l.safe and l.kind == "galleria"); var res = []; var stay = 0; var fled = 0; var n = 4
		for i in n:
			for flee in [false, true]:
				var pts = L[(i*5+1) % L.size()].pts; await put(G.drop(pts[3]) + Vector3.UP*0.2); p.torch_on = false; p.hp = 100
				for s in E.sims.values(): if s.nest.has("wild"): E.sims.erase(s.id); s.nest.sp.erase(s)
				for x in E.nests: if not x.has("wild"): x.max = 0; for s in x.sp: E.sims.erase(s.id)
				for x in E.nests: if not x.has("wild"): x.sp.clear()
				D._t[Net.me()] = {"kind": "pack", "left": 999.0, "next": 999.0, "queue": 3, "tries": 1}; var t = 0.0; var met = false; var t0 = 0.0
				while t < 20 and not met: await get_tree().physics_frame; t += 1.0/60; p.hp = 100; met = E.sims.values().any(func(s): return s.met)
				if flee: await put(G.drop(pts[mini(9, pts.size()-2)]) + Vector3.UP*0.2)
				t = 0.0
				while t < 75 and not E.sims.is_empty(): await get_tree().physics_frame; t += 1.0/60; p.hp = 100; p.velocity = Vector3.ZERO
				for q in E.sims.values(): print("      rimasto: d %.0f eta' %.0f met %s quit %s lost %.0f chase %.0f st %d visto %s sdf %.1f rb %s su %d, blocco %.1f" % [q.pos.distance_to(p.chest()), q.age, q.met, q.quit > 0, q.lost, q.chase, q.st, D._watched(q.pos + q.up*0.4, E._targets()), G.sdf(q.pos), q.get("rb", -1), q.nest.way.size(), q.stuck])
				res.append("%s %.0f s" % ["scappa" if flee else "resta", t]); if E.sims.is_empty() and flee: fled += 1
				if E.sims.is_empty() and not flee: stay += 1
		print("    spariti dopo: ", res); ok("rinunciano se resti", stay >= n - 1, "%d/%d" % [stay, n]); ok("perdono le tracce se scappi", fled >= n - 1, "%d/%d" % [fled, n])
	if part in ["", "mani"]:
		# arma pronta in parete, su scala e appesi alla corda
		await put(G.start_pos + Vector3.UP*0.3); p.set_physics_process(false); p.bag.put("pistol", 1); p.bag.put("shotgun", 1)
		for m in [Player.M.CLIMB, Player.M.LADDER]:
			p.mode = m; p._select(Bal.HAND_ITEMS.find("shotgun")); p._gun_t = 0.0; p.reloading = 0.0; p.mags.pistol = 5; p._gun(0.01, false); p._gun_t = 0.0; p._gun(0.01, true); ok("spara con una mano, modo %d" % m, p.gun() == "pistol" and p.mags.pistol == 4, p.gun())
		p.mode = Player.M.WALK; p.set_physics_process(true)
	if part in ["", "torcia"]:
		await put(G.start_pos + Vector3.UP*0.3); print("    percorso %.0f m, batteria %.0f s" % [G.length_of(G.path), p.torch_max]); p.torch_fuel = p.torch_max; await tap("light"); ok("si accende", p.torch_on and p._torch.visible)
		p.torch_fuel = 1.0; p.bag.put("battery", 1); await w(1.5); ok("cambia batteria da sola", p.torch_on and p.count("battery") == 0 and p.torch_fuel > p.torch_max - 2, p.torch_fuel); p.torch_fuel = 0.5; await w(1); ok("si spegne scarica", not p.torch_on); await tap("light"); ok("scarica non si riaccende", not p.torch_on)
		Net.drop_items(p.global_position + Vector3(0.5,0,0), {"battery": 1, "bullets": 5}); var b0 = p.count("bullets"); await w(0.5); ok("raccoglie passandoci sopra", p.count("battery") == 1 and p.count("bullets") == b0 + 5)
		var off = 0; for i in 2000: if Player.flicker(i*0.02, 0.0, 1.0) < 0.8: off += 1
		print("    tremola il %.1f%% del tempo per il difetto" % (off/20.0))
	# costo
	var tm = Time.get_ticks_usec(); var tg = E._targets(); var c = 0
	for i in 100: for s in E.sims.values().slice(0, 24): E._think(s, 0.05, tg); c += 1
	print("  costo: %.3f ms per passo con 24 ragni (20 passi al secondo)" % ((Time.get_ticks_usec()-tm)/100000.0))
	print("FALLITI ", fails); get_tree().quit()
