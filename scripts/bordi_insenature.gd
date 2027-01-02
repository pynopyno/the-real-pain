extends RefCounted
## Due scale di dettaglio sul pavimento reale delle insenature.
## Le trecce seguono i lati dei triangoli di Insenature.draw, non il volume SDF.
const U:=Vector3.UP
const BLOCK:=5
const LIMIT:=3850
const CLOSE_LIMIT:=1620

class Patch:
	var v:=PackedVector3Array()
	var n:=PackedVector3Array()
	var c:=PackedColorArray()
	var rng:=RandomNumberGenerator.new()
	var cap:=LIMIT
	var org:=Vector3.ZERO

	func tri(a:Vector3,b:Vector3,d:Vector3,low:Color,high:Color) -> void:
		if v.size()>=cap*3:return
		var nn:=(d-a).cross(b-a).normalized()
		if nn.is_zero_approx():return
		v.append(a-org);v.append(b-org);v.append(d-org)
		n.append(nn);n.append(nn);n.append(nn)
		c.append(low);c.append(low);c.append(high)

	func stone(p:Vector3,r:float,tone:Color,flat:float) -> void:
		var rot:=rng.randf_range(0.,TAU)
		var prev:=Vector3.ZERO
		var start:=Vector3.ZERO
		var tip:=p+U*r*flat+Vector3.RIGHT.rotated(U,rot+.2)*r*.23
		var sides:=8 if r>.027 else 4
		for i in sides+1:
			var a:=TAU*i/sides
			var edge:=p+(Vector3(cos(a),0,sin(a)*.69).rotated(U,rot)*rng.randf_range(.8,1.14)+U*flat*rng.randf_range(.19,.62))*r
			if i==sides:edge=start
			if i==0:start=edge
			else:
				var col:=tone.darkened(rng.randf_range(.09,.39))
				tri(prev,edge,tip,col.darkened(.24),tone)
				var bot:=p-U*r*.97
				tri(prev,edge,bot,col,tone.darkened(.68))
			prev=edge

	func blade(p:Vector3,d:Vector3,h:float,col:Color) -> void:
		var w:=d.cross(U)*h*.024
		var mid:=p+U*h*rng.randf_range(.33,.86)+d*h*.20
		var end:=p+U*h*rng.randf_range(.25,1.09)+d*h*.62
		mid=mid*.44+(p.lerp(end,.53)+U*h*.24)*.56
		tri(p-w,p+w,mid+w,col.darkened(.56),col)
		tri(mid+w,mid-w,p-w,col,col.darkened(.56))
		tri(mid-w,mid+w,end,col,col.lightened(.048))

	func leaf(p:Vector3,d:Vector3,h:float,tint:Color) -> void:
		var m:=p+d*h*.47+U*h*.56
		var tip:=p+d*h+U*h*.39
		var w:=d.cross(U)*h*.17
		for s:float in [-1.,1.]:
			var edge:=m+w*s-U*h*.12
			tri(edge,p,m,tint.darkened(.48),tint)
			tri(edge,m,tip,tint,tint.lightened(.03))

	func tuft(p:Vector3,sz:float,wet:float) -> void:
		var shade:=Color(.068,.13,.072).lerp(Color(.036,.128,.078),wet)
		for j in 17:
			var d:=Vector3.RIGHT.rotated(U,j*2.4)
			var col:=shade.lerp(Color(.17,.19,.10),rng.randf()*.35)
			var o:=p+d*sz*rng.randf_range(.0,.53)-U*.005
			blade(o,d,sz*rng.randf_range(.51,1.8),col)
			if j%3==0:leaf(p,d,sz*rng.randf_range(.64,1.26),shade.lightened(.018))

	func root(p:Vector3,side:Vector3,sz:float) -> void:
		var prev:=p
		var hue:=Color(.146,.092,.057)
		var drift:=rng.randf_range(-.24,.24)
		for i in range(1,6):
			var t:=i*.2
			var q:=p+U*sz*(sin(t*PI)*.10-.026)+side*sz*t+U.cross(side)*sz*(sin(t*7.)*.044+drift*t)
			var w:=.006*(1.12-t*.89)
			var x:=side.cross(U)*w
			tri(prev-x,prev+x,q+x,hue,hue)
			tri(q+x,q-x,prev-x,hue,hue)
			tri(prev+x,prev+U*w,q+U*w,hue,hue)
			tri(q+U*w,q+x,prev+x,hue,hue)
			prev=q

	func fungus(p:Vector3,size:float,tilt:Vector3) -> void:
		var top:=p+U*size+tilt*size*.14
		var stem:=Color(.37,.32,.24)
		var rust:=Color(.20,.105,.054).lerp(Color(.36,.265,.145),rng.randf())
		for j in 8:
			var a:=Vector3.RIGHT.rotated(U,TAU*j/8.)
			var b:=Vector3.RIGHT.rotated(U,TAU*(j+1)/8.)
			var r:=size*.074
			tri(p+a*r,p+b*r,top+a*r,stem.darkened(.65),stem)
			tri(top+a*r,top+b*r,p+b*r,stem,stem.darkened(.65))
			var lip_a:=top+a*r*2.78+U*r*1.83
			var lip_b:=top+b*r*2.78+U*r*1.83
			tri(top+a*r*4.,top+b*r*4.,lip_a,rust.darkened(.29),rust)
			tri(lip_a,lip_b,top+b*r*4.,rust,rust.darkened(.29))
			tri(lip_a,lip_b,top+U*r*2.66,rust,rust.lightened(.043))
			tri(top+a*r*4.,top+b*r*4.,top-U*r*.8,stem.darkened(.53),stem)

	func make(parent:Node3D,mat:Material,small:bool) -> void:
		if v.is_empty():return
		var arrays:=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=v
		arrays[Mesh.ARRAY_NORMAL]=n
		arrays[Mesh.ARRAY_COLOR]=c
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var draw:=MeshInstance3D.new()
		draw.name="Minuti" if small else "Riva"
		draw.mesh=mesh
		draw.position=org
		draw.material_override=mat
		draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		draw.visibility_range_end=4.8 if small else 12.5
		draw.visibility_range_end_margin=.42 if small else .81
		parent.add_child(draw)

