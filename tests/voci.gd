extends "res://tests/insenature.gd"
## Le voci dei mostri: ogni evento fa partire il gruppo giusto, una volta sola, e la morte zittisce il resto. Mai piu' di due attese insieme.
func heard() -> Array:
	var out := []
	for c in Sfx.get_children():
		if c is AudioStreamPlayer3D and not c.is_queued_for_deletion():
			for k in Sfx._ab_sets: if c.stream in Sfx._ab_sets[k]: out.append(k)
			for k in Sfx._s: if Sfx._s[k] == c.stream: out.append("vecchio:" + k)
	return out
func clear():
	for c in Sfx.get_children(): if c is AudioStreamPlayer3D: c.free()
	Sfx._own.clear(); Sfx._idles.clear()
func check(n: String, want: String, no := []):
	var h = heard(); ok(n, h.count(want) == 1 and not no.any(func(k): return k in h), h)
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.cloud = 3; Net.start_expedition(1000, 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p._safe = 1e6; p.bot = {"x": 1}; var E = g.enemies; await w(1.0)
	ok("47 gruppi", Sfx.AB_WHO.all(func(a): return Sfx.AB_ACTS.all(func(b): return Sfx.has_voice(a + "_" + b))) and Sfx.AB_EXTRA.all(func(a): return Sfx.has_voice(a)))
	for x in [E, E.raiders, E.zombies, E.director, E.bosses]: x.set_physics_process(false); x.set_process(false)
	var at: Vector3 = p.global_position + Vector3(2, 1, 0)
	for k in 9:
		var id = 700 + k; var fam: String = Sfx.AB_FAMILY[k]
		E._on_foes(PackedFloat32Array([id, at.x, at.y, at.z, 0, 1, 0, 1000 * k]))
		clear(); E._on_effect("friend_hold" if k == 8 else "spider_bite", [id, -5] if k == 8 else [id, Vector3.FORWARD]); check(fam + " attacca", fam + "_attack", ["vecchio:fauna%d" % maxi(k, 1)])
		clear(); E._vis[id].lunge = 0.0; E._vis[id].voice = 0.0; E.View.murmur(E._vis[id], 0.1); check(fam + " attende", fam + "_idle")
		if k == 1: clear(); E._on_effect("spit", [0, at, at + Vector3.FORWARD * 5, id]); check("sputo", "bge_spit", ["vecchio:spit"])
		if k == 2: clear(); E._on_effect("web", [id, at, at + Vector3.FORWARD * 5]); check("ragnatela", "recluse_web", ["vecchio:web"])
		if k == 4: clear(); E._on_effect("roach_turn", [id, 1.0]); check("scarto", "roach_turn")
		if k == 5: clear(); E._on_effect("lizard_cast", [id, at, at + Vector3.FORWARD * 5, 0]); check("incanto", "lizard_cast")
		if k == 0: clear(); E._on_effect("leap", [0, at, at + Vector3.FORWARD * 4, id, 0.5]); check("balzo", "ragno_leap")
		clear(); E._on_effect("spider_bite", [id, Vector3.FORWARD]) if k != 8 else null
		E._on_effect("spider_die" if k <= 2 else "fauna_die", [id, at, Vector3.UP]); await w(0.2); check(fam + " muore", fam + "_death", [fam, fam + "_attack"])
	clear(); for i in 6: Sfx.idle("x%d" % i, "ragno_idle", at)
	ok("due attese al massimo", heard().size() == 2, heard()); clear(); Sfx.idle("y", "ragno_idle", p.global_position + Vector3.RIGHT * 30); ok("da lontano tace", heard().is_empty())
	# zombie: respiro, braccio alzato, morte
	var z = [9001, at.x, at.y, at.z, 0.0, 2.0, 0.0, 35.0]; E.zombies.see(PackedFloat32Array(z)); clear(); E.zombies.moan(9001); check("zombie attende", "zombie_idle", ["ferita"])
	z[5] = 1.0; clear(); for i in 3: E.zombies.see(PackedFloat32Array(z))
	check("zombie attacca una volta", "zombie_attack"); clear(); E.zombies.moan(9001, 6.0); check("zombie chiama", "ferita"); clear(); E._on_effect("zombie_die", [9001]); check("zombie muore", "zombie_death", ["zombie"])
	# verme minore
	clear(); E._on_effect("worm", [at, Vector3.UP, -5, 77]); check("verme in arrivo", "worm_idle"); E._worms[-1].t = Bal.WORM_WARN; clear(); E._update_worms(0.02, null); check("verme esce", "worm_attack", ["vecchio:growl"])
	clear(); E._on_effect("worm_die", [77]); check("verme muore", "worm_death", ["creature"]); 
	# boss
	var B = E.bosses
	for k in 3:
		B.vis = {}; B.see(PackedFloat32Array([Bosses.BASE + k, at.x, at.y, at.z, 0, 1, 0, 3000])); B._breath = 0.0; clear(); B._process(0.01); check(B.WHO[k] + " respira", B.WHO[k] + "_idle")
		clear(); var ev = [["boss_motion", ["bite"]], ["boss_slam", [at + Vector3.RIGHT * 40]], ["boss_bite", [at, Vector3.UP * 60]]][k]; B.effect(ev[0], ev[1]); check(B.WHO[k] + " attacca", B.WHO[k] + "_attack", ["vecchio:growl"])
		clear(); Sfx.voice("boss", B.WHO[k] + "_death", at); check(B.WHO[k] + " muore", B.WHO[k] + "_death"); B.vis.n.queue_free()
	# senza i file nuovi tornano i suoni di prima
	E._on_foes(PackedFloat32Array([750, at.x, at.y, at.z, 0, 1, 0, 3000])); var keep = Sfx._ab_sets.duplicate(); for k in keep: if k.ends_with("_attack") or k.ends_with("_death"): Sfx._ab_sets.erase(k)
	clear(); E._on_effect("spider_bite", [750, Vector3.FORWARD]); check("ripiego attacco", "vecchio:fauna3"); clear(); E._on_effect("fauna_die", [750, at, Vector3.UP]); check("ripiego morte", "chupacabra")
	Sfx._ab_sets = keep
	print("FALLITI: ", fails); get_tree().quit()
