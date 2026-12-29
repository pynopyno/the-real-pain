extends "res://tests/foto.gd"
## Aspetto della roccia: gli stessi punti con e senza torcia (con finestra). Finiscono in user://
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.start_expedition(int(dev.a.get("seed", "1000"))); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; var G = g.gen; var L = G.links.filter(func(l): return l.safe and l.kind == "galleria" and l.pts.size() > 6); g.enemies.director.set_physics_process(false)
	var tt = 0; var nn = 0
	for k in g.world.chunks.keys().slice(0, 60): var t0 = Time.get_ticks_usec(); var r = CaveWorld.build(G, k); if not r.empty: tt += Time.get_ticks_usec()-t0; nn += 1
	print("  blocco medio %.1f ms su %d" % [tt/1000.0/maxi(1, nn), nn])
	var H = G.halls[2]; var hp = G.drop(H.pos) + Vector3.UP*0.1; var R = G.links.filter(func(l): return l.kind == "buco")[0].pts
	var sp = [["bivacco", G.start_pos + Vector3.UP*0.1, G.path[1]], ["galleria", G.drop(L[1].pts[2]) + Vector3.UP*0.1, G.drop(L[1].pts[4]) + Vector3.UP], ["hall", hp, hp + Vector3(12, 3, 5)], ["buco", G.drop(R[0]) + Vector3.UP*0.1, R[-1]]]
	for s in sp:
		for on in [false, true]:
			p.torch_on = on; await snap("roccia_%s_%d" % [s[0], int(on)], s[1], s[2], func(): p.torch_on = on)
	get_tree().quit()
