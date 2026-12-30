extends "res://tests/meccaniche.gd"
## Boss: --parte=0 Matriarca, 1 Colosso, 2 Verme. Tana, risveglio, mosse, danni, morte e ricompense.
var fx = {}
func note(k, _d): fx[k] = fx.get(k, 0) + 1
func _ready():
	await get_tree().process_frame; var kind = int(dev.a.get("parte", "0")); Bosses.force = kind; Net.boss = dev.a.has("certo"); main._do_host(); Net.start_expedition(int(dev.a.get("seed","1001")), float(dev.a.get("taglia", "0.5"))); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; var G = g.gen; var E = g.enemies; var B = E.bosses; E.director.set_physics_process(false); E.raiders.groups.clear(); E.zombies.men.clear(); await w(1)
	main.profile.know = []; main.profile.trophies = [0, 0, 0]
	ok("ha una tana", E.lair > 0 and not B.b.is_empty(), [E.lair, B.b.get("kind", -1)]); var H = G.halls[E.lair]
	ok("lontano da partenza e botola", H.pos.distance_to(G.start_pos) > 30 and (E.lair < G.halls.size() - 1 or Net.boss)); if Net.boss: ok("oltre i tre quarti", H.pos.y / G.halls[-1].pos.y >= Bal.BOSS_DEEP, H.pos.y / G.halls[-1].pos.y)
	ok("niente tane nella sua hall", E.nests.all(func(n): return n.hall != E.lair))
	E.nests.clear(); E.sims.clear(); E.zones.clear(); kind = B.b.kind; ok("dorme", B.b.st == 0)
	var at = null
	for i in 80:
		var a = i * 2.4; var q = E.raiders.ground(G.drop(H.pos + Vector3(cos(a), 0, sin(a)) * H.r * 0.7 * sqrt(i / 80.0), 60) + Vector3.UP * 0.3)
		if q != Vector3.INF and G.water_at(q).x <= 0 and q.distance_to(H.pos) < H.r + 3 and E.raiders.sees(B.eye(), q + Vector3.UP): at = q; break
	ok("posto di prova", at != null, H.r)
	if at == null: print("FALLITI ", fails); get_tree().quit(); return
	Net.effect.connect(note); await put(at + Vector3.UP * 0.2); await w(1.5); ok("si sveglia", B.b.st != 0); ok("barra della vita", B.shown().get("name", "") == Bal.BOSS_NAMES[kind], B.shown())
	# un minuto addosso al giocatore fermo: mosse, danni, mai dentro la roccia
	var lost = 0.0; var bad = 0; var n = 0; var way = 0.0; var last = B.b.pos; var seen = {}
	for f in 60 * 55:
		await get_tree().physics_frame
		if p.hp < 100: lost += 100 - p.hp; p.hp = 100
		p.stamina = 100
		if p.global_position.distance_to(at) > 5 and f % 240 == 0: p.velocity = Vector3.ZERO; p.global_position = at + Vector3.UP * 0.2
		if kind == 1 and f > 900 and f % 300 == 0:      # preda lontana: carica e massi
			for j in 40:
				var q = E.raiders.ground(G.drop(H.pos + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * H.r, 60) + Vector3.UP * 0.3)
				if q != Vector3.INF and q.distance_to(B.b.pos) > 8 and q.distance_to(B.b.pos) < 21 and E.raiders.sees(B.eye(), q + Vector3.UP): at = q; p.velocity = Vector3.ZERO; p.global_position = q + Vector3.UP * 0.2; break
		if f % 6: continue
		n += 1; seen[B.b.st] = true; way += B.b.pos.distance_to(last) if kind != 2 else 0.0; last = B.b.pos; var s = G.sdf(B.b.pos)
		if not B.b.has("leap") and ((kind == 0 and s > -0.4) or (kind == 1 and absf(s) > 0.35)): bad += 1
		if B.b.hp < B.b.max * 0.45: B.b.hp = B.b.max * 0.45
		if f == 600: B.b.hp = B.b.max * 0.65
	print("    danni ", int(lost), " in 55 s, strada ", int(way), " m, effetti ", fx, " stati ", seen.keys())
	ok("fa male ma si sopravvive", lost > 40 and lost < 1500, lost); ok("mai dentro la roccia", bad <= n * 0.02, [bad, n])
	match kind:
		0: ok("morde o sputa e chiama la covata", fx.get("spit", 0) + fx.get("snd", 0) > 0 and fx.get("boss_brood", 0) >= 1); ok("covata", E.sims.size() >= 3 or fx.has("spider_die"), E.sims.size())
		1: ok("usa le sue mosse", fx.get("boss_slam", 0) + fx.get("boss_rock", 0) + fx.get("boss_crash", 0) > 3); ok("carica e massi da lontano", seen.has(3) and fx.has("boss_rock"), [fx, seen.keys()])
		2: ok("sbuca piu' volte", fx.get("boss_bite", 0) >= 4 and fx.get("boss_warn", 0) >= fx.get("boss_bite", 0))
	E.nests.clear(); E.sims.clear(); B.set_physics_process(false)
	if kind == 1:
		await put(at + Vector3.UP * 0.2); p.hp = 100; Net.send_effect("boss_slam", [p.global_position + Vector3(2, 0, 0)]); await w(0.1); ok("a terra l'onda prende", p.hp < 100, p.hp)
		await w(0.8); p.global_position += Vector3.UP * 1.0; await get_tree().physics_frame; await get_tree().physics_frame; p.hp = 100; Net.send_effect("boss_slam", [p.global_position + Vector3(2, -1, 0)]); await get_tree().physics_frame; ok("in aria no", p.hp >= 100, p.hp)
	if kind == 2:
		await w(1); p.hp = 100; Net.send_effect("boss_bite", [p.chest() + Vector3(6, 0, 0), Vector3.UP]); await w(0.1); ok("verme schivato", p.hp >= 100, p.hp); B.b.st = B.UNDER; var h0 = B.b.hp; B.hurt(50); ok("sotto la roccia non si colpisce", B.b.hp == h0)
	# si colpisce mirando la testa
	B.b.st = B.OUT if kind == 2 else B.HUNT; await w(1.0); var bl = B.balls(); ok("bersagli", bl.size() >= 3); var c = bl[-1][1]; var f = E.trace(c + Vector3(0.5, 1.2, 0.4).normalized() * 2.5, -Vector3(0.5, 1.2, 0.4).normalized(), 10.0); ok("in testa", f.get("kind", "") == "boss" and f.get("head", false), f)
	var a = E.aimed(bl[0][1] + Vector3(bl[0][2] + 1.0, 0, 0), Vector3.LEFT, 2.5); ok("in mischia", a.get("kind", "") == "boss", a)
	if kind == 1: B.b.st = B.STUN; var h1 = B.b.hp; B.hurt(10); ok("stordito: danni doppi", is_equal_approx(h1 - B.b.hp, 20.0)); B.b.st = B.HUNT
	var objs = Net.objs.size(); var k = 0
	while B.b.hp > 0 and k < 60: Net.strike("boss", B.b.id, 60.0, p.chest()); k += 1; await get_tree().physics_frame
	await w(0.5); ok("muore", B.b.hp <= 0 and B.vis.has("dead"), k); ok("trofeo e schema", main.profile.trophies[kind] == 1 and main.profile.know.size() == 1, [main.profile.trophies, main.profile.know]); ok("bottino a terra", Net.objs.size() + g.player.loot_value() > objs, Net.objs.size() - objs)
	B.set_physics_process(true); await w(2); ok("resta morto", B.shown().is_empty() and B.balls().is_empty()); print("FALLITI ", fails); get_tree().quit()
