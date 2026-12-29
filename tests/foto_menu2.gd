extends "res://tests/meccaniche.gd"
## Menu con ogni corpo (con finestra). Finiscono in user://
func _ready():
	await get_tree().process_frame
	var old = main.profile.reject
	for b in range(5): main.profile.reject = b; main._to_menu(); await w(0.4); await dev.shot("menu_corpo%d" % b)
	main.profile.reject = old; get_tree().quit()
