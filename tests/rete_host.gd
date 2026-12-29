extends "res://tests/meccaniche.gd"
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.start_expedition(1000); g=main.game   # l'ospite entra a spedizione iniziata
	while g.loading(): await get_tree().process_frame
	p=g.player; await w(1)
	var fl = p.ray(p.global_position+Vector3(0.5,1,0), p.global_position+Vector3(0.5,-2,0))
	Net.place("piton", {"pos":fl.position,"n":fl.normal,"q":1.0}); await w(0.2); Net.place("rope", {"piton":1})
	while Net.players.size()<2: await get_tree().process_frame
	print("H stato ospite ", Net.players)
	while Net.states.size()<2: await get_tree().process_frame
	ok("H avatar dell'ospite visibile", g._avatars.size()==1)
	while Net.objs.size()<3: await get_tree().process_frame
	ok("H vede la scala dell'ospite", true, Net.objs.keys())
	while Net.users_of(2)==0: await get_tree().process_frame
	var n=p.count("rope"); Net.take(2); await w(1); ok("H corda in uso non recuperabile", p.count("rope")==n and Net.objs.has(2))
	# livello 2: entrambi pronti
	Net.set_ready(true)
	while Net.level<2: await get_tree().process_frame
	ok("H livello 2", true); g=main.game
	while g.loading(): await get_tree().process_frame
	ok("H zaino conservato", g.player.count("piton")==13, g.player.bag.data())
	while Net.players.size()>1 and Net.players.values()[1].status!="out": await get_tree().process_frame
	ok("H ospite teletrasportato, io resto", Net.running and Net.my_status()=="cave")
	g.player.damage(999,"prova"); await w(1); ok("H fine spedizione quando nessuno e' giu'", not Net.running)
	await w(6); ok("H torna al campo", main.ui!=null and main.ui.name=="Lobby", main._summary)
	print("H FALLITI ",fails); await w(3); get_tree().quit()
