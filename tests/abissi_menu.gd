extends Node
var main
var dev
func _ready():
	await get_tree().process_frame
	main._do_host()
	await get_tree().process_frame
	main._cave_ui()
	await get_tree().process_frame
	await get_tree().process_frame
	var buttons=main.ui.find_children("*","Button",true,false)
	for b in buttons:
		print("MENU ",b.text," ",b.get_global_rect())
		if b.text=="Abissi": b.pressed.emit()
	for b in buttons:
		if b.text.begins_with("Salva"): b.pressed.emit();break
	await get_tree().process_frame
	await get_tree().process_frame
	print("CONFIG ",main._depth_scale()," ",main._cave_form())
	assert(main._depth_scale()==5 and main._cave_form()==Vector3i(5,1,1))
	main.profile.cave_scale=3
	main._go(.2)
	for i in 1800:
		if main.game and main.game.player and not main.game.loading(): break
		await get_tree().create_timer(.08).timeout
	if main.game and main.game.gen:
		var g=main.game.gen
		print("READY ",Net.depth_scale," ",Net.size," ",Net.cave_form," ",g.ends.size()," ",g.depth," ",g._main_id==OS.get_thread_caller_id())
		assert(is_equal_approx(Net.size,.6) and g.variety==5 and g._main_id==OS.get_thread_caller_id())
		await get_tree().create_timer(.8).timeout
		print("OK ABISSI")
	else: print("NO LEVEL")
	Net.leave()
	get_tree().quit()

