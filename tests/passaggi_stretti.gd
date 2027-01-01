extends SceneTree
func _init():
	var args := OS.get_cmdline_user_args()
	var primo := int(args[0]) if args.size()>0 else 1000
	var ultimo := int(args[1]) if args.size()>1 else primo+9
	var taglia := float(args[2]) if args.size()>2 else 1.0
	for s in range(primo,ultimo+1):
		var g = load("res://scripts/cave_gen.gd").new(s, 1, taglia)
		var bad = 0; var worst=99.0; var info=""
		for i in g._pa.size():
			var L = g._ab[i].length()
			var r0=min(g._ra[i],g._rb[i])
			for j in int(L/0.5):
				var p = g._pa[i]+g._ab[i]*(j*0.5/L)
				# miglior passaggio nella sezione
				var best=-9.0
				var d=g._ab[i].normalized(); var u=d.cross(Vector3.UP if abs(d.y)<0.9 else Vector3.RIGHT).normalized(); var w=u.cross(d)
				for a in 8:
					for q in [0.0,0.4,0.8]:
						best=max(best,-g.sdf(p+(u*cos(a*0.785)+w*sin(a*0.785))*q*r0))
				if best<0.5: bad+=1
				if best<worst: worst=best; info="r%.1f fl%.2f te%.1f y%d"%[r0,g._fl[i],g._te[i],int(p.y)]
		print(s," punti stretti ",bad," peggiore ",worst," ",info)
	quit()
