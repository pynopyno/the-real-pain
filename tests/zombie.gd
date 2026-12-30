extends "res://tests/meccaniche.gd"
## Zombie: dove stanno, come notano, colpiscono, muoiono; armi da trovare.
func _ready():
	await get_tree().process_frame; main._do_host(); Net.start_expedition(int(dev.a.get("seed","1001")), 0.5); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; var G = g.gen; var E = g.enemies; var Z = E.zombies; E.director.set_physics_process(false); E.raiders.groups.clear(); E.raiders.men.clear(); await w(1)
	print("  zombie ", Z.men.size(), " ragni ", E.sims.size(), " casse ", G.caches.size()); ok("ce ne sono", Z.men.size() > 5)
	ok("coi piedi a terra e lontani dalla partenza", Z.men.values().all(func(z): return absf(G.sdf(z.pos)) < 0.25 and z.pos.distance_to(G.start_pos) >= Bal.ZED_SAFE), Z.men.values().filter(func(z): return absf(G.sdf(z.pos)) >= 0.25 or z.pos.distance_to(G.start_pos) < Bal.ZED_SAFE).map(func(z): return [G.sdf(z.pos), z.pos.distance_to(G.start_pos), z.has("lair"), z.has("chief")]))
	var top = G.caches.duplicate(); top.sort_custom(func(a, b): return a.pos.y > b.pos.y); var n = {}
	for c in G.caches: for k in Bal.FIND: n[k] = n.get(k, 0) + int(c.items.has(k))
	ok("pistola nelle prime due casse", top.slice(0, 2).all(func(c): return c.items.keys().any(func(k): return Bal.kin(k) == "pistol")), n); print("  prime casse a ", top[0].pos.y, " e ", top[1].pos.y)
	ok("si parte a mani nude", p.item() == "fist" and p.count("pistol") == 0 and p.gun() == ""); p.bag.add("machete", 1); p._select(Bal.HAND_ITEMS.find("machete")); p.fill_quick()
	E.nests.clear(); E.sims.clear(); E.zones.clear(); Z.men.clear()
	# un posto piano e largo
	var at = null
	for H in G.halls.slice(1, 6) + G.rooms:
		for i in 12:
			var q = E.raiders.ground(G.drop(H.pos + Vector3(cos(i), 0, sin(i)) * H.r * 0.3, 60) + Vector3.UP * 0.3)
			if q == Vector3.INF or G.water_at(q).x > 0: continue
			if range(9).all(func(k): var x = E.raiders.ground(q + Vector3(1, 0, 0) * k + Vector3.UP * 0.4); return x != Vector3.INF and absf(x.y - q.y) < 1.5): at = q; break
		if at: break
	ok("posto di prova", at != null); await put(at + Vector3.UP * 0.2); p.torch_on = false
	var far = E.raiders.ground(at + Vector3(7.5, 0.4, 0))
	var z = Z._rise(far, 0.0); z.hp = 70.0; z.run = 3.0; var t = 0.0; var lunged = false; var hands = 0.0
	while p.hp >= 100 and t < 12:
		await get_tree().physics_frame; t += 1.0/60; lunged = lunged or z.wind > 0
		if Z.vis.has(z.id) and z.mood == 1: var b = Z.vis[z.id]._man; hands = maxf(hands, b.chest.z - (b._to.affine_inverse() * b._at("Wrist_L")).z)
	ok("ti nota, arriva e colpisce", p.hp < 100 and lunged, "%.1f s, vita %.0f" % [t, p.hp]); ok("braccia tese in avanti", hands > 0.3, hands); ok("niente armi e niente torcia", Z.vis[z.id]._guns.is_empty() and not Z.vis[z.id]._light.visible)
	# col machete: due colpi
	p.hp = 100; var blows = 0
	while Z.men.has(z.id) and blows < 6:
		await aim(z.pos + Vector3.UP * 1.2); await tap("melee"); blows += 1; await w(0.6); p.hp = 100; p.stamina = 100
	ok("zombie medio: tre colpi di machete", blows == 3, blows); await w(0.5); ok("sparisce e lascia il corpo", not Z.vis.has(z.id)); ok("il machete si consuma", p.bag.uses("machete") == 87, p.bag.uses("machete"))
	var weak = Z._rise(E.raiders.ground(at + Vector3(1.6, 0.4, 0)), 0.0); weak.hp = 35.0; weak.stun = 5.0; await w(0.4); await aim(weak.pos + Vector3.UP * 1.2); await tap("melee"); await w(0.7); await aim(weak.pos + Vector3.UP * 1.2); await tap("melee"); await w(0.3); ok("zombie debole: due colpi", not Z.men.has(weak.id))
	# chi si sposta durante il gesto non viene preso
	var d = Z._rise(E.raiders.ground(at + Vector3(1.2, 0.4, 0)), 0.0); d.run = 0.0; p.hp = 100; p.bleed = 12.0; t = 0.0
	while d.wind <= 0 and t < 5: await get_tree().physics_frame; t += 1.0/60
	print("    prima dello schivare: vita ", p.hp, " sangue ", p.bleed); p.hp = 100
	var bled = p.bleed; p.global_position = E.raiders.ground(at + Vector3(4.5, 0.4, 0)) + Vector3.UP * 0.1; await w(0.45); ok("schivato", p.hp + bled - p.bleed >= 99.9, [p.hp, bled, p.bleed]); Z.men.clear(); await w(1.2)
	# sparo: lo sentono; orda del regista
	var s = Z._rise(far, 0.0); s.eye = 99.0; s.mood = 0; E.noise(p.chest(), true); ok("lo sparo li richiama", s.mood == 1); Z.men.clear()
	var nest = {"pos": p.chest(), "n": Vector3.UP, "sp": [], "max": 0, "grow": 0.0, "mad": 0.0, "f": 0.0, "hall": -1, "alert": 0.0, "wild": 1, "age": 0.0, "way": PackedVector3Array([far, p.chest()])}
	ok("orda", Z.horde(far + Vector3.UP, 4, nest) >= 2, Z.men.size()); var b0 = Z.men.values().map(func(x): return x.pos.distance_to(p.global_position)).min(); await w(3); var ds = Z.men.values().map(func(x): return x.pos.distance_to(p.global_position)); ok("si avvicina", ds.min() < 2.5, [b0, ds.min()])
	var pk = Z.packet(p.global_position); ok("pacchetto", pk.size() == Z.men.size() * 8); p.hp = 100
	Z.men.clear(); await w(1.5); ok("i corpi si tolgono", Z.vis.is_empty())
	# un compagno bot senza armi si difende col tubo
	print("FALLITI ", fails); get_tree().quit()
