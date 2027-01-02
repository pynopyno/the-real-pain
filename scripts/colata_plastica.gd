extends RefCounted

## Metri, colori lineari. Ogni pezzo condivide la stessa origine d'appoggio.
static func pieces() -> Array:
	return [_elbow(), _jug(), _crate(), _pet(), _tyre(), _snacks(), _fan()]

const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const DIRT := Color(.078,.046,.026)
const FE := Color(.214,.201,.166)
const RUST := Color(.227,.066,.021)
const PAPER := Color(.535,.487,.369)
const TAR := Color(.018,.017,.016)
const RED := Color(.35,.036,.012)
const BLUE := Color(.018,.091,.226)

class Part:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()

	func tri(a:Vector3,b:Vector3,d:Vector3,col:Color) -> void:
		var norm:=(d-a).cross(b-a).normalized()
		if norm.is_zero_approx(): return
		v.append(a)
		v.append(b)
		v.append(d)
		var tone:=col.darkened(.135*absf(sin(float(v.size())*1.78)))
		for i in 3:
			n.append(norm)
			c.append(tone)

	func quad(a:Vector3,b:Vector3,d:Vector3,e:Vector3,col:Color) -> void:
		tri(a,b,d,col)
		tri(a,d,e,col)

	func strip(a:PackedVector3Array,b:PackedVector3Array,col:Color) -> void:
		for i in a.size():
			var j:=(i+1)%a.size()
			var patina:=.26*pow(maxf(0.,cos(i*4.82+a[i].y*32.)),4.)
			quad(a[i],a[j],b[j],b[i],col.lerp(DIRT,patina))

	func cap(ring:PackedVector3Array,col:Color,top:bool) -> void:
		for i in range(1,ring.size()-1):
			if top: tri(ring[0],ring[i],ring[i+1],col)
			else: tri(ring[0],ring[i+1],ring[i],col)

	func beam(a:Vector3,b:Vector3,w:float,h:float,col:Color) -> void:
		var axis:=a.direction_to(b)
		var side:=axis.cross(Y if absf(axis.y)<.96 else X).normalized()*w*.5
		var up:=side.cross(axis).normalized()*h*.5
		var lo:=PackedVector3Array([a-side-up,a+side-up,a+side+up,a-side+up])
		var hi:=PackedVector3Array([b-side-up,b+side-up,b+side+up,b-side+up])
		strip(lo,hi,col)
		cap(lo,col.darkened(.3),false)
		cap(hi,col,true)

	func profile(p:Vector3,rows:Array,count:int,closed:=true) -> void:
		var last:=PackedVector3Array()
		for row in rows:
			var ring:=PackedVector3Array()
			for j in count:
				var a:=TAU*j/count
				ring.append(p+Vector3(cos(a)*row[1],row[0],sin(a)*row[1]))
			if not last.is_empty(): strip(last,ring,row[2])
			elif closed: cap(ring,row[2],false)
			last=ring
		if closed: cap(last,rows[-1][2],true)

	func finish(axis:Vector3,angle:float) -> ArrayMesh:
		var rot:=Basis(axis,angle)
		var bounds:=AABB(rot*v[0],Vector3.ZERO)
		for i in v.size():
			v[i]=rot*v[i]
			n[i]=rot*n[i]
			bounds=bounds.expand(v[i])
		var pivot:=bounds.get_center()
		pivot.y=bounds.position.y
		for i in v.size():
			v[i]-=pivot
			c[i]=c[i].darkened(.39*exp(-v[i].y*21.))
		var data:=[]
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX]=v
		data[Mesh.ARRAY_NORMAL]=n
		data[Mesh.ARRAY_COLOR]=c
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		return mesh

## Gomito con luce interna aperta, manicotto incrostato e bulloni di flangia.
static func _elbow() -> ArrayMesh:
	var m:=Part.new()
	var path:=[
		[-.203,0.,0.,.043,TAR],[-.335,0.,0.,.044,DIRT],[-.335,0.,0.,.073,FE],
		[-.321,0.,0.,.073,RUST],[-.321,0.,0.,.052,DIRT],[-.247,0.,0.,.052,RUST],
		[-.242,0.,0.,.059,FE],[-.214,0.,0.,.059,DIRT],[-.207,0.,0.,.051,RUST],
		[.032,0.,0.,.051,RUST],[.098,.013,.41,.052,DIRT],[.149,.049,.82,.052,RUST],
		[.177,.095,1.31,.052,RUST],[.182,.13,1.57,.052,DIRT],[.182,.275,1.57,.05,RUST],
		[.182,.275,1.57,.042,FE],[.182,.135,1.57,.042,TAR]]
	var last:=PackedVector3Array()
	for row in path:
		var ring:=PackedVector3Array()
		var perp:=Vector3(sin(row[2]),0.,-cos(row[2]))
		for j in 12:
			var t:=TAU*j/12.
			ring.append(Vector3(row[0],0.,row[1])+(Y*cos(t)+perp*sin(t))*row[3])
		if not last.is_empty(): m.strip(last,ring,row[4])
		last=ring
	for i in 5:
		var p:=(Y*cos(i*PI/3.)-Z*sin(i*PI/3.))*.061
		m.beam(p-X*.342,p-X*.319,.011,.011,DIRT)
	return m.finish(Z,-.06)

