class_name Body
extends Node3D
## Corpo animato dei Reietti. Scheletro e animazioni sono di Quaternius (CC0). Guarda verso -Z.
## Le animazioni del pacchetto fanno passi, fermo, colpi e morte; parete, scala, corda, armi e
## accovacciamento sono pose calcolate qui piegando braccia e gambe verso un punto.

## I cinque Reietti, disegnati dal committente (strumenti/crea_test.py e crea_altri.py). Li usano tutti: giocatori, bot, esploratori nemici.
const NAMES := ["test", "verricello", "maschera", "funghi", "scala"]
const TITLES := ["TEST", "Verricello", "Maschera", "Funghi", "Scala"]
const MEN := [0, 1, 4]
const WOMEN := [2, 3]
const FOE := Color(0.17, 0.19, 0.13)      ## tinta degli esploratori nemici: i compagni non l'hanno mai, e scurisce tutto l'abito
const ZED := Color(0.10, 0.24, 0.15)      ## segna gli zombie: pelle verde, vedi zombie.gdshader
const STOOP := {"test": 0.85, "verricello": 0.52, "maschera": 0.62, "funghi": 0.48, "scala": 0.72}      ## schiena curva, in radianti
const BULGE := {"verricello": 0.16, "maschera": 0.04}      ## quanto sporge il petto: sposta torcia e armi
const HEIGHT := 0.96
const KIN := 8                     ## indice del corpo = Reietto + KIN * razza (Hero.RACES): in rete viaggia un numero solo

static func look_of(i: int) -> int: return clampi(i % KIN, 0, NAMES.size() - 1)
static func kin_of(i: int) -> int: return clampi(int(i / float(KIN)), 0, Hero.RACES.size() - 1)
static func fix(i: int) -> int: return look_of(maxi(i, 0)) + KIN * kin_of(maxi(i, 0))

static func pelt(kin: int, rough := 0.85) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/race.gdshader")
	var c: Color = Hero.race_at(kin).hide
	m.set_shader_parameter("hide", Vector3(c.r, c.g, c.b))
	m.set_shader_parameter("rough", rough)
	return m

