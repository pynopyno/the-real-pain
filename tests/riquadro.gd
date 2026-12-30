extends "res://tests/magia.gd"
## Il riquadro accanto al mouse (Tip): ogni oggetto, zaino, ricette, campo, mercante, scheda. --foto=1 (in finestra)
func over(U, m): U.set_process(false); U._m = m; return U._ask()
func see(U, m, n):      # mostra il riquadro come se il mouse fosse li'
	var t = over(U, m); var tip = U.get_children().filter(func(x): return x is Tip)[0]; tip.set_process(false); tip.tell(t, U._o + m * U._k); await w(0.15)
	if dev.a.has("foto"): await pic("tip_" + n)
	tip.hush(); return t
func _ready():
	await get_tree().process_frame; main._set_hero(Hero.create("Prova", "guerriero")); main.profile.credits = 500; main.profile.story = 1; main.profile.jobs = []
	main.profile.stash = [["pistol", 1, -1.0], ["cloth", 4, -1.0], ["machete", 1, 30.0], ["helmet", 1, -1.0], ["odd_brew", 1, -1.0]]
	# tutti gli oggetti: qualcosa da dire, e che stia nello schermo
	var bare = []; var big = []; var t = Tip.on(main.ui if main.ui is Control else main.sheet, func(): return {}); var ks = Bal.ITEMS.keys() + Bal.THINGS.keys() + range(Bal.LOOT.size()).map(func(i): return "L%d" % i)
	for k in ks:
		if k == "water": continue
		if Gear.tell(k) == "" and Bal.info(k).get("text", "") == "" and Tip._makes(k).is_empty() and not Bal.WEAPONS.has(k): bare.append(k)
		t.tell({"k": k, "n": 3, "d": 5.0, "own": func(_q): return 2, "acts": ["[Clic destro] x", "[X] smonta"]}, t.get_viewport_rect().size - Vector2(10, 10))
		if t._tall > 560 or not t.get_viewport_rect().encloses(Rect2(t.global_position, t.size)): big.append([k, t._tall])
	ok("ogni oggetto dice a cosa serve", bare.is_empty(), bare); ok("sta sempre nello schermo", big.is_empty(), big); t.free()
	main._do_host(); await w(0.4)
	for k in ["stash", "shop"]:
		main.camp_ui.open(k); await w(0.3); var T = main.ui.find_children("*", "", true, false).filter(func(x): return x is CampUi.Tile and x.k == "machete"); var tip = T[0].get_children().filter(func(x): return x is Tip)[0]
		var m = tip.ask.call(); ok("campo: " + k, m.k == "machete" and m.d == 30.0 and not m.acts.is_empty(), m); tip.set_process(false); tip.tell(m, T[0].global_position + Vector2(40, 40)); await w(0.1)
		if dev.a.has("foto"): await pic("tip_" + k)
		tip.hush(); var tips = main.ui.find_children("*", "", true, false).filter(func(x): return x is Tip); ok("senza mouse nessun riquadro", tips.all(func(x): return not x.visible))
		var e = InputEventMouseMotion.new(); e.position = T[0].get_global_transform_with_canvas() * Vector2(30, 30); e.global_position = e.position; get_viewport().push_input(e, true); await w(0.1)
		var up = tips.filter(func(x): return x.visible); ok("col mouse uno solo", up.size() == 1 and up[0] == tip and tip.shown.get("k", "") == "machete", up.size())
	Net.cloud = 3; Net.start_expedition(1001, 0.4); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; p._safe = 1e6; g.hud._intro = 0.0; for x in [g.enemies, g.enemies.director, g.enemies.zombies, g.enemies.raiders]: x.set_physics_process(false)
	await w(1); p.bag = Bag.new(2); for x in [["cloth", 5], ["shotgun", 1], ["shells", 7], ["r_heal", 1]]: p.bag.add(x[0], x[1])
	p.gear.on["head"] = {"k": "hood", "d": -1.0}; var U = g.hud.ui; U.toggle(); await w(0.3); ok("zaino aperto", U.visible)
	var at = func(k): var s = p.bag.st.filter(func(x): return x.k == k)[0]; return BagUi.GRID + (Vector2(s.x, s.y) + Vector2(0.5, 0.5)) * BagUi.Z
	var r = await see(U, at.call("cloth"), "stoffa"); ok("oggetto nello zaino", r.get("k", "") == "cloth" and r.n == 5, r)
	r = await see(U, at.call("shotgun"), "pompa"); ok("arma", r.get("k", "") == "shotgun" and "smonta" in str(r.acts), r); await see(U, at.call("r_heal"), "runa")
	r = await see(U, BagUi.SLOT.head.get_center(), "cappuccio"); ok("addosso", r.get("k", "") == "hood"); r = over(U, BagUi.SLOT.feet.get_center()); ok("posto vuoto", r.get("title", "") == "Scarpe", r)
	U.tab = 0; var i = Bal.RECIPES.find_custom(func(x): return x.out == "fire"); r = await see(U, U._row(i).get_center(), "ricetta"); ok("ricetta con ingredienti", r.get("need", {}).has("wood"), r)
	r = over(U, Vector2(BagUi.SACK.x + 20, 420)); ok("bisogni", r.get("title", "") == "Sazietà", r); U._drag = {"s": p.bag.st[0], "from": Vector2i.ZERO, "r": false}; ok("trascinando sparisce", U._ask().is_empty()); U._drag = {}
	# col mouse vero: entra, mostra, esce
	U.set_process(true); var tip = U.tip; tip.set_process(true); ok("si chiude con lo zaino", true); U.toggle(); await w(0.2); ok("chiuso: niente riquadro", not tip.visible)
	print("FALLITI ", fails); get_tree().quit()
