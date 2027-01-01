class_name Avatar
extends Node3D
## Corpo degli altri esploratori, amici e nemici: posizione dalla rete, torcia, arma, nome. Il corpo vero e' Body.

var pid := 0
var _to := Vector3.ZERO
var _yaw := 0.0
var _body := Node3D.new()
var _man: Body
var _eyes := Node3D.new()
var _light: SpotLight3D
var _beam: MeshInstance3D
var _bulb: MeshInstance3D
var _tag: Label3D
var ext := []                  ## stato imposto dall'esterno (esploratori nemici)
var mate := false             ## con ext: compagno bot, non nemico
var zed := false              ## con ext: zombie, senza torcia ne' armi, occhi rossi
var down := false
var _guns := {}
var _sack: Node3D
var _pouch: Node3D
var _plates := {}
var _was := Vector3.INF
var _flat := 0.0              ## 1 = sdraiato
var _vel := Vector3.ZERO
var _hp := 100.0

func setup(id: int, color: Color, n: String, look := 0) -> void:
	pid = id
	add_child(_body)
	_man = Body.make(look, color)
	if zed:
		_man.reaction=Body.ZedReaction.new()
		_man.reaction.weight=clampf(1.0/_man.size,0.78,1.16)
		_man.reaction.lead=-1.0 if id%2 else 1.0
	_body.add_child(_man)
	_body.add_child(_eyes)
	# torcia al petto, un po' piu' ambrata quella degli esploratori; gli occhi che brillano li hanno solo gli zombie (committente)
	var foe := not ext.is_empty() and not mate
	_light = Player.chest_lamp(Color(1.0, 0.80, 0.56) if foe else Color(1.0, 0.93, 0.78))
	_light.light_energy *= 0.7
	_bulb = ViewModel.part(_body, ViewModel.cyl(0.035, 0.045, 0.06), ViewModel.mat(Color(0.7, 0.7, 0.65), 0.3, Color(3.0, 3.0, 2.8)), Vector3(0.09, 1.3, -0.19), Vector3(-PI / 2, 0, 0))
	if zed:
		var em := ShaderMaterial.new()
		em.shader = load("res://shaders/creature.gdshader")
		Patina.bank(em)
		for sx: float in [-1.0, 1.0]:
			var sp := SphereMesh.new(); sp.radius = 0.027; sp.height = sp.radius * 2.0; sp.radial_segments = 8; sp.rings = 4
			var e := ViewModel.part(_eyes, sp, em, Vector3(0.036 * sx, 0.10, -0.155))
			e.set_instance_shader_parameter("eyes", Color(0.90, 0.12, 0.08))
			e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light.position = Vector3(0.09, 1.3, -0.26)
	_body.add_child(_light)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.03; cone.bottom_radius = 8.0 * tan(deg_to_rad(Bal.TORCH_ANGLE * 0.8)); cone.height = 8.0
	cone.cap_top = false; cone.cap_bottom = false; cone.radial_segments = 20; cone.rings = 1
	var bm := ShaderMaterial.new()
	bm.shader = load("res://shaders/beam.gdshader")
	bm.set_shader_parameter("tint", _light.light_color)
	_beam = MeshInstance3D.new()
	_beam.mesh = cone
	_beam.material_override = bm
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.rotation.x = PI / 2
	_beam.position.z = -4.0
	_light.add_child(_beam)
	_tag = Label3D.new()
	_tag.text = n
	_tag.font = load("res://assets/fonts/body.woff2")
	_tag.font_size = 40
	_tag.pixel_size = 0.0035
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.modulate = Color(0.9, 0.86, 0.78, 0.7)
	_tag.position.y = 2.0 * maxf(1.0, _man.size)
	_tag.visibility_range_end = 25.0
	add_child(_tag)

var _fl := 0.0                 ## contraccolpo, da ~1 a 0
var _fl_dir := Vector3.FORWARD
## Colpito: il corpo si piega dalla parte in cui va il colpo.
func zed_strike(contact:bool)->void:
	if zed and not down and _man.reaction!=null:_man.reaction.strike(contact)

