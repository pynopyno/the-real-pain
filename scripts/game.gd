class_name Game
extends Node3D
## Un livello in corso: caverna, oggetti piazzati, nube, luci, spettatore.

var gen: CaveGen
var world: CaveWorld
var player: Player
var hud: Hud
var main: Node
var sens := 1.0
var auto_clip := false
var rope_paths := {}
var spect := 0
var bottega: Bottega
var menu_open := false
var parley := preload("res://scripts/patrouille_dialog.gd").new()

var _nodes := {}
var _avatars := {}
var _cache_nodes: Array[Node3D] = []
var _braz: Array[Node3D] = []
var _balls := []
var _lines := {}
var _rope_mat: ShaderMaterial
var _env: Environment
var _tox: Array[MeshInstance3D] = []
var _send := 0.0
var _ghost: MeshInstance3D
var _ghost_mat: StandardMaterial3D
var _scam: Camera3D
var _ups := {}        ## stanze in cima, per numero d'entrata -> Stanza
var _downs := {}      ## e quelle dei rifugi in fondo
var _within := -1     ## il rifugio in cui sto, -1 = fuori
var _hearths: Array[OmniLight3D] = []      ## i fuochi dei bivacchi
var _drip := 3.0
var dread: Dread
var outline: Outline
var enemies: Enemies
var magic: Magic
var _loading := true
var arriving := false      ## si arriva dal passaggio: niente buio, niente attesa

func _ready() -> void:
	if gen == null: gen = CaveGen.new(Net.seed_v, Net.level, Net.size, Net.borghi, Net.limite_borghi, Net.cave_form)
	gen.enter(Net.via)
	_make_env()
	world = preload("res://scripts/bordi_mondo.gd").new()      # rive, cespugli, rottami e arredi sopra la roccia (0.63, da Codex): solo aspetto
	world.quality = int(main.profile.quality)
	add_child(world)
	_rope_mat = ShaderMaterial.new()
	_rope_mat.shader = load("res://shaders/rope.gdshader")
	hud = Hud.new()
	hud.game = self
	add_child(hud)
	_scam = Camera3D.new()
	_scam.far = 260
	_scam.fov = 75
	add_child(_scam)
	_build_places()
	enemies = Enemies.new()
	enemies.game = self
	add_child(enemies)
	parley.game = self
	add_child(parley)
	magic = Magic.new()
	magic.game = self
	add_child(magic)
	magic.build()
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost = MeshInstance3D.new()
	_ghost.material_override = _ghost_mat
	add_child(_ghost)
	Net.obj_added.connect(_on_add)
	Net.obj_removed.connect(_on_remove)
	Net.cache_result.connect(_on_cache)
	Net.brazier_lit.connect(_on_lit)
	Net.pstate.connect(_on_state)
	Net.effect.connect(_on_effect)
	Net.granted.connect(_on_granted)
	Net.got_bag.connect(func(a):
		var pk := Bag.from(a)
		if player and player.alive and pk.is_pack() and player.bag.kind == 0:
			player.wear(pk)
			hud.say("Zaino indossato", "pack")
		elif player == null or not player.alive or player.sack: Net.place("bag", {"pos": gen.drop(focus_pos() + Vector3.UP * 0.8, 60.0), "bag": a, "name": "Zaino" if pk.is_pack() else "Borsa"})
		else:
			player.sack = pk
			hud.say("[Tab] apri   [H] posa", "sack"))
	Net.revived.connect(_on_revived)
	Net.sealed.connect(_on_sealed)
	Net.message.connect(func(t): hud.say(t))
	for id in Net.objs:
		_on_add(id)
	liquids.game = self
	add_child(liquids)
	segreti.game = self
	add_child(segreti)
	for i in Net.opened:
		if i < Bal.HEAP: _open_vis(i)
	for i in Net.lit:
		_on_lit(i)
	if Net.my_status() == "cave":
		player = Player.new()
		player.game = self
		player.gen = gen
		add_child(player)
		var a := TAU * (Net.players.keys().find(Net.me())) / 8.0
		player.global_position = gen.drop(gen.start_pos + Vector3(cos(a) * 2.2, 2.0, sin(a) * 2.2)) + Vector3.UP * 0.25
		var f := gen.away[maxi(gen.tops.find(gen.start_pos), 0)] - gen.start_pos
		player.yaw = atan2(-f.x, -f.z)
		var G := gen.gate(true)
		if not G.is_empty():      # si arriva dal passaggio, nello stesso punto e con lo stesso sguardo di un istante prima
			var was: Dictionary = main.carry.get("room", {})
			player.global_position = G.xf * (was.pos if not was.is_empty() else Vector3(cos(a) * 1.8, 0.1, sin(a) * 1.8))
			player.yaw = G.yaw + was.get("yaw", 0.0)
			player.pitch = was.get("pitch", 0.0)
			arriving = not was.is_empty()
		main.load_player(player)
		sight()
		world.start(gen, player.global_position)
		if not G.is_empty(): player.frozen = false      # il pavimento della stanza c'e' gia'
		await world.ready_around
		await get_tree().physics_frame
		if is_instance_valid(player):
			player.frozen = false
	else:
		world.start(gen, gen.start_pos)
	_build_near(player.global_position if player else gen.start_pos, 60000)
	_loading = false
	for k in _ups: _ups[k].swing(1, true, k != Net.via)
	hud.intro()
	outline = Outline.new()
	outline.game = self
	add_child(outline)
	dread = Dread.new()
	dread.game = self
	add_child(dread)

func loading() -> bool:
	return _loading

func input_ok() -> bool:
	return not menu_open and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Time.get_ticks_msec() >= parley.release_at

func _make_env() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color.BLACK
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.24, 0.44, 0.46)
	_env.ambient_light_energy = Bal.AMBIENT
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.tonemap_exposure = 1.25
	_env.fog_enabled = true
	_env.fog_light_color = Color(0.009, 0.013, 0.014)
	_env.fog_density = 0.018
	_env.glow_enabled = true
	_env.glow_intensity = 0.7
	_env.glow_bloom = 0.04
	_env.ssao_radius = 1.6
	_env.ssao_intensity = 2.6
	_env.ssao_light_affect = 0.25
	_env.volumetric_fog_density = 0.016
	_env.volumetric_fog_albedo = Color(0.75, 0.72, 0.68)
	_env.volumetric_fog_length = 40.0
	_env.volumetric_fog_ambient_inject = 0.0
	apply_quality(int(main.profile.quality))
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)

func apply_quality(q: int) -> void:
	_env.ssao_enabled = q == 2
	_env.volumetric_fog_enabled = q == 2
	_env.glow_enabled = q > 0

## Casse, corpi, bracieri: accesi solo se vicini, prima esistevano per tutta la profondita'.
var segreti := Segreti.new()
var _far: Array = []      # [nodo, distanza]
var _far_t := 0.0

## Cose lontane ancora da costruire: [punto, distanza, come si fa]. In un chilometro sono migliaia, farle tutte all'arrivo fermava lo schermo per secondi.
var _later: Array = []

func later(p: Vector3, dist: float, make: Callable) -> void:
	_later.append([p, dist + 12.0, make])

## Costruisce quelle a portata, poche alla volta: le altre al giro dopo.
func _build_near(c: Vector3, budget := 4000) -> void:
	var t := Time.get_ticks_usec()
	var i := _later.size() - 1
	while i >= 0:
		var l: Array = _later[i]
		if l[0].distance_squared_to(c) < l[1] * l[1]:
			_later[i] = _later[-1]
			_later.pop_back()
			l[2].call()
			if Time.get_ticks_usec() - t > budget:
				_far_t = 0.0      # ce ne possono essere altre: si riprende al prossimo fotogramma
				return
		i -= 1

func _cull_far(c: Vector3) -> void:
	_build_near(c)
	for f in _far:
		var v: bool = f[0].global_position.distance_squared_to(c) < f[1] * f[1]
		if f[0].visible != v:
			f[0].visible = v

# --------------------------------------------------------- luoghi del livello

## Il bivacco davanti a un'entrata: fuoco, tenda e asino.
func _camp(k: int) -> void:
	var c := gen.tops[k]
	var side := gen.camp_side(k)
	var fp := gen.drop(c + side * 2.6 + Vector3.UP * 1.5)
	var fire := Node3D.new()
	fire.position = fp
	add_child(fire)
	var w := ViewModel.mat(Color(0.10, 0.06, 0.04))
	for i in 5:
		ViewModel.part(fire, ViewModel.cyl(0.05, 0.06, 0.8), w, Vector3(0, 0.12, 0), Vector3(PI / 2 - 0.25, i * 1.256, 0))
	ViewModel.flame(fire, Vector3(0, 0.55, 0), Vector2(0.9, 1.1))
	_hearths.append(_omni(fire, Vector3(0, 0.9, 0), Color(1, 0.55, 0.22), 2.4, 13.0, true))
	var tp := gen.drop(c + side * 6.2 + Vector3.UP * 2.0)
	var tent := Node3D.new()
	tent.position = tp
	tent.rotation.y = atan2(side.x, side.z)
	add_child(tent)
	var pr := PrismMesh.new(); pr.size = Vector3(2.4, 1.6, 3.0)
	ViewModel.part(tent, pr, ViewModel.mat(Color(0.42, 0.09, 0.05), 0.9), Vector3(0, 0.75, 0))
	pr = PrismMesh.new(); pr.size = Vector3(1.4, 1.2, 0.02)
	ViewModel.part(tent, pr, ViewModel.mat(Color(0.01, 0.01, 0.01), 1.0), Vector3(0, 0.55, -1.505))
	_far.append([fire, 70.0])
	_far.append([tent, 70.0])
	var ass := Critters.mule(self, k)
	if ass: _far.append([ass, 70.0])

