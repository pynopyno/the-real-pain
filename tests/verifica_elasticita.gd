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
	check(m.swing(dt,Vector3.DOWN*5.,Vector3.ZERO,Vector3.RIGHT,false,false)==Vector3.ZERO,"nessuna spinta da fermo")
	for j in range(1,3):
		var v0:Vector3=[Vector3(-3,0,0),Vector3(0,0,4),Vector3(0,-4,0)][j]
		var free:=Line.new()
		check(m.swing(dt,Vector3.DOWN*5.,v0,Vector3.RIGHT,false,false).is_equal_approx(free.swing(dt,Vector3.DOWN*5.,v0,Vector3.RIGHT,false,false)),"nessuna sterzata")
	var opposing := Vector3.LEFT*3.
	var slower:=m.swing(dt,Vector3.DOWN*5.,opposing,Vector3.RIGHT,false,false)
	check(slower.x<0. and slower.length()<Line.new().swing(dt,Vector3.DOWN*5.,opposing,Vector3.RIGHT,false,false).length(),"freno senza inversione")
	m.idle()
	m.drive(dt,Vector2.RIGHT,false,true,.2,5.,8.,true)
	var diagonal:=Vector3(2.,0.,3.)
	for i in 12: m.swing(dt,Vector3.DOWN*5.,diagonal,Vector3.RIGHT,false,false)
	var boost:=m.swing(dt,Vector3.DOWN*5.,diagonal,Vector3.RIGHT,false,false)
	check(boost.cross(diagonal).length()<.0001 and boost.length()>diagonal.length(),"stesso piano")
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
	m.idle()
	m.solve(dt,Vector3.DOWN*8.,Vector3.DOWN*13.,8.,8.,.3)
	check(m.catch_speed>12.,"strappo singolo")
	var passive:=coast(false)
	var braked:=coast(true)
	print("Residuo a 4 secondi ",passive," / ",braked)
	check(braked<passive*.2 and passive<5.,"smorzamento")
	print("ERRORI ",bad)
	quit(bad)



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
