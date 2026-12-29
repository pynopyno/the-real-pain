extends "res://tests/meccaniche.gd"
## Mani in prima persona (con finestra): --corpo=N con ogni oggetto, senza: tutti i corpi con pistola e pompa. In user://
func _ready():
	await get_tree().process_frame; main._do_host(); Net.start_expedition(1001); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; g.hud._intro = 0.0; g.enemies.zombies.set_physics_process(false); g.enemies.set_physics_process(false); g.hud.visible = false; await w(0.6); p.frozen = true; p.torch_on = true
	p.bag.grow(3)
	for k in Bal.HAND_ITEMS: if p.count(k) == 0: p.bag.st.append({"k": k, "n": 1, "x": 0, "y": 0, "r": false, "d": 5})
	var who = [int(dev.a.corpo)] if dev.a.has("corpo") else range(Body.NAMES.size())
	for b in who:
		Net.my_body = b; var old = p._vm; p._vm = ViewModel.new(); p._vm.player = p; old.get_parent().add_child(p._vm); old.queue_free()
		for i in ([] if dev.a.has("parete") else range(7) if who.size() == 1 else [0, 1]): p._select(i); await w(0.7); await dev.shot("mani_%d_%d" % [b, i])
	if who.size() == 1: await parete(who[0])
	get_tree().quit()
func parete(b):
	# una parete ripida vicino a una hall
	for H in g.gen.halls:
		for k in 16:
			var d = Vector3.RIGHT.rotated(Vector3.UP, k*TAU/16); var t = g.gen.march(H.pos + Vector3.UP*3, d, 40.0)
			if t < 3.0: continue
			var at = H.pos + Vector3.UP*3 + d*(t - 0.6); var n = g.gen.normal(at, 0.8)
			if absf(n.y) > 0.25: continue
			await put(at - Vector3.UP*1.1); await aim(at + d*2)
			if p.ray(p.chest(), p.chest() + d*1.3).is_empty(): continue
			p.torch_on = true; await tap("grab")
			if p.mode != 1: continue
			p.bot = {"fwd": true}; await w(0.9); p.bot = {"x": 1}; print("  modo ", p.mode, " mani ", p._vm._hands.map(func(h): return [h.visible, p.cam.to_local(h.global_position), h.get_child(0).get_aabb()])); await dev.shot("mani_%d_7" % b); p._select(6); p.bot = {"fwd": true}; await w(1.2); p.bot = {"x": 1}; await dev.shot("mani_%d_8" % b); p.bot = {"x": 1}; return
