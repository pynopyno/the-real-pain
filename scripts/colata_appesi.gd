extends RefCounted
## Il punto zero è il foro nella pietra. +Z esce dalla parete, -Y è la gravità.
## Le pellicole e le foglie sono a spessore nullo, da disegnare su due lati.
const FIBRA := Color(.305,.186,.085)
const RAME := Color(.172,.069,.029)
const FERRO := Color(.086,.073,.064)
const BIANCO := Color(.57,.53,.425)
const ROSSO := Color(.36,.065,.04)
const BLU := Color(.057,.147,.175)
const NERO := Color(.032,.035,.038)
const RADICE := Color(.113,.071,.036)
const FOGLIA := Color(.071,.153,.064)

static func pieces() -> Array:
	return [_cappio(),_sporta(),_falde(),_felci(),_cavi(),_ramo()]

class Forma:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var rng := RandomNumberGenerator.new()

	func _init(s:int) -> void:
		rng.seed = s

	func rnd(lo:float,hi:float) -> float:
		return rng.randf_range(lo,hi)

	func tri(a:Vector3,b:Vector3,d:Vector3,tinta:Color) -> void:
		var normale := (d-a).cross(b-a).normalized()
		if normale.is_zero_approx(): return
		v.append(a)
		v.append(b)
		v.append(d)
		var col := tinta.darkened(rnd(.0,.115))
		for i in 3:
			c.append(col)
			n.append(normale)

	func quad(a:Vector3,b:Vector3,d:Vector3,e:Vector3,tinta:Color) -> void:
		tri(a,b,d,tinta)
		tri(a,d,e,tinta)

	func mesh() -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		return m

	# Il telaio viene trasportato di segmento in segmento, anche nelle asole.
	func tubo(p:PackedVector3Array,r:float,col:Color,lati:=5,fine:=1.,giri:=0.) -> void:
		var vecchio := PackedVector3Array()
		var u := Vector3.BACK
		for i in p.size():
			var t := float(i)/(p.size()-1)
			var asse := p[ maxi(i-1,0) ].direction_to(p[ mini(i+1,p.size()-1) ])
			if absf(asse.dot(u)) > .98: u = Vector3.RIGHT if absf(asse.x)<.8 else Vector3.UP
			u = u.slide(asse).normalized()
			var ring := PackedVector3Array()
			for j in lati:
				var k := lerpf(1.,fine,t)*r
				ring.append(p[i]+u.rotated(asse,TAU*j/lati+giri*t)*k)
			if i>0:
				for j in lati:
					var k := (j+1)%lati
					var shade := col.darkened(.24 if giri!=0. and j%2 else .0)
					quad(vecchio[j],ring[j],ring[k],vecchio[k],shade)
			if i==p.size()-1 and fine>.35:
				for j in range(1,lati-1):
					tri(ring[0],ring[j+1],ring[j],col.darkened(.14))
			vecchio = ring

	func picchetto() -> void:
		tubo([Vector3(.048,.014,-.11),Vector3(0,0,.115),Vector3(-.024,-.032,.22)],.022,RAME,5,.79)
		tubo([Vector3(-.018,-.024,.193),Vector3(-.029,-.039,.245)],.033,FERRO,6,.86)
		var anello := PackedVector3Array()
		for i in 10:
			var a := i*TAU/10.
			anello.append(Vector3(-.021+.042*sin(a),-.074+.046*cos(a),.22+.009*sin(a)))
		tubo(anello,.009,Color(.207,.118,.053),4,.72)

	func sfilaccia(p:Vector3,r:float,col:Color,quantita:=9) -> void:
		for i in quantita:
			var a := TAU*i/quantita
			var d := Vector3(cos(a),0,sin(a))
			var off := d*r*.65
			var lung := rnd(.044,.144)
			var b := p+d*rnd(.019,.046)+Vector3.DOWN*lung*.39
			var fine := b+Vector3.DOWN*lung*.61+d*rnd(-.032,.019)
			var w := Vector3(d.z,0,-d.x)*.003
			var tono := col.darkened(rnd(.12,.52))
			quad(p+off-w,p+off+w,b+w,b-w,tono)
			tri(b-w,b+w,fine,col)

	# Un bordo strappato con più lembi, ornamento stampato e pieghe profonde.
	func straccio(p:Vector3,dx:float,lung:float,largh:float,col:Color,stampa:Color) -> void:
		var vecchio := PackedVector3Array()
		var fase := rnd(0.,TAU)
		for i in 8:
			var t := i/7.
			var fila := PackedVector3Array()
			var largo := largh*lerpf(.08,1.,smoothstep(.0,.65,t))*(1.+.12*sin(14.*t))
			var centro := p+Vector3(dx*(t*1.35-.35*t*t)+.019*sin(t*8.+fase)*t,-lung*t,.041*sin(t*7.+fase)*t)
			for j in 6:
				var a := j/5.-.5
				var zz := (.047*cos(2.56*j+t*4.)+.11*a*sin(fase+2.*t))*minf(1.,t*4.)
				var yy := rnd(-.019,.02)*t
				if i==7: yy += lung*rnd(-.14,.097)
				fila.append(centro+Vector3(a*largo,yy,zz))
			if i>0:
				for j in 5:
					if i>=5 and j==2: continue
					if i>=6 and j==0: continue
					var tint := stampa if i==4 else col
					if i==7:
						tri(vecchio[j],vecchio[j+1],fila[j],tint)
					else:
						quad(vecchio[j],vecchio[j+1],fila[j+1],fila[j],tint.darkened(.31 if j%2 else .0))
			vecchio = fila