var sk: Skeleton3D
var an: AnimationPlayer
var head := Vector3.ZERO           ## testa e petto nello spazio del corpo, aggiornati da pose()
var chest := Vector3.ZERO
var head_rot := Basis()
var size := 1.0
var _b := {}
var _to := Transform3D()           ## da questo nodo allo scheletro
var _len := {}                     ## lunghezze di ossa: braccio, avambraccio, coscia, stinco
var _foot := {}                    ## dalla caviglia all'osso del piede
var _w := {}                       ## peso della posa calcolata, per arto
var _lamps := []                   ## [mesh, superficie, materiale da spenta]
var _goal := {}                    ## bersaglio attuale, per arto
var _prop: Node3D
var _prop_kind := ""
var breathe := false               ## fermo e vivo da solo, senza chi lo comanda (menu)
var _ph := 0.0
var stoop := 0.0
var bulge := 0.0
var cane := false                  ## si appoggia al bastone
var _step := 0.0
var _tool: Node3D                  ## attrezzo in mano: sparisce quando le mani servono
var _crouch := 0.0
var _hit := 0.0
var _now := ""
var swing := -1.0                  ## secondi dall'inizio del fendente, -1 = fermo
var cut := 0                       ## quale: da destra, di rovescio, dall'alto
## Come ViewModel.CUTS ma visto da fuori: mano rispetto al petto, giro, alzo, rollio, polso, e quanto gira il busto.
const CUTS := [
	[[0.10, Vector3(0.44, 0.34, 0.02), -0.9, 0.5, -0.9, -0.3, -0.55], [0.16, Vector3(0.12, 0.10, -0.56), 0.1, 0.0, -1.3, 0.8, 0.1], [0.24, Vector3(-0.36, -0.18, -0.34), 1.1, -0.2, -1.5, 1.2, 0.65], [0.32, Vector3(-0.38, -0.24, -0.28), 1.2, -0.2, -1.5, 1.3, 0.7]],
	[[0.10, Vector3(-0.32, 0.26, -0.26), 1.2, 0.4, 0.9, -0.2, 0.65], [0.16, Vector3(0.08, 0.08, -0.56), 0.2, 0.0, 1.3, 0.8, 0.1], [0.24, Vector3(0.52, -0.10, -0.24), -0.9, -0.2, 1.5, 1.2, -0.5], [0.32, Vector3(0.54, -0.16, -0.18), -1.0, -0.2, 1.5, 1.3, -0.55]],
	[[0.10, Vector3(0.22, 0.58, -0.06), 0.0, 0.7, -0.1, -0.7, -0.25], [0.16, Vector3(0.10, 0.16, -0.58), 0.1, 0.0, 0.0, 0.7, 0.1], [0.24, Vector3(-0.02, -0.30, -0.42), 0.2, -0.4, 0.0, 1.0, 0.3], [0.32, Vector3(-0.04, -0.36, -0.36), 0.2, -0.4, 0.0, 1.1, 0.3]],
]
## La posa del fendente, da miscelare con quella a riposo: [mano, giro, alzo, rollio, polso, busto, peso].
func _cut_at(t: float) -> Array:
	var K: Array = CUTS[cut]
	var a: Array = K[0]
	var b: Array = K[0]
	var k := 0.0
	for i in 3:
		if t > K[i][0]: a = K[i]; b = K[i + 1]; k = clampf((t - a[0]) / (b[0] - a[0]), 0.0, 1.0)
	var o := []
	for i in range(1, 7): o.append(lerp(a[i], b[i], k))
	o.append(smoothstep(0.0, K[0][0], t) * (1.0 - smoothstep(K[3][0], ViewModel.CUT_END, t)))
	return o
var guard := 0                     ## 1 scudo alzato, 2 arma di traverso, 3 scudo al fianco
var lunge := 0.0                   ## zombie: braccia da tese (0) ad alzate (1), pronte a calare
static var _scenes := {}
static var _cloth: StandardMaterial3D
static var _glow: StandardMaterial3D
static var _vial: StandardMaterial3D

static func make(i: int, color: Color) -> Body:
	var n := Body.new()
	n._build(NAMES[look_of(i)], color, kin_of(i))
	return n

