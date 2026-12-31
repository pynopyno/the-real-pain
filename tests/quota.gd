extends "res://tests/insenature.gd"
## Quanti nemici sono esploratori: gia' in giro all'inizio, e fra gli arrivi a ondate di un'ora simulata. E quanto costano.
func _ready():
	await get_tree().process_frame; main._do_host(); Net.cloud = 3
	for m in [0.35, 0.525, 0.7]:
		var a = 0; var b = 0; var c = 0; var gr = 0
		for s in [1000, 1001, 1002]:
			Net.mob = m; Net.start_expedition(s, 0.2); g = main.game
			while g.loading(): await get_tree().process_frame
			var E = g.enemies; a += E.raiders.men.size(); b += E.sims.size(); c += E.zombies.men.size(); gr += E.raiders.groups.size()
		var q = a / float(a + b + c); print("    difficolta' %.3f: esploratori %d in %d gruppi, ragni e bestie %d, zombie %d: %.0f%%" % [m, a, gr, b, c, q * 100]); ok("quasi tre su dieci", q > 0.24 and q < 0.34, q)
	# arrivi: si contano le teste mandate davvero, col giocatore fermo in mezzo alla via
	var E = g.enemies; var D = E.director; var R = E.raiders; p = g.player; p._safe = 1e6; p.bot = {"x": 1}; Net.cloud = 3
	for x in [E, R, E.zombies, D]: x.set_physics_process(false)
	var way = g.gen.path; var at = way[way.size() / 2]; for q in way: if q.distance_to(g.gen.start_pos) > 90.0 and g.gen.on_trail(q): at = q; break
	p.global_position = g.gen.drop(at) + Vector3.UP * 0.4; await w(1.0); var me = 0; var beasts = 0; var k = Vector3i((p.chest() / Bal.ZONE).floor())
	for x in E.nests: x.sp.clear()
	E.sims.clear(); E.zombies.men.clear(); R.groups.clear(); R.men.clear(); var r0 = R._next_id
	for i in 36000:
		if i % 400 == 0: await get_tree().process_frame
		D._stock.clear(); D._physics_process(0.1); me += R.men.size(); beasts += E.sims.size() + E.zombies.men.size()
		if not E.nests.is_empty(): E.nests.clear()
		E.sims.clear(); E.zombies.men.clear(); R.groups.clear(); R.men.clear()
	var h = me / float(maxi(1, me + beasts)); print("    arrivi in un'ora: esploratori %d, mostri %d: %.0f%%" % [me, beasts, h * 100]); ok("anche fra gli arrivi", h > 0.22 and h < 0.40, h)
	print("FALLITI: ", fails); get_tree().quit()
