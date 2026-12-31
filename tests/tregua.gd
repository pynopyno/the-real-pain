extends "res://tests/insenature.gd"
## Dopo un'ondata la tregua comincia solo quando l'ultimo mandato dal regista e' morto o lontano, e comunque entro Bal.MEET_HOLD.
func _ready():
	await get_tree().process_frame; main._do_host(); Net.cloud = 3; Net.start_expedition(1000, 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p._safe = 1e6; p.bot = {"x": 1}; var E = g.enemies; var D = E.director; E.nests.clear(); E.sims.clear(); E.raiders.groups.clear(); E.zombies.men.clear(); E.set_physics_process(false); E.zombies.set_physics_process(false)
	var at = Vector3.INF; for q in g.gen.path: if q.distance_to(g.gen.start_pos) > 70.0 and not g.gen.sheltered(q): at = g.gen.drop(q) + Vector3.UP * 0.4; break
	p.global_position = at; await w(1.0)
	var n = {"pos": at + Vector3.UP, "n": Vector3.UP, "sp": [], "max": 1, "grow": 0.0, "mad": 0.0, "f": 0.5, "hall": -1, "alert": 0.0, "wild": true, "age": 0.0, "way": PackedVector3Array([at]), "i": 0, "who": 1}; E._spawn(n); D.set_process(false)
	var c = {"kind": "calm", "left": 50.0, "next": 99.0, "queue": 0, "tries": 0, "rest": true, "hold": Bal.MEET_HOLD}; D._t.clear(); D._t[Net.me()] = c
	for i in 60: D._physics_process(0.1)
	ok("si combatte: la tregua aspetta", c.left == 50.0, [c.left, D._hunters(p.global_position)])
	E.sims.clear(); n.sp.clear(); for i in 60: D._physics_process(0.1)
	ok("ripulito: il conto parte", c.left < 49.0, c.left); ok("nessuno in arrivo", c.queue == 0 and c.kind == "calm")
	print("FALLITI: ", fails); get_tree().quit()
