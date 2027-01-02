extends RefCounted

## Scarti di spedizione, in metri. Solo geometria, senza loot né fisica.
## Origine sul piano d'appoggio e colore lineare sui vertici.
static func pieces() -> Array:
	return [_tin(), _ration(), _bottle(), _wire(), _splinter(), _rag(),
			_vent(), _wheel(), _pipe(), _corrugated(), _cabinet()]

class Piece:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()

	func tri(a: Vector3, b: Vector3, d: Vector3, col: Color) -> void:
		var normal := (d - a).cross(b - a).normalized()
		if normal.is_zero_approx(): return
		v.append(a); v.append(b); v.append(d)
		for i in 3:
			n.append(normal)
			c.append(col)

	func quad(a: Vector3, b: Vector3, d: Vector3, e: Vector3, col: Color) -> void:
		tri(a, b, d, col)
		tri(a, d, e, col * Color(.96, .96, .96))

	func band(lo: PackedVector3Array, hi: PackedVector3Array, col: Color) -> void:
		for j in lo.size():
			var k := (j + 1) % lo.size()
			quad(lo[j], lo[k], hi[k], hi[j], col)

	## Profilato rettangolare lungo la congiungente a-b.
	func bar(a: Vector3, b: Vector3, width: float, height: float, col: Color, roll := 0.) -> void:
		var axis := a.direction_to(b)
		var side := axis.cross(Vector3.UP if absf(axis.y)<.99 else Vector3.BACK).normalized()
		side = side.rotated(axis,roll)
		var up := side.cross(axis)*height*.5
		side *= width*.5
		var lo := PackedVector3Array([a-up-side,a-up+side,a+up+side,a+up-side])
		var hi := PackedVector3Array([b-up-side,b-up+side,b+up+side,b+up-side])
		band(lo,hi,col)
		quad(lo[3],lo[2],lo[1],lo[0],col.darkened(.24))
		quad(hi[0],hi[1],hi[2],hi[3],col.darkened(.24))

	func circle(center: Vector3, axis: Vector3, r: float, sides: int) -> PackedVector3Array:
		var ring := PackedVector3Array()
		var start := axis.cross(Vector3.UP if absf(axis.y)<.99 else Vector3.BACK).normalized()*r
		for i in sides:
			ring.append(center + start.rotated(axis,-TAU*i/sides))
		return ring

	func bolt(center: Vector3, axis: Vector3, r: float, col: Color) -> void:
		var lo := circle(center,axis,r,6)
		var hi := circle(center+axis*r*.78,axis,r*.91,6)
		band(lo,hi,col)
		for j in range(1,5): tri(hi[0],hi[j],hi[j+1],col*Color(1.14,1.12,1.08))

	func mesh() -> ArrayMesh:
		var floor_y := INF
		for p in v: floor_y = minf(floor_y, p.y)
		for j in v.size(): v[j] -= Vector3.UP * floor_y
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m

## Lattina ammaccata, smalto rosso e fascia di carta in parte staccata.
static func _tin() -> ArrayMesh:
	var m := Piece.new()
	var steel := Color(.235,.197,.144)
	var rust := Color(.152,.054,.021)
	var label := Color(.38,.275,.14)
	var ring := PackedVector3Array()
	var radius := [.047,.047,.045,.045,.044,.047,.041,.039]
	var height := [0.,.005,.014,.028,.080,.098,.099,.062]
	var paint := [steel, rust, label, Color(.178,.032,.016), rust, steel, Color(.052,.031,.018)]
	for i in height.size():
		var last := ring
		ring = PackedVector3Array()
		for j in 12:
			var t := TAU*j/12.
			var r: float = radius[i]
			var dent := maxf(0., cos(t*2.-.72)) * maxf(0., 1.-absf(height[i]-.059)*17.)
			var h: float = height[i]
			var f := minf(1., h*12.)
			ring.append(Vector3(cos(t)*r*(1.-.52*dent)+.013*f,
					h+.006*f*sin(t*3.)-.012*f*cos(t),sin(t)*r*(1.-.24*f)))
		if i == 0: continue
		for j in 12:
			var k := (j+1)%12
			var col: Color = paint[i-1]
			if i in [3,4,5] and j in [3,7,8]: col = rust
			if i == 4 and j in [1,2,9,10]: col = label
			m.quad(last[j],last[k],ring[k],ring[j],col)
	for j in 12:
		m.tri(ring[j],ring[(j+1)%12],Vector3(.013,.052,0.),Color(.014,.008,.005))
	# Coperchio strappato e piegato verso l'esterno.
	var a := Vector3(-.03,.108,-.023)
	var b := Vector3(-.03,.108,.023)
	m.quad(a,b,Vector3(-.061,.132,.025),Vector3(-.053,.14,-.014),steel)
	return m.mesh()

