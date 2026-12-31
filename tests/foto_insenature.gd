extends "res://tests/insenature.gd"
## Schermate delle insenature: imbocco, strettoia, stanzetta, compagno che striscia. Con finestra; finiscono in user://
func look(at):
	var d = (at - p.cam.global_position).normalized(); p.yaw = atan2(-d.x, -d.z); p.pitch = asin(clampf(d.y, -1, 1))
func shot(n): p.hurt_fx = 0; p.shake = 0; p.hp = 100; g.hud._intro = 0.0; await dev.shot(n)
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.start_expedition(int(dev.a.get("seed", "7")), float(dev.a.get("taglia", "0.2"))); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.torch_fuel = 999.0; p.torch_on = true
	for x in [g.enemies, g.enemies.zombies, g.enemies.raiders, g.enemies.director]: x.set_physics_process(false)
	var pick = range(g.gen.coves.size()).filter(func(i): return not g.gen.coves[i].crack and not g.gen.coves[i].rooms.is_empty() and g.gen.coves[i].into.max() < 0).slice(0, int(dev.a.get("quante", "3")))
	for i in pick:
		var c = g.gen.coves[i]; var q = c.pts; var n = q.size() - 1; var d = CaveGen._flat(q[1] - q[0]).normalized()
		p._lie = false; await put(g.gen.drop(q[0] - d * 2.6 + Vector3.UP * 0.8, 4.0) + Vector3.UP * 0.2); await w(0.6)
		look(q[0] + d * 0.5 + Vector3.UP * 0.5); await w(0.5); await shot("i%d_imbocco" % i)
		p.torch_on = false; await w(0.4); await shot("i%d_imbocco_buio" % i); p.torch_on = true
		await lay(q, 3); p.pitch = 0.0; await w(0.4); await shot("i%d_dentro" % i)
		await lay(q, int(n * 0.35)); p.pitch = 0.0; await w(0.4); await shot("i%d_meta" % i)
		await lay(q, int(c.rooms[0][0]) - 3); p.pitch = 0.1; await w(0.4); await shot("i%d_stanza_da_sotto" % i)
		await lay(q, int(c.rooms[0][0])); p._lie = false; p.prone = false; await w(1.0); await shot("i%d_stanza_in_piedi" % i)
	for i in range(g.gen.coves.size()).filter(func(i): return g.gen.coves[i].crack).slice(0, 2):
		var q = g.gen.coves[i].pts; var d = CaveGen._flat(q[1] - q[0]).normalized(); p._lie = false; await put(g.gen.drop(q[0] - d * 2.6 + Vector3.UP * 0.8, 4.0) + Vector3.UP * 0.2); await w(0.6); look(q[0] + d * 0.5 + Vector3.UP * 0.5); await w(0.5); await shot("i%d_crepa" % i)
	# un compagno sdraiato, sul pavimento del bivacco
	var cq = g.gen.coves[pick[0]].pts; var f = CaveGen._flat(cq[0] - cq[1]).normalized(); p._lie = false; await put(g.gen.drop(cq[0] + f * 4.2 + Vector3.UP * 0.8) + Vector3.UP * 0.1); await w(0.6); f = -f
	for k in 2:
		var a = Avatar.new(); var at = g.gen.drop(p.chest() + f * (2.4 + k * 0.2) + f.cross(Vector3.UP) * (k * 2 - 1) * 0.9)
		a.ext = [at, atan2(-f.x, -f.z) + (PI / 2 if k else 0.0), 0.0, 40, true, "" if k else "pistol", 100.0, 0, PackedVector3Array(), 0.0, Vector3.ZERO, false, 0]; a.mate = true; g.add_child(a); a.setup(50 + k, Color(0.5, 0.3, 0.2), "Prova"); a.apply(a.ext)
		a.position = at
	look(p.chest() + f * 2.6 - Vector3.UP * 0.9); await w(1.5); await shot("i_compagni")
	for x in g.get_children(): if x is Avatar: x._man.pose(0.4, "crawl", Vector3(0, 0, -1), false, 0.0, 0.0, "")
	await shot("i_compagni2")
	get_tree().quit()
