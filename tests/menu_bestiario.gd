extends Node
var main
var dev
func _ready():
	await get_tree().process_frame
	main._to_menu()
	for i in 12:await get_tree().process_frame
	await dev.shot("menu_wild")
	main._menu("extra")
	for button in main.ui.find_children("*","Button",true,false):
		if button.text=="Bestiario":button.pressed.emit()
	for i in 10:await get_tree().process_frame
	var demo=main.get_node_or_null("Bestiario")
	if not demo or main.ui.visible:
		print("FAIL ingresso")
		get_tree().quit(1)
		return
	for i in 9:
		demo.command(1)
		demo.command(0)
		for j in 10:await get_tree().process_frame
	await dev.shot("wild_menu_card")
	demo.command(2)
	for i in 4:await get_tree().process_frame
	print("Menu ripristinato ",main.ui.visible)
	get_tree().quit(0 if main.ui.visible else 1)

