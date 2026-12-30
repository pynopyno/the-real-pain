extends Node
## Due istanze locali, prima --ruolo=host, poi --ruolo=client. Solo loopback, nessun annuncio LAN.
var main
var dev
func _ready():
	await get_tree().process_frame
	Net.failed.connect(func(reason):print("ERRORE RETE ",reason))
	multiplayer.connected_to_server.connect(func():print("CONNESSO"))
	var host=dev.a.get("ruolo","host")=="host"
	var port=int(dev.a.get("porta","47915"))
	Net.listen_servers(false)
	var cfg=Vector4i(100,65,41,57)
	if host:
		var peer=ENetMultiplayerPeer.new()
		peer.set_bind_ip("127.0.0.1")
		if peer.create_server(port,1)!=OK:
			get_tree().quit(2)
			return
		multiplayer.multiplayer_peer=peer
		Net.players={1:Net._new_player("Test",Net.my_color,Net.my_body)}
		Net.borghi=cfg
		Net.limite_borghi=3
		Net.start_expedition(1001,0.2)
		print("HOST PRONTO")
	else:
		print("CLIENT ",Net.join("127.0.0.1:"+str(port)))
	var stop=Time.get_ticks_msec()+85000
	for liv in [1,2]:
		while Net.level!=liv or not main.game or main.game.loading() or Net.players.size()!=2:
			if Time.get_ticks_msec()>stop:
				print("Timeout ",Net.level," ",Net.players.size())
				get_tree().quit(3)
				return
			await get_tree().process_frame
		var mappa=main.game.gen
		var n=mappa.borghi.size()
		print("CONTROLLO ",liv," seed ",Net.seed_v," config ",Net.borghi," limite ",Net.limite_borghi," villaggi ",n," firma ",hash([mappa.borghi,mappa.scavi]))
		if Net.borghi!=cfg or Net.limite_borghi!=3 or n>3:
			get_tree().quit(1)
			return
		if liv==1: Net.set_ready(true)
	var firma=str(hash([main.game.gen.borghi,main.game.gen.scavi]))
	Net.rename(firma,Net.my_body)
	while Net.players.size()!=2 or not Net.players.values().all(func(pl): return pl.name==firma):
		if Time.get_ticks_msec()>stop:
			get_tree().quit(4)
			return
		await get_tree().process_frame
	print("FIRME UGUALI")
	await get_tree().create_timer(1.0 if host else 0.6).timeout
	Net.leave()
	get_tree().quit()
