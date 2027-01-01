extends Node
var main
var dev
func _ready():
	await get_tree().process_frame
	main._to_menu()
	for i in 12:await get_tree().process_frame
	await dev.shot("menu_prova")
	main._menu("extra")
	for button in main.ui.find_children("*","Button",true,false):
		if button.text=="Corda": button.pressed.emit()
	for i in 8:await get_tree().process_frame
	var demo=main.get_node_or_null("Pendolo")
	if not demo or main.ui.visible:
		print("FAIL ingresso")
		get_tree().quit(1)
		return
	demo.scene(3)
	for i in 174:await get_tree().process_frame
	print("Presa ",demo.a.mode," scala ",Engine.time_scale)
	var ok=demo.a.mode==Player.M.CLIMB
	await dev.shot("scena_presa")
	var e=InputEventKey.new()
	e.pressed=true
	e.keycode=KEY_F
	demo._input(e)
	ok=ok and demo.demo_free
	e.keycode=KEY_ESCAPE
	demo._input(e)
	for i in 8:await get_tree().process_frame
	print("Menu ",main.ui.visible," tempo ",Engine.time_scale," prove ",ok)
	get_tree().quit(0 if main.ui.visible and Engine.time_scale==1. and ok else 1)


