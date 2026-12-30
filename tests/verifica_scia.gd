extends Node3D
var errors:=0

func _ready():
	call_deferred("test")

func test():
	var shots:=Shots.new()
	add_child(shots)
	shots.set_physics_process(false)
	shots.set_process(false)
	var spider:=MeshInstance3D.new()
	add_child(spider)
	for fps in [30,60,120]:
		var dt:=1.0/float(fps)
		for index in 3:
			spider.position=Vector3.ZERO
			var axis:Vector3=[Vector3.BACK,Vector3.DOWN,Vector3.RIGHT][index]
			shots.trail(index,Vector3.ZERO,axis*7.0,0.65,spider)
			var r:Dictionary=shots._trails.back()
			shots._update_trails(dt)
			if r.n.visible:errors+=1
			for i in range(1,int(fps*0.52)):
				spider.position=axis*float(i)*dt*11.0
				shots._update_trails(dt)
				if not r.n.visible or r.points.back().distance_to(shots._tail(spider))>0.0001:errors+=1
				if r.points.size()>64:errors+=1
			for i in fps:shots._update_trails(dt)
			if not shots._trails.is_empty():errors+=1
	shots.trail(0,Vector3.ZERO,Vector3.BACK*5,0.45,spider)
	spider.free()
	shots._update_trails(0.01)
	if not shots._trails.is_empty():errors+=1
	shots.trail(2,Vector3.ZERO,Vector3.ZERO)
	if not shots._trails.is_empty():errors+=1
	shots.trail(1,Vector3.ZERO,Vector3.RIGHT*8)
	var fallback:Dictionary=shots._trails.back()
	shots._update_trails(fallback.len*0.5)
	if not fallback.n.visible or absf(fallback.points.back().x-4.0)>0.001:errors+=1
	print("SCIA 30/60/120 fps, tre taglie, arresto, bersaglio rimosso, evento legacy. Errori ",errors)
	get_tree().quit(1 if errors>0 else 0)
