extends "res://tests/foto_varieta.gd"
## Con finestra: le sale guidate e le navate (0.60), con la torcia e con luce d'insieme. -- --seed= --size=
func _ready():
	await get_tree().process_frame; main._do_host(); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1031")), float(dev.a.get("size", "0.5"))); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; still(); g.hud._intro = 0; p.torch_on = true; await w(0.5); var G = g.gen; var L = []
	for h in G.halls: if h.has("schema"): var z = Vector3(sin(h.schema_angolo), 0, -cos(h.schema_angolo)); L.append([h.schema, h.pos + z * h.r * 0.55, h.pos + Vector3.UP * h.r * 0.25 - z * h.r * 0.3, h.r])
	for l in G.links: if l.get("settore", "") == "verticale": var t = l.pts[3]; L.append(["navata", t, (l.pts[0] + l.pts[-1]) * 0.5, 30.0])
	for l in G.links: if l.get("settore", "") == "risalita": L.append(["risalita", l.pts[0], l.pts[2], 12.0])
	var n = {}
	for x in L:
		if n.has(x[0]): continue
		n[x[0]] = 1; await put(G.drop(x[1], 20) + Vector3.UP * 0.2); await aim(x[2]); await w(0.8); await dev.shot("se_%s" % x[0])
		var o = OmniLight3D.new(); o.omni_range = 70; o.light_energy = 6; o.shadow_enabled = true; g.add_child(o); o.global_position = p.chest() + Vector3.UP * 1.5; await w(0.3); await dev.shot("se_%s_luce" % x[0]); o.queue_free()
	print(n.keys()); get_tree().quit()
