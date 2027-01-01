extends "res://tests/insenature.gd"
## --headless --path . -- --script=res://tests/quota.gd --seed=1001 --taglia=0.25 --mob=0.7
## Il vecchio test richiedeva 30% esploratori e pattuglie infinite anche nelle ondate.
const Spawn = preload("res://scripts/patrol_spawn.gd")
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
	Net.mob = float(dev.a.get("mob","0.7"))
	Net.start_expedition(value, float(dev.a.get("taglia","0.25")))
	g = main.game
	while g.loading(): await get_tree().process_frame
	var e = g.enemies
	var r = e.raiders
	var d = e.director
	for node in [e,r,e.zombies,d]: node.set_physics_process(false)
	# Prova di stress separata. Identica geometria, il solo livello tattico viene forzato.
	if dev.a.has("profondo"):
		for gr in r.groups: gr.men.clear()
		r.groups.clear()
		r.men.clear()
		r._next_id=Raiders.BASE
		r._race_ids.clear()
		for race in Body.NAMES.size(): r._race_ids.append(Raiders.BASE+race)
		g.gen.level = int(dev.a.profondo)
		r.roll.seed = hash([value,g.gen.level,"pattuglie"])
		Spawn.place(r)
		print("Livello tattico simulato sulla stessa geometria: ",g.gen.level)
	var counts := [0,0,0,0,0,0,0,0,0]
	var wet := true
	var coves := true
	for s in e.sims.values():
		counts[s.species] += 1
		if s.species in [6,7]:
			wet = wet and g.gen.water_at(s.pos-Vector3.UP*.43).x>0.
		if s.nest.has("tiny"): coves = coves and s.species == 0 and s.size == 0
	var z = e.zombies.men.size()
	var people = r.men.size()
	var total = e.sims.size()+z+people
	var spider = counts[0]+counts[1]+counts[2]
	var fly = counts[4]
	print("seme=",value," budget=",e._initial_capacity," target=",e.npc_target()," totale=",total,
		" NPC=",people," gruppi=",r.groups.size()," ragni=",spider," mosconi=",fly,
		" altri=",total-people-spider-fly," zombie=",z," specie=",counts)
	ok("NPC maggioranza e circa 60%",total>0 and people>total*.5 and abs(people-total*Bal.RAIDER_SHARE)<=maxf(1.0,.03*total))
	ok("ragni al massimo 20%",spider*5<=total)
	ok("mosconi circa 10%",abs(fly-total*.1)<=maxf(1.0,.02*total))
	ok("ragno base circa la metà",abs(counts[0]-spider*.5)<=1)
	ok("acqua e insenature",wet and coves)
	var ids := {}
	var halls := {}
	var composition := true
	var positions := true
	var max_n := 0
	var min_n := 100
	var deep_sites := []
	var crowd := {}
	for gr in r.groups:
		var n: int = gr.men.size()
		min_n = mini(min_n,n)
		max_n = maxi(max_n,n)
		if gr.gid!=ids.size() or ids.has(gr.gid) or n!=gr.original or n<2 or n>(20 if g.gen.level>=6 else 7):
			composition=false
		ids[gr.gid]=true
		if gr.site in ["pozzo","imbocco"]:
			deep_sites.append([gr.site,gr.gid,n])
			if n<8 or g.gen.level<6: composition=false
		if gr.site=="sala":
			if n>5 or gr.hall_id<1: composition=false
			halls[gr.hall_id]=halls.get(gr.hall_id,0)+1
		var leaders := 0
		for m in gr.men:
			leaders += int(m.leader)
			if not r.men.has(m.id) or m.g.gid!=gr.gid or m.pressure!=0: composition=false
			if g.gen.near_opening(m.pos) or g.gen.boulder_near(m.pos,.42) or r.Pitons.crater(g.gen,m.pos): positions=false
			if r._crowded(crowd,m.pos,3.79): positions=false
		if leaders!=1: composition=false
		for m in gr.men: Spawn._remember(crowd,m.pos)
	var shared := halls.values().filter(func(n): return n>=2).size()
	print("squadre min=",min_n," max=",max_n," sale condivise=",shared," / ",halls.size())
	if dev.a.has("profondo"): print("Gruppi profondi [luogo, id, numero]: ",deep_sites)
	ok("gruppi indipendenti, capi e pressione",composition and ids.size()==r.groups.size())
	ok("separazione, massi e imbocchi",positions)
	ok("sale con più squadre quando disponibili",shared>0 or halls.size()<3)
	var rng := RandomNumberGenerator.new()
	rng.seed=1234
	var sizes := true
	var deep := 0
	var largest := 0
	for k in 10000:
		var small := Spawn.size_for(rng,5)
		var big := Spawn.size_for(rng,6)
		sizes = sizes and small>=2 and small<=7 and big>=2 and big<=20
		largest=maxi(largest,big)
		deep+=int(big>7)
	ok("bande grandi rare solo in profondità",sizes and largest==20 and deep>0 and deep<700,deep)
	var seats := 0
	for n in e.nests: seats += n.sp.size()
	ok("contabilità tane",seats==e.sims.size())
	var folk := true
	for i in e.zombies.folk:
		var alive = e.zombies.men.values().filter(func(zombie):return zombie.get("borgo",-1)==i).size()
		folk = folk and alive>0 and alive==e.zombies.folk[i]
	ok("contabilità guardiani",folk)
	var c := Director.fresh()
	var legacy := false
	for i in 36000:
		Director.step(c,.1,.7,1.,1.)
		if c.kind=="raiders": legacy=true
		c.queue=0
	var old_id = r._next_id
	d._send([1,g.gen.start_pos],PackedVector3Array([g.gen.start_pos]),{"kind":"raiders","queue":2})
	ok("un'ora di fasi e richiesta obsoleta senza nuovi NPC",not legacy and r._next_id==old_id and r.men.size()==people)
	print("FALLITI: ",fails)
	main._drop_game()
	Net.leave()
	await get_tree().create_timer(.25).timeout
	get_tree().quit(int(fails>0))
