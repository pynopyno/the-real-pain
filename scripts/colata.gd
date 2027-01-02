extends "res://scripts/bordi.gd"
## La crosta nel materiale copre anche pietre e macigni secondari (UV.y).
## Qui si definiscono solo i profili dei cumuli, gli appigli e i frammenti.
const LIMITE:=2.25
const BUDGET:=248
var carico:=1.
var ferro:=1.
var ingombri:={}
var budget:=BUDGET

class Tasca extends Field:
	var lim:=BUDGET
	var boxes:Dictionary
	var metallo:=1.
	var anchor:=PackedVector3Array()
	var max_height:=0.
	var sources:={}

	# Conteggio per metro cubo dai buffer REALI di Bordi. Un frammento di
	# ferro o un masso pesano piu' della ghiaia, il muschio non fa massa.
	func collect(old:Dictionary)->void:
		for i:int in old:
			if i>=40 or i==7:continue
			var data:PackedFloat32Array=old[i]
			for j in range(0,data.size(),16):
				var pos:=Vector3(data[j+3],data[j+7],data[j+11])
				var at:=Vector3i(pos.floor())
				var weight:Vector3=sources.get(at,Vector3.ZERO)
				if i<4:weight.x+=.66 if i==0 else .058
				elif i<10:weight.y+=.21 if i==8 else .045
				else:weight.z+=.51 if i>=16 else .16
				sources[at]=weight

	func taste(p:Vector3)->Vector3:
		var grid:=p-Vector3.ONE*.5
		var a:=Vector3i(grid.floor())
		var tr:=grid-Vector3(a)
		var acc:=Vector3.ZERO
		for j in 8:
			var v:=Vector3i(j&1,(j>>1)&1,(j>>2)&1)
			var q:Vector3=sources.get(a+v,Vector3.ZERO)
			if q.is_zero_approx():continue
			var weight:=Vector3.ONE-(tr-Vector3(v)).abs()
			acc+=q.min(Vector3.ONE*3.)*weight.x*weight.y*weight.z
		return acc

	func tone(bright:float=1.)->Color:
		var white:=Color.WHITE.lerp(Color(.87,.75,.56),rng.randf())*bright*rng.randf_range(.66,1.31)
		return Color(white.r,white.g,white.b,1.)

	func put(id:int,p:Vector3,b:Basis,col:Color)->void:
		if total>=lim:return
		if not groups.has(id):groups[id]=[]
		groups[id].append([Transform3D(b,p),col])
		total+=1

	func forbidden(p:Vector3,radius:float)->bool:
		if blocked(p,radius):return true
		var point:=org+p
		if g.statue_near(point,radius+.45) or g.off_top(point)<3.2 or g.off_fin(point)<3.2:return true
		for thing in interact:
			if thing.kind!="heap":continue
			for part:Vector3 in thing.get("pts",[]):
				if point.distance_squared_to(part)<pow(radius+.42,2.):return true
		return false

	func hang(p:Vector3,face:Vector3,wet:float,loose:bool)->void:
		if too_close(p,anchor,1.12) or forbidden(p,.34):return
		var forward:=Vector3(face.x,0.,face.z).normalized()
		if forward.is_zero_approx():return
		var id:=rng.randi_range(58,63)
		if wet>.65 and rng.randf()<.5:id=61
		if loose and id==62:id=60
		var s:=rng.randf_range(.67,1.26)*(.63 if loose else 1.)
		var h:float=-boxes[id].position.y*s
		# La roccia esatta da cui pende viene dalla faccia visibile. Sotto,
		# due prove di luce evitano corde troppo lunghe o annegate nella pietra.
		for u:float in [.39,.94]:
			var test:=p+forward*(.22*s)-U*h*u
			if g.bare(org+test)>.045 or blocked(test,.24):return
		var tangent:=U.cross(forward)
		var rot:=Basis(tangent,U,forward)*Basis(U,rng.randf_range(-.21,.21))
		put(id,p-face*.018,rot*Basis.from_scale(Vector3(s*rng.randf_range(.81,1.24),s,s)),tone(1.05))
		anchor.append(p)

	# Il limite include i vertici estremi dei ferri inclinati e le pieghe dei sacchi.
	func surface(id:int,base:Vector3,axis:Vector3,lift:float,s:float,tilt:float,ceiling:float,tint:Color,yaw:=INF)->void:
		var b:=CaveWorld._upright(axis,rng.randf()*TAU if yaw==INF else yaw)*Basis(Vector3.RIGHT,tilt)*Basis.from_scale(Vector3.ONE*s)
		var box:AABB=Transform3D(b,Vector3.ZERO)*boxes[id]
		var y:=minf(lift,ceiling-box.end.y)
		if y+box.end.y<.024:return
		put(id,base+U*y,b,tint)
		max_height=maxf(max_height,y+box.end.y)

	func pile(p:Vector3,normal:Vector3,bulk:float)->void:
		if too_close(p,heap_pos,2.38) or forbidden(p,.55):return
		var out:=Vector3(normal.x,0.,normal.z).normalized()
		if out.is_zero_approx() or gr.at(p+out*.59,.84).is_empty():return
		var side:=out.cross(U)
		var w:=rng.randf_range(1.55,2.93)
		var d:=rng.randf_range(1.48,2.02)
		var height:=minf(1.92,bulk*rng.randf_range(.55,1.36))
		var ceiling:=p.y+LIMITE
		var count:=0
		var rust:=rng.randf()<.51*metallo
		var bias:=rng.randf_range(-.33,.33)
		var drift:=rng.randf_range(-.16,.16)
		# Dorsale e falda discendente lungo il verso di massima pendenza.
		# Ogni colonna ricalca la mesh, anche quando il blocco taglia un mucchio.
		var slices:=ceili(w/.58)
		for a in range(2*slices+1):
			if total>=lim-2:return
			var x:=(1 if a%2 else -1)*ceili(a*.5)/float(slices)+rng.randf_range(-.067,.067)
			for j in 4:
				var z:=j*.32+rng.randf_range(-.10,.10)
				var fall:=1.-pow(absf(x),1.65)-pow(maxf(0.,z+drift*x),1.09)
				if fall<-.11:continue
				var sample:=gr.at(p+side*(x*w+bias*z)+out*(z*d-.08),1.32)
				if sample.is_empty():continue
				var q:Vector3=sample[0]
				var n:Vector3=sample[1]
				var available:=minf(LIMITE,ceiling-q.y)
				if available<.19:continue
				var h:=clampf(height*fall+rng.randf_range(-.134,.136),.065,available-.06)
				var width:=minf(1.68,(.86+.62*maxf(0.,fall))*rng.randf_range(.92,1.16))
				if forbidden(q,width*.50):continue
				var lip:=gr.at(q+out*.56,1.3)
				if lip.is_empty() or forbidden(lip[0],.22):h=minf(h,.27)
				if g.bare(org+q+U*(h+.13))>-.04:continue
				var dir:=Basis(U,rng.randf()*TAU)
				var id:=40+rng.randi()%2
				# La base affonda nel pendio. Non si aggiungono corpi solidi.
				var sink:=.06+width*sqrt(maxf(0.,1.-n.y*n.y))*.42
				var layers:=ceili((h+sink)/.67)
				if total+layers>=lim:return
				var dz:=(h+sink)/layers
				for layer in layers:
					var rad:=width*(1.-.33*layer/layers)
					var b:=dir*Basis(U,2.4*layer)*Basis.from_scale(Vector3(rad,(dz+.15)/.45,rad*rng.randf_range(.88,1.06)))
					put(id,q+U*(dz*layer-sink-.15),b,tone(1.18))
				max_height=maxf(max_height,h)
				if count==0:heap_pos.append(p)
				count+=1
				var stick:=rust and h>.38 and available>h+.12 and (count>=4 or rng.randf()<.24)
				if stick:
					var pick:=rng.randi_range(64,66)
					surface(pick,q,U,h*.69-.10,rng.randf_range(.83,1.19),rng.randf_range(-.34,.4),available,tone(1.24),atan2(out.x,out.z)+rng.randf_range(-1.,1.))
					rust=false
				elif rng.randf()<.84:
					# Due terzi sono grumi e lembi appena riconoscibili.
					var obj:=rng.randi_range(42,43)
					var choice:=rng.randf()
					if choice<.237:obj=rng.randi_range(45,50)
					elif choice<.432:obj=rng.randi_range(51,57)
					var sc:=rng.randf_range(.76,1.27)
					var axis:=U.lerp(n,.42).normalized()
					var offset:=out*width*rng.randf_range(.04,.17)
					surface(obj,q+offset,axis,h*rng.randf_range(.88,.98)-.043,sc,rng.randf_range(-.57,.57),available,tone(1.56))
		if count==0:return
		for j in 15:
			if total>=lim:break
			var t:=gr.at(p+side*rng.randf_range(-w*1.35,w*1.35)+out*rng.randf_range(.88,2.46),1.65)
			if t.is_empty() or forbidden(t[0],.26):continue
			var id:=44 if rng.randf()<.8 else (54 if j%2==0 else 56)
			surface(id,t[0],t[1],-.008,rng.randf_range(.73,1.51),.0,LIMITE,tone())

