extends RefCounted
## Vegetazione rupestre e vecchi cavi spezzati. Il piano contiene solo dati e
## può essere calcolato sul worker che ha costruito la superficie di roccia.
const U := Vector3.UP
const TERRACOTTA := Color(.16,.087,.036)
const LIMITE := 11

class Sprig:
	var v:=PackedVector3Array()
	var n:=PackedVector3Array()
	var colors:=PackedColorArray()
	var rng:=RandomNumberGenerator.new()

	func tri(a:Vector3,b:Vector3,c:Vector3,col:Color,tip:Color) -> void:
		var normal:=(c-a).cross(b-a).normalized()
		if normal.is_zero_approx():return
		v.append(a); v.append(b); v.append(c)
		n.append(normal); n.append(normal); n.append(normal)
		colors.append(col);colors.append(col);colors.append(tip)

	func rod(a:Vector3,b:Vector3,r:float,end:float,col:Color,steps:=4) -> void:
		var axis:=(b-a).normalized()
		var x:=axis.cross(Vector3.RIGHT if absf(axis.x)<.85 else Vector3.FORWARD).normalized()
		var y:=axis.cross(x)
		var prev:=x
		for i in range(1,steps+1):
			var q:=x*cos(TAU*i/steps)+y*sin(TAU*i/steps)
			var shade:=col.darkened(.13 if i%2 else .0)
			tri(a+prev*r,a+q*r,b+prev*end,shade,col)
			tri(b+q*end,b+prev*end,a+q*r,shade,col)
			prev=q

	func leaf(a:Vector3,side:Vector3,out:Vector3,size:float,col:Color) -> void:
		var end:=a+size*(side+out*.4-U*rng.randf_range(.15,.83))
		var mid:=a.lerp(end,.48)+U*size*.18
		var edge:=(out*.4+U*.81)*size*.22
		var fold:=mid+out*size*.075
		for j:float in [-1.,1.]:
			var tint:=col.darkened(.08+j*.08)
			tri(a,mid+edge*j,fold,tint.darkened(.37),tint)
			tri(fold,mid+edge*j,end,tint,tint.lightened(.021))

	func hang(a:Vector3,out:Vector3,side:Vector3,length:float,wet:float,wire:bool) -> void:
		var previous:=a
		var drift:=rng.randf_range(-.21,.21)
		var bend:=rng.randf_range(0.,TAU)
		var radius:=.021 if wire else rng.randf_range(.008,.025)
		var bark:=Color(.071,.058,.041).lerp(TERRACOTTA,rng.randf()*.51)
		var tint:=Color(.049,.084,.026).lerp(Color(.155,.172,.051),rng.randf())
		var leaves:=not wire and rng.randf()<wet*.91
		var count:=clampi(ceili(length*6.),6,18)
		var old:=radius
		for j in range(1,count+1):
			var t:=float(j)/count
			var next:=a-U*length*t+out*(.29*(1.-exp(-t*9.))+.047*sin(t*7.+bend))+side*(drift*t+.038*sin(12.*t+bend))
			var width:=radius if wire else radius*(1.-.91*t)
			var color:=Color(.035,.032,.029) if wire else bark.darkened(.21*t)
			rod(previous,next,old,width,color,6 if wire else 4)
			if wire and (j==2 or j==count-1):
				rod(next,next.move_toward(previous,.065),.031,.031,Color(.25,.127,.039),6)
			elif leaves:
				var k:=rng.randf_range(.074,.21)*(1.-.56*t)
				leaf(next,side,out,k,tint)
				leaf(previous.lerp(next,.56),-side,out,k*.84,tint.darkened(.18))
			elif not wire and j%3==1:
				var s:=side*(.064 if j%2 else -.064)
				var elbow:=next+s-U*.078
				rod(next,elbow,width*.56,width*.31,bark,3)
				rod(elbow,elbow-U*rng.randf_range(.08,.31)+s*.6,width*.31,.001,bark,3)
			old=width
			previous=next
		if wire:
			for j in 3:
				var strand:=previous+side*(j-1)*.051+out*.023-U*rng.randf_range(.08,.16)
				rod(previous,strand,.006,.003,Color(.31,.14,.044),4)

	func tuft(a:Vector3,out:Vector3,side:Vector3,wet:float) -> void:
		for j in int(13.+wet*25.):
			var green:=Color(.081,.121,.043).lerp(Color(.227,.179,.077),rng.randf()*(1.-wet*.76))
			var s:=rng.randf_range(-.28,.28)
			var foot:=a+side*s*.44-out*.045-U*.018
			var size:=rng.randf_range(.15,.51)*(.56+wet*.71)
			var tip:=foot+out*size*rng.randf_range(.21,.98)+side*s+U*size*rng.randf_range(-.74,.71)
			var mid:=foot.lerp(tip,.40)+U*size*.39
			var wide:=(side+out*rng.randf_range(-.6,.6))*rng.randf_range(.005,.017)
			tri(foot-wide,foot+wide,mid+wide,green.darkened(.72),green)
			tri(mid+wide,mid-wide,foot-wide,green,green.darkened(.69))
			tri(mid+wide,mid-wide,tip,green,green.lightened(.052))

	func cluster(p:Vector3,out:Vector3,wet:float,length:float,cable:bool) -> void:
		var side:=U.cross(out)
		tuft(p+out*.042,out,side,wet)
		var strands:=rng.randi_range(4,8)
		for j in strands:
			var start:=p-out*.035+side*rng.randf_range(-.14,.14)
			var qty:=length if j==0 else length*rng.randf_range(.24,.86)
			hang(start,out,side,qty,wet,cable and j==0)
		if not cable:return
		# Piccolo collare ossidato alla radice del moncone.
		rod(p-out*.075,p+out*.092,.093,.076,TERRACOTTA,7)
		rod(p+out*.088,p+out*.136,.052,.044,Color(.038,.038,.028),7)