func _build_places() -> void:
	for k in gen.tops.size(): _camp(k)
	bottega = Bottega.new()
	bottega.game = self
	add_child(bottega)
	bottega.build()
	for r in gen.rests:
		_rest(r, gen.rests.find(r) < gen.tops.size())
	# casse e cadaveri
	for i in gen.caches.size():
		var k: Dictionary = gen.caches[i]
		var n := Node3D.new()
		n.position = k.pos
		n.rotation.y = k.yaw
		add_child(n)
		_cache_nodes.append(n)
		later(k.pos, 45.0, _cache_look.bind(i))
	# punti luce
	for p in gen.braziers:
		var n := Node3D.new()
		n.position = p
		add_child(n)
		later(p, 85.0, _brazier_look.bind(n))
		_braz.append(n)
	# i passaggi: da quello in cima si arriva, da quello in fondo si scende
	for G in gen.gates:
		var st := Stanza.new()
		add_child(st)
		st.build(G)
		(_ups if G.up else _downs)[G.n] = st
		if not G.up: st.swing(0, true, true)
		_far.append([st, 90.0])
	for n in _cache_nodes: _far.append([n, 45.0])
	for n in _braz: _far.append([n, 85.0])
	_water_view = WaterView.new(self)
	# nube
	var pm := PlaneMesh.new(); pm.size = Vector2(130, 130)
	var tm := ShaderMaterial.new()
	tm.shader = load("res://shaders/toxic.gdshader")
	tm.set_shader_parameter("tex_h", load("res://assets/tex/rock.png"))
	for i in 3:
		var m := MeshInstance3D.new()
		m.mesh = pm
		m.material_override = tm
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
		_tox.append(m)

func _brazier_look(n: Node3D) -> void:
	var stone := ViewModel.mat(Color(0.16, 0.15, 0.15), 0.9)
	ViewModel.part(n, ViewModel.cyl(0.18, 0.4, 1.5), stone, Vector3(0, 0.7, 0))
	ViewModel.part(n, ViewModel.cyl(0.6, 0.25, 0.4), stone, Vector3(0, 1.6, 0))
	for j in 3:
		ViewModel.part(n, ViewModel.box(Vector3(0.03, 0.34, 0.02)), ViewModel.mat(Color(0.35, 0.02, 0.01), 1.0, Color(0.5, 0.02, 0.0)), Vector3(sin(j * 2.1) * 0.27, 0.95, cos(j * 2.1) * 0.27), Vector3(0, j * 2.1, 0.4 * (j - 1)))

## Cassa, fagotto o cadavere: si costruisce quando qualcuno si avvicina.
func _cache_look(i: int) -> void:
	var k: Dictionary = gen.caches[i]
	var n := _cache_nodes[i]
	if k.kind == "corpse":
		_corpse(n, Color(0.55, 0.07, 0.05).lerp(Color(0.25, 0.24, 0.2), float(i % 4) * 0.25), i % 3 == 0, i * 3 % Body.NAMES.size())
	else:
		if k.kind == "stash":      # un fagotto col colore del mestiere
			var tone: Color = {"cura": Color(0.52, 0.47, 0.40), "mensa": Color(0.36, 0.22, 0.12), "guardia": Color(0.24, 0.12, 0.10), "scuola": Color(0.12, 0.24, 0.24)}.get(k.tema, Color(0.30, 0.24, 0.16))
			var sack := Node3D.new()
			sack.name = "lid"
			n.add_child(sack)
			var cl := ViewModel.mat(tone, 0.95)
			ViewModel.part(sack, ViewModel.box(Vector3(0.36, 0.22, 0.30)), cl, Vector3(0, 0.11, 0), Vector3(0, 0.2, 0.04))
			ViewModel.part(sack, ViewModel.cyl(0.05, 0.13, 0.14), cl, Vector3(0.01, 0.28, 0), Vector3(0.1, 0, 0.12))
			ViewModel.part(sack, ViewModel.torus(0.04, 0.07), ViewModel.mat(Color(0.26, 0.17, 0.09), 0.9), Vector3(0.0, 0.26, 0))
			return
		var wood := ViewModel.mat(Color(0.23, 0.15, 0.09) if not k.has("vault") else Color(0.15, 0.12, 0.10), 0.95)
		if k.has("vault"):
			for x: float in [-0.3, 0.3]: ViewModel.part(n, ViewModel.box(Vector3(0.08, 0.53, 0.64)), ViewModel.mat(Color(0.42, 0.28, 0.13), 0.4, Color.BLACK, 0.7), Vector3(x, 0.26, 0))
		ViewModel.part(n, ViewModel.box(Vector3(0.9, 0.5, 0.6)), wood, Vector3(0, 0.25, 0))
		var lid := ViewModel.part(n, ViewModel.box(Vector3(0.96, 0.08, 0.66)), ViewModel.mat(Color(0.30, 0.28, 0.27), 0.5, Color.BLACK, 0.6), Vector3(0, 0.53, 0))
		lid.name = "lid"
		if k.has("schema"): ViewModel.part(lid, ViewModel.cyl(0.04, 0.04, 0.5), ViewModel.mat(Color(0.75, 0.82, 0.9), 0.8, Color(0.10, 0.22, 0.32)), Vector3(0, 0.08, 0), Vector3(0, 0.5, PI / 2))      # il rotolo dello schema
	if Net.opened.has(i): _open_vis(i)

const WaterView = preload("res://scripts/water_view.gd")
var _water_view: WaterView