## Frammenti di imballo piegati, scritte suggerite da fasce di stampa.
static func _sheet_point(x: float, z: float, rag: bool) -> Vector3:
	var h := .008 + .009*sin(18.*x+35.*z) + .005*cos(80.*x-11.*z)
	if rag:
		h += .017*absf(sin(34.*x+6.*z)) + .014*sin(22.*z+8.*x)
		return Vector3(x+.023*cos(24.*z),h,z+.028*cos(13.*x))
	h += .028*maxf(0., x*30.-2.) * maxf(0.,.65-5.*z)
	return Vector3(x,h,z)

static func _ration() -> ArrayMesh:
	var m := Piece.new()
	var dark := Color(.056,.043,.029)
	var paper := Color(.427,.342,.21)
	var ochre := Color(.325,.151,.041)
	var seam := Color(.245,.211,.157)
	var rows := [-.072,-.063,-.043,-.034,-.012,.013,.024,.044,.06,.073]
	var cols := [-.113,-.1,-.082,-.043,.008,.041,.061,.092,.102]
	var ink := [seam,ochre,dark,paper,paper,paper,ochre,paper,seam]
	var grid := PackedVector3Array()
	for j in rows.size():
		for i in cols.size():
			var x: float = cols[i]
			var z: float = rows[j]
			if i == 0: x += .007*sin(j*2.7)
			if i == 8: x -= .011*cos(j*2.2)
			if j == 9: z -= .013*sin(i*2.22)
			grid.append(_sheet_point(x,z,false))
			if i == 0 or j == 0: continue
			var col: Color = ink[j-1]
			if i in [1,8]: col = seam
			if j in [5,6] and i in [3,4]: col = dark
			if j == 6 and i in [5,6]: col = ochre
			if i == 7: col = Color(.237,.191,.117)
			var k := grid.size()-1
			m.quad(grid[k-10],grid[k-9],grid[k],grid[k-1],col)
	return m.mesh()

## Bottiglia di vetro scuro coricata, collo scheggiato e fondo spesso.
static func _bottle() -> ArrayMesh:
	var m := Piece.new()
	var glass := Color(.034,.083,.05)
	var deep := Color(.012,.036,.022)
	var ring := PackedVector3Array()
	var x := [-.122,-.126,-.118,-.083,-.008,.026,.057,.089,.084]
	var radius := [.026,.036,.039,.039,.039,.038,.017,.016,.012]
	var paint := [deep,glass,glass,Color(.278,.224,.127),glass,glass,deep,Color(.17,.254,.146)]
	for i in x.size():
		var last := ring
		ring = PackedVector3Array()
		for j in 12:
			var t := TAU*j/12.
			var chip := .013*sin(5.*t)+.006*cos(2.*t) if i>=7 else 0.
			ring.append(Vector3(x[i]+chip,radius[i]*sin(t),radius[i]*cos(t)))
		if i == 0:
			for j in 12:
				m.tri(ring[(j+1)%12],ring[j],Vector3(-.111,0.,0.),deep)
		else:
			for j in 12:
				var k := (j+1)%12
				var col: Color = paint[i-1]
				if i == 4 and j%5 in [0,1]: col = glass
				if i == 4 and j in [3,8]: col = Color(.125,.054,.026)
				m.quad(last[j],last[k],ring[k],ring[j],col)
	return m.mesh()

