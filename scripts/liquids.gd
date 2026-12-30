class_name Liquids
extends Node3D
## Pozze di liquidi da raccogliere un quarto alla volta con un'ampolla vuota, e pentole posate a terra da cui servirsi (concept, 0.42).
## Quanto resta in una pozza lo dice Net.opened: quattro indici per pozza da Bal.LIQ, ognuno un quarto gia' preso. Cosi' chi entra
## dopo vede lo stesso livello e in due non si prende lo stesso quarto.

const FAR := 45.0
const SIDES := 11
const WIDE := [0.0, 0.50, 0.66, 0.82, 1.0]      ## larghezza per quarti rimasti
const SHOWN := {"l_piss": Color(0.26, 0.19, 0.045, 0.62), "l_blood": Color(0.17, 0.018, 0.015, 0.90), "l_oil": Color(0.022, 0.018, 0.012, 0.93), "l_sap": Color(0.03, 0.26, 0.13, 0.72)}

var game: Game
var nodes := {}      ## pozza -> {n, left}
var _t := 0.0

func left(i: int) -> int:
	var n: int = game.gen.liquids[i].full
	for j in 4: n -= int(Net.opened.has(Bal.LIQ + i * 4 + j))
	return maxi(0, n)

func dip(i: int) -> void:
	var p := game.player
	if left(i) <= 0: return
	if p.have("vial") <= 0:
		game.hud.say("Serve un'ampolla vuota", "vial", true)
		return
	for j in 4:
		if Net.opened.has(Bal.LIQ + i * 4 + j): continue
		Net.open_cache(Bal.LIQ + i * 4 + j)
		return

## Un quarto e' andato: chi l'ha preso ha l'ampolla piena.
func taken(at: int, by: int) -> void:
	var i := at / 4
	if i >= game.gen.liquids.size(): return
	var L: Dictionary = game.gen.liquids[i]
	Sfx.at("splat", L.pos, -10.0, 1.5)
	_t = 0.0
	var p := game.player
	if by != Net.me() or p == null or not p.alive or p.have("vial") <= 0: return
	if p.bag.remove("vial") > 0: p.sack.remove("vial")
	game._forage({}, 3.0)
	game.hud.got({L.k: 1})
	p.add_item(L.k, 1)
	p._vm.strike()

## Si serve dalla pentola a terra.
func serve(id: int) -> void:
	var p := game.player
	if not Net.objs.has(id) or Cook.portions(Net.objs[id].data.d) <= 0:
		game.hud.say("È vuota: [X] riprendila", "pot", true)
		return
	if p.have("bowl") <= 0:
		game.hud.say("Serve una ciotola vuota", "bowl", true)
		return
	if p.bag.remove("bowl") > 0: p.sack.remove("bowl")
	Net.serve(id)
	Sfx.play("splat", -14.0, 0.9)

func aim(p: Player, o: Vector3, test: Callable, bs: float, best: Dictionary) -> Array:
	for i in game.gen.liquids.size():
		var L: Dictionary = game.gen.liquids[i]
		if absf(L.pos.y - o.y) > 4.0 or L.pos.distance_squared_to(o) > 30.0: continue
		var n := left(i)
		if n <= 0: continue
		var s: float = test.call(L.pos + Vector3.UP * 0.05, 0.85, 2.8, 0.1)
		if s < bs:
			bs = s
			best = {"type": "liquid", "id": i, "icon": L.k, "name": "%s   %d/4" % [Bal.LIQUID_NAME[L.k], n], "text": "[E] Riempi un'ampolla   ×%d" % p.have("vial") if p.have("vial") > 0 else "Serve un'ampolla vuota"}
	for id in Net.objs:
		var ob: Dictionary = Net.objs[id]
		if ob.kind != "pot": continue
		var s: float = test.call(ob.data.pos + Vector3.UP * 0.1, 0.5, 2.8, 0.0)
		if s < bs:
			bs = s
			var n := Cook.portions(ob.data.d)
			best = {"type": "pot", "id": id, "take": true, "icon": ob.data.k, "name": Cook.name_of(ob.data.k, ob.data.d) + ("   %d/4" % n if n > 0 else ""),
				"text": ("" if n <= 0 else ("[E] Riempi una ciotola   ×%d    " % p.have("bowl") if p.have("bowl") > 0 else "Serve una ciotola vuota    ")) + "[X] Riprendi"}
	return [bs, best]

func _process(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or game.player == null or game.gen == null: return
	_t = 0.4
	var o := game.focus_pos()
	for i in game.gen.liquids.size():
		var L: Dictionary = game.gen.liquids[i]
		var n := left(i)
		var near: bool = L.pos.distance_squared_to(o) < FAR * FAR
		if nodes.has(i):
			if near and nodes[i].left == n: continue
			nodes[i].n.queue_free()
			nodes.erase(i)
		if near and n > 0:
			var m := _build(i, L, n)
			if m: nodes[i] = {"n": m, "left": n}

func _build(i: int, L: Dictionary, n: int) -> Node3D:
	var h := game.player.ray(L.pos + Vector3.UP * 0.6, L.pos + Vector3.DOWN * 1.2)
	if h.is_empty(): return null      # la roccia qui non e' ancora solida
	L.pos = h.position
	var g := RandomNumberGenerator.new()
	g.seed = hash([game.gen.seed_v, "pozza", i])
	var rings := [[], []]
	for j in SIDES:
		var a := j * TAU / SIDES + g.randf_range(-0.16, 0.16)
		var r: float = g.randf_range(0.55, 0.92) * WIDE[n]
		for q in 2: rings[q].append(_floor(L.pos, Vector3(cos(a), 0, sin(a)) * r * [0.72, 1.0][q]) - L.pos)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col: Color = SHOWN[L.k]
	var rim := Color(col.darkened(0.25), col.a * 0.55)      # al bordo e' un velo: si vede la roccia sotto
	for j in SIDES:
		var k := (j + 1) % SIDES
		for x: Array in [[Vector3.UP * 0.02, col], [rings[0][j], col], [rings[0][k], col], [rings[0][j], rim], [rings[1][j], rim], [rings[1][k], rim], [rings[0][j], rim], [rings[1][k], rim], [rings[0][k], rim]]:
			st.set_color(x[1])
			st.set_normal(Vector3.UP)
			st.add_vertex(x[0])
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.position = L.pos
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mt := StandardMaterial3D.new()
	mt.vertex_color_use_as_albedo = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.roughness = 0.12
	mt.metallic_specular = 0.8
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	if L.k == "l_sap":
		mt.emission_enabled = true
		mt.emission = Color(col, 1.0) * 0.45
		game._omni(m, Vector3.UP * 0.5, Color(0.30, 0.95, 0.52), 0.35, 3.5)
	m.material_override = mt
	add_child(m)
	return m

func _floor(at: Vector3, off: Vector3) -> Vector3:
	var h := game.player.ray(at + off + Vector3.UP * 0.4, at + off + Vector3.DOWN * 0.5)
	return (h.position if not h.is_empty() else at + off) + Vector3.UP * 0.02
