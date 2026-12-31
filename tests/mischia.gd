extends "res://tests/armi.gd"
## Mischia a tre livelli (0.46): numeri, ricette in fila, danno vero. --foto=1 con finestra: ma_mi_*, --solo=maul,spear per meta'.
func _ready():
	await get_tree().process_frame; var foto = dev.a.has("foto"); var c = main.camp; var M_ = Bal.MELEE; print("  arma      danno  al secondo  colpi  danno in tutto")
	for f in Bal.BLADES:
		var ks = [f, f + "2", f + "3"]
		for k in ks:
			ok("arma " + k, Bal.THINGS.has(k) and M_.has(k) and k in Bal.HAND_ITEMS and k in Bal.QUICK and k in Bag.HANGS and Camp.PRICE.has(k) and Bal.SCRAP.has(k) and ItemModel.known(k) and Bal.kin(k) == f and (k in Bal.TWO) == (f in ["axe", "maul", "spear"]))
			var r = Bal.RECIPES.filter(func(x): return x.out == k); ok("  si costruisce senza schema", r.size() == 1 and main.knows(k) and BagUi._sheet(k) == 4)
			var back = 0; for q in Bal.SCRAP[k]: back += Bal.SCRAP[k][q] * Camp.PRICE[q]
			var spent = 0; for q in r[0].need: spent += r[0].need[q] * Camp.PRICE[q]
			ok("  costa piu' di quanto rende", spent > back and spent > Camp.PRICE[k] * Camp.SELL, [spent, back, Camp.PRICE[k] * Camp.SELL])
			print("  %-8s  %5.0f  %5.0f  %5d  %6.0f" % [k, M_[k].dmg, M_[k].dmg / M_[k].cool, Bal.THINGS[k].uses, M_[k].dmg * Bal.THINGS[k].uses])
		for i in 2: ok("%s migliore" % ks[i + 1], M_[ks[i + 1]].dmg > M_[ks[i]].dmg and M_[ks[i + 1]].cool < M_[ks[i]].cool and Bal.THINGS[ks[i + 1]].uses > Bal.THINGS[ks[i]].uses and Bal.RECIPES.any(func(x): return x.out == ks[i + 1] and x.need.has(ks[i])))
		ok("la prima batte i pugni", M_[f].dmg / M_[f].cool > M_.fist.dmg / M_.fist.cool)
	main.hero = Hero.new({}); main._do_host(); await w(0.2); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1001")), 0.3); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; p._safe = 1e6; g.hud._intro = 0.0; E = g.enemies; p.torch_on = true
	var found = {}; for x in g.gen.caches: for k in x.items: if Bal.kin(k) in Bal.BLADES: found[k] = found.get(k, 0) + 1
	print("  nelle casse ", found)
	E.director.set_physics_process(false); E.nests.clear(); E.sims.clear(); E.zones.clear(); E.zombies.men.clear(); E.raiders.groups.clear(); E.raiders.men.clear(); E.critters.all.clear(); await w(1)
	var o = p.global_position; var d = Vector3(-sin(p.yaw), 0, -cos(p.yaw))
	for f in Bal.BLADES.filter(func(x): return x in str(dev.a.get("solo", x))):      # --solo=maul,spear: solo quelle, per le foto
		var was = 0.0
		for i in 3:
			var k = f + ["", "2", "3"][i]; var ri = Bal.RECIPES.find_custom(func(x): return x.out == k)
			var old = f + ["", "", "2"][i]
			p.bag = Bag.new(5); if i > 0: p.bag.add(old, 1, 1)
			for q in Bal.RECIPES[ri].need: if q != old or i == 0: p.bag.add(q, Bal.RECIPES[ri].need[q])
			var can = p.can_craft(ri); p.craft(ri); ok("costruita " + k, can and p.count(k) == 1 and p.bag.uses(k) == Bal.THINGS[k].uses and (i == 0 or p.count(old) == 0), [can, p.bag.data()])
			p.stamina = 100; var Z = await dummies([o + d * 1.9]); Z[0].stun = 1e6; p.global_position = Z[0].pos - d * 1.8 + Vector3.UP * 0.1; await hold_rune(k); await aim(Z[0].pos + Vector3.UP * 1.1); await w(0.4)
			if foto: E.zombies.men.clear(); await w(0.5); await pic("mi_" + k); Z = await dummies([o + d * 1.9]); Z[0].stun = 1e6; await aim(Z[0].pos + Vector3.UP * 1.1)
			p._blow_t = 0; await tap("use"); await w(0.12); if foto: await pic("mi_%s_b" % k)
			await w(0.7); var dm = 900.0 - Z[0].hp; ok("  colpisce piu' della precedente", dm > was, [was, dm]); ok("  si consuma", p.bag.uses(k) == Bal.THINGS[k].uses - 1, p.bag.uses(k)); was = dm
			ok("  mani giuste", p.two() == (k in Bal.TWO) and p.melee() == k and p._vm._shown == k)
	print("FALLITI ", fails); get_tree().quit()
