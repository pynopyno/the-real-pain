extends RefCounted
## Una sola superficie per ala. La geometria si può produrre su un worker.
const Detriti=preload("res://scripts/bordi_detriti.gd")
const Mensole=preload("res://scripts/bordi_mensole.gd")
static var _shaders:={}

static func _aged(src:ShaderMaterial,wall:bool,offset:Vector3,strength:float)->ShaderMaterial:
	if not src or (wall and strength<=0.):return src
	var id_:=src.shader.get_instance_id()
	if not _shaders.has(id_):
		var code:=src.shader.code
		var token:="void fragment()"
		var pos:=code.rfind("}")
		var guard:="ALBEDO=base*dark*grain;" if wall else "EMISSION=ALBEDO*COLOR.a;"
		if pos<0 or not code.contains(token) or not code.contains(guard):
			push_warning("Materiale della casa non riconosciuto, mantengo l'originale.")
			return src
		var body:="if(ground<0. && dist<25.)affioramenti(ALBEDO,ROUGHNESS,lp,s.color,0.,0.,dist);" if wall else "if(COLOR.a<.5 && length(VERTEX)<25.)affioramenti(ALBEDO,ROUGHNESS,local,f.rgb,1.,layer,length(VERTEX));"
		code=code.insert(pos,body+"\n").replace(token,"#include \"res://shaders/bordi_muffa.gdshaderinc\"\n"+token)
		if not wall:code=code.replace("shader_type spatial;","shader_type spatial;\nrender_mode cull_disabled;")
		var sh:=Shader.new()
		sh.code=code
		_shaders[id_]=sh
	var mat:=ShaderMaterial.new()
	mat.shader=_shaders[id_]
	var params:=["ground","dark","cut","temple","seal_axis","seal","strata","relief"] if wall else ["rock","material_map","grain_map"]
	for key in params:
		var value=src.get_shader_parameter(key)
		if value!=null:mat.set_shader_parameter(key,value)
	mat.set_shader_parameter("impronta",offset)
	mat.set_shader_parameter("usura_casa",strength)
	return mat

