extends RefCounted
## Sintesi visiva locale. Il transform del corpo viene dalla simulazione già esistente.
## +Z è il muso. Le zampe di destra sono pari, a partire dalla coppia anteriore.
const STRIDE := 1.04
const SWING := 0.435
const HEIGHT := [0.225,0.177,0.164,0.193]
const PARAM := [&"toe0",&"toe1",&"toe2",&"toe3",&"toe4",&"toe5",&"toe6",&"toe7"]
var rest := PackedVector3Array()
var feet := PackedVector3Array()
var starts := PackedVector3Array()
var goals := PackedVector3Array()
var swing := PackedFloat32Array()
const Motion=preload("res://scripts/spider_motion.gd")
var motion:=Motion.new()
var impact:=preload("res://scripts/spider_impact.gd").new()

func receive_hit(n:MeshInstance3D,at:Vector3,direction:Vector3,force:float)->void:
	var d:=n.global_basis.orthonormalized().inverse()*direction
	impact.strike(n.to_local(at),d,force)
var pending := 0
var previous := Transform3D.IDENTITY
var initialized := false
var phase := 0.0
var energy := 0.0
var stopped := 0.0
var settling := 0
var clock := 0.0
var last_up := Vector3.UP
var scale := 1.0
var near_ground := false
var ray := PhysicsRayQueryParameters3D.new()

func _init(offset:=0.0) -> void:
	clock=offset
	ray.collision_mask=1
	for i in 8:
		var j:=i/2
		var side:=1.0 if i%2==0 else -1.0
		var a:=lerpf(0.95,-0.95,j/3.0)
		var d:=Vector3(cos(a)*side,0,sin(a))
		rest.append(Vector3(0.17*side,-0.32,0.12+0.10*(1.5-j))+d*(1.12 if j==0 or j==3 else 0.98))
		feet.append(Vector3.ZERO)
		starts.append(Vector3.ZERO)
		goals.append(Vector3.ZERO)
		swing.append(-1.0)

func _reset(t: Transform3D) -> void:
	initialized=true
	previous=t
	phase=-0.001
	stopped=0.0
	settling=0
	energy=0.0
	for i in 8:
		feet[i]=t*rest[i]
		starts[i]=feet[i]
		goals[i]=feet[i]
		swing[i]=-1.0
	pending=255

# Chiamata solo nel tick fisico. Una sonda per nuovo appoggio, solo sullo scenario vicino.
func sample_floor(space: PhysicsDirectSpaceState3D) -> void:
	if not pending or not near_ground: return
	for i in 8:
		if not (pending & (1<<i)): continue
		var q:=goals[i]
		ray.from=q+last_up*(0.39*scale)
		ray.to=q-last_up*(0.42*scale)
		var hit:=space.intersect_ray(ray)
		if hit.is_empty() or (hit.normal as Vector3).dot(last_up)<0.42: continue
		var contact: Vector3=hit.position
		var h: float=clampf((contact-q).dot(last_up),-0.31*scale,0.30*scale)
		goals[i]=q+last_up*h
		if swing[i]<0.0: feet[i]=goals[i]
	pending=0

