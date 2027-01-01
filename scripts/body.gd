class_name Body
extends Node3D
## Corpo animato. Scheletro e animazioni sono di Quaternius (CC0). Guarda verso -Z.
## Le animazioni del pacchetto fanno passi, fermo, colpi e morte; parete, scala, corda, armi e
## accovacciamento sono pose calcolate qui piegando braccia e gambe verso un punto.

## I quattro popoli del disegno del committente (strumenti/crea_corpi.py), nell'ordine di Hero.RACES: l'indice del corpo e' la razza.
## Li usano tutti: giocatori, bot, esploratori nemici e zombie.
const NAMES := ["umano", "goblin", "troll", "talpa"]
const FOE := Color(0.17, 0.19, 0.13)      ## tinta degli esploratori nemici: i compagni non l'hanno mai, e scurisce tutto l'abito
const ZED := Color(0.10, 0.24, 0.15)      ## segna gli zombie: gli stessi corpi, scuri e verdognoli (zombie.gdshader)
const STOOP := [0.04, 0.10, 0.08, 0.04]      ## schiena curva, in radianti
const BULGE := [0.0, 0.0, 0.05, 0.13]        ## quanto sporge il petto: sposta torcia e armi
const HEIGHT := 0.96

static func fix(i: int) -> int: return clampi(i, 0, NAMES.size() - 1)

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
var both := false                  ## la sinistra aiuta la destra sul manico: ascia e maglio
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
const ZedReaction=preload("res://scripts/zed_reaction.gd")
var reaction:ZedReaction
const Gesto = preload("res://scripts/impatto/gesto.gd")
const Contraccolpo = preload("res://scripts/impatto/contraccolpo.gd")
var gesto := Gesto.new()
var trauma := Contraccolpo.new()
var impatto_attivo := true
var _moto := Vector3.ZERO
var _inclina := Vector3.ZERO
var _presa_rapida := false
var lunge := 0.0                   ## zombie: braccia da tese (0) ad alzate (1), pronte a calare
static var _scenes := {}
static var _cloth: StandardMaterial3D
static var _glow: StandardMaterial3D
static var _vial: StandardMaterial3D

var _occhi := Transform3D.IDENTITY
var _distanza := .031
var _talpa := false

## Posizione nel GLB a riposo, trasformata con la stessa matrice che anima il viso.
func eye_pose() -> Transform3D:
	return _to.affine_inverse() * sk.get_bone_global_pose(_b["Head"]) * _occhi

func make_eyes(holder: Node3D) -> void:
	var em := StandardMaterial3D.new()
	em.albedo_color = Color(.22, .025, .014)
	em.emission_enabled = true
	em.emission = Color(1., .20, .09)
	em.emission_energy_multiplier = 2.2
	var sp := SphereMesh.new()
	sp.radius = .0155      # al buio sono l'unico avviso: piu' piccoli non si notano
	sp.height = .021 if _talpa else .026
	sp.radial_segments = 16
	sp.rings = 8
	for sx: float in [-1.0, 1.0]:
		var eye := ViewModel.part(holder, sp, em, Vector3(_distanza * sx, 0., 0.))
		eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.transform = eye_pose()

static func make(i: int, color: Color, variant := "") -> Body:
	var n := Body.new()
	n._build(fix(i), color, variant)
	return n

func _build(kin: int, color: Color, variant := "") -> void:
	var which: String = NAMES[kin]
	if color.is_equal_approx(ZED):
		which = variant if variant in ["guardiano", "colosso"] else "z_" + which
	if not _scenes.has(which):      # senza i corpi nuovi si torna a quelli di prima
		var path := "res://assets/mozo/%s.glb" % which
		_scenes[which] = load(path if ResourceLoader.exists(path) else "res://assets/corpi/%s.glb" % NAMES[kin])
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
		# lenti dell'orco: nessuna luce propria, al buio sembravano occhi accesi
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
	var infected := color.is_equal_approx(ZED)
	var tint := Patina.garment(color,infected,kin,true)
	var base := Patina.garment(Color(0.40,0.47,0.36) if color.is_equal_approx(FOE) else Color.WHITE,infected,kin,false)
	base.set_shader_parameter("furry", kin == 3)
	bulge = BULGE[kin] * size
	stoop = STOOP[kin]
	cane = false
	if infected: stoop = minf(stoop + .08, .18)
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		m.mesh=Patina.bind_pose(m.mesh)
		if m.name == "Attrezzo": _tool = m
		for i in m.mesh.get_surface_count():
			var mt := m.mesh.surface_get_material(i)
			if not infected and mt and mt.resource_name == "Luce": _lamps.append([m, i, base])
			if infected: m.set_surface_override_material(i,base)
			else: m.set_surface_override_material(i, {"Tinta": tint, "Luce": _glow, "Fiala": _vial}.get(mt.resource_name if mt else "", base))
	var x := sk.transform
	var p := sk.get_parent()
	while p != self:
		x = (p as Node3D).transform * x
		p = p.get_parent()
	_to = x.affine_inverse()
	for i in sk.get_bone_count(): _b[sk.get_bone_name(i).replace(".", "_")] = i
	if infected:
		_distanza = .035 if kin == 2 or which == "colosso" else .031
		_talpa = kin == 3
		# La posa iniziale del GLB può essere diversa dalla posa usata per lo skinning.
		var bind := sk.get_bone_global_rest(_b["Head"]).affine_inverse()
		for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			if mesh.skin == null: continue
			for j in mesh.skin.get_bind_count():
				if mesh.skin.get_bind_name(j) == &"Head" or mesh.skin.get_bind_bone(j) == int(_b["Head"]):
					bind = mesh.skin.get_bind_pose(j)
					break
		_occhi = bind * Transform3D(Basis.IDENTITY, Vector3(0., 1.70, .151))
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
	if on: _goal[k] = want if not _goal.has(k) or w < 0.02 or (arm and _presa_rapida) else (_goal[k] as Vector3).lerp(want, 1.0 - exp(-dt * 18.0))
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

