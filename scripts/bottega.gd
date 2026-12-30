class_name Bottega
extends Node3D
## Il mercante dentro la grotta (0.37): sempre al bivacco di partenza, e in un ristoro lontano quando ce n'e' uno.
## Stesso posto per tutti, dal seme; ognuno compra coi suoi crediti, quindi non serve rete.

const KIN := 3                 ## corpo in Body.NAMES: un uomo talpa, quaggiu' e' di casa
const CLOTH := Color(0.33, 0.14, 0.13)

var game: Game
var spots := []                ## [{pos, yaw}]
var sold := {}                 ## merce del giorno gia' presa: {bottega: [indici]}

func build() -> void:
	var g := game.gen
	var far := range(1, g.rests.size())
	var at := [0]
	if not far.is_empty(): at.append(far[posmod(hash([Net.seed_v, Net.level, "mercante"]), far.size())])
	for i in at:
		var p := place(g, i)
		if p == Critters.NONE: continue
		var to: Vector3 = g.rests[i].pos - p
		spots.append({"pos": p, "yaw": atan2(-to.x, -to.z)})
		_stand(spots[-1])

## Vicino al fuoco o alle sedie, in piano, mai dove si cammina per forza.
static func place(g: CaveGen, i: int) -> Vector3:
	var c: Vector3 = g.rests[i].pos
	var side := (g.path[1] - g.start_pos).normalized().rotated(Vector3.UP, 1.9)
	var off := [c]
	if i == 0:
		off.append(g.drop(g.start_pos + side * 6.2 + Vector3.UP * 2.0))
		var mule := Critters.mule_spot(g)
		if mule != Critters.NONE: off.append(mule)
	var best := Critters.NONE
	var score := 1e9
	for k in 120:
		var q := c + Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 24.0) * (2.8 + k / 24 * 0.8)
		var p := Critters.floor_at(g, g.drop(q + Vector3.UP * 1.5, 6.0))
		if p == Critters.NONE or absf(p.y - c.y) > 1.2 or g.water_at(p).x > 0.0 or g.sdf(p + Vector3.UP * 1.3) > -0.9: continue
		if off.any(func(o): return o.distance_to(p) < 2.6) or i == 0 and p.distance_to(g.start_pos) < 3.2: continue
		var way := 1e9
		for j in g.path.size() - 1:
			if absf(g.path[j].y - p.y) < 25.0: way = minf(way, Geometry3D.get_closest_point_to_segment(p, g.path[j], g.path[j + 1]).distance_to(p))
		if way < 1.9: continue
		var tilt := 0.0
		for a in 6: tilt = maxf(tilt, absf(g.drop(p + Vector3.UP + Vector3.FORWARD.rotated(Vector3.UP, a * TAU / 6.0) * 0.8, 4.0).y - p.y))
		var s := tilt * 4.0 + p.distance_to(c) * 0.3
		if tilt < 0.6 and s < score: score = s; best = p
	return best

## Un telo steso con la merce e lui dietro. Niente urti: anche volendo non puo' chiudere un passaggio.
func _stand(s: Dictionary) -> void:
	var n := Node3D.new()
	n.position = s.pos
	n.rotation.y = s.yaw
	add_child(n)
	var man := Body.make(KIN, CLOTH)
	man.scale = Vector3.ONE * float(Hero.race_at(KIN).size)
	n.add_child(man)
	man.breathe = true
	var wood := ViewModel.mat(Color(0.20, 0.12, 0.08), 0.95)
	var rag := ViewModel.mat(CLOTH, 0.95)
	var iron := ViewModel.mat(Color(0.32, 0.31, 0.30), 0.5)
	for x: Array in [[ViewModel.box(Vector3(1.15, 0.70, 0.55)), wood, Vector3(0, 0.35, -0.85), Vector3.ZERO], [ViewModel.box(Vector3(1.25, 0.03, 0.66)), rag, Vector3(0, 0.72, -0.85), Vector3.ZERO],
			[ViewModel.box(Vector3(0.5, 0.75, 0.42)), wood, Vector3(-0.75, 0.37, 0.15), Vector3(0, 0.3, 0)], [ViewModel.box(Vector3(0.42, 0.30, 0.36)), rag, Vector3(-0.75, 0.88, 0.15), Vector3(0.1, 0.6, 0.1)],
			[ViewModel.cyl(0.05, 0.07, 0.17), iron, Vector3(-0.38, 0.82, -0.8), Vector3.ZERO], [ViewModel.box(Vector3(0.05, 0.02, 0.42)), iron, Vector3(0.05, 0.75, -0.85), Vector3(0, 0.7, 0)],
			[ViewModel.cyl(0.02, 0.03, 1.9), wood, Vector3(0.72, 0.95, -0.55), Vector3.ZERO]]:
		ViewModel.part(n, x[0], x[1], x[2], x[3])
	ViewModel.part(n, ViewModel.cyl(0.03, 0.055, 0.11), Magic.glow(Magic.MINT, 0.6), Vector3(0.36, 0.79, -0.8))
	ViewModel.part(n, ViewModel.box(Vector3(0.13, 0.18, 0.13)), Magic.glow(Magic.WARM, 1.6), Vector3(0.72, 1.78, -0.62))
	game._omni(n, Vector3(0.6, 1.7, -0.75), Color(1, 0.62, 0.32), 1.3, 7.0)
	game._far.append([n, 90.0])
