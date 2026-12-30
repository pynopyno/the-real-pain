extends RefCounted
## Posa additiva in unità del modello. +Z corrisponde al muso.
## Il corpo ruota insieme agli attacchi delle zampe. Le punte a terra restano vincolate.
var pose:=Vector4.ZERO   # altezza, avanzamento, inclinazione, apertura cheliceri
var raise:=0.0
var strike:=0.0
var brace:=0.0
var coil:=0.0
var tuck:=0.0
var extend:=0.0
var rebound:=0.0
var air_height:=0.0
var wind:=0.0
var action:=&""
var age:=0.0
var duration:=0.0
var strength:=1.0
var drop:=false
var facing:=Vector3.ZERO
var reset_contacts:=false
var falling:=0.0
var from_wind:=0.0

func leap(seconds:float, descent:float=0.0) -> void:
	action=&"leap"
	age=0.0
	duration=maxf(0.25,seconds)
	drop=descent>1.2
	strength=clampf(0.74+descent*0.13+duration*0.15,0.8,1.12)
	facing=Vector3.ZERO
	falling=0.0

func land(power:float=1.0) -> void:
	action=&"land"
	age=0.0
	strength=clampf(power,0.55,1.15)
	reset_contacts=true
	falling=0.0

func bite(direction:=Vector3.ZERO) -> void:
	action=&"bite"
	age=0.0
	from_wind=wind
	facing=direction

func fire(web:=false) -> void:
	action=&"web" if web else &"spit"
	age=0.0
	from_wind=maxf(0.8,wind)

func _pulse(t:float,a:float,b:float,c:float,d:float)->float:
	return smoothstep(a,b,t)*(1.0-smoothstep(c,d,t))

func advance(dt:float,anticipation:float,velocity:Vector3,up:Vector3)->void:
	age+=dt
	pose=Vector4.ZERO
	strike=0.0
	brace=0.0
	coil=0.0
	tuck=0.0
	extend=0.0
	rebound=0.0
	air_height=0.0
	if action==&"leap" and age>=duration:
		land(strength)
	elif action==&"" and up.y>0.62:
		# Anche una caduta verticale senza evento di balzo ha un impatto.
		if velocity.y < -3.2 and absf(velocity.dot(up))>velocity.length()*0.72:
			falling=minf(2.5,falling-velocity.y*dt)
		else:
			if falling>0.85 and velocity.y> -1.6: land(0.54+falling*0.26)
			falling=0.0
	else: falling=0.0
	wind=move_toward(wind,anticipation if action==&"" else 0.0,dt*4.4)
	raise=wind
	pose=Vector4(0.115,-0.16,0.40,0.97)*wind
	brace=wind*0.5
	match action:
		&"bite":
			# Anticipazione di prossimità, affondo, chiusura e recupero.
			var load:=maxf(from_wind,0.36)*(1.0-smoothstep(0.0,0.105,age))
			strike=_pulse(age,0.0,0.10,0.16,0.43)
			raise=load+0.32*_pulse(age,0.23,0.34,0.37,0.57)
			brace=strike
			pose=Vector4(0.115,-0.16,0.40,0.0)*raise+Vector4(-0.027,0.39,-0.20,0.0)*strike
			pose.w=maxf(load,_pulse(age,0.0,0.046,0.06,0.14))
			if age>0.57:
				action=&""
				facing=Vector3.ZERO
		&"spit",&"web":
			# Lo sputo dà un colpo secco all'indietro. La tela rimane in tensione.
			var web:=action==&"web"
			var recoil:=_pulse(age,0.0,0.078,0.094,0.32)
			var release:=1.0-smoothstep(0.0,0.085,age)
			var pull:=_pulse(age,0.10,0.23,0.45 if web else 0.25,0.65 if web else 0.46)
			raise=from_wind*release+0.48*recoil+pull*(0.62 if web else 0.10)
			brace=0.72*recoil+pull*0.5
			pose=Vector4(0.115,-0.16,0.40,1.0)*release+Vector4(0.13,-0.29,0.48,0.72)*recoil
			pose+=Vector4(0.02,0.15,0.05,0.3)*pull
			if age>(0.66 if web else 0.47):action=&""
		&"leap":
			var u:=minf(age/duration,1.0)
			coil=0.0 if drop else _pulse(u,0.0,0.12,0.16,0.30)
			var v:=clampf((u-0.15)/0.85,0.0,1.0)
			# La traiettoria di rete è lineare. L'arco corto è solo visivo.
			air_height=(0.045 if drop else 0.54)*4.0*v*(1.0-v)
			tuck=_pulse(u,0.17,0.40,0.57,0.88)
			extend=_pulse(u,0.08,0.27,0.35,0.58)+_pulse(u,0.64,0.82,0.84,1.0)
			pose=Vector4(air_height-0.155*coil,-0.11*coil,0.24*sin(TAU*v)-0.07*coil,0.2*tuck)
		&"land":
			# Compressione rapida, breve distacco, secondo contatto e assestamento.
			var compress:=_pulse(age,0,0.073,0.08,0.179)
			var u:=clampf((age-0.134)/0.231,0,1)
			rebound=4.0*u*(1.0-u)*strength
			var second:=_pulse(age,0.357,0.406,0.414,0.536)
			var settle:=_pulse(age,0.46,0.542,0.548,0.68)
			coil=(compress+0.53*second)*strength
			pose=Vector4(-0.176*coil+0.184*rebound+0.026*settle,0.05*coil,-0.09*coil+0.055*rebound,0)
			if age>=0.69:action=&""
		_:
			if falling>0.20: extend=0.7

