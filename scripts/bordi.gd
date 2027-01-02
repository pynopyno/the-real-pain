extends RefCounted
## Finitura puramente visiva. Una istanza per generatore, inizializzata prima dei worker.
## Lo stesso seed dà le stesse pose anche dopo uno scaricamento / ricaricamento.
var piste:={}
var densita:=1.
var verde:=1.
var rottami:=1.
var discariche:=1.
var hanging:=1.30
var sale:={}
var cose:={}      ## cella -> [[punto, raggio]]: cio' che si usa o si deve vedere
const MAX_COUNT:=1650
const U:=Vector3.UP

func _init(g:CaveGen,amount:=1.,plants:=1.,junk:=1.,landfills:=1.) -> void:
	densita=clampf(amount,0.,1.5)
	verde=clampf(plants,0.,1.5)
	rottami=clampf(junk,0.,1.5)
	if densita==0.: return
	discariche=clampf(landfills,0.,1.5)
	for c in g.caches:_cosa(c.pos,1.)
	for c in g.vaults:_cosa(c.pos,1.6)
	for c in g.traps:_cosa(c.pos,1.5)
	for c in g.rests:_cosa(c.pos,2.)
	for c in g.liquids:_cosa(c.pos,1.2)
	for lista in [g.piles,g.pools,g.altars,g.braziers,g.tops,g.fins]:
		for q in lista:_cosa(q,1.3)
	for i in g.halls.size():
		var h:Dictionary=g.halls[i]
		if h.r<16. or h.lake or i<g.tops.size() or h.band==g.halls[-1].band:continue
		if (hash([g.seed_v,i,"ferro"])%1000)>=discariche*650.:continue
		var rad:float=h.r*1.52
		var lo:=CaveGen.cell(h.pos-Vector3(rad,rad,rad))
		var hi:=CaveGen.cell(h.pos+Vector3(rad,2.,rad))
		for x in range(lo.x,hi.x+1):
			for y in range(lo.y,hi.y+1):
				for z in range(lo.z,hi.z+1):
					var cell:=Vector3i(x,y,z)
					if not sale.has(cell):sale[cell]=[]
					sale[cell].append(i)
	# Segmenti veri, anche quando i funghi distano sette metri fra loro.
	for link in g.links:
		var pts:PackedVector3Array=link.pts
		for i in range(1,pts.size()):
			var a:=pts[i-1]
			var b:=pts[i]
			var lo:=CaveGen.cell(a.min(b)-Vector3(3,5,3))
			var hi:=CaveGen.cell(a.max(b)+Vector3(3,3,3))
			for x in range(lo.x,hi.x+1):
				for y in range(lo.y,hi.y+1):
					for z in range(lo.z,hi.z+1):
						var key:=Vector3i(x,y,z)
						if not piste.has(key):piste[key]=[]
						piste[key].append([a,b])

func _cosa(p:Vector3,r:float) -> void:
	var lo:=CaveGen.cell(p-Vector3.ONE*3.)
	var hi:=CaveGen.cell(p+Vector3.ONE*3.)
	for x in range(lo.x,hi.x+1):
		for y in range(lo.y,hi.y+1):
			for z in range(lo.z,hi.z+1):
				var k:=Vector3i(x,y,z)
				if not cose.has(k):cose[k]=[]
				cose[k].append([p,r])

