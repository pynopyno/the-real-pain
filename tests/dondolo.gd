extends "res://tests/meccaniche.gd"
## Appesi nel vuoto: A/D e W spingono dove si guarda. W sale solo guardando in su, S scende sempre.
var pin = 0
func hang_at(at: Vector3) -> void:
	p.untie(); await put(at - Vector3.UP * 5.5); if pin == 0: Net.place("piton", {"pos": at, "n": Vector3.DOWN, "q": 1.0}); await w(0.05); pin = Net.objs.keys().filter(func(x): return Net.objs[x].kind == "piton")[-1]; await put(at - Vector3.UP * 5.5)
	p.global_position = at - Vector3.UP * 5.5; p.reset_physics_interpolation()      # in una sala alta intanto era caduto oltre la corda, che lo fiondava in su
	p.mode = Player.M.WALK; p.clip_cord(pin); p.tie.len = 4.5; p.tie.max = 20.0; p.velocity = Vector3.ZERO; p.stamina = 100.0; p.bot = {"x": 1}; p.yaw = 0.0; p.pitch = 0.0
	for i in 180: if not p.hang() or i < 40: await get_tree().physics_frame
	p.velocity = Vector3.ZERO
func far(d: Vector3) -> float: return (p.chest() - p.tie.piv[-1]).dot(d)
func rhythm(k: String, dir: Vector3, t: float) -> float:
	var top = 0.0
	for i in int(t * 60):
		p.bot = {"x": 1}; if p.velocity.dot(dir) > -0.05: p.bot[k] = true
		p.stamina = 100.0; await get_tree().physics_frame; top = maxf(top, far(dir))
	p.bot = {"x": 1}; return top
func _ready():
	await get_tree().process_frame; main._do_host(); Net.start_expedition(int(dev.a.get("seed", "1001")), 0.2); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; p._safe = 1e6; for s in [g.enemies, g.enemies.zombies, g.enemies.raiders, g.enemies.director]: s.set_physics_process(false)
	# un punto con vuoto tutto attorno
	var G = g.gen; var at = Vector3.INF; var best = 0.0
	for H in G.halls: for k in 5:
		var q = H.pos + Vector3.UP * k * 1.5; var m = -G.sdf(q - Vector3.UP * 4.5); if m > best and G.sdf(q) < -1.0: best = m; at = q
	print("  vuoto attorno ", snappedf(best, 0.1)); await hang_at(at); ok("appesi", p.hang(), p.mode)
	var R = Vector3.RIGHT; var F = Vector3.FORWARD
	p.bot = {"right": true}; await w(0.7); var one = far(R); ok("D da fermi muove un po'", one > 0.15 and one < 1.2, one); await hang_at(at)
	var L0 = p.tie.len; p.bot = {"fwd": true}; await w(0.6); ok("W guardando dritto spinge in avanti e non sale", far(F) > 0.15 and absf(p.tie.len - L0) < 0.05, [L0, p.tie.len, far(F)]); await hang_at(at)
	L0 = p.tie.len; p.pitch = 0.5; p.bot = {"fwd": true}; await w(0.6); ok("W guardando in su sale", p.tie.len < L0 - 0.08, [L0, p.tie.len]); await hang_at(at)
	var top = await rhythm("right", R, 6.0); ok("D a tempo cresce", top > one * 1.8, top)
	# si gira di 90 gradi a destra: ora W spinge nella stessa direzione, e non sale
	while not (p.velocity.dot(R) > 0.3 and p.velocity.dot(R) < 1.6): await get_tree().physics_frame
	p.yaw = -PI / 2; L0 = p.tie.len; var top2 = await rhythm("fwd", R, 4.0); ok("girati, W spinge dallo stesso lato", top2 > top * 0.85 and absf(p.tie.len - L0) < 0.1, [top, top2, L0, p.tie.len])
	p.pitch = 0.8; p.bot = {"fwd": true}; await w(0.6); ok("guardando in su W sale anche dondolando", p.tie.len < L0 - 0.15, [L0, p.tie.len])
	p.pitch = 0.0; L0 = p.tie.len; p.bot = {"back": true}; await w(0.5); ok("S scende sempre", p.tie.len > L0 + 0.15, [L0, p.tie.len])
	print("FALLITI ", fails); get_tree().quit()
