extends RefCounted
## Depositi indistinti. Il volume rimane pieno sotto le falde e le reti,
## così le sovrapposizioni non lasciano luce fra gli strati.
const Y:=Vector3.UP
const COAL:=Color(.033,.035,.034)
const SLUDGE:=Color(.076,.056,.037)
const STAIN:=Color(.141,.116,.081)
const FIBRE:=Color(.288,.236,.153)
const GREEN:=Color(.112,.13,.071)
const SPORE:=Color(.346,.352,.254)
const SCRAPS:=[Color(.174,.045,.027),Color(.038,.095,.102),Color(.156,.109,.032)]

static func pieces()->Array:
	return [_heap(0),_heap(1),_knot(2),_knot(3),_slurry()]

class Deposit:
	var rng:=RandomNumberGenerator.new()
	var v:=PackedVector3Array()
	var c:=PackedColorArray()
	var rings:Array[PackedVector3Array]=[]

	func _init(id:int):
		rng.seed=6051+41*id

	func rand(a:float,b:float)->float:
		return rng.randf_range(a,b)

	func choice(palette:Array)->Color:
		return palette[rng.randi_range(0,palette.size()-1)]

	func tri(a:Vector3,b:Vector3,d:Vector3,col:Color)->void:
		v.append(a)
		v.append(b)
		v.append(d)
		for i in 3:
			var q:=col*rand(.79,1.1)
			c.append(Color(q.r,q.g,q.b))

	func quad(a:Vector3,b:Vector3,d:Vector3,e:Vector3,col:Color)->void:
		tri(a,b,d,col)
		tri(d,e,a,col*rand(.68,1.1))

	# Il profilo si avvita in modo diseguale e rientra sotto le pieghe.
	func core(n:int,profile:Array,drift:Vector3,colors:Array)->void:
		var phase:=rand(-PI,PI)
		for i in profile.size():
			var ring:=PackedVector3Array()
			var row:Vector2=profile[i]
			for j in n:
				var a:=TAU*j/n+phase
				var off:=a+.22*sin(row.y*5.+a)+rand(-.1,.1)
				var r:=row.x*(1.+.117*sin(a*3.1)+.09*cos(5.*a+row.y*4.)+rand(-.13,.124))
				var h:=row.y
				if i:h+=.087*sin(4.*a+row.y*2.)+rand(-.083,.062)
				ring.append(Vector3(cos(off)*r,h,sin(off)*r)+drift*row.y)
			for j in n:
				var k:=(j+1)%n
				if i==0:
					tri(ring[k],ring[j],Vector3.ZERO,COAL)
				else:
					var prev:=rings[i-1]
					var ink:=choice(colors).lerp(colors[i%colors.size()],.38)
					quad(prev[j],prev[k],ring[k],ring[j],ink*rand(.52,1.27))
				if i==profile.size()-1:tri(ring[j],ring[k],Y+drift,choice(colors))
			rings.append(ring)

	# Uno strato si solleva a partire da un lato già presente sul volume.
	func peel(i:int,j:int,col:Color,size:float)->void:
		var ring:=rings[i]
		var a:=ring[j]
		var b:=ring[(j+1)%ring.size()]
		var normal:=Vector3(a.x+b.x,0.,a.z+b.z).normalized()
		var pull:=normal*rand(.09,.24)*size+Y*rand(-.162,.095)*size
		var lip:=a.lerp(b,rand(.19,.89))+pull+Y*rand(-.087,.084)
		var flap:=lip+pull*.67+(b-a)*rand(-.52,.38)-Y*.04
		tri(a,b,lip,col*.64)
		tri(lip,b,flap,col)
		tri(a,lip,a+pull*.76,col*.89)

	func fleck(p:Vector3,col:Color,s:float)->void:
		var axis:=Vector3.RIGHT.rotated(Y,rand(0.,TAU))*s
		tri(p,p+axis+Y*.018,p+axis*rand(.4,1.)+Y*s*.68+axis.cross(Y)*.51,col)

	func mesh(size:Vector3)->ArrayMesh:
		# Ricalcola le normali dopo la scalatura non uniforme.
		var bounds:=AABB(v[0],Vector3.ZERO)
		for p in v:bounds=bounds.expand(p)
		var pivot:=bounds.get_center()
		pivot.y=bounds.position.y
		var scale:=size/bounds.size
		var normals:=PackedVector3Array()
		var shared:={}
		for i in v.size():
			v[i]=(v[i]-pivot)*scale
			var tone:=lerpf(.48,1.,smoothstep(0.,size.y*.63,v[i].y))
			var q:=c[i]*tone
			c[i]=Color(q.r,q.g,q.b)
			if i%3==2:
				var n:=(v[i]-v[i-2]).cross(v[i-1]-v[i-2]).normalized()
				for k in 3:
					normals.append(n)
					var pos:=v[i-k]
					if not shared.has(pos):shared[pos]=[]
					shared[pos].append(i-k)
		# La polpa ha bordi molli, mentre le schegge restano nette.
		var smooth_n:=normals.duplicate()
		var dye:=c.duplicate()
		for i in v.size():
			var total:=1.
			var avg:=normals[i]
			var ink:=c[i]
			for j:int in shared[v[i]]:
				if j==i:continue
				var weight:=smoothstep(-.1,.7,normals[j].dot(normals[i]))
				total+=weight
				ink+=c[j]*weight
				avg+=normals[j]*weight
			smooth_n[i]=normals[i].lerp(avg.normalized(),.86).normalized()
			dye[i]=c[i].lerp(ink/total,.62)
		var data:=[]
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX]=v
		data[Mesh.ARRAY_NORMAL]=smooth_n
		data[Mesh.ARRAY_COLOR]=dye
		var out:=ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		return out