static func build(seed_v:int,h:Dictionary,density:float,litter:=1.)->Array:
	if density<=0. or h.has("style"):return []
	var solo:=not h.has("stanze")
	var rooms:Dictionary=h.get("stanze",{})
	if solo:
		for c:Vector2i in h.up:rooms[c]="casa"
	if rooms.is_empty():return []
	var kit:=Kit.new()
	kit.mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	kit.mesh.set_smooth_group(-1)
	var opened:={}
	var replace:={}
	for pair in h.get("passaggi",[]):
		opened[[pair[0],pair[1]]]=true
		opened[[pair[1],pair[0]]]=true
	for c:Vector2i in rooms:
		var role:String=rooms[c]
		if role=="crollo":continue
		kit.rng.seed=hash([seed_v,h.seed,c,"usura_v3"])
		if kit.rng.randf()>density:continue
		var center:=Homes.at(c)
		var frames:=[]
		var first:=Vector2i.LEFT if kit.rng.randf()<.5 or role=="cura" else Vector2i.RIGHT
		for d:Vector2i in [Vector2i.DOWN,first,-first,Vector2i.UP]:
			if opened.has([c,c+d]) or rooms.get(c+d)=="crollo":continue
			var axis:=Vector3(d.x,0,-d.y)
			var depth:=_distance(h,center,axis)
			if depth==INF:continue
			kit.base=Transform3D(Basis(Vector3.UP.cross(-axis),Vector3.UP,-axis),center+axis*depth)
			frames.append(kit.base)
			if solo:
				# Sulle vecchie case lo scaffale in pietra è già costruito.
				# Aggiungiamo solo tessuti sopra il tavolo e mensole sopra i letti.
				var bed:=false
				var busy:=false
				for s in h.soft:
					var item:Vector3=s[1]-center
					if item.y<0. or item.y>2.65 or item.dot(axis)<.72 or item.dot(axis)>1.65 or absf(item.dot(kit.base.basis.x))>1.01:continue
					if s[0]=="furs":bed=true
					if s[0] in ["cauldron","fire","wares"]:busy=true
				if not busy and bed:kit.wall(role,0,d.x==0)
				elif not busy:kit.ruins()
			elif frames.size()<=3 and not (role=="dormitorio" and d.x!=0):
				kit.wall(role,frames.size()-1,d.x==0)
			elif role=="dormitorio":kit.ruins()
			if not solo and frames.size()==1 and role in ["casa","mensa","mercato","cura"]:
				var st:=kit.rng.state
				kit.cobwebs(role)
				kit.rng.state=st
		if not solo:
			for s in h.soft:
				var pos:Vector3=s[1]-center
				if s[0]=="furs" and absf(pos.z)<.33 and absf(pos.x)<1.40 and kit.rng.randf()<.76:
					kit.base=Transform3D(Basis(Vector3.UP,-signf(pos.x)*PI/2.),center+pos)
					kit.blanket(role)
			if role in ["mensa","mercato"]:
				for box:Array in h.boxes:
					var lo:Vector3=box[0]
					var hi:Vector3=box[1]
					if absf(hi.y-.815)>.004 or absf(hi.x-lo.x-.59)>.01:continue
					var mid:Vector3=(hi+lo)*.5-center
					if absf(mid.z)>1.34 or absf(mid.x)>1.30:continue
					kit.base=Transform3D(Basis(Vector3.UP,-signf(mid.x)*PI/2.),center+Vector3(mid.x,hi.y+.006,mid.z))
					kit.rng.seed=hash([h.seed,c,mid,"banco"])
					kit.counter(role,(hi.z-lo.z)*.5)
					replace[c]=true
		Detriti.scatter(kit,h,c,role,frames,litter*minf(1.,density))
	if kit.tris==0:return []
	kit.mesh.generate_normals()
	var soft:=[]
	if not replace.is_empty():soft=_remaining(h,replace)
	return [kit.mesh.commit_to_arrays(),soft]

# Ricostruisce solo le decorazioni morbide dell'ala. Gli arredi originali
# presupponevano sempre un tavolo lungo, anche sui banconi corti agli incroci.
static func _remaining(h:Dictionary,replace:Dictionary)->Array:
	var v:=PackedVector3Array()
	var n:=PackedVector3Array()
	var c:=PackedColorArray()
	var uv:=PackedVector2Array()
	var dummy:=Homes.Stone.new()
	for x in h.soft:
		if x[0] in ["rubble","shaft","gable","sill","arch"]:continue
		var p:Vector3=x[1]
		var cell:=Vector2i(roundi(p.x/Homes.M),floori(-p.z/Homes.M))
		if replace.has(cell) and x[0] in ["meal","wares"]:continue
		if replace.has(cell) and x[0]=="cloth" and absf(p.y-2.05)<.01:continue
		var j:=v.size()
		Homes._soft(x,Color.WHITE,dummy,v,n,c,CaveWorld._merge,Homes.GLOW[h.get("epoch",0)])
		var tag:=Vector2(0,{"furs":9,"cloth":4,"stools":1,"beam":1,"meal":8,"wares":3}.get(x[0],0))
		uv.resize(v.size())
		for t in range(j,v.size()):uv[t]=tag
	for a in range(0,v.size(),3):
		if n[a].length_squared()>.01:continue
		var face:=(v[a+2]-v[a]).cross(v[a+1]-v[a]).normalized()
		n[a]=face;n[a+1]=face;n[a+2]=face
	var arr:=[]
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=v
	arr[Mesh.ARRAY_NORMAL]=n
	arr[Mesh.ARRAY_COLOR]=c
	arr[Mesh.ARRAY_TEX_UV]=uv
	return arr