## Filo elettrico piegato, con due estremità di rame spelate.
static func _wire() -> ArrayMesh:
	var m := Piece.new()
	var ring := PackedVector3Array()
	for i in 24:
		var t := -.62+float(i)*.408
		var r := .066+.014*sin(1.7*t)
		var p := Vector3(1.4*r*cos(t),.012*sin(t*2.1)+.001*i,r*sin(t))
		var side := Vector3(cos(t),0.,1.4*sin(t)).normalized()
		var last := ring
		var size := .002 if i in [0,23] else .0045
		ring = PackedVector3Array()
		for j in 4:
			var a := j*PI*.5
			ring.append(p+(Vector3.UP*cos(a)+side*sin(a))*size)
		if i>0: m.band(last,ring,Color(.27,.118,.049) if i in [1,23] else Color(.054,.044,.035))
	return m.mesh()

## Latte da cassa spaccate nel verso della fibra.
static func _splinter() -> ArrayMesh:
	var m := Piece.new()
	var ring := PackedVector3Array()
	var wood := Color(.145,.082,.041)
	var end := Color(.245,.159,.097)
	for i in 4:
		var last := ring
		ring = PackedVector3Array()
		for j in 16:
			var s := j if j<8 else 15-j
			var z := (s-3.5)*.011
			var h := .016 if j>=8 else 0.
			var x: float = [-.193,-.144,.101,.142][i]
			if i==0: x += .012*sin(s*1.1)
			if i==3: x += .041*cos(s*2.37)+.02*sin(s*4.4)
			ring.append(Vector3(x,h+.002*cos(s*2.5)+.007*sin(x*14.),z+.003*sin(x*14.)))
		if i in [0,3]:
			for j in 7:
				if i==3: m.quad(ring[j],ring[j+1],ring[14-j],ring[15-j],end)
				else: m.quad(ring[j+1],ring[j],ring[15-j],ring[14-j],end)
		if i == 0: continue
		for j in 16:
			var k := (j+1)%16
			var col := wood.lerp(end,.36+.28*cos(j*2.7))
			if j in [7,15] or (j==11 and i==3): col = Color(.065,.036,.018)
			m.quad(last[j],last[k],ring[k],ring[j],col)
	return m.mesh()

## Straccio umido con orlo scolorito e lembi strappati.
static func _rag() -> ArrayMesh:
	var m := Piece.new()
	var grid := PackedVector3Array()
	for j in 9:
		for i in 11:
			var x := (i-5)*.035
			var z := (j-4)*.03
			if i in [0,10]: x += .014*sin(2.4*j)
			if j in [0,8]: z += .018*cos(1.88*i)
			if j==8 and i==7: z -= .08
			grid.append(_sheet_point(x,z,true))
			if i == 0 or j == 0: continue
			var k := grid.size()-1
			var col := Color(.117,.056,.038) if i!=2 else Color(.204,.15,.097)
			if j<3: col = col.lerp(Color(.037,.031,.021),.57)
			m.quad(grid[k-12],grid[k-11],grid[k],grid[k-1],col)
	return m.mesh()

const IRON := Color(.115,.111,.094)
const SCALE := Color(.184,.078,.031)
const OXIDE := Color(.084,.033,.016)
const EDGE := Color(.247,.216,.164)
const SOOT := Color(.027,.024,.021)

## Bocca di ventilazione: telaio a L, alette piegate, due lamelle mancanti.
static func _vent() -> ArrayMesh:
	var m := Piece.new()
	for s in [-1.,1.]:
		m.bar(Vector3(-.413,.054,s*.22),Vector3(.413,.054,s*.22),.018,.108,OXIDE)
		m.bar(Vector3(-.43,.107,s*.22),Vector3(.43,.107,s*.22),.065,.012,SCALE)
		m.bar(Vector3(s*.405,.054,-.212),Vector3(s*.405,.054,.212),.017,.108,IRON)
		m.bar(Vector3(s*.4,.107,-.187),Vector3(s*.4,.107,.187),.061,.012,IRON)
		for x in [-.394,0.,.394]:
			m.bolt(Vector3(x,.113,s*.22),Vector3.UP,.014,EDGE if x<0. else OXIDE)
		m.bar(Vector3(-.403,.02,s*.122),Vector3(.403,.02,s*.122),.013,.028,IRON)
	for j in 12:
		if j in [3,8]: continue
		var x := -.34+.062*j
		var a := Vector3(x,.073,-.209)
		var b := Vector3(x,.073,.209)
		var col := IRON.lerp(SCALE,.35+.35*sin(4.2*j))
		if j in [2,7,9]:
			var kink := Vector3(x-.033,.033,.018)
			m.bar(a,kink,.064,.007,col,.52)
			m.bar(kink,b,.064,.007,OXIDE,-.45 if j==7 else .24)
		else:
			m.bar(a,b,.064,.007,col,.66)
			m.bar(a+Vector3(.025,.02,0.),b+Vector3(.025,.02,0.),.008,.009,EDGE if j%3==0 else SCALE)
	return m.mesh()

