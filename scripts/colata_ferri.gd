extends RefCounted

## Pianta in (0,0,0). Il piede del ferro resta sotto il materiale di riporto.
static func pieces() -> Array:
	return [_rods(),_riser(),_ladder()]

const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const OXIDE:=Color(.204,.057,.018)
const SCALE:=Color(.087,.033,.014)
const COPPER:=Color(.324,.11,.025)
const EDGES:=Color(.26,.205,.152)
const BLACK:=Color(.028,.017,.013)

class Iron:
	var xyz:=PackedVector3Array()
	var normal:=PackedVector3Array()
	var tint:=PackedColorArray()

	func tri(a:Vector3,b:Vector3,c:Vector3,rust:Color) -> void:
		var n:=(c-a).cross(b-a).normalized()
		if n.is_zero_approx(): return
		var col:=rust.lerp(SCALE,.35*absf(sin(float(xyz.size())*8.755)))
		for p:Vector3 in [a,b,c]:
			xyz.append(p)
			normal.append(n)
			tint.append(col.darkened(.56*clampf(1.-p.y*1.65,0.,1.)))

	func wall(a:PackedVector3Array,b:PackedVector3Array,rust:Color) -> void:
		for i in a.size():
			var j:=(i+1)%a.size()
			tri(a[i],a[j],b[j],rust)
			tri(a[i],b[j],b[i],rust)

	func shaft(a:Vector3,b:Vector3,w:float,d:float,rust:Color,roll:=0.) -> void:
		var axis:=a.direction_to(b)
		var u:=axis.cross(Z if absf(axis.z)<.93 else X).normalized().rotated(axis,roll)
		var v:=u.cross(axis)*d*.5
		u*=w*.5
		var lo:=PackedVector3Array([a-u-v,a+u-v,a+u+v,a-u+v])
		var hi:=PackedVector3Array([b-u-v,b+u-v,b+u+v,b-u+v])
		wall(lo,hi,rust)
		tri(lo[0],lo[2],lo[1],SCALE)
		tri(lo[0],lo[3],lo[2],SCALE)
		tri(hi[0],hi[1],hi[2],EDGES)
		tri(hi[0],hi[2],hi[3],OXIDE)

	func finish(slant:=0.) -> ArrayMesh:
		var rot:=Basis(Z,slant)
		var low:=INF
		for i in xyz.size():
			xyz[i]=rot*xyz[i]
			normal[i]=rot*normal[i]
			low=minf(low,xyz[i].y)
		for i in xyz.size(): xyz[i].y-=low
		var a:=[]
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX]=xyz
		a[Mesh.ARRAY_NORMAL]=normal
		a[Mesh.ARRAY_COLOR]=tint
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		return mesh

## Nervature di laminazione tangenti al metallo, spezzate dove la barra si piega.
static func _rod(m:Iron,pts:Array,r:float,hue:Color) -> void:
	var old:=PackedVector3Array()
	var u:=X
	for i in pts.size():
		var p:Vector3=pts[i]
		var next:Vector3=pts[mini(i+1,pts.size()-1)]
		var prev:Vector3=pts[maxi(0,i-1)]
		var axis:=((p-prev).normalized()+(next-p).normalized()).normalized()
		u=(u-axis*u.dot(axis)).normalized()
		var v:=u.cross(axis)
		var ring:=PackedVector3Array()
		for j in 7:
			var t:=TAU*j/7.
			var tear:=r*.82*sin(8.7*j) if i==pts.size()-1 else 0.
			var q:=p+(u*cos(t)+v*sin(t))*r+axis*tear
			ring.append(q)
		if i: m.wall(old,ring,hue)
		if i==pts.size()-1:
			for j in 7: m.tri(p,ring[j],ring[(j+1)%7],EDGES)
		if i>0 and p.y>.4:
			var dir:=prev.direction_to(p)
			var arm:=(u-dir*dir.dot(u)).normalized()
			var count:=floori(p.distance_to(prev)/.057)
			for j in count:
				var mid:=prev.lerp(p,(j+.46)/count)
				var side:=arm.rotated(dir,PI*(j%2)+.55)
				var a:=side.rotated(dir,-1.23)*r*.94
				for k in 3:
					var b:=side.rotated(dir,-1.23+(k+1)*.82)*r*.94
					var low:=mid+dir*(k-1.5)*.003
					var high:=low+dir*.003
					var rib:=mid+dir*(k-1.)*.003+(a+b).normalized()*r*1.33
					m.tri(low+a-dir*.006,high+b-dir*.006,rib,COPPER)
					m.tri(high+b+dir*.006,low+a+dir*.006,rib,OXIDE)
					a=b
		old=ring

