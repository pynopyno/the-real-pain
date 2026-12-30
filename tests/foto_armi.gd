extends "res://tests/magia.gd"
## Le armi in mano agli altri esploratori e allo sciamano nemico: ma_av_<arma>.
func _ready():
	await get_tree().process_frame; main.hero = Hero.new({}); main._do_host(); await w(0.2); Net.cloud = 3; Net.start_expedition(1001, 0.3); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; p._safe = 1e6; g.hud.visible = false; g.enemies.set_physics_process(false); g.enemies.zombies.men.clear(); await w(1); p.torch_on = true
	var f = Vector3(-sin(p.yaw), 0, -cos(p.yaw)); var s = f.cross(Vector3.UP); var L = OmniLight3D.new(); L.light_energy = 1.5; L.omni_range = 12; add_child(L); L.position = p.chest() + Vector3.UP * 0.6
	var ks = ["bow", "crossbow", "axe", "maul", "spear", "club", "blade", "staff"]
	for r in 2:
		var all = []
		for i in 4:
			var q = g.gen.drop(p.global_position + f * 3.0 + s * (i * 1.15 - 1.7) + Vector3.UP); var A = Avatar.new(); A.ext = [q, atan2(f.x, f.z) + 0.6, 0.0, 0, false, ks[r * 4 + i], 100.0, 0, PackedVector3Array(), 0.0, Vector3.BACK]; A.mate = true
			A.position = q; g.add_child(A); A.setup(900 + i, Color(0.3, 0.4, 0.35), "", (r * 4 + i) % 4); A.apply(A.ext); all.append(A)
		await w(1.0); await aim(p.global_position + f * 3 + Vector3.UP * 1.0); await w(0.3); await pic("av_%d" % r); for A in all: A.queue_free()
	get_tree().quit()
