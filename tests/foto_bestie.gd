extends "res://tests/meccaniche.gd"
## Con finestra: asino al bivacco, le quattro bestiole, vita avvelenata, ricette.
func _ready():
	await get_tree().process_frame; main._do_host(); Net.start_expedition(int(dev.a.get("seed","1001")), 0.5); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; var E = g.enemies; var C = E.critters; var G = g.gen
	for x in [E.director, E.raiders, E.zombies, E.bosses, C]: x.set_physics_process(false)
	C.all.clear(); await w(1); g.hud._intro = 0.0; g.hud._black = 0.0; p.torch_on = true; var m = g.get_node("Asino")
	await put(m.position + (G.start_pos - m.position).normalized() * 3.6 + Vector3.UP * 0.3); await aim(m.position + Vector3.UP); await w(0.5); await dev.shot("be_asino")
	var at = p.global_position; var f = (m.position - at).normalized().rotated(Vector3.UP, 1.9)
	for k in 4:
		var q = Critters.floor_at(G, G.drop(at + f.rotated(Vector3.UP, (k - 1.5) * 0.45) * 1.9 + Vector3.UP, 5)); if q == Vector3.INF: continue
		var z = C.spawn(q, k, 0.0); C._face(z, at - q); z.yaw = atan2(q.x - at.x, q.z - at.z) + 0.7; z.st = Critters.WARN if k < 2 else 0
	await w(1.5); await aim(at + f * 1.9 - Vector3.UP * 0.1); p.venom = 18; p.hp = 70; await w(0.4); await dev.shot("be_bestie")
	p.bag.add("meat", 3); g.hud.ui.toggle(); await w(0.3); await dev.shot("be_ricette"); get_tree().quit()
