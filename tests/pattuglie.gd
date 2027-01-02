extends "res://tests/insenature.gd"
## Copia di collaudo con profilo diverso. -- --script=res://tests/pattuglie.gd
const Rules=preload("res://scripts/squad_rules.gd")
func _ready():
	await get_tree().process_frame
	var value := int(dev.a.get("seed","1001"))
	seed(value)
	main.hero = Hero.new({})
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip("127.0.0.1")
	if peer.create_server(0,1)!=OK:
		get_tree().quit(2)
		return
	multiplayer.multiplayer_peer = peer
	Net.players = {1:Net._new_player("Prova",Net.my_color,Net.my_body)}
	await w(.2)
	Net.cloud = 3
	Net.mob = .7
	Net.start_expedition(value, .25)
	g = main.game
	while g.loading(): await get_tree().process_frame
	var e = g.enemies
	var r:Raiders = e.raiders
	for node in [e,r,e.zombies,e.director]: node.set_physics_process(false)
	r._index_fauna()
	var rng := RandomNumberGenerator.new()
	rng.seed=1234
	var match_ok:=true
	var arms:={}
	var npcs:=0
	var deep:=true
	var baggage:=true
	var weaps:=0
	var nothing:=0
	var neutrals:=0
	var sizes:={}
	ok("livello medio",Rules.player_level({1:{"pack":{"lv":35}},2:{"pack":{"lv":45}},3:{"status":"dead","pack":{"lv":60}}})==40)
	for i in 20000:
		var job:String=Rules.JOBS[i%6]
		var race:=floori(i/6.0)%4
		var m:={"race":race,"job":job,"wpn":Rules.weapon(job,rng),"g":{"social":Rules.SOCIAL[i%5]},"leader":i%3==0,"slot":i%10}
		arms[m.wpn]=true
		Rules.stats(m,0.0,45)
		var spell:=i%3 if m.wpn=="staff" else -1
		var start:=Rules.damage(m,7.0,spell)
		var hp:float=m.hp
		Rules.stats(m,1.0,45)
		deep=deep and m.level==45 and m.hp>hp and Rules.damage(m,7.0,spell)>start and Rules.damage(m,7.0,spell)<=82.0
		var state:=Rules.unpack(int(PackedFloat32Array([Rules.pack(m)])[0]))
		match_ok=match_ok and state.leader==m.leader and state.wpn==m.wpn and state.job==job and state.social==m.g.social and state.level==45
		var loot:=Rules.loot(m,rng)
		for key in loot:
			baggage=baggage and (key in Bal.ITEMS or key in Bal.THINGS) and loot[key]<=4 and key!="piton" and loot.size()<=2
		if loot.has(m.wpn): weaps+=1
		if loot.is_empty(): nothing+=1
		var n:=Raiders.Spawn.size_for(rng,9)
		sizes[n]=true
		if rng.randf()<Rules.TRADE_CHANCE: neutrals+=1
	ok("24 combinazioni, 9 armi e tutti gli stati di rete",match_ok and arms.size()==9 and Hero.JOBS.keys()==Rules.JOBS)
	ok("profondità e danni per classe",deep)
	ok("taglie e probabilità neutralità",sizes.size()==19 and neutrals in range(870,1131),neutrals)
	ok("oggetti e quantità",baggage)
	ok("armi rare",weaps>405 and weaps<601,weaps)
	print("senza bottino su 20000 = ",nothing)
	var forms:=true
	var positions:=true
	var gr:Dictionary={}
	for group in r.groups:
		if group.men.size()>=3 and gr.is_empty(): gr=group
		for i in group.men.size():
			var m:Dictionary=group.men[i]
			npcs+=1
			forms=forms and group.men.size()>=2 and group.men.size()<=7 and (m.leader==(i==0)) and m.id<Mates.BASE and Raiders.look_of(m.id)==m.race
			positions=positions and Raiders.Pitons.safe(r,m.pos) and not Raiders.Pitons.crater(r.gen,m.pos)
	ok("1 capo per gruppo e razze coerenti",forms and npcs>0,npcs)
	ok("nessuno nei crateri all'origine",positions)
	if gr.is_empty():
		get_tree().quit(2)
		return
	var lead:Dictionary=gr.men[0]
	var mark:Vector3=gr.men[1].pos+Vector3.UP
	var tg:=[[1,mark,true,false,Vector3.FORWARD,"pistol"]]
	gr.social="trade"
	gr.chat_until=Net.elapsed()+4.0
	gr.awake=true
	var start:Vector3=lead.pos
	r._group(gr,.1,tg)
	ok("tregua in dialogo",lead.pos==start and lead.prey.is_empty() and gr.mood==Raiders.CALM,[lead.pos.distance_to(start),lead.prey,gr.mood])
	lead.duck=true
	var wire:=r.packet(lead.pos)
	r.see(wire.slice(0,8))
	ok("avatar aggiornato",r.vis.has(lead.id) and r.vis[lead.id].get_meta("social")=="trade")
	ok("postura in rete e icona",r.vis[lead.id].get_meta("duck") and r.vis[lead.id].ext[3]==20 and r.vis[lead.id].has_node("PatrolIcon") and r.vis[lead.id].get_meta("level")==lead.level)
	lead.duck=false
	lead.ward=5.
	r.hurt(lead.id,1.,1,mark)
	ok("tradimento su scudo",gr.social=="hostile" and gr.mood==Raiders.FIGHT and gr.chat_until==0 and lead.dodge_time>0)
	var n0:int=r.men.size()
	r.hurt(lead.id,1000.,1,mark)
	r.settle()
	ok("capo sostituito senza respawn",r.men.size()==n0-1 and not r.men.has(lead.id) and gr.men[0].leader)
	while gr.men.size()>1: r.hurt(gr.men[-1].id,1000.,1,mark)
	ok("niente seconda tregua dopo tradimento",gr.social=="hostile")
	ok("quattro esiti ultimo superstite",[Rules.last_stand(.1),Rules.last_stand(.4),Rules.last_stand(.6),Rules.last_stand(.9)]==["friend","yield","flee","hostile"])
	var taken:Dictionary=gr.men[0]
	var second:Dictionary={}
	for other in r.groups:
		if other.gid!=gr.gid and other.men.size()>=3:
			second=other
			break
	if second.is_empty():
		get_tree().quit(2)
		return
	second.awake=true
	second.social="hostile"
	second.rival=gr.gid
	gr.rival=second.gid
	var enemy:Dictionary=second.men[0]
	taken.pos=second.men[1].pos
	var hp0:float=taken.hp
	enemy.wpn="spear"
	enemy.gun=-1.
	enemy.pos=taken.pos+Vector3.RIGHT*.5
	taken.ward=0.
	var aim:Vector3=taken.pos+Vector3.UP
	r._blade(enemy,aim,-taken.id,false,.1)
	ok("anticipo del colpo",enemy.swing>0.0 and taken.hp==hp0)
	for j in 5: r._blade(enemy,aim,-taken.id,false,.1)
	ok("danno alla pattuglia rivale",taken.hp<hp0 and r._rivals(second).size()==1)
	var valid:=true
	var sim:=0
	for patrol in r.groups:
		if patrol.men.size()<3 or sim>=5: continue
		var center:Vector3=patrol.men[0].pos+Vector3.UP
		patrol.social="hostile"
		patrol.mood=Raiders.FIGHT
		for cycle in 36:
			r._group(patrol,.1,[[1,center,true,false,Vector3.ZERO,"pistol"]])
			for m in patrol.men: valid=valid and m.pos.is_finite() and not Raiders.Pitons.crater(r.gen,m.pos)
		sim+=1
	ok("movimento sotto pressione, gruppi",valid and sim>0,sim)
	# Una Hall molto affollata deve viaggiare in più datagrammi interi.
	var close:Vector3=second.men[0].pos
	var ids:={}
	for a in r.groups:
		a.awake=true
		for member in a.men:
			member.pos=close+Vector3.RIGHT*(float(ids.size())*.02)
			ids[member.id]=true
	var bundle:PackedFloat32Array=e._packet(close,true)
	var seen:={}
	for off in range(0,bundle.size(),Enemies.FULL):
		var page:=bundle.slice(off,off+Enemies.FULL)
		for j in range(0,page.size(),8): seen[int(page[j])]=true
	ok("nessun NPC escluso oltre 38 presenze",ids.size()>38 and ids.keys().all(func(id):return seen.has(id)),ids.size())
	print("FALLITI: ",fails)
	await get_tree().create_timer(.6).timeout
	main._drop_game()
	Net.leave()
	await get_tree().create_timer(.25).timeout
	get_tree().quit(int(fails>0))