## Ruota da carrello, gomma consumata e cerchio a razze ossidato.
static func _wheel() -> ArrayMesh:
	var m := Piece.new()
	var rubber := Color(.026,.023,.021)
	var profile := [Vector2(.175,.021),Vector2(.242,.004),Vector2(.282,.025),
		Vector2(.29,.059),Vector2(.29,.125),Vector2(.278,.155),Vector2(.235,.176),
		Vector2(.177,.159),Vector2(.168,.166),Vector2(.153,.166),Vector2(.15,.024),Vector2(.175,.021)]
	var ring := PackedVector3Array()
	for j in profile.size():
		var last := ring
		var pt: Vector2 = profile[j]
		ring = m.circle(Vector3.UP*pt.y,Vector3.UP,pt.x,18)
		if j==0: continue
		for i in 18:
			var k := (i+1)%18
			var c := rubber if j<8 else IRON.lerp(SCALE,.56+.42*cos(2.4*i))
			if j==4 and i%2==0: c = Color(.013,.012,.011)
			if j==6: c = Color(.044,.038,.031)
			if j==9: c = EDGE if i%4!=0 else SCALE
			m.quad(last[i],last[k],ring[k],ring[i],c)
	for i in 5:
		var d := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/5.)
		m.bar(d*.042+Vector3.UP*.138,d*.16+Vector3.UP*.095,.068,.017,SCALE if i%2 else IRON)
		m.bolt(d*.049+Vector3.UP*.145,Vector3.UP,.012,EDGE)
	var lo := m.circle(Vector3.UP*.057,Vector3.UP,.063,10)
	var hi := m.circle(Vector3.UP*.151,Vector3.UP,.063,10)
	m.band(lo,hi,OXIDE)
	m.band(hi,m.circle(Vector3.UP*.15,Vector3.UP,.024,10),IRON)
	return m.mesh()

## Tubo curvo, imboccatura aperta e flangia imbullonata.
static func _pipe() -> ArrayMesh:
	var m := Piece.new()
	var center := Vector3(-.34,.138,-.114)
	var ring := PackedVector3Array()
	var axis := Vector3.RIGHT
	var bore := m.circle(center+axis*.105,axis,.074,14)
	var profile := [Vector2(0.,.074),Vector2(0.,.132),Vector2(.023,.132),
		Vector2(.023,.095),Vector2(.047,.087),Vector2(.086,.087),Vector2(.348,.087)]
	var paint := [SOOT,IRON,SCALE,OXIDE,IRON,SCALE,Color(.154,.101,.054)]
	ring = bore
	for i in profile.size():
		var pt: Vector2 = profile[i]
		var last := ring
		ring = m.circle(center+axis*pt.x,axis,pt.y,14)
		m.band(last,ring,paint[i])
	for i in 6:
		var d := Vector3.UP.rotated(axis,TAU*i/6.)
		m.bolt(center+d*.107,-axis,.014,OXIDE if i%2 else EDGE)
	var pivot := center + Vector3(.348,0.,.187)
	for i in range(1,6):
		var angle := -PI*.1*i
		axis = Vector3.RIGHT.rotated(Vector3.UP,angle)
		center = pivot+Vector3(0.,0.,-.187).rotated(Vector3.UP,angle)
		var last := ring
		ring = m.circle(center,axis,.087,14)
		m.band(last,ring,IRON.lerp(SCALE,.75 if i%2 else .5))
	for pt in [Vector2(.102,.087),Vector2(.116,.095),Vector2(.16,.095),Vector2(.16,.074),Vector2(.044,.074)]:
		var last := ring
		ring = m.circle(center+axis*pt.x,axis,pt.y,14)
		m.band(last,ring,SOOT if pt.x<.05 else (EDGE if pt.y<.08 else SCALE))
	return m.mesh()

