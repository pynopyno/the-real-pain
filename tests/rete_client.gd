extends "res://tests/meccaniche.gd"
func _ready():
	await get_tree().create_timer(1).timeout
	main._do_join("127.0.0.1")
	while main.game==null: await get_tree().process_frame
	g=main.game
	while g.loading(): await get_tree().process_frame
	p=g.player; ok("C entra a spedizione iniziata", p!=null and Net.objs.size()==2, "seed %d" % Net.seed_v)
	await w(1); ok("C stessa caverna, a terra", p.is_on_floor(), p.global_position)
	Net.place("ladder", {"a":p.global_position,"b":p.global_position+Vector3(0,3,1)}); await w(0.5)
	p.grab_rope(2,1.0); ok("C attaccato alla corda dell'host", p.tie.id==2); await w(4)
	ok("C vede avatar host", g._avatars.size()==1); p.untie(); await w(1)
	p.add_item("L1", 1); Net.set_ready(true)
	while Net.level<2: await get_tree().process_frame
	await get_tree().process_frame; g=main.game
	while g.loading(): await get_tree().process_frame
	p=g.player; ok("C livello 2 con bottino", p.count("L1")==1, Net.elapsed()); await w(1)
	g.teleport_home(); await w(2); ok("C in superficie", Net.my_status()=="out")
	while Net.running: await get_tree().process_frame
	await w(6); ok("C al campo", main.ui!=null and main.ui.name=="Lobby", main.profile.credits)
	print("C FALLITI ",fails); get_tree().quit()
