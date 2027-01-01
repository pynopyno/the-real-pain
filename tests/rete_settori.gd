extends "res://tests/meccaniche.gd"
## Avviare due processi, prima --ruolo=host, poi --ruolo=ospite.
## La verifica usa solo i due peer di prova. L'host resta aperto fino al confronto.
var locale := []
var remota := []
var risposta := false
var coincide := false

@rpc("any_peer","call_remote","reliable")
func confronta(valori: Array):
	if multiplayer.is_server() and Net.players.has(multiplayer.get_remote_sender_id()):
		remota=valori

@rpc("authority","call_remote","reliable")
func risultato(uguali: bool):
	coincide=uguali
	risposta=true

func _ready():
	name="ConfrontoSettori"
	await get_tree().process_frame
	get_tree().create_timer(90).timeout.connect(func(): printerr("Timeout peer ",Net.players.size()," ",main._err); get_tree().quit(2))
	var ruolo = dev.a.get("ruolo","")
	if ruolo == "host":
		main._do_host()
		Net.start_expedition(int(dev.a.get("seed","1031")),float(dev.a.get("taglia","0.5")))
	elif ruolo == "ospite":
		main._do_join("127.0.0.1")
	else:
		get_tree().quit(2)
		return
	print(ruolo," avviato ",main._err)
	while main.game==null or main.game.loading() or Net.players.size()<2:
		await get_tree().process_frame
	g=main.game
	var G=g.gen
	for campo in ["halls","links","path","rooms","lakes","rivers","ends","homes","_pa","_ab","_ra","_rb","_sc","_sr"]:
		locale.append(hash(var_to_bytes(G.get(campo))))
	print("RETE ",ruolo," peer ",Net.players.size()," seme ",G.seed_v," Hall ",G.halls.size()," firme ",locale)
	if ruolo=="host":
		while remota.is_empty(): await get_tree().process_frame
		coincide=locale==remota
		risultato.rpc(coincide)
		await get_tree().create_timer(1.0).timeout
	else:
		confronta.rpc_id(1,locale)
		while not risposta: await get_tree().process_frame
	print("CONFRONTO ",coincide)
	get_tree().quit(0 if coincide else 1)