## Ristoro: sedie di recupero in cerchio, oppure una panca di fortuna.
func _rest(r: Dictionary, bivouac: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(r.pos)
	var root := Node3D.new()
	root.position = r.pos
	root.rotation.y = r.yaw
	add_child(root)
	_far.append([root, 50.0])
	var wood := ViewModel.mat(Color(0.27, 0.19, 0.12), 0.95)
	var rust := ViewModel.mat(Color(0.33, 0.15, 0.08), 0.8, Color.BLACK, 0.3)
	var rub := ViewModel.mat(Color(0.03, 0.03, 0.03), 0.9)
	var rag := ViewModel.mat(Color(0.35, 0.10, 0.07), 1.0)
	var seat := func(lp: Vector3, yaw: float, kind: int) -> void:
		var s := Node3D.new()
		var w: Vector3 = root.transform * lp
		s.position = Vector3(lp.x, gen.drop(w + Vector3.UP * 0.9, 3.0).y - root.position.y, lp.z)
		s.rotation.y = yaw
		root.add_child(s)
		match kind:
			0: # sedia di assi, una gamba piu' corta
				ViewModel.part(s, ViewModel.box(Vector3(0.44, 0.04, 0.42)), wood, Vector3(0, 0.44, 0), Vector3(0.05, 0, 0.04))
				ViewModel.part(s, ViewModel.box(Vector3(0.40, 0.12, 0.03)), wood, Vector3(0, 0.82, 0.20), Vector3(0.1, 0, 0.08))
				for x in [-0.18, 0.18]:
					ViewModel.part(s, ViewModel.box(Vector3(0.04, 0.9, 0.04)), wood, Vector3(x, 0.44, 0.19), Vector3(0.06, 0, 0))
					ViewModel.part(s, ViewModel.box(Vector3(0.04, 0.44, 0.04)), wood, Vector3(x, 0.22, -0.17))
			1: # pila di copertoni con uno straccio
				for i in 3: ViewModel.part(s, ViewModel.torus(0.17, 0.33), rub, Vector3(i * 0.02, 0.08 + i * 0.155, 0))
				ViewModel.part(s, ViewModel.box(Vector3(0.42, 0.05, 0.38)), rag, Vector3(0, 0.49, 0), Vector3(0, 0.4, 0.05))
			_: # fusto tagliato
				ViewModel.part(s, ViewModel.cyl(0.27, 0.27, 0.42), rust, Vector3(0, 0.21, 0))
				ViewModel.part(s, ViewModel.box(Vector3(0.5, 0.035, 0.3)), wood, Vector3(0, 0.44, 0), Vector3(0, 0.3, 0))
	if r.kind == 0:
		var n := rng.randi_range(3, 4)
		for i in n:
			var a := TAU * i / n + rng.randf_range(-0.2, 0.2)
			seat.call(Vector3(sin(a), 0, cos(a)) * 1.45, a, rng.randi_range(0, 2))
	else:
		for x in [-0.62, 0.62]:
			ViewModel.part(root, ViewModel.torus(0.16, 0.31), rub, Vector3(x, 0.10, 0.9))
			ViewModel.part(root, ViewModel.torus(0.16, 0.31), rub, Vector3(x, 0.25, 0.9))
		for i in 2: ViewModel.part(root, ViewModel.box(Vector3(1.9, 0.045, 0.19)), wood, Vector3(0, 0.40 + i * 0.01, 0.80 + i * 0.21), Vector3(0, 0.03 * i, 0.02))
		ViewModel.part(root, ViewModel.box(Vector3(1.7, 0.4, 0.03)), rust, Vector3(0, 0.72, 1.10), Vector3(0.18, 0, 0.03))
	if not bivouac:   # una lucerna quasi spenta, chissa' accesa da chi
		ViewModel.part(root, ViewModel.cyl(0.1, 0.12, 0.2), rust, Vector3(0, 0.08, 0))
		ViewModel.flame(root, Vector3(0, 0.27, 0), Vector2(0.13, 0.22))
		_omni(root, Vector3(0, 0.55, 0), Color(1, 0.58, 0.25), 0.8, 7.0).add_to_group("flick")

func _corpse(n: Node3D, c: Color, lamp: bool, look: int, live := false, yaw := INF) -> void:
	var b := Body.make(look, c)
	b.fall(live)
	# steso lungo il pendio, non a mezz'aria
	var up := gen.normal(n.position, 0.8)
	n.basis = Basis(Quaternion(Vector3.UP, up) if up.y > 0.55 else Quaternion.IDENTITY) * Basis(Vector3.UP, n.rotation.y if yaw == INF else yaw)
	n.add_child(b)
	if lamp:
		var l := _omni(n, Vector3(0.2, 0.45, 0.6), Color(0.62, 0.90, 0.80), 0.7, 7.0)
		l.set_meta("flick", true)
		l.add_to_group("flick")

func _omni(p: Node3D, pos: Vector3, c: Color, e: float, r: float, sh := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = c
	l.light_energy = e
	l.omni_range = r
	l.shadow_enabled = sh
	l.distance_fade_enabled = true
	l.distance_fade_begin = 55.0
	l.distance_fade_shadow = 22.0
	p.add_child(l)
	return l

# ----------------------------------------------------------- oggetti piazzati

func _on_add(id: int) -> void:
	var o: Dictionary = Net.objs[id]
	var d: Dictionary = o.data
	var n: Node3D = null
	match o.kind:
		"piton":
			n = Node3D.new()
			ViewModel.build_piton(n)
			n.position = d.pos + d.n * 0.05
			n.basis = Basis(Quaternion(Vector3.UP, d.n))
			n.scale = Vector3.ONE * (2.0 if d.has("hook") else 1.25)
			if d.by == Net.me() and auto_clip and player and player.alive:
				player.clip_cord(id)
			auto_clip = false if d.by == Net.me() else auto_clip
		"rope":
			var p := rope_drop(Net.objs[d.piton].data)
			rope_paths[id] = p
			n = MeshInstance3D.new()
			n.mesh = tube(p, 0.017)
			n.material_override = _rope_mat
			Sfx.at("rope", p[0], 0.0)
			if player: player.to_rope()
		"ladder":
			n = _ladder_node(d.a, d.b)
			Sfx.at("ladder", d.a, 0.0)
		"drop":
			n = ItemModel.pile(d.items, id)
			if d.items.has("ichor"):
				var mat:=StandardMaterial3D.new()
				mat.albedo_color=Color(.037,.25,.19)
				mat.roughness=.14
				mat.emission_enabled=true
				mat.emission=Color(.03,.38,.28)
				mat.emission_energy_multiplier=.55
				for j in 8:
					var blob:=MeshInstance3D.new()
					blob.mesh=SphereMesh.new()
					blob.material_override=mat
					blob.position=Vector3(cos(j*2.4)*j*.053,.012,sin(j*2.4)*j*.042)
					blob.scale=Vector3(.88-j*.08,.017,.72-j*.06)
					n.add_child(blob)
			else:_unlaid[id] = true
			n.position = d.pos
		"foam":
			n = _foam_node()
			n.position = d.pos
			gen.add_foam(id, d.pos, Bal.FOAM_R)
			_soft.append(n)
			Sfx.at("splat", d.pos, 0.0, 0.7)
		"lamp":
			n = Node3D.new()
			n.position = d.pos
			ViewModel.part(n, ViewModel.cyl(0.09, 0.12, 0.08), ViewModel.mat(Color(0.12, 0.12, 0.13), 0.6), Vector3(0, 0.04, 0))
			ViewModel.part(n, ViewModel.cyl(0.06, 0.06, 0.18), ViewModel.mat(Color(1, 0.85, 0.6), 0.5, Color(1.6, 1.1, 0.6)), Vector3(0, 0.17, 0))
			_omni(n, Vector3(0, 0.6, 0), Color(1.0, 0.80, 0.52), 1.9, 13.0)
			lamps[id] = d.pos
		"fire":
			n = Node3D.new()
			n.position = d.pos
			for i in 4: ViewModel.part(n, ViewModel.cyl(0.035, 0.045, 0.5), ViewModel.mat(Color(0.10, 0.06, 0.04)), Vector3(0, 0.08, 0), Vector3(PI / 2 - 0.25, i * 1.571, 0))
			ViewModel.flame(n, Vector3(0, 0.36, 0), Vector2(0.55, 0.7))
			_omni(n, Vector3(0, 0.7, 0), Color(1, 0.55, 0.22), 1.9, 10.0).add_to_group("glow")
			lamps[id] = d.pos
			fires[id] = d.pos
			if not _loading: Sfx.at("splat", d.pos, -8.0, 0.5)
		"pot":
			n = Node3D.new()
			n.position = d.pos
			n.rotation.y = id * 1.7
			n.add_child(ItemModel.make(d.k))
			_unlaid[id] = true
		"body":
			n = Node3D.new()
			n.position = d.pos
			_corpse(n, d.color, true, d.look, not _loading, d.yaw)
			if not _loading and d.from.y - d.pos.y > 0.6:      # morto in aria o in parete: precipita
				n.position = d.from
				n.create_tween().tween_property(n, "position", d.pos, sqrt(2.0 * (d.from.y - d.pos.y) / Bal.GRAVITY)).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		"bag":
			n = Node3D.new()
			n.position = d.pos
			n.rotation.y = id * 1.7
			n.add_child(ItemModel.make("sack" if str(d.get("name", "")).begins_with("Borsa") else "oldpack"))
			_unlaid[id] = true
		"tag":
			n = Segni.node(d, not _loading)
			if not _loading:
				Sfx.at("slide", d.pos, -14.0, 1.5, 14.0)
				if _avatars.has(d.by): _avatars[d.by].swing(1)
	if n:
		add_child(n)
		_nodes[id] = n

func _on_remove(id: int, why: String) -> void:
	if _nodes.has(id):
		if why == "take":
			Sfx.at("pickup", _nodes[id].global_position if Net.objs[id].kind != "rope" else rope_paths[id][0], -6.0)
		_nodes[id].queue_free()
		_nodes.erase(id)
	rope_paths.erase(id)
	lamps.erase(id)
	fires.erase(id)
	if gen.foams.has(id):
		Sfx.at("rocks", gen.foams[id][0], -4.0, 1.5)
		gen.del_foam(id)

var lamps := {}
var fires := {}            ## falo' posati: id -> punto. Stanno anche in lamps, per la luce

## Quanto dista il fuoco acceso piu' vicino: bivacco, falo', bracieri.
func fire_far(p: Vector3) -> float:
	var d := INF
	for h in _hearths: d = minf(d, h.global_position.distance_to(p))
	for id in fires: d = minf(d, fires[id].distance_to(p))
	for i in Net.lit: d = minf(d, (gen.braziers[i] + Vector3.UP).distance_to(p))
	return d

## Freddo (sotto zero) o caldo del posto. Come il colore della roccia, sfuma da un bioma all'altro; piu' si va a fondo (e nei livelli dopo) piu' pesa.
func climate(p: Vector3) -> float:
	var f := gen.biome_f(p.y)
	var i := int(f)
	var t: float = Bal.CLIMATE[gen._biomes[i]]
	if i < 2: t = lerpf(t, Bal.CLIMATE[gen._biomes[i + 1]], smoothstep(0.85, 1.0, f - i))
	return t * clampf(0.55 + 0.15 * (Net.level - 1) + 0.1 * f, 0.0, 1.0)

## C'e' acqua dove guardo, a portata di mano?
func water_seen(o: Vector3, d: Vector3) -> bool:
	for t: float in [0.6, 1.1, 1.6, 2.1, 2.6]:
		var q := o + d * t
		if gen.water_at(q).x > 0.0: return true
		if gen.sdf(q) > 0.1: return false
	return false
var _soft: Array = []      ## schiuma fresca: diventa solida solo quando nessuno ci sta dentro
static var _lump: ArrayMesh

func _foam_node() -> StaticBody3D:
	if _lump == null:
		# bolle sfaccettate, uguali per tutti
		var g := RandomNumberGenerator.new()
		g.seed = 5
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 11:
			var c := Vector3.ZERO if i == 0 else Vector3(g.randf_range(-1, 1), g.randf_range(-1, 1), g.randf_range(-1, 1)).normalized() * 1.05
			var r := Bal.FOAM_R * 0.86 if i == 0 else g.randf_range(0.6, 0.95)
			var s := SphereMesh.new()
			s.radius = r; s.height = r * 2.0; s.radial_segments = 8; s.rings = 4
			var f := s.get_faces()
			for k in range(0, f.size(), 3):
				var nn := (f[k + 2] - f[k]).cross(f[k + 1] - f[k]).normalized()
				for z in 3: st.set_normal(nn); st.add_vertex(f[k + z] + c)
		_lump = st.commit()
	var b := StaticBody3D.new()
	b.collision_layer = 0      # vedi _soft
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = Bal.FOAM_R
	cs.shape = sp
	b.add_child(cs)
	var m := ViewModel.part(b, _lump, ViewModel.mat(Color(0.95, 0.88, 0.66), 0.9, Color(0.07, 0.06, 0.035)), Vector3.ZERO)
	m.scale = Vector3.ONE * 0.15
	m.create_tween().tween_property(m, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return b

func _harden() -> void:
	for i in range(_soft.size() - 1, -1, -1):
		var b = _soft[i]
		if is_instance_valid(b) and player and player.alive and player.chest().distance_to(b.position) < Bal.FOAM_R + 1.0: continue
		if is_instance_valid(b): b.collision_layer = 4
		_soft.remove_at(i)

func _on_granted(it: String, n: int, d: float) -> void:
	if player and player.alive:
		hud.got({it: n})
		if not player.wished(it, n, d): player.add_item(it, n, d)

## Percorso della corda lasciata cadere: scivola lungo la roccia fino a fine lunghezza.
func rope_drop(pt: Dictionary) -> PackedVector3Array:
	var p: Vector3 = pt.pos + pt.n * 0.12
	var out := PackedVector3Array([p])
	var left := Bal.ROPE_LENGTH
	var vel := Vector3.DOWN
	var still := 0
	while left > 0.0 and still < 3:
		var q := p + vel * 0.5
		var s := gen.sdf(q)
		var guard := 0
		while s > -0.16 and guard < 6:
			q += gen.normal(q, 0.35) * (s + 0.2)
			s = gen.sdf(q)
			guard += 1
		var st := q - p
		if st.length() < 0.05 or st.y > -0.12:
			still += 1
		else:
			still = 0
		vel = (st.normalized() * 0.35 + Vector3.DOWN).normalized()
		left -= maxf(st.length(), 0.2)
		p = q
		out.append(p)
	return out

static func tube(p: PackedVector3Array, r: float) -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var u := PackedVector2Array(); var ix := PackedInt32Array()
	var acc := 0.0
	for i in p.size():
		var d := (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized()
		var a := d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.UP).normalized()
		var b := d.cross(a)
		if i > 0: acc += p[i].distance_to(p[i - 1])
		for j in 6:
			var o := a * cos(j * TAU / 5.0) + b * sin(j * TAU / 5.0)
			v.append(p[i] + o * r); n.append(o); u.append(Vector2(j / 5.0, acc))
			if i > 0 and j > 0:
				var k := v.size() - 1
				ix.append_array([k, k - 1, k - 7, k, k - 7, k - 6])
	var m := ArrayMesh.new()
	if ix.is_empty():
		return m
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_TEX_UV] = u; arr[Mesh.ARRAY_INDEX] = ix
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

func _ladder_basis(a: Vector3, b: Vector3) -> Basis:
	var z := (a - b).normalized()
	var x := Vector3.UP.cross(z)
	x = x.normalized() if x.length() > 0.05 else Vector3.RIGHT
	return Basis(x, z.cross(x), z)

func _ladder_node(a: Vector3, b: Vector3) -> Node3D:
	var n := StaticBody3D.new()
	n.collision_layer = 4
	n.collision_mask = 0
	var l := a.distance_to(b)
	n.transform = Transform3D(_ladder_basis(a, b), (a + b) * 0.5)
	var st := ViewModel.mat(Color(0.62, 0.36, 0.10), 0.5, Color.BLACK, 0.5)
	for s in [-0.27, 0.27]:
		ViewModel.part(n, ViewModel.box(Vector3(0.05, 0.08, l)), st, Vector3(s, 0, 0))
	for i in int(l / 0.35):
		ViewModel.part(n, ViewModel.box(Vector3(0.54, 0.035, 0.05)), st, Vector3(0, 0, -l / 2 + 0.2 + i * 0.35))
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(0.62, 0.09, l)
	cs.shape = bx
	n.add_child(cs)
	return n

## Da dove a dove andrebbe la scala con la mira attuale.
func ladder_ghost(p: Player) -> Dictionary:
	if not p.is_on_floor():
		return {"ok": false, "why": "Serve una base d'appoggio"}
	var f := Basis(Vector3.UP, p.yaw) * Vector3.FORWARD
	var a := p.global_position + Vector3.UP * 0.06
	for d: float in [0.9, 0.6, 0.3]:
		var g := p.ray(p.global_position + f * d + Vector3.UP * 0.8, p.global_position + f * d + Vector3.DOWN * 0.7)
		if not g.is_empty():
			a = g.position + Vector3.UP * 0.06
			break
	var o := p.cam.global_position
	var h := p.ray(o, o - p.cam.global_basis.z * 12.0)
	if h.is_empty():
		return {"ok": false, "why": "Troppo lontano"}
	var b: Vector3 = h.position + h.normal * 0.06
	var l := a.distance_to(b)
	if l < 1.8:
		return {"ok": false, "why": "Troppo vicino"}
	if l > Bal.LADDER_MAX:
		return {"ok": false, "a": a, "b": b, "why": "%.1f m: la scala ne copre %d" % [l, int(Bal.LADDER_MAX)]}
	var side := Vector3(a.x - b.x, 0, a.z - b.z).normalized() * signf(b.y - a.y) * 0.42
	for i in range(1, 8):
		var m := a.lerp(b, i / 9.0)
		if gen.sdf(m + Vector3.UP * 0.1) > 0.05:
			return {"ok": false, "a": a, "b": b, "why": "C'è roccia in mezzo"}
		if absf(b.y - a.y) > l * 0.6 and gen.sdf(m + side + Vector3.UP * 0.8) > -0.3:
			return {"ok": false, "a": a, "b": b, "why": "Non c'è spazio per salire"}
	return {"ok": true, "a": a, "b": b, "why": "%.1f m" % l}

## Cosa c'e' in un mucchio di rifiuti: quasi sempre materiali, di rado qualcosa di interessante.
func heap_loot(i: int) -> Dictionary:
	var g := RandomNumberGenerator.new()
	g.seed = hash([Net.seed_v, Net.level, "fruga", i])
	var out := {}
	var tot := 0.0
	for k in Bal.JUNK: tot += Bal.JUNK[k]
	for j in g.randi_range(2, 3):
		var x := g.randf() * tot
		for k in Bal.JUNK:
			x -= Bal.JUNK[k]
			if x <= 0.0:
				out[k] = out.get(k, 0) + g.randi_range(1, 2) * (Bal.WOOD if k == "wood" else 1)
				break
	if g.randf() < 0.12: out["clothes"] = 1
	if g.randf() < 0.22: out["vial"] = g.randi_range(1, 2)
	if g.randf() < 0.15: out["bowl"] = 1
	if g.randf() < Bal.RARE:
		var k: String = ["oldpack", "foamcan", "L1", "L3", "exotic", "serum", "pick", "hook", "pistol", "shells", "r_light", "r_feather"][g.randi() % 12]
		if k == "pistol": k = Bal.better(k, g.randf(), gen.level, 0.5)
		out[k] = {"exotic": 2, "shells": 8}.get(k, 1)
	return out

## Un cumulo di spazzatura scavato fino in fondo: sempre un materiale, uno solo.
func dig_loot(D: Dictionary) -> Dictionary:
	return Junk.loot(D) if D.get("loot", false) else {}

const BREAK := {"wood": "break_wood", "stone": "break_stone", "metal": "break_metal", "plastic": "break_plastic", "glass": "break_glass", "soft": "break_soft", "leaf": "break_leaf"}

## Schegge del colore dell'oggetto e il suo rumore.
func _shatter(D: Dictionary, amount: int) -> void:
	var p: Vector3 = D.pos + Vector3.UP * 0.12
	if player == null or p.distance_to(focus_pos()) > 40.0: return
	enemies._dust(p, Vector3.UP, amount, Color(D.tint.r, D.tint.g, D.tint.b))
	Sfx.at(BREAK[D.snd], p, -1.0, randf_range(0.88, 1.12))

## Cio' che esce salta fuori e vola nello zaino di chi ha colpito.
func _pop(at: Vector3, it: Dictionary) -> void:
	var j := 0
	for k in it:
		var m := ItemModel.make(k)
		var z := m.mesh.get_aabb().size
		m.scale = Vector3.ONE * clampf(0.20 / maxf(z.x, maxf(z.y, z.z)), 0.3, 1.6)
		m.position = at + Vector3.UP * 0.2
		add_child(m)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var up := at + Vector3(randf_range(-0.35, 0.35), 0.85, randf_range(-0.35, 0.35))
		var tw := m.create_tween()
		tw.tween_interval(j * 0.08)
		tw.tween_property(m, "position", up, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(m, "rotation", Vector3(3, 5, 1), 0.5)
		tw.tween_method(func(x: float):
			if player: m.position = up.lerp(player.chest() + Vector3.DOWN * 0.3, x), 0.0, 1.0, 0.24).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_callback(func():
			Sfx.play("pickup", -9.0, 1.15 + 0.12 * j)
			m.queue_free())
		j += 1

var liquids := Liquids.new()
var _drawn := {}      ## pozza -> quando ci ho attinto io
func draw_pool(i: int) -> bool:
	if not pool_ready(i): return false
	_drawn[i] = Time.get_ticks_msec()
	return true

func pool_ready(i: int) -> bool:
	return not _drawn.has(i) or Time.get_ticks_msec() - _drawn[i] > Bal.POOL_WAIT * 1000.0

func _on_cache(i: int, c: Dictionary) -> void:
	if i >= Bal.DIG:
		var D: Dictionary = world.dig(i)
		if D.is_empty(): return      # lontano: il blocco nascera' gia' senza
		world.clear_dig(i)
		if D.kind == "stone": Sfx.at("break_stone", D.pos, -12.0, 1.8)
		elif D.kind in Junk.PICK: Sfx.at("break_leaf", D.pos, -10.0, 1.3)
		else: _shatter(D, {"heap": 26, "grass": 10, "moss": 6}.get(D.kind, 16))
		if c.by == Net.me() and player and player.alive:
			var it := dig_loot(D)
			if it.is_empty() and not D.kind in ["stone", "grass", "moss"] and randf() < player.hero.v("dig_luck"): it = _bonus()
			elif Bal.VEIN_KINDS.has(D.kind) and randf() < player.hero.v("dig_luck") * 2.0: it[it.keys()[0]] += 1
			elif D.kind == "moss" and randf() < Bal.MOSS: it = {"moss": 1}
			elif D.kind in ["grass", "moss"] and randf() < Bal.FIBER: it = {"fiber": 1}
			elif not it.is_empty(): _forage(it, 1.0 if D.kind == "stone" else (5.0 if D.kind in Junk.PICK else 2.0))
			if it.is_empty(): return
			_pop(D.pos, it)
			hud.got(it)
			for k in it: player.add_item(k, it[k])
		return
	if Segreti.mine(i):
		segreti.open(i, c.by)
		return
	if i >= Bal.LIQ:
		liquids.taken(i - Bal.LIQ, c.by)
		return
	if i >= Bal.ALTAR:
		magic.open(i - Bal.ALTAR, c.by)
		return
	if i >= Bal.HEAP:
		if c.by == Net.me() and player and player.alive:
			var it := heap_loot(i - Bal.HEAP)
			_forage(it, 6.0)
			hud.got(it)
			for k in it: player.add_item(k, it[k])
		return
	_open_vis(i)
	if gen.caches[i].has("schema"): hud.say(main.learn(gen.caches[i].schema), "scroll")      # lo imparano tutti, non solo chi apre
	Sfx.at("hatch" if gen.caches[i].kind == "crate" else "rope", gen.caches[i].pos, -10.0, 1.5)
	if c.by == Net.me() and player and player.alive:
		var it: Dictionary = gen.caches[i].items.duplicate()
		for l in gen.caches[i].loot: it["L%d" % l] = it.get("L%d" % l, 0) + 1
		if gen.caches[i].kind == "corpse":
			it["clothes"] = 1
			if randf() < 0.25: it["oldpack"] = 1
			elif randf() < 0.2: it["sack"] = 1
		elif gen.caches[i].kind != "stash":
			for k in ["metal", "parts", "powder"]:
				if randf() < 0.45: it[k] = randi_range(1, 2)
		var f: Vector2 = Bal.WEAR_FIND[gen.caches[i].kind]
		if randf() < lerpf(f.x, f.y, clampf(-gen.caches[i].pos.y / gen.depth, 0.0, 1.0)):
			var from: Array = Bal.WEAR_RARE if randf() < Bal.WEAR_ACC else Bal.WEAR_COMMON
			it[from[randi() % from.size()]] = 1
		var odd: Vector2 = Bal.ODD.get(gen.caches[i].kind, Vector2.ZERO)
		if randf() < odd.x: it["odd_brew"] = 1
		if randf() < odd.y: it["odd_relic"] = 1
		_forage(it, 12.0)
		hud.got(it)
		for k in it: player.add_item(k, it[k])

## Quanto si vede al buio: razza, oggetti e pozioni.
func sight() -> void:
	if _env and player: _env.ambient_light_energy = Bal.AMBIENT * (1.0 + player.hero.v("dark"))

## Chi fruga impara, e con un po' di fortuna trova un pezzo in piu'.
func _forage(it: Dictionary, xp: float) -> void:
	player.learn("foraging", xp)
	if randf() < player.hero.v("luck"):
		var more := _bonus()
		for k in more: it[k] = it.get(k, 0) + more[k]

func _bonus() -> Dictionary:
	var k: String = Bal.JUNK.keys()[randi() % Bal.JUNK.size()]
	return {k: Bal.WOOD if k == "wood" else 1}

func _open_vis(i: int) -> void:
	var l := _cache_nodes[i].get_node_or_null("lid")      # se non e' ancora costruita ci pensa _cache_look
	if l and gen.caches[i].kind == "stash": l.hide()
	elif l:
		l.position = Vector3(0, 0.38, 0.42)
		l.rotation.x = 1.2

func _on_lit(i: int) -> void:
	var n := _braz[i]
	ViewModel.flame(n, Vector3(0, 2.4, 0), Vector2(1.3, 1.7), true)
	_omni(n, Vector3(0, 2.6, 0), Color(0.38, 0.95, 0.58), 3.2, 30.0)
	Sfx.at("splat", n.global_position, 0.0, 0.6)

func _on_state(id: int, s: Array) -> void:
	if not _avatars.has(id):
		if not Net.players.has(id) or Net.players[id].status != "cave":
			return
		var a := Avatar.new()
		add_child(a)
		a.setup(id, Net.players[id].color, Net.players[id].name, Net.players[id].body)
		a.position = s[0]
		_avatars[id] = a
	_avatars[id].apply(s)

func _on_effect(kind: String, d: Array) -> void:
	if kind.begins_with("r_"):
		magic.effect(kind, d)
		return
	match kind:
		"trap": segreti.spring(int(d[0]))
		"pry":
			var at: Vector3 = gen.vaults[int(d[0])].pos + Vector3.UP
			Sfx.at("clank", at, 2.0, randf_range(0.7, 0.9))
			if Net.is_host(): enemies.noise(at, true)
		"snd":
			if d[0] in Sfx.NAMES:
				Sfx.at(d[0], d[1], 2.0, d[2], 140.0)
		"slime":
			var m := ViewModel.part(self, SphereMesh.new(), ViewModel.mat(Color(0.1, 0.5, 0.1), 0.3, Color(0.25, 1.5, 0.70)), d[0], Vector3.ZERO, Vector3.ONE * 0.16)
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var l := _omni(self, d[0], Color(0.38, 0.95, 0.58), 1.5, 11.0)
			_balls.append({"m": m, "l": l, "v": d[1], "t": Bal.SLIME_LIFE, "stuck": false})
			_toss_seen(d[2])
			Sfx.at("throw", d[0], -4.0)
		"stone":
			var m := _pebble(self)
			m.position = d[0]
			_rocks.append({"m": m, "v": d[1], "by": d[2], "t": 6.0, "hops": 0, "k": d[3] if d.size() > 3 else 1.0})
			_toss_seen(d[2])
			Sfx.at("throw", d[0], -4.0, 1.15)
		"boom":
			var m := Node3D.new()
			m.add_child(ItemModel.make("boom"))
			add_child(m)
			m.position = d[0]
			_omni(m, Vector3.UP * 0.1, Color(1.0, 0.55, 0.25), 0.5, 4.0)      # la miccia
			_rocks.append({"m": m, "v": d[1], "by": d[2], "t": 6.0, "hops": 0, "k": 1.0, "boom": true})
			_toss_seen(d[2])
			Sfx.at("throw", d[0], -4.0, 0.95)
		"blast": _blast(d[0], int(d[1]))
		"arrow":
			var m := Node3D.new()
			ViewModel.arrow(m)
			add_child(m)
			m.position = d[0]
			_arrows.append({"m": m, "v": d[1], "by": d[2], "dmg": d[3], "g": d[4], "t": Bal.ARROW_LIFE})
			Sfx.at("throw", d[0], -6.0, 1.5 if d[4] == "bow" else 1.1, 30.0)      # si sente poco: i mostri non si voltano
			Sfx.at("snap", d[0], -14.0, 0.7 if d[4] == "bow" else 0.5, 20.0)
		"arrow_hit":
			for i in range(_arrows.size() - 1, -1, -1):
				if _arrows[i].by == d[0] and d[0] != Net.me() and _arrows[i].m.position.distance_to(d[1]) < 12.0:
					_arrows[i].m.queue_free()
					_arrows.remove_at(i)
					break
		"swing":
			Sfx.at("fendente",d[1],-6.,clampf(d[2],.80,1.09))
			enemies.ab_gesture(d)
			var arma := str(d[4]) if d.size()>4 else ""
			var tempo := float(d[5]) if d.size()>5 else 0.
			if _avatars.has(d[0]): _avatars[d[0]].swing(d[3] if d.size() > 3 else 0,arma,tempo)
			elif enemies.mates.vis.has(d[0]): enemies.mates.vis[d[0]].swing(d[3] if d.size() > 3 else 0, "machete")      # i bot hanno solo quello
			elif enemies.raiders.vis.has(d[0]): enemies.raiders.vis[d[0]].swing(d[3] if d.size()>3 else 0,arma,tempo)
		"esito_mischia":
			if d.size()!=2 or not d[1] in ["carne","roccia","vuoto","parata"]: return
			var attore: Avatar = _avatars.get(d[0],enemies.raiders.vis.get(d[0]))
			if is_instance_valid(attore): attore.esito_impatto(d[1])
		"parry":
			if d.size()>4 and _avatars.has(d[4]):
				_avatars[d[4]].flinch(-d[1],.85,d[0],true)
		"chip":
			var D: Dictionary = world.dig(d[0])
			if not D.is_empty():
				world.clear_dig(d[0], d[1])
				_shatter(D, 8)
		"foam_shot":
			var m := ViewModel.part(self, ViewModel.caps(0.12, 0.3), ViewModel.mat(Color(0.80, 0.70, 0.42), 0.9), d[0])
			var tw := m.create_tween()
			tw.tween_property(m, "position", d[1], 0.18)
			tw.tween_callback(m.queue_free)
			Sfx.at("spit", d[0], -2.0, 0.8)
		"corpse":
			var n := Node3D.new()
			n.position = d[0]
			add_child(n)
			_corpse(n, d[1], false, d[2], true, d[3])
			if d.size() > 4: get_tree().create_timer(d[4]).timeout.connect(n.queue_free)

var _rocks: Array = []      ## pietre in volo: {m, v, by, t, hops}

var _arrows: Array = []     ## frecce in volo: {m, v, by, dmg, g, t}

func _update_arrows(dt: float) -> void:
	for i in range(_arrows.size() - 1, -1, -1):
		var b: Dictionary = _arrows[i]
		b.t -= dt
		b.v.y -= float(Bal.WEAPONS[b.g].fall) * dt
		var a: Vector3 = b.m.position
		var n: Vector3 = a + b.v * dt
		var dir := (n - a).normalized()
		var len := a.distance_to(n)
		var mine: bool = b.by == Net.me()
		var t := gen.march(a, dir, len + 0.05)
		var f := {}
		if mine: f = enemies.trace(a, dir, t if t >= 0.0 else len + 0.05)
		if f.is_empty() and t < 0.0 and b.t > 0.0:
			b.m.look_at_from_position(n, n + dir, Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT)
			continue
		b.m.queue_free()
		_arrows.remove_at(i)
		if b.t <= 0.0: continue
		n = f.pos if not f.is_empty() else a + dir * maxf(t - 0.05, 0.0)
		if f.is_empty():
			Sfx.at("break_wood", n, -10.0, 1.6)
			enemies._dust(n, gen.normal(n), 4)
		if not mine: continue
		var back := Bal.ARROW_BACK.y
		var h: Hero = player.hero if player else null
		if not f.is_empty():
			var dmg: float = b.dmg * (Bal.WEAPONS[b.g].head * (1.0 + (h.v("head") if h else 0.0)) if f.head else 1.0)
			Net.send_effect("arrow_hit", [b.by, n])
			Net.send_effect("blow", [f.kind, f.id, f.pos, dir, clampf(dmg / 60.0, 0.4, 1.4)])
			Net.strike(f.kind, f.id, dmg, a)
			back = Bal.ARROW_BACK.x
			if player:
				player.hit_t = 0.18
				player.hit_head = f.head
				player.learn("fuoco", minf(dmg, 90.0) * Bal.XP_HIT)
		if randf() < back:
			Net.place("drop", {"pos": gen.drop(n - dir * 0.15, 80.0) + Vector3.UP * 0.03, "items": {"arrow": 1}, "dur": {}})
		else: Sfx.at("snap", n, -12.0, 1.7)

func _toss_seen(by: int) -> void:
	if _avatars.has(by): _avatars[by].swing(0)

## Il sasso esplosivo scoppia. Le ferite le decide chi l'ha lanciato; noi e i compagni non ne prendiamo (committente).
func _blast(at: Vector3, by: int) -> void:
	for i in range(_rocks.size() - 1, -1, -1):
		var b: Dictionary = _rocks[i]
		if b.by == by and b.has("boom") and b.m.position.distance_to(at) < 6.0:
			b.m.queue_free()
			_rocks.remove_at(i)
			break
	magic._flash(at, Color(1.0, 0.62, 0.32), 7.0)
	magic._ring(at, Color(0.90, 0.48, 0.22), Bal.BOOM_R)
	enemies._dust(at, Vector3.UP, 22)
	enemies._dust(at, Vector3.UP, 10, Color(0.95, 0.50, 0.20))
	Sfx.at("rocks", at, 2.0, 1.25, 90.0)
	Sfx.at("break_stone", at, 4.0, 0.5, 90.0)
	if player and player.alive: player.shake = maxf(player.shake, 0.6 * clampf(1.0 - player.global_position.distance_to(at) / 14.0, 0.0, 1.0))
	if Net.is_host(): enemies.noise(at, true)
	if by != Net.me() or player == null: return
	for o in magic.near(at, Bal.BOOM_R):
		if not magic._clear(at, o.pos): continue
		var k: float = lerpf(1.0, 0.33, clampf(at.distance_to(o.pos) / Bal.BOOM_R, 0.0, 1.0))
		Net.send_effect("blow", [o.kind, o.id, o.pos, (o.pos - at).normalized(), 1.0])
		Net.strike(o.kind, o.id, Bal.BOOM_DAMAGE * k * player.power("throw"), at)
		player.hit_t = 0.18
		player.hit_head = false

static func _pebble(p: Node3D) -> MeshInstance3D:
	var s := SphereMesh.new(); s.radius = 0.075; s.height = 0.12; s.radial_segments = 6; s.rings = 3
	return ViewModel.part(p, s, ViewModel.mat(Color(0.42, 0.40, 0.36), 0.95), Vector3.ZERO)

## Volano come la melma. Decide chi le ha lanciate se hanno colpito un mostro; poi restano a terra, da riprendere.
func _update_rocks(dt: float) -> void:
	for i in range(_rocks.size() - 1, -1, -1):
		var b: Dictionary = _rocks[i]
		b.t -= dt
		b.v.y -= Bal.GRAVITY * dt
		var a: Vector3 = b.m.position
		var n: Vector3 = a + b.v * dt
		var dir := (n - a).normalized()
		var end := false
		var len := a.distance_to(n) + 0.05
		var mine: bool = b.by == Net.me()
		if mine:
			var f: Dictionary = enemies.trace(a, dir, len)
			if b.has("boom"):
				var wall := gen.march(a, dir, len)
				if not f.is_empty() or wall >= 0.0 or b.t <= 0.0:
					b.m.position = f.pos if not f.is_empty() else a + dir * maxf(wall - 0.15, 0.0)
					Net.send_effect("blast", [b.m.position, Net.me()])
					return      # l'elenco e' cambiato: gli altri sassi al prossimo fotogramma
			elif not f.is_empty():
				Net.send_effect("blow", [f.kind, f.id, f.pos, dir, 0.8])
				Net.strike(f.kind, f.id, Bal.STONE_DAMAGE * float(b.k) * (1.5 if f.head else 1.0) * (player.power("throw") if player else 1.0), a)
				if player: player.hit_t = 0.18; player.hit_head = f.head
				n = f.pos
				end = true
		var t := gen.march(a, dir, len) if not end else -1.0
		if b.has("boom") and t >= 0.0:      # lanciato da altri: aspetta qui lo scoppio, che lo decide chi l'ha tirato
			b.v = Vector3.ZERO
			n = a
			b.t = minf(b.t, 1.5)
		elif t >= 0.0:
			n = a + dir * maxf(t - 0.06, 0.0)
			var nn := gen.normal(n)
			b.hops += 1
			Sfx.at("break_stone", n, -9.0 - b.hops * 4.0, 1.7)
			enemies._dust(n, nn, 4)
			if b.hops == 1 and Net.is_host(): enemies.zombies.hear(n)      # gli zombie vanno a vedere: si possono distrarre
			b.v = b.v.bounce(nn) * 0.38
			end = b.hops >= 3 or b.v.length() < 1.6
		b.m.position = n
		b.m.rotation += Vector3(9, 5, 3) * dt
		if not end and b.t > 0.0: continue
		b.m.queue_free()
		_rocks.remove_at(i)
		if mine and not b.has("boom"): Net.place("drop", {"pos": gen.drop(n + Vector3.UP * 0.1, 80.0) + Vector3.UP * 0.03, "items": {"stone": 1}, "dur": {}})

func _update_balls(dt: float) -> void:
	_update_rocks(dt)
	_update_arrows(dt)
	for i in range(_balls.size() - 1, -1, -1):
		var b: Dictionary = _balls[i]
		b.t -= dt
		if not b.stuck:
			b.v.y -= Bal.GRAVITY * dt
			var a: Vector3 = b.m.position
			var n: Vector3 = a + b.v * dt
			var t := gen.march(a, (n - a).normalized(), a.distance_to(n) + 0.05)
			if t >= 0.0:
				n = a + (n - a).normalized() * t
				var nn := gen.normal(n)
				n += nn * 0.05
				b.stuck = true
				b.m.basis = Basis(Quaternion(Vector3.UP, nn)) * Basis.from_scale(Vector3(0.55, 0.12, 0.45))
				b.l.position = n + nn * 0.5
				Sfx.at("splat", n, 0.0)
			b.m.position = n
			if not b.stuck: b.l.position = n
		b.l.light_energy = 1.5 * clampf(b.t / 12.0, 0.0, 1.0)
		if b.t <= 0.0:
			b.m.queue_free(); b.l.queue_free()
			_balls.remove_at(i)

## Quanto e' illuminato un punto (per la paura).
func light_at(p: Vector3) -> float:
	var v := 0.0
	for b in _balls:
		if b.m.position.distance_to(p) < 9.0: v = maxf(v, 0.7)
	for i in Net.lit:
		if gen.braziers[i].distance_to(p) < 24.0: v = 1.0
	for r in gen.rests:
		if r.pos.distance_to(p) < 5.0: v = 1.0
	for id in lamps:
		if lamps[id].distance_to(p) < 9.0: v = 1.0
	for b in magic.lights():
		if b.pos.distance_to(p) < Bal.ORB_R * b.k: v = 1.0
	for h in _hearths:
		if h.global_position.distance_to(p) < 11.0: v = 1.0
	for id in Net.states:
		if id != Net.me() and Net.states[id][4] and Net.states[id][0].distance_to(p) < 11.0: v = 1.0
	return v

# ---------------------------------------------------------------- mira ed uso

func find_target(o: Vector3, d: Vector3, p: Player) -> Dictionary:
	var best := {}
	var bs := 1.0
	var test := func(q: Vector3, r: float, reach: float, bias: float) -> float:
		var t := clampf((q - o).dot(d), 0.0, reach)
		var off := q.distance_to(o + d * t)
		if off > r or q.distance_to(o) > reach + r:
			return 9.0
		return off / r + t * 0.04 + bias
	for id in Net.objs:
		var ob: Dictionary = Net.objs[id]
		match ob.kind:
			"piton":
				var s: float = test.call(ob.data.pos + ob.data.n * 0.1, 0.32, 3.0, -0.35)
				if s < bs:
					var hasr := Net.rope_on(id) != 0
					var tied: bool = p.tie.get("id", 0) == (Net.rope_on(id) if hasr else id)
					var tx := ("[Z] Sgancia" if tied else "[E] Agganciati") if hasr else "[E] %s il cordino" % ("Sgancia" if tied else "Aggancia")
					if not hasr:
						tx += "    [X] Recupera"
						if p.item() == "rope" and p.count("rope") > 0: tx = "[Click] Lega la corda    " + tx
					else: tx += "    [X] Recupera la corda"
					var ql: float = ob.data.q
					bs = s; best = {"type": "piton", "id": id, "name": "Picchetto " + ("solido" if ql > 0.75 else ("discreto" if ql > 0.5 else "precario")), "text": tx, "take": true, "take_id": Net.rope_on(id) if hasr else id}
			"rope":
				if p.tie.get("id", 0) == id and not p.is_on_floor():
					continue
				var path: PackedVector3Array = rope_paths[id]
				var top := path[0].distance_to(p.chest()) < Bal.ROPE_UNTIE
				var acc := 0.0
				for i in path.size():
					if i > 0: acc += path[i].distance_to(path[i - 1])
					if absf(path[i].y - o.y) > 4.0:
						continue
					var s: float = test.call(path[i], 0.42, 3.0, 0.0)
					if s < bs:
						var on: bool = p.tie.get("id", 0) == id
						bs = s; best = {"type": "rope", "id": id, "s": acc, "name": "Corda  ·  %d m sotto di te" % int(maxf(0, Bal.ROPE_LENGTH - acc)), "text": ("[Z] Sgancia" if on else "[E] Agganciati") + ("    [X] Recupera" if top else ""), "take": top}
			"ladder":
				var a: Vector3 = ob.data.a
				var ab: Vector3 = ob.data.b - a
				for i in 9:
					var s: float = test.call(a + ab * i / 8.0, 0.6, 2.6, 0.2)
					if s < bs:
						bs = s; best = {"type": "ladder", "id": id, "name": "Scala", "text": "[E] Sali o scendi    [X] Recupera", "take": true}
			"drop":
				var s: float = test.call(ob.data.pos, 0.6, 2.8, 0.0)
				if s < bs:
					bs = s; best = {"type": "drop", "id": id, "name": "Corda caduta" if ob.data.items.has("rope") else (Bal.list(ob.data.items) if ob.data.by != 0 or ob.data.items.has("ichor") else "Zaino di un esploratore"), "text": "[E] Raccogli" + _or_grasp(p, ob)}
			"body":
				if Net.players.get(ob.data.by, {}).get("status", "") != "dead": continue
				var s: float = test.call(ob.data.pos + Vector3.UP * 0.3, 0.9, 2.8, 0.0)
				if s < bs:
					bs = s; best = {"type": "body", "id": id, "name": ob.data.name, "text": "[E] Tieni premuto per rianimare"}
			"bag":
				var s: float = test.call(ob.data.pos + Vector3.UP * 0.2, 0.7, 2.8, 0.0)
				if s < bs:
					bs = s; best = {"type": "bag", "id": id, "name": ob.data.name, "text": "[E] Mettilo in spalla" if p.bag.kind == 0 and int(ob.data.bag[0]) in range(1, Bag.MAX_PACK + 1) else "[E] Prendi in mano" + _or_grasp(p, ob)}
	var lq := liquids.aim(p, o, test, bs, best)
	bs = lq[0]
	best = lq[1]
	for i in gen.caches.size():
		if Net.opened.has(i) or absf(gen.caches[i].pos.y - o.y) > 5.0 or gen.caches[i].has("vault") and segreti.shut(gen.caches[i].vault):
			continue
		var s: float = test.call(gen.caches[i].pos + Vector3.UP * 0.3, 0.9, 2.8, 0.1)
		if s < bs:
			var co: bool = gen.caches[i].kind == "corpse"
			bs = s; best = {"type": "cache", "id": i, "name": "Resti di un esploratore" if co else "Forziere" if gen.caches[i].has("vault") else "Scorte" if gen.caches[i].kind == "stash" else ("Cassa con uno schema" if gen.caches[i].has("schema") else "Cassa"), "text": "[E] Fruga" if co else "[E] Apri"}
	var se2 := segreti.aim(o, test, bs, best)
	bs = se2[0]
	best = se2[1]
	var dig := "[Click] Colpisci" if Bal.hits(p.item()) and p.count(p.item()) > 0 else "[V] Colpisci"
	for i in gen.piles.size():
		if absf(gen.piles[i].y - o.y) > 3.0 or Net.opened.has(Bal.HEAP + i): continue
		var s: float = test.call(gen.piles[i] + Vector3.UP * 0.2, 1.1, 2.8, 0.25)
		if s < bs:
			bs = s; best = {"type": "heap", "id": i, "dig": world.pile_dig(i), "name": "Mucchio di rifiuti", "text": dig if world.pile_dig(i) else "[E] Fruga"}
	for i in gen.pools.size():
		if absf(gen.pools[i].y - o.y) > 4.0: continue
		var s: float = test.call(gen.pools[i] + Vector3.UP * 0.1, 0.9, 2.8, 0.1)
		if s < bs:
			bs = s; best = {"type": "pool", "id": i, "name": "Pozza di melma", "text": "[E] Riempi la borsa" if pool_ready(i) else "Si sta riformando"}
	for k in world.digs:
		if ((Vector3(k) + Vector3.ONE * 0.5) * CaveGen.CELL).distance_squared_to(o) > 300.0: continue
		for D in world.digs[k]:
			if D.pos.distance_squared_to(o) > 14.0 or Net.opened.has(D.id) or D.pile >= 0 and not Net.opened.has(Bal.HEAP + D.pile): continue
			var s := 9.0
			for i in range(ceili(D.pts.size() * float(D.get("gone", 0.0))), D.pts.size()):      # solo i pezzi ancora li'
				var q: Vector3 = D.pts[i]
				var t := clampf((q - o).dot(d), 0.0, 2.7)
				var off := q.distance_to(o + d * t)
				if off < D.pr and q.distance_to(o) < 2.7 + D.pr: s = minf(s, 0.4 + off / D.pr * 0.5 + t * 0.03)
			if s < bs:
				bs = s
				if D.kind == "stone": best = {"type": "stone", "id": D.id, "name": "Pietra", "text": "[E] Raccogli"}
				elif D.kind in Junk.PICK: best = {"type": "herb", "id": D.id, "name": D.name, "text": "[E] Raccogli"}
				elif Bal.VEIN_KINDS.has(D.kind): best = {"type": "vein", "id": D.id, "dig": D.id, "vein": true, "name": D.name, "text": "[Click] Scava" if p.count("pickaxe") > 0 else "Serve il piccone"}
				else: best = {"type": "dig", "id": D.id, "dig": D.id, "name": D.name, "text": dig, "mute": not D.loot}
	for i in gen.braziers.size():
		if Net.lit.has(i) or absf(gen.braziers[i].y - o.y) > 5.0:
			continue
		var s: float = test.call(gen.braziers[i] + Vector3.UP * 1.2, 0.9, 3.0, 0.1)
		if s < bs:
			bs = s; best = {"type": "brazier", "id": i, "name": "Braciere runico", "text": "[E] Versa 3 unità di melma"}
	for i in gen.altars.size():
		if Net.opened.has(Bal.ALTAR + i) or absf(gen.altars[i].y - o.y) > 5.0: continue
		var s: float = test.call(gen.altars[i] + Vector3.UP * 1.1, 1.0, 3.2, 0.1)
		if s < bs:
			bs = s; best = {"type": "altar", "id": i, "name": "Altare runico", "text": "[E] Tieni premuto: una runa e tutto il mana"}
	for i in gen.rests.size():
		var rp: Vector3 = gen.rests[i].pos
		if p.is_on_floor() and not p.sitting and absf(rp.y - p.global_position.y) < 1.6 and rp.distance_to(p.global_position) < 2.6:
			var s: float = test.call(rp + Vector3.UP * 0.3, 1.9, 3.0, 0.35)
			if s < bs:
				bs = s; best = {"type": "rest", "id": i, "name": "Bivacco" if i < gen.tops.size() else "Ristoro", "text": "[E] Siediti e cucina" if i < gen.tops.size() else "[E] Siediti e riprendi fiato"}
	for i in bottega.spots.size():
		if absf(bottega.spots[i].pos.y - o.y) > 5.0: continue
		var s: float = test.call(bottega.spots[i].pos + Vector3.UP * 1.1, 0.6, 3.4, 0.0)
		if s < bs:
			bs = s; best = {"type": "shop", "id": i, "name": "Mercante", "text": "[E] Compra e vendi"}
	for id in fires:
		if not p.is_on_floor() or p.sitting: continue
		var s: float = test.call(fires[id] + Vector3.UP * 0.3, 0.9, 2.8, 0.2)
		if s < bs:
			bs = s; best = {"type": "rest", "id": -id, "name": "Falò", "text": "[E] Siediti e cucina"}
	var contact := parley.target(o, d)
	if not contact.is_empty() and (best.is_empty() or contact.score < bs):
		return contact
	if best.is_empty() and (not p.prone or p.pitch < -0.5) and water_seen(o, d):      # strisciando nell'acqua la scritta resterebbe sempre li'
		best = {"type": "water", "id": 0, "name": "Acqua", "text": "[E] Bevi e riempi la borraccia" if p.have("flask") > 0 else "[E] Bevi dalle mani: potrebbe farti male"}
	return best

func in_passage(p: Vector3) -> bool:
	return gen.gates.any(func(G): return Passaggio.inside(G, p, -0.2))

## Chi entra nel passaggio in fondo e' pronto a scendere, chi ne esce no. Nessun tasto.
func _passage() -> void:
	if _loading or _downs.is_empty(): return
	var at := -1
	if player != null and player.alive:
		for G in gen.gates:
			if not G.up and Passaggio.inside(G, player.global_position, 0.7): at = G.n
	if at == _within: return
	_within = at
	var on := at >= 0
	if on and main.hero.exists():      # la caverna sotto si popola in base a quanto si e' cresciuti fin qui
		var k: Dictionary = Net.players[Net.me()].get("pack", {}).duplicate()
		k.lv = main.hero.total()
		Net.show_pack(k)
	if player != null and player.alive: Net.set_ready(on, maxi(at, 0))

func _on_sealed(on: bool) -> void:
	for k in _downs: _downs[k].swing(0, not on)

## Cio' che giace nel rifugio n scende col gruppo: [id -> oggetto] con le posizioni della caverna sotto. Solo host.
func carry_over(below: CaveGen, n := 0) -> Dictionary:
	var out := {}
	var A := gen.gate_of(false, n)
	var B := below.gate_of(true, n)
	if A.is_empty() or B.is_empty(): return out
	var t: Transform3D = B.xf * (A.xf as Transform3D).affine_inverse()
	for id: int in Net.objs:
		var o: Dictionary = Net.objs[id]
		if not o.kind in ["drop", "bag", "body", "lamp", "fire", "pot"] or not o.data.get("pos") is Vector3: continue
		if not Passaggio.inside(A, o.data.pos + Vector3.UP * 0.3, -0.3): continue
		var d: Dictionary = o.data.duplicate(true)
		for k: String in ["pos", "from"]:
			if d.get(k) is Vector3: d[k] = t * (d[k] as Vector3)
		if d.get("n") is Vector3: d.n = t.basis * (d.n as Vector3)
		if d.has("yaw"): d.yaw += B.yaw - A.yaw
		if d.has("t0"): d.t0 -= Net.elapsed()
		out[id] = {"kind": o.kind, "data": d}
	return out

func teleport_home() -> void:
	player.alive = false
	hud.flash = 1.0
	hud.final = "SEI TORNATO"
	hud.final_sub = "Porti in superficie tesori per %d crediti da %d m. Ti aspettano nel deposito." % [player.loot_value(), depth_now()]
	main.bank(0, depth_now())
	main.hero_back(depth_now())
	Net.leave_cave("out", player.loot_value(), depth_now())
	_spectate()

var _lost := false      ## sono morto con lo zaino in spalla

func _or_grasp(p: Player, ob: Dictionary) -> String:
	var g := p.grasp(ob)
	return "" if g.is_empty() else "      tieni [E]: %s" % g[1]

func on_death(why: String) -> void:
	var h := player.bag.held()
	if not player.bag.stow():      # cio' che impugnava gli cade accanto
		player.bag.st = player.bag.st.filter(func(s): return not is_same(s, h))
		player.toss(h.k, h.n, h.d)
	var d := depth_now()
	hud.final = "SEI MORTO"
	hud.final_sub = "%s, a %d m. %s" % [(why if why != "" else "ferite").capitalize(), d, "Se nessuno ti rianima, %s è perso per sempre." % main.hero.d.name if main.hero.exists() else "Un compagno può raggiungerti e rianimarti."]
	Sfx.play("sting", 2.0)
	# le tasche restano addosso al corpo, zaino e borsa cadono e chiunque puo' prenderli
	var pk: Bag = player.bag.split() if player.bag.is_pack() else null
	_lost = pk != null
	for b: Bag in [pk, player.sack]:
		if b and (b == pk or not b.st.is_empty()): Net.place("bag", {"pos": gen.drop(player.global_position + Vector3(0.9 if b == pk else -0.9, 0.5, 0), 120.0), "bag": b.data(), "worn": 0 if b == pk else 1, "name": ("Zaino di " if b == pk else "Borsa di ") + Net.my_name})
	player.sack = null
	Net.place("body", {"pos": gen.drop(player.global_position + Vector3.UP * 0.5, 120.0), "color": Net.my_color, "look": Net.my_body, "name": Net.my_name, "yaw": player.yaw, "from": player.global_position})
	main.bank(0, d)
	main.hero_down(d)
	Net.leave_cave("dead", 0, d)
	_spectate()

func _spectate() -> void:
	player.untie()
	_scam.global_transform = player.cam.global_transform
	player.visible = false
	player.col.disabled = true
	await get_tree().create_timer(4.5).timeout
	if is_inside_tree() and not player.alive:
		_scam.make_current()
		hud.final = ""

func _on_revived(pos: Vector3, bags: Dictionary, by: String) -> void:
	if player == null:      # il corpo e' sceso col gruppo: chi lo abitava qui non ha ancora un giocatore
		player = Player.new()
		player.game = self
		player.gen = gen
		add_child(player)
		player.global_position = pos
		player.yaw = gen.gate(true).get("yaw", 0.0)
		main.load_player(player)
		player.alive = false
		player.frozen = false
	elif player.alive: return
	player.rise(pos, bags)
	main.hero_up()
	hud.final = ""
	hud.flash = 0.5
	hud.say("%s ti ha rianimato" % by if bags.has(0) or not _lost else "%s ti ha rianimato. Lo zaino ce l'ha un altro" % by, "heart")

func depth_now() -> int:
	return int(maxf(0.0, Net.deep - focus_pos().y))

func focus_pos() -> Vector3:
	if player and player.alive:
		return player.global_position
	if spect != 0 and _avatars.has(spect):
		return _avatars[spect].position
	if player:
		return player.global_position
	return gen.start_pos

# ------------------------------------------------------------------- nube

func toxic_y() -> float:
	if Net.cloud == Bal.CLOUD_OFF: return 9999.0
	var g := Bal.grace_seconds(Net.size, Net.cloud)
	var t := (Net.elapsed() - g) / (Bal.level_seconds(Net.size, Net.cloud) - g)
	if t < 0.0:
		return gen.roof() + 26.0 - 10.0 * clampf(Net.elapsed() / g, 0, 1)
	return lerpf(gen.roof() + 16.0, -gen.depth - Bal.REFUGE_RISE - 14.0, minf(t, 1.0))

func _process(dt: float) -> void:
	var fp := focus_pos()
	world.focus = fp
	_passage()
	if _water_view != null: _water_view.tick(dt, player)
	if not _soft.is_empty(): _harden()
	for id in _avatars.keys():
		if not Net.players.has(id) or Net.players[id].status != "cave":
			_avatars[id].queue_free()
			_avatars.erase(id)
	if player == null or not player.alive:
		_spect_cam(dt)
	else:
		_send -= dt
		if _send <= 0.0 and not player.frozen:
			_send = 0.05
			Net.send_state(player.state())
	_far_t -= dt
	if _far_t <= 0.0:
		_far_t = 0.25
		_cull_far(fp)
	_update_balls(dt)
	if not _unlaid.is_empty() and Engine.get_process_frames() % 8 == 0: _lay_down()
	_update_lines()
	_update_ghost()
	var t := Time.get_ticks_msec() * 0.001
	for h in _hearths: h.light_energy = 2.3 + 0.35 * sin(t * 9.0 + h.global_position.x + sin(t * 5.0) * 2.0)
	for l in get_tree().get_nodes_in_group("glow"): l.light_energy = 1.8 + 0.25 * sin(t * 8.0 + l.global_position.x + sin(t * 5.0) * 2.0)
	for l in get_tree().get_nodes_in_group("flick"):
		l.visible = sin(t * 13.0 + l.global_position.x) + sin(t * 3.1 + l.global_position.y) > -0.7
	# nube
	var ty := toxic_y()
	var cy := get_viewport().get_camera_3d().global_position.y if get_viewport().get_camera_3d() else fp.y
	for i in _tox.size():
		_tox[i].position = Vector3(fp.x, ty + i * 2.0 + sin(t * 0.4 + i) * 0.4, fp.z)
		_tox[i].visible = absf(ty - fp.y) < 85.0
	var inside := smoothstep(-1.0, 2.5, cy - ty)
	hud.toxic = lerpf(hud.toxic, inside, 1.0 - exp(-dt * 3.0))
	_env.fog_density = lerpf(0.018, 0.22, hud.toxic)
	_env.fog_light_color = Color(0.009, 0.013, 0.014).lerp(Color(0.05, 0.14, 0.085), hud.toxic)
	Sfx.loop("fog", clampf(1.0 - absf(ty - fp.y) / 35.0, 0.0, 1.0) * 0.5 + hud.toxic * 0.3)
	if player and player.alive and not player.frozen and cy > ty + 0.5:
		player.damage(Bal.FOG_DAMAGE * (1.0 - player.hero.v("toxic")) * dt, "soffocato dalla nube")
	# ambiente sonoro
	Sfx.loop("amb_low", 0.26)
	var open := clampf(-gen.sdf(fp + Vector3.UP * 3.0) / 14.0, 0.0, 1.0)
	Sfx.loop("amb_wind", 0.045 + open * 0.26)
	_drip -= dt
	if _drip <= 0.0:
		_drip = randf_range(2.5,9.0) if gen.water_near(fp)>.32 else randf_range(9.0,28.0)
		Sfx.at("goccia", fp + Vector3(randf_range(-14, 14), 4, randf_range(-14, 14)), -9.0, randf_range(0.8, 1.2))
	# acqua: appena un sottofondo, solo da vicino, con volume e tono che vagano per non far sentire il giro
	var wt := Time.get_ticks_msec() * 0.001
	var wn := gen.water_near(fp)
	Sfx.loop("water", wn * wn * 0.09 * (0.8 + 0.2 * sin(wt * 0.37) * sin(wt * 0.113)), 1.0 + 0.05 * sin(wt * 0.071) + 0.03 * sin(wt * 0.19))
	var pl := player if player and player.alive else null
	Sfx.loop("fall_wind", clampf((pl._air_speed - 7.0) / 14.0, 0.0, 1.0) if pl and pl.mode == Player.M.WALK and not pl.is_on_floor() else 0.0)
	var friction := pl.line_sound() if pl else Vector2(0.,1.)
	Sfx.loop("slide",friction.x,friction.y)
	var effort:=clampf(1.0-pl.stamina/35.,0.,1.) if pl else 0.
	Sfx.loop("breath",effort*.43,.87+effort*.29)
	Sfx.loop("heart", clampf(maxf((pl.fear - 45.0) / 55.0, (40.0 - pl.hp) / 40.0), 0.0, 1.0) * 0.8 if pl else 0.0, 1.0 + (pl.fear * 0.004 if pl else 0.0))

func _spect_cam(dt: float) -> void:
	if spect == 0 or not _avatars.has(spect):
		spect = _avatars.keys()[0] if not _avatars.is_empty() else 0
	if spect != 0:
		var s: Array = Net.states.get(spect, [])
		if s.is_empty():
			return
		var h: Vector3 = _avatars[spect].position + Vector3.UP * 1.7
		var b := Basis.from_euler(Vector3(clampf(s[2], -0.7, 0.7) * 0.6 - 0.1, s[1], 0))
		var t := gen.march(h, b.z, 3.6)
		_scam.global_position = _scam.global_position.lerp(h + b.z * ((t - 0.4) if t > 0.0 else 3.2), 1.0 - exp(-dt * 8.0))
		_scam.basis = _scam.basis.orthonormalized().slerp(b, 1.0 - exp(-dt * 8.0))
	elif player == null:
		_scam.make_current()
		_scam.position = gen.start_pos + Vector3.UP * 3.0

## Corde in uso: tese dagli spigoli al giocatore.
var _unlaid := {}      ## roba caduta che non tocca ancora terra

## Il punto deciso dal seed e' approssimato e la roba restava sospesa: appena la roccia vicina e' solida la si appoggia, pezzo per pezzo.
func _lay_down() -> void:
	if player == null: return
	for id in _unlaid.keys():
		if not _nodes.has(id) or not Net.objs.has(id):
			_unlaid.erase(id)
			continue
		var n: Node3D = _nodes[id]
		if n.position.distance_to(focus_pos()) > 24.0: continue
		var h := player.ray(n.position + Vector3.UP * 0.4, n.position + Vector3.DOWN * 1.2)
		if h.is_empty(): continue
		_unlaid.erase(id)
		n.position = h.position
		Net.objs[id].data.pos = h.position      # si mira a dove sta davvero
		for m: Node3D in n.get_children():
			var at := n.position + n.basis * Vector3(m.position.x, 0, m.position.z)
			var f := player.ray(at + Vector3.UP * 0.35, at + Vector3.DOWN * 0.45)
			if f.is_empty() or f.normal.y < 0.6: continue
			m.position.y = f.position.y - n.position.y - 0.005
			m.basis = Basis(Quaternion(Vector3.UP, n.basis.inverse() * f.normal)) * m.basis

func _update_lines() -> void:
	var used := {}
	var seen := {}
	for id in Net.states:
		if not Net.players.has(id) or Net.players[id].status != "cave":
			continue
		var mine: bool = id == Net.me()
		var tid: int = 0
		var piv: PackedVector3Array
		var c: Vector3
		if mine:
			if player == null or player.tie.is_empty(): continue
			tid = player.tie.id; piv = player.tie.piv.duplicate(); c = player.chest() + Basis(Vector3.UP, player.yaw) * Vector3(0.30, -0.28, -0.34)
		else:
			var s: Array = Net.states[id]
			tid = s[7]; piv = s[8].duplicate()
			if not _avatars.has(id): continue
			c = _avatars[id].position + Vector3.UP * 1.05
		if tid == 0 or not Net.objs.has(tid) or piv.is_empty():
			continue
		var used_len := 0.0
		for i in range(1, piv.size()): used_len += piv[i].distance_to(piv[i - 1])
		var last := piv[piv.size() - 1].distance_to(c)
		var one := {"piv": piv, "c": c, "slack": maxf(0.0, player.tie.len - last) if mine else 0.1, "at": used_len + last}
		if Net.objs[tid].kind == "rope":
			if not used.has(tid): used[tid] = []
			used[tid].append(one)
		else: _line(id, rope_line([one]), 0.010, seen)
	# una corda e' una sola: chi ci sta sopra se la passa di mano in mano, dal piu' alto al piu' basso
	for tid in used:
		var pts := rope_line(used[tid])
		var tot := 0.0
		for i in range(1, pts.size()): tot += pts[i].distance_to(pts[i - 1])
		var c := pts[pts.size() - 1]
		var rest := maxf(0.0, Bal.ROPE_LENGTH - tot)
		var m := gen.march(c + Vector3.DOWN * 0.3, Vector3.DOWN, rest)
		var e := rest if m < 0.0 else m
		if e > 0.6:
			pts.append(c + Vector3.DOWN * e * 0.5)
			pts.append(c + Vector3.DOWN * e)
		_line(-tid, pts, 0.017, seen)
	for id in _lines:
		if not seen.has(id): _lines[id].visible = false
	for id in rope_paths:
		if _nodes.has(id): _nodes[id].visible = not used.has(id)

func _line(key: int, pts: PackedVector3Array, r: float, seen: Dictionary) -> void:
	seen[key] = true
	if not _lines.has(key):
		_lines[key] = MeshInstance3D.new()
		_lines[key].material_override = _rope_mat
		add_child(_lines[key])
	_lines[key].mesh = tube(pts, r)
	_lines[key].visible = true

## Un filo solo che passa per le mani di tutti. who: [{piv, c, slack, at}], at = metri di corda dall'ancoraggio.
static func rope_line(who: Array) -> PackedVector3Array:
	who.sort_custom(func(a, b): return a.at < b.at)
	var out := PackedVector3Array()
	var from := -1.0
	for w in who:
		var acc := 0.0
		for i in w.piv.size():
			if i > 0: acc += w.piv[i].distance_to(w.piv[i - 1])
			if acc > from: out.append(w.piv[i])      # gli spigoli sopra chi precede li ha gia' lui
		var last := out[out.size() - 1]
		var slack: float = w.slack if from < 0.0 else 0.1
		for i in range(1, 7):
			var f := i / 6.0
			out.append(last.lerp(w.c, f) + Vector3.DOWN * sin(f * PI) * minf(slack, 2.0) * 0.45)
		from = w.at
	return out

func _update_ghost() -> void:
	_ghost.visible = false
	hud.ghost_text = ""
	if player == null or not player.alive or player.item() != "ladder" or player.count("ladder") <= 0 or player.mode != Player.M.WALK:
		return
	var g := ladder_ghost(player)
	hud.ghost_text = g.why
	if g.has("a"):
		_ghost.visible = true
		var b := BoxMesh.new()
		b.size = Vector3(0.55, 0.05, g.a.distance_to(g.b))
		_ghost.mesh = b
		_ghost.global_transform = Transform3D(_ladder_basis(g.a, g.b), (g.a + g.b) * 0.5)
		_ghost_mat.albedo_color = Color(0.4, 0.9, 0.5, 0.28) if g.ok else Color(0.95, 0.15, 0.08, 0.25)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and player and player.alive and input_ok():
		player.look(e.relative)
	if e is InputEventMouseButton and e.pressed and (player == null or not player.alive) and _avatars.size() > 0:
		var k := _avatars.keys()
		spect = k[(k.find(spect) + 1) % k.size()]