## Lamiera zincata ondulata con una zona schiacciata e bordo lacerato.
static func _corrugated() -> ArrayMesh:
	var m := Piece.new()
	var grid := PackedVector3Array()
	for j in 10:
		for i in 29:
			var x := (i-14)*.024
			var z := (j-4.5)*.064
			var dent := exp(-28.*Vector2(x-.14,z+.12).length_squared())
			var h := .023*cos(i*PI*.5)*(1.-dent)+.081*pow(absf(x*2.7),2.)-.08*dent
			if j==0: z += .019*sin(2.3*i)
			if j==9: z += .013*sin(1.4*i)
			if j==9 and i==7: z -= .06
			if i==28: h += .037*sin(j*1.1)
			grid.append(Vector3(x+.018*sin(j*.8),h,z))
			if i==0 or j==0: continue
			var k := grid.size()-1
			if i in [20,21] and j==2: continue
			var stain := .5+.5*sin(1.35*i+j*.66+sin(i*3.))
			var col := Color(.165,.173,.155).lerp(IRON,.65*stain)
			if j in [1,9] or stain>.94 or dent>.76: col = IRON.lerp(SCALE,stain)
			m.quad(grid[k-30],grid[k-29],grid[k],grid[k-1],col)
	return m.mesh()

## Quadro elettrico senza coperchio, bobina scoperta e cablaggi tranciati.
static func _cabinet() -> ArrayMesh:
	var m := Piece.new()
	var blue := Color(.079,.111,.108)
	m.bar(Vector3(-.32,.008,0.),Vector3(.32,.008,0.),.46,.016,SOOT)
	for s in [-1.,1.]:
		m.bar(Vector3(-.32,.11,s*.225),Vector3(.32,.11,s*.225),.016,.22,blue if s>0. else IRON)
		m.bar(Vector3(-.32,.222,s*.213),Vector3(.32,.222,s*.213),.04,.012,SCALE)
		m.bar(Vector3(s*.312,.11,-.22),Vector3(s*.312,.11,.22),.015,.22,blue)
		m.bar(Vector3(s*.30,.222,-.195),Vector3(s*.30,.222,.195),.04,.012,IRON)
		for z in [-.21,.21]: m.bolt(Vector3(s*.298,.228,z),Vector3.UP,.012,EDGE)
		m.bar(Vector3(-.255,.05,s*.139),Vector3(.267,.05,s*.139),.043,.05,IRON)
	# Bobina tra staffe verticali.
	var axis := Vector3.BACK
	var p := Vector3(-.149,.122,0.)
	var ring := m.circle(p-axis*.129,axis,.081,8)
	for i in 8:
		var last := ring
		ring = m.circle(p+axis*(-.129+.03225*(i+1)),axis,.076 if i%2 else .084,8)
		m.band(last,ring,Color(.224,.088,.035) if i%2 else OXIDE)
	for z in [-.144,.144]:
		m.bar(Vector3(-.244,.123,z),Vector3(-.054,.123,z),.029,.182,IRON)
	m.bar(Vector3(.026,.13,-.154),Vector3(.026,.13,.154),.034,.122,SOOT)
	for i in 5:
		var z := (i-2)*.055
		var a := Vector3(.034,.138,z)
		var b := Vector3(.117,.18+.037*sin(i*1.8),z+.026)
		var c := Vector3(.197,.108,z+.019)
		var wire_col := Color(.213,.13,.043) if i%2 else Color(.108,.029,.017)
		m.bar(a,b,.013,.013,wire_col)
		m.bar(b,c,.013,.013,wire_col)
	m.bar(Vector3(.214,.088,-.168),Vector3(.214,.088,.168),.092,.102,OXIDE)
	return m.mesh()
