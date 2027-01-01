extends "res://tests/meccaniche.gd"
## Tre combattenti: ognuno col suo deposito, Officina e crediti; un profilo vecchio diventa il primo; chi muore perde tutto, gli altri no.
func disk(): return JSON.parse_string(FileAccess.get_file_as_string("user://profilo.json"))
func press(t, n := 0):
	for b in main.ui.find_children("*", "Button", true, false):
		if b.text.begins_with(t) and not b.disabled and not b.is_queued_for_deletion():
			if n == 0: b.pressed.emit(); await w(0.15); return true
			n -= 1
	return false
func again():      # come riaprire il gioco: rilegge dal disco
	var d = disk(); for k in d: main.profile[k] = d[k]
	main._open_slots(); main.hero = Hero.new(main.profile.hero)
func _ready():
	await get_tree().process_frame; var P = main.profile; var foto = dev.a.has("foto")
	# profilo di prima della 0.62
	P.erase("slots"); P.erase("slot"); P.hero = Hero.create("Ada", "guerriero", "troll"); main.hero = Hero.new(P.hero); P.stash = [["wood", 7, -1.0]]; P.credits = 321; P.up = {"pockets": 1}; P.know = ["hook"]
	main._open_slots(); main.save(); ok("il vecchio profilo e' il primo", int(P.slot) == 0 and P.slots.size() == 3 and P.slots[0].hero.name == "Ada" and int(P.slots[0].credits) == 321 and P.slots[1].is_empty())
	main._to_menu(); await w(0.1); ok("apre la pagina", await press("Combattenti") and main.ui.name == "Combattenti")
	await press("Crea", 0); ok("crea nel posto due", main.ui.name == "Crea" and int(P.slot) == 1); P.name = "Bruno"; await press("Parti con lui")
	ok("torna al menu col nuovo", main.ui.name == "Menu" and main.hero.d.name == "Bruno", main.ui.name); ok("il nuovo parte da zero", P.stash.is_empty() and int(P.credits) == 0 and P.up.is_empty() and P.know.is_empty() and Bag.pockets == 0 and int(P.salt) != 0)
	main.camp.put("metal", 4); P.credits = 50; main.save()
	main._fighters(); await w(0.1); await press("Crea", 0); P.name = "Cleo"; _pick(); await press("Parti con lui"); ok("terzo", int(P.slot) == 2 and main.hero.d.name == "Cleo")
	main.choose(0); ok("il primo ritrova il suo", main.hero.d.name == "Ada" and main.camp.count("wood") == 7 and main.camp.count("metal") == 0 and int(P.credits) == 321 and main.up("pockets") == 1 and Bag.pockets == 1 and main.knows("hook"))
	main.camp.put("wood", 1); main.choose(1); main.save(); ok("il secondo il suo", main.camp.count("metal") == 4 and main.camp.count("wood") == 0 and int(P.credits) == 50)
	again(); ok("riaprendo il gioco", main.hero.d.name == "Bruno" and main.camp.count("metal") == 4); main.choose(0); ok("e il primo anche", main.camp.count("wood") == 8 and main.hero.d.name == "Ada")
	main._fighters(); await w(0.3); if foto: await w(0.7); await dev.shot("co_tre")
	# al campo
	main._do_host(); await w(0.2); ok("al campo", main.ui.name == "Lobby" and Net.players[1].name == "Ada"); if foto: await dev.shot("co_campo")
	await press("Cambia"); ok("si cambia al campo", main.ui.name == "Combattenti"); await press("Scegli", 1); ok("gli altri vedono il nuovo", main.ui.name == "Lobby" and Net.players[1].name == "Cleo" and Net.players[1].body == 1, [main.ui.name, Net.players[1].name, Net.players[1].body])
	# morte: perde tutto lui, gli altri no; senza nessuno scelto non si parte
	main.camp.put("cloth", 3); main.hero_down(120); main._lobby(); await w(0.1); ok("morto, posto vuoto", not main.hero.exists() and P.stash.is_empty() and disk().slots[2].hero.is_empty() and P.graves[0].name == "Cleo")
	ok("gli altri restano", P.slots[0].hero.name == "Ada" and P.slots[1].hero.name == "Bruno"); if foto: await dev.shot("co_morto")
	await press("Inizia"); ok("prima si sceglie", main.ui.name == "Combattenti" and not Net.running);
	if foto: await dev.shot("co_due")
	await press("Scegli", 1); ok("e si torna al campo", main.ui.name == "Lobby" and main.hero.d.name == "Bruno", main.ui.name)
	Net.leave(); main._to_menu(); main._fighters(); await w(0.1); await press("Congeda", 0); await press("Perde tutto"); ok("congeda un altro", P.slots[0].get("hero", {}).is_empty() and main.hero.d.name == "Bruno" and main.camp.count("metal") == 4)
	P.slots = "rotto"; main._open_slots(); ok("profilo rovinato", P.slots.size() == 3 and main.hero.d.name == "Bruno")
	print("FALLITI ", fails); get_tree().quit()
func _pick(): main._new.race = "goblino"
