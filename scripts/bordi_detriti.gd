extends RefCounted
## Tutto confluisce nello stesso SurfaceTool degli interni. Il seme del pavimento
## resta indipendente da quello usato per scegliere mensole e suppellettili.
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const CLAY:=Color(.282,.119,.052)
const OXIDE:=Color(.143,.070,.031)
const WOOD:=Color(.161,.092,.043)
const LEAD:=Color(.054,.061,.056)
const FLAX:=Color(.353,.296,.198)
const CHALK:=Color(.418,.356,.241)
const MAX_TRIS:=4060

static func scatter(kit, h:Dictionary, c:Vector2i, role:String, walls:Array, density:float) -> void:
	if walls.is_empty() or density<=0. or role=="crollo":return
	var frame:Transform3D=kit.base
	var source:RandomNumberGenerator=kit.rng
	var die:=RandomNumberGenerator.new()
	die.seed=hash([h.seed,c,role,"resti_v3"])
	kit.rng=die
	var center:=Homes.at(c)
	# Le gambe di tavoli e brande bloccano anche i cocci. Sotto i piani
	# rialzati possono invece arrivare pezzi che passano sotto il mobile.
	var boxes:Array[Rect2]=[]
	var ceiling:=PackedFloat32Array()
	for item:Array in h.boxes:
		var a:Vector3=item[0]
		var b:Vector3=item[1]
		if b.y<.01 or a.y>.76 or a.x>center.x+1.6 or b.x<center.x-1.6 or a.z>center.z+1.6 or b.z<center.z-1.6:continue
		boxes.append(Rect2(a.x,a.z,b.x-a.x,b.z-a.z))
		ceiling.append(a.y)
	for prop:Array in h.soft:
		if prop[0] not in ["caps","jar","basket","fire","stools"]:continue
		var pos:Vector3=prop[1]
		if pos.distance_squared_to(center)>5.:continue
		var size:=.14 if prop[0]=="caps" else .23
		boxes.append(Rect2(pos.x-size,pos.z-size,size*2.,size*2.))
		ceiling.append(0.)
	if role in ["ignota","guardia","vicolo"]:
		for side:float in [-1.,1.]:
			boxes.append(Rect2(center.x+side*1.02-.35,center.z-.35,.7,.7))
			ceiling.append(0.)
	var cap:int=kit.tris+int(MAX_TRIS*clampf(density,.1,1.))
	var taken:=PackedVector3Array()
	var clusters:=0
	var max_groups:=ceili((3.+walls.size())*clampf(density,.1,1.))
	# Un primo giro distribuisce i pezzi grossi lungo i lati disponibili.
	# Quelli successivi riempiono le zone meno occupate.
	for j in walls.size()*5:
		if clusters>=max_groups or kit.tris>cap-290:break
		var tr:Transform3D=walls[j%walls.size()]
		var span:=tr.origin.distance_to(center)-.746
		var r:=.218 if clusters<2 else die.randf_range(.138,.181)
		var anchor:=Vector3.ZERO
		for attempt in 14:
			var q:=Vector3(die.randf_range(-1.26+r,1.26-r),0,die.randf_range(.04+r,span-r))
			var world:=tr*q
			if not _space(world,r,.49 if clusters<2 else .20,boxes,ceiling):continue
			var busy:=false
			for prev in taken:
				if prev.distance_squared_to(world)<.22:busy=true;break
			if busy:continue
			taken.append(world)
			anchor=q
			break
		if anchor==Vector3.ZERO:continue
		var color:=CLAY.lerp(FLAX,die.randf()*.53).darkened(die.randf()*.42)
		kit.base=tr*Transform3D(Basis(Y,die.randf_range(-.87,.87)),anchor)
		if clusters==0:
			_signature(kit,role,color)
		elif clusters==1 and role not in ["casa","mensa"] or (clusters==3 and die.randf()<.52):
			_pot(kit,r*.79,color)
		else:
			_rag(kit,r*1.5,r*1.15,WOOD.lerp(FLAX,die.randf()),false)
			_plank(kit,r*1.75,r*.46,.028)
		clusters+=1
		var bits:=0
		var desired:=die.randi_range(26,39)
		for n in 106:
			if bits>=desired or kit.tris>cap-64:break
			var roll:=die.randf()
			var rad:=die.randf_range(.021,.071)
			if roll<.13:rad=die.randf_range(.133,.205)
			elif roll<.36:rad=die.randf_range(.095,.162)
			var q:=anchor+Vector3(die.randfn(0.,.39),0.,die.randfn(.078,.223))
			if q.z<rad+.014 or q.z>span-rad or absf(q.x)>1.30-rad:continue
			if not _space(tr*q,rad,.115,boxes,ceiling):continue
			var inside:=false
			for prev in taken:
				if (tr*q).distance_squared_to(prev)<pow(.095+rad*.45,2.):inside=true;break
			if inside:continue
			bits+=1
			var ang:=die.randf_range(-.61,.61) if roll<.12 else die.randf_range(0.,TAU)
			kit.base=tr*Transform3D(Basis(Y,ang),q)
			if roll<.12:_plank(kit,rad*1.82,rad*.48,die.randf_range(.018,.035))
			elif roll<.36:_rag(kit,rad*1.49,rad*.98,FLAX.lerp(CHALK,die.randf()).lightened(die.randf()*.19),true)
			elif roll<.61:_chip(kit,rad,color.lerp(CHALK,die.randf()*.41))
			elif roll<.80:_waste(kit,rad)
			else:_grit(kit,rad)
	# Frammenti sottili fra le gambe, anche dove un orcio non entrerebbe.
	for j in walls.size():
		var wall:Transform3D=walls[j]
		var span:=wall.origin.distance_to(center)-.765
		for n in int(90.*density):
			if kit.tris>cap-26:break
			var q:=Vector3(die.randf_range(-1.16,1.16),.011,die.randf_range(.09,span-.09))
			var point:=wall*q
			if not _space(point,.066,.094,boxes,ceiling):continue
			var near:=false
			for prev in taken:
				if point.distance_squared_to(prev)<.021:near=true;break
			if near:continue
			kit.base=wall*Transform3D(Basis(Y,die.randf()*TAU),q)
			if n%5==1:
				_chip(kit,die.randf_range(.034,.098),CHALK.lerp(CLAY,die.randf()))
			elif n%5==0:
				_grit(kit,die.randf_range(.039,.079))
			else:
				var a:=X*die.randf_range(.028,.097)
				var b:=Y*die.randf_range(.007,.036)+Z*die.randf_range(.003,.018)
				var tip:=X*die.randf_range(.061,.108)+Z*.008
				var tone:=FLAX.lerp(WOOD,die.randf())
				kit.quad(-a,-a+Z*.009,b,Vector3.ZERO,tone,Patina.LINEN)
				kit.tri(b,tip,Vector3.ZERO,tone.darkened(.17),Patina.LINEN)
	kit.base=frame
	kit.rng=source

