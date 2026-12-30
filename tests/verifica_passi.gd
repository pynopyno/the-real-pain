extends SceneTree
const Gait=preload("res://scripts/spider_gait.gd")
var fails:=0
var paths:=0
var checks:=0
var min_contacts:=8
func _initialize():
	call_deferred("_run")

func _run():
	var n:=MeshInstance3D.new()
	root.add_child(n)
	for fps in [30,60,120]:
		var dt:=1.0/float(fps)
		for angle in [0.0,PI*0.5,PI]:
			var base:=Basis(Vector3.RIGHT,angle)
			for size in [Vector2(0.8,5.0),Vector2(1.35,4.6),Vector2(2.2,4.0),Vector2(3.4,4.0),Vector2(1,0.67)]:
				var gait:=Gait.new()
				var steps:=0
				n.transform=Transform3D(base.scaled(Vector3.ONE*size.x),Vector3.ZERO)
				gait.tick(n,dt,false)
				for k in range(fps*5):
					var before:=gait.feet.duplicate()
					var was:=gait.swing.duplicate()
					if k<fps*4:n.position+=base.z*size.y*dt
					gait.tick(n,dt,false)
					var count:=0
					for i in 8:
						if not gait.feet[i].is_finite():fails+=1
						if gait.swing[i]>=0:
							if was[i]<0:steps|=1<<i
							continue
						count+=1
						if was[i]<0:
							checks+=1
							if before[i].distance_to(gait.feet[i])>0.00001:fails+=1
					min_contacts=mini(count,min_contacts)
					if k==fps*5-1 and count!=8:fails+=1
				if steps!=255:fails+=1
				paths+=1
	for fps in [30,60,120]:
		var dt:=1.0/float(fps)
		var gait:=Gait.new()
		n.transform=Transform3D.IDENTITY
		gait.tick(n,dt,false)
		for j in range(fps/2):
			n.position.y-=dt*5.0
			gait.tick(n,dt,false)
		gait.tick(n,dt,false)
		if gait.motion.action!=&"land":fails+=1
		var phases:=0
		for j in fps:
			gait.tick(n,dt,false)
			if gait.motion.pose.x< -0.10:phases|=1
			if gait.motion.pose.x>0.10:phases|=2
			if gait.motion.age>0.39 and gait.motion.pose.x< -0.05:phases|=4
		if phases!=7 or gait.motion.action!=&"":fails+=1
		print("Caduta verticale a ",fps," fps / fasi ",phases," su 7 (maschera)")
	print("Percorsi ",paths," / controlli in appoggio ",checks," / min. appoggi ",min_contacts," / errori ",fails)
	quit(1 if fails or min_contacts<4 else 0)
