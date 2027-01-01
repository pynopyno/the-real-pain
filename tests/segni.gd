extends "res://tests/meccaniche.gd"
## Segni sulle pareti (Y): dove si possono fare, ogni quanto, sagoma e colore giusti. Con --foto=1 (finestra) schermate sg_*.
func wall(from, far := 14.0):
	for i in 48:
		var d = Vector3(cos(i * .39), .05, sin(i * .39)); var h = p.ray(from + Vector3.UP * 1.5, from + Vector3.UP * 1.5 + d * far)
		if h.is_empty() or absf(h.normal.y) > .35: continue
		var q = g.enemies.raiders.ground(g.gen.drop(h.position + h.normal * 1.3 + Vector3.UP * .5, 6.0) + Vector3.UP * .2)
		if q != Vector3.INF and absf(q.y + 1.5 - h.position.y) < .8: return [q, h.position, h.normal]
	return []
func tags(): return Net.objs.values().filter(func(o): return o.kind == "tag")
func _ready():
	await get_tree().process_frame; main._do_host(); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1000")), 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; p._safe = 1e6; g.hud._intro = 0.0; var foto = dev.a.has("foto")
	for n in [g.enemies, g.enemies.zombies, g.enemies.raiders, g.enemies.director, g.enemies.critters, g.enemies.bosses]: n.set_physics_process(false)
	var seen = {}; for r in 4: for j in Hero.JOBS: seen[Segni.index(r, j)] = 1
	ok("ventiquattro sagome diverse", seen.size() == 24 and seen.keys().min() == 0 and seen.keys().max() == 23); ok("senza mestiere ce n'e' una", Segni.index(2, "") == 6)
	var W = []
	for h in g.gen.halls: W = wall(h.pos if h.pos.distance_to(g.gen.start_pos) > 5 else g.gen.start_pos); if not W.is_empty(): break
	if W.is_empty(): W = wall(g.gen.start_pos, 25.0)
	ok("parete", not W.is_empty()); await put(W[0] + Vector3.UP * .1); p.torch_on = true; await aim(W[1]); await w(.3)
	p.bot["tap_tag"] = true; await w(.15); ok("lo lascia", tags().size() == 1 and p.mark_t > 0.0, [tags().size(), p.mark_t]); ok("la mano e' sulla parete", p._vm._rub.visible and p._vm._rub.global_position.distance_to(W[1]) < 1.0)
	if foto: for i in 4: await dev.shot("sg_mano%d" % i); await w(.28)
	await w(1.6); ok("il gesto finisce", p.mark_t <= 0.0)
	var D = g._nodes.values().filter(func(n): return n is Decal); ok("intero", D.size() == 1 and D[0].texture_albedo == Segni._skin(Segni.index(Net.my_body, p.hero.d.get("job", "guerriero"))).color[-1]); ok("guarda fuori dalla roccia", D[0].basis.y.normalized().dot(W[2]) > .6 and D[0].basis.z.y < -.5)
	p.bot["tap_tag"] = true; await w(.3); ok("non subito un altro", tags().size() == 1); var me = Net.players[Net.me()]
	p._mark_next = 0.0; p.bot["tap_tag"] = true; await w(.3); ok("neanche barando: lo decide l'host", tags().size() == 1)
	me.tag = Net.elapsed() - 41.0; p._mark_next = Net.elapsed() - 1.0; await w(1.5); p.bot["tap_tag"] = true; await w(.3); ok("dopo 40 secondi si'", tags().size() == 2, tags().size())
	me.tag = -99.0; p._mark_next = 0.0; p.mark_t = 0.0; p.pitch = -1.5; await w(.2); p.bot["tap_tag"] = true; await w(.3); ok("sul pavimento no", tags().size() == 2, p.ray(p.cam.global_position, p.cam.global_position + Vector3.DOWN * 2.5).get("normal"))
	Net.take(Net.objs.keys().filter(func(k): return Net.objs[k].kind == "tag")[0]); await w(.2); ok("non si raccoglie", tags().size() == 2)
	me.tag = -99.0; p._mark_next = 0.0; p.mark_t = 0.0; await put(W[0] + Vector3.UP * .1); await aim(W[1]); await tap("grab"); await w(.5)
	if p.mode == Player.M.CLIMB:
		await aim(p.cam.global_position - p.wall_n * 2.0); p.bot["tap_tag"] = true; await w(.3); ok("anche arrampicati, senza staccarsi", tags().size() == 3 and p.mode == Player.M.CLIMB and p._vm._rub.visible and not p._vm._hands[1].visible, [tags().size(), p.mode]); await w(1.6); ok("poi due mani sulla roccia", p._vm._hands[1].visible and not p._vm._rub.visible); await tap("grab"); await w(.5)
	else: print("  --   parete non afferrata, prova in parete saltata")
	if foto:
		for id in Net.objs.keys(): if Net.objs[id].kind == "tag": Net._remove.rpc(id, "old")
		await w(.3); var b = Segni.frame(W[2]); var jobs = Hero.JOBS.keys()
		for r in 4:
			var mine = []
			for c in 3:
				var o = W[1] + b.x * (c - 1) * 1.15 + Vector3.UP * .1; var h = p.ray(o + W[2] * 1.2, o - W[2] * 1.5); if h.is_empty(): continue
				var n = Segni.node({"pos": h.position, "n": (h.normal + W[2]).normalized(), "race": r, "job": jobs[(c * 2 + r) % 6]}, false); g.add_child(n); mine.append(n)
			await put(W[0] + W[2] * 1.3 + Vector3.UP * .1); await aim(W[1]); await w(.5); await dev.shot("sg_razza%d" % r)
			if r == 0:
				p.torch_on = false; var off = []
				for l in get_tree().root.find_children("*", "Light3D", true, false): if l.visible and l != p._torch and l != p._bounce: l.visible = false; off.append(l)
				await w(.5); await dev.shot("sg_buio"); p.torch_on = true
				for l in off: l.visible = true
			if r < 3: for n in mine: n.queue_free()
		await put(W[0] + W[2] * 6.0 + Vector3.UP * .1); await aim(W[1]); await w(.5); await dev.shot("sg_lontano")
	print("FALLITI ", fails); get_tree().quit()