static func scatter(g:CaveGen,k:Vector3i,r:Dictionary,density:float) -> Dictionary:
	if density<=0. or r.empty:return {}
	var shafts:=PackedInt32Array()
	for id in g.prims_of(k):
		if id<0:continue
		var delta:=g._ab[id]
		if absf(delta.y)>3. and absf(delta.y)>2.*Vector2(delta.x,delta.z).length() and g._fl[id]<=0.:
			shafts.append(id)
	if shafts.is_empty():return {}
	var origin:=Vector3(k)*CaveGen.CELL
	var xyz:PackedVector3Array=r.arr[Mesh.ARRAY_VERTEX]
	var ns:PackedVector3Array=r.arr[Mesh.ARRAY_NORMAL]
	var uv:PackedVector2Array=r.arr[Mesh.ARRAY_TEX_UV]
	var col:PackedColorArray=r.arr[Mesh.ARRAY_COLOR]
	var idx:PackedInt32Array=r.arr[Mesh.ARRAY_INDEX]
	var mouths:=g.coves.filter(func(c):return c.box.grow(4.).intersects(AABB(origin,Vector3.ONE*16.)))
	var model:=Sprig.new()
	model.rng.seed=hash([g.level,g.seed_v,k,"pendenti"])
	var anchors:=[]
	var sites:=[]
	for j in range(0,idx.size(),3):
		var a:=idx[j]
		if uv[a].y>.5:break
		var b:=idx[j+1]
		var c:=idx[j+2]
		if maxf(uv[a].x,maxf(uv[b].x,uv[c].x))>.15:continue
		var cross:=(xyz[c]-xyz[a]).cross(xyz[b]-xyz[a])
		var area:=cross.length()*.5
		if area<.006:continue
		var face:=cross.normalized()
		if face.y<-.42 or face.y>.92:continue
		# Favorisce la transizione fra faccia superiore e parete anche per
		# gradini di pochi centimetri, senza una larghezza minima della cengia.
		var turn:=maxf(ns[a].y,maxf(ns[b].y,ns[c].y))-minf(ns[a].y,minf(ns[b].y,ns[c].y))
		var lip:=clampf(1.33*turn+smoothstep(.06,.68,face.y)*.65,0.,1.)
		var pos:=(xyz[a]+xyz[b]+xyz[c])/3.+origin
		var wet:=clampf(col[a].a*.82+.16+g._n2.get_noise_3dv(pos*1.6)*.52,0.,1.)
		if model.rng.randf()>density*(.067+lip*.48)*(.55+wet)*minf(.86,area+.095):continue
		for id in shafts:
			var axis:=g._pa[id]
			var d:=g._ab[id]
			var t:=(pos.y-axis.y)/d.y
			if t<-.035 or t>1.035:continue
			axis+=d*t
			var radius:=lerpf(g._ra[id],g._rb[id],clampf(t,0.,1.))
			var dist:=pos.distance_to(axis)
			if dist<maxf(1.95,radius*.46) or dist>radius*1.48+1.:continue
			var out:=pos.direction_to(axis)
			if out.dot(face)<.22:continue
			sites.append([lip*.60+wet*.24+model.rng.randf()*.34,pos,axis,id,wet])
			break
	sites.sort_custom(func(a,b):return a[0]>b[0])
	for site in sites:
		if anchors.size()>=LIMITE:break
		var p:Vector3=site[1]
		var axis:Vector3=site[2]
		var out:=p.direction_to(axis)
		var wet:float=site[4]
		var clash:=false
		for item in anchors:
			if p.distance_squared_to(item.p)<1.9:clash=true;break
		if clash or g.home_near(p,.9) or g.gate_near(p,1.3) or g.water_at(p).x>.01:continue
		if not mouths.is_empty() and CaveGen.Insenature.at_mouth(mouths,p,2.4):continue
		# Sonda il vuoto sotto il bordo. Mantiene i filamenti solo dove
		# possono cadere e lascia sempre un ampio corridoio attorno all'asse.
		var cable:=model.rng.randf()<.135
		var length:=model.rng.randf_range(1.66,2.92) if cable else model.rng.randf_range(.72,2.24)*(.72+wet*.46)
		var clip:=0.
		while clip<length:
			var test:=p+out*.31-U*(clip+.29)
			if g.bare(test)>-.015:break
			var blocked:=false
			for shaft in shafts:
				var center:=Geometry3D.get_closest_point_to_segment(test,g._pa[shaft],g._pa[shaft]+g._ab[shaft])
				if center.distance_squared_to(test)<2.33:blocked=true;break
			if blocked:break
			clip+=.34
		if clip<.33:continue
		length=minf(length,clip)
		cable=cable and length>1.
		# Seme separato per poter rilasciare la geometria dei blocchi lontani.
		var seed_cluster:=hash([p,k,g.seed_v,"pendente"])
		var old:=model.rng.state
		model.rng.seed=seed_cluster
		model.cluster(p-origin,out,wet,length,cable)
		model.rng.state=old
		anchors.append({"p":p,"axis":axis,"id":site[3],"size":length,"wet":wet,"cable":cable})
	if anchors.is_empty():return {}
	return {"anchors":anchors,"v":model.v,"n":model.n,"colors":model.colors}

static var material:StandardMaterial3D
static func mount(root:Node3D,plan:Dictionary) -> Node3D:
	if plan.is_empty():return null
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=plan.v
	data[Mesh.ARRAY_NORMAL]=plan.n
	data[Mesh.ARRAY_COLOR]=plan.colors
	var geom:=ArrayMesh.new()
	geom.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	if material==null:
		material=StandardMaterial3D.new()
		material.vertex_color_use_as_albedo=true
		material.cull_mode=BaseMaterial3D.CULL_DISABLED
		material.roughness=.81
		material.albedo_color=Color(.72,1.12,.88)
	var visual:=MeshInstance3D.new()
	visual.name="Pendenti"
	visual.mesh=geom
	visual.material_override=material
	visual.visibility_range_end=27.
	visual.visibility_range_end_margin=3.
	visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(visual)
	return visual
