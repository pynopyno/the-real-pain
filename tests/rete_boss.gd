extends "res://tests/meccaniche.gd"
## Due processi (--ruolo=host / ospite): l'ospite va dal boss da solo, lo vede, viene colpito, lo uccide; trofeo e schema a tutti e due.
func _ready():
	var H = dev.a.get("ruolo", "host") == "host"; var n = "H" if H else "C"; await get_tree().process_frame; Bosses.force = int(dev.a.get("parte", "0"))
	if H: main._do_host(); while Net.players.size() < 2: await get_tree().process_frame
	else: main._do_join("127.0.0.1")
	if H: Net.cloud = 3; Net.start_expedition(1001, 0.5)
	while main.game == null or main.game.loading(): await get_tree().process_frame
	g = main.game; p = g.player; p.bot = {"x": 1}; var B = g.enemies.bosses; main.profile.know = []; main.profile.trophies = [0, 0, 0]
	if H: g.enemies.director.set_physics_process(false); g.enemies.nests.clear(); g.enemies.sims.clear(); g.enemies.raiders.groups.clear(); g.enemies.zombies.men.clear()
	else:
		var L = g.gen.halls[g.enemies.lair]; var at = null
		for i in 80:
			var q = g.enemies.raiders.ground(g.gen.drop(L.pos + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * L.r * 0.7 * sqrt(i / 80.0), 60) + Vector3.UP * 0.3)
			if q != Vector3.INF and g.gen.water_at(q).x <= 0 and g.enemies.raiders.sees(L.pos, q + Vector3.UP): at = q; break
		await put(at + Vector3.UP * 0.2); var hurt = false; var t = 0.0; var saw = false; var hits = 0
		while main.profile.trophies.max() == 0 and t < 45:
			await get_tree().physics_frame; t += 1.0 / 60; hurt = hurt or p.hp < 100; p.hp = 100; saw = saw or not B.shown().is_empty()
			if (hurt or t > 32) and t > 12 and int(t * 60) % 15 == 0 and not B.balls().is_empty(): Net.strike("boss", B.balls()[0][0], 60.0, p.chest()); hits += 1
		ok("C vede il boss e la barra", saw); ok("C viene colpito", hurt); print("  colpi ", hits, " tempo ", int(t))
	var t2 = 0.0
	while main.profile.trophies.max() == 0 and t2 < 60: await get_tree().process_frame; t2 += get_process_delta_time()
	ok(n + " trofeo e schema", main.profile.trophies.max() == 1 and main.profile.know.size() == 1, [main.profile.trophies, main.profile.know]); await w(3); ok(n + " bottino per tutti", Net.objs.values().filter(func(o): return o.kind == "drop").size() >= 1); print(n, " FALLITI ", fails); get_tree().quit()
