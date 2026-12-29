extends "res://tests/meccaniche.gd"
## Con finestra: campo, officina, ventaglio e i tre boss. Una foto a tipo con --parte.
func _ready():
	await get_tree().process_frame; var kind = int(dev.a.get("parte", "0")); Bosses.force = kind
	main.profile.credits = 420; main.profile.know = ["hook", "club"]; main.profile.trophies = [1, 0, 0]; main.profile.up = {"points": 3, "pockets": 1}; main._do_host()
	if kind == 0: await w(0.5); await dev.shot("bo_campo"); main._workshop(); await w(0.5); await dev.shot("bo_officina")
	Net.start_expedition(1001, 0.5); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; var B = g.enemies.bosses; g.enemies.nests.clear(); g.enemies.sims.clear(); g.enemies.zombies.men.clear(); g.enemies.raiders.groups.clear(); g.enemies.director.set_physics_process(false); var L = g.gen.halls[g.enemies.lair]; var at = L.pos
	for i in 80:
		var q = g.enemies.raiders.ground(g.gen.drop(L.pos + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * L.r * 0.7 * sqrt(i / 80.0), 60) + Vector3.UP * 0.3)
		if q != Vector3.INF and g.gen.water_at(q).x <= 0 and g.enemies.raiders.sees(B.eye(), q + Vector3.UP): at = q; break
	await put(at + Vector3.UP * 0.2); p.torch_on = true; g.hud._intro = 0.0; var t = 0.0
	while t < 25:
		await get_tree().process_frame; t += get_process_delta_time(); p.hp = 100; p.fear = 0
		if B.vis.is_empty() or B.balls().is_empty(): continue
		var d = B.balls()[-1][1].distance_to(p.chest())
		if t > 5 and d < 10: break
		if d < 6 and t > 2: break
	if kind == 2:
		B.b.t = 60.0; B.b.shot = 60.0
		for i in 200:
			var q = g.enemies.raiders.ground(g.gen.drop(B.b.pos + Vector3(cos(i * 2.4), 0.2, sin(i * 2.4)) * randf_range(7, 11) + Vector3.UP * 2, 20) + Vector3.UP * 0.3)
			if q != Vector3.INF and g.enemies.raiders.sees(B.b.pos + B.b.up * 4, q + Vector3.UP * 1.6): p.global_position = q + Vector3.UP * 0.2; break
		await w(1.0)
	await aim(B.balls()[-1][1] if not B.balls().is_empty() else L.pos); await dev.shot("bo_%d" % kind)
	B.set_physics_process(false); await aim(B.vis.n.position + Vector3.UP * 1.5); await dev.shot("bo_%db" % kind)
	if kind == 0:
		p.bag.add("rope", 1); p.bot = {"x": 1, "tap_piton": true, "piton": true}; await w(0.6); p.look(Vector2.from_angle(Player.wheel_angle(1, 5)) * 80); await w(0.2); await dev.shot("bo_ventaglio"); p.bot = {"x": 1}; await w(0.2)
		p.bot = {"x": 1, "tap_slime": true, "slime": true}; await w(0.6); p.look(Vector2.from_angle(Player.wheel_angle(0, 2)) * 80); await w(0.2); await dev.shot("bo_ventaglio_g"); p.bot = {"x": 1}; await w(0.8); await dev.shot("bo_melma"); g.hud.ui.toggle(); await w(0.3); await dev.shot("bo_ricette")
	get_tree().quit()