static func _cappio() -> ArrayMesh:
	var m := Forma.new(918)
	m.picchetto()
	var arco := PackedVector3Array()
	for i in 16:
		var a := TAU*i/15.
		var t := .5-.5*cos(a)
		arco.append(Vector3(-.017+.215*sin(a)*(.38+.62*t)+.061*t,-.113-.564*t,.221+.032*sin(a)-.023*sin(3.*a)))
	m.tubo(arco,.015,FIBRA,6,1.,4.7)
	var p := Vector3(.186,-.88,.261)
	m.tubo([Vector3(-.021,-.11,.224),Vector3(.0,-.214,.25),Vector3(.074,-.295,.249),Vector3(.133,-.477,.24),Vector3(.185,-.732,.267),p],.016,FIBRA,5,.78,1.26)
	m.tubo([Vector3(-.013,-.118,.224),Vector3(-.011,-.143,.223),Vector3(-.014,-.168,.223)],.042,FERRO,6,.89)
	m.sfilaccia(p,.013,BIANCO)
	return m.mesh()

static func _sporta() -> ArrayMesh:
	var m := Forma.new(1240)
	m.picchetto()
	# Le due maniglie arrivano ai quattro angoli del bordo, la bocca resta aperta.
	for s:float in [-1.,1.]:
		m.tubo([Vector3(-.156,-.327,.24+s*.034),Vector3(-.092,-.198,.219+s*.028),Vector3(-.018,-.098,.22+s*.014),Vector3(.062,-.17,.23+s*.024),Vector3(.149,-.325,.24+s*.035)],.014,BIANCO,4,1.,1.8)
	var vecchio := PackedVector3Array()
	var pieghe := PackedFloat32Array()
	for j in 18: pieghe.append(m.rnd(-.036,.022))
	for i in 8:
		var t := i/7.
		var fila := PackedVector3Array()
		for j in 18:
			var a := TAU*j/18.
			var fattore := 1.+.24*sin(PI*t)-.18*t*t
			var x := .176*cos(a)*fattore+.043*t+.009*sin(2.*a+t*7.)
			var y := -.292-.426*t-.117*pow(absf(sin(a)),3.)*(1.-t)+m.rnd(-.018,.018)
			if i==7: y -= m.rnd(.0,.093)
			var z := .243+sin(a)*(.064*fattore+pieghe[j]+.015*cos(t*7.+j))
			fila.append(Vector3(x,y,z))
		if i>0:
			for j in 18:
				var k := (j+1)%18
				if (i>=5 and j==3) or (i>5 and j==10) or (i==7 and j==7): continue
				var col := BIANCO.darkened(.42 if j>8 else .06)
				if i==3 or (i==4 and j in [2,3,5,6]): col = ROSSO
				if i==7 and j%3==0:
					m.tri(vecchio[k],vecchio[j],fila[k],col)
				else:
					m.quad(vecchio[k],vecchio[j],fila[j],fila[k],col.darkened(.17 if j%2 else .0))
		vecchio = fila
	m.straccio(vecchio[4],-.038,.165,.058,BIANCO,BIANCO)
	return m.mesh()

static func _falde() -> ArrayMesh:
	var m := Forma.new(21)
	m.tubo([Vector3(.06,.046,-.108),Vector3(-.027,-.03,.185),Vector3(-.183,-.093,.204),Vector3(-.294,-.067,.226)],.029,RADICE,5,.16)
	m.tubo([Vector3(-.027,-.03,.185),Vector3(.173,-.009,.227),Vector3(.312,-.096,.21)],.024,RADICE,5,.19)
	m.straccio(Vector3(-.167,-.09,.21),-.083,.46,.184,BLU,BIANCO)
	m.straccio(Vector3(-.083,-.059,.208),.096,.728,.236,BIANCO,FERRO)
	m.straccio(Vector3(.147,-.014,.226),.049,.493,.214,NERO,BLU)
	m.straccio(Vector3(.028,-.02,.205),-.113,.588,.124,ROSSO,BIANCO)
	m.straccio(Vector3(.182,-.018,.226),.144,.281,.101,BIANCO,ROSSO)
	return m.mesh()

