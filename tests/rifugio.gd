extends "res://tests/insenature.gd"
## Rifugio in fondo a un vicolo cieco: chi ci sta dentro non viene ne' mirato ne' raggiunto; appena esce tornano. Ci si entra e si esce a piedi.
func _ready():
	await get_tree().process_frame; main._do_host(); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1001")), 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p._safe = 1e6; var G = g.gen; var E = g.enemies; E.director.set_physics_process(false); E.raiders.groups.clear(); E.zombies.men.clear()
	ok("c'e' un rifugio", G.shelters.size() > 0); if G.shelters.is_empty(): print("FALLITI: ", fails); get_tree().quit(); return
	var c = G.shelters[0]; var e = G.ends.filter(func(x): return x.kind == "riparo")[0]
	var out = e.pts[0]; for i in range(e.pts.size() - 1, -1, -1): if e.pts[i].distance_to(c) > 16.0: out = e.pts[i]; break
	out = G.drop(out) ; p.global_position = G.drop(c) + Vector3.UP * 0.3; p.bot = {"x": 1}; await w(1.5)
	ok("dentro e' riparato", G.sheltered(p.global_position), p.global_position.distance_to(c)); ok("nessuno lo mira", E._targets().is_empty())
	E.nests.clear(); E.sims.clear(); var n = {"pos": out + Vector3.UP * 0.5, "n": Vector3.UP, "sp": [], "max": 5, "grow": 0.0, "mad": 0.0, "f": 0.5, "hall": -1, "alert": 12.0}; E.nests.append(n); for i in 5: E._spawn(n)
	var hp = p.hp; var closest = 1e9
	for i in 600:
		await get_tree().physics_frame
		for s in n.sp: closest = minf(closest, s.pos.distance_to(c))
	ok("i mostri restano fuori", closest >= 11.9, closest); ok("nessun danno", p.hp >= hp - 0.5, [hp, p.hp])
	var was = n.sp.map(func(s): return s.pos); p.global_position = out + Vector3.UP * 0.5; await w(3.0)
	ok("fuori lo cercano", E._targets().size() == 1 and n.sp.any(func(s): return s.st != 0 or s.pos.distance_to(p.global_position) < 6.0), n.sp.map(func(s): return [s.st, snappedf(s.pos.distance_to(p.global_position), 0.1)]))
	print("FALLITI: ", fails); get_tree().quit()
