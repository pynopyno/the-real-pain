class_name Dread
extends Node3D
## La paura e cio' che guarda dal buio. Per ora non attacca: osserva.
## Ogni giocatore vede e sente le proprie presenze.

var game: Game
var _next := 45.0
var _fig: Node3D
var _fig_t := 0.0
var _seen := 0.0
var _whisper := 20.0

func _process(dt: float) -> void:
	var p := game.player
	if p == null or not p.alive or p.frozen:
		if _fig: _vanish(false)
		return
	var lit := game.light_at(p.chest())
	if p.torch_on: lit = maxf(lit, 0.75)
	var mate := false
	for id in Net.states:
		if id != Net.me() and Net.states[id][0].distance_to(p.global_position) < 14.0: mate = true
	for v in game.enemies.mates.vis.values():
		if v.position.distance_to(p.global_position) < 14.0: mate = true
	var deep := game.gen.danger(p.global_position.y)
	var rate := -3.0 if lit >= 1.0 else (-1.0 if lit > 0.5 else 0.45 + deep * 0.4)   # il buio e' la norma: sale piano
	if mate: rate -= 1.0
	if _fig and _seen > 0.0: rate += 7.0
	if rate > 0.0: rate *= 1.0 - p.hero.v("fear")
	p.fear = clampf(p.fear + rate * dt, deep * 22.0, 100.0)
	game.hud.fear = p.fear / 100.0
	_next -= dt * (1.0 + p.fear / 50.0)
	if _next <= 0.0:
		_next = randf_range(35, 95)
		_event(p, deep)
	_whisper -= dt * p.fear / 50.0
	if _whisper <= 0.0:
		_whisper = randf_range(18, 40)
		Sfx.at("whisper", p.chest() + p.cam.global_basis.z * 2.0 + p.cam.global_basis.x * randf_range(-3, 3), -8.0 + p.fear * 0.08, randf_range(0.8, 1.0))
	if _fig:
		_watch(p, dt)

func _event(p: Player, deep: float) -> void:
	var r := randf()
	var o := Vector3(randf_range(-1, 1), randf_range(-0.6, 0.3), randf_range(-1, 1)).normalized()
	if r < 0.16:
		Sfx.at("scream", p.global_position + o * 45.0, 6.0, randf_range(0.65, 0.95), 160.0)
	elif r < 0.32:
		Sfx.at("rocks", p.global_position + o * 14.0, 2.0, randf_range(0.7, 1.0))
	elif r < 0.46:
		Sfx.at("growl", p.global_position + o * 26.0, 4.0, randf_range(0.7, 1.0), 110.0)
	elif r < 0.6:
		Sfx.at("scurry", p.chest() + p.cam.global_basis.z * 5.0, 0.0, randf_range(0.8, 1.1))
	elif _fig == null:
		_appear(p, deep)

func _appear(p: Player, deep: float) -> void:
	var g := game.gen
	for i in 24:
		var d := (-p.cam.global_basis.z).rotated(Vector3.UP, randf_range(-0.75, 0.75))
		d.y = randf_range(-0.35, 0.15)
		d = d.normalized()
		var t := g.march(p.cam.global_position, d, 34.0)
		if t < 13.0:
			continue
		var at := p.cam.global_position + d * (t - 1.2)
		var f := g.drop(at, 6.0)
		_fig = Node3D.new()
		var stand := f.distance_to(at) < 5.0 and randf() < 0.35 + deep * 0.4
		var blk := ViewModel.mat(Color(0.012, 0.012, 0.014), 0.9)
		if stand:
			_fig.position = f
			ViewModel.part(_fig, ViewModel.caps(0.17, 1.5), blk, Vector3(0, 1.45, 0))
			for s in [-1.0, 1.0]:
				ViewModel.part(_fig, ViewModel.caps(0.05, 1.5), blk, Vector3(0.24 * s, 1.15, 0), Vector3(0, 0, 0.06 * s))
				ViewModel.part(_fig, ViewModel.caps(0.07, 1.1), blk, Vector3(0.09 * s, 0.5, 0))
			var bone := ViewModel.mat(Color(0.55, 0.50, 0.40), 0.7)
			ViewModel.part(_fig, ViewModel.caps(0.11, 0.38), bone, Vector3(0, 2.32, 0.06), Vector3.ZERO, Vector3(1, 1, 0.55))
			ViewModel.part(_fig, ViewModel.box(Vector3(0.17, 0.016, 0.05)), ViewModel.mat(Color.BLACK), Vector3(0, 2.36, 0.11))
		else:
			_fig.position = at
		var ey := ViewModel.mat(Color(0.8, 0.75, 0.5), 1.0, Color(1.0, 0.85, 0.45))
		ey.emission_energy_multiplier = 0.9 if stand else 1.8
		var y := 2.36 if stand else 0.0
		for s in [-1.0, 1.0]:
			var m := ViewModel.part(_fig, ViewModel.caps(0.02, 0.07), ey, Vector3(0.055 * s if stand else 0.1 * s, y, 0.13), Vector3(0, 0, PI / 2))
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		game.add_child(_fig)
		var to := p.cam.global_position - _fig.global_position
		_fig.rotation.y = atan2(to.x, to.z)
		_fig_t = randf_range(7, 16)
		_seen = 0.0
		return

func _watch(p: Player, dt: float) -> void:
	_fig_t -= dt
	var h := _fig.global_position + Vector3.UP * 1.2
	var to := h - p.cam.global_position
	var a := (-p.cam.global_basis.z).angle_to(to)
	if a < 0.22:
		if _seen == 0.0:
			Sfx.play("sting", -7.0, randf_range(0.85, 1.05))
		_seen += dt
	if _seen > 1.6 or to.length() < 9.0 or _fig_t <= 0.0:
		_vanish(true)

func _vanish(snd: bool) -> void:
	if snd and (_seen > 0.0 or randf() < 0.5):
		Sfx.at("scurry", _fig.global_position, 4.0, 0.8)
	_fig.queue_free()
	_fig = null
