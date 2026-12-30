extends "res://tests/meccaniche.gd"
## I fendenti fotogramma per fotogramma (con finestra): in prima persona sw_<fendente>_<n>, da fuori swf_<fendente>_<n>. In user://
const T := [0.0, 0.07, 0.11, 0.14, 0.17, 0.21, 0.29, 0.42]
func _ready():
	await get_tree().process_frame; main._do_host(); Net.start_expedition(1001); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; g.hud._intro = 0.0; g.enemies.zombies.set_physics_process(false); g.enemies.set_physics_process(false); g.hud.visible = false; await w(0.6); p.frozen = true; p.torch_on = true
	p._select(Bal.HAND_ITEMS.find("machete")); await w(0.8); await dev.shot("sw_fermo")
	var V = p._vm; V.set_process(false)
	for c in 3:
		for i in T.size():
			V._combo = c; V._from = V.REST; V._cut_t = maxf(T[i], 0.001); V._process(0.0); await dev.shot("sw_%d_%d" % [c, i])
	V._cut_t = -1.0; V.visible = false
	var a = Avatar.new(); var f = -p.cam.global_basis.z; f = Vector3(f.x, 0, f.z).normalized(); var q = g.gen.drop(p.global_position + f * 2.1 + Vector3.UP * 1.2)
	var s = [q, p.yaw + PI + 0.5, 0.0, 0, false, "machete", 100.0, 0, PackedVector3Array(), 0.0, Vector3.BACK]
	g.add_child(a); a.setup(900, main.COLORS[1], "", 6); a.ext = s; a.apply(s); var l = OmniLight3D.new(); l.omni_range = 9; l.light_energy = 1.0; l.position = p.cam.global_position + Vector3.UP * 0.5; g.add_child(l); await w(0.8)
	a.set_process(false)
	for c in 3:
		for i in T.size():
			a._man.swing = maxf(T[i], 0.001); a._man.cut = c; a._process(0.0); await dev.shot("swf_%d_%d" % [c, i])
	get_tree().quit()
