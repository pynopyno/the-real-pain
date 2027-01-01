extends Node
## Suoni: Sfx.play("nome"), Sfx.at("nome", posizione), Sfx.loop("nome") -> player

const NAMES := ["fauna1","fauna2","fauna3","fauna4","fauna5","fauna6","fauna7","fauna8","amb_low", "amb_wind", "fog", "slide", "fall_wind", "water", "torch", "heart", "breath", "whisper", "step0", "step1", "step2",
	"hammer0", "hammer1", "hammer2", "piton_ok", "piton_bad", "snap", "rope", "clip", "grab", "rocks", "hurt", "splat", "throw",
	"ladder", "teleport", "pickup", "drip0", "drip1", "drip2", "scream", "growl", "scurry", "sting", "hatch", "pistol", "shotgun", "pump", "reload", "empty", "web", "web_hit", "spit", "rattle",
	"swing", "hit_flesh", "hit_shell", "clank", "break_wood", "break_stone", "break_plastic", "break_metal", "break_glass", "break_soft", "break_leaf",
	"spell_hit", "song_march", "song_war", "song_rest"]
const LOOPS := ["amb_low", "amb_wind", "fog", "slide", "fall_wind", "water", "torch", "heart", "breath"]
var _s := {}
var _loops := {}

func _ready() -> void:
	for n in NAMES:
		var st: AudioStreamWAV = load("res://assets/sfx/%s.wav" % n)
		if n in LOOPS:
			st = st.duplicate()
			st.loop_mode = AudioStreamWAV.LOOP_FORWARD
			st.loop_end = int(st.get_length() * st.mix_rate)
		_s[n] = st

	_ab_init()

