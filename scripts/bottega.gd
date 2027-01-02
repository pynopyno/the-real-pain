class_name Bottega
extends Node3D
## Il mercante dentro la grotta (0.37): dalla 0.51 solo nelle hall piu' grandi, circa una su tre.
## Stesso posto per tutti, dal seme; ognuno compra coi suoi crediti, quindi non serve rete.

const KIN := 3                 ## corpo in Body.NAMES: un uomo talpa, quaggiu' e' di casa
const CLOTH := Color(0.33, 0.14, 0.13)

var game: Game
var spots := []                ## [{pos, yaw}]
var sold := {}                 ## merce del giorno gia' presa: {bottega: [indici]}

func build() -> void:
	if not game.gen.has_meta("stalli"): scout(game.gen)
	for s in game.gen.get_meta("stalli"):
		spots.append(s)
		_stand(s)

## Cercare i posti costa mezzo secondo: chi scava la caverna in un filo lo fa li'.
static func scout(g: CaveGen) -> void:
	g.set_meta("stalli", find(g, Bosses.lair_of(g)))

## Le hall piu' grandi, sparse dall'alto in basso: una ogni tre circa, piu' uno al bivacco di partenza; mai quella della botola o la tana del boss (0.51).
static func find(g: CaveGen, lair := -1) -> Array:
	var big := g.inner().filter(func(i): return i != lair and g.halls[i].r >= Bal.SHOP_LEAST)
	big.sort_custom(func(a, b): return g.halls[a].r > g.halls[b].r)
	var want := clampi(ceili(g.halls.size() * Bal.SHOPS.x), int(Bal.SHOPS.y), int(Bal.SHOPS.z))
	var wide := big.filter(func(i): return g.halls[i].r >= Bal.SHOP_HALL)
	if wide.size() < want: wide = big.slice(0, want)
	wide.sort()
	var out := []
	var used := {}
	for k in g.tops.size():      # uno a ogni entrata: da qualunque rifugio si arrivi, lo si trova
		var first := at_camp(g, k)
		if first == Critters.NONE: continue
		var to: Vector3 = g.rests[k].pos - first
		out.append({"pos": first, "yaw": atan2(-to.x, -to.z), "hall": k})
		want += 1
	var parts := want - out.size()
	for c in parts:      # un tratto della discesa per ciascuno, e li' la sala piu' larga in cui c'e' posto
		var part := wide.slice(c * wide.size() / parts, (c + 1) * wide.size() / parts)
		part.sort_custom(func(a, b): return g.halls[a].r > g.halls[b].r)
		for i: int in part:
			used[i] = true
			if _add(g, i, out): break
	for i: int in big:      # dove non c'era posto si prova con le altre, sempre dalla piu' grande
		if out.size() >= want: break
		if not used.has(i): _add(g, i, out)
	for i: int in big:      # caverne piccole: si guarda piu' fitto prima di rinunciare
		if out.size() >= want: break
		if not out.any(func(s): return s.hall == i): _add(g, i, out, 360)
	return out

static func _add(g: CaveGen, i: int, out: Array, tries := 96) -> bool:
	var p := place(g, i, tries)
	if p == Critters.NONE: return false
	var to: Vector3 = g.halls[i].pos - p
	out.append({"pos": p, "yaw": atan2(-to.x, -to.z), "hall": i})
	return true

