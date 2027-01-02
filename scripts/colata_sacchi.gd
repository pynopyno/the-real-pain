extends RefCounted
## Rifiuti compressi, in metri. Sei prototipi condivisibili tra tutti i blocchi.
## Le pellicole e il cartone sono fogli, il materiale deve essere bifacciale.
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const DIRT:=Color(.076,.046,.021)
const PAPER:=Color(.356,.275,.164)

static func pieces() -> Array:
	return [_bag(0),_bag(1),_bag(2),_cartons(),_organic(),_bag(3)]

class Scrap:
	var points:=PackedVector3Array()
	var colors:=PackedColorArray()
	var normals:=PackedVector3Array()
	var rng:=RandomNumberGenerator.new()
	func _init(key:int):
		rng.seed=17702+key

	func f(a:float,b:float)->float:
		return rng.randf_range(a,b)

	func tri(a:Vector3,b:Vector3,c:Vector3,col:Color)->void:
		var n:=(c-a).cross(b-a).normalized()
		if n.is_zero_approx():return
		points.append(a)
		points.append(b)
		points.append(c)
		for i in 3:
			colors.append(Color(col.r,col.g,col.b))
			normals.append(n)

	func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,col:Color)->void:
		tri(a,b,c,col)
		tri(a,c,d,col*f(.89,1.04))

	func strip(a:PackedVector3Array,b:PackedVector3Array,col:Color)->void:
		for j in a.size():
			var k:=(j+1)%a.size()
			quad(a[j],a[k],b[k],b[j],col)

	# Sezione irregolare attorno all'asse di un nodo, una radice o un osso.
	func tube(a:Vector3,b:Vector3,radii:Array,col:Color,n:=6)->void:
		var axis:=a.direction_to(b)
		var lat:=axis.cross(Y if absf(axis.y)<.9 else X).normalized()
		var prev:=PackedVector3Array()
		for i in radii.size():
			var u:=float(i)/(radii.size()-1)
			var center:=a.lerp(b,u)
			var ring:=PackedVector3Array()
			for j in n:
				ring.append(center+lat.rotated(axis,-TAU*j/n)*float(radii[i])*f(.89,1.09))
			if i>0:strip(prev,ring,col)
			prev=ring

	# Una piega longitudinale e due lembi con bordi irregolari.
	func film(a:Vector3,b:Vector3,w:Vector3,bend:Vector3,col:Color,steps:=5)->void:
		var last:=PackedVector3Array()
		for i in steps+1:
			var t:=float(i)/steps
			var mid:=a.lerp(b,t)+bend*sin(t*PI)
			var rim:=w.cross(b-a).normalized()*w.length()*f(.16,.42)
			var edge:=PackedVector3Array([mid-w*f(.47,1.2)-rim,mid,mid+w*f(.53,1.1)-rim])
			if i>0:
				for j in 2:
					quad(last[j],last[j+1],edge[j+1],edge[j],col*f(.75,1.07))
			last=edge

	func finish()->ArrayMesh:
		# Smussare la pellicola solo sui lembi raccordati, conservando le pieghe.
		var bounds:=AABB(points[0],Vector3.ZERO)
		var shared:={}
		for i in points.size():
			var p:=points[i]
			bounds=bounds.expand(p)
			if not shared.has(p):shared[p]=[]
			shared[p].append(normals[i])
		var center:=bounds.get_center()
		center.y=bounds.position.y
		for i in points.size():
			var p:=points[i]
			var n:=normals[i]
			var avg:=n
			for other:Vector3 in shared[p]:
				if other.dot(n)>.59:avg+=other
			normals[i]=n.lerp(avg.normalized(),.84).normalized()
			points[i]-=center
			var light:=lerpf(.41,1.,smoothstep(0.,bounds.size.y*.61,points[i].y))
			var c:=colors[i]*light
			colors[i]=Color(c.r,c.g,c.b)
		var arr:=[]
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX]=points
		arr[Mesh.ARRAY_NORMAL]=normals
		arr[Mesh.ARRAY_COLOR]=colors
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
		return mesh