func flinch(dir: Vector3, force: float, point:=Vector3.INF, parato:=false) -> void:
	if down: return
	if _man.impatto_attivo:
		var locale := _body.to_local(point)/_man.size if point.is_finite() else Vector3(0,1.18,0)
		_man.trauma.ricevi(_body.global_basis.orthonormalized().inverse()*dir,force,locale,zed,parato)
		if not zed:
			# Il predone interrompe già l'attacco nel simulatore quando viene ferito.
			if not ext.is_empty() and not mate and _man.gesto.attivo and _man.swing<_man.gesto.contatto:
				_man.swing=-1.
				_man.gesto.attivo=false
			_man._hit=0.
			return
	if zed and _man.reaction!=null:
		if down:return
		var place:=_body.to_local(point)/(_man.size if _man.impatto_attivo else 1.) if point.is_finite() else Vector3(0,1.18,0)
		_fl=clampf(force,0.3,1.2)
		_man.hurt()
		_man.reaction.hit(_body.global_basis.orthonormalized().inverse()*dir,force,place)
		return
	_fl_dir = Vector3(dir.x, 0.0, dir.z).normalized() if Vector2(dir.x, dir.z).length() > 0.05 else Vector3.FORWARD
	_fl = clampf(force, 0.3, 1.2)
	_man.hurt()

## Armi che si vedono in mano agli altri, e come si reggono.
const LIKE := {"pistol": "pistol", "pistol2": "pistol", "pistol3": "pistol", "shotgun": "shotgun", "shotgun2": "shotgun", "shotgun3": "shotgun", "crossbow": "shotgun", "bow": "bow", "spear": "spear",
	"machete": "machete", "club": "machete", "blade": "machete", "staff": "machete", "axe": "machete", "maul": "machete", "pickaxe": "machete"}
## Si costruiscono quando servono.
func _arm(k: String) -> void:
	if zed or _guns.has(k) or not LIKE.has(Bal.kin(k)): return
	var g := Node3D.new()
	ViewModel.build_gun(g, k)
	g.visible = false
	_body.add_child(g)
	_guns[k] = g

func swing(n := 0, arma := "", arrivo := 0.) -> void:
	_man.swing = 0.0
	_man.cut = clampi(n, 0, 2)
	_man.gesto.attivo=false
	if _man.impatto_attivo and arma!="":
		var tempo: float=Bal.MELEE.get(arma,{}).get("land",Bal.BLOW_LAND)
		_man.gesto.inizia(arma,_man.cut,arrivo if arrivo>0. else tempo)

func esito_impatto(tipo: String) -> void:
	if _man.gesto.attivo and _man.swing>=0.:
		_man.gesto.esito=tipo
		_man.swing=clampf(_man.swing,_man.gesto.contatto,_man.gesto.contatto+.05)

func apply(s: Array) -> void:
	if position.distance_to(s[0]) > 12.0:
		position = s[0]
	_to = s[0]