## Al bivacco di partenza c'e' sempre (richiesta del committente): vicino al fuoco, dove il terreno intorno e' piu' tranquillo.
static func at_camp(g: CaveGen, n := 0) -> Vector3:
	var c: Vector3 = g.rests[n].pos
	var top := g.tops[n]
	var side := g.camp_side(n)
	var off := [c, g.drop(top + side * 6.2 + Vector3.UP * 2.0)]
	var mule := Critters.mule_spot(g, n)
	if mule != Critters.NONE: off.append(mule)
	var pits := g.hides.filter(func(h): return h.solid < 0 and h.hall == n)
	var ways := g._through(g.halls[n], n)
	var up := g.gate_of(true, n)
	if not up.is_empty(): ways.append(PackedVector3Array([top + Vector3.UP * 1.5, up.door + Vector3.UP * 1.5]))
	var best := Critters.NONE
	var score := 1e9
	for k in 144:
		var q := c + Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 24.0) * (2.8 + k / 24 * 0.8)
		var p := Critters.floor_at(g, g.drop(q + Vector3.UP * 1.5, 6.0))
		if p == Critters.NONE or absf(p.y - c.y) > 1.2 or g.water_at(p).x > 0.0 or g.sdf(p + Vector3.UP * 1.3) > -0.9: continue
		if off.any(func(o): return o.distance_to(p) < 2.6) or p.distance_to(top) < 3.2 or g._way_off(p + Vector3.UP * 1.5, ways) < 1.9: continue
		var s := rough(g, p) * 4.0 + p.distance_to(c) * 0.1
		if pits.any(func(h): return Vector2(h.pos.x - p.x, h.pos.z - p.z).length() < h.r * 1.3 + 2.5): s += 6.0
		if s < score: score = s; best = p
	return best

## In piano, fuori dai passaggi e lontano da crateri, buchi e strapiombi. Le spalle verso la parete, la merce verso la sala.
static func place(g: CaveGen, i: int, tries := 96) -> Vector3:
	var H: Dictionary = g.halls[i]
	var ways := g._through(H, i)
	var off := g._posts()
	for r in g.rests: off.append(r.pos)
	for c in g.caches: off.append(c.pos)
	off.append_array(g.braziers)
	off.append_array(g.heaps)
	for c in g.coves: off.append_array(c.mouths)      # non davanti a un'insenatura
	var pits := g.hides.filter(func(h): return h.solid < 0 and h.hall == i)
	var best := Critters.NONE
	var score := 1e9
	var found := 0
	for k in tries:
		var q: Vector3 = H.pos + Vector3.FORWARD.rotated(Vector3.UP, k * 2.399 + H.h) * H.r * (0.75 - 0.5 * k / tries)
		q.y = g._floor_at(H, q) + 1.5
		if g._way_off(q, ways) < 3.2 or g.sdf(q) > -0.9: continue
		var p := Critters.floor_at(g, g.drop(q, 6.0))
		if p == Critters.NONE or g.water_at(p).x > 0.0 or g.sdf(p + Vector3.UP * 1.3) > -0.9: continue
		var near := false
		for o in off: near = near or o.distance_to(p) < 3.0
		if near or pits.any(func(h): return Vector2(h.pos.x - p.x, h.pos.z - p.z).length() < h.r * 1.3 + 3.0): continue
		var t := rough(g, p)
		if t > 0.9: continue
		found += 1
		if t < score: score = t; best = p
		if found >= 5: break
	return best

## Quanto e' accidentato intorno: gradini vicini, e qualunque vuoto entro sei metri. Sopra 0.9 non e' posto da banco.
static func rough(g: CaveGen, p: Vector3) -> float:
	var worst := 0.0
	for r: float in [0.8, 1.6, 3.0, 4.5, 6.0]:
		var n := 12 if r < 3.0 else 24
		for a in n:
			var q := p + Vector3.FORWARD.rotated(Vector3.UP, a * TAU / n) * r + Vector3.UP * (1.0 + r * 0.15)
			if g.sdf(q) > -0.2: continue      # roccia: da quel lato non si cade
			var dy := p.y - g.drop(q, 4.0 + r).y
			worst = maxf(worst, absf(dy) / 0.65 if r < 1.0 else dy / (0.7 + r * 0.25))
			if worst > 0.9: return worst
	return worst

## Un telo steso con la merce e lui dietro. Niente urti: anche volendo non puo' chiudere un passaggio.
func _stand(s: Dictionary) -> void:
	var n := Node3D.new()
	n.position = s.pos
	n.rotation.y = s.yaw
	add_child(n)
	var man := Body.make(KIN, CLOTH)
	# Body.make applica gia la scala della razza.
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