func play(n: String, db := 0.0, pitch := 1.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = _ab_pick(n)
	p.volume_db = db
	p.pitch_scale = pitch
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

func at(n: String, pos: Vector3, db := 0.0, pitch := 1.0, dist := 60.0) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = _ab_pick(n)
	p.volume_db = db
	p.pitch_scale = pitch
	p.max_distance = dist
	p.unit_size = 6.0
	p.attenuation_filter_cutoff_hz = 3500.0
	add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()
	return p

## Imposta il volume (0..1) di un suono continuo; lo avvia se serve.
func loop(n: String, vol: float, pitch := 1.0) -> void:
	if not _loops.has(n):
		if vol < 0.01:
			return
		var p := AudioStreamPlayer.new()
		p.stream = _s[n]
		p.volume_db = -60.0
		add_child(p)
		_loops[n] = p
	var q: AudioStreamPlayer = _loops[n]
	var cur := db_to_linear(q.volume_db)
	var mix_rate := 1.-exp(-get_process_delta_time()*19.) if n=="slide" else .08
	cur = lerpf(cur, vol, mix_rate)
	q.volume_db = linear_to_db(maxf(cur, 0.0005))
	q.pitch_scale = lerpf(q.pitch_scale,pitch,mix_rate) if n=="slide" else pitch
	if cur > 0.003 and not q.playing:
		q.play()
	elif cur <= 0.003 and q.playing:
		q.stop()

func stop_loops() -> void:
	for n in _loops:
		_loops[n].queue_free()
	_loops.clear()

# Il sorteggio dei campioni non modifica la sequenza casuale della simulazione.
const AB_DIR := "res://assets/sfx/abissi/"
const AB_FAMILY := ["ragno","bge","recluse","chupacabra","roach","lizard","entity","creature","monster"]
const AB_SETS := ["pistol_chiuso","pistol_hall","shotgun_chiuso","shotgun_hall","fendente","taglio","piccone","proiettile","guscio","corazza","ferita","caduta","ultimo_fiato","zombie","roccia","erba","striscia_erba","striscia_roccia","pozza","guado","nuoto","bagnato","lieve","forte","caduta_terra","goccia"]
## Al posto di quelli che non stanno nel repository pubblico.
const AB_ELSE := {"pistol_chiuso": "pistol", "pistol_hall": "pistol", "shotgun_chiuso": "shotgun", "shotgun_hall": "shotgun", "fendente": "swing", "taglio": "hit_flesh", "piccone": "hit_flesh", "proiettile": "hit_flesh", "guscio": "hit_shell", "corazza": "break_stone", "ferita": "hurt", "caduta": "hurt", "ultimo_fiato": "hurt", "zombie": "growl",
	"ragno": "scream", "bge": "scream", "recluse": "fauna2", "chupacabra": "fauna3", "roach": "fauna4", "lizard": "fauna5", "entity": "fauna6", "creature": "scream", "monster": "fauna8"}
## Le voci dei mostri (0.54, da Codex): attesa, attacco e morte di ognuno, piu' cinque gesti speciali.
const AB_WHO := AB_FAMILY + ["zombie","worm","matriarca","colosso","verme_antico"]
const AB_ACTS := ["idle","attack","death"]
const AB_EXTRA := ["bge_spit","recluse_web","ragno_leap","lizard_cast","roach_turn"]
## Le voci degli esploratori nemici (0.58, da Codex): chi le usa e' Chiacchiere.
const AB_NPC := {"goblin": ["parla","risponde","ride","allerta","minaccia"], "mago": ["parla","risponde","ride","allerta","minaccia","rito","lancio"], "esploratore": ["parla","risponde","ride","allerta","minaccia","silenzio"]}
const IDLE_FAR := 16.0
var _own := {}             ## chi parla -> la sua voce: uno alla volta, e l'ultimo fiato zittisce il resto
var _idles := []
var _ab_sets := {}
var _ab_prev := {}
var _ab_rng := RandomNumberGenerator.new()

func _ab_init() -> void:
	var keys := AB_SETS + AB_FAMILY + AB_EXTRA
	for who in AB_WHO: for act in AB_ACTS: keys.append(who + "_" + act)
	for who: String in AB_NPC: for act: String in AB_NPC[who]: keys.append("npc_" + who + "_" + act)
	for key in keys:
		var variants: Array[AudioStreamWAV] = []
		for i in range(1,4):
			var file := AB_DIR + "%s_%02d.wav" % [key,i]
			var clip := (load(file) if ResourceLoader.exists(file) else null) as AudioStreamWAV
			if clip != null: variants.append(clip)
		if variants.size()==3: _ab_sets[key]=variants
	for key in ["amb_low","amb_wind","breath"]:      # l'acqua resta quella approvata dal committente: 25 secondi e piu' piano
		var st: AudioStreamWAV = load(AB_DIR+key+".wav").duplicate()
		st.loop_mode=AudioStreamWAV.LOOP_FORWARD
		st.loop_end=int(st.get_length()*st.mix_rate)
		_s[key]=st

func _ab_pick(key:String) -> AudioStream:
	if not _ab_sets.has(key): return _s.get(AB_ELSE.get(key, key), _s["rocks"])
	var prev: int = _ab_prev.get(key,-1)
	var i := _ab_rng.randi_range(0,2) if prev<0 else (prev+_ab_rng.randi_range(1,2))%3
	_ab_prev[key]=i
	return _ab_sets[key][i]

func has_voice(key: String) -> bool: return _ab_sets.has(key)

func hush(who) -> void:
	var p = _own.get(who)
	_own.erase(who)
	if p == null or not is_instance_valid(p) or not p.playing: return
	var t := create_tween()
	t.tween_property(p, "volume_db", -60.0, 0.06)
	t.tween_callback(p.queue_free)

## Verso di qualcuno: prende il posto di quello che stava facendo. Falso se manca, e chi chiama usa il suono di prima.
func voice(who, key: String, pos: Vector3, db := -3.0, dist := 28.0, pitch := 1.0) -> bool:
	if not _ab_sets.has(key): return false
	hush(who)
	for o in _own.keys(): if not is_instance_valid(_own[o]): _own.erase(o)
	_own[who] = at(key, pos, db, pitch * _ab_rng.randf_range(0.97, 1.03), dist)
	return true

func take_len(key: String, i: int) -> float: return _ab_sets[key][i].get_length()

## Una variante precisa, scelta dall'host: la stessa per tutti. Segue chi parla con follow().
func line(who, key: String, i: int, pos: Vector3, db: float, dist: float, pitch: float) -> void:
	if not _ab_sets.has(key): return
	if not voice(who, key, pos, db, dist): return
	var p: AudioStreamPlayer3D = _own[who]
	p.stream = _ab_sets[key][clampi(i, 0, 2)]
	p.pitch_scale = pitch
	p.play()

func follow(who, pos: Vector3) -> void:
	var p = _own.get(who)
	if p != null and is_instance_valid(p): p.global_position = pos

## Attesa: piano, solo da vicino, mai piu' di due insieme. Vero se il suono esiste, anche quando questa volta tace.
func idle(who, key: String, pos: Vector3, db := -8.5, dist := IDLE_FAR, pitch := 1.0) -> bool:
	if not _ab_sets.has(key): return false
	_idles = _idles.filter(func(p): return is_instance_valid(p) and p.playing)
	var cam := get_viewport().get_camera_3d()
	if _idles.size() >= 2 or cam == null or cam.global_position.distance_to(pos) > dist: return true
	var now = _own.get(who)
	if now != null and is_instance_valid(now) and now.playing: return true
	if voice(who, key, pos, db, dist, pitch): _idles.append(_own[who])
	return true

func ab_step(depth:float, green:bool, prone:bool, wet:bool) -> String:
	if depth>0.34: return "guado"
	if depth>0.05: return "pozza"
	if prone: return "striscia_erba" if green else "striscia_roccia"
	if green: return "erba"
	return "bagnato" if wet else "roccia"

func ab_land(speed:float, depth:float) -> String:
	if depth>0.05: return "guado" if depth>0.34 or speed>7.0 else "pozza"
	if speed>Bal.FALL_SAFE_SPEED: return "caduta_terra"
	return "forte" if speed>=6.5 else "lieve"

# Una sala alta ma stretta resta un pozzo. Un solo asse lungo non apre il riverbero.
func ab_hall(widths:Array[float], roof:float) -> bool:
	widths.sort()
	return roof>=4.5 and widths[0]>=8.0 and widths[1]>=13.0 and widths[2]>=15.0

func _ab_span(gen, space:PhysicsDirectSpaceState3D, o:Vector3, d:Vector3, limit:float) -> float:
	var end:float=gen.march(o,d,limit)
	if end<0.0: end=limit
	if space and end>0.1:
		var ray:=PhysicsRayQueryParameters3D.create(o,o+d*end,1)
		var hit:=space.intersect_ray(ray)
		if not hit.is_empty(): end=o.distance_to(hit.position)
	return end

func ab_shot(gen, space:PhysicsDirectSpaceState3D, o:Vector3, kin:String) -> String:
	if kin not in ["pistol","shotgun"]: return kin
	var roof:=_ab_span(gen,space,o,Vector3.UP,7.)
	if roof<4.5: return kin+"_chiuso"
	var spans:Array[float]=[]
	for i in 4:
		var d:=Vector3.RIGHT.rotated(Vector3.UP,PI*0.25*i)
		spans.append(_ab_span(gen,space,o,d,20.)+_ab_span(gen,space,o,-d,20.))
	return kin+("_hall" if ab_hall(spans,roof) else "_chiuso")