func tip(i:int,base:Vector3,rest:Vector3)->Vector3:
	var j:=i/2
	var side:=1.0 if i%2==0 else -1.0
	var q:=base
	if action==&"leap":
		q=rest
		q.y+=air_height
		q.x*=1.0-0.40*tuck
		q.z+=(-0.34 if j>=2 else 0.29)*extend-0.12*tuck
		q.y+=0.24*tuck+0.14*extend
		if not drop and j==0:
			# Le anteriori cercano la parete, le posteriori si ripiegano.
			q.z+=0.52*tuck
			q.y+=0.26*tuck
			q.x+=0.12*side*tuck
	elif action==&"land":
		q.y+=0.076*rebound
		q.x-=0.075*side*rebound
	elif falling>0.2:
		q=rest+Vector3(side*0.12,0.06,0.0)
	elif j==0:
		q=q.lerp(Vector3(0.66*side,0.82,1.18),raise)
		q=q.lerp(Vector3(0.35*side,-0.20,1.93),strike)
	elif j==1:
		q=q.lerp(Vector3(1.02*side,0.20,1.00),brace)
	return q

# Caduta sul dorso. La quota di rimbalzo è in metri, il tempo dipende dall'urto.
static func corpse(n:MeshInstance3D,rest:PackedVector3Array,elapsed:float,impact:float,dt:float)->float:
	var curl:=smoothstep(0.0,0.48,elapsed)
	var shock:=0.0
	var bounce:=0.0
	if impact>=0.0:
		shock=sin(impact*27.0)*exp(-impact*6.8)
		var u:=clampf(impact/0.255,0,1)
		bounce=0.135*4.0*u*(1.0-u)
		var v:=clampf((impact-0.255)/0.115,0,1)
		bounce+=0.025*4.0*v*(1.0-v)
	var blend:=1.0-exp(-dt*21.0)
	for i in 8:
		var r:=rest[i]
		var q:=r*Vector3(1.0-0.81*curl+0.40*shock,1.0,1.0-0.71*curl)
		q.y-=curl*(0.29+0.045*(i/2))+0.34*shock
		var key:=StringName("toe"+str(i))
		var old=n.get_instance_shader_parameter(key)
		if old is Vector3:q=old.lerp(q,blend)
		n.set_instance_shader_parameter(key,q)
	n.set_instance_shader_parameter("posture",Vector4(0.0,0.0,shock*0.12,0.0))
	return bounce
