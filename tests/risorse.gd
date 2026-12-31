extends "res://tests/insenature.gd"
## Quanto legno, e quante altre cose, escono da tutti i rottami e i mucchi di un livello; quante fibre dall'erba.
func _ready():
	await get_tree().process_frame; main._do_host(); Net.cloud = 3; Net.start_expedition(1000, 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	var got = {}
	for k in Junk.KINDS: for i in 4000:
		var it = Junk.loot({"kind": k, "id": i}); for m in it: got[m] = got.get(m, 0) + it[m]
	var pile = {}; for i in 6000: var it = g.heap_loot(i); for m in it: pile[m] = pile.get(m, 0) + it[m]
	print("    rottami ", got); print("    mucchi ", pile)
	ok("mucchi: legno triplo del peso", absf(pile.wood / float(pile.metal) - 3.0 * 3.0 / 4.0) < 0.2, pile.wood / float(pile.metal)); ok("fibra 30%", Bal.FIBER == 0.30)
	print("FALLITI: ", fails); get_tree().quit()