static func _space(p:Vector3,rad:float,height:float,boxes:Array[Rect2],ceiling:PackedFloat32Array)->bool:
	var at:=Vector2(p.x,p.z)
	for j in boxes.size():
		if ceiling[j]<height and boxes[j].grow(rad+.008).has_point(at):return false
	return true

static func _signature(k,role:String,tone:Color)->void:
	var rng:RandomNumberGenerator=k.rng
	match role:
		"mensa","casa":
			_pot(k,.188,tone)
		"mercato","guardia":
			# Cassetta sfondata con doghe mancanti e montanti spezzati.
			for i:float in [-1.,1.]:
				for j:float in [-1.,1.]:
					var h:=rng.randf_range(.185,.34)
					k.slab(Vector3(i*.153,h*.5,j*.111),Vector3(.034,h,.031),WOOD.darkened(.24))
				for j in 3:
					if i>0. and j==2:continue
					var tr:Transform3D=k.base
					k.base=tr*Transform3D(Basis(Z,rng.randf_range(-.115,.115)),Vector3(.0,.049+.092*j,i*.136))
					_plank(k,.354,.065,.028,true)
					k.base=tr
				for j in 2:
					k.slab(Vector3(i*.174,.058+.089*j,0),Vector3(.02,.064,.26),WOOD)
			k.slab(Y*.018,Vector3(.322,.032,.24),WOOD.darkened(.38))
		"scuola":
			for j in 3:
				var tr:Transform3D=k.base
				k.base=tr*Transform3D(Basis(Y,rng.randf_range(-.53,.61)),Y*(.006+j*.047))
				var col:=WOOD.lerp(LEAD,rng.randf())
				for v:float in [.004,.043]:k.slab(Y*v,Vector3(.218,.008,.288),col,Patina.HIDE)
				k.slab(Y*.024,Vector3(.207,.031,.272),CHALK,Patina.LINEN)
				k.slab(Y*.024-X*.105,Vector3(.016,.047,.29),col,Patina.HIDE)
				k.base=tr
		"cura":
			_rag(k,.31,.222,CHALK,false)
			for i in 3:
				var axis:=X.rotated(Y,rng.randf_range(-.38,.38))
				var p:=Vector3((i-1)*.025,.064,-.09+i*.087)
				k.tube(p-axis*.06,p+axis*.06,.046,CHALK.darkened(rng.randf()*.23),Patina.LINEN,9)
				k.tube(p-axis*.02,p+axis*.01,.047,OXIDE,Patina.LINEN,9)
				k.tube(p+axis*.061,p+axis*.063,.016,LEAD,Patina.OAK,7)
		"cella":
			# Ceppo con bracciale e vecchi anelli.
			k.slab(Vector3(-.097,.045,.0),Vector3(.091,.09,.207),WOOD.darkened(.22))
			for i in 5:
				var r:=.084 if i==0 else .035
				var origin:=Vector3(-.097 if i==0 else -.066+i*.058,.107 if i==0 else (.041 if i%2 else .017),.029*sin(i*.88))
				for j in 8:
					var up:=Y if i%2 else Z
					var a:=TAU*j/8.
					var b:=TAU*(j+1)/8.
					k.tube(origin+(X*cos(a)+up*sin(a))*r,origin+(X*cos(b)+up*sin(b))*r,.011 if i else .021,LEAD.lerp(OXIDE,.39),Patina.IRON,3)
		_:
			_rag(k,.33,.23,FLAX,false)
			k.tube(-X*.144+Y*.099,X*.14+Y*.099,.086,WOOD,Patina.LINEN,10)
			for s:float in [-1.,1.]:
				k.tube(X*s*.097+Y*.099,X*s*.112+Y*.099,.091,LEAD,Patina.HIDE,8)