func _build(which: String, color: Color, kin := 0) -> void:
	if not _scenes.has(which): _scenes[which] = load("res://assets/corpi/%s.glb" % which)
	if _cloth == null:
		_cloth = StandardMaterial3D.new()
		_cloth.vertex_color_use_as_albedo = true
		_cloth.roughness = 0.85
		_glow = _cloth.duplicate()
		_glow.emission_enabled = true
		_glow.emission = Color(1.0, 0.6, 0.2)
		_glow.emission_energy_multiplier = 2.5
		_vial = _cloth.duplicate()
		_vial.roughness = 0.15
		_vial.emission_enabled = true
		_vial.emission = Color(0.14, 0.52, 0.27)
		_vial.emission_energy_multiplier = 0.12
	var root: Node3D = _scenes[which].instantiate()
	root.rotation.y = PI
	size = Hero.race_at(kin).size
	root.scale = Vector3.ONE * HEIGHT * size
	add_child(root)
	an = root.find_children("*", "AnimationPlayer", true, false)[0]
	sk = root.find_children("*", "Skeleton3D", true, false)[0]
	an.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for a in an.get_animation_list():
		if not a in ["Death", "HitRecieve"]: an.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	var tint: StandardMaterial3D = _cloth.duplicate()
	tint.albedo_color = color
	var base := _cloth
	bulge = BULGE.get(which, 0.0)
	cane = which == "scala"
	if STOOP.has(which):      # bagnato e curvo, come nel disegno
		stoop = STOOP[which]
		base = _cloth.duplicate()
		base.roughness = 0.48
		tint.roughness = 0.6
	if color.is_equal_approx(FOE):
		if base == _cloth: base = _cloth.duplicate()
		base.albedo_color = Color(0.40, 0.47, 0.36)
	var rot: ShaderMaterial = null
	if color.is_equal_approx(ZED):
		rot = ShaderMaterial.new()
		rot.shader = load("res://shaders/zombie.gdshader")
		stoop = maxf(stoop, 0.35)
	var skin: Material = pelt(kin, base.roughness) if kin > 0 else base
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if m.name == "Attrezzo": _tool = m
		for i in m.mesh.get_surface_count():
			var mt := m.mesh.surface_get_material(i)
			if mt and mt.resource_name == "Luce": _lamps.append([m, i, base])
			if rot: m.set_surface_override_material(i, rot)
			else: m.set_surface_override_material(i, {"Tinta": tint, "Luce": _glow, "Fiala": _vial}.get(mt.resource_name if mt else "", skin))
	var x := sk.transform
	var p := sk.get_parent()
	while p != self:
		x = (p as Node3D).transform * x
		p = p.get_parent()
	_to = x.affine_inverse()
	for i in sk.get_bone_count(): _b[sk.get_bone_name(i).replace(".", "_")] = i
	an.play("Idle")
	an.advance(0.0)
	for s: String in ["_L", "_R"]:
		_len["a" + s] = [_at("UpperArm" + s).distance_to(_at("LowerArm" + s)), _at("LowerArm" + s).distance_to(_at("Wrist" + s))]
		var shin := sk.get_bone_global_pose(_b["LowerLeg" + s])
		var foot := _at("Foot" + s)
		var l := (foot - shin.origin).dot(shin.basis.y.normalized())
		_len["l" + s] = [_at("UpperLeg" + s).distance_to(shin.origin), l]
		_foot[s] = foot - (shin.origin + shin.basis.y.normalized() * l)
	_read()
	if kin > 0: _features(kin)

## Un pezzo che segue un osso; g e' dove sta adesso, nello spazio del corpo.
func _on(bone: String, g: Transform3D) -> Node3D:
	var a := BoneAttachment3D.new()
	sk.add_child(a)
	a.bone_idx = _b[bone]
	var n := Node3D.new()
	n.transform = sk.get_bone_global_pose(_b[bone]).affine_inverse() * (_to * g)
	a.add_child(n)
	return n

