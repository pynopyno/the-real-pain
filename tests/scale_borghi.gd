extends "res://tests/foto_varieta.gd"
## Eseguire su una copia con nome applicazione diverso. Usa la capsula del giocatore vero.
func _ready():
	await get_tree().process_frame
	main._ident()
	if Net.host(0)!="":
		get_tree().quit(2)
		return
	Net._udp.close()
	Net._udp=null
	Net.borghi=Vector4i(100,100,20,100)
	Net.limite_borghi=-1
	Net.cloud=3
	Net.start_expedition(int(dev.a.get("seed","1001")),0.2)
	g=main.game
	while g.loading(): await get_tree().process_frame
	p=g.player
	still()
	p.frozen=true
	p.bot={"x":1}
	var passati=0
	var totale=0
	var salite=0
	for v in g.gen.borghi:
		for i in v.ali:
			var h=g.gen.homes[i]
			if not h.has("ingressi"): continue
			var b=h.inv.inverse()
			for x in h.ingressi:
				var zero=h.pos+b*Vector3(x*Homes.M,0,0)
				var avvio=zero+b*Vector3(0,0.22-h.rialzo*Homes.RISE,h.rialzo*Homes.RUN+0.78)
				var meta=zero-b.z*1.35
				p.frozen=true
				p.bot={"x":1}
				p.global_position=avvio
				g.world.focus=avvio
				var t=0
				while (not g.world.area_loaded(avvio) or g.world.homes.get(i)==null) and t<3000:
					await get_tree().process_frame
					t+=1
				await w(0.20)
				p.velocity=Vector3.ZERO
				p.hp=100
				p.mode=0
				p.frozen=false
				await w(0.3)
				p.bot={"fwd":true}
				for j in 145:
					var d=meta-p.global_position
					p.yaw=atan2(-d.x,-d.z)
					p.pitch=0
					if Vector2(d.x,d.z).length()<0.34: break
					await get_tree().physics_frame
				p.frozen=true
				totale+=1
				if p.global_position.distance_to(meta)<0.6:
					passati+=1
					if h.rialzo>0: salite+=1
				else: print("Ostacolo ",i," colonna ",x," gradini ",h.rialzo," distanza locale ",h.inv*(meta-p.global_position))
		if totale>=int(dev.a.get("quante","16")): break
	print("A PIEDI ",passati,"/",totale," su gradini ",salite)
	Net.leave()
	get_tree().quit(0 if totale==passati and salite>0 else 1)
