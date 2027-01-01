extends "res://tests/meccaniche.gd"
## Con finestra: i colpi nuovi a fotogrammi. im_<arma>_<n> in prima persona, if_<arma>_<n> da fuori. In user://
const T := [0.02, 0.07, 0.13, 0.20, 0.34]
func _ready():
	await get_tree().process_frame; main._do_host(); Net.cloud = 3; Net.start_expedition(1001, 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; g.hud._intro = 0.0; g.enemies.zombies.set_physics_process(false); g.enemies.raiders.set_physics_process(false); g.enemies.director.set_physics_process(false); g.enemies.set_physics_process(false); g.hud.visible = false; await w(0.6); p.frozen = true; p.torch_on = true
	var V = p._vm
	for nome in ["machete", "axe", "maul", "fist", "destro"]:
		var k: String = "fist" if nome == "destro" else nome
		if p.count(k) == 0: p.bag.st.append({"k": k, "n": 1, "x": 0, "y": 0, "r": false, "d": 50})
		p._select(Bal.HAND_ITEMS.find(k)); await w(0.8); V.set_process(false); V.strike(); if nome == "destro": V._combo = 0
		var last = 0.0
		for i in T.size():
			if i == 3: V.esito_impatto("carne")
			V._process((T[i] - last) * (float(Bal.MELEE[k].get("land", Bal.BLOW_LAND)) / Bal.BLOW_LAND)); last = T[i]; await dev.shot("im_%s_%d" % [nome, i])
		V._cut_t = -1.0; V.set_process(true); await w(0.3)
	V.visible = false
	var f = -p.cam.global_basis.z; f = Vector3(f.x, 0, f.z).normalized(); var q = g.gen.drop(p.global_position + f * 2.3 + Vector3.UP * 1.2)
	var l = OmniLight3D.new(); l.omni_range = 9; l.light_energy = 1.0; l.position = p.cam.global_position + Vector3.UP * 0.5; g.add_child(l); var r = 0
	for k in ["machete", "axe", "maul", "fist"]:
		var a = Avatar.new(); var s = [q, p.yaw + PI + 0.6, 0.0, 0, false, k, 100.0, 0, PackedVector3Array(), 0.0, Vector3.BACK]; a.ext = s; g.add_child(a); a.setup(900 + r, main.COLORS[r], "", r); a.apply(s); await w(0.8); a.set_process(false)
		var land = float(Bal.MELEE[k].get("land", Bal.BLOW_LAND)); a.swing(0, k, land); var last = 0.0
		for i in T.size():
			var t = T[i] * land / Bal.BLOW_LAND; if i == 3: a.esito_impatto("carne")
			a._process(t - last); last = t; await dev.shot("if_%s_%d" % [k, i])
		a.set_process(true); a.flinch(Vector3.BACK, 1.0, q + Vector3(.1, 1.2, 0)); await w(.1); await dev.shot("if_%s_botta" % k); a.queue_free(); r += 1
	get_tree().quit()