static func _rods() -> ArrayMesh:
	var m:=Iron.new()
	_rod(m,[Vector3(-.052,0,.03),Vector3(-.093,.622,.005),Vector3(-.116,.907,.046),
			Vector3(-.148,1.023,.074),Vector3(-.21,1.114,.088)],.0178,OXIDE)
	_rod(m,[Vector3(.046,0,0),Vector3(.093,.39,-.031),Vector3(.103,.57,-.026),
			Vector3(.162,.693,.018),Vector3(.345,.806,.121),Vector3(.417,.821,.149)],.0156,SCALE)
	_rod(m,[Vector3(-.004,0,-.071),Vector3(-.01,.552,-.117),Vector3(.022,.73,-.193),
			Vector3(.066,.936,-.225)],.0141,COPPER)
	return m.finish()

## Le coordinate descrivono una curva ripiegata verso la camera.
## Le pareti interne scendono nella curva per conservare la bocca in ombra.
static func _riser() -> ArrayMesh:
	var m:=Iron.new()
	var old:=PackedVector3Array()
	var path:=[
		[.0,.0,.064,0.,SCALE],[.445,.012,.062,.03,OXIDE],
		[.452,.012,.081,.03,SCALE],[.469,.013,.081,.03,COPPER],
		[.478,.013,.072,.03,EDGES],[.534,.015,.072,.03,OXIDE],
		[.541,.015,.079,.03,SCALE],[.553,.016,.079,.03,COPPER],
		[.555,.016,.062,.03,SCALE],[.612,.021,.063,.17,OXIDE],
		[.673,.044,.063,.52,SCALE],[.718,.096,.065,1.01,OXIDE],
		[.742,.158,.066,1.35,OXIDE],[.753,.24,.065,1.43,COPPER],
		[.753,.24,.055,1.43,EDGES],[.742,.158,.055,1.35,SCALE],
		[.718,.096,.055,1.01,BLACK],[.673,.044,.055,.52,BLACK],
		[.612,.021,.055,.17,BLACK]]
	for i in path.size():
		var row:Array=path[i]
		var axis:=Vector3(0.,cos(row[3]),sin(row[3]))
		var v:=X.cross(axis)
		var ring:=PackedVector3Array()
		for j in 12:
			var t:=TAU*j/12.
			var rim:=i==13 or i==14
			var tear:=.017*sin(j*6.92)-.057*(1. if j==3 else 0.) if rim else 0.
			var p:=Vector3(0.,row[0],row[1])+axis*tear
			p+=(X*cos(t)+v*sin(t))*row[2]*(1.+(.118*sin(3.*t+.25) if rim else 0.))
			ring.append(p)
		if i: m.wall(old,ring,row[4])
		old=ring
	for j in 10: m.tri(old[0],old[j+1],old[j+2],BLACK)
	for s:float in [-1.,1.]:
		m.shaft(Vector3(s*.084,.474,.013),Vector3(s*.084,.538,.014),.018,.034,SCALE)
		m.shaft(Vector3(s*.08,.504,.013),Vector3(s*.102,.504,.013),.018,.018,EDGES)
	return m.finish(-.27)

## Tratto di scala a U. Il montante sinistro è tranciato, l'ultimo piolo pende.
static func _ladder() -> ArrayMesh:
	var m:=Iron.new()
	var rail:=Color(.132,.065,.037)
	var a:=Vector3(-.202,0.,0.)
	var b:=Vector3(.202,0.,0.)
	var dir:=Vector3(-.172,1.,-.286)
	for s:float in [-1.,1.]:
		var p:=a if s<0. else b
		var q:=p+dir*(.576 if s<0. else .654)
		var r:=q+Vector3(-.058,.064,.03) if s<0. else q+Vector3(.014,.128,-.068)
		m.shaft(p,q,.021,.061,rail)
		m.shaft(q,r,.022,.054,OXIDE,.136*s)
		for side:float in [-1.,1.]:
			var f:=-X*(.011*s)+Z*(.026*side)
			m.shaft(p+f,q+f,.033,.008,COPPER if side<0. else SCALE)
			m.shaft(q+f,r+f+Y*.018*side,.028,.007,SCALE,.24*s)
	for h:float in [.185,.383,.548]:
		var l:=a+dir*h
		var r:=b+dir*h
		if h>.53:
			m.shaft(l,l+Vector3(.061,-.03,.026),.029,.032,COPPER)
			l+=Vector3(.154,-.118,.128)
		m.shaft(l,r,.028,.03,OXIDE)
		var t:=l.direction_to(r)
		for s:float in [-1.,1.]:
			if h>.53 and s<0.: continue
			var p:=l if s<0. else r
			m.shaft(p-t*.019,p+t*.019,.043,.039,SCALE)
			m.shaft(p+t*s*.016,p+t*s*.027,.019,.016,EDGES)
		for j in 4:
			var p:=l.lerp(r,.18+j*.213)
			m.shaft(p-t*.005,p+t*.005,.035,.034,SCALE)
	return m.finish()