## Cio' che distingue le razze: orecchie e naso, zanne, muso e artigli.
func _features(kin: int) -> void:
	var c: Color = Hero.race_at(kin).hide
	var skin := ViewModel.mat(c * 0.42, 0.85)
	var dark := ViewModel.mat(c * 0.26, 0.85)
	var bone := ViewModel.mat(Color(0.56, 0.49, 0.36), 0.7)
	var h := _on("Head", Transform3D(Basis.from_scale(Vector3.ONE * size), head))
	match Hero.RACES.keys()[kin]:
		"goblino":
			for s: float in [-1.0, 1.0]:
				_spike(h, Vector3(s * 0.08, 0.10, 0.0), Vector3(s * 0.30, 0.19, 0.07), 0.042, skin, 0.45)
				_spike(h, Vector3(s * 0.10, 0.10, -0.012), Vector3(s * 0.24, 0.165, 0.035), 0.024, dark, 0.45)
			_spike(h, Vector3(0, 0.085, -0.12), Vector3(0, 0.035, -0.25), 0.030, skin)
		"troll":
			for s: float in [-1.0, 1.0]:
				_spike(h, Vector3(s * 0.045, 0.0, -0.13), Vector3(s * 0.062, 0.085, -0.185), 0.016, bone)
				_spike(h, Vector3(s * 0.07, 0.17, -0.06), Vector3(s * 0.12, 0.25, -0.05), 0.026, bone)
			ViewModel.part(h, ViewModel.box(Vector3(0.15, 0.06, 0.09)), skin, Vector3(0, -0.015, -0.11), Vector3(0.2, 0, 0))
			ViewModel.part(h, ViewModel.box(Vector3(0.17, 0.035, 0.05)), dark, Vector3(0, 0.135, -0.13), Vector3(0.25, 0, 0))
		"talpa":
			_spike(h, Vector3(0, 0.06, -0.09), Vector3(0, 0.045, -0.29), 0.062, skin)
			var tip := SphereMesh.new(); tip.radius = 0.020; tip.height = 0.036; tip.radial_segments = 6; tip.rings = 3
			ViewModel.part(h, tip, ViewModel.mat(Color(0.52, 0.22, 0.20), 0.5), Vector3(0, 0.046, -0.275))
			for s: float in [-1.0, 1.0]:
				for i in 2: _spike(h, Vector3(s * 0.025, 0.045, -0.22), Vector3(s * 0.11, 0.055 - i * 0.035, -0.20), 0.003, bone)
			var inv := _to.affine_inverse()
			for s: String in ["_L", "_R"]:
				var w := inv * _at("Wrist" + s)
				var out := (w - inv * _at("LowerArm" + s)).normalized()
				var side := out.cross(Vector3.RIGHT).normalized()
				var n := _on("Wrist" + s, Transform3D(Basis(), w))
				for i in 4: _spike(n, out * 0.09 + side * (i - 1.5) * 0.022, out * 0.20 + side * (i - 1.5) * 0.034, 0.011, bone)

static func _spike(p: Node3D, a: Vector3, b: Vector3, r: float, m: Material, flat := 1.0) -> void:
	var mesh := ViewModel.cyl(0.001, r, a.distance_to(b))
	mesh.radial_segments = 5
	var i := ViewModel.part(p, mesh, m, (a + b) * 0.5)
	i.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized())) * Basis.from_scale(Vector3(1, 1, flat))

func _at(n: String) -> Vector3:
	return sk.get_bone_global_pose(_b[n]).origin

## Polso, nello spazio del corpo.
func palm(s: String) -> Vector3:
	return _to.affine_inverse() * _at("Wrist" + s)

func _read() -> void:
	var inv := _to.affine_inverse()
	head = inv * _at("Head")
	chest = inv * _at("Chest")

## Gira un osso (e cio' che ne dipende) senza torcerlo piu' del necessario.
func _turn(bone: int, q: Quaternion) -> void:
	var g := (q * sk.get_bone_global_pose(bone).basis.get_rotation_quaternion())
	var pr := sk.get_bone_parent(bone)
	var pq := sk.get_bone_global_pose(pr).basis.get_rotation_quaternion() if pr >= 0 else Quaternion.IDENTITY
	sk.set_bone_pose_rotation(bone, (pq.inverse() * g).normalized())

func _aim(bone: int, dir: Vector3) -> void:
	var y := sk.get_bone_global_pose(bone).basis.y.normalized()
	if y.dot(dir) > -0.999: _turn(bone, Quaternion(y, dir))

## Piega un arto finche' la punta arriva al bersaglio. Tutto nello spazio dello scheletro.
func _limb(up: String, lo: String, l: Array, target: Vector3, pole: Vector3) -> Vector3:
	var a := _at(up)
	var d := target - a
	var r := clampf(d.length(), absf(l[0] - l[1]) + 0.02, (l[0] + l[1]) * 0.995)
	var dir := d.normalized()
	var side := (pole - dir * pole.dot(dir)).normalized()
	var c := clampf((l[0] * l[0] + r * r - l[1] * l[1]) / (2.0 * l[0] * r), -1.0, 1.0)
	var knee := a + (dir * c + side * sqrt(1.0 - c * c)) * float(l[0])
	_aim(_b[up], (knee - a).normalized())
	var end := a + dir * r
	_aim(_b[lo], (end - _at(lo)).normalized())
	return end

