extends "res://tests/meccaniche.gd"
## Corpi in ogni posa, con finestra e luce di servizio. Finiscono in user://
func _ready():
	await get_tree().process_frame
	for c in main.find_children("*", "", true, false): if c is CanvasItem or c is CanvasLayer: c.visible = false
	var W = Node3D.new(); get_tree().root.add_child(W); var cam = Camera3D.new(); cam.fov = 38; W.add_child(cam); cam.make_current()
	var env = WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.25,0.27,0.3); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_energy = 0.5; W.add_child(env)
	var l = DirectionalLight3D.new(); l.rotation = Vector3(-0.8, 2.6, 0); W.add_child(l)
	if dev.a.has("schiera"): await schiera(W, cam); return
	if dev.a.has("test"): await prova(W, cam); return
	var P = [["walk",Vector3.ZERO,false,0.0,""],["walk",Vector3(0,0,-1.5),false,0.0,""],["walk",Vector3(0,0,-5),false,0.0,""],["walk",Vector3.ZERO,false,0.0,"pistol"],["walk",Vector3(0,0,-3.6),false,0.5,"shotgun"],["walk",Vector3.ZERO,true,0.0,"pistol"],["climb",Vector3(1,0,0),false,0.4,""],["hang",Vector3.ZERO,false,0.0,""]]
	for view in 2:
		for set in 2:
			var all = []
			for i in 8:
				var b = Body.make(i % 4, [Color(0.75,0.12,0.08), Color(0.15,0.35,0.7)][i%2]); W.add_child(b); b.position = Vector3(3.9 - i*1.12, 0, 0); b.rotation.y = 0.5 if view == 0 else -1.35; all.append(b)
				for k in ["pistol","shotgun"]: var gn = Node3D.new(); ViewModel.build_gun(gn, k); b.add_child(gn); gn.visible = false; gn.name = k
			for f in 50:
				await get_tree().process_frame
				for i in 8:
					var q = P[i]; var t = all[i].pose(0.03, q[0], q[1], q[2], q[3], 0.0, q[4]); if q[4]: all[i].get_node(q[4]).visible = true; all[i].get_node(q[4]).transform = t
			cam.position = Vector3(0, 1.1, -7.6); cam.rotation = Vector3(0, PI, 0); await get_tree().process_frame; await dev.shot("corpi_%d%d" % [view, set])
			if view == 0 and set == 1: print("testa ", all[6].head, " petto ", all[6].chest)
			for b in all: b.queue_free()
	for i in 8: var b = Body.make(i % 4, Color(0.55,0.07,0.05)); W.add_child(b); b.fall(); b.position = Vector3(3.4 - (i%4)*2.2, 0, (i/4)*2.4)
	cam.position = Vector3(0, 4.5, -4.5); cam.look_at_from_position(cam.position, Vector3(0,0,1)); await w(0.3); await dev.shot("corpi_morti"); get_tree().quit()
func prova(W, cam):
	var n = int(dev.a.test)      # indice del corpo
	# davanti, tre quarti, lato, dietro, poi in movimento
	var P = [["walk",Vector3.ZERO,false,0.0,"",0.0],["walk",Vector3.ZERO,false,0.0,"",0.6],["walk",Vector3.ZERO,false,0.0,"",-1.4],["walk",Vector3.ZERO,false,0.0,"",2.6],["walk",Vector3(0,0,-4),false,0.0,"",-1.2],["walk",Vector3.ZERO,false,0.0,"pistol",-0.9],["walk",Vector3.ZERO,true,0.0,"shotgun",-0.9],["climb",Vector3(1,0,0),false,0.4,"",2.4]]
	var all = []
	for i in 8:
		var b = Body.make(n % 4, Color(0.62,0.12,0.07)); W.add_child(b); b.position = Vector3(1.75 - (i%4)*1.17, 0, 0) + Vector3(100, 0, 0)*(i/4); b.rotation.y = P[i][5]; all.append(b)
		for k in ["pistol","shotgun"]: var gn = Node3D.new(); ViewModel.build_gun(gn, k); b.add_child(gn); gn.visible = false; gn.name = k
	for f in 50:
		await get_tree().process_frame
		for i in 8: var q = P[i]; var t = all[i].pose(0.03, q[0], q[1], q[2], q[3], 0.0, q[4]); if q[4]: all[i].get_node(q[4]).visible = true; all[i].get_node(q[4]).transform = t
	cam.fov = 27
	for k in 2: cam.position = Vector3(100*k, 0.95, -4.6); cam.rotation = Vector3(0, PI, 0); await get_tree().process_frame; await dev.shot("t%d_%d" % [n, k])
	var hd = all[1].to_global(all[1].head); cam.position = hd + Vector3(0.0, 0.0, -1.5); cam.look_at(hd + Vector3(0,-0.02,0)); await get_tree().process_frame; await dev.shot("t%d_viso" % n); get_tree().quit()
	
func schiera(W, cam):
	# i quattro del disegno, nello stesso ordine
	var all = []; var y = [0.55, 0.45, -0.75, 0.1]
	for i in 4: var b = Body.make(i, Body.ZED if dev.a.has("zombie") else Body.FOE if dev.a.has("nemici") else Color(0.62,0.12,0.07)); W.add_child(b); b.position = Vector3(1.75 - i*1.15, 0, 0); b.rotation.y = y[i]; all.append(b)
	for f in 40:
		await get_tree().process_frame
		for b in all: b.pose(0.03, "walk", Vector3.ZERO, false, 0.0, 0.0, "")
	cam.fov = 30; cam.position = Vector3(0, 0.95, -4.7); cam.rotation = Vector3(0, PI, 0); await get_tree().process_frame; await dev.shot("schiera" + ("_zombie" if dev.a.has("zombie") else "")); get_tree().quit()
