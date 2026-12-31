extends "res://tests/meccaniche.gd"
var port:=43582
var joined:=false
var held:=false
var freed:=false
var stage:=0
func _ready():
	await get_tree().process_frame
	var server=dev.a.role=="host"
	if server:
		var peer=ENetMultiplayerPeer.new()
		peer.set_bind_ip("127.0.0.1")
		if peer.create_server(port,1)!=OK:
			get_tree().quit(2)
			return
		multiplayer.multiplayer_peer=peer
		Net.players={1:Net._new_player("Test",Net.my_color,Net.my_body)}
	else:main._do_join("127.0.0.1:"+str(port))
	var limit=Time.get_ticks_msec()+48000
	while Time.get_ticks_msec()<limit:
		await get_tree().process_frame
		if server and Net.players.size()==2 and stage==0:
			Net.cloud=3
			Net.start_expedition(1001,.5)
			stage=1
		if main.game==null or main.game.loading():continue
		g=main.game
		p=g.player
		var e=g.enemies
		e.set_physics_process(false)
		e.director.set_physics_process(false)
		if server:
			if Net.players.size()<2:
				if stage==3:get_tree().quit(0);return
				continue
			var other=multiplayer.get_peers()[0]
			if not Net.states.has(other):continue
			if stage==1:
				var found={}
				for s in e.sims.values():
					if s.species in [7,8] and not found.has(s.species):
						s.pos=p.chest()+Vector3(10,0,s.species-7)
						found[s.species]=s
				if found.size()!=2:break
				var blind=found[8]
				blind.victim=other
				for i in 12:
					Net.send_foes(other,e._packet(p.chest()))
					await w(.1)
				Net.send_effect("friend_hold",[blind.id,other])
				await w(.7)
				e.fauna.release(blind)
				stage=3
				print("HOST inviate specie, corazza e presa")
				await w(1.)
				get_tree().quit()
				return
		else:
			if e._vis.values().any(func(v):return v.species==7 and v.shell) and e._vis.values().any(func(v):return v.species==8 and v.hug):joined=true
			if p.hug_time>0.:held=true
			if held and p.hug_time==0.:
				freed=true
				break
	print("CLIENT modelli e armatura ",joined," presa ",held," rilascio ",freed)
	get_tree().quit(0 if joined and held and freed else 1)

