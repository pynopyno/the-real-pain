extends Node
## Prova delle meccaniche: headless, tempo accelerato.
var main; var dev; var g; var p
var fails := 0
func ok(n, c, extra=""):
	print(("  OK   " if c else "  FAIL "), n, "  ", extra)
	if not c: fails += 1
func w(s):
	var t = s
	while t > 0: await get_tree().physics_frame; t -= 1.0/60
func put(pos):
	p.untie(); p.mode = 0; p.velocity = Vector3.ZERO; p.frozen = true; p.global_position = pos; p.bot = {"x":1}
	g.world.focus = pos
	var t=0
	while not g.world.area_loaded(pos) and t < 2000: await get_tree().process_frame; t+=1
	await w(0.5); p.frozen = false; await w(0.7); p.hp = 100; p.stamina = 100; p.fatigue = 0; p._air_speed=0
func tap(k): p.bot["tap_"+k] = true; await get_tree().process_frame; await get_tree().physics_frame; await get_tree().physics_frame; p.bot.erase("tap_"+k)
func aim(at):
	var d = (at - p.cam.global_position).normalized(); p.yaw = atan2(-d.x,-d.z); p.pitch = asin(d.y); await get_tree().process_frame; await get_tree().physics_frame; await get_tree().process_frame
func hammer():
	# tre colpi al centro
	var n=0
	while not p.hammer.is_empty() and n<3000:
		if abs(p.hammer_x()-0.5) < 0.05: await tap("use"); await w(0.25)
		else: await get_tree().process_frame
		n+=1
## Chi clicca giusto ma con un computer lento: il clic arriva "late" secondi dopo il passaggio al centro.
func hammer_late(late):
	var n = 0; var was = p.hammer_x() - 0.5
	while not p.hammer.is_empty() and n < 3000:
		await get_tree().physics_frame; n += 1; if p.hammer.is_empty(): break
		var e = p.hammer_x() - 0.5
		if e * was < 0.0 and p.hammer.t > 0.4: await w(late); await tap("use"); await w(0.3); if p.hammer.is_empty(): break
		was = p.hammer_x() - 0.5
