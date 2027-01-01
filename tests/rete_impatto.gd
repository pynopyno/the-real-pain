extends "res://tests/meccaniche.gd"
## Due processi della stessa build, loopback soltanto. Usare profili di prova distinti.
var pronto := false
var uscita := false
var ricevuti := []
var ruolo := ""

func _fine(codice: int):
	print(ruolo,"  RETE IMPATTO  errori ",codice)
	if Net.effect.is_connected(_osserva): Net.effect.disconnect(_osserva)
	main._drop_game()
	Net.leave()
	for i in 12: await get_tree().process_frame
	get_tree().quit(codice)

func _osserva(k: String, d: Array):
	if not k in ["swing","esito_mischia"]: return
	if d[0] == Net.me(): return
	if not g._avatars.has(d[0]): fails+=1; return
	var corpo = g._avatars[d[0]]._man
	if k == "swing":
		ok("durata trasmessa e caricata",d.size()==6 and is_equal_approx(corpo.gesto.contatto,d[5]) and corpo.gesto.arma==d[4] and corpo.gesto.attivo,d[4])
	else:
		ok("esito ricevuto dall'avatar",corpo.gesto.esito==d[1] and corpo.swing>=corpo.gesto.contatto,d[1])
	ricevuti.append(k)

func _ready():
	ruolo=dev.a.get("ruolo","")
	var H = ruolo=="host"
	if not H and ruolo!="ospite": _fine(2); return
	await get_tree().process_frame
	get_tree().create_timer(110).timeout.connect(func(): printerr("Timeout ",ruolo," ",Net.players.size()," ",Net.states.size()," ",main._err); _fine(2))
	var port = int(dev.a.get("porta","31784"))
	if H:
		main._ident()
		var peer=ENetMultiplayerPeer.new()
		peer.set_bind_ip("127.0.0.1")
		if peer.create_server(port,1)!=OK: _fine(2); return
		multiplayer.multiplayer_peer=peer
		Net.players={1:Net._new_player(Net.my_name,Net.my_color,Net.my_body)}
		Net.players_changed.emit()
		print("HOST PRONTO")
		while Net.players.size()!=2: await get_tree().process_frame
		await w(.3)
		Net.start_expedition(1001,.3)
	else:
		main._do_join("127.0.0.1:"+str(port))
	print(ruolo," connessione ",main._err)
	while main.game==null or main.game.loading(): await get_tree().process_frame
	g=main.game
	g.player.bot={"x":1}
	print(ruolo," in grotta")
	while g._avatars.is_empty(): await get_tree().process_frame
	Net.effect.connect(_osserva)
	Net.effect.connect(func(k,d):
		if not k in ["impatto_pronto","impatto_fine"] or d.is_empty() or d[0]==Net.me(): return
		if k=="impatto_pronto": pronto=true
		if k=="impatto_fine": uscita=true)
	if H:
		while not pronto: await get_tree().process_frame
		Net.send_effect("impatto_pronto",[Net.me()])
	else:
		while not pronto:
			Net.send_effect("impatto_pronto",[Net.me()])
			await w(.2)
	if H: await w(.32)
	for x in [["machete",.13,"carne"],["axe",.20,"roccia"],["fist",.13,"parata"]]:
		Net.send_effect("swing",[Net.me(),g.player.global_position,1.,1,x[0],x[1]])
		await w(x[1])
		Net.send_effect("esito_mischia",[Net.me(),x[2]])
		await w(.8)
	while ricevuti.size()<6: await get_tree().process_frame
	ok("tre coppie in ordine",ricevuti==["swing","esito_mischia","swing","esito_mischia","swing","esito_mischia"])
	if H:
		while not uscita: await get_tree().process_frame
		Net.send_effect("impatto_fine",[Net.me()])
		await w(.45)
	else:
		Net.send_effect("impatto_fine",[Net.me()])
		while not uscita: await get_tree().process_frame
	_fine(fails)
