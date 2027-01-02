extends RefCounted
## Le coordinate sono solidali al muro. Z cresce verso la stanza.
## Le cose appoggiate seguono la tangente dell'asse nel punto di contatto.
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const WOOD:=Color(.124,.069,.035)
const OXIDE:=Color(.123,.057,.028)
const IRON:=Color(.052,.048,.042)
const MILK:=Color(.373,.321,.211)
const CLAY:=Color(.263,.117,.061)
const MOSS:=Color(.056,.097,.063)
const SLATE:=Color(.054,.081,.083)
const BARK:=Color(.072,.039,.022)

static func rack(k,p:Vector3,half:float,role:String)->void:
	var old:Transform3D=k.base
	k.base=old*Transform3D(Basis.IDENTITY,Vector3(p.x,p.y,0.))
	var shelf:=Shelf.new()
	shelf.rng=k.rng
	shelf.span=half
	shelf.slope=shelf.rng.randf_range(.032,.070)*shelf.signum()
	shelf.sag=shelf.rng.randf_range(.021,.055)*half
	shelf.tilt=shelf.rng.randf_range(-.046,.009)
	shelf.joinery(k)
	shelf.fill(k,role)
	k.base=old

class Shelf:
	var rng:RandomNumberGenerator
	var span:float
	var slope:float
	var sag:float
	var tilt:float
	var used:Array[Rect2]=[]

	func signum()->float:
		return -1. if rng.randf()<.5 else 1.

	func top(x:float,z:float)->Vector3:
		return Vector3(x,.026+slope*x-sag*(1.-x*x/(span*span))+tilt*z,z)

	func seat(x:float,z:float)->Transform3D:
		var along:=Vector3(1.,slope+2.*sag*x/(span*span),0.).normalized()
		var up:=Vector3(0.,tilt,1.).cross(along).normalized()
		return Transform3D(Basis(along,up,along.cross(up)),top(x,z))

	func joinery(k)->void:
		# Due assi separate, con una scheggiatura sul bordo esposto.
		var cuts:=ceili(span*21.)
		var split:=rng.randi_range(2,cuts-3)
		var end_loss:=signum()
		for row in 2:
			var hue:=WOOD.lerp(BARK,rng.randf_range(.06,.44))
			var za:=.003 if row==0 else .156
			var zb:=.149 if row==0 else .322
			var last:PackedVector3Array
			for j in cuts+1:
				var x:=lerpf(-span,span,float(j)/cuts)
				var notch:=.0
				if row==1:
					if j==split:notch=.062
					elif j in [2,cuts-1]:notch=.019
				var flake:=.0
				if j==0 or j==cuts:
					flake=(signf(x)*rng.randf_range(.014,.071) if signf(x)==end_loss else .008*signf(x))
				var lip:=top(x-flake,zb-notch+rng.randf_range(-.007,.009))
				var rear:=top(x,za)
				var cur:=PackedVector3Array([rear,lip,lip-Y*rng.randf_range(.041,.062),rear-Y*.053])
				if j>0:
					var body:=hue.darkened(rng.randf()*.14)
					k.quad(last[0],cur[0],cur[1],last[1],body,Patina.OAK)
					k.quad(last[1],cur[1],cur[2],last[2],body.darkened(.17),Patina.OAK)
					k.quad(last[2],cur[2],cur[3],last[3],body.darkened(.51),Patina.OAK)
					k.quad(last[3],cur[3],cur[0],last[0],body.darkened(.20),Patina.OAK)
				if j==0:k.quad(cur[0],cur[1],cur[2],cur[3],hue,Patina.OAK)
				if j==cuts:k.quad(cur[3],cur[2],cur[1],cur[0],hue,Patina.OAK)
				last=cur
		for side:float in [-1.,1.]:
			var x:=side*span*rng.randf_range(.64,.81)
			var back:=top(x,.022)-Y*.051
			var tip:=top(x,.29)-Y*.055
			var foot:=back-Y*rng.randf_range(.167,.237)
			k.slab((back+foot)*.5,Vector3(.064,back.y-foot.y+.052,.042),IRON,Patina.IRON)
			k.tube(foot,tip,.021,OXIDE.lerp(IRON,.43),Patina.IRON,5,.015)
			k.tube(back,tip,.023,IRON,Patina.IRON,4)
			k.tube(foot+Y*.048,foot+Y*.048+Z*.038,.012,OXIDE,Patina.IRON,6)
			var nail:=top(x,.297)
			k.tube(nail-Y*.069,nail+Y*.004,.009,IRON,Patina.IRON,5)
		# Striscia di lino rimasta impigliata sul bordo scheggiato.
		if rng.randf()<.72:
			var rag:=top(lerpf(-span,span,float(split-1)/cuts),.329)-Y*.014
			var hue:=MILK.darkened(rng.randf_range(.27,.53))
			var len_:=rng.randf_range(.074,.187)
			for j in 6:
				var a:=rag+X*(.017*j)+Z*(.01*sin(j*2.7))
				var b:=rag+X*(.017*(j+1))+Z*(.01*sin((j+1)*2.7))
				var drift:=X*.022-Y*len_+Z*.038
				k.quad(a,b,b+drift+Y*rng.randf_range(-.031,.025),a+drift,hue.darkened(.03*j),Patina.LINEN)
			k.tube(rag+X*.02-Z*.026,rag+X*.02+Z*.018,.008,OXIDE,Patina.IRON,5)

	# Il profilo parte dal fondo e rientra sotto l'orlo. L'interno ha un tono
	# più scuro, con un dente mancante su alcuni bordi di terracotta.
	func turned(k,profile:Array,r:float,h:float,col:Color,kind:int,n:int,band:int,chip:bool)->void:
		var last:PackedVector3Array
		var broken:=rng.randi_range(1,n/2) if chip else -1
		for i in profile.size():
			var at:Vector2=profile[i]
			var ring:=PackedVector3Array()
			for j in n:
				var a:=TAU*float(j)/n
				var y:=at.y
				if j==broken and y>.93:y-=.153
				ring.append(Vector3(cos(a)*at.x*r,y*h,sin(a)*at.x*r))
			var tone:=col
			if i==band:tone=col.lerp(MILK,.38)
			if i==profile.size()-1:tone=col.darkened(.45)
			for j in n:
				var q:=(j+1)%n
				if i==0:
					k.tri(Y*at.y*h,ring[q],ring[j],col.darkened(.32),kind)
				else:
					k.quad(last[j],last[q],ring[q],ring[j],tone,kind)
				if i==profile.size()-1:
					k.tri(Y*at.y*h,ring[j],ring[q],col.darkened(.82),kind)
			last=ring

	func jug(k,r:float,h:float,hue:Color)->void:
		turned(k,[Vector2(.58,0),Vector2(.67,.043),Vector2(.91,.25),Vector2(1.,.51),Vector2(.96,.61),Vector2(.52,.81),Vector2(.49,.91),Vector2(.61,.93),Vector2(.61,1.),Vector2(.45,1.),Vector2(.39,.75)],r,h,hue,Patina.BONE,11,4,true)
		var last:=Vector3(.46*r,.881*h,0.)
		for at:Vector2 in [Vector2(1.02,.92),Vector2(1.32,.84),Vector2(1.32,.69),Vector2(.918,.51)]:
			var nxt:=Vector3(at.x*r,at.y*h,0.)
			k.tube(last,nxt,.011,hue.darkened(.15),Patina.BONE,5)
			last=nxt

	func phial(k,r:float,h:float,col:Color,cork:bool)->void:
		turned(k,[Vector2(.92,0),Vector2(1.,.07),Vector2(1.,.30),Vector2(1.,.57),Vector2(.49,.74),Vector2(.46,.90),Vector2(.58,.91),Vector2(.58,1.),Vector2(.34,1.),Vector2(.33,.86)],r,h,col,Patina.IRON,8,3,false)
		if cork:k.tube(Y*h*.98,Y*h*1.082,r*.365,WOOD,Patina.OAK,6,r*.41)

	func crock(k,r:float,h:float,col:Color,plate:bool)->void:
		var wide:=.51 if plate else .78
		turned(k,[Vector2(wide,0.),Vector2(wide,.18),Vector2(.93,.68),Vector2(1.,.89),Vector2(.998,1.),Vector2(.87,1.),Vector2(wide*.91,.29)],r,h,col,Patina.BONE,9,4,true)

	func linen(k,r:float,h:float)->void:
		k.tube(Vector3.ZERO,Y*h,r,MILK,Patina.LINEN,9)
		k.tube(Y*h*.35,Y*h*.50,r+.0018,OXIDE,Patina.LINEN,9)
		k.tube(Y*h,Y*(h+.002),r*.40,BARK,Patina.HIDE,8)

	func folio(k)->void:
		var old:Transform3D=k.base
		var y:=.0
		for i in rng.randi_range(2,4):
			var size:=Vector3(rng.randf_range(.131,.169),rng.randf_range(.017,.041),.108)
			k.base=old*Transform3D(Basis(Y,rng.randf_range(-.196,.196)),Y*y+X*rng.randf_range(-.012,.013))
			var tone:=BARK.lerp(CLAY,rng.randf()*.66)
			k.slab(Y*.003,Vector3(size.x+.009,.006,size.z+.007),tone,Patina.HIDE)
			k.slab(Y*(.006+size.y*.5),size,MILK.darkened(rng.randf_range(.174,.42)),Patina.LINEN)
			k.slab(Y*(size.y+.009),Vector3(size.x+.009,.006,size.z+.007),tone,Patina.HIDE)
			k.slab(Y*(size.y*.5+.006)-X*.5*size.x,Vector3(.011,size.y+.011,size.z+.006),tone,Patina.HIDE)
			y+=size.y+.012
		k.base=old

	func place(hx:float,hz:float,target:float,front:bool)->Vector2:
		var xlim:=span-.042-hx
		for j in 42:
			var w:=.08 if j<8 else .25
			var x:=clampf(target+rng.randf_range(-w,w),-xlim,xlim) if j<18 else rng.randf_range(-xlim,xlim)
			var z:=rng.randf_range(.014+hz,.292-hz)
			if j<8:z=(.278-hz if front else .019+hz)+rng.randf_range(.0,.014)
			var box:=Rect2(x-hx,z-hz,2.*hx,2.*hz)
			var clear:=true
			for other in used:
				if box.intersects(other):
					clear=false
					break
			if clear:
				used.append(box)
				return Vector2(x,z)
		return Vector2.INF

	func fill(k,role:String)->void:
		var old:Transform3D=k.base
		var side:=signum()
		var seed_x:=span*side*rng.randf_range(.41,.70)
		var start:int=k.tris
		var hero:=place(.114,.095,seed_x,false)
		if hero!=Vector2.INF:
			k.base=old*seat(hero.x,hero.y)
			k.base=k.base*Transform3D(Basis(Y,rng.randf_range(-.56,.36)+(PI if side>0. else .0)),Vector3.ZERO)
			if role=="cura" and rng.randf()<.68:folio(k)
			else:jug(k,rng.randf_range(.066,.082),rng.randf_range(.182,.246),CLAY.lerp(MILK,rng.randf()*.40))
		# Fiala caduta di traverso. Il raggio è la quota del suo asse lungo il piano.
		var fallen:=place(.100,.057,-seed_x,true)
		if fallen!=Vector2.INF:
			var r:=rng.randf_range(.028,.039)
			var h:=rng.randf_range(.124,.162)
			var axis:Vector3=(X*signum()).rotated(Y,rng.randf_range(-.18,.18))
			k.base=old*seat(fallen.x,fallen.y)*Transform3D(Basis(Y,axis,Y.cross(axis)),Y*r-axis*h*.5)
			if role=="cura":linen(k,r,h)
			else:phial(k,r,h,MOSS.lerp(BARK,rng.randf()),false)
		var pile:=place(.104,.095,-seed_x*.45,true)
		if pile!=Vector2.INF:
			k.base=old*seat(pile.x,pile.y)
			if role in ["cura","casa"] or (role=="mercato" and rng.randf()<.55):
				folio(k)
			else:
				for j in rng.randi_range(2,4):
					k.base=old*seat(pile.x,pile.y)*Transform3D(Basis(Y,rng.randf()),Y*j*.026+X*rng.randf_range(-.011,.011))
					crock(k,.087,.036,MILK.lerp(CLAY,rng.randf()*.54),true)
		for i in 17:
			if k.tris-start>2130+int(span*550.):break
			var r:=rng.randf_range(.027,.047)
			var at:=place(r+.007,r+.007,seed_x if i%3==0 else -seed_x,i%4==0)
			if at==Vector2.INF:continue
			var lean:=rng.randf_range(-.076,.076)
			k.base=old*seat(at.x,at.y)*Transform3D(Basis(Z,lean),Y*r*absf(lean))
			var dye:Color=[MOSS,CLAY,BARK,SLATE,MILK,OXIDE][rng.randi_range(0,5)]
			var roll:=rng.randf()
			if role=="cura" and roll<.35:
				linen(k,r,rng.randf_range(.066,.121))
			elif role in ["mensa","mercato"] and roll<.58:
				crock(k,r,rng.randf_range(.044,.109),dye,false)
			else:
				phial(k,r,rng.randf_range(.111,.221),dye,rng.randf()<.55)
		k.base=old
