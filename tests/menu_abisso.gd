extends "res://tests/meccaniche.gd"
## Con finestra: dal menu si entra nella prova dell'Abisso, si arriva al rifugio, si esce e il menu torna.
func press(root, t) -> bool:
	for b in root.find_children("*", "Button", true, false): if b.is_visible_in_tree() and b.text.begins_with(t): b.pressed.emit(); return true
	return false
func _ready():
	await get_tree().process_frame; main.profile.news = {}; main._to_menu(); await w(1); await dev.shot("ab_menu0")
	main._menu("extra"); ok("pulsante", press(main.ui, "Abisso")); await w(1); var d = main.get_children().filter(func(c): return c.has_method("_parti"))[0]; ok("menu nascosto", not main.ui.visible); await dev.shot("ab_menu1")
	ok("rifugio", press(d, "Prova il primo")); var n = 0
	while d.stato != "esplora" and n < 300: await w(0.1); n += 1
	ok("arrivo", d.stato == "esplora" and d.p.is_on_floor(), d.stato); await w(1); await dev.shot("ab_gioco"); d._mostra(); await w(.3); ok("esce", press(d, "Esci dalla prova")); await w(.6)
	ok("menu tornato", main.ui.visible and not is_instance_valid(d)); await dev.shot("ab_menu2"); print("FALLITI ", fails); get_tree().quit()