# Orci con orlo spezzato e smalto consumato. Si disegna anche la faccia interna.
static func _pot(k,r:float,col:Color)->void:
	var rng:RandomNumberGenerator=k.rng
	var last:=PackedVector3Array()
	var cut:=rng.randi_range(2,5)
	for j in 13:
		var d:=X.rotated(Y,-TAU*j/12.)
		var t:=j%12
		var low:=t>=cut and t<=cut+3
		var h:=rng.randf_range(.97,1.31) if low else 1.73
		var row:=PackedVector3Array([d*.57*r,(d*.93+Y*.51)*r,(d+Y*.88)*r,(d*(.88 if low else .64)+Y*h)*r,(d*(.83 if low else .57)+Y*(h+.096))*r])
		if j>0:
			for n in 4:
				var dye:=col.darkened(.37) if n==0 else (OXIDE if n==1 else col)
				var a:=last[n]
				var b:=row[n]
				var c:=row[n+1]
				var e:=last[n+1]
				k.quad(a,b,c,e,dye,Patina.BONE)
				var inset:=Vector3(.89,1.,.89)
				k.quad(e*inset,c*inset,b*inset,a*inset,dye.darkened(.43),Patina.BONE)
			k.tri(Y*r*.08,row[0],last[0],col.darkened(.69),Patina.BONE)
			k.quad(last[4],row[4],row[4]*Vector3(.89,1,.89),last[4]*Vector3(.89,1,.89),CHALK,Patina.BONE)
		last=row

