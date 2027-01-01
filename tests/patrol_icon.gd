extends SceneTree
## godot --headless --path . -s res://tests/patrol_icon.gd
var checks := 0
var failures := 0

func check(ok:bool,what:String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var icons=load("res://scripts/patrol_icon.gd")
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(0,1.5,0)
	cam.current=true
	var v=load("res://scripts/avatar.gd").new()
	root.add_child(v)
	v.ext=[Vector3(0,0,-6),0.0,0.0,0,false,"",100.0,0,PackedVector3Array(),0.0,Vector3.BACK]
	v.position=v.ext[0]
	v.apply(v.ext)
	v.setup(10001, Color.GRAY, "Nascosto",1)
	icons.update(v,"hostile",false)
	var icon=v.get_node("PatrolIcon")
	check(not v._tag.visible and icon is Sprite3D,"sostituzione etichetta")
	check(icon.fixed_size and not icon.no_depth_test and icon.billboard==BaseMaterial3D.BILLBOARD_ENABLED,"billboard e profondità")
	var skull=icon.texture
	icons.update(v,"hostile",true)
	check(icon.texture!=skull,"capo ostile")
	icons.update(v,"trade",false)
	var flag=icon.texture
	check(flag!=skull,"bandiera")
	for state in ["friend","yield","flee"]:
		icons.update(v,state,false)
		check(icon.texture==flag,"bandiera "+state)
	icons.update(v,"friend",true)
	check(icon.texture!=flag and icons._images.size()==4,"capo neutrale e cache")
	icons.update(v,"hostile",false)
	check(icon.texture==skull and v.get_node("PatrolIcon")==icon,"riuso sprite")
	await create_timer(.35).timeout
	check(icon.visible,"in vista")
	var height:float=icon.position.y
	var units:float=icon.pixel_size
	v.ext[3]=20
	await create_timer(.45).timeout
	check(icon.position.y<height-.08,"segue la testa accovacciata")
	v.ext[0].z=-15.0
	v.apply(v.ext)
	await create_timer(.3).timeout
	check(is_equal_approx(units,icon.pixel_size),"dimensione costante")
	var wall:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(4,4,0.3)
	shape.shape=box
	wall.add_child(shape)
	wall.position=Vector3(0,1,-3)
	root.add_child(wall)
	await create_timer(.35).timeout
	check(not icon.visible,"roccia fra camera e attore")
	wall.queue_free()
	await create_timer(.35).timeout
	check(icon.visible,"riemerge da dietro la parete")
	v.queue_free()
	cam.queue_free()
	await process_frame
	print("PATROL ICON checks=",checks," failed=",failures)
	quit(1 if failures else 0)
