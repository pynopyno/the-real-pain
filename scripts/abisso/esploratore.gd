extends CharacterBody3D
signal percorso(da: Vector3,a: Vector3)
var cam := Camera3D.new()
var luce := SpotLight3D.new()
var flusso
var attivo := false
var bloccato := false

func _ready():
	var c := CollisionShape3D.new()
	var forma := CapsuleShape3D.new()
	forma.radius=.32
	forma.height=1.77
	c.shape=forma
	c.position.y=.9
	add_child(c)
	floor_max_angle=deg_to_rad(52.)
	floor_snap_length=.45
	cam.current=true
	cam.position.y=1.62
	cam.fov=81.
	cam.far=96.
	add_child(cam)
	luce.spot_range=36.
	luce.spot_angle=43.
	luce.spot_attenuation=1.8
	luce.light_energy=10.
	luce.light_color=Color(1.,.92,.76)
	cam.add_child(luce)
	var l := OmniLight3D.new()
	l.omni_range=10.
	l.light_energy=.94
	cam.add_child(l)

func orienta(d: Vector3):
	rotation.y=atan2(-d.x,-d.z)
	cam.rotation.x=-.14

func _unhandled_input(e: InputEvent):
	if not attivo: return
	if e is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		rotation.y-=e.relative.x*.0022
		cam.rotation.x=clampf(cam.rotation.x-e.relative.y*.0022,-1.47,1.47)

func passo(dt: float,dir: Vector3,sprint: bool,salto: bool):
	flusso.segui(self)
	bloccato=not flusso.pronto(position+Vector3.UP) or not flusso.pronto(position+dir*1.6+Vector3.UP)
	if bloccato: return
	var v := dir*(8. if sprint else 4.65)
	velocity.x=move_toward(velocity.x,v.x,dt*34.)
	velocity.z=move_toward(velocity.z,v.z,dt*34.)
	if is_on_floor():
		velocity.y=6.1 if salto else -.2
	else:
		velocity.y=maxf(-23.,velocity.y-16.*dt)
	var prima := position
	move_and_slide()
	percorso.emit(prima,position)

func _physics_process(dt: float):
	if not attivo: return
	var d := Vector3(int(Input.is_key_pressed(KEY_D))-int(Input.is_key_pressed(KEY_A)),0,
		int(Input.is_key_pressed(KEY_S))-int(Input.is_key_pressed(KEY_W)))
	passo(dt,transform.basis*d.normalized(),Input.is_key_pressed(KEY_SHIFT),Input.is_key_pressed(KEY_SPACE))