## Fusto per detergente, bombatura schiacciata. Etichetta stampata sul lato esposto.
static func _jug() -> ArrayMesh:
	var m:=Part.new()
	var shell:=Color(.50,.468,.376)
	var last:=PackedVector3Array()
	for row in [[0.,.109,.064],[.014,.116,.07],[.032,.114,.066],[.17,.109,.066],
			[.202,.113,.067],[.222,.106,.061],[.24,.088,.045]]:
		var r:=PackedVector3Array()
		for j in 12:
			var t:=TAU*j/12.
			var dent:=.036 if j==7 and row[0]==.17 else 0.
			r.append(Vector3(row[1]*signf(cos(t))*pow(absf(cos(t)),.48),
					row[0],row[2]*signf(sin(t))*pow(absf(sin(t)),.43)+dent))
		if last.is_empty(): m.cap(r,shell.darkened(.32),false)
		else: m.strip(last,r,shell)
		last=r
	m.cap(last,shell,true)
	m.profile(Vector3(-.065,.228,0.),[[0.,.042,shell],[.038,.029,shell],[.041,.033,DIRT],
			[.046,.034,PAPER],[.076,.033,RED],[.08,.031,RED]],12)
	var grip:=[Vector3(-.004,.225,0),Vector3(.007,.286,0),Vector3(.075,.279,0),Vector3(.096,.22,0)]
	for i in 3: m.beam(grip[i],grip[i+1],.036,.025,shell)
	# Il bordo segue la curvatura del fusto anche dove la carta si è scollata.
	var low:=.042
	for row in [[.056,BLUE],[.073,Color(.029,.227,.183)],[.121,PAPER],[.158,BLUE],[.17,PAPER]]:
		var hi:float=row[0]
		for s:float in [-1.,1.]:
			var edge:=.072*s
			m.quad(Vector3(0,low,.0675),Vector3(0,hi,.0675),Vector3(edge,hi,.0634),Vector3(edge,low,.0634),row[1])
		low=hi
	for i in 6:
		var x:=-.051+.016*i
		var pos:=Vector3(x,.127,.0685-absf(x)*.057)
		var step:=Vector3(.011,0.,-.011*.057*signf(x))
		m.quad(pos,pos+Y*.024,pos+Y*.024+step,pos+step,PAPER)
	return m.finish(X,-1.47)

static func _crate() -> ArrayMesh:
	var m:=Part.new()
	var resin:=Color(.028,.102,.087)
	for s:float in [-1.,1.]:
		m.beam(Vector3(-.237,0,.165*s),Vector3(.237,0,.165*s),.024,.029,resin)
		m.beam(Vector3(.229*s,0,-.165),Vector3(.229*s,0,.165),.024,.029,resin)
		for t:float in [-1.,1.]:
			var c:=Vector3(.228*s,0,.163*t)
			m.beam(c,c+Y*.20,.025,.025,resin)
		m.beam(Vector3(.23*s,.194,-.175),Vector3(.23*s,.194,.175),.025,.023,resin)
		m.beam(Vector3(-.239,.194,.165*s),Vector3(.239 if s<0. else .051,.194,.165*s),.024,.023,resin)
		m.beam(Vector3(.23*s,.136,-.165),Vector3(.23*s,.136,.165),.014,.016,resin)
		m.beam(Vector3(-.229,.101,.165*s),Vector3(.229 if s<0. else .037,.101,.165*s),.014,.016,resin)
		for i in 5:
			var c:=Vector3(.23*s,0.,(i-2)*.054)
			m.beam(c,c+Y*(.194 if i in [0,4] else .136),.011,.012,resin)
		for i in 7:
			var c:=Vector3((i-3)*.057,0.,.165*s)
			var broken:=i>=4 and s>0.
			if broken and i==5: continue
			m.beam(c,c+Y*(.08 if broken else .194)+X*(.037 if broken else .0),.011,.014,resin)
	for i in 7:
		var p:=X*((i-3)*.061)
		m.beam(p-Z*.163,p+Z*.163,.032,.012,DIRT)
	for i in 3:
		var p:=Z*((i-1)*.075)+Y*.006
		m.beam(p-X*.23,p+X*.23,.013,.011,resin)
	m.beam(Vector3(.23,.193,.165),Vector3(.146,.145,.191),.024,.02,resin)
	return m.finish(X,.15)

static func _pet() -> ArrayMesh:
	var m:=Part.new()
	var glass:=Color(.248,.324,.325)
	var last:=PackedVector3Array()
	for row in [[0.,.034,FE],[.011,.049,glass],[.036,.047,glass],[.042,.042,FE],
			[.056,.048,glass],[.087,.041,glass],[.105,.046,PAPER],[.149,.046,BLUE],
			[.159,.046,PAPER],[.188,.044,glass],[.203,.048,glass],[.228,.038,glass],
			[.247,.018,glass],[.255,.017,FE],[.258,.02,BLUE],[.277,.02,BLUE]]:
		var r:=PackedVector3Array()
		for j in 10:
			var a:=TAU*j/10.
			var y:float=row[0]
			var dent:=maxf(0.,1.-absf(y-.091)*9.)
			var pinch:=dent*maxf(0.,cos(2.*a+y*49.))
			var rad:float=row[1]*(1.-.59*pinch)
			r.append(Vector3(cos(a)*rad-.017*dent,y+.012*pinch,sin(a)*rad))
		if last.is_empty(): m.cap(r,glass,false)
		else: m.strip(last,r,row[2])
		last=r
	m.cap(last,BLUE,true)
	return m.finish(Z,-1.466)

