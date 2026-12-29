extends "res://tests/meccaniche.gd"
## Salto: tenuto o breve, tasto premuto poco prima di atterrare, danno di caduta invariato.
class Vuoto extends CaveGen:      # tutta aria: serve solo il piano di prova
	func sdf(_p: Vector3) -> float: return -5.0
func jump(bot):
	p.bot = {"x": 1}; await w(0.4); var y0 = p.global_position.y; var top = 0.0; var t = 0.0
	p.bot = bot.duplicate(); p.bot["tap_jump"] = true
	await get_tree().physics_frame; await get_tree().physics_frame; await get_tree().physics_frame
	while not p.is_on_floor() and t < 3: await get_tree().physics_frame; t += 1.0/60; top = maxf(top, p.global_position.y - y0)
	return [top, t]
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.start_expedition(int(dev.a.get("seed","1000")), 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; g.enemies.director.set_physics_process(false); await put(g.gen.start_pos + Vector3.UP*0.3)
	var long = await jump({"jump": true}); var brief = await jump({"jump": false})
	ok("tenuto piu' alto del tocco", long[0] > brief[0] + 0.25, [long, brief]); ok("altezza piena come prima", long[0] > 0.6, long[0])
	# premuto a 0,08 s dall'atterraggio
	p.bot = {"jump": true, "tap_jump": true}; await w(long[1] - 0.05); var air = not p.is_on_floor(); p.bot["tap_jump"] = true; var again = false
	for i in 20: await get_tree().physics_frame; again = again or p.velocity.y > 2.5
	ok("tasto premuto in anticipo vale", air and again, [air, again])
	p.bot = {"x": 1}; await w(1.0); p.global_position += Vector3.UP*1.2; p.bot = {"tap_jump": true}; await w(0.3); ok("niente doppio salto in aria", p.velocity.y <= 0.1, p.velocity.y)
	# salto di corsa in piano e in discesa, su un piano di prova lontano dalla caverna
	var res = []; p.gen = Vuoto.new(1, 1, 0.2)
	for deg in [0.0, 28.0, 40.0]:
		var b = StaticBody3D.new(); var c = CollisionShape3D.new(); var x = BoxShape3D.new(); x.size = Vector3(20, 1, 120); c.shape = x; b.add_child(c); g.add_child(b)
		b.global_position = Vector3(0, 300, 0); b.rotation.x = -deg_to_rad(deg); b.collision_layer = 1
		p.yaw = 0; await put(b.global_transform * Vector3(0, 0.6, 30)); p.stamina = 100
		p.bot = {"fwd": true, "sprint": true, "jump": true}; await w(0.8); var a = p.global_position; var run = Vector2(p.velocity.x, p.velocity.z).length(); p.bot["tap_jump"] = true
		for i in 4: await get_tree().physics_frame
		var t = 0.0
		while not p.is_on_floor() and t < 4: await get_tree().physics_frame; t += 1.0/60
		var d = p.global_position - a; res.append(Vector2(d.x, d.z).length()); print("    pendenza %.0f: corsa %.1f m/s, salto lungo %.1f m, sceso %.1f m, in aria %.2f s" % [deg, run, res[-1], -d.y, t + 0.07]); b.queue_free(); await w(0.1)
	ok("in discesa non si vola lontano", res[1] < res[0] * 1.35 and res[2] < res[0] * 1.5, res)
	print("FALLITI ", fails); get_tree().quit()
