extends Node
## Suoni: Sfx.play("nome"), Sfx.at("nome", posizione), Sfx.loop("nome") -> player

const NAMES := ["amb_low", "amb_wind", "fog", "slide", "fall_wind", "water", "torch", "heart", "breath", "whisper", "step0", "step1", "step2",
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

func play(n: String, db := 0.0, pitch := 1.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = _s[n]
	p.volume_db = db
	p.pitch_scale = pitch
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

func at(n: String, pos: Vector3, db := 0.0, pitch := 1.0, dist := 60.0) -> void:
	var p := AudioStreamPlayer3D.new()
	p.stream = _s[n]
	p.volume_db = db
	p.pitch_scale = pitch
	p.max_distance = dist
	p.unit_size = 6.0
	p.attenuation_filter_cutoff_hz = 3500.0
	add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()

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
