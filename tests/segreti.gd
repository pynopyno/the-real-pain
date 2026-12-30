extends "res://tests/meccaniche.gd"
## Porte sigillate, chiave, scasso, trappole, ferite, guardiano, villaggio ripulito (0.36). --foto=1 con finestra
func things(k): return Net.objs.keys().filter(func(i): return Net.objs[i].kind == k)
func near(at, off):
	p.frozen = true; p.global_position = at + off + Vector3.UP * 0.15; g.world.focus = at; var t = 0
	while (not g.world.area_loaded(at) or g.world.homes.is_empty()) and t < 1500: await get_tree().process_frame; t += 1
	await w(0.4); p.frozen = false; p.velocity = Vector3.ZERO; await w(0.4)
func _ready():
	await get_tree().process_frame; main._do_host(); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1002")), 0.35); g = main.game
	while g.loading() or g.player == null: await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; g.hud._intro = 0.0; var E = g.enemies; for s in [E, E.zombies, E.raiders, E.director]: s.set_physics_process(false)
	var G = g.gen; var Q = g.segreti; var shot = dev.a.has("foto"); print("    porte ", G.vaults.size(), " trappole ", G.traps.size(), " guardiani ", E.zombies.men.values().filter(func(z): return z.has("chief")).size(), " popolo ", E.zombies.folk)
	ok("ce ne sono", G.vaults.size() > 1 and G.traps.size() > 1); var V = G.vaults[0]; var out = Vector3(sin(V.yaw), 0, cos(V.yaw)); var C = G.caches.filter(func(c): return c.get("vault", -1) == 0)[0]
	await near(V.pos, out * 1.2); await aim(V.pos + Vector3.UP * 1.1); ok("si vede la porta", p.target.get("type") == "vault" and not p.target.key, p.target); if shot: p.torch_on = true; p.torch_fuel = 100; await w(0.3); await dev.shot("se_porta")
	p.bot = {"fwd": true}; for i in 60: p.hp = 100; await get_tree().physics_frame
	p.bot = {"x": 1}; ok("la porta tiene", (p.global_position - V.pos).dot(out) > 0.2, (p.global_position - V.pos).dot(out)); await aim(C.pos + Vector3.UP * 0.3); ok("il forziere non si apre da fuori", p.target.get("type") != "cache", p.target)
	p.bag = Bag.new(3); p.bag.add("key", 1); await near(V.pos, out * 1.2); await aim(V.pos + Vector3.UP * 1.1); await w(0.15); await tap("interact"); await w(1.6)
	ok("la chiave apre e si consuma", Net.opened.has(Bal.VAULT) and p.have("key") == 0, p.have("key")); for i in G.traps.size(): if G.traps[i].pos.distance_to(C.pos) < 2.5: Net.opened[Bal.TRAP + i] = 1
	await aim(C.pos + Vector3.UP * 0.3); p.bot = {"fwd": true}
	for i in 90: await get_tree().physics_frame; if p.global_position.distance_to(C.pos) < 1.5: break
	p.bot = {"x": 1}; await aim(C.pos + Vector3.UP * 0.3); await w(0.2); ok("si entra e si vede il forziere", p.target.get("name") == "Forziere", [p.target, p.global_position - C.pos]); if shot: await dev.shot("se_forziere")
	await tap("interact"); await w(0.4); ok("premio", p.have("exotic") > 0, C.items)
	# scasso
	var W = G.vaults[1]; var o2 = Vector3(sin(W.yaw), 0, cos(W.yaw)); await near(W.pos, o2 * 1.2); await aim(W.pos + Vector3.UP * 1.1); await w(0.15); p.bot = {"interact": true}; await w(6.0); ok("scassinare richiede tempo", not Net.opened.has(Bal.VAULT + 1) and p.hold.what == "vault", p.hold)
	for i in 60 * 11: p.hp = 100; await get_tree().physics_frame; if Net.opened.has(Bal.VAULT + 1): break
	p.bot = {"x": 1}; ok("scassinata", Net.opened.has(Bal.VAULT + 1))
	# trappola: calpestata, poi un'altra disinnescata
	var ts = []; for i in G.traps.size(): if not Net.opened.has(Bal.TRAP + i): ts.append(i)
	p._safe = 0.0; p.hp = 100; p.bleed = 0; p.armor = 0; await near(G.traps[ts[0]].pos, Vector3.ZERO); await w(0.5); if shot: await aim(G.traps[ts[0]].pos + Vector3(0.6, 0.3, 0.6)); await dev.shot("se_punte")
	ok("ferisce e fa sanguinare", p.hp < 90 and p.bleed > 5 and Net.opened.has(Bal.TRAP + ts[0]), [p.hp, p.bleed]); var h0 = p.hp; await w(2.0); ok("la vita cala", p.hp < h0 - 1.5, [h0, p.hp]); if shot: await dev.shot("se_ferita")
	p._hold_done("bandage"); ok("la benda chiude", p.bleed == 0.0)
	var T = G.traps[ts[1]]; var tb = Basis(Vector3.UP, T.yaw); await near(T.pos, tb * Vector3(0, 0, 0.95)); p.hp = 100; await aim(T.pos); await w(0.2); ok("si vede la lastra", p.target.get("type") == "trap", [p.target, p.global_position - T.pos]); if shot: await dev.shot("se_lastra")
	p.bot = {"interact": true}; await w(3.6); p.bot = {"x": 1}; ok("disinnescata senza danni", Net.opened.has(Bal.TRAP + ts[1]) and p.hp > 95 and p.bleed == 0.0, p.hp); await near(T.pos, Vector3.ZERO); await w(0.8); ok("ora non scatta", p.hp > 95, p.hp)
	# guardiano e villaggio ripulito
	var ch = E.zombies.men.values().filter(func(z): return z.has("chief")); var bi = ch[0].borgo if not ch.is_empty() else E.zombies.folk.keys()[0]; for id in things("drop"): Net._remove.rpc(id, "old")
	if not ch.is_empty(): E.zombies.hurt(ch[0].id, 9999, p.chest()); await w(0.3); ok("il guardiano lascia la chiave", things("drop").any(func(i): return Net.objs[i].data.items.has("key")))
	for z in E.zombies.men.values(): if z.get("borgo", -1) == bi: E.zombies.hurt(z.id, 9999, p.chest())
	await w(0.4); var F = G.borghi[bi].get("fuoco", Vector3.INF); ok("ripulito", Net.opened.has(Bal.CLEAR + bi) and g.hud._msgs.any(func(m): return "ripulito" in m[0])); ok("fuoco acceso", g.fires.has(Bal.CLEAR + bi) == (F != Vector3.INF), F)
	if F != Vector3.INF:
		await near(F, (G.borghi[bi].centro - F).normalized() * 1.3); await aim(F + Vector3.UP * 0.3); await w(0.2); ok("ci si riposa e si cucina", p.target.get("type") == "rest" and p.can_cook(), p.target); if shot: await dev.shot("se_rifugio")
	p.hero.d["pend"] = [{"m": "melee", "ep": false, "cards": []}]; await w(0.2); if shot: await dev.shot("se_perk")
	print("FALLITI ", fails); get_tree().quit()