## k: "a_L", "a_R", "l_L", "l_R". want e' nello spazio del corpo; Vector3.INF lascia fare all'animazione.
func _reach(k: String, want: Vector3, pole: Vector3, dt: float, lift := 0.0) -> void:
	var s := k.substr(1)
	var arm := k[0] == "a"
	var on := want != Vector3.INF
	var w: float = move_toward(_w.get(k, 0.0), 1.0 if on else 0.0, dt * 6.0)
	_w[k] = w
	if on: _goal[k] = want if not _goal.has(k) or w < 0.02 else (_goal[k] as Vector3).lerp(want, 1.0 - exp(-dt * 18.0))
	if w <= 0.0 and lift <= 0.001: return
	var free: Vector3 = _at("Wrist" + s) if arm else _at("Foot" + s) - _foot[s]
	var to: Vector3 = free.lerp(_to * (_goal[k] as Vector3), smoothstep(0.0, 1.0, w)) if w > 0.0 else free
	var pl := (_to.basis * pole).normalized()
	if arm: _limb("UpperArm" + s, "LowerArm" + s, _len[k], to, pl)
	else:
		var end := _limb("UpperLeg" + s, "LowerLeg" + s, _len[k], to, pl)
		var f: int = _b["Foot" + s]
		var g := sk.get_bone_global_pose(f)
		g.origin = end + _foot[s]
		sk.set_bone_global_pose(f, g)

func _process(dt: float) -> void:
	if not breathe: return
	var g := pose(dt, "walk", Vector3.ZERO, false, -0.22 if _prop else 0.0, 0.0, _prop_kind)
	if _prop: _prop.transform = g

## Anteprima del menu: vivo da solo, con in mano il suo attrezzo o, se non ne ha, un'arma.
func preview(gun: String) -> void:
	breathe = true
	if _tool: return
	_prop_kind = gun
	_prop = Node3D.new()
	ViewModel.build_gun(_prop, gun)
	add_child(_prop)

## Lampada sull'elmetto (solo TEST): segue la torcia.
func lamp(on: bool) -> void:
	for l in _lamps: (l[0] as MeshInstance3D).set_surface_override_material(l[1], _glow if on else l[2])

func hurt() -> void:
	_hit = 0.45