func scatter(g:CaveGen,k:Vector3i,r:Dictionary)->Dictionary:
	var groups:=super.scatter(g,k,r)
	if carico<=0. or densita<=0. or r.empty:return groups
	# I vecchi ripetitori di tubi ed elettrodomestici lasciano posto ai nuovi
	# frammenti. Digs e il resto degli oggetti di gioco sono indipendenti.
	var extra:=strato(g,k,r,groups,true)
	if carico>.35:
		for id in range(16,21):groups.erase(id)
	if not extra.is_empty():groups.merge(extra.groups)
	return groups

func strato(g:CaveGen,k:Vector3i,r:Dictionary,existing:Dictionary,paint:=false)->Dictionary:
	if carico<=0. or densita<=0. or r.empty:return {}
	var f:=Tasca.new()
	f.collect(existing)
	f.boxes=ingombri
	f.lim=budget
	f.metallo=ferro
	f.g=g
	f.org=Vector3(k)*CaveGen.CELL
	f.ways=piste.get(k,[])
	f.things=cose.get(k,[])
	f.interact=r.digs
	f.mouths=g.coves.filter(func(c):return c.box.grow(5.).intersects(AABB(f.org,Vector3.ONE*16.)))
	f.rng.seed=hash([g.level,g.seed_v,k,"deposito_04"])
	var v:PackedVector3Array=r.arr[Mesh.ARRAY_VERTEX]
	var uv:PackedVector2Array=r.arr[Mesh.ARRAY_TEX_UV]
	var ns:PackedVector3Array=r.arr[Mesh.ARRAY_NORMAL]
	var ind:PackedInt32Array=r.arr[Mesh.ARRAY_INDEX]
	var tint:PackedColorArray=r.arr[Mesh.ARRAY_COLOR]
	var tri:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var front:=[]
	var lips:=[]
	var density:=minf(1.44,carico*densita)
	# Il canale secondario sporca visivamente i piedi delle stesse rocce.
	# Il contributo svanisce al bordo del blocco per non mostrare cuciture.
	if paint and not f.sources.is_empty() and r.arr[Mesh.ARRAY_TEX_UV2]==null:
		var film:=PackedVector2Array()
		film.resize(v.size())
		for i in v.size():
			if uv[i].y>.5:break
			if ns[i].y<.12 or uv[i].x>.18:continue
			var edge:=v[i].min(Vector3.ONE*16.-v[i]).min_axis_index()
			var fade:=smoothstep(.0,.78,minf(v[i][edge],16.-v[i][edge]))
			if fade<=0.:continue
			var near:=f.taste(v[i])
			film[i]=Vector2(fade*clampf(near.x+.3*near.y+1.4*near.z,0.,1.),0.)
		r.arr[Mesh.ARRAY_TEX_UV2]=film
	for j in range(0,ind.size(),3):
		var a:=ind[j]
		var b:=ind[j+1]
		var c:=ind[j+2]
		if maxf(uv[a].x,maxf(uv[b].x,uv[c].x))>.18:continue
		var loose:=uv[a].y>.5
		var cross:=(v[c]-v[a]).cross(v[b]-v[a])
		var area:=cross.length()*.5
		if area<.0005:continue
		var face:=cross.normalized()
		if not loose and face.y>=.62:
			tri.append(v[a]);tri.append(v[b]);tri.append(v[c])
			for t in 3:normals.append(face)
			if f.rng.randf()>density*area*2.85:continue
			var y:=face.y*.6+(ns[a].y+ns[b].y+ns[c].y)*.1333
			if face.y<.64 or y>.995:continue
			var p:=(v[a]+v[b]+v[c])/3.
			var wave:=g._n3.get_noise_3dv((p+f.org)*1.8+Vector3(-97,-18,42))
			var local:=f.taste(p)
			var density_here:=minf(1.8,local.x*.73+local.z*1.1+minf(local.y*.48,.30))
			if density_here<.105:continue
			var strength:=clampf(.31+.69*density_here+wave*.44,.2,1.52)
			front.append([density_here+wave*.32+f.rng.randf()*.31+(1.-y)*.3,p,face,strength])
		elif face.y<.45 and face.y>-.91 and area>.006 and f.rng.randf()<density*area*(.26 if loose else .205):
			var p:=(v[a]+v[b]+v[c])/3.
			lips.append([f.rng.randf()+maxf(0.,-face.y)*.45,p,face,tint[a].a,loose])
	if front.is_empty() and lips.is_empty():return {}
	lips.sort_custom(func(a,b):return a[0]>b[0])
	var nmax:=ceili(21*density)
	for s in lips:
		if f.anchor.size()>=nmax:break
		f.hang(s[1],s[2],s[3],s[4])
	if not front.is_empty():
		f.gr=CaveWorld.Ground.new(tri,normals)
		front.sort_custom(func(a,b):return a[0]>b[0])
		var tests:=0
		for s in front:
			if f.total>=budget-3 or f.heap_pos.size()>=ceili(4.5*density) or tests>=64:break
			tests+=1
			f.pile(s[1],s[2],s[3])
	return {"groups":impacca(f.groups),"n":f.total,"massimo":f.max_height,"mucchi":f.heap_pos,"appesi":f.anchor}