class Field:
	var things:Array
	var g:CaveGen
	var org:Vector3
	var mouths:Array
	var ways:Array
	var interact:Array
	var rng:=RandomNumberGenerator.new()
	var groups:={}
	var total:=0
	var gr:CaveWorld.Ground
	var heap_pos:=PackedVector3Array()
	var plant_pos:=PackedVector3Array()
	var stone_pos:=PackedVector3Array()

	func blocked(local:Vector3,margin:float) -> bool:
		var p:=org+local
		for pair in ways:
			var q:=Geometry3D.get_closest_point_to_segment(p,pair[0],pair[1])
			if absf(p.y-q.y)<4.5 and Vector2(q.x-p.x,q.z-p.z).length_squared()<pow(1.14+margin,2):return true
		if g.home_near(p,1.05+margin) or g.gate_near(p,1.65+margin) or CaveWorld._su_pendio(g,p)!=INF: return true
		if not mouths.is_empty() and CaveGen.Insenature.at_mouth(mouths,p,2.85+margin):return true
		for t in things:
			if p.distance_squared_to(t[0])<pow(t[1]+margin*.8,2):return true
		for item in interact:
			if p.distance_squared_to(item.pos)<pow(item.get("pr",.25)+.19+margin,2):return true
		if g.water_at(p).x>.025:return true
		return false

	func too_close(p:Vector3,others:PackedVector3Array,r:float) -> bool:
		for q in others:
			if p.distance_squared_to(q)<r*r:return true
		return false

	func disk(r:float) -> Vector3:
		return Vector3.RIGHT.rotated(U,rng.randf()*TAU)*r*sqrt(rng.randf())

	func stamp(id:int,p:Vector3,axis:Vector3,size:Vector3,col:Color,tilt:=0.) -> void:
		if total>=MAX_COUNT:return
		var b:=CaveWorld._upright(axis,rng.randf()*TAU)*Basis(Vector3.RIGHT,tilt)*Basis.from_scale(size)
		if not groups.has(id):groups[id]=[]
		groups[id].append([Transform3D(b,p),Color(col.r,col.g,col.b,1.)])
		total+=1

	func gravel(p:Vector3,n:Vector3,tint:Color,scale:float,black:=false) -> void:
		var gray:=Color(.172,.159,.138).lerp(tint,.21)
		if black: gray=Color(.078,.074,.068)
		gray=gray.lerp(Color(.115,.12,.124),rng.randf()*.64)*rng.randf_range(.52,1.37)
		var k:=0 if scale>.225 else rng.randi_range(1,3)
		var h:=rng.randf_range(.37,.91)
		stamp(k,p+n*scale*h*.23,n,Vector3(1.,h,rng.randf_range(.54,1.11))*scale,gray,rng.randf_range(-.24,.24))

	func scree(p:Vector3,n:Vector3,c:Color) -> void:
		if too_close(p,stone_pos,.57) or blocked(p,.24):return
		stone_pos.append(p)
		var r:=rng.randf_range(.12,.42)
		gravel(p,n,c,r)
		for j in rng.randi_range(11,26):
			var q:=gr.at(p+disk(.86),.68)
			if q.is_empty():continue
			var sz:=rng.randf_range(.018,.056)+pow(rng.randf(),4.)*r*.68
			if not blocked(q[0],sz): gravel(q[0],q[1],c,sz)

	func flora(p:Vector3,n:Vector3,lush:float) -> void:
		if too_close(p,plant_pos,.71) or too_close(p,heap_pos,.92) or blocked(p,.38):return
		plant_pos.append(p)
		var accent:=rng.randf_range(.75,1.2)
		for j in rng.randi_range(9,18):
			var q:Array=[p,n] if j==0 else gr.at(p+disk(.84),.61)
			if q.is_empty() or blocked(q[0],.22): continue
			var s:=rng.randf_range(.57,1.31)
			var pos:Vector3=q[0]
			var norm:Vector3=q[1]
			var tone:=Color(1.,1.,1.)*rng.randf_range(.54,1.06)
			stamp(7,pos-norm*.009,norm,Vector3(1.,.86,.77)*s,tone)
			if j<3 and lush>.4:
				stamp(8 if j==0 else 4,pos,U.lerp(norm,.31).normalized(),Vector3.ONE*s*accent*1.21,tone)
			elif j<11:
				stamp(5 if rng.randf()<.75 else 6,pos,U.lerp(norm,.38).normalized(),Vector3.ONE*s*accent,tone)

	func heap(p:Vector3,n:Vector3,bulk:float) -> void:
		if too_close(p,heap_pos,1.87) or blocked(p,.78):return
		# Scarta terrazze senza un vero piede. Un pendio isolato sulla parete
		# potrebbe altrimenti ricevere scarti a diversi metri da terra.
		var slope:=Vector3(n.x,0,n.z).normalized()
		if slope.is_zero_approx():return
		if gr.at(p+slope*.79,1.).is_empty():return
		# La parte alta si incastra nel versante. Ogni colonna riparte da
		# un contatto reale sul triangolo, anche sui bordi dei blocchi.
		heap_pos.append(p)
		# ogni mucchio ha i suoi pezzi, o si somigliano tutti
		var grossi:=[rng.randi_range(16,20),rng.randi_range(16,20)]
		var piccoli:=[rng.randi_range(10,15),rng.randi_range(10,15),rng.randi_range(10,15)]
		var lateral:=slope.cross(U)
		var wide:=rng.randf_range(1.34,2.04)*bulk
		var height:=rng.randf_range(.34,.62)*bulk
		var scrap_tint:=Color(.14,.125,.11)
		for j in 64:
			var off:=disk(1.)
			var q:=gr.at(p+(lateral*off.x*wide+slope*(off.z*1.17+.12)*bulk),1.16)
			if q.is_empty():continue
			var pos:Vector3=q[0]
			var norm:Vector3=q[1]
			var cap:=maxf(0.,1.-off.length_squared())
			var sz:=rng.randf_range(.125,.24)*bulk*(.49+.66*cap)
			if blocked(pos,sz+.07):continue
			var y:=maxf(.0,height*cap-sz*.49)
			if j%2==0:gravel(pos,norm,scrap_tint,sz,true)
			if y>.09:
				stamp(1,pos+U*y*.35,U,Vector3(sz*1.35,y*.85,sz),Color(.055,.049,.043))
			var tip:=pos+U*y
			gravel(tip-U*.042,norm,scrap_tint,sz*.60,true)
			var tone:=Color.WHITE*rng.randf_range(.71,1.47)
			if j%2==0 and not blocked(pos,.62):
				var s:=rng.randf_range(.62,1.17)*bulk
				stamp(grossi[rng.randi()%2],tip+norm*.016,norm,Vector3.ONE*s,tone,rng.randf_range(-.84,.93))
			else:
				stamp(piccoli[rng.randi()%3],tip+norm*.037,norm,Vector3.ONE*rng.randf_range(.79,1.44),tone,rng.randf_range(-.32,.32))
		for j in 18:
			var q:=gr.at(p+disk(wide*1.33),.74)
			if q.is_empty() or blocked(q[0],.20):continue
			if j%2:gravel(q[0],q[1],scrap_tint,rng.randf_range(.035,.123),true)
			else:stamp(piccoli[rng.randi()%3],q[0],q[1],Vector3.ONE*rng.randf_range(.74,1.33),Color.WHITE*.85)