static func finish(h:Dictionary,root:Node3D,geom:Array,age:=1.)->Node3D:
	if not is_instance_valid(root) or geom.is_empty():return null
	var rng:=RandomNumberGenerator.new()
	rng.seed=h.seed
	var offset:=Vector3(rng.randf(),rng.randf(),rng.randf())*91.
	var strength:=clampf(age*(rng.randf_range(.94,1.04)+float(h.get("epoch",0))*.046),0.,1.5)
	var props:ShaderMaterial
	for obj in root.get_children():
		if not obj is MeshInstance3D:continue
		var src:=obj.material_override as ShaderMaterial
		if not src:continue
		if src.shader.code.contains("uniform float ground"):
			obj.material_override=_aged(src,true,offset,strength)
		elif src.shader.code.contains("surface_grain"):
			props=_aged(src,false,offset,strength)
			obj.material_override=props
			if not geom[1].is_empty():
				var remaining:=ArrayMesh.new()
				if not geom[1][0].is_empty():remaining.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,geom[1])
				obj.mesh=remaining
	if not props:
		var basic:=ShaderMaterial.new()
		basic.shader=preload("res://shaders/prop.gdshader")
		Patina.bank(basic)
		basic.set_shader_parameter("rock",preload("res://assets/strati/pietra.res"))
		props=_aged(basic,false,offset,strength)
	var m:=ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,geom[0])
	var node:=MeshInstance3D.new()
	node.name="BordiInterni"
	node.mesh=m
	node.material_override=props
	node.visibility_range_end=23.
	node.visibility_range_end_margin=2.
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)
	return node

static func prepara(g:CaveGen,i:int,density:float,litter:=1.)->Array:
	var h:Dictionary=g.homes[i]
	var geom:=build(g.seed_v,h,density,litter)
	return [h,geom] if not geom.is_empty() else []

static func mount(root:Node3D,dati:Array,age:=1.)->Node3D:
	if dati.is_empty():return null
	return finish(dati[0],root,dati[1],age)

static func _distance(h:Dictionary,o:Vector3,d:Vector3)->float:
	# Il muro condiviso può appartenere alla stanza adiacente.
	for block:Array in h.boxes:
		var lo:Vector3=block[0]
		var hi:Vector3=block[1]
		if lo.y>.01 or hi.y<2.39:continue
		var size:=hi-lo
		var side:=Vector3.UP.cross(d)
		if absf(side.dot(size))<2.65:continue
		var mid:=(hi+lo)*.5-o
		var depth:=mid.dot(d)-absf(d.dot(size))*.5
		if absf(mid.dot(side))<.2 and depth>1.28 and depth<1.78:return depth
	return INF

