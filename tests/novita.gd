extends "res://tests/meccaniche.gd"
## Riquadro delle novita': voce della versione presente, tre aperture, versioni saltate, chiusura. Con finestra fa la foto.
func _ready():
	await get_tree().process_frame; var now = News.version()
	ok("c'e' la voce di questa versione", News.LIST[0].v == now, [News.LIST[0].v, now]); ok("solo + e -", News.LIST.all(func(e): return e.notes.all(func(n): return n[0] in ["+", "-"])))
	var pr = {}; var seen = []
	for i in 5: seen.append(News.due(pr, true).size()); pr = JSON.parse_string(JSON.stringify(pr))
	ok("nuovo giocatore: tre volte, solo l'ultima", seen == [1, 1, 1, 0, 0], seen)
	pr = {"news": {"v": News.LIST[2].v, "n": 9, "from": ""}}; ok("chi ha saltato versioni le vede", News.due(pr, false).size() == 2); News.due(pr, false); News.due(pr, false); ok("poi basta", News.due(pr, false).is_empty())
	ok("chi viene da prima", News.due({}, false).size() == mini(News.MANY, News.LIST.size()))
	main._to_menu(); await get_tree().process_frame; main._news(News.since("")); await w(0.5); var b = main.ui.get_node("Novita"); ok("riquadro", b != null)
	var box = b.get_child(0).get_child(0); ok("sta nello schermo", box.size.y < 880 and box.size.x < 1500, box.size)
	if DisplayServer.get_name() != "headless": await dev.shot("no_novita")
	b.find_children("*", "Button", true, false)[0].pressed.emit(); await w(0.2); ok("si chiude", not main.ui.has_node("Novita")); if DisplayServer.get_name() != "headless": await dev.shot("no_menu")
	print("FALLITI ", fails); get_tree().quit()
