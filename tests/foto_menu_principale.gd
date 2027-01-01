extends "res://tests/meccaniche.gd"
## Menu principale con finestra: senza esploratore, con esploratore, campo base, pagine interne. mp_*
func _ready():
	await get_tree().process_frame; main.profile.news = {}; main._set_hero({}); main._to_menu(); await w(1.0); await dev.shot("mp_vuoto")
	main._set_hero(Hero.create("Brunilde", "guerriero", "goblino")); main._to_menu(); await w(1.0); await dev.shot("mp_eroe")
	for f in ["eroe", "unisci", "extra", "opzioni"]:
		main._menu(f); await w(0.6); await dev.shot("mp_" + f)
	main._do_host(); await w(0.8); await dev.shot("mp_campo")
	main._rules_page(); await w(0.6); await dev.shot("mp_rules_page")
	get_tree().quit()