## Lampada sull'elmetto (o sulla cintura): segue la torcia.
func lamp(on: bool) -> void:
	for l in _lamps: (l[0] as MeshInstance3D).set_surface_override_material(l[1], _glow if on else l[2])

func hurt() -> void:
	_hit = 0.45

## mode: "walk", "climb", "hang", "down". vel: velocita' vista dal corpo (-Z avanti). gun: "", "pistol", "shotgun", "bow", "spear", "machete".
## Restituisce dove sta l'impugnatura dell'arma, nello spazio del corpo.
func pose(dt: float, mode: String, vel: Vector3, crouch: bool, pitch: float, yaw: float, gun: String) -> Transform3D:
	var libero := impatto_attivo and mode=="walk"
	if not libero:
		if trauma.attivo: trauma.azzera()
		if gesto.attivo: swing=-1.
		gesto.attivo=false
		_inclina=Vector3.ZERO
		_moto=Vector3.ZERO
	trauma.avanza(dt)
	gesto.campiona(swing)
	_presa_rapida=gesto.attivo
	# Il torace segue i cambi di direzione e la frenata senza toccare la capsula.
	if libero:
		var dv := (vel-_moto).limit_length(4.)
		_moto=_moto.lerp(vel,1.-exp(-dt*7.))
		var assetto := Vector3(.018*clampf(vel.z,-6.,6.)+.041*dv.z,-.017*dv.x,-.052*dv.x-.016*clampf(vel.x,-5.,5.))
		_inclina=_inclina.lerp(assetto,1.-exp(-dt*13.))
	var sp := Vector2(vel.x, vel.z).length()
	var want := "Idle_Gun" if not gun in ["", "zed"] or mode == "hang" else "Idle"
	var rate := 1.0
	_hit -= dt
	if reaction==null and not trauma.attivo and mode == "walk" and _hit > 0.15: want = "HitRecieve"
	elif mode == "walk" and sp > 0.35:
		# avanti piano al passo, per il resto corsa nella direzione giusta
		if absf(vel.x) > absf(vel.z) * 1.2: want = "Run_Right" if vel.x > 0.0 else "Run_Left"
		elif vel.z > 0.0: want = "Run_Back"
		else: want = "Walk" if sp < 2.4 else "Run"
		rate = clampf(sp / (1.5 if want == "Walk" else 4.6), 0.45, 1.6)
	elif reaction==null and not trauma.attivo and _hit > 0.0: want = "HitRecieve"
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
	var responding:=false
	if reaction!=null:
		reaction.advance(dt,lunge)
		responding=reaction.active and mode=="walk"
	var side := _to.basis * Vector3.RIGHT
	var bent := stoop * (1.0 if mode == "walk" else 0.35) * (1.0 - 0.6 * c)      # in parete e in corda si raddrizza
	if libero and reaction==null and not cane:
		bent*=lerpf(.58,.88,smoothstep(1.,5.,sp))
	var lean := bent + 0.55 * c
	var low := maxf(c, 0.24 * bent if mode == "walk" else 0.0)
	if _tool: _tool.visible = gun == "" and mode == "walk"
	var anchors:Array
	var ferma_piedi := responding or trauma.attivo or gesto.attivo
	if ferma_piedi:
		var normal_offset:=Vector3.ZERO if libero else _to.basis*Vector3(0,-0.46*low,0.10*low)
		anchors=[_at("Foot_L")-_foot["_L"]+normal_offset,_at("Foot_R")-_foot["_R"]+normal_offset]
	if low > 0.0 or ferma_piedi:
		# le gambe si ripiegano perche' i piedi restano dove li mette l'animazione
		var g := sk.get_bone_global_pose(_b["Body"])
		g.origin += _to.basis * Vector3(0, -0.46 * low, 0.10 * low)
		if responding:g.origin+=_to.basis*(reaction.pelvis*size)
		if trauma.attivo or gesto.attivo:
			g.origin+=_to.basis*((gesto.bacino+trauma.bacino).limit_length(.29)*size)
		sk.set_bone_global_pose(_b["Body"], g)
	if lean > 0.0:
		_turn(_b["Abdomen"], Quaternion(side.normalized(), -lean * 0.6))
		_turn(_b["Torso"], Quaternion(side.normalized(), -lean * 0.4))
		# le braccia pendono comunque dritte
		for s: String in ["_L", "_R"]: _turn(_b["UpperArm" + s], Quaternion(side.normalized(), bent))
	if responding:
		var r0:=_to.basis.orthonormalized()
		for bone:String in ["Abdomen","Torso","Chest"]:
			var part:=0.34 if bone=="Torso" else 0.33
			_turn(_b[bone],(r0*Basis.from_euler(reaction.spine*part)*r0.inverse()).get_rotation_quaternion())
	if libero:
		var rot := _to.basis.orthonormalized()
		var delta := (gesto.busto+trauma.busto+_inclina).limit_length(.96)
		if delta.length_squared()>.000001:
			for bone:String in ["Abdomen","Torso","Chest"]:
				_turn(_b[bone],(rot*Basis.from_euler(delta/3.)*rot.inverse()).get_rotation_quaternion())
	var C: Array = []
	if swing>=0. and gun=="machete":
		C=gesto.presa(swing) if gesto.attivo else _cut_at(swing)
		if gesto.attivo: C[0]*=size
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
	if trauma.attivo and gun=="machete": grip.origin+=trauma.mano_dx*size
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
		"crawl":
			# corpo steso: su e' la testa, avanti e' il pavimento. Gomito e ginocchio opposti si tirano avanti a turno
			_ph += sp * dt * 3.4
			var cw := sin(_ph)
			t["a_L"] = Vector3(-0.27, 1.62 + cw * 0.17, -0.12 - maxf(0.0, -cos(_ph)) * -0.05)
			t["a_R"] = Vector3(0.27, 1.62 - cw * 0.17, -0.12 - maxf(0.0, cos(_ph)) * -0.05)
			t["l_L"] = Vector3(-0.20 - maxf(0.0, -cw) * 0.12, 0.10 + maxf(0.0, -cw) * 0.24, -0.04)
			t["l_R"] = Vector3(0.20 + maxf(0.0, cw) * 0.12, 0.10 + maxf(0.0, cw) * 0.24, -0.04)
		"hang":
			_ph += dt*clampf(absf(vel.y),0.,2.)*PI/.74
			var pull := sin(_ph)*smoothstep(.1,.95,vel.y)
			var brake := smoothstep(.3,5.8,-vel.y)
			var drift := clampf(vel.x*.043,-.27,.27)
			var kick := sin(2.*_ph+.35)*.034
			t["a_L"] = Vector3(-.045-drift*.54,1.88+pull*.14,-.27)
			t["a_R"] = Vector3(.045-drift*.36,1.71-pull*.14-brake*.13,-.27)
			t["l_L"] = Vector3(-.13-drift,.23+kick+brake*.14+pull*.11,-.26-brake*.13)
			t["l_R"] = Vector3(.14-drift,.15-kick+brake*.10-pull*.09,-.17-brake*.09)
	if responding:
		t["a_L"]=chest+reaction.hand(0,lunge,size)
		t["a_R"]=chest+reaction.hand(1,lunge,size)
	elif gun == "zed" and _hit > 0.1: pass      # colpito: le braccia gli cadono
	elif gun == "zed":
		# braccia tese in avanti che cercano la preda; prima del colpo si alzano, poi calano
		var o := sin(Time.get_ticks_msec() * 0.004 + float(get_instance_id() % 13)) * 0.05
		var up := lunge * 0.42
		t["a_L"] = chest + Vector3(-0.17, 0.10 + o + up, -0.52 + up * 0.5)
		t["a_R"] = chest + Vector3(0.17, 0.13 - o + up, -0.55 + up * 0.5)
	elif gun != "":
		if gun == "bow":      # braccio sinistro teso, destra alla corda
			grip.origin = chest + L * (0.50 + bulge) + Vector3(-0.10, 0.12, 0)
			t["a_L"] = grip.origin
		elif gun == "spear": grip.origin = chest + L * (0.16 + bulge) + Vector3(0.20, -0.14, 0)
		if gun == "shotgun": grip.origin = chest + L * (0.26 + bulge * 0.6) + Vector3(0.13 + bulge * 0.4, 0.05, 0)
		t["a_R"] = grip.origin - L * (0.18 if gun == "bow" else 0.07) + Vector3(0.0, -0.02, 0)
		if gun == "shotgun": t["a_L"] = grip.origin + L * 0.30 + Vector3(-0.02, -0.02, 0)
		elif gun == "machete":      # la sinistra sta in guardia
			if both: t["a_L"] = grip * Vector3(-0.03, 0.22, -0.08)
			elif mode == "walk": t["a_L"] = chest + Vector3(-0.24, -0.10, -0.30)
		elif gun == "spear": t["a_L"] = grip.origin + L * 0.40 + Vector3(-0.10, 0, 0)
		elif gun == "bow": pass
		elif mode == "walk": t["a_L"] = grip.origin - L * 0.06 + Vector3(-0.04, -0.04, 0)
	if guard > 0 and (mode == "walk" or mode == "hang" and guard != 3):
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
	if gesto.attivo and gesto.arma=="fist" and gun=="":
		for s:String in ["_L","_R"]:
			var k := "a"+s
			var inizio := palm(s) if t[k]==Vector3.INF else t[k] as Vector3
			t[k]=inizio.lerp(chest+Basis(Vector3.RIGHT,pitch)*gesto.pugno(swing,s=="_L")*size,gesto.peso)
			_w[k]=maxf(_w.get(k,0.),gesto.peso)
	elif gun == "" and swing >= 0.0 and swing < 0.34 and mode == "walk":
		var out := sin(PI * swing / 0.34)
		t["a_L" if cut == 1 else "a_R"] = chest + L * (0.22 + 0.42 * out) + Vector3(-0.08 if cut == 1 else 0.08, 0.06, 0)
	if trauma.attivo:
		if both or gun in ["shotgun","bow","spear"]:
			# Le armi a due mani restano solidali con i polsi.
			if gun!="machete":
				grip.origin+=trauma.mano_dx*size
				for k in ["a_L","a_R"]:
					if t[k]!=Vector3.INF: t[k]+=trauma.mano_dx*size
		else:
			if t["a_L"]==Vector3.INF: t["a_L"]=palm("_L")
			t["a_L"]+=trauma.mano_sx*size
			if gun!="machete":
				if t["a_R"]==Vector3.INF: t["a_R"]=palm("_R")
				t["a_R"]+=trauma.mano_dx*size
				grip.origin+=trauma.mano_dx*size
	_reach("a_L", t["a_L"], Vector3(-1, -0.9, 0.25), dt)
	_reach("a_R", t["a_R"], Vector3(1, -0.9, 0.25), dt)
	if ferma_piedi:
		# Conserva le caviglie del passo base, il bacino può cedere senza trascinarle.
		for i in 2:
			var suffix:="_L" if i==0 else "_R"
			var pole:=(_to.basis*Vector3(-0.35 if i==0 else 0.35,0.10,-1)).normalized()
			var end:=_limb("UpperLeg"+suffix,"LowerLeg"+suffix,_len["l"+suffix],anchors[i],pole)
			var foot:int=_b["Foot"+suffix]
			var ft:=sk.get_bone_global_pose(foot)
			ft.origin=end+_foot[suffix]
			sk.set_bone_global_pose(foot,ft)
	else:
		_reach("l_L", t["l_L"], Vector3(-0.35, 0.1, -1), dt, low)
		_reach("l_R", t["l_R"], Vector3(0.35, 0.1, -1), dt, low)
	head_rot = Basis(Vector3.UP, clampf(yaw, -1.3, 1.3)) * Basis(Vector3.RIGHT, clampf(pitch, -0.9, 0.9) * 0.75)
	var r := _to.basis.orthonormalized()
	_turn(_b["Head"], (r * head_rot * r.inverse()).get_rotation_quaternion() * Quaternion(side.normalized(), lean * 0.9))
	if responding:
		var extra:=Basis.from_euler(reaction.skull)
		_turn(_b["Head"],(r*extra*r.inverse()).get_rotation_quaternion())
		head_rot=extra*Basis.from_euler(reaction.spine)*head_rot
		_read()
	if libero:
		var testa := trauma.testa-.45*gesto.busto-.6*_inclina
		if testa.length_squared()>.000001:
			var extra := Basis.from_euler(testa)
			_turn(_b["Head"],(r*extra*r.inverse()).get_rotation_quaternion())
			head_rot=extra*Basis.from_euler(gesto.busto+trauma.busto+_inclina)*head_rot
			_read()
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
