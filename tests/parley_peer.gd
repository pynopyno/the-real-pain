extends SceneTree
## Due processi Godot, solo 127.0.0.1. Da una copia con nome e profilo separati.
## godot --headless --path . -s res://tests/parley_peer.gd -- host 51379
## godot --headless --path . -s res://tests/parley_peer.gd -- client 51379
## La posizione è simulata. I controlli di portata reali sono in test_patrouille_live.gd.
const ADDRESS := "127.0.0.1"
const NPC := 10001
var net
var logic
var actor := {}
var team := {"men":[], "awake":true, "social":"trade", "mood":0}
var started := 0
var finished := false
var pending := 1
var token := 0
var paid := 0
var host := false
var remote := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or not args[0] in ["host","client"]:
		quit(2)
		return
	net = root.get_node("Net")
	host = args[0] == "host"
	var port := int(args[1])
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip(ADDRESS)
	if host:
		# Niente beacon LAN. Il test usa il handshake e i veri RPC di Net.
		if peer.create_server(port,1) != OK:
			quit(3)
			return
		net.multiplayer.multiplayer_peer = peer
		net.players[1]=net._new_player("Test",Color.WHITE,0)
		net.players[1].status="cave"
		net.level=1
		net.seed_v=7301
		net.running=true
		actor={"id":NPC,"hp":70.0,"job":"medico","race":1,"leader":true,"g":team}
		team.men.append(actor)
		logic=load("res://scripts/patrouille_dialog.gd").new()
		net.parley_request.connect(_host)
		print("PARLEY HOST listening loopback")
	else:
		net.parley_result.connect(_client)
		net.level_started.connect(_begin)
		if peer.create_client(ADDRESS,port) != OK:
			quit(4)
			return
		net.multiplayer.multiplayer_peer=peer
	started=Time.get_ticks_msec()
	while not finished:
		await process_frame
		if Time.get_ticks_msec()-started > 18000:
			_fail("timeout")
			return
	await create_timer(.25).timeout
	if host:
		team.men.clear()
		logic.free()
	net.leave()
	print("PARLEY PEER ",args[0]," approvals=",paid," failed=0")
	quit(0)

func _fail(reason:String) -> void:
	push_error("PARLEY PEER " + reason)
	quit(1)

func _begin() -> void:
	if net.seed_v!=7301 or net.level!=1 or net.my_status()!="cave":
		_fail("handshake")
		return
	net.parley(NPC,"ask",1,0)

func _host(who:int,id:int,action:String,serial:int,ticket:int) -> void:
	if remote == 0: remote=who
	if who==1 or who!=remote or id!=NPC or serial!=pending:
		_fail("sender/serial")
		return
	var out:Dictionary=logic.decide(who,actor,action,ticket,net.elapsed(),true)
	if out.get("paid",false): paid+=1
	net.answer_parley(who,id,serial,out)
	pending+=1
	if serial==4:
		if paid!=1 or not team.get("sold",false) or not out.get("sold",false):
			_fail("host stock")
			return
		team.chat_until=0.0
		logic._interrupt(who,logic._sessions[who])
		if not logic._sessions.is_empty():
			_fail("host interruption")
			return
		print("PARLEY HOST revoked")
		finished=true

func _client(id:int,serial:int,reply:Dictionary) -> void:
	if serial==0 and pending==5 and id==NPC and reply.get("interrupted",0)==token:
		print("PARLEY CLIENT revocation received")
		finished=true
		return
	if id!=NPC or serial!=pending:
		_fail("ack")
		return
	pending+=1
	if reply.get("paid",false): paid+=1
	match serial:
		1:
			if reply.get("stock",[])!=["p_life",1] or reply.get("sold",true):
				_fail("quote")
				return
			token=reply.ticket
			net.parley(NPC,"buy",2,token)
		2:
			if paid!=1 or reply.get("ticket",0)!=token:
				_fail("sale")
				return
			net.parley(NPC,"buy",3,token)
		3:
			if not reply.has("error") or paid!=1:
				_fail("replay")
				return
			net.parley(NPC,"ask",4,0)
		4:
			if not reply.get("sold",false) or paid!=1:
				_fail("stock reopened")
				return
			token=reply.ticket