static func _bag(kind:int)->ArrayMesh:
	var s:=Scrap.new(kind)
	var base:Color=[Color(.033,.037,.044),Color(.304,.288,.241),Color(.022,.091,.114),Color(.48,.412,.303)][kind]
	var size:Vector3=[Vector3(.239,.343,.215),Vector3(.294,.232,.207),Vector3(.306,.202,.191),Vector3(.236,.137,.188)][kind]
	var offset:Vector3=[Vector3(.065,0,.023),Vector3(.034,0,-.02),Vector3(-.198,0,.03),Vector3(.018,0,-.012)][kind]
	var radii:=[.59,.88,.984,1.,.945,.794,.632,.325,.075]
	if kind==1:radii=[.61,.91,1.,.98,.951,.86,.75,.66,.63]
	if kind==3:radii=[.62,.92,.962,1.,.974,.968,.837,.78,.796]
	var heights:=[.015,.068,.23,.417,.602,.74,.853,.94,1.]
	var prev:=PackedVector3Array()
	var count:=20
	for i in radii.size():
		var t:float=heights[i]
		var ring:=PackedVector3Array()
		for j in count:
			var angle:=TAU*j/count
			var a:=angle+.105*sin(4.*t+angle)+s.f(-.029,.029)
			var crease:=.045*sin(angle*7.+t*3.)+.085*sin(3.*angle+t*2.)
			if j%4==0:crease-=.066+.105*t
			var r:=float(radii[i])*(1.+crease+s.f(-.043,.044))
			var h:=t+s.f(-.053,.053)*sin(t*PI)
			if kind in [1,3]:
				h+=t*t*(s.f(-.18,.16)+.12*sin(3.*a))
				if i==8 and j%5==1:h-=.27
			var p:=Vector3(cos(a)*r,h,sin(a)*r)
			if kind==3:
				p.x=signf(p.x)*pow(absf(p.x),.65)
				p.z=signf(p.z)*pow(absf(p.z),.66)
			ring.append(p*size+offset*t*t)
		for j in count:
			var k:=(j+1)%count
			if i==0:
				s.tri(ring[k],ring[j],Vector3.ZERO,base.darkened(.41))
				continue
			var shade:=base.lerp(DIRT,pow(s.rng.randf(),5.)*.46)
			if kind==3 and (i==3 or i==5 or (j%10 in [3,4,5] and i==4)):
				shade=Color(.236,.048,.021)
			if kind==2 and j in [4,5,6,7] and i==5:shade=Color(.196,.257,.244)
			s.quad(prev[j],prev[k],ring[k],ring[j],shade*s.f(.76,1.07))
		prev=ring
	var top:=Y*size.y+offset
	if kind in [0,2]:
		var neck:=top+Vector3(.024,.043,-.014)
		s.tube(top-Y*.019,neck,[.025,.036,.023,.02],base*1.22,8)
		s.tube(top-X*.044+Y*.018,top+X*.048+Y*.014,[.009,.033,.026,.004],base,8)
		s.film(neck,neck+Vector3(.074,-.021,.034),Z*.023,Y*.043,base*1.52)
		s.film(neck,neck+Vector3(-.087,-.029,.033),Z*.033,Y*.054,base*1.16)
		s.film(neck,neck+Vector3(-.044,-.026,-.058),X*.022,Y*.033,base)
	else:
		# Le bocche aperte hanno una fodera scura incassata.
		for j in count:
			s.tri(prev[j],prev[(j+1)%count],top-Y*size.y*.61,base*.22)
		if kind==1:
			for j in 5:
				var start:=prev[j*4].lerp(top,.52)-Y*.04
				var end:=prev[j*4+1]+Vector3(.023,s.f(.024,.084),-.019)
				var col:Color=[PAPER,Color(.191,.034,.02),DIRT,Color(.043,.079,.065),PAPER][j]
				s.film(start,end,(prev[j*4+1]-prev[j*4])*.66,Y*.03,col)
			for j in [1,7,13]:
				s.film(prev[j],prev[j]+Vector3(.065,-.101,.043),X*.03,(prev[j]-top).normalized()*.086,base)
		else:
			for j in [3,13]:
				s.film(prev[j],prev[j+4],Z*.026,Vector3(.041,.114,.03 if j==3 else -.113),base,11)
			s.film(prev[1],prev[10],Z*.047,Vector3(.007,.013,.008),base*.72)
	return s.finish()

