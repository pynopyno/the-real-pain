extends Node
## Schermata del party, con tutte le opzioni dell'host. Con finestra.
var main; var dev
func _ready():
	await get_tree().process_frame; main._do_host(); await get_tree().create_timer(0.6).timeout; await dev.shot("party0")
	main._rule("boss", 1); await get_tree().create_timer(0.4).timeout; await dev.shot("party1"); main._go(0.2); print("BOSS ", Net.boss, " FALLITI ", int(not Net.boss)); get_tree().quit()