static func _heap(id:int)->ArrayMesh:
	var s:=Deposit.new(id)
	var profile:=[Vector2(.95,0),Vector2(1.,.24),Vector2(.83,.46),Vector2(.78,.68),Vector2(.45,.88)]
	var palette:=[COAL,SLUDGE,STAIN,COAL,GREEN]
	var drift:=Vector3(.18,0.,-.19)
	if id:
		profile=[Vector2(.91,0),Vector2(1.,.29),Vector2(.83,.55),Vector2(.86,.61),Vector2(.42,.91)]
		drift=Vector3(-.25,0.,.11)
		palette=[SLUDGE,STAIN,GREEN,SLUDGE,COAL]
	s.core(12,profile,drift,palette)
	for j in 12:
		var i:=1+j%2
		s.peel(i,j,s.choice([COAL,STAIN,SLUDGE,FIBRE,GREEN]),1.13)
		s.peel(i+2,(j*5)%12,s.choice([FIBRE,STAIN,GREEN,COAL,SPORE]),.83)
		s.fleck(s.rings[i+1][j],s.choice([FIBRE,SPORE,COAL]),s.rand(.032,.15))
	return s.mesh(Vector3(1.,.45,1.))

static func _knot(id:int)->ArrayMesh:
	var s:=Deposit.new(id)
	var drift:=Vector3(-.213,0.,.15) if id==2 else Vector3(.26,0.,.01)
	var palette:=[COAL,STAIN,GREEN,SLUDGE,GREEN] if id==2 else [STAIN,SLUDGE,COAL,STAIN,FIBRE]
	s.core(12,[Vector2(.76,0.),Vector2(.97,.28),Vector2(.87,.41),Vector2(.78,.73),Vector2(.42,.91)],drift,palette)
	for j in 12:
		for i in [1,3]:
			s.peel(i,j,s.choice([FIBRE,GREEN,STAIN,COAL,SPORE]),1.21)
		s.fleck(s.rings[4][j],s.choice([SPORE,FIBRE,COAL]),s.rand(.064,.191))
	# Trama sfilacciata. Tre fili per un verso con ordito interrotto,
	# strisce di pellicola lacerata e frammenti di stampa scolorita.
	for j in 3:
		var start:=(j*4+id)%12
		var finish:=(start+5)%12
		var threads:Array[PackedVector3Array]=[]
		var shade:=s.choice([FIBRE,SLUDGE,SPORE,STAIN])
		var axis:=s.rings[2][start].direction_to(s.rings[2][finish]).cross(Y).normalized()
		for l in 3:
			var a:=s.rings[1][start]
			var b:=s.rings[2][finish]
			var cord:=PackedVector3Array()
			for t in 7:
				var u:=float(t)/6.
				var off:=sin(u*PI)
				var q:=a.lerp(b,u)+(drift+axis*((l-1)*.118+s.rand(-.06,.062))+Y*(.812+.09*j+s.rand(-.095,.072)))*off
				cord.append(q)
				if t==0:continue
				var w:=axis*(s.rand(.037,.128) if l==0 else .013)+Y*.012
				var ink:=s.choice(SCRAPS) if l==0 and t in [2,3] else shade
				s.quad(cord[t-1]-w,cord[t-1]+w,q+w*.72,q-w*.72,ink)
			threads.append(cord)
		for t in range(1,6):
			var p:=threads[0][t]
			var q:=threads[2][t]
			var w:=axis.cross(Y)*.014+Y*.013
			s.quad(p-w,p+w,q+w,q-w,shade)
	return s.mesh(Vector3(.60,.28,.48 if id==2 else .53))

static func _slurry()->ArrayMesh:
	var s:=Deposit.new(4)
	s.core(12,[Vector2(.86,0.),Vector2(.64,.36),Vector2(.25,.57)],Vector3(.081,0.,.05),[COAL,SLUDGE,GREEN,STAIN])
	for j in 12:
		var i:=1+j%2
		var p:=s.rings[i][j]
		var a:=s.rings[0][j]
		var b:=s.rings[0][(j+1)%12]
		var tip:=p+Vector3(s.rand(-.148,.156),s.rand(.11,.76),s.rand(-.121,.117))
		var ink:=s.choice([STAIN,GREEN,SPORE,SLUDGE,COAL,FIBRE])
		s.tri(a,b,tip,ink)
		s.tri(p,a,tip,ink*.68)
		s.tri(p,tip,b,ink*.89)
		s.fleck(tip,s.choice([SPORE,SPORE,FIBRE]),s.rand(.02,.132))
		s.fleck(a,s.choice(SCRAPS),s.rand(.11,.24))
	return s.mesh(Vector3(.4,.04,.4))