static func _plank(k,l:float,w:float,t:float,upright:=false)->void:
	var rng:RandomNumberGenerator=k.rng
	var side:=Y if upright else Z
	var up:=Z if upright else Y
	var o:=Vector3.ZERO if upright else Y*(t*.53)
	var col:=WOOD.lerp(FLAX,rng.randf()*.35).darkened(rng.randf()*.55)
	var hi:=up*(t*.50)
	var prev:=Vector3.ZERO
	var start:=Vector3.ZERO
	for j in 6:
		var a:=o-X*l*.5+side*w*(.2*j-.5)
		var b:=a+X*l*(1.-rng.randf_range(.005,.21))
		if j>0:
			var dye:=col.darkened(.092 if j%2 else .0)
			k.quad(start+hi,prev+hi,b+hi,a+hi,dye,Patina.OAK)
			k.quad(a-hi,b-hi,prev-hi,start-hi,dye.darkened(.18),Patina.OAK)
			k.quad(prev-hi,b-hi,b+hi,prev+hi,FLAX.darkened(.47),Patina.OAK)
		if j==0 or j==5:k.quad(a-hi,b-hi,b+hi,a+hi,col.darkened(.29),Patina.OAK)
		start=a
		prev=b

static func _rag(k,w:float,l:float,col:Color,paper:bool)->void:
	var rng:RandomNumberGenerator=k.rng
	var line:=PackedVector3Array()
	var count:=3 if paper else 5
	for j in count+1:
		var row:=PackedVector3Array()
		for i in count+1:
			var edge:=i==0 or j==0 or i==count or j==count
			var h:=rng.randf_range(.007,.031) if paper else rng.randf_range(.011,.069)
			var p:=X*w*(float(i)/count-.5)+Z*l*(float(j)/count-.5)+Y*h
			if edge:p+=Z*rng.randf_range(-.015,.01)-Y*h*.29
			row.append(p)
			if j and i:
				var tint:=col.darkened(rng.randf()*.27)
				k.quad(line[i-1],line[i],row[i],row[i-1],tint,Patina.LINEN)
		line=row

static func _chip(k,r:float,col:Color)->void:
	var a:=-X*r+Y*.009
	var b:=-Z*r*.65+Y*r*.27
	var c:=X*r*.81+Y*.018
	var d:=Z*r*.54+Y*r*.57
	k.quad(a,b,c,d,col,Patina.BONE)
	k.quad(c,d,d-Y*.01,c-Y*.01,CHALK,Patina.BONE)
	k.quad(d,a,a-Y*.011,d-Y*.011,CLAY,Patina.BONE)

static func _waste(k,r:float)->void:
	var rng:RandomNumberGenerator=k.rng
	for i in 4:
		var d:=X.rotated(Y,i*2.4)
		var a:=Y*.008
		var b:=a+d*r*.51+Y*r*.46
		var side:=Y.cross(d)*r*.23
		var end:=a+d*r*rng.randf_range(.59,1.04)+Y*r*rng.randf()*.42
		var color:=Color(.112,.127,.039).lerp(WOOD,rng.randf()).darkened(.23)
		k.tri(a,end,b-side,color,Patina.FUR)
		k.tri(a,b+side,end,color.darkened(.31),Patina.FUR)

static func _grit(k,r:float)->void:
	var rng:RandomNumberGenerator=k.rng
	var top:=Y*r*rng.randf_range(.45,1.11)
	var col:=LEAD.lerp(FLAX,rng.randf()*.51)
	var prev:=X*r
	for j in range(1,7):
		var next:=X.rotated(Y,-TAU*j/6.)*r*(1. if j==6 else rng.randf_range(.58,1.))
		k.tri(prev,next,top,col.darkened(rng.randf()*.34),Patina.STONE)
		prev=next