func _process(dt: float) -> void:
	if ext.is_empty() and not Net.states.has(pid):
		return
	var s: Array = ext if not ext.is_empty() else Net.states[pid]
	position = position.lerp(_to, 1.0 - exp(-dt * 14.0))
	var m: int = s[3] % 10
	var hanging: bool = (int(s[3]) / 10) % 2 == 1
	var crouch: bool = s[3] >= 20 and s[3] < 40
	_flat = move_toward(_flat, 1.0 if s[3] >= 40 and not down else 0.0, dt * 2.6)
	var yaw: float = s[1]
	var wn: Vector3 = s[10]
	if m == Player.M.CLIMB:
		yaw = atan2(wn.x, wn.z)
	_yaw = lerp_angle(_yaw, yaw, 1.0 - exp(-dt * 12.0))
	_fl = maxf(0.0, _fl - dt * 2.8)
	if _man.swing >= 0.0: _man.swing += dt
	if _man.swing > (_man.gesto.fine if _man.gesto.attivo else ViewModel.CUT_END): _man.swing = -1.0
	var k := 0.0 if zed else _fl * _fl * (3.0 - 2.0 * minf(_fl, 1.0))
	_body.basis = Basis(Vector3.UP.cross(_fl_dir).normalized(), 0.5 * k) * Basis(Vector3.UP, _yaw)
	_body.position = _fl_dir * 0.20 * k
	_tag.position.y = lerpf(2.0 * maxf(1.0, _man.size), 0.75, smoothstep(0.0, 1.0, _flat))
	if _flat > 0.0:      # a pancia in giu', col petto dove sta il giocatore
		var fl := smoothstep(0.0, 1.0, _flat)
		_body.basis = Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, -PI * 0.5 * fl)
		_body.position = Vector3(0, 0.17 * fl, 0) + Basis(Vector3.UP, _yaw) * Vector3(0, 0, 1.25 * fl)
	# la velocita' si ricava dallo spostamento: serve sapere anche la direzione, per scegliere il passo
	if _was != Vector3.INF and dt > 0.0: _vel = _vel.lerp((position - _was) / dt, 1.0 - exp(-dt * 10.0))
	_was = position
	var gun := ""
	var both: bool = s.size() > 12 and int(s[12]) >= 100      # in parete con tutte e due le mani
	_arm(str(s[5]))
	for w in _guns:
		_guns[w].visible = not down and not both and s[5] == w and (not w in Bal.TWO or m == Player.M.WALK and not hanging)
		if _guns[w].visible: gun = w
	var mode := "climb" if m == Player.M.CLIMB or m == Player.M.LADDER else ("hang" if hanging else "walk")
	if _flat > 0.0 and mode == "walk": mode = "crawl"
	if down: mode = "down"
	if zed:
		gun = "zed" if s[5] != "calm" else ""
		# si alzano piano e calano di scatto
		var preparing:bool=s[5]=="lunge" and _man.reaction.elapsed>0.42 and _man.reaction.recent>0.18
		_man.lunge=move_toward(_man.lunge,1.0 if preparing else 0.0,dt*(3.0 if preparing else 9.0))
	var sh: int = int(s[12]) % 100 if s.size() > 12 else 0      # scudo: 1 assi, 2 lamiera, +10 guardia alzata
	_man.guard = 0 if down else ([0, 3, 3][sh % 10] if sh < 10 else (2 if sh == 10 else 1))
	_man.both = Bal.kin(gun) in ["axe", "maul"]
	var v := _vel.rotated(Vector3.UP, -_yaw)
	if mode == "climb": v = Vector3(float(s[9]), 0, 0)
	if float(s[6]) < _hp - 3.0:
		if not zed:
			if not _man.trauma.attivo: _man.hurt()
		elif _man.reaction.recent>0.24:flinch(_body.global_basis.z,clampf((_hp-float(s[6]))/45.0,0.35,1.2))
	_hp = float(s[6])
	var grip := _man.pose(dt, mode, v, crouch, clampf(s[2], -1.2, 1.2), wrapf(s[1] - _yaw, -PI, PI) if mode == "climb" else 0.0, LIKE.get(Bal.kin(gun), gun))
	if _guns.has(gun): _guns[gun].transform = grip
	if s.size() > 11 and s[11] and _sack == null:
		_sack = ViewModel.part(_body, ViewModel.box(Vector3(0.24, 0.42, 0.36)), ViewModel.mat(Color(0.24, 0.27, 0.17), 0.95), Vector3(-0.42, 0.55, 0.05))
	var pk: String = ["", "buckler", "shield"][sh % 10]
	if pk != "" and not _plates.has(pk):
		_plates[pk] = ViewModel.plate(pk)
		_body.add_child(_plates[pk])
	for q: String in _plates:
		var pl: Node3D = _plates[q]
		pl.visible = q == pk and not down
		if not pl.visible: continue
		if mode != "walk": pl.transform = Transform3D(Basis(Vector3.UP, PI), _man.chest + Vector3(0, -0.1, 0.34 + _man.bulge))      # in parete sta sulla schiena
		else:
			var up := float(sh >= 10)
			pl.transform = Transform3D(Basis(Vector3.UP, lerpf(1.1, 0.0, up)), _man.palm("_L") + Vector3(-0.05, 0.0, -0.05).lerp(Vector3(0, 0, -0.19), up))
	if _sack: _sack.visible = s.size() > 11 and s[11] and not down
	var slung: bool = s[5] is String and s[5] == Sling.K and mode == "walk" and not down
	if slung and _pouch == null:
		_pouch = Sling.model()
		_body.add_child(_pouch)
	if _pouch:
		_pouch.visible = slung
		_pouch.position = _man.palm("_L") + Vector3(0, -0.17, -0.02)
	_eyes.transform = Transform3D(_man.head_rot, _man.head)
	_bulb.position = _man.chest + Vector3(0.09, -0.04, -0.17 - _man.bulge)
	_light.position = _man.chest + Vector3(0.09, -0.04, -0.24 - _man.bulge)
	_light.visible = s[4]
	_bulb.visible = s[4]
	_man.lamp(s[4])
	_light.rotation.x = clampf(s[2], -1.2, 1.2)
	if not ext.is_empty() and not mate and absf(s[2]) < 0.02: _light.rotation.x = -Bal.TORCH_PATH_TILT      # chi va tranquillo fa luce sul sentiero
	if _flat > 0.0 and mode == "crawl":      # il corpo e' steso: la luce sta davanti alla testa e guarda avanti lo stesso
		_light.position = _light.position.lerp(_man.head + Vector3(0.09, 0.22, 0.12), _flat)
		_bulb.position = _light.position
		_light.rotation.x += PI * 0.5 * smoothstep(0.0, 1.0, _flat)
	var fl := Player.flicker(Time.get_ticks_msec() * 0.001, pid % 97, 1.0)
	_light.light_energy = Bal.TORCH_ENERGY * fl
	_beam.set_instance_shader_parameter("power", fl)
