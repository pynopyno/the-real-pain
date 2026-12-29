extends "res://tests/foto_varieta.gd"
## Con finestra: le statue piu' grandi, viste con la torcia e con luce d'insieme (--luce=1), e roccia e pavimento attorno.
func _ready():
	await get_tree().process_frame; main._do_host(); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1001")), float(dev.a.get("size", "0.3"))); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; still(); g.hud._intro = 0; p.torch_on = true; await w(0.5); var G = g.gen
	var st = G.statues.duplicate(); st.sort_custom(func(a, b): return a.h > b.h); var n = 0
	for x in [st[0], st[1], st[st.size() / 2], st[-1]]:
		var ok = false
		for d in [x.h * 0.75 + 2.5, x.h * 0.5 + 2.5, x.h * 0.4 + 2.0]:
			for k in 12:
				var a = k * TAU / 12; var f = x.inv.inverse() * Vector3(sin(a * 0.5 * (1 if k % 2 else -1)), 0, cos(a * 0.5)); f.y = 0; var q = G.drop(x.pos + f.normalized() * (d + x.r * 0.5) + Vector3.UP * 2, 6)
				if absf(q.y - x.pos.y) < 2.5 and G.sdf(q + Vector3.UP * 1.3) < -0.6 and G.march(q + Vector3.UP * 1.6, (x.pos + Vector3.UP * x.h * 0.5 - q - Vector3.UP * 1.6).normalized(), d - x.h * 0.1) < d: await put(q + Vector3.UP * 0.2); ok = true; break
			if ok: break
		await aim(x.pos + Vector3.UP * x.h * 0.5); await w(1.0); await dev.shot("s_%d" % n)
		if dev.a.has("luce"):
			var l = OmniLight3D.new(); l.omni_range = 60; l.light_energy = 5; l.shadow_enabled = true; g.add_child(l); l.global_position = p.chest() + Vector3(1.5, 2, 1.5); await w(0.2); await dev.shot("s_%d_luce" % n); l.queue_free()
		print("  ", x.kind, " ", x.look, " ", x.h); n += 1
	get_tree().quit()