class Kit:
	const X:=Vector3.RIGHT
	const Y:=Vector3.UP
	const Z:=Vector3.BACK
	const IRON:=Color(.107,.102,.091)
	const RUST:=Color(.204,.088,.037)
	const WOOD:=Color(.179,.093,.041)
	const BONE:=Color(.48,.42,.312)
	const RED:=Color(.233,.036,.023)
	const TAUPE:=Color(.245,.211,.136)
	var base:Transform3D
	var rng:=RandomNumberGenerator.new()
	var mesh:=SurfaceTool.new()
	var tris:=0

	func tri(a:Vector3,b:Vector3,c:Vector3,col:Color,kind:int)->void:
		mesh.set_color(Color(col.r,col.g,col.b,0.))
		mesh.set_uv(Vector2(0,kind+1))
		mesh.add_vertex(base*a)
		mesh.add_vertex(base*b)
		mesh.add_vertex(base*c)
		tris+=1

	func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,col:Color,kind:int)->void:
		tri(a,b,c,col,kind)
		tri(a,c,d,col,kind)

	func tube(a:Vector3,b:Vector3,r:float,col:Color,kind:=Patina.IRON,segments:=6,r2:=-1.)->void:
		var dir:=a.direction_to(b)
		var u:=dir.cross(Y if absf(dir.y)<.9 else X).normalized()
		var v:=dir.cross(u)
		var last:=u
		if r2<0.:r2=r
		for j in range(1,segments+1):
			var t:=TAU*j/segments
			var next:=u*cos(t)+v*sin(t)
			var tone:=col.darkened(rng.randf()*.14)
			quad(a+last*r,b+last*r2,b+next*r2,a+next*r,tone,kind)
			tri(b,b+next*r2,b+last*r2,tone,kind)
			tri(a,a+last*r,a+next*r,tone,kind)
			last=next

	func slab(o:Vector3,s:Vector3,col:Color,kind:=Patina.OAK)->void:
		var a:=o-s*.5
		var b:=a+Y*s.y
		var c:=b+X*s.x
		var d:=c-Y*s.y
		var w:=Z*s.z
		quad(a+w,b+w,c+w,d+w,col,kind)
		quad(c+w,b+w,b,c,col,kind)
		quad(a+w,d+w,d,a,col,kind)
		quad(b+w,a+w,a,b,col,kind)
		quad(d+w,c+w,c,d,col,kind)
		quad(a,d,c,b,col,kind)

	func cable(a:Vector3,b:Vector3,drop:float,r:float,col:Color)->void:
		var prev:=a
		for i in range(1,11):
			var t:=i*.1
			var q:=a.lerp(b,t)-Y*drop*4.*t*(1.-t)+Z*sin(t*PI)*.072
			tube(prev,q,r,col,Patina.HIDE,5)
			prev=q

	func cloth(o:Vector3,w:float,h:float,col:Color,medical:=false)->void:
		# La coda lacerata è integrata nella stessa stoffa.
		var n:=18
		var slope:=rng.randf_range(-.107,.10)
		var fade:=rng.randf_range(.41,.70)
		var prev:=PackedVector3Array()
		for i in range(n+1):
			var t:=float(i)/n
			var plunge:=rng.randf_range(-.042,.046)
			var pts:=PackedVector3Array()
			for j in 9:
				var v:=float(j)/8.
				var wave:=sin(t*21.+1.9*v)
				var z:=wave*.046+v*v*.031+sin(t*7.-v*2.)*.032
				var sag:=.081*sin(t*PI)+slope*t*v
				var hem:=plunge if j==8 else 0.
				if j==8 and i%6==1:hem-=.116
				pts.append(o+X*w*((t-.5)*(1.+v*.20)+slope*v)-Y*(v*h+hem+sag)+Z*z)
			if i>0:
				for j in 8:
					if i%6==2 and j==7:continue
					var dye:=col.darkened(fade*pow(float(j)/8.,2))
					if not medical and (i in [2,3,16] or j in [0,6]):dye=dye.lerp(BONE,.31)
					if medical and ((i>=8 and i<=11 and j in [1,2,3,4,5]) or (i>=3 and i<=16 and j in [3,4])):dye=Color(.037,.135,.108)
					if medical and j>=6 and rng.randf()<.32:dye=dye.lerp(RED,.54)
					quad(prev[j],pts[j],pts[j+1],prev[j+1],dye,Patina.LINEN)
			prev=pts
		for s:float in [-.36,.36]:
			var peg:=o+X*w*s-Y*.021
			slab(peg+Z*.022,Vector3(.034,.083,.045),WOOD)

	func herbs(o:Vector3)->void:
		var end:=o-Y*rng.randf_range(.15,.23)
		tube(o,end,.006,TAUPE,Patina.LINEN,4)
		for j in 13:
			var d:=Vector3(cos(j*2.4),0,sin(j*2.4))
			var tip:=end-Y*rng.randf_range(.20,.41)+d*rng.randf_range(.076,.137)
			var tint:=Color(.168,.175,.057).darkened(rng.randf()*.59)
			tube(end,tip,.006,tint,Patina.FUR,3,.003)
			for k in 3:
				var p:=end.lerp(tip,.3+.2*k)
				var vein:=d.rotated(Y,2.4*k)
				var q:=p+vein*.081-Y*.135
				var m:=p.lerp(q,.47)
				var w:=vein.cross(Y)*.031
				quad(p,m+w,q,m-w,tint,Patina.FUR)
				quad(p,m-w,q,m+w,tint,Patina.FUR)
		tube(end-Y*.031,end-Y*.016,.024,TAUPE,Patina.LINEN)

	func beam(a:Vector3,b:Vector3,w:float,d:float,hue:Color,broken:=false)->void:
		var long:=(b-a).normalized()
		var up:=Z.cross(long).normalized()*w*.5
		var deep:=long.cross(up).normalized()*d*.5
		var edge:=[up+deep,-up+deep,-up-deep,up-deep]
		var col:=hue.lerp(TAUPE,rng.randf()*.17)
		var prev:=PackedVector3Array()
		for j in 6:
			var now:=PackedVector3Array()
			for i in 4:
				var p:Vector3=a.lerp(b,j*.2)+edge[i]*rng.randf_range(.93,1.05)
				p.y-=.019*sin(PI*j*.2)
				if j==5 and broken:p+=long*rng.randf_range(-.105,.056)
				now.append(p)
			if not prev.is_empty():
				for i in 4:
					quad(prev[i],now[i],now[(i+1)%4],prev[(i+1)%4],col.darkened(rng.randf()*.21),Patina.OAK)
			else:quad(now[0],now[1],now[2],now[3],col,Patina.OAK)
			prev=now
		quad(prev[3],prev[2],prev[1],prev[0],col,Patina.OAK)
		if broken:
			for i in 5:
				var c:=prev[i%4]
				var q:=prev[(i+1)%4]
				tri(c,q,c.lerp(q,rng.randf())+long*rng.randf_range(.039,.147),col,Patina.OAK)

	func ruins()->void:
		var a:=Vector3(-1.32,2.38,.074)
		var b:=Vector3(rng.randf_range(.38,1.12),rng.randf_range(2.15,2.38),.079)
		beam(a,b,.125,.139,WOOD.darkened(.3),true)
		var start:=a.lerp(b,.25)
		var end:=a.lerp(b,.81)
		cable(start,end,rng.randf_range(.29,.57),.013,TAUPE)
		if rng.randf()<.64:
			var p:=a.lerp(b,.49)
			beam(p,p-X*.19-Y*.44,.054,.072,WOOD,true)

	func blanket(role:String)->void:
		# Lino rovinato sul bordo interno del letto.
		var col:=TAUPE.lerp(Color(.062,.076,.057),rng.randf_range(.23,.94))
		if role=="cura":col=BONE.darkened(.19)
		var x0:=rng.randf_range(-.5,.4)
		var prev:=PackedVector3Array()
		var w:=rng.randf_range(.44,.81)
		for j in 18:
			var t:=float(j)/17.
			var x:=w*(t-.5)+x0
			var fray:=rng.randf_range(-.078,.065)
			var now:=PackedVector3Array()
			for i in 10:
				var v:=i/9.
				var wave:=.024*cos(t*26.+v*1.7)+.018*sin(t*16.+v*3.)
				var y:=.076+wave*.51+.014*sin(PI*v)
				var z:=-.24+v*.93
				if i>=5:
					var f:=(i-5.)/4.
					z=.345+.031*sin(PI*f)+wave
					y=.051-f*(.36+.043*sin(t*8.))+fray*f*f
				if i==4:z=.295
				now.append(Vector3(x+v*.08,y,z))
			if j:
				for i in 9:
					if i>=8 and j in [5,13,16]:continue
					var tone:=col.darkened(.04*i) if j not in [2,3,14] else col.lerp(Color(.138,.042,.022),.51)
					quad(prev[i],prev[i+1],now[i+1],now[i],tone,Patina.LINEN)
			prev=now

	func pan(o:Vector3,sz:float)->void:
		var p:=o-Y*sz+X*rng.randf_range(-.119,.09)
		var col:=IRON.lerp(RUST,rng.randf_range(.21,.64))
		tube(o,p,.0175,WOOD,Patina.OAK,6,.026)
		tube(o-Z*.094,o+Z*.019,.015,IRON)
		tube(p-Z*.028,p+Z*.025,sz*.49,col,Patina.IRON,16,sz*.55)
		tube(p+Z*.025,p+Z*.033,sz*.455,Color(.028,.024,.021),Patina.IRON,16)
		for sign_:float in [-1.,1.]:
			var q:=p+X*sign_*.022+Y*sz*.38
			tube(q,q+Z*.04,.009,TAUPE)

	func rack(p:Vector3,half:float,role:String)->void:
		Mensole.rack(self,p,half,role)

	func cobwebs(role:String)->void:
		var left:=-.56
		var y:=1.072
		if role=="casa":
			left=-.37
			y=1.176
			# Quel che rimane di un ripiano caduto. Il montante non è più a piombo.
			beam(Vector3(-.86,.94,.085),Vector3(-.21,.66,.095),.071,.153,WOOD.darkened(.24),true)
			beam(Vector3(-.91,.54,.049),Vector3(-.838,1.14,.046),.094,.07,WOOD.darkened(.19),true)
			tube(Vector3(-.91,.78,.09),Vector3(-.66,.787,.14),.025,RUST,Patina.IRON)
			cable(Vector3(-.8,.91,.086),Vector3(-.295,.73,.081),.41,.016,TAUPE)
		if role=="mercato":
			left=-1.05
			y=1.121
		if role=="cura":
			left=-.08
			y=1.197
		var a:=Vector3(left+.05,y+.081,.263)
		var u:=Vector3(left+.09,y-.317,.0)
		var v:=Vector3(left+.436,y-.021,.042)
		var old:=PackedVector3Array()
		for i in 8:
			var edge:=u.lerp(v,i/7.)
			edge.y-=.036*sin(PI*i/7.)
			var cur:=PackedVector3Array()
			for j in 6:
				var f:=j/5.
				var point:=a.lerp(edge,f)-Y*.051*sin(PI*f)
				cur.append(point)
				if j>0:
					var th:=Vector3(.0011,.0011,0.)
					quad(cur[j-1]-th,cur[j-1]+th,point+th,point-th,TAUPE,Patina.LINEN)
				if i and j>0 and rng.randf()<.71:
					var sag:=old[j].lerp(point,.5)-Y*.008
					var t:=Y*.0011
					quad(old[j]-t,old[j]+t,sag+t,sag-t,TAUPE,Patina.LINEN)
					quad(point-t,point+t,sag+t,sag-t,TAUPE,Patina.LINEN)
			old=cur

	func counter(role:String,span:float)->void:
		var ref:=base
		var pot:=Mensole.Shelf.new()
		pot.rng=rng
		var long:=span>.6
		var dir:=1. if rng.randf()<.5 else -1.
		var step:=rng.randf_range(.15,.43)
		# La fascia di legno intaccata resta contro la lastra portante.
		beam(Vector3(-span,-.067,.31),Vector3(span*.68,-.076,.308),.101,.043,WOOD,true)
		if long:
			beam(Vector3(span,-.056,.305),Vector3(span*.86,-.065,.317),.087,.045,WOOD,true)
			# Asse inclinata e appunti sparpagliati sul ripiano.
			for j in 3:
				base=ref*Transform3D(Basis(Y,step+j*.26),Vector3(-dir*.33,.004+j*.008,.061))
				Detriti._rag(self,.212,.176,BONE.darkened(rng.randf_range(.04,.31)),true)
			base=ref*Transform3D(Basis(Y,-.16),Vector3(-dir*.733,.0,-.071))
			if role=="mercato":pot.folio(self)
			else:pot.crock(self,.136,.092,TAUPE,false)
			for i in 3:
				base=ref*Transform3D(Basis(Y,rng.randf()),Vector3(dir*(.39+i*.179),0.,rng.randf_range(-.129,-.054)))
				if i==0:pot.jug(self,.088,.23,WOOD.lerp(BONE,.29))
				elif i==1:pot.phial(self,.048,.167,Color(.067,.093,.041),true)
				else:pot.crock(self,.081,.099,TAUPE,false)
			base=ref*Transform3D(Basis(Z,PI/2.),Vector3(dir*.64+.083,.059,.128))
			pot.phial(self,.055,.17,Color(.095,.076,.044),false)
			base=ref
			# Mozziconi spenti e cera colata, dal lato della parete.
			var o:=Vector3(-dir*.405,.002,-.176)
			for j in 3:
				var foot:=o+Vector3((j-1)*.063,.0,cos(j*3.)*.032)
				var tip:=foot+Y*(.162-.053*j)
				var wax:=BONE.lerp(TAUPE,rng.randf()*.51)
				tube(foot,foot+Y*.009,.046,wax,Patina.BONE,7,.035)
				tube(foot,tip,.027,wax,Patina.BONE,9,.022)
				tube(tip,tip+Y*.016+X*.003,.003,IRON.darkened(.73),Patina.HIDE,4)
				for k in 3:
					var d:=Vector3(cos(1.42*k),0.,sin(1.42*k))
					tube(tip+d*.021,tip+d*.026-Y*rng.randf_range(.017,.046),.004,wax,Patina.BONE,4,.006)
			if role=="mercato" and dir<0.:
				base=ref
				var pin:=Vector3(-.18,1.43,-.245)
				cloth(pin,.57,.684,Color(.114,.129,.072))
				tube(pin-X*.29,pin+X*.31,.018,WOOD,Patina.OAK,6)
				for s:float in [-1.,1.]:tube(pin+X*s*.26,pin+X*s*.26+Y*.26,.012,TAUPE,Patina.HIDE,5)
		base=ref*Transform3D(Basis(Y,rng.randf_range(-.31,.31)),Vector3(-.061,0.,-.06))
		if long:
			for j in rng.randi_range(1,3):
				pot.crock(self,.145,.05,BONE.lerp(WOOD,.47),true)
				base.origin+=Y*.039+ref.basis.x*.008
		else:
			pot.jug(self,.112,.257,Color(.225,.11,.056))
			base=ref*Transform3D(Basis.IDENTITY,Vector3(.158,0.,.094))
			pot.crock(self,.092,.068,BONE,false)
		for j in (20 if long else 8):
			base=ref*Transform3D(Basis(Y,rng.randf()*TAU),Vector3(rng.randf_range(-span+.07,span-.07),.002,rng.randf_range(.16,.244)))
			Detriti._chip(self,rng.randf_range(.021,.055),TAUPE.lerp(BONE,rng.randf()))
		base=ref

	func wall(role:String,idx:int,back:bool)->void:
		var y:=rng.randf_range(2.09,2.23)
		var a:=Vector3(rng.randf_range(-1.27,-1.03),y,.093)
		var b:=Vector3(rng.randf_range(.99,1.23),y+rng.randf_range(-.084,.091),.093)
		if idx>=2:
			if rng.randf()<.71:ruins()
			return
		var major:=idx==0
		if role=="cella":
			if not major:
				ruins()
				return
			var mark:=Vector3(-.69,1.41,.016)
			for j in rng.randi_range(13,23):
				var p:=mark+X*(.044*j+.088*(j/5))+Y*rng.randf_range(-.018,.028)
				if j%5==4:tube(p-X*.228-Y*.065,p+Y*.05,.009,Color(.038,.021,.009),Patina.BONE,4)
				else:tube(p-Y*.105,p+Y*rng.randf_range(.07,.13)+X*rng.randf_range(.02,.049),.0075,Color(.071,.032,.013),Patina.BONE,4)
			var q:=Vector3(.88,1.68,.04)
			slab(q,Vector3(.13,.21,.08),RUST.darkened(.26),Patina.IRON)
			for i in 9:
				var axis:=X if i%2==0 else Z
				var prev:=q+Y*.065+Z*.077
				for j in range(1,11):
					var tip:=q+Z*.077+Y*cos(TAU*j/10.)*.065+axis*sin(TAU*j/10.)*.043
					tube(prev,tip,.010,IRON.lerp(RUST,rng.randf()*.53),Patina.IRON,4)
					prev=tip
				q-=Y*.098
			return
		if role=="scuola" and major:
			var original:=base
			base=base*Transform3D(Basis(Z,-.085),Y*1.53)
			slab(Vector3(0,0,.055),Vector3(1.34,.76,.074),WOOD)
			slab(Vector3(0,0,.098),Vector3(1.24,.66,.021),Color(.035,.05,.046),Patina.IRON)
			beam(Vector3(-.70,-.34,.134),Vector3(.49,-.41,.143),.052,.065,WOOD,true)
			for j in 5:
				for i in rng.randi_range(2,7):
					var v:=Vector3(-.51+i*.134,.231-j*.086,.113)
					tube(v,v+X*rng.randf_range(.04,.119)+Y*rng.randf_range(-.02,.02),.005,TAUPE,Patina.BONE,3)
			base=original
			return
		if not major and rng.randf()<.49:
			ruins()
			return
		beam(a,b,.073,.106,WOOD,true)
		for t:float in [.14,.85]:
			var point:=a.lerp(b,t)
			slab(point-Z*.047,Vector3(.099,.205,.098),IRON,Patina.IRON)
			tube(point-Z*.08,point+Z*.083,.018,RUST)
		var bar:=a.lerp(b,.5)+Z*.057
		if major:
			match role:
				"cura":
					rack(Vector3(.449,1.265,.14),.583,role)
					rack(Vector3(.396,1.717,.14),.661,role)
					cloth(bar-X*.69+Z*.043,.599,.995,BONE,true)
					return
				"mensa":
					pan(bar-X*.041+Z*.013,.306)
					pan(bar+X*.634+Z*.052,.229)
					cable(bar+X*.207,bar+X*.349,.205,.012,TAUPE)
					rack(Vector3(.228,1.143,.14),.836,role)
					herbs(bar-X*.852)
					herbs(bar-X*.671+Z*.062-Y*.046)
					cloth(bar-X*.524,.258,.488,TAUPE)
					return
				"mercato":
					rack(Vector3(-.126,1.191,.14),1.016,role)
					rack(Vector3(-.484,1.664,.14),.608,role)
					herbs(bar+X*.435+Z*.055)
					herbs(bar+X*.636+Z*.098)
					cable(bar+X*.196,bar+X*.895,.482,.017,TAUPE)
					return
				"casa":
					rack(Vector3(.351,1.24,.14),.734,role)
					cloth(bar-X*.65+Z*.053,.592,.769,TAUPE)
					herbs(bar+X*.565)
					return
		var short:=role=="dormitorio" or (role=="mercato" and not back)
		var n:=rng.randi_range(1,3)
		for j in n:
			var p:=bar+X*((j+.5)/n*1.65-.825)+Z*.048
			var drop:=rng.randf_range(.24,.43) if short else rng.randf_range(.41,.91)
			if role in ["mensa","mercato","casa"] and rng.randf()<.53:herbs(p)
			elif j==n-1 and rng.randf()<.48:
				for k in rng.randi_range(2,4):
					var off:=X*(k*.026-.234)
					cable(p+off,p+off+X*.338,rng.randf_range(.23,drop+.08),.011,TAUPE)
			else:
				var dye:=TAUPE.lerp(Color(.063,.074,.067),rng.randf())
				if rng.randf()<.39:dye=Color(.184,.088,.048)
				cloth(p,rng.randf_range(.34,.48),drop,dye)
