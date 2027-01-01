extends "res://tests/corda_locale.gd"
const F=preload("res://scripts/fauna.gd")
func _ready():
	await get_tree().process_frame
	seed(78)
	main.hero=Hero.new({})
	var peer:=ENetMultiplayerPeer.new()
	peer.set_bind_ip("127.0.0.1")
	if peer.create_server(0,1)!=OK:
		get_tree().quit(2)
		return
	multiplayer.multiplayer_peer=peer
	Net.players={1:Net._new_player("Prova",Net.my_color,Net.my_body)}
	await w(.2)
	Net.cloud=3
	Net.start_expedition(int(dev.a.get("seed","1001")),.6)
	g=main.game
	while g.loading():await get_tree().process_frame
	p=g.player
	p.bot={"x":1}
	p._safe=1e6
	var e=g.enemies
	for n in [e,e.zombies,e.raiders,e.director]: n.set_physics_process(false)
	var f=e.fauna
	var counted=[0,0,0,0,0,0,0,0,0]
	var sample={}
	var wet=true
	var correct=true
	for s in e.sims.values():
		counted[s.species]+=1
		sample[s.species]=s
		if s.species in [6,7]:wet=wet and g.gen.water_at(s.pos-Vector3.UP*.43).x>0.
		correct=correct and s.skill==F.SKILLS[s.species]
	print("Distribuzione della spedizione ",counted," siti rimasti ",f.water.size())
	ok("specializzazioni",correct and sample.size()==9)
	ok("acqua",wet and sample.has(6) and sample.has(7))
	var lot=F.new()
	counted.fill(0)
	for i in 100:counted[lot.draw()]+=1
	ok("quote",counted==[12,7,6,10,20,15,8,7,15],counted)
	if sample.size()<9:
		get_tree().quit(1)
		return
	var q=open_spot()
	p.frozen=true
	p.global_position=q
	var tg=[[1,q+Vector3.UP,true,false,Vector3.FORWARD,"pistol"]]
	for k in 9:
		var s=sample[k]
		e._on_foes(e._packet(s.pos))
		ok(F.NAMES[k],e._vis.has(s.id) and e._vis[s.id].species==k)
		if k>0:e._on_effect("spider_bite",[s.id,Vector3.FORWARD])
		e._think(s,.05,tg)
	await w(.1)
	for k in [0,1,2,5]:
		var test_s=sample[k].duplicate()
		test_s.pos=q+Vector3.UP*2.
		test_s.up=Vector3.UP
		test_s.see=true
		test_s.cool=0.
		test_s.aim=0.
		test_s.shot=0.
		var target=[1,q+Vector3.UP*8.1,false,false,Vector3.DOWN,"pistol"]
		var spits=e.shots._spits.size()
		var webs=e.shots._webs.size()
		var spells=e.shots._hexes.size()
		e._shoot(test_s,target,6.1,.05)
		e._shoot(test_s,target,6.1,.7)
		ok("attacco esclusivo "+F.NAMES[k],e.shots._spits.size()==spits+int(k==1) and e.shots._webs.size()==webs+int(k==2) and e.shots._hexes.size()==spells+int(k==5))
	var chup=sample[3].duplicate()
	chup.pos=q+Vector3(.0,.6,-2.5)
	chup.cool=0.
	e._think(chup,.05,tg)
	ok("insegue anche in luce",chup.st==2 and chup.up==Vector3.UP)
	ok("vita Chupcabra e Roach",chup.hp==Bal.SPIDER_SIZES[0].hp and sample[4].hp==Bal.SPIDER_SIZES[1].hp)
	ok("ricetta di mana",Bal.RECIPES.any(func(r):return r.out=="p_mana" and r.need.has("ichor")))
	var shell=sample[7]
	e._on_struck("spider",shell.id,9999.,q)
	ok("corazza senza danno passante",shell.armor==0. and shell.hp==F.HEALTH[7])
	var drop=Net._next
	e._on_struck("spider",shell.id,9999.,q)
	ok("pozza e carne",Net.objs.has(drop) and Net.objs[drop].data.items==F.LOOT)
	var mage=sample[5]
	e._on_struck("spider",mage.id,F.HEALTH[5]*.6,q)
	ok("il primo colpo non basta",e.sims.has(mage.id))
	e._on_struck("spider",mage.id,F.HEALTH[5]*.6,q)
	ok("il secondo si'",not e.sims.has(mage.id))
	var fly=sample[4]
	fly.pos=q+Vector3(0,1.55,-4)
	for i in 19:f.steer(fly,tg,.1,e)
	ok("mira breve",fly.evade<=0.)
	f.steer(fly,tg,.1,e)
	ok("scarto dopo 2 s",fly.evade>0.)
	var blind=sample[8]
	blind.pos=q+Vector3(0,1.425,-1.2)
	blind.cool=0.
	var before=p.hp
	e._think(blind,.05,tg)
	ok("presa",p.hug_time==8. and before==p.hp)
	var loc=p.global_position
	for i in 479:p._physics_process(1./60.)
	ok("fermo",p.hug_time>0. and loc==p.global_position)
	p._physics_process(1./60.)
	ok("libero dopo otto secondi",p.hug_time==0.)
	e.shots.web(1,q,q+Vector3.UP*15.)
	e.shots._webs.back().me=true
	for i in 2:e.shots.cut()
	ok("due tagli",e.shots.held())
	e.shots.cut()
	ok("tre tagli",not e.shots.held())
	get_tree().paused=true
	for sound in Sfx.get_children():
		if sound is AudioStreamPlayer3D or sound is AudioStreamPlayer:sound.stop()
	for j in 48:
		await get_tree().process_frame
		OS.delay_msec(10)
	print("FALLITI ",fails)
	get_tree().quit(fails)

