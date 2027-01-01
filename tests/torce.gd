extends "res://tests/meccaniche.gd"
## Occhi che brillano solo agli zombie; una parte degli esploratori ha la torcia, uguale per tutti; chi non ce l'ha non illumina. --foto=1 con finestra: to_*
func eyes(v) -> int: return v._eyes.get_child_count()
func _ready():
	await get_tree().process_frame; main._do_host(); Net.cloud = 3; Net.start_expedition(int(dev.a.get("seed", "1000")), 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; p._safe = 1e6; g.hud._intro = 0.0; var E = g.enemies; var R = E.raiders
	var n = 0; for i in 4000: n += int(Raiders.has_torch(Raiders.BASE + i))
	ok("quota", absf(n / 4000.0 - Bal.RAIDER_TORCH) < .04, n / 4000.0)
	for r in 4:
		var k = 0
		for i in 1000: k += int(Raiders.has_torch(Raiders.BASE + i * 4 + r))
		ok("quota popolo %d" % r, absf(k / 1000.0 - Bal.RAIDER_TORCH) < .07, k / 1000.0)
	E.director.set_physics_process(false); E.zombies.set_physics_process(false)
	var gr = R.groups[0]; for x in R.groups: if x.men.size() > gr.men.size(): gr = x
	for x in R.groups: if x != gr: x.men.clear()
	E.sims.clear(); E.nests.clear(); var m0 = gr.men[0]; var at = m0.pos; var best = 0.0
	for i in 32:
		var d = Vector3(cos(i * .2), 0, sin(i * .2)); var t = g.gen.march(at + Vector3.UP * 1.5, d, 12.0); if t < 0: t = 12.0
		if t > best and g.gen.sdf(g.gen.drop(at + d * (t - 1.5) + Vector3.UP, 5) + Vector3.UP) < -.7: best = t; p.set_meta("da", g.gen.drop(at + d * (t - 1.5) + Vector3.UP, 5))
	await put(p.get_meta("da") + Vector3.UP * .2); p.frozen = true; p.torch_on = false; await w(.5)
	ok("si vedono", not R.vis.is_empty(), R.vis.size())
	for id in R.vis: var v = R.vis[id]; ok("%d senza occhi accesi, torcia %s" % [id, Raiders.has_torch(id)], eyes(v) == 0 and v._light.visible == Raiders.has_torch(id) and v._bulb.visible == Raiders.has_torch(id))
	for t in R.as_targets(): ok("bersaglio dei ragni", t[2] == Raiders.has_torch(-t[0]))
	var z = E.zombies._rise(R.ground(m0.pos + Vector3(1.5, .5, 0)), 0.0); if not z.is_empty(): z.stun = 1e6
	await w(.6); for id in E.zombies.vis: ok("zombie con gli occhi", eyes(E.zombies.vis[id]) == 2)
	if dev.a.has("foto"):
		var mid = Vector3.ZERO; for m in gr.men: mid += m.pos / gr.men.size()
		for i in 4: p.hp = 100; p.hurt_fx = 0; await aim(mid + Vector3.UP * .9); await dev.shot("to_%d" % i); await w(.7)
	print("FALLITI ", fails); get_tree().quit()
