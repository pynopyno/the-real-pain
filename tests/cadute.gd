extends "res://tests/meccaniche.gd"
## Cadere resta difficile, la nube e i suoi tempi (0.43).
var seat = Vector3.INF; var roof = 0.0
func drop_from(h, feather):
	var o = g.gen.drop(g.gen.start_pos + Vector3.UP); p.alive = true; p.hp = p.max_hp(); p.untie(); p.mode = 0; p.feather = feather; p.velocity = Vector3.ZERO; p._air_speed = 0.0; p._safe = 0.0
	var spot = o; var best = 0.0
	if seat != Vector3.INF: spot = seat; best = roof
	else: for i in 120:
		var q = g.gen.drop(g.gen.halls[1].pos + Vector3(randf_range(-9, 9), 0, randf_range(-9, 9))); var r = g.gen.march(q + Vector3.UP, Vector3.UP, 40.0); r = 40.0 if r < 0 else r
		if r > best and g.gen.normal(q, 0.5).y > 0.9: best = r; spot = q; seat = q; roof = r
	if best < h: return -1.0
	p.global_position = spot + Vector3.UP * h; var h0 = p.hp; var t = 0.0
	while t < 6.0 and (t < 0.3 or not p.is_on_floor()): await get_tree().physics_frame; t += 1.0 / 60
	return h0 - p.hp
func _ready():
	await get_tree().process_frame
	# nessuno supera il 20%
	var d = Hero.create("Prova", "cacciatore" if Hero.JOBS.has("cacciatore") else "cuoco"); d.at.destrezza = 40; d.perks = ["gatto"]; var h = Hero.new(d); ok("mai piu' del 20% in meno", h.v("fall") <= 0.2001 and h.v("fall") > 0.15, h.v("fall"))
	var gear = 0.0; for k in Bal.THINGS: gear += Bal.THINGS[k].get("fx", {}).get("fall", 0.0)
	ok("tutto l'equipaggiamento insieme sotto il 20%", gear <= 0.2, gear)
	for s in Bal.SIZES:
		var hard = (Bal.FOG_GRACE.x + Bal.FOG_GRACE.y * s) * 240.0; var r = range(3).map(func(c): return [Bal.grace_seconds(s, c) / 60.0, Bal.level_seconds(s, c) / 60.0]); print("    lunghezza %.2f: facile, medio, difficile, parte e copre tutto (minuti) %s" % [s, r])
		ok("nube, lunghezza %.2f" % s, is_equal_approx(r[0][0], 40.0) and is_equal_approx(r[2][0] * 60, hard) and is_equal_approx(r[2][1], (8 + 32 * s) * 2) and is_equal_approx(r[1][0], (r[0][0] + r[2][0]) / 2) and r.all(func(x): return x[1] > x[0] + 5))
	main._set_hero(Hero.create("Prova", "cuoco")); main._do_host(); Net.cloud = 0; Net.start_expedition(1001, 0.3); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p.bot = {"x": 1}; for x in [g.enemies, g.enemies.director, g.enemies.zombies, g.enemies.raiders]: x.set_physics_process(false)
	Net._elapsed = 2395.0; ok("a 39:55 la nube e' ancora fuori", g.toxic_y() > 5, g.toxic_y()); Net._elapsed = 2700.0; ok("dopo scende", g.toxic_y() < 5, g.toxic_y()); Net._elapsed = 0.0
	var got = {}
	for hh in [3.0, 9.0, 14.0]: got[hh] = [await drop_from(hh, 0.0), await drop_from(hh, 14.0)]
	print("    danni da 3, 9, 14 m, senza e con la piuma: ", got)
	ok("da 3 m niente", got[3.0][0] == 0.0); ok("da 9 m ci si fa male, con la piuma meno", got[9.0][0] > 15 and got[9.0][1] > 3 and got[9.0][1] < got[9.0][0] * 0.8, got[9.0]); ok("da 14 m fa malissimo anche con la piuma", got[14.0][1] > 30 or got[14.0][1] < 0, got[14.0])
	print("FALLITI ", fails); get_tree().quit()
