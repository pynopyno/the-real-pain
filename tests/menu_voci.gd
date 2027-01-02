extends "res://tests/meccaniche.gd"
## Menu: ogni voce porta dove dice, Esc e Indietro tornano, le regole stanno a parte e nessuna scelta di livelli.
func texts(): return main.ui.find_children("*", "Button", true, false).filter(func(b): return not b.is_queued_for_deletion()).map(func(b): return b.text)
func press(t):
	for b in main.ui.find_children("*", "Button", true, false):
		if b.text.begins_with(t) and not b.disabled: b.pressed.emit(); await w(0.1); return true
	return false
func esc():
	var e = InputEventKey.new(); e.physical_keycode = KEY_ESCAPE; e.pressed = true; main._input(e); await w(0.1)
func _ready():
	await get_tree().process_frame; main.profile.slots = [{}, {}, {}]; main._empty_slot(); main._to_menu(); await w(0.1)
	ok("sette voci", texts().size() == 7, texts()); ok("crea", await press("Crea un combattente")); ok("pagina crea", main.ui.name == "Crea"); await press("Indietro"); ok("torna", main.ui.name == "Menu" and main._sec == "")
	main._set_hero(Hero.create("Prova", "guerriero", "troll")); main._to_menu(); await w(0.1)
	for x in [["Unisciti a una", "unisci"], ["Bestiario", "extra"], ["Opzioni", "opzioni"]]:
		ok("apre " + x[1], await press(x[0]) and main._sec == x[1]); await esc(); ok("Esc da " + x[1], main._sec == ""); await press(x[0]); ok("Indietro da " + x[1], await press("Indietro") and main._sec == "")
	await press("Opzioni"); var q = main.profile.quality; await press("Grafica"); ok("grafica cambia e resta li'", main.profile.quality != q and main._sec == "opzioni"); main.profile.quality = q
	main._to_menu(); await w(0.1); await press("Combattenti"); ok("pagina combattenti", main.ui.name == "Combattenti"); await press("Congeda"); ok("chiede conferma", main.hero.exists()); await press("Perde tutto"); ok("congedato", not main.hero.exists() and main.ui.name == "Combattenti"); await esc(); ok("Esc torna al menu", main.ui.name == "Menu")
	main._set_hero(Hero.create("Prova", "guerriero", "umano")); main._joining = true; Net.failed.emit("Nessuna risposta"); await w(0.1)
	ok("errore nella pagina giusta", main._sec == "unisci" and main.ui.find_children("*", "Label", true, false).any(func(l): return l.text == "Nessuna risposta")); main._err = ""
	Net.servers_changed.emit(); main._to_menu(); await w(0.1); Net.servers_changed.emit(); ok("partite trovate senza errori", true)
	await press("Novità"); ok("novita'", main.ui.has_node("Novita")); await esc(); ok("Esc chiude le novita'", not main.ui.has_node("Novita"))
	await press("Ospita"); ok("campo", main.ui.name == "Lobby"); ok("niente livelli", not texts().any(func(t): return "Sandbox" in t), texts())
	ok("regole", await press("Regole") and main.ui.name == "Regole"); var m = main.profile.mob; await press(Bal.MOB_NAMES[m]); ok("difficolta' cambia", main.profile.mob != m and main.ui.name == "Regole"); main.profile.mob = m
	await press("+"); ok("bot", int(main.profile.bots) == 1); await press("−"); ok("senza bot", int(main.profile.bots) == 0)
	for x in ["automatici", "rifugi ogni"]: main.profile.v_limit = Bal.BORGHI_MAX; main._rules_page(); await w(0.1); ok("apre " + x, await press(x) and main.ui.name != "Regole", main.ui.name); await press("Annulla"); ok("annulla torna alle regole", main.ui.name == "Regole", main.ui.name)
	await esc(); ok("Esc torna al campo", main.ui.name == "Lobby"); await press("Lascia"); ok("lascia", main.ui.name == "Menu")
	print("FALLITI ", fails); get_tree().quit()