func tick(n: MeshInstance3D,dt: float,nearby:=true,anticipation:=0.0) -> void:
	if dt<=0.0: return
	var t:=n.global_transform
	scale=maxf(0.01,t.basis.y.length())
	last_up=t.basis.y/scale
	near_ground=nearby
	if not initialized or previous.origin.distance_to(t.origin)>scale*1.35 or dt>0.22:
		_reset(t)
	motion.advance(dt,anticipation,(t.origin-previous.origin)/(scale*dt),last_up)
	if motion.reset_contacts:
		_reset(t)
		motion.reset_contacts=false
	var inv:=t.affine_inverse()
	var delta: Vector3=(t.origin-previous.origin).slide(last_up)
	var rot:=previous.basis.z.signed_angle_to(t.basis.z,last_up)
	var travel:=delta.length()/scale+absf(rot)*1.12
	var advance:=minf(travel/STRIDE,0.42)
	var moving:=travel>dt*0.024
	var old:=phase
	if moving:
		stopped=0.0
		phase+=advance
	else:
		stopped+=dt
	# Dopo la frenata accorcia le falcate residue con due piccoli passi alternati.
	var settle_group:=-1
	if stopped>0.09:
		var grounded:=true
		for k in 8:
			if swing[k]>=0.0: grounded=false
		if grounded:
			for k in 8:
				if (feet[k]-t*rest[k]).slide(last_up).length()>0.105*scale:
					settle_group=(k+k/2)%2
					break
			if settle_group<0: phase=-0.001
	clock=fmod(clock+dt*2.7,TAU)
	energy=move_toward(energy,clampf(travel/dt*1.55,0.0,1.0),dt*6.5)
	var bob:=sin(clock)*0.007*(1.0-energy)-cos(phase*TAU*2.0)*0.018*energy
	var pose:=motion.pose
	pose.x+=bob
	pose=impact.advance(dt,pose,motion.action==&"leap")
	n.set_instance_shader_parameter(&"impulse",impact.displacement)
	n.set_instance_shader_parameter(&"posture",pose)
	if motion.action==&"leap" or motion.falling>0.20:
		pending=0
		previous=t
		for k in 8:n.set_instance_shader_parameter(PARAM[k],impact.toe(k,motion.tip(k,rest[k],rest[k])))
		return
	for i in 8:
		var j:=i/2
		# Coppie diagonali opposte, con un piccolo ritardo dalle anteriori alle posteriori.
		var offset:=float((i+j)%2)*0.5+float(j)*0.014
		var pin:=t*rest[i]
		var error:=(feet[i]-pin).slide(last_up).length()/scale
		var begin:=moving and floorf(old-offset)!=floorf(phase-offset)
		var settle:=settle_group==(i+j)%2 and error>0.105
		if swing[i]<0.0 and (begin or error>0.59 or settle):
			if settle: settling|=1<<i
			else: settling&=~(1<<i)
			starts[i]=feet[i]
			swing[i]=minf(fposmod(phase-offset,1.0),advance) if begin else 0.0
			# Anticipazione nella direzione del passo, comprese curve e spostamenti di lato.
			var tangent:=delta+last_up.cross(t.basis*rest[i])*rot
			var stride:=(tangent/maxf(travel,0.0001)).limit_length(scale)*STRIDE
			var reach:=(0.5+SWING*0.5-swing[i])*minf(1.0,advance/(dt*0.96))
			goals[i]=pin+stride*reach if not settle else pin
			if nearby: pending|=1<<i
		elif swing[i]>=0:
			swing[i]+=maxf(advance,dt*(2.45 if not moving or settling & (1<<i) else 0.96))
		if swing[i]>=0:
			var u:=minf(swing[i]/SWING,1.0)
			if not moving and not (settling & (1<<i)):
				# Completa il passo già iniziato senza rilanciare il gruppo opposto.
				goals[i]=goals[i].lerp(pin+last_up*(goals[i]-pin).dot(last_up),minf(1,dt*13.0))
			var arc:=sin(PI*u)*(0.55 if settling & (1<<i) else 1.0)
			var ease:=u*u*(3.0-2.0*u)
			feet[i]=starts[i].lerp(goals[i],ease)+last_up*(arc*arc*scale*float(HEIGHT[j]))
			if u>=1.0:
				swing[i]=-1.0
				feet[i]=goals[i]
		var local:=inv*feet[i]
		if absf(local.y+0.32)>0.62 or local.distance_to(rest[i])>0.97:
			feet[i]=pin
			goals[i]=pin
			swing[i]=-1.0
			local=rest[i]
			if nearby: pending|=1<<i
		n.set_instance_shader_parameter(PARAM[i],impact.toe(i,motion.tip(i,local,rest[i])))
	if phase>=1: phase-=1.0
	previous=t
