extends "res://tests/meccaniche.gd"
## Schermate di campo base e zaino (con finestra).
func _ready():
	await get_tree().process_frame
	main._do_host(); await w(0.6); await dev.shot("menu_campo")
	for i in range(2, 9): Net.players[i] = Net._new_player("Esploratore %d" % i, main.COLORS[i % 6], i % 7)
	main.profile.sandbox = 6; main._lobby(); await w(0.6); await dev.shot("menu_campo8"); for i in range(2, 9): Net.players.erase(i)
	Net.start_expedition(1001); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; for k in ["L0", "L3", "metal", "cloth", "wood", "powder", "pick"]: p.add_item(k, 3 if k.length() > 3 else 1)
	p.sack = Bag.new(10); p.sack.add("clothes", 1); p.sack.add("rubber", 5); p.sack.add("L4", 1); p.armor = 40; g.hud._intro = 0; p._select(1); g.hud.ui.toggle(); for m in ["metal", "cloth"]: p.add_item(m, 6)
	p.bag.add("club", 1, 5); await w(0.8); p.bot = {"x":1}; print("  UI ", g.hud.ui.visible, " ", g.hud.ui.size, " ", g.hud.ui.is_visible_in_tree(), " alive ", p.alive, " menu ", g.menu_open); await dev.shot("menu_zaino"); get_tree().quit()
