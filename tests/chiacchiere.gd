extends "res://tests/voci.gd"
## Le voci delle pattuglie: un'ora di chiacchiere simulata con tre attori, poi avvistamento, formula spezzata, morte; e nel gioco vero dal regista all'altoparlante.
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.cloud = 3; Net.start_expedition(1000, 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p._safe = 1e6; p.bot = {"x": 1}; var E = g.enemies; var R = E.raiders; await w(1.0)
	for x in [E, R, E.zombies, E.director, E.bosses]: x.set_physics_process(false); x.set_process(false)
	var n := 0; for who in Sfx.AB_NPC: for a in Sfx.AB_NPC[who]: n += int(Sfx.has_voice("npc_%s_%s" % [who, a]))
	ok("18 voci da tre varianti", n == 18, n)
	var said = []; var cut = [0]; var clock = [0.0]
	var C = Chiacchiere.new(func(id, k, v, pi, db, far): said.append([clock[0], id, k, v, db, far]), func(_id): cut[0] += 1)
	var at: Vector3 = p.chest(); var G = {"men": [], "mood": Raiders.CALM, "quiet": 99.0, "awake": true}
	for x in [[10001, "pistol"], [10002, "shotgun"], [10004, "staff"]]: G.men.append({"id": x[0], "wpn": x[1], "hp": 100.0, "pos": at + Vector3(x[0] - 10000, 0, 0), "prey": [], "foe": {}, "wind": 0.0})
	for i in 36000: clock[0] += 0.1; C.tick(0.1, G, [at])
	var keys := {}; for x in said: keys[x[2]] = keys.get(x[2], 0) + 1
	print("    in un'ora: ", said.size(), " battute ", keys)
	ok("si sentono ma non sempre", said.size() > 90 and said.size() < 330, said.size()); ok("parla, risponde, ride, zittisce, rito", keys.keys().any(func(k): return k.ends_with("risponde")) and keys.has("npc_goblin_ride") and keys.has("npc_esploratore_silenzio") and keys.has("npc_mago_rito"))
	ok("nessun allarme in pace", not keys.keys().any(func(k): return k.ends_with("allerta") or k.ends_with("minaccia")))
	var over := 0; for i in range(1, said.size()): over += int(said[i][0] - said[i - 1][0] < Sfx.take_len(said[i - 1][2], said[i - 1][3]) * 0.95)
	ok("uno alla volta", over == 0, over); ok("risate escluse", not said.any(func(x): return Chiacchiere.OMIT.get(x[2], -1) == x[3]))
	said.clear(); for i in 6000: C.tick(0.1, G, [at + Vector3(0, 0, 60)])
	ok("da lontano tacciono", said.is_empty(), said.size())
	while C.now.is_empty(): C.tick(0.1, G, [at])
	said.clear(); cut[0] = 0; G.men[1].prey = [1, at]; C.tick(0.1, G, [at]); ok("ti vede: si interrompe e da' l'allarme", cut[0] == 1 and said.size() == 1 and said[0][2] == "npc_esploratore_allerta", [cut, said])
	G.mood = Raiders.HUNT; for i in 600: C.tick(0.1, G, [at])
	var th = said.filter(func(x): return x[2].ends_with("minaccia")).size(); ok("minaccia ogni tanto", th >= 4 and th <= 8, th); ok("niente chiacchiere in caccia", not said.any(func(x): return x[2].ends_with("parla") or x[2].ends_with("rito")))
	said.clear(); cut[0] = 0; G.men[2].wind = 0.9; C.stop(); C.danger(G.men[2], "lancio"); G.men[2].wind = 0.0; C.tick(0.1, G, [at]); ok("incantesimo spezzato, formula spezzata", said.size() == 1 and said[0][2] == "npc_mago_lancio" and cut[0] == 1, [said, cut])
	G.men[2].wind = 0.9; C.danger(G.men[2], "lancio"); cut[0] = 0; G.men.remove_at(2); C.tick(0.1, G, [at]); ok("chi muore tace", cut[0] == 1)
	G.awake = false; C.tick(0.1, G, [at]); ok("gruppo addormentato tace", C.now.is_empty())
	# nel gioco vero: lo stesso effetto che arriva agli ospiti
	R.see(PackedFloat32Array([10002, at.x + 3, at.y - 1, at.z, 0, 0, 0, 0])); clear(); R._say(10002, "npc_esploratore_parla", 2, 1.0, -8.0, 16.0); await get_tree().process_frame
	check("si sente", "npc_esploratore_parla"); ok("la variante scelta", Sfx._own["r10002"].stream == Sfx._ab_sets["npc_esploratore_parla"][2])
	R.vis[10002].position += Vector3(2, 0, 0); R._process(0.01); ok("la voce segue chi parla", Sfx._own["r10002"].global_position.distance_to(R.vis[10002].position + Vector3.UP * 1.5) < 0.1)
	R._hush(10002); await w(0.3); ok("si zittisce", heard().is_empty(), heard()); R._say(10099, "npc_goblin_parla", 0, 1.0, -8.0, 16.0); ok("chi non si vede non parla", heard().is_empty())
	var keep = Sfx._ab_sets; Sfx._ab_sets = {}; G.awake = true; G.mood = Raiders.CALM; G.men[1].prey = []; said.clear(); for i in 3000: C.tick(0.1, G, [at])
	ok("senza i file si tace", said.is_empty()); Sfx._ab_sets = keep
	# e dentro una pattuglia vera
	for x in [R]: x.set_physics_process(true); x.set_process(true)
	var gr = R.groups.filter(func(x): return x.men.size() > 1)[0]; await put(gr.men[0].pos + Vector3.UP * 0.3)
	for i in 60:
		if not (gr.has("talk") and gr.talk.spotted): await w(0.1)
	ok("la pattuglia ha la sua voce", gr.has("talk") and gr.talk.spotted and gr.talk.alert_cd > 0.0, [gr.mood, gr.awake, gr.has("talk")])
	print("FALLITI: ", fails); get_tree().quit()
