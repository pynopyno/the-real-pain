extends RefCounted
## Velocità positive in discesa. I metri filati restano distinti dall'allungamento.
const UP := Bal.ROPE_UP
const DOWN := Bal.ROPE_DOWN
const FAST := Bal.ROPE_DOWN_FAST
# Fine corsa: dopo il precarico statico entra in trazione la parte cedevole.
# Coefficienti per metro di estensione extra. Il ritorno è più smorzato.
const END_K := 16.1
const END_PROGRESS := 14.0
const END_BRAKE := 1.68
const END_RETURN := 7.6
const START := 3.0      ## m/s² del colpo di reni da fermi
var end_travel := false
var rate := 0.0
var feed := 0.0
var push := 0.0
var pumping := 0.0
var braking := 0.0
var brake_only := false
var axis := Vector3.ZERO      ## dove si spingeva un attimo fa
var kick := 1.0              ## spinta di partenza rimasta: si spende tenendo il tasto, torna lasciandolo
var distance := 0.0
var grip := false
var catch_speed := 0.0
var stretch := 0.0
var end_velocity := Vector3.ZERO
var loaded := false
var lockout := 0.0
var driven := false
var axial := 0.0

func idle() -> void:
	end_travel = false
	rate = 0.
	feed = 0.
	push = 0.
	pumping = 0.
	braking = 0.
	brake_only = false
	axis = Vector3.ZERO
	distance = 0.
	loaded = false
	driven = false
	stretch = 0.
	axial = 0.
	lockout = 0.

func drive(dt:float, iv:Vector2, fast:bool, personal:bool, burden:float, length:float, limit:float, can_climb:bool) -> float:
	driven = true
	var target := 0.
	var up := UP * lerpf(1.,.5,clampf(burden,0.,1.)) * (.6 if personal else 1.)
	if iv.y > 0. and can_climb: target = -up
	elif iv.y < 0.: target = FAST if fast else DOWN
	# La velocità di svolgimento cresce meno rapidamente della caduta libera.
	var accel := 8.6 if target > rate else (16. if rate > .05 else 7.)
	var old := rate
	rate = move_toward(rate,target,accel*dt)
	if not can_climb: rate = maxf(rate,0.)
	var step := (old+rate)*.5*dt
	var bottom := maxf(.4,limit)
	var top := minf(length,1.)
	var rest := clampf(length+step,minf(top,bottom),bottom)
	feed = rest-length
	if rest>=bottom and feed>0. and loaded: end_travel=true
	if (rest >= bottom and rate > 0.) or (rest <= top and rate < 0.): rate = 0.
	grip = false
	if feed < 0.:
		distance += -feed
		if distance >= .74:
			distance -= .74
			grip = true
	if push != iv.x: brake_only = false
	push = iv.x
	return rest

func swing(dt:float, pos:Vector3, vel:Vector3, right:Vector3, wall:bool, sprint:bool) -> Vector3:
	var n := pos.normalized()
	var tangent := vel.slide(n)
	# La spinta va dove si guarda (0.42, richiesta del committente): `right` per `push` è la direzione chiesta.
	var want := right*push
	if want.dot(axis) < .5:      # tasto nuovo, o sguardo girato di molto
		brake_only = false
		if want != Vector3.ZERO: kick = maxf(kick,.7)
		axis = want
	var aim := want.slide(n).normalized()
	var speed := tangent.length()
	var direction := tangent.normalized()
	var along := tangent.dot(want)
	# Un tasto usato per frenare non rilancia al giro successivo.
	if along < -.12: brake_only = true
	var alignment := smoothstep(.18,.80,absf(direction.dot(right)))
	var phase := smoothstep(.2,1.8,along)
	var gain := 0. if brake_only else phase*(1.-smoothstep(5.5,8.5,speed))
	pumping = minf(gain,lerpf(pumping,gain,1.-exp(-dt*9.)))
	var oppose := smoothstep(.015,.42,-along)*alignment
	braking = minf(oppose,lerpf(braking,oppose,1.-exp(-dt*14.)))
	# Da fermi un colpo di reni: poco, e finisce. Il resto lo fa il tempo giusto.
	var start := kick*(1.-smoothstep(.8,2.,along)) if push != 0. and not brake_only else 0.
	kick = maxf(0.,kick-dt*2.2) if push != 0. else minf(1.,kick+dt*1.4)
	var drag := (.62 if wall else .34)+.012*speed+2.6*clampf(-rate/UP,0.,1.)
	drag += 2.15*braking
	return vel + tangent*(exp(-dt*drag)-1.) + aim*dt*(pumping*(4.4 if sprint else 3.65)+start*START)

## Molla solo in trazione. Ogni sotto-passo segue la direzione pivot-petto.
## Velocità media al motore di collisione, velocità istantanea al passo successivo.
func solve(dt:float, pos:Vector3, vel:Vector3, rest:float, paid:float, burden:float) -> Vector3:
	var count := maxi(1,ceili(dt*240.))
	var h := dt/count
	var x := pos
	var v := vel
	var omega := lerpf(17.,12.5,smoothstep(1.,10.,paid))/sqrt(1.+.32*clampf(burden,0.,1.4))
	var damp := .82*omega
	var preload_m := Bal.GRAVITY/(omega*omega)
	var load_scale := 1.04/(1.+.16*clampf(burden,0.,1.4))
	var start := rest-feed
	var reel := feed/dt
	var g := Vector3.DOWN*Bal.GRAVITY if driven else Vector3.ZERO
	v -= g*dt
	lockout = maxf(0.,lockout-dt)
	catch_speed = 0.
	for i in count:
		var l := start + feed*float(i)/count
		var d := x.length()
		var n := x/maxf(d,.001)
		v += g*h
		var outward := v.dot(n)-reel
		var ext := d-l
		if ext >= 0.:
			if not loaded and lockout <= 0. and outward>3.:
				catch_speed = outward
				lockout = .6
			loaded = true
			var tension := maxf(0.,omega*omega*ext+damp*outward)
			if end_travel and ext>preload_m:
				var extra := ext-preload_m
				var spring := extra*(END_K+END_PROGRESS*extra)
				# Il limite progressivo protegge le prese dopo discese molto cariche.
				var buffer := clampf(ext-.965,0.,.20)
				var drag := END_BRAKE if outward>=0. else END_RETURN
				var softened := Bal.GRAVITY+load_scale*(spring+outward*drag)+buffer*buffer*3000.
				tension = minf(tension,maxf(0.,softened))
			v -= n*tension*h
		elif ext < -.085:
			loaded = false
		x += v*h
	end_velocity = v
	axial = v.dot(x.normalized())
	stretch = maxf(0.,x.length()-rest)
	if (stretch<=preload_m and axial<=0.) or not loaded: end_travel=false
	driven = false
	feed = 0.
	return (x-pos)/dt

func sound() -> Vector2:
	var speed := absf(rate)
	var blend := clampf(speed/FAST,0.,1.)
	var gain := smoothstep(.025,.75,speed) * (.095+.31*blend) * (.57 if rate<0. else 1.)
	return Vector2(gain,.70+.56*blend)