static func _tyre() -> ArrayMesh:
	var m:=Part.new()
	var tread:=Color(.029,.028,.026)
	m.profile(Vector3.ZERO,[[.012,.163,TAR],[.001,.218,TAR],[.018,.264,tread],
			[.038,.274,TAR],[.115,.274,tread],[.133,.263,TAR],[.15,.22,tread],
			[.149,.194,TAR],[.141,.163,tread],[.012,.163,TAR]],20,false)
	for i in 20:
		var t:=TAU*(i+.5)/20.
		var p:=Vector3(cos(t),0,sin(t))*.271
		var s:=p.cross(Y)*.061
		m.beam(p-s+Y*.039,p+s+Y*.115,.027,.009,tread)
	return m.finish(X,-.09)

static func _snacks() -> ArrayMesh:
	var m:=Part.new()
	var cup:=Vector3(.079,.042,-.067)
	# Il bicchiere coricato ha un collare chiaro e un interno sporco.
	var rim:=[[-.05,.029,RED],[-.046,.031,RED],[.022,.039,RED],[.036,.041,PAPER],
			[.059,.043,RED],[.061,.045,PAPER],[.065,.045,PAPER],[.065,.041,PAPER],[-.044,.027,DIRT]]
	var last:=PackedVector3Array()
	for row in rim:
		var ring:=PackedVector3Array()
		for j in 10:
			var a:=TAU*j/10.
			ring.append(cup+X*row[0]+(Y*cos(a)-Z*sin(a))*row[1])
		if last.is_empty(): m.cap(ring,RED,false)
		else: m.strip(last,ring,row[2])
		last=ring
	m.cap(last,DIRT,true)
	m.profile(Vector3(-.076,0,-.054),[[0.,.031,FE],[.004,.032,FE],[.014,.036,BLUE],
			[.039,.021,PAPER],[.055,.035,BLUE],[.063,.031,FE],[.066,.031,FE]],9)
	m.beam(Vector3(-.087,.067,-.062),Vector3(-.065,.068,-.057),.011,.002,TAR)
	for side:float in [-1.,1.]:
		var prev:=PackedVector3Array()
		for j in 8:
			var line:=PackedVector3Array()
			for k in 6:
				var fold:=sin(k*1.4+j*2.)
				var mid:=sin(PI*j/7.)*sin(PI*k/5.)
				line.append(Vector3(-.106+j*.028+.006*fold,.033+side*.031*mid+.008*fold,.006+k*.026))
			if j>0:
				var ink:Color=[FE,FE,RED,Color(.49,.24,.027),PAPER,RED,RED,FE][j]
				for k in 5: m.quad(prev[k],prev[k+1],line[k+1],line[k],ink)
			prev=line
	return m.finish(Z,-.041)

static func _fan() -> ArrayMesh:
	var m:=Part.new()
	var enamel:=Color(.258,.299,.274)
	m.profile(Vector3.ZERO,[[0.,.183,DIRT],[.013,.191,RUST],[.077,.191,enamel],
			[.082,.175,FE],[.006,.175,DIRT]],18,false)
	m.profile(Vector3.ZERO,[[0.,.052,TAR],[.064,.05,FE],[.072,.043,enamel],[.078,.016,RUST]],10)
	for j in 5:
		var a:=TAU*j/5.
		var dir:=Vector3(cos(a),0,sin(a))
		var s:=dir.cross(Y)
		var p:=dir*.035+Y*.036
		var q:=dir*.146+Y*.048
		m.quad(p-s*.018,p+s*.026,q+s*.073-Y*.022,q-s*.053+Y*.013,enamel)
		m.quad(q-s*.053+Y*.013,q+s*.073-Y*.022,q+s*.051+dir*.012-Y*.019,q+dir*.022,enamel.darkened(.2))
	for r in [.069,.127]:
		m.profile(Vector3.ZERO,[[.092,r-.003,FE],[.095,r+.003,FE]],16,false)
	for j in 12:
		var a:=TAU*j/12.
		var dir:=Vector3(cos(a),0,sin(a))
		var tip:=dir*.182+Y*.081
		m.beam(tip,dir*(.064 if j!=4 else .112)+Y*(.094 if j!=4 else .143),.006,.006,FE)
	for s:float in [-1.,1.]:
		m.beam(Vector3(.193*s,0,-.194),Vector3(.193*s,0,.194),.021,.067,RUST)
		m.beam(Vector3(-.203,0,.193*s),Vector3(.203,0,.193*s),.022,.067,enamel)
	return m.finish(X,.18)