func scatter(g:CaveGen,k:Vector3i,r:Dictionary) -> Dictionary:
	if densita<=0. or r.empty:return {}
	var f:=Field.new()
	f.g=g
	f.org=Vector3(k)*CaveGen.CELL
	f.ways=piste.get(k,[])
	f.interact=r.digs
	f.things=cose.get(k,[])
	f.mouths=g.coves.filter(func(c):return c.box.grow(5.).intersects(AABB(f.org,Vector3.ONE*16.)))
	f.rng.seed=hash([g.level,g.seed_v,k,"bordi_01"])
	var v:PackedVector3Array=r.arr[Mesh.ARRAY_VERTEX]
	var colors:PackedColorArray=r.arr[Mesh.ARRAY_COLOR]
	var ns:PackedVector3Array=r.arr[Mesh.ARRAY_NORMAL]
	var uv:PackedVector2Array=r.arr[Mesh.ARRAY_TEX_UV]
	var ind:PackedInt32Array=r.arr[Mesh.ARRAY_INDEX]
	var tri:=PackedVector3Array()
	var norm:=PackedVector3Array()
	var sites:=[]
	var junk:=[]
	var sides:=[]
	var halls:Array=sale.get(k,[])
	for i in range(0,ind.size(),3):
		var a:=ind[i]
		var b:=ind[i+1]
		var c:=ind[i+2]
		if uv[a].y>.5:break
		if maxf(uv[a].x,maxf(uv[b].x,uv[c].x))>.30:continue
		var d:=v[b]-v[a]
		var e:=v[c]-v[a]
		var nn:=e.cross(d)
		var area:=nn.length()*.5
		if area<.0005:continue
		nn=nn.normalized()
		if nn.y<.62:continue
		tri.append(v[a]);tri.append(v[b]);tri.append(v[c])
		for j in 3:norm.append(nn)
		var smooth_n:=(ns[a]+ns[b]+ns[c]).normalized()
		# Le normali convergenti individuano le tasche concave. Si escludono
		# sia i pavimenti piatti sia i tratti di parete senza appoggio.
		var bend:=maxf(d.normalized().dot(ns[a]-ns[b]),e.normalized().dot(ns[a]-ns[c]))
		var slope:=smooth_n.y*.61+nn.y*.39
		if not halls.is_empty() and nn.y>.67 and rottami>0.:
			var center:Vector3=(v[a]+v[b]+v[c])/3.
			var world:=center+f.org
			for id in halls:
				var h:Dictionary=g.halls[id]
				var off:Vector3=world-h.pos
				var frac:float=Vector2(off.x,off.z).length()/h.r
				if frac<.70 or frac>1.28 or absf(world.y-h.floor)>3.15:continue
				var wave:=g._n2.get_noise_3dv(world*.53+Vector3(43,14,-3))
				if wave<-.18:continue
				if hash([k,i,id,g.seed_v])%1000 < area*densita*rottami*discariche*660.:
					if slope>.975:nn=nn.lerp(Vector3(-off.x,.0,-off.z).normalized(),.026).normalized()
					sides.append([center,nn,1.35+.30*wave])
				break
		var edge:=clampf(1.-smoothstep(.76,.985,slope)+.83*maxf(0.,bend),0.,1.)
		if edge<.135 or f.rng.randf()>minf(1.,area*3.1*edge*densita):continue
		var u:=sqrt(f.rng.randf())
		var p:=v[a].lerp(v[b].lerp(v[c],f.rng.randf()),u)
		var wp:=f.org+p
		var patch:=g._n2.get_noise_3dv(wp*1.22+Vector3(0,14,32))
		var lush:=clampf(.36+patch*.82+colors[a].a*.43+CaveWorld.green(g,wp)*.29,0.,1.)
		var soil:=g._n3.get_noise_3dv(wp*2.75+Vector3(-420,66,-210))
		var chance:=f.rng.randf()
		sites.append([p,nn,colors[a],lush,chance])
		if edge>.33 and nn.y>.68 and soil>-.26 and f.rng.randf()<rottami*densita*(.153+.40*soil+.05*bend):
			junk.append([p,nn,f.rng.randf_range(.81,1.21)])
	if sites.is_empty() and sides.is_empty():return {}
	f.gr=CaveWorld.Ground.new(tri,norm)
	if not sides.is_empty():
		# La chiazza cambia con la posizione, con il centro della sala sempre escluso.
		sides.sort_custom(func(u,vv):return u[2]>vv[2])
		for item in sides:
			if f.heap_pos.size()>=2:break
			f.heap(item[0],item[1],item[2])
	for item in junk:
		if f.heap_pos.size()>=2:break
		f.heap(item[0],item[1],item[2])
	for item in sites:
		if f.total>1240 or f.plant_pos.size()>=17:break
		if item[4]<verde*item[3]*.79: f.flora(item[0],item[1],item[3])
	for item in sites:
		if f.total>=MAX_COUNT:break
		f.scree(item[0],item[1],item[2])
	# Ghiaia più minuta e sparsa oltre la base del mucchio, indipendente
	# dal campionamento principale. Nessuno spostamento dei cumuli con il LOD.
	f.rng.seed=hash([g.level,g.seed_v,k,"minuta"])
	for item in sites:
		if f.total>=MAX_COUNT:break
		var p:Vector3=item[0]
		if f.blocked(p,.04):continue
		for j in 7:
			var q:=f.gr.at(p+f.disk(1.41),.96)
			if q.is_empty() or f.blocked(q[0],.065):continue
			f.gravel(q[0],q[1],item[2],f.rng.randf_range(.013,.072),j%3==0)
	return impacca(f.groups)

## Le pose nel formato della MultiMesh: il filo principale le consegna intere alla scheda.
static func impacca(groups:Dictionary) -> Dictionary:
	var out:={}
	for id in groups:
		var b:=PackedFloat32Array()
		b.resize(groups[id].size()*16)
		var i:=0
		for s in groups[id]:
			var t:Transform3D=s[0]
			var c:Color=s[1]
			for r in 3:
				b[i]=t.basis.x[r];b[i+1]=t.basis.y[r];b[i+2]=t.basis.z[r];b[i+3]=t.origin[r]
				i+=4
			b[i]=c.r;b[i+1]=c.g;b[i+2]=c.b;b[i+3]=c.a
			i+=4
		out[id]=b
	return out
