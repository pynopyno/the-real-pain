extends "res://tests/meccaniche.gd"
## Tutte le pose della mano sinistra da vicino, per ogni razza (con finestra): si_<oggetto>_<corpo>. --corpo=N per una sola.
func _ready():
	await get_tree().process_frame; main._do_host(); Net.cloud = 3; Net.start_expedition(1001, 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; p._safe = 1e6; g.hud._intro = 0.0; g.hud.visible = false; p.torch_on = true
	for n in [g.enemies, g.enemies.zombies, g.enemies.raiders, g.enemies.director, g.enemies.critters, g.enemies.bosses]: n.set_physics_process(false)
	for b in ([int(dev.a.corpo)] if dev.a.has("corpo") else range(Body.NAMES.size())):
		Net.my_body = b; var old = p._vm; p._vm = ViewModel.new(); p._vm.player = p; old.get_parent().add_child(p._vm); old.queue_free()
		p._vm._lamp.light_energy = 3.0; p._vm._lamp.omni_range = 5.0; p._vm._lamp.position = Vector3(0, 0.5, 0.3)
		for k in ["fist", "slimebag", "shotgun", "bow", "spear", "maul", "axe"]:
			if p.count(k) == 0: p.bag.st.append({"k": k, "n": 1, "x": 0, "y": 0, "r": false, "d": 5})
			p._select(Bal.HAND_ITEMS.find(k)); await w(0.7); await dev.shot("si_%s_%d" % [k, b])
		for i in 3: p.stamina = 100; await tap("use"); await w(0.22); await dev.shot("si_colpo%d_%d" % [i, b]); await w(0.9)
		p._select(Bal.HAND_ITEMS.find("machete")); p.gear.on.handl = {"k": "buckler", "d": 50}; await w(0.5); p.bot = {"x": 1, "grab": true}; await w(0.6); await dev.shot("si_scudo_%d" % b); p.bot = {"x": 1}; p.gear.on.erase("handl")
		p.sack = Bag.new(10); await w(0.7); await dev.shot("si_sacco_%d" % b); p.sack = null
	get_tree().quit()