static func _cartons()->ArrayMesh:
	var s:=Scrap.new(5)
	var kraft:=Color(.236,.137,.064)
	# Cassa sfatta, con una parete ceduta e un lembo strappato.
	var lower:=PackedVector3Array([Vector3(-.2,.008,-.15),Vector3(-.194,.01,.147),Vector3(.188,.007,.125),Vector3(.184,.009,-.14)])
	var upper:=PackedVector3Array([Vector3(-.215,.229,-.136),Vector3(-.17,.196,.163),Vector3(.237,.093,.198),Vector3(.188,.24,-.157)])
	s.quad(lower[0],lower[1],lower[2],lower[3],DIRT)
	for side in 4:
		var nxt:=(side+1)%4
		var mid:=upper[side].lerp(upper[nxt],.5)
		var out:=Vector3(mid.x,0,mid.z).normalized()
		var flap:Vector3=[-out*.176+Y*.036,out*.079-Y*.056,out*.083-Y*.096,-out*.106-Y*.076][side]
		var prev:=PackedVector3Array()
		for i in 9:
			var t:=i/8.
			var a:=lower[side].lerp(lower[nxt],t)
			var b:=upper[side].lerp(upper[nxt],t)
			var v:=sin(t*PI)
			b+=v*(Y*s.f(-.016,.005)-out*.028)
			var d:=b+flap*(.24 if i==3 and side==1 else s.f(.82,1.05))+Y*s.f(-.014,.016)
			var row:=PackedVector3Array([a,a.lerp(b,.38)-out*.015*v,a.lerp(b,.48)-out*.014*v,b,b.lerp(d,.54)+Y*.018,d])
			if i:
				for k in 5:
					var col:=kraft*s.f(.83,1.12)
					if k>=3:col=PAPER*.69
					if k==1:col=Color(.071,.044,.019)
					s.quad(prev[k],row[k],row[k+1],prev[k+1],col)
			prev=row
	# Bourrage de papier et ruban d'emballage tombé.
	for j in 6:
		var a:=Vector3(s.f(-.147,.111),.046,s.f(-.1,.111))
		s.film(a,a+Vector3(s.f(-.072,.053),s.f(.104,.182),.021),Z*.052,X*.04,PAPER*s.f(.62,1.18),4)
	s.film(Vector3(-.136,.197,.159),Vector3(-.021,.011,.233),X*.022,Z*.052,Color(.33,.216,.103))
	s.film(Vector3(-.251,.015,.029),Vector3(-.074,.034,.224),Z*.075,Y*.025,PAPER*.53)
	return s.finish()

static func _organic()->ArrayMesh:
	var s:=Scrap.new(6)
	var ochre:=Color(.193,.114,.025)
	var leaf:=Color(.083,.106,.022)
	var bone:=Color(.414,.337,.197)
	# Bucce piegate e foglie marce attorno a scarti di macellazione.
	for i in 15:
		var a:=TAU*i/15.
		var radial:=X.rotated(Y,a)
		var side:=radial.cross(Y)
		var start:=radial*s.f(.023,.078)+Y*s.f(.017,.068)
		var end:=radial*s.f(.137,.279)+Y*s.f(.003,.052)
		s.film(start,end,side*s.f(.018,.064),Y*s.f(.028,.091),leaf.lerp(ochre,s.f(.0,.82)),4)
	var a:=Vector3(-.136,.033,.043)
	var b:=Vector3(.077,.134,-.026)
	s.tube(a,b,[.026,.03,.014,.011,.022,.035,.021],bone,6)
	for p in [a,b]:
		s.tube(p-Z*.044,p+Z*.043,[0.,.03,.024,.032,0.],bone,6)
	s.tube(Vector3(.043,.027,.154),Vector3(.177,.093,.049),[0.,.028,.018,.01,.024,0.],bone*.71,5)
	s.tube(Vector3(-.033,.048,.101),Vector3(-.071,.128,.066),[.034,.058,.044,.025,.0],Color(.14,.033,.013),7)
	return s.finish()