static func _felci() -> ArrayMesh:
	var m := Forma.new(510)
	m.tubo([Vector3(-.026,.018,-.109),Vector3(.008,.015,.11),Vector3(0,0,.181)],.057,RADICE,6,.46)
	for i in 9:
		var dx := m.rnd(-.19,.18)
		var lung := m.rnd(.35,.91)
		var root := Vector3(dx*.1,.0,.161)
		m.tubo([root,Vector3(dx,-lung*.26,.231),Vector3(dx*.73,-lung*.55,.194),Vector3(dx*1.17,-lung,.22)],.005,RADICE,3,.06)
	for i in 17:
		var arco := m.rnd(.08,.63)
		var dx := (i/16.-.5)*.8
		var fern := i%3==1
		var lung := m.rnd(.28,.91)*(1.-absf(dx))
		var tonalita := FOGLIA.lerp(Color(.217,.193,.054),m.rnd(0.,.63))
		var w := .003 if fern else m.rnd(.009,.023)
		var p := Vector3(0.,.0,.172)
		var a := p
		var b := p
		var passi := 9 if fern else 5
		for j in range(1,passi+1):
			var t := float(j)/passi
			var q := Vector3(dx*t*(1.71-.71*t),arco*t*(1.-t)-lung*t*t,.17+.128*sin(t*2.35)+.016*cos(i+t))
			var lato := Vector3((p.y-q.y)*passi,(q.x-p.x)*passi,.48*sin(1.17*i+2.*t)).normalized()
			var s := lato*w*sin(t*PI)
			m.quad(a,b,q+s,q-s,tonalita.darkened((1.-t)*.53))
			if fern:
				for sign_:float in [-1.,1.]:
					var base := p.lerp(q,.24 if sign_>0. else .03)
					var tip := base+lato*sign_*(.008+.06*sin(t*PI))+p.direction_to(q)*.045
					m.tri(base,base+p.direction_to(q)*.018,tip,tonalita)
			a = q-s
			b = q+s
			p = q
	return m.mesh()

static func _cavi() -> ArrayMesh:
	var m := Forma.new(820)
	m.picchetto()
	for i in 4:
		var lung:float = [1.01,1.305,.935,.74][i]
		var col:Color = [NERO,ROSSO,FIBRA,FERRO][i]
		var dx:float = [-.167,-.049,.079,.186][i]
		var fila := PackedVector3Array()
		for j in 9:
			var t := j/8.
			fila.append(Vector3(-.021+dx*(1.-pow(1.-t,3.))+t*.026*sin(t*11.+i),-.106-lung*t,.218+(.042*sin(t*7.+i)+.031)*t))
		m.tubo(fila,.012 if i!=1 else .018,col,4 if i==3 else 5,.85,1.94)
		m.sfilaccia(fila[-1],.012,RAME if i%3==0 else BIANCO,5)
	return m.mesh()

static func _ramo() -> ArrayMesh:
	var m := Forma.new(913)
	m.tubo([Vector3(-.05,.021,-.104),Vector3(.0,.0,.154),Vector3(.144,-.07,.221),Vector3(.019,-.253,.245),Vector3(-.263,-.346,.197),Vector3(-.391,-.31,.172)],.036,RADICE,6,.09)
	m.tubo([Vector3(.131,-.07,.212),Vector3(.272,-.09,.248),Vector3(.364,-.203,.269),Vector3(.396,-.335,.291)],.024,RADICE,5,.12)
	m.tubo([Vector3(.057,-.028,.168),Vector3(-.142,-.088,.171),Vector3(-.215,-.194,.229),Vector3(-.181,-.322,.221),Vector3(-.087,-.451,.23),Vector3(.08,-.508,.197),Vector3(.221,-.409,.235),Vector3(.265,-.092,.231)],.014,NERO,5,.84)
	m.straccio(Vector3(.025,-.242,.231),.039,.71,.13,BLU,ROSSO)
	m.straccio(Vector3(-.25,-.339,.194),-.046,.328,.078,BIANCO,RAME)
	m.straccio(Vector3(.268,-.093,.25),-.083,.615,.091,ROSSO,FERRO)
	return m.mesh()
