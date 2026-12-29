extends "res://tests/meccaniche.gd"
## Schermate (con finestra): scia di un balzo, raggio sputato, esploratori nemici vestiti da Reietti.
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.start_expedition(1001, 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; var G = g.gen; var E = g.enemies; g.hud._intro = 0; E.set_physics_process(false); E.director.set_physics_process(false); E.raiders.set_physics_process(false); await w(0.5)
	var H = G.halls[1]; var f = G.drop(H.pos); await put(f + Vector3.UP * 0.2); p.torch_on = true; var d = Vector3(1, 0, 0)
	await aim(p.cam.global_position + d * 8); var c = p.cam.global_position; var x = d.cross(Vector3.UP)
	for i in 3: E.shots.trail(i, c + d * 11 - x * 5 + Vector3.UP * (i * 1.6 - 1.0), c + d * 9 + x * 5 + Vector3.UP * (i * 1.6))
	await w(0.65); await dev.shot("r_scia")
	await w(2); for i in 3: E.shots.spit(i, c + d * 11 - x * 5 + Vector3.UP * (i * 1.2 - 1.0), c + d * 9 + x * 6 + Vector3.UP * (i * 1.2 - 1.0))
	await w(0.35); await dev.shot("r_raggio"); await w(3)
	for i in 5:
		var v = Avatar.new(); var at = G.drop(c + d * 4.2 + x * (i - 2) * 1.3)
		var s = [at, atan2(d.x, d.z), 0.0, 0, true, ["pistol", "shotgun"][i % 2], 0.0, 0, PackedVector3Array(), 100.0, d]; v.ext = s; v.position = at; g.add_child(v); v.setup(5000 + i, Raiders.COAT, "", i); v.ext = s; v.apply(s)
	await w(0.6); await dev.shot("r_nemici"); get_tree().quit()
