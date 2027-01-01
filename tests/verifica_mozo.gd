extends Node
func _ready() -> void:
	var all_names := ["umano", "goblin", "troll", "talpa", "z_umano", "z_goblin", "z_troll", "z_talpa", "guardiano", "colosso"]
	for i in 10:
		var av := Avatar.new()
		var z := i>=4
		var kin := 2 if i==8 else (1 if i==9 else i%4)
		var uid := 40000 if i==9 else 35000 if i==8 else 30000+i if z else i+1
		var state := [Vector3.ZERO,0.,0.,0,true,"zed" if z else "",100.,0,PackedVector3Array(),0.,Vector3.BACK]
		av.zed = z
		av.ext = state
		add_child(av)
		av.setup(uid, Body.ZED if z else Color.WHITE,"",kin)
		av.set_process(false)
		var b := av._man
		assert(b.sk.get_bone_count()==62)
		assert(b._scenes.has(all_names[i]))
		assert(b.get_child(0).scene_file_path=="res://assets/mozo/%s.glb" % all_names[i])
		assert(b._tool == null)
		assert(b.cane==false and b.stoop <= .18)
		for a in ["Idle","Idle_Gun","Run","Run_Back","Run_Left","Run_Right","Walk","Death","HitRecieve"]:
			assert(b.an.has_animation(a))
		for j in 35:
			if j==5 and z: state[5]="lunge"
			if j==12 and z: av.zed_strike(true)
			if j==24: av.flinch(Vector3(0,0,1),.7,Vector3(0.,1.4,0.))
			av._process(1./30.)
			assert(b.head.is_finite())
			if z:
				assert(not av._light.visible and not av._bulb.visible)
				assert(av._eyes.get_child_count()==2)
				assert(av._eyes.transform.origin.distance_to(b.head)<.33)
			else:
				assert(av._light.visible and av._bulb.visible)
		av.down = true
		av._process(1./30.)
		assert(b._now=="Death")
		if z: assert(not av._eyes.visible)
		print("OK ",all_names[i],"  ossa=",b.sk.get_bone_count(),"  clip=",b.an.get_animation_list().size(),"  occhi=",av._eyes.get_child_count(),"  torcia=",av._light.visible)
		av.free()
	get_tree().quit()
