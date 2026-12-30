extends "res://tests/magia.gd"
## La magia che prende si capisce: segno sul mirino, suono, scintille sul mostro. A vuoto niente. Poi: roba a terra e fibra. --foto=1.
func _ready():
	await get_tree().process_frame; main.hero = Hero.new({}); main._do_host(); await w(0.2); Net.cloud = 3; Net.start_expedition(1001, 0.3); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; p._safe = 1e6; await w(1.0); var E = g.enemies; E.director.set_physics_process(false); E.nests.clear(); E.sims.clear(); E.zones.clear(); E.zombies.men.clear(); E.raiders.groups.clear(); E.raiders.men.clear(); E.critters.all.clear(); var foto = dev.a.has("foto"); p.torch_on = true
	var heard = [0]; Sfx.child_entered_tree.connect(func(n): if n is AudioStreamPlayer and n.stream == Sfx._s.spell_hit: heard[0] += 1)
	var f = Vector3(-sin(p.yaw), 0, -cos(p.yaw)); var z = g.enemies.zombies; p.bag = Bag.new(5); p.mana = 999.0
	for k in ["r_fire", "r_slide", "acid"]: p.bag.add(k, 1)
	# a vuoto
	p.bot = {"x": 1}; await aim(p.cam.global_position + f * 5 + Vector3.UP * 6); g.magic.cast(p, "r_fire"); ok("contraccolpo al lancio", p.shake > 0.1, p.shake); await w(1.6); ok("a vuoto nessun segno", p.spell_t == 0.0 and heard[0] == 0, [p.spell_t, heard])
	for k in ["r_fire", "r_slide", "acid"]:
		z.men.clear(); await w(0.3); var at = g.gen.drop(p.global_position + f * (4.0 if k != "r_slide" else 3.0) + Vector3.UP, 20.0); z._rise(at, 0.0); await w(0.8); var m = z.men.values()[-1]
		m.hp = 1e4; m.stun = 1e6; p.mana = 999.0; p._blow_t = 0.0; var h0 = heard[0]; var n0 = g.magic.get_child_count(); await aim(m.pos + Vector3.UP * (1.1 if k != "acid" else 1.6))
		if k == "acid": g.magic.hurl(p)
		else: g.magic.cast(p, k)
		var hit = false; var parts = false
		for i in 90:
			await get_tree().physics_frame
			if p.spell_t > 0.9: hit = true; parts = g.magic.get_children().any(func(n): return n is CPUParticles3D); break
		ok("segno sul mirino: " + k, hit and p.spell_col == (Magic.MINT if k == "acid" else Magic.WARM), [p.spell_t, p.spell_col]); ok("un suono solo", heard[0] == h0 + 1, heard[0] - h0); ok("scintille sul mostro", parts)
		if foto: await w(0.06); await pic("colpo_" + k)
		await w(1.2); ok("poi sparisce", p.spell_t == 0.0 and not g.magic.get_children().any(func(n): return n is CPUParticles3D))
	z.men.clear(); await w(1.2)
	# erba: una fibra ogni dieci, in media
	p.bag = Bag.new(5); var n = 0
	for i in 3000: if randf() < Bal.FIBER: n += 1
	ok("frequenza", absf(n - 3000 * Bal.FIBER) < 90, n); var gr = []; for c in g.world.digs: for D in g.world.digs[c]: if D.kind == "grass": gr.append(D.id)
	print("  ciuffi vicini ", gr.size()); for id in gr.slice(0, 250): Net.open_cache(id)
	await w(0.8); var got = p.count("fiber"); ok("dall'erba esce fibra", gr.size() < 60 or got > 0 and got < gr.size() * 0.25, [got, gr.size()]); ok("e nient'altro", p.bag.st.all(func(s): return s.k == "fiber"), p.bag.st)
	p.bag = Bag.new(5); p.bag.add("fiber", 4); var ri = Bal.RECIPES.find_custom(func(r): return r.out == "cloth"); p.craft(ri); ok("due fibre, una stoffa", p.count("cloth") == 1 and p.count("fiber") == 2)
	# a terra
	var q = g.gen.drop(p.global_position + f * 2.2 + Vector3.UP, 20.0) + Vector3.UP * 0.03; Net.drop_items(q, {"metal": 3, "cloth": 2, "pistol": 1, "serum": 1, "L1": 1, "boots": 1}); await w(0.4)
	var dr = Net.objs.keys().filter(func(i): return Net.objs[i].kind == "drop"); var N = g._nodes[dr[-1]]; ok("ogni oggetto il suo modello", N.get_children().filter(func(c): return c is MeshInstance3D).size() >= 9, N.get_child_count()); var gap = N.get_children().filter(func(c): return c is MeshInstance3D).map(func(c): var h = p.ray(c.global_position + Vector3.UP * 0.3, c.global_position + Vector3.DOWN * 2); return 9.0 if h.is_empty() else absf(h.position.y - c.global_position.y)); ok("appoggiati a terra", gap.slice(0, 9).max() < 0.05, gap); await aim(q); await w(0.4); ok("si raccoglie", p.target.get("type", "") == "drop", p.target)
	var side = f.cross(Vector3.UP); Net.place("bag", {"pos": g.gen.drop(q + side * 1.1 + Vector3.UP, 20.0), "bag": Bag.new(2).data(), "name": "Zaino di Prova"}); await w(0.5)
	if foto: var l = OmniLight3D.new(); l.omni_range = 5; l.light_energy = 1.2; g.add_child(l); l.position = q + Vector3(0, 1.4, 0); p.global_position = g.gen.drop(q - f * 1.3 + side * 0.4 + Vector3.UP, 10.0); await w(0.5); await aim(q + side * 0.4); g.hud.visible = false; await w(0.6); await pic("terra")
	print("FALLITI ", fails); get_tree().quit()