static var mat:ShaderMaterial

# Preindice solo le facce calpestabili della maglia a undici lati.
# Restituisce una tabella leggera da conservare finché il cunicolo è caricato.
static func index_floor(c:Dictionary,arr:Array) -> Dictionary:
	if c.crack or c.pts.size()<4:return {}
	var xyz:PackedVector3Array=arr[0]
	var ns:PackedVector3Array=arr[1]
	var pts:PackedVector3Array=c.pts
	var bins:={}
	var cursor:=0
	var last:=pts.size()-2
	for j in range(0,xyz.size(),3):
		if ns[j].y<.71:continue
		var a:=xyz[j]
		var b:=xyz[j+1]
		var d:=xyz[j+2]
		var mid:Vector3=(a+b+d)/3.
		var best:=INF
		var at:=cursor
		for q in range(maxi(0,cursor-2),mini(last,cursor+5)+1):
			var diff:=mid.distance_squared_to(Geometry3D.get_closest_point_to_segment(mid,pts[q],pts[q+1]))
			if diff<best:at=q;best=diff
		cursor=at
		if best>4.1 or at<1 or at>=last:continue
		var len_:float=pts[at].distance_to(pts[at+1])
		if len_<.001:continue
		var axis:=pts[at].direction_to(pts[at+1])
		var line_point:=pts[at]+axis*(mid-pts[at]).dot(axis)
		if absf(mid.y-line_point.y)>.12:continue
		var bin:=at/BLOCK
		if not bins.has(bin):bins[bin]=[]
		bins[bin].append([a,b,d,at])
	return bins

static func make_bin(c:Dictionary,idx:int,tris:Array,density:float,green:float,small:bool) -> Node3D:
	if density<=0. or tris.is_empty():return null
	var q:=Patch.new()
	q.cap=CLOSE_LIMIT if small else LIMIT
	q.org=c.pts[idx*BLOCK]
	var rng:=q.rng
	rng.seed=hash([c.seed,idx,small,"sponda_02"])
	var pts:PackedVector3Array=c.pts
	var wet:=.93 if c.wet else .23
	# Visita fuori ordine con RNG locale per distribuire il budget su tutto il tratto.
	var order:=range(tris.size())
	for n in order.size():
		if q.v.size()>=q.cap*3-112:break
		var pick:=rng.randi_range(n,order.size()-1)
		var tri:Array=tris[order[pick]]
		order[pick]=order[n]
		var a:Vector3=tri[0]
		var b:Vector3=tri[1]
		var d:Vector3=tri[2]
		var j:int=tri[3]
		var normal:Vector3=(d-a).cross(b-a)
		var area:=normal.length()*.5
		var count:=mini(94,int(area*density*(57. if small else 29.)+rng.randf()))
		var axis:=pts[j].direction_to(pts[j+1])
		var side:=axis.cross(U).normalized()
		var moisture:=clampf(wet*.8+.28*sin(.89*j+c.seed*.25)+.14,0.,1.)
		var half:=CaveGen.Insenature.size_at(c,j+.5).x
		for i in count:
			if q.v.size()>=q.cap*3-112:break
			var p:=a.lerp(b.lerp(d,rng.randf()),sqrt(rng.randf()))
			var dist:=absf((p-pts[j]).dot(side))
			var bank:=dist/maxf(.44,half)
			var tint:=Color(.062,.075,.069).lerp(Color(.187,.161,.122),rng.randf())
			if not small:
				if dist<.36 or bank<.51:continue
				var sz:=minf(rng.randf_range(.021,.098),dist-.305)
				if rng.randf()<.32 and green>0.:
					q.stone(p,sz,Color(.071,.098,.034),.44)
				else:q.stone(p,sz,tint,rng.randf_range(.39,.91))
				if rng.randf()<green*(.045+moisture*.22) and dist>.415 and q.v.size()<=q.cap*3-225:
					q.tuft(p,minf(dist-.31,.066+.081*moisture),moisture)
			else:
				if dist<.24 and rng.randf()<.83:continue
				var r:=rng.randf_range(.004,.023)
				q.stone(p,r,tint*rng.randf_range(.53,1.26),rng.randf_range(.29,.85))
				if dist<.34:continue
				var roll:=rng.randf()
				if roll<.046*green and dist>.4:
					for z in 6:q.leaf(p,Vector3.FORWARD.rotated(U,z*2.399),rng.randf_range(.021,.048),Color(.14,.155,.066))
				elif roll<.095*green:
					q.root(p,axis*signf(rng.randf()-.5),rng.randf_range(.068,.175))
				elif roll<.15*green and moisture>.45 and dist>.40 and q.v.size()<=q.cap*3-432:
					for z in 3:
						var drift:=Vector3.RIGHT.rotated(U,z*2.4)
						q.fungus(p+drift*.019,rng.randf_range(.027,.073),drift)
	if q.v.is_empty():return null
	if mat==null:
		mat=ShaderMaterial.new()
		mat.shader=preload("res://shaders/bordi_cunicolo.gdshader")
		mat.set_shader_parameter("rock",preload("res://assets/strati/pietra.res"))
	var root:=Node3D.new()
	root.name="Vicino%d"%idx if small else "Argine%d"%idx
	q.make(root,mat,small)
	return root