func _ready():
	await get_tree().process_frame
	main._do_host(); Net.start_expedition(int(dev.a.get("seed","1000")), float(dev.a.get("taglia", "1"))); g = main.game
	while g.loading(): await get_tree().process_frame
	p = g.player; g.enemies.zombies.set_physics_process(false); g.enemies.set_physics_process(false); g.enemies.raiders.set_physics_process(false); g.enemies.director.set_physics_process(false); await w(1)
	ok("a terra al bivacco", p.is_on_floor(), p.global_position)
	p.bot = {"fwd":true}; var a = p.global_position; await w(1.5); ok("cammina", p.global_position.distance_to(a) > 2, p.global_position.distance_to(a)); p.bot={"x":1}
	# riposo
	p.global_position = g.gen.rests[0].pos + Vector3(0.9,0.6,0); await w(0.6); p.fatigue = 30; await aim(g.gen.rests[0].pos + Vector3.UP*0.3); print("  mira: ", p.target); await tap("interact"); await w(5); ok("ristoro", p.sitting and p.fatigue < 25, p.fatigue); p.sitting=false
	# primo pozzo
	var sh = null
	for i in g.gen._pa.size():
		if g.gen._fl[i] == 0.0 and g.gen._ab[i].y < -30: sh = i; break
	var top = g.gen._pa[sh]; var bot = top + g.gen._ab[sh]; print("pozzo ", top, " -> ", bot, " r ", g.gen._ra[sh])
	# arrampicata a parete
	var n0 = Vector3.ZERO; var c = Vector3.ZERO; var at = Vector3.ZERO; var t = 0.0
	# una parete vera: non l'apertura di una sala o di una nicchia
	for k in 24:
		n0 = Vector3.RIGHT.rotated(Vector3.UP, k * TAU / 8); c = top.lerp(bot, 0.15 + 0.12 * (k / 8)); t = g.gen.march(c, n0, 30.0); at = c + n0*(t-0.6)
		if t < 0 or absf(g.gen.normal(at, 0.8).y) > 0.5: continue
		await put(at - Vector3.UP*1.1); await aim(at + n0*2)
		if not p.ray(p.chest(), p.chest() + n0*1.3).is_empty(): break
	await tap("grab"); ok("afferra parete", p.mode == 1, p.global_position)
	var y = p.global_position.y; p.bot = {"fwd":true}; await w(3); ok("sale in parete", p.global_position.y > y + 1.5, "+%.1f m stamina %.0f roccia %s n %s" % [p.global_position.y-y, p.stamina, Bal.ROCK_NAME[p.rock], p.wall_n]); 
	p.bot = {"right":true}; a = p.global_position; await w(2); ok("traversa", p.global_position.distance_to(a) > 0.8, p.global_position.distance_to(a)); p.bot={"x":1}
	# paletto in parete
	if p.mode != 1: await tap("grab")
	p.stamina = 100
	await aim(p.cam.global_position - p.wall_n*1.0 + Vector3.UP*0.1)
	p.hand = Bal.HAND_ITEMS.find("piton"); await tap("use"); ok("inizia a martellare", not p.hammer.is_empty()); await hammer(); await w(0.2)
	print("    dopo il martello: modo ", p.mode, " roccia ", Bal.ROCK_NAME[p.rock], " stamina ", p.stamina, " vita ", p.hp, " paletti ", p.count("piton"), " a terra ", p.is_on_floor(), " n ", p.wall_n)
	var pid = 0
	for i in Net.objs: pid = i
	ok("paletto piantato", pid != 0, Net.objs.get(pid)); ok("cordino automatico", p.tie.get("kind","") == "cord")
	# caduta tenuta dal cordino
	p.bot={"fwd":true}; p.stamina=100; await w(2.5); p.bot={"x":1}; y = p.global_position.y; var above = p.chest().y - Net.objs[pid].data.pos.y
	if p.mode==1: await tap("grab")
	await w(4); ok("il cordino ferma la caduta", p.hang() and p.hp > 60, "sopra %.1f, sotto %.1f, vita %.0f, stam %.0f" % [above, Net.objs[pid].data.pos.y - p.chest().y, p.hp, p.stamina])
	p.stamina = 20; await w(3); ok("riposo appeso", p.stamina > 45, p.stamina)
	var had = p.hand; p.bag.add("machete", 1); p.hand = Bal.HAND_ITEMS.find("machete"); p.bot = {"grab": true}; await w(0.5); ok("appesi si para", p.hang() and p.guarding, [p.hang(), p.guarding])
	if dev.a.has("foto"): await dev.shot("appeso")
	p.bot = {"grab": true, "fwd": true}; await w(0.1); ok("mentre ci si tira su no", not p.guarding or not p.hang()); p.bot = {"x": 1}; p.hand = had; await w(1.0)
	# corda sul paletto, dal bordo
	await aim(Net.objs[pid].data.pos + Net.objs[pid].data.n*0.1); print("  mira ", p.target.get("type"), " dist ", p.cam.global_position.distance_to(Net.objs[pid].data.pos))
	p.bot={"fwd":true}; await w(2.5); p.bot={"x":1}; await aim(Net.objs[pid].data.pos + Net.objs[pid].data.n*0.1); p.hand = Bal.HAND_ITEMS.find("rope"); print("  mira ", p.target)
	await tap("use"); await w(0.3); var rid = Net.rope_on(pid); ok("corda legata", rid != 0)
	if rid != 0:
		var path = g.rope_paths[rid]; print("  corda ", path.size(), " punti, scende ", path[0].y - path[-1].y)
		p.grab_rope(rid, 1.0); await w(0.5); ok("agganciato alla corda", p.tie.kind == "rope")
		y = p.global_position.y; p.bot={"back":true}; await w(4); ok("si cala", p.global_position.y < y - 7, "%.1f m, pivot %d" % [y-p.global_position.y, p.tie.piv.size()])
		p.bot={"back":true,"sprint":true}; y=p.global_position.y; await w(1.5); print("  veloce ", y-p.global_position.y)
		p.pitch = 0.6; p.bot={"fwd":true}; p.stamina=100; y = p.global_position.y; await w(4); p.pitch = 0.0; ok("risale", p.global_position.y > y + 3 or p.is_on_floor(), p.global_position.y-y)
		p.velocity += Basis(Vector3.UP, p.yaw).x * 1.5; p.bot={"right":true}; a=p.global_position; var mx=0.0      # da fermi A/D non bastano: serve una spinta
		for i in 120: await get_tree().physics_frame; mx=max(mx,p.global_position.distance_to(a))
		ok("pendolo", mx > 0.7 or p.is_on_floor(), mx)
		p.bot={"back":true}
		var far=0.0
		for i in 60*25: 
			await get_tree().physics_frame
			if p.tie.is_empty(): break
			far = max(far, p.tie_used()+p.tie.piv[-1].distance_to(p.chest()))
			if p.is_on_floor(): break
		ok("mai oltre 40 m", far < 41.0, "%.1f a terra %s vita %.0f" % [far, p.is_on_floor(), p.hp]); p.bot={"x":1}
		p.untie(); await w(0.2); var nr = p.count("rope"); var pp = g.rope_paths[rid]; var low = g.gen.drop(pp[-1] + Vector3.UP * 0.5, 40.0)
		var back = p.global_position; await put(low + Vector3.UP * 0.2); print("    in basso, a ", pp[0].distance_to(p.chest()), " m dall'attacco"); var saw = false
		for q in pp:
			if absf(q.y - p.chest().y) < 1.5: await aim(q); await w(0.1); if p.target.get("type", "") == "rope": saw = true; ok("dal basso niente [X]", not p.target.take and not p.target.text.contains("[X]"), p.target.text); break
		ok("corda mirata dal basso", saw); p.bot = {"recover": true}; await w(1.8); p.bot = {"x": 1}; Net.take(rid); await w(0.2); ok("dal basso non si toglie", Net.objs.has(rid) and p.count("rope") == nr)
		p.set_physics_process(false); var pd = Net.objs[pid].data; p.global_position = pd.pos + pd.n * 0.9 - Vector3.UP * 0.6; await w(0.2); p.velocity = Vector3.ZERO; p.set_physics_process(true); p.frozen = true
		await aim(pd.pos + pd.n * 0.1); await w(0.1); var tt = g.find_target(p.cam.global_position, -p.cam.global_basis.z, p); ok("dal picchetto si'", tt.get("take", false) and tt.get("take_id", tt.id) == rid, tt); p.target = tt; p._hold_done("recover"); await w(0.3); p.frozen = false
		ok("recupera la corda dall'attacco", p.count("rope") == nr+1 and Net.objs.has(pid) and not Net.objs.has(rid))
	# caduta mortale / danno
	# piedi al bordo: mantle
	print("FALLITI ", fails); get_tree().quit()
