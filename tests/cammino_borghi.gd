extends "res://tests/visita_borghi.gd"
var falliti:=0
var prove:=0
func _ready():
	await super._ready()
	if not is_instance_valid(p): return
	p.bot={"x":1}
	var solo=int(dev.a.get("solo","0"))
	for i in punti.size():
		var v=punti[i]
		if v.vie.is_empty() or (solo and solo!=i+1): continue
		await visita(i-cursor)
		p.frozen=true
		var via=v.vie[0]
		var cammino=[via.z,via.a]
		if v.forma=="loggia":
			cammino.append(v.centro+v.base.z*(v.raggio-2.55))
			cammino.append(v.vista-v.base.z*1.6)
			cammino.append(v.centro+v.base.z*(v.raggio-2.55))
		cammino.append(v.vie.back().a)
		cammino.append(v.vie.back().z)
		print("Sito ",i+1," ",v.forma," ",v.posti," quota ",v.quota)
		var frames=0
		while not cammino.all(func(q):return g.world.area_loaded(q)) and frames<5000:
			await get_tree().process_frame
			frames+=1
		if frames>=5000:
			print("ATTESA ",i+1)
			falliti+=1
			continue
		p.global_position=cammino[0]+Vector3.UP*0.26
		p.velocity=Vector3.ZERO
		p.bot={"x":1}
		p.mode=0
		p.frozen=false
		await w(0.35)
		for giro in 2:
			for j in range(1,cammino.size()):
				if not await tratto(cammino[j],v,j): break
			cammino.reverse()
			p.bot={"x":1}
			await w(0.28)
	print("TRATTI ",prove," falliti ",falliti)
	Net.leave()
	await w(0.16)
	get_tree().quit(0 if not falliti and prove else 1)

func tratto(meta,v,j):
	p.bot={"fwd":true}
	var aria=0
	var max_aria=0
	var prima=p.global_position
	for k in range(ceili(meta.distance_to(prima)*33.0)+75):
		var d=meta-p.global_position
		p.yaw=atan2(-d.x,-d.z)
		p.pitch=0
		if Vector2(d.x,d.z).length()<0.20: break
		await get_tree().physics_frame
		aria=0 if p.is_on_floor() else aria+1
		max_aria=maxi(max_aria,aria)
	prove+=1
	if p.global_position.distance_to(meta)>0.56 or p.mode!=0 or max_aria>5:
		falliti+=1
		print("OSTACOLO ",cursor+1," ",j," da ",v.base.inverse()*(prima-v.centro)," a ",v.base.inverse()*(meta-v.centro)," fermo ",v.base.inverse()*(p.global_position-v.centro)," aria ",max_aria," modo ",p.mode)
		return false
	return true
