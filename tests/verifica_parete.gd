extends Node3D
class Tester extends Player:
	func _ready():
		cap.height=1.75
		cap.radius=.34
		col.shape=cap
		col.position.y=.875
		add_child(col)
		cam=Camera3D.new()
		add_child(cam)
		set_process(false)
		set_physics_process(false)

func solid(center:Vector3,size:Vector3)->StaticBody3D:
	var piece:=StaticBody3D.new()
	var shape:=BoxShape3D.new()
	shape.size=size
	var hit:=CollisionShape3D.new()
	hit.shape=shape
	piece.add_child(hit)
	piece.position=center
	add_child(piece)
	return piece

func _ready():
	var p:=Tester.new()
	add_child(p)
	solid(Vector3(0.,0.,-1.),Vector3(10.,3.,2.))
	var stop:=solid(Vector3(.58,2.,-.3),Vector3(.32,1.,1.))
	await get_tree().physics_frame
	await get_tree().physics_frame
	var errors:=0
	var cases:=0
	for ix in 181:
		var n:=Vector3.BACK.rotated(Vector3.UP,deg_to_rad(ix*.5))
		for j in 17:
			p.yaw=deg_to_rad(45.*j)
			p.cam.rotation.y=p.yaw
			if p.wall_axis(n).dot(Vector3.UP.cross(n))<.999:errors+=1
			cases+=1
	for signum:float in [-1.,1.,1.]:
		p.global_position=Vector3(0.,0.,.52)
		p.mode=Player.M.MANTLE
		p.bot={"left":signum<0.,"right":signum>0.}
		p._mantle={"t":0.,"a":p.global_position,"mid":Vector3(0,1.64,.52),"b":Vector3(0,1.54,-.54),"climb":true,"axis":Vector3.RIGHT,"shift":0.}
		for i in 34:
			p.yaw=deg_to_rad(i*11.)
			p.cam.rotation.y=p.yaw
			var x:=p.position.x
			p._do_mantle(1./60.)
			if (p.position.x-x)*signum<-.00001: errors+=1
		var m:=signum*p.position.x
		print("Lato ",signum," ostacolo ",is_instance_valid(stop)," delta ",p.position)
		if signum>0. and is_instance_valid(stop):
			if m>.10: errors+=1
			stop.queue_free()
			await get_tree().physics_frame
			await get_tree().physics_frame
		elif m<.46:errors+=1
		p.yaw=PI
		if p._walk_basis(signum).x.dot(Vector3.RIGHT)<.999:errors+=1
		p._walk_basis(0.)
		if p._walk_basis(signum).x.dot(Vector3.LEFT)<.999:errors+=1
	print("Assi ",cases," errori ",errors)
	get_tree().quit(errors)


