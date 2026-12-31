extends Node
## Due processi: la caverna si scava in un filo a parte, l'ospite entra mentre l'host sta ancora scavando, poi si scende; le due mappe devono essere identiche.
## Avviarli come le altre prove di rete, piu' --async: --ruolo=host | ospite
var main
var dev
var fails := 0
func ok(n, v, x = ""): print("  ", "OK  " if v else "FAIL ", n, "  ", x); if not v: fails += 1
func up(l): 
	var t0 = Time.get_ticks_msec()
	while (Net.level != l or main.game == null or main.game.loading()) and Time.get_ticks_msec() - t0 < 45000: await get_tree().process_frame
	return main.game != null and Net.level == l
func _ready():
	await get_tree().process_frame; dev.a["async"] = "1"; var host = dev.a.ruolo == "host"
	if host:
		Net.host(17431); Net._udp = null; Net.depth_scale = 2; Net.cave_form = Vector3i(4, 1, 1); Net.cloud = 3
		while Net.players.size() < 2: await get_tree().process_frame
		Net.start_expedition(1001, 0.25)
	else: Net.join("127.0.0.1:17431")
	ok("arriva la mappa", await up(1)); var g = main.game; var f = 0
	ok("impostazioni", Net.depth_scale == 2 and is_equal_approx(Net.size, 0.5) and g.gen.variety == 4, [Net.size, Net.cave_form]); print("  MAPPA1 ", hash([g.gen.path, g.gen.ends, g.gen.shelters, g.gen.coves.size()]))
	ok("orologio partito dopo lo scavo", Net._elapsed < 20.0, Net._elapsed)
	var t = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 4000: await get_tree().process_frame; f += 1
	ok("si gioca", g.player and g.player.alive, f); ok("vede l'altro", Net.states.size() >= 1, Net.states.keys())
	if host: Net._begin(1027, 2)
	ok("si scende", await up(2)); print("  MAPPA2 ", hash([main.game.gen.path, main.game.gen.ends, main.game.gen.shelters, main.game.gen.coves.size()]))
	await get_tree().create_timer(3.0 if host else 1.0).timeout; print("FALLITI ", fails); Net.leave(); get_tree().quit()
