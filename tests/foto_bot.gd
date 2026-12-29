extends "res://tests/meccaniche.gd"
## Lobby con le scelte dell'host e compagni bot in grotta (con finestra). Finiscono in user://
func _ready():
	await get_tree().process_frame
	var old = [main.profile.bots, main.profile.mob]; main._do_host(); main.profile.bots = 3; main.profile.mob = 2; main._lobby(); await w(0.5); await dev.shot("bot_lobby")
	for i in 7: Net.players[50 + i] = Net.players[1].duplicate()
	main._lobby(); await w(0.3); await dev.shot("bot_lobby8")
	for i in 7: Net.players.erase(50 + i)
	Net.bots = 5; Net.start_expedition(1000, 1.0); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.torch_on = true; var M = g.enemies.mates; g.enemies.director.set_physics_process(false); await w(3); g.enemies.set_physics_process(true)
	var c = Vector3.ZERO
	for b in M.list: c += b.at / M.list.size()
	await aim(c + Vector3.UP); await w(0.5); await dev.shot("bot_bivacco")
	M.hurt(M.list[0].id, 500); await w(2); await aim(M.list[0].at + Vector3.UP*0.5); await dev.shot("bot_terra")
	var t0 = Time.get_ticks_usec()
	for i in 200: M._acc = 1.0; M._physics_process(0.0)
	print("  costo host, 5 bot: %.3f ms per passo (20 al secondo)" % ((Time.get_ticks_usec()-t0)/200000.0))
	main.profile.bots = old[0]; main.profile.mob = old[1]; main.save(); get_tree().quit()
