extends "res://tests/meccaniche.gd"
## Schermate delle tre pistole e tre pompe, dal fianco e mirando. Con finestra: ar_*.
func _ready():
	await get_tree().process_frame; main._do_host(); Net.start_expedition(1001, 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; g.hud._intro = 0; p.torch_on = true; for x in [g.enemies, g.enemies.zombies, g.enemies.raiders, g.enemies.director]: x.set_physics_process(false)
	p._safe = 1e6; await w(0.5); p.yaw += PI * 0.5; p.set_process_input(false); p.set_process_unhandled_input(false); p.bag = Bag.new(5); p.bag.add("bullets", 60); p.bag.add("shells", 30); main.hero = Hero.new(Hero.create("Prova", "veterano")); main.hero.d.m["fuoco"] = [30, 0.0]
	for k in ["pistol", "pistol2", "pistol3", "shotgun", "shotgun2", "shotgun3"]:
		p.bag.add(k, 1); p.bot = {"x": 1}; p._select(Bal.HAND_ITEMS.find(k)); p.pitch = -0.1; await w(1.2); await dev.shot("ar_%s_a" % k)
		p.bot = {"x": 1, "grab": true}; await w(1.6); await dev.shot("ar_%s_b" % k)
	main.hero.d.m["fuoco"] = [1, 0.0]; p.bot = {"x": 1}; await w(0.5); await dev.shot("ar_no"); print("FATTO"); get_tree().quit()
