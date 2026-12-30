extends SceneTree
const Line = preload("res://scripts/rope_motion.gd")
var bad:=0

func check(condition:bool,what:String):
	if not condition:
		print("FAIL ",what)
		bad+=1

func drop(hz:int,limit:float,quick:bool,burden:float)->float:
	var dt:=1./hz
	var m:=Line.new()
	var x:=Vector3.DOWN*1.1
	var v:=Vector3.ZERO
	var l:=1.1
	var peak:=0.
	var catches:=0
	var min_after:=99.
	var turn:=false
	var last_speed:=0.
	var max_start:=0.
	var when:=0.
	for i in int((limit/(6. if quick else 2.6)+4.)*hz):
		l=m.drive(dt,Vector2(0,-1),quick,limit==8.,burden,l,limit,true)
		var prev:=x
		x+=m.solve(dt,x,v+Vector3.DOWN*Bal.GRAVITY*dt,l,l,burden)*dt
		v=m.end_velocity
		if m.catch_speed>0.: catches+=1
		if i<4:max_start=maxf(max_start,v.length())
		if l==limit:
			if when==0.:when=float(i)/hz
			peak=maxf(peak,x.length()-limit)
			if v.y>.01:turn=true
			if turn:min_after=minf(min_after,x.length()-limit)
		else:
			if i>hz:check(x.y<=prev.y,"inversione")
			last_speed=-v.y
		check(l<=limit and x.is_finite(),"limiti")
	print(hz," Hz, ",limit,"m fast=",quick," peso=",burden," fine=",snappedf(when,.01)," velocita=",snappedf(last_speed,.01)," picco=",snappedf(peak,.001)," ritorno=",snappedf(min_after,.001)," finale=",snappedf(x.length()-limit,.001)," strappi=",catches)
	check(catches==0 and peak>.39 and peak<1.135 and turn and min_after<peak*.6 and absf(v.y)<.01,"assestamento")
	check(max_start<2.,"partenza")
	return peak

func _initialize():
	for length in [8.,40.]:
		var peaks:=[]
		for rate in [30,60,120]:
			var normal:=drop(rate,length,false,.25)
			var fast:=drop(rate,length,true,.25)
			check(absf(normal-.50)<.024 and absf(fast-1.)<.032,"picchi 50 e 100 cm")
			peaks.append(fast)
		check(peaks.max()-peaks.min()<.045,"indipendenza dal frame rate")
		check(drop(60,length,true,1.)>peaks[1],"carico")
	var m:=Line.new()
	var x:=Vector3(1.65,-sqrt(25.-1.65*1.65),0)
	var v:=Vector3.ZERO
	var dt:=1./60.
	var best:=0.
	m.drive(dt,Vector2.RIGHT,false,true,.2,5.,8.,true)
	var first:=m.swing(dt,Vector3.DOWN*5.,Vector3.ZERO,Vector3.RIGHT,false,false)
	check(first.x>0. and first.x<.06 and absf(first.y)+absf(first.z)<.0001,"da fermi un colpetto verso dove si guarda")
	push_from_rest()
	var opposing := Vector3.LEFT*3.
	var slower:=m.swing(dt,Vector3.DOWN*5.,opposing,Vector3.RIGHT,false,false)
	check(slower.x<0. and slower.length()<Line.new().swing(dt,Vector3.DOWN*5.,opposing,Vector3.RIGHT,false,false).length(),"freno senza inversione")
	m.idle()
	m.drive(dt,Vector2.RIGHT,false,true,.2,5.,8.,true)
	var diagonal:=Vector3(2.,0.,3.)
	for i in 12: m.swing(dt,Vector3.DOWN*5.,diagonal,Vector3.RIGHT,false,false)
	var boost:=m.swing(dt,Vector3.DOWN*5.,diagonal,Vector3.RIGHT,false,false)
	check(boost.x>diagonal.x and boost.length()>diagonal.length() and absf(boost.y)<.0001,"spinta verso lo sguardo")
	m.idle()
	for i in 300:
		var iv:=Vector2(-1. if v.x<=0. else 1.,0.)
		m.drive(dt,iv,false,true,.2,5.,8.,true)
		v=m.swing(dt,x,v,Vector3.RIGHT,false,false)
		x+=m.solve(dt,x,v+Vector3.DOWN*11.*dt,5.,5.,.2)*dt
		v=m.end_velocity
		if i%15==0 and i<=270: print(i," XY ",Vector2(x.x,x.y)," V ",Vector2(v.x,v.y))
		best=maxf(best,v.x)
	check(best>4.5,"spinta")
	print("migliore ",best)
	m.idle()
	m.solve(dt,Vector3.DOWN*8.,Vector3.DOWN*13.,8.,8.,.3)
	check(m.catch_speed>12.,"strappo singolo")
	var passive:=coast(false)
	var braked:=coast(true)
	print("Residuo a 4 secondi ",passive," / ",braked)
	check(braked<passive*.2 and passive<5.,"smorzamento")
	print("ERRORI ",bad)
	quit(bad)



## Da fermi: tenere il tasto da' poco, premerlo a tempo fa crescere il dondolio; girando lo sguardo cambia piano.
func push_from_rest():
	var dt:=1./60.
	for mode in 3:
		var m:=Line.new(); var x:=Vector3.DOWN*5.06; var v:=Vector3.ZERO; var top:=0.; var first:=0.; var side:=0.
		for i in 900:
			var key:=1. if mode==0 else (-1. if v.x<-.05 else 1.)
			var dir:=Vector3.RIGHT
			if mode==2: key=1.; dir=Vector3.RIGHT if i<40 else Vector3.BACK
			m.drive(dt,Vector2(key,0),false,true,.2,5.,8.,true)
			v=m.swing(dt,x,v,dir,false,false)
			x+=m.solve(dt,x,v+Vector3.DOWN*11.*dt,5.,5.,.2)*dt
			v=m.end_velocity
			top=maxf(top,absf(x.x)); side=maxf(side,x.z)
			if i<100: first=maxf(first,absf(x.x))
		print("spinta ",["tenuta","a tempo","girando"][mode]," prima ",snappedf(first,.01)," massima ",snappedf(top,.01)," di lato ",snappedf(side,.01))
		if mode==0: check(first>.3 and top<1.8,"tenere il tasto da' poco")
		if mode==1: check(top>2.5,"a tempo cresce")
		if mode==2: check(side>.18,"girando si va dove si guarda")

func coast(brake:bool)->float:
	var x:=Vector3.DOWN*5.06
	var v:=Vector3.RIGHT*5.
	var m:=Line.new()
	var dt:=1./60.
	for i in 240:
		m.drive(dt,Vector2(-signf(v.x) if brake else 0.,0.),false,true,.25,5.,8.,true)
		v=m.swing(dt,x,v,Vector3.RIGHT,false,false)
		x+=m.solve(dt,x,v+Vector3.DOWN*11.*dt,5.,5.,.25)*dt
		v=m.end_velocity
	return sqrt(v.x*v.x+11./5.*x.x*x.x)
