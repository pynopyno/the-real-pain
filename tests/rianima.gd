extends "res://tests/meccaniche.gd"
## Da soli: con un bot si viene rialzati (una volta), senza bot finisce la spedizione.
func until(f, s):
	var t = 0.0
	while t < s and not f.call(): await get_tree().physics_frame; t += 1.0/60
	return f.call()
func total(b):
	var o = {}
	for s in b.st: o[s.k] = o.get(s.k, 0) + s.n
	return o
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.bots = 1; Net.start_expedition(int(dev.a.get("seed","1001")), 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; var E = g.enemies; var M = E.mates; E.zombies.men.clear(); E.director.set_physics_process(false); E.raiders.groups.clear(); E.raiders.men.clear(); E.sims.clear(); E.nests.clear(); E.zones.clear(); await w(2)
	# qualche passo, poi muore con la borsa in mano
	if dev.a.get("parte", "") == "cade":      # muore a mezz'aria sopra una discesa: il corpo finisce in fondo
		var l = g.gen.links.filter(func(x): return x.kind == "buco")[0]; var top = l.pts[0]; var low = g.gen.drop(l.pts[l.pts.size() / 2], 120.0)
		await put(g.gen.drop(top + Vector3.UP * 0.5) + Vector3.UP * 0.2); await w(2); p.set_physics_process(false)
		for q in l.pts: p.global_position = q; await w(0.15)
		p.set_physics_process(true); print("  caduta di ", top.y - p.global_position.y, " m")
	else: p.bot = {"fwd": true}; await w(3); p.bot = {"x": 1}
	p.bag.grow(1); p.bag.add("wood", 60); p.sack = Bag.new(10); p.sack.add("metal", 5); var b1 = total(p.bag); var at = p.global_position; var ended = [false]
	Net.expedition_ended.connect(func(_s): ended[0] = true)
	p.damage(9999, "prova"); await w(0.3)
	ok("morto, col corpo a terra", not p.alive and Net.body_of(1) != 0 and Net.my_status() == "dead"); ok("con un bot la spedizione continua", Net.running)
	var lying = g.find_children("*", "Node3D", true, false).filter(func(n): return n is Body and n.get_parent().get_parent() == g and n.an.current_animation == "" and not n.breathe)
	ok("i cadaveri sono stesi", lying.size() > 1 and lying.all(func(b): return (b._to.affine_inverse() * b._at("Head")).y < 0.5), lying.size())
	ok("il bot parte", M.list[0].save != 0)
	ok("il bot lo rialza", await until(func(): return p.alive, 45)); await w(0.5)
	ok("vita, posto e stato", p.hp == Bal.REVIVE_HP and (p.global_position.distance_to(at) < 3 or dev.a.get("parte", "") == "cade") and Net.my_status() == "cave", [p.hp, p.global_position.distance_to(at)])
	ok("zaino e borsa indosso", p.bag.kind == 1 and total(p.bag) == b1 and p.sack != null and p.sack.count("metal") == 5, [p.bag.kind, total(p.bag), b1, p.sack]); ok("niente resta a terra", Net.objs.is_empty(), Net.objs)
	ok("vista sua", p.cam.current and g.hud.final == ""); p.damage(10); ok("protetto appena in piedi", p.hp == Bal.REVIVE_HP)
	await w(5); ok("ancora in vista sua dopo", p.cam.current and g.hud.final == ""); var q = p.global_position; p.bot = {"fwd": true}; await w(1); p.bot = {"x": 1}; ok("cammina", p.global_position.distance_to(q) > 1 or p.is_on_floor(), p.global_position.distance_to(q)); ok("si e' alzato", not p.crouched)
	p.damage(5); ok("poi i danni tornano", p.hp < Bal.REVIVE_HP); ok("il bot torna a seguirlo", M.list[0].save == 0 and M.list[0].own == 1)
	p.damage(9999, "prova"); await w(0.5); ok("il bot aiuta una volta sola: finisce", ended[0] and not Net.running)
	print("FALLITI ", fails); get_tree().quit()