## mode: "walk", "climb", "hang", "down". vel: velocita' vista dal corpo (-Z avanti). gun: "", "pistol", "shotgun".
## Restituisce dove sta l'impugnatura dell'arma, nello spazio del corpo.
func pose(dt: float, mode: String, vel: Vector3, crouch: bool, pitch: float, yaw: float, gun: String) -> Transform3D:
	var sp := Vector2(vel.x, vel.z).length()
	var want := "Idle_Gun" if not gun in ["", "zed"] or mode == "hang" else "Idle"
	var rate := 1.0
	_hit -= dt
	if mode == "walk" and _hit > 0.15: want = "HitRecieve"      # il colpo ferma anche chi corre
	elif mode == "walk" and sp > 0.35:
		# avanti piano al passo, per il resto corsa nella direzione giusta
		if absf(vel.x) > absf(vel.z) * 1.2: want = "Run_Right" if vel.x > 0.0 else "Run_Left"
		elif vel.z > 0.0: want = "Run_Back"
		else: want = "Walk" if sp < 2.4 else "Run"
		rate = clampf(sp / (1.5 if want == "Walk" else 4.6), 0.45, 1.6)
	elif _hit > 0.0: want = "HitRecieve"
	if mode == "down": want = "Death"
	if want != _now:
		_now = want
		an.play(want, 0.18)
	an.speed_scale = rate
	sk.reset_bone_poses()      # le ossa senza traccia nell'animazione accumulerebbero le nostre rotazioni
	an.advance(dt)
	if mode == "down":      # a terra: comanda solo l'animazione
		if _tool: _tool.visible = false
		_read()
		return Transform3D()
	_crouch = move_toward(_crouch, 1.0 if crouch and mode == "walk" else 0.0, dt * 5.0)
	var c := smoothstep(0.0, 1.0, _crouch)
	var side := _to.basis * Vector3.RIGHT
	var bent := stoop * (1.0 if mode == "walk" else 0.35) * (1.0 - 0.6 * c)      # in parete e in corda si raddrizza
	var lean := bent + 0.55 * c
	var low := maxf(c, 0.10 if stoop > 0.0 and mode == "walk" else 0.0)
	if _tool: _tool.visible = gun == "" and mode == "walk"
	if low > 0.0:
		# le gambe si ripiegano perche' i piedi restano dove li mette l'animazione
		var g := sk.get_bone_global_pose(_b["Body"])
		g.origin += _to.basis * Vector3(0, -0.46 * low, 0.10 * low)
		sk.set_bone_global_pose(_b["Body"], g)
	if lean > 0.0:
		_turn(_b["Abdomen"], Quaternion(side.normalized(), -lean * 0.6))
		_turn(_b["Torso"], Quaternion(side.normalized(), -lean * 0.4))
		# le braccia pendono comunque dritte
		for s: String in ["_L", "_R"]: _turn(_b["UpperArm" + s], Quaternion(side.normalized(), bent))
	var C: Array = _cut_at(swing) if swing >= 0.0 and gun == "machete" else []
	if not C.is_empty():      # il busto carica e accompagna
		var up := (_to.basis * Vector3.UP).normalized()
		_turn(_b["Abdomen"], Quaternion(up, C[5] * C[6] * 0.5))
		_turn(_b["Torso"], Quaternion(up, C[5] * C[6] * 0.5))
	_read()
	var L := Vector3(0, sin(pitch), -cos(pitch))
	var grip := Transform3D(Basis(Vector3.RIGHT, pitch), chest + L * (0.44 + bulge * 0.3) + Vector3(0.03, 0.10, 0))
	if gun == "machete": grip.origin += Vector3(0.12, -0.06, 0.04)      # a una mano, dal lato destro
	if not C.is_empty():
		var tb := Basis(Vector3.RIGHT, pitch) * Basis(Vector3.UP, C[1]) * Basis(Vector3.RIGHT, C[2]) * Basis(Vector3.BACK, C[3]) * Basis(Vector3.RIGHT, -C[4])
		grip = Transform3D(Basis(grip.basis.get_rotation_quaternion().slerp(tb.get_rotation_quaternion(), C[6])), grip.origin.lerp(chest + Basis(Vector3.RIGHT, pitch) * (C[0] as Vector3), C[6]))
	var t := {"a_L": Vector3.INF, "a_R": Vector3.INF, "l_L": Vector3.INF, "l_R": Vector3.INF}
	match mode:
		"climb":
			_ph += sp * dt * 4.0
			var sw := sin(_ph)
			# mano sinistra e piede destro insieme, poi gli altri due
			t["a_L"] = Vector3(-0.25, 1.66 + sw * 0.24, -0.40)
			t["a_R"] = Vector3(0.25, 1.66 - sw * 0.24, -0.40)
			t["l_L"] = Vector3(-0.19, 0.30 - sw * 0.19, -0.26)
			t["l_R"] = Vector3(0.19, 0.30 + sw * 0.19, -0.26)
		"hang":
			var o := sin(Time.get_ticks_msec() * 0.0012 + float(get_instance_id() % 7)) * 0.05
			t["a_L"] = Vector3(-0.03, 1.90, -0.27)
			t["a_R"] = Vector3(0.03, 1.72, -0.27)
			t["l_L"] = Vector3(-0.09, 0.22 + o, -0.24)
			t["l_R"] = Vector3(0.09, 0.12 - o, -0.14)
	if gun == "zed" and _hit > 0.1: pass      # colpito: le braccia gli cadono
	elif gun == "zed":
		# braccia tese in avanti che cercano la preda; prima del colpo si alzano, poi calano
		var o := sin(Time.get_ticks_msec() * 0.004 + float(get_instance_id() % 13)) * 0.05
		var up := lunge * 0.42
		t["a_L"] = chest + Vector3(-0.17, 0.10 + o + up, -0.52 + up * 0.5)
		t["a_R"] = chest + Vector3(0.17, 0.13 - o + up, -0.55 + up * 0.5)
	elif gun != "":
		if gun == "shotgun": grip.origin = chest + L * (0.26 + bulge * 0.6) + Vector3(0.13 + bulge * 0.4, 0.05, 0)
		t["a_R"] = grip.origin - L * 0.07 + Vector3(0.0, -0.02, 0)
		if gun == "shotgun": t["a_L"] = grip.origin + L * 0.30 + Vector3(-0.02, -0.02, 0)
		elif gun == "machete":      # la sinistra sta in guardia
			if mode == "walk": t["a_L"] = chest + Vector3(-0.24, -0.10, -0.30)
		elif mode == "walk": t["a_L"] = grip.origin - L * 0.06 + Vector3(-0.04, -0.04, 0)
	if guard > 0 and mode == "walk":
		if guard == 1: t["a_L"] = chest + Vector3(-0.08, 0.02, -0.42 - bulge)
		elif guard == 3 and gun != "shotgun": t["a_L"] = chest + Vector3(-0.32, -0.26, -0.20)
		elif guard == 2 and gun == "machete" and C.is_empty():
			grip = Transform3D(Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, 1.15), chest + Vector3(0.20, 0.10, -0.42 - bulge))
			t["a_R"] = grip.origin
	if cane and gun == "" and mode == "walk":
		# il bastone si alza, va avanti e si ripianta a ogni passo
		_step += sp * dt * 3.2
		var on := clampf(sp / 1.2, 0.0, 1.0)
		var o := Vector3(0, maxf(0.0, sin(_step)) * 0.09, -cos(_step) * 0.13) * on
		_tool.position = _to.basis * o
		t["a_R"] = Vector3(0.288, 1.0, -0.345) * size + o
	_reach("a_L", t["a_L"], Vector3(-1, -0.9, 0.25), dt)
	_reach("a_R", t["a_R"], Vector3(1, -0.9, 0.25), dt)
	_reach("l_L", t["l_L"], Vector3(-0.35, 0.1, -1), dt, low)
	_reach("l_R", t["l_R"], Vector3(0.35, 0.1, -1), dt, low)
	head_rot = Basis(Vector3.UP, clampf(yaw, -1.3, 1.3)) * Basis(Vector3.RIGHT, clampf(pitch, -0.9, 0.9) * 0.75)
	var r := _to.basis.orthonormalized()
	_turn(_b["Head"], (r * head_rot * r.inverse()).get_rotation_quaternion() * Quaternion(side.normalized(), lean * 0.9))
	return grip

## A terra, senza piu' animazioni: per i cadaveri. Il bacino sta sull'origine. live: si vede cadere.
func fall(live := false) -> void:
	if not is_node_ready():      # fuori dalla scena l'animazione non muove le ossa: resterebbe in piedi
		ready.connect(fall.bind(live), CONNECT_ONE_SHOT)
		return
	an.play("Death")
	if _tool: _tool.visible = false
	var root: Node3D = get_child(0)
	var base := root.position
	var left := an.get_animation("Death").length - 0.01
	var on := true
	while on:
		var dt := left
		if live:
			await get_tree().process_frame
			if not is_inside_tree(): return
			dt = minf(get_process_delta_time(), left)
		an.advance(dt)
		left -= dt
		on = left > 0.0001
		var h := _to.affine_inverse() * _at("Hips")
		root.position = base - Vector3(h.x, 0, h.z)
	an.stop(true)
