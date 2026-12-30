extends SceneTree
## Test logico, senza finestra né profilo. Parametri: primo seed, ultimo seed, taglia.
var errori := 0
var stanze := 0
var ingressi := 0
var tot := {"hall":0,"tunnel":0,"nuclei":0,"camini":0,"fosse":0,"crolli":0,"loggia":0,"attraversamento":0,"nicchia":0,"transito":0}
func verifica(valido, info):
	if not valido:
		errori+=1
		if errori<15: print("ERRORE ",info)

func _init():
	var a=OS.get_cmdline_user_args()
	var start=int(a[0]) if a.size()>0 else 1000
	var end=int(a[1]) if a.size()>1 else start+2
	var size=float(a[2]) if a.size()>2 else 0.2
	var f=Vector4i(100,100,20,100)
	var base=CaveGen.new(start,1,size,f,0)
	var spento=CaveGen.new(start,1,size,f,0)
	verifica(spento.borghi.is_empty() and spento.scavi.all(func(c): return c.has("scala")) and base.path==spento.path and base.homes.size()==spento.homes.size() and base._ip==spento._ip,"modalità zero")
	for s in range(start,end+1):
		var g=CaveGen.new(s,1,size,f,-1)
		var count=0
		for v in g.borghi:
			tot[v.tipo]+=1
			tot[v.forma]+=1
			if v.forma=="attraversamento":
				verifica(v.sbocchi.size()==2 and v.sbocchi[0].distance_to(v.sbocchi[1])>=5.95,[s,"sbocchi"])
			if v.forma=="loggia":
				verifica(v.quota>4.7 and v.tipo=="hall" and v.vie.size()>=1,[s,"quota"])
			for t in v.vie:
				for j in range(ceili(t.l*2)+1):
					var d=minf(j*0.5,t.l)
					var q=t.a+t.b.z*d+Vector3.UP*t.dy*clampf((d-t.p)/(t.fine-t.p),0.0,1.0)
					for y in [0.52,1.44,1.78]:
						verifica(g.sdf(q+Vector3.UP*y)<-0.31,[s,count+1,"via",j,y])
					verifica(g.sdf(q-Vector3.UP*0.55)>0.0,[s,count+1,"pavimento",j])
			for id in v.transiti:
				var hh=g.homes[id]
				tot.transito+=hh.nz
				verifica(hh.passaggi.size()==hh.nz+1,[s,"porte"])
				for j in range(0,hh.nz*10+1):
					var q=hh.pos-hh.inv.inverse().z*j*Homes.M/10.0
					for y in [0.55,1.65]:
						verifica(g.sdf(q+Vector3.UP*y)<-0.32,[s,count+1,"varco",j,y])
			tot.nuclei+=int(v.posti==0)
			tot.camini+=int(v.luce>0)
			tot.fosse+=int(v.fossa)
			if v.fossa:
				var p=g.homes[v.ali[3]]
				verifica(p.doors.is_empty() and not p.boxes.any(func(box): return box[3]),[s,"scala residua"])
				for x in [-0.65,0.0,0.65]:
					for j in range(-4,17):
						var z=j*0.5
						var y=lerpf(-0.085,-3.0,clampf(z/6.4,0,1))
						var q=v.centro+v.base*(v.pendio+Vector3(x,y,z))
						verifica(g.sdf(q-Vector3.UP*0.18)>0.0,[s,"buco",x,z])
						for alt in [0.54,1.42,1.85]:
							verifica(g.sdf(q+Vector3.UP*alt)<-0.31,[s,"ostacolo",x,z,alt])
			if v.posti!=0:
				verifica(v.letti==v.posti and v.letti>=20 and v.letti<=100,[s,"posti",v])
				verifica(v.piazza!="",[s,"piazza"])
			var celle=0
			for i in v.ali:
				var h=g.homes[i]
				if not h.has("ingressi"): continue
				var raggiunte={}
				var b=h.inv.inverse()
				for x in h.ingressi:
					ingressi+=1
					raggiunte[Vector2i(x,0)]=true
					var zmax=h.rialzo*Homes.RUN+0.65
					for j in 10:
						var z=lerpf(-1.6,zmax,j/9.0)
						var y=-clampf(z/Homes.RUN,0,h.rialzo)*Homes.RISE
						var q=h.pos+b*Vector3(x*Homes.M,y,z)
						for height in [0.52,1.34,1.54]:
							verifica(g.sdf(q+Vector3.UP*height)<-0.31,[s,"ingresso",i,x,z,height])
				for j in h.up.size():
					for edge in h.passaggi:
						if raggiunte.has(edge[0]): raggiunte[edge[1]]=true
						if raggiunte.has(edge[1]): raggiunte[edge[0]]=true
				for edge in h.passaggi:
					if edge[1].y<0: continue
					for j in range(1,8):
						var q=h.pos+b*Homes.at(edge[0]).lerp(Homes.at(edge[1]),j/8.0)
						for alt in [0.49,1.30,1.54]:
							verifica(g.sdf(q+Vector3.UP*alt)<-0.31,[s,"transito",i,edge,j,alt])
				for c in h.up:
					var tag=h.stanze[c]
					if tag=="crollo":
						tot.crolli+=1
						continue
					stanze+=1
					celle+=int(tag=="cella")
					verifica(raggiunte.has(c),[s,"isolata",i,c])
					var q=h.pos+b*Homes.at(c)
					verifica(g.sdf(q+Vector3.UP*1.35)<-0.34 and g.sdf(q-Vector3.UP*0.1)>0,[s,"volume",i,c])
			verifica(celle==v.celle and celle<=5,[s,"celle",celle,v.celle])
			count+=1
		print("Seed ",s,"   siti ",count)
		if s==start:
			var copia=CaveGen.new(s,1,size,f,-1)
			verifica(g.borghi==copia.borghi and g.scavi==copia.scavi,"determinismo")
			verifica(g.path==base.path and g.exit_pos==base.exit_pos,"via invariata")
			for cfg in [Vector4i(100,0,20,20),Vector4i(0,100,100,100),Vector4i(0,0,20,100)]:
				var t=CaveGen.new(s,1,size,cfg,2)
				verifica(t.borghi.size()<=2 and (cfg.x+cfg.y>0 or t.borghi.is_empty()),"limite")
				for v in t.borghi:
					verifica((v.tipo=="hall" and cfg.x>0) or (v.tipo=="tunnel" and cfg.y>0),"selettore")
					verifica(v.posti==0 or v.posti==cfg.z,"popolazione")
	print("Risultati ",tot," stanze ",stanze," ingressi ",ingressi," FALLITI ",errori)
	quit(1 if errori else 0)
