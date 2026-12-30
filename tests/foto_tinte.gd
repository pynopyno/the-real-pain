extends "res://tests/meccaniche.gd"
## Con finestra: la tavolozza su biomi, funghi, melma e ragni -> tinta_*. --foto=1
func snap(n): await w(0.5); await dev.shot("tinta_" + n)
func _ready():
	await get_tree().process_frame; main._do_host(); Net.start_expedition(int(dev.a.get("seed", "1004")), 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; g.hud._intro = 0.0; var E = g.enemies
	for s in [E, E.director, E.raiders, E.zombies]: s.set_physics_process(false)
	await w(1.0); await snap("bivacco"); var seen = {}; var kinds = {}
	for H in g.gen.halls + g.gen.rooms:
		var b = g.gen.biome_at(H.pos.y)
		if seen.has(b) and kinds.size() >= 3: continue
		await put(g.gen.drop(H.pos, 60) + Vector3.UP * 0.2)
		if not seen.has(b): seen[b] = true; p.pitch = 0.1; p.torch_on = true; await snap("bioma%d" % b)
		for l in g.world.find_children("*", "OmniLight3D", true, false):
			if not is_instance_valid(l): continue
			var c = l.light_color; var k = "rosso" if c.r > c.g * 2 else ("melma" if c.r > 0.25 and c.g > 0.9 else ("fungo" if c.r < 0.2 else ""))
			if k == "" or kinds.has(k) or l.global_position.distance_to(p.chest()) > 25: continue
			for i in 8:
				var q = g.gen.drop(l.global_position + Vector3(cos(i * 0.8), 0.3, sin(i * 0.8)) * 2.6, 6)
				if g.gen.sdf(q + Vector3.UP) < -0.6: kinds[k] = 1; await put(q + Vector3.UP * 0.1); await aim(l.global_position - Vector3.UP * 0.3); p.torch_on = k != "fungo"; await snap(k); break
	print("visti ", seen.keys(), kinds.keys()); get_tree().quit()
