class_name CaveGen
extends RefCounted
## Genera un livello intero dal solo seed: stesso seed = stessa caverna su ogni PC.
## La forma e' un campo di distanza (SDF): d < 0 = aria, d > 0 = roccia.

const CELL := 16.0

var seed_v := 0
var level := 1
var size := 1.0                        ## lunghezza del livello, vedi Bal.SIZES
var depth := 0.0
var start_pos := Vector3.ZERO          ## l'entrata da cui si arriva: una di tops, vedi enter()
var exit_pos := Vector3.ZERO           ## il rifugio piu' vicino a quell'entrata
## Una caverna e' un chilometro di discesa: in fondo ha piu' rifugi a quote diverse, e quella sotto comincia da quegli stessi punti.
## Le vie quindi non si riuniscono mai in una sola. Entrate e rifugi hanno lo stesso numero d'ordine (gates[].n).
var tops := PackedVector3Array()       ## pavimento davanti a ogni entrata; halls[k] e' la sua sala
var fins := PackedVector3Array()       ## lo stesso per i rifugi in fondo; halls[fin0() + k]
var away := PackedVector3Array()       ## per ogni entrata, da che parte si va: primo punto della sua discesa
var _plan_up := []                     ## [Vector3]: pianta e scarto di quota (y) delle entrate e dei rifugi
var _plan_down := []
var halls: Array[Dictionary] = []      ## nodi: {pos, floor, r, band, lake, h, ports}
var rooms: Array[Dictionary] = []      ## sale lungo le gallerie: {pos, floor, r, link}
var links: Array[Dictionary] = []      ## archi: {a, b, kind, safe, hidden, pts, climb}
var path := PackedVector3Array()       ## la via sicura piu' corta dal bivacco alla botola
var heaps := PackedVector3Array()      ## cumuli di rifiuti che coprono un passaggio
var lakes: Array[Dictionary] = []      ## {pos (superficie), r, fall}
var falls := []                        ## cascate dei fiumi: [dietro l'orlo, orlo, fondo]
var rivers: Array[Dictionary] = []     ## {pts, w, push}
var _iw := {}
var caches: Array[Dictionary] = []     ## {pos, kind, items, loot}
var braziers := PackedVector3Array()
var vaults: Array[Dictionary] = []      ## porte sigillate dei villaggi, vedi Borghi._segreti
var traps: Array[Dictionary] = []
var rests: Array[Dictionary] = []      ## {pos, kind, yaw}: sedie in cerchio o panchina
var hides: Array[Dictionary] = []      ## rocce, crateri e buchi dietro cui nascondersi: {pos, r, hall}
var _spots := PackedVector3Array()

var _pa := PackedVector3Array()
var _ab := PackedVector3Array()
var _il := PackedFloat32Array()
var _ra := PackedFloat32Array()
var _rb := PackedFloat32Array()
var _fl := PackedFloat32Array()   # altezza pavimento (frazione di r), 0 = nessuno
var _te := PackedFloat32Array()   # altezza gradoni, 0 = liscio
var _sc := PackedVector3Array()   # solidi (cenge, ponti, colonne)
var _sr := PackedVector3Array()
var _sy := PackedVector2Array()
var _ip := {}
## Solo per fornitori esterni della geometria. La spedizione classica lascia 0.
var passo_continuo := 0.0
func _campo_esterno() -> bool:
	return false
var _is := {}
var _none := PackedInt32Array()

var _n1 := FastNoiseLite.new()
var _n2 := FastNoiseLite.new()
var _n3 := FastNoiseLite.new()
var _rng := RandomNumberGenerator.new()
var _biomes := [0, 1, 2]

const BIOME_NAME := ["Gole d'ocra", "Budella di basalto", "Marmo gelido", "Pietra viva"]
const BIOME_COL := [Color(0.55, 0.40, 0.26), Color(0.22, 0.29, 0.26), Color(0.24, 0.49, 0.50), Color(0.42, 0.21, 0.18)]

const Insenature := preload("res://scripts/insenature.gd")
var coves: Array[Dictionary] = []      ## insenature, vedi insenature.gd: fuori dai cubi della roccia, hanno una mesh loro
var _ki := {}                          ## cella -> [[insenatura, primo tratto, ultimo tratto]]
var _ci := {}
var corsie: Array[Dictionary] = []
var borghi: Array[Dictionary] = []
## Stanze che uniscono questa caverna a quella sopra e a quella sotto (passaggio.gd).
var gates: Array[Dictionary] = []
var _gi := {}
var scavi: Array[Dictionary] = [] # indici negativi in _ip, solo a generazione base terminata

# Parametri di spedizione. Con la forma classica i nuovi sorteggi non consumano l'RNG originale.
var variety := 1
var high_ports := false
var blind_paths := false
var ends: Array[Dictionary] = []
var shelters := PackedVector3Array()
var _floor_ports := {}
var _roof_ports := {}
var _form := RandomNumberGenerator.new()
var _stretch := 1.0
var _width := 1.0
const Settori = preload("res://scripts/settori.gd")
var _settori: Settori

func _factor(x: float) -> float:
	if variety == 1: return 1.0
	if x < 0.36: return lerpf(0.62, 1.0, x / 0.36)
	return 1.0 + (variety - 1) * pow((x - 0.36) / 0.64, 3.35)

func _shape_halls() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = hash([seed_v, level, "forme"])
	for i in inner():
		var h := halls[i]
		if h.get("fisso",false): continue
		var y: float = h.pos.y
		var r: float = h.r
		var trial: float = r * _factor(g.randf())
		h.pos.y += g.randf_range(-6., 6.) * (variety - 1)
		var upper := INF
		for j in halls.size():
			if i == j: continue
			var other := halls[j]
			var d: float = h.pos.distance_to(other.pos) - 16.
			upper = minf(upper, d / 1.45 - other.r)
		if upper < 9.:
			h.pos.y = y
			continue
		h.r = clampf(trial, 9., upper)
		h.floor = h.pos.y - h.r * 0.42

func _spacing(g: RandomNumberGenerator) -> float:
	var dist := g.randf_range(Bal.TUNNEL.x, Bal.TUNNEL.y)
	return dist if variety == 1 else dist * _factor(g.randf())

# Un pozzo nel pavimento lascia libero il tragitto diretto fra gli imbocchi sicuri.
func _open_floor(i: int, p: Vector3) -> bool:
	var ways := PackedVector3Array()
	for l in links:
		if not l.safe: continue
		if l.a == i: ways.append(l.pts[0])
		if l.b == i: ways.append(l.pts[-1])
	for x in ways.size():
		if ways[x].distance_to(p) < 6.: return false
		for y in range(x):
			if Geometry3D.get_closest_point_to_segment(p, ways[x], ways[y]).distance_to(p) < 5.5: return false
	return true

# Le percentuali sono pesi di proposta. Dopo i tentativi incompatibili si riprova di lato.
func _mouths(c: Dictionary, ia: int, ib: int, da: Vector3, db: Vector3, tries: int) -> void:
	if tries >= 17: return
	var a := halls[ia]
	var b := halls[ib]
	var g := RandomNumberGenerator.new()
	g.seed = hash([seed_v,level,ia,ib,"bocche",tries])
	var roll := g.randf()
	var fall: float = a.floor - b.pos.y
	var down: bool = roll < .15 and ia >= tops.size() and not a.lake and a.r >= 12. and not _floor_ports.has(ia)
	# I pozzi si possono presentare in coppia, oppure avere un solo imbocco verticale.
	var roof: bool = ((roll >= .15 and roll < .35) or (down and g.randf() < .6)) and ib < fin0() and not _roof_ports.has(ib)
	var u: Vector3 = Vector3(a.pos.x,a.floor+1.35,a.pos.z) + da * a.r * g.randf_range(.12,.26)
	var y1: float = a.pos.y - 1.41*a.r - 7.
	var y2: float = b.pos.y + 1.41*b.r + 7.
	if down and (y1 < b.floor + 12. or not _open_floor(ia,u)): down = false
	if roof and ((y1 if down else a.floor) < y2+6. or fall < 25.): roof = false
	if down:
		c.a0 = u
		c.a1 = Vector3(u.x,y1,u.z)
		c.inlet = "pavimento"
	if roof:
		var v: Vector3 = b.pos + db*b.r*g.randf_range(.03,.24)
		c.b0 = v + Vector3.UP*b.r*.58
		c.b1 = Vector3(v.x,y2,v.z)
		c.outlet = "volta"
	if down or roof: return
	if roll >= .65 or roll < .35: return
	var incoming := (g.randf() < .5 or ia < tops.size()) and ib < fin0()
	if not incoming and ia < tops.size(): return
	var hall := b if incoming else a
	var tilt := roll >= .55
	var d: float = minf(hall.r*.72,g.randf_range(5.5,15.0))
	var rise := Vector3.UP*d
	var outer := rise + Vector3.UP * minf(7.,hall.r*.28) if tilt else rise
	var tag := "obliquo" if tilt else "parete"
	if incoming:
		c.b0 += rise
		c.b1 += outer
		c.outlet = tag
	else:
		c.a0 += rise
		c.a1 += outer
		c.inlet = tag

func sheltered(p: Vector3) -> bool:
	for center in shelters:
		if p.distance_squared_to(center) < 144.: return true
	return false

# Scavati per ultimi. Nessuna destinazione fittizia nel grafo della via sicura.
# Proiezioni sotto gli imbocchi alti: niente facciate o colonne dove atterra chi scende.
var _walk_space: Array[Dictionary] = []
var _reserved := {}
func _protect(pts: PackedVector3Array) -> void:
	for i in range(1,pts.size()):
		var grid := {}
		_insert(grid,0,AABB(pts[i-1],Vector3.ZERO).expand(pts[i]).grow(10.))
		for key in grid:
			if not _reserved.has(key): _reserved[key]=[]
			_reserved[key].append([pts[i-1],pts[i]])

func near_opening(p: Vector3) -> bool:
	if gate_near(p, 2.5): return true
	for seg in _reserved.get(cell(p),[]):
		if Geometry3D.get_closest_point_to_segment(p,seg[0],seg[1]).distance_squared_to(p)<81.: return true
	return false

func _reserve_landings() -> void:
	_walk_space.assign(links)
	_walk_space.append_array(ends)
	for end in ends: _protect(end.pts)
	if not high_ports: return
	for l in links:
		for start in [true,false]:
			if l.get("inlet" if start else "outlet","") not in ["parete","obliquo","volta","pavimento"]: continue
			var h := halls[l.a if start else l.b]
			var u: Vector3 = l.pts[0 if start else -1]
			var v: Vector3 = l.pts[1 if start else -2]
			var y: float = h.floor + 1.4
			var low := Vector3(u.x,y,u.z)
			_protect(PackedVector3Array([v,u,low,Vector3(v.x,y,v.z)]))
			if low.distance_to(u)>.1: _walk_space.append({"pts":PackedVector3Array([u,low])})
			if _flat(v-u).length() < 1.: continue
			_walk_space.append({"pts":PackedVector3Array([low,Vector3(v.x,y,v.z)])})


func _blind_alleys() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = hash([seed_v,level,"ritorno"])
	var index := {}
	for j in _pa.size():
		var bb := AABB(_pa[j],Vector3.ZERO).expand(_pa[j]+_ab[j]).grow(maxf(_ra[j],_rb[j])*1.3+2.)
		_insert(index,j,bb)
	var kinds := ["pozza", "riparo", "scorta", "vuoto"]
	for i in range(kinds.size()-1,0,-1):
		var j := g.randi_range(0,i)
		var tmp: String = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = tmp
	for i in inner():
		if ends.size() >= 4 and g.randf() > .68: continue
		var h := halls[i]
		for t in 14:
			var a := g.randf_range(0, TAU)
			var free := true
			for angle in h.ports:
				if absf(angle_difference(angle,a)) < .48: free = false; break
			if not free: continue
			var kind: String = kinds[ends.size() % 4] if ends.size()<4 else kinds[g.randi_range(0,3)]
			if _blind_cut(i,a,kind,g,index): break

func _blind_cut(i: int, angle: float, kind: String, g: RandomNumberGenerator, index: Dictionary) -> bool:
	var h := halls[i]
	var p: Vector3 = Vector3(h.pos.x,h.floor+1.35,h.pos.z) + _dir(angle)*h.r*.67
	var path_pts := PackedVector3Array([p])
	var pr := []
	var a := angle
	var first := _pa.size()
	for k in g.randi_range(3,6):
		var span: float = g.randf_range(9.,17.) + (h.r*.87 if k==0 else 0.)
		var q: Vector3 = p + _dir(a)*span
		if k>0: q.y += span*g.randf_range(-.18,.16)
		pr.append([p,q,2.7,2.7,.5,0.])
		path_pts.append(q)
		p = q
		a = angle + g.randf_range(-.72,.72)
	var r := g.randf_range(5.8,8.2)
	var e := p + _dir(a)*r*.8
	e.y += r*.42 - 1.35
	pr.append([p+Vector3.UP*(r*.42-1.35),e,r,r,.42,0.])
	if _hits(pr,i,i,0)>0: return false
	# I cunicoli e le nicchie non sempre sono in _busy. Controlla la capsula completa.
	for q in pr:
		var cells := {}
		_insert(cells,0,AABB(q[0],Vector3.ZERO).expand(q[1]).grow(q[2]*1.3+1.))
		var seen := {}
		for key in cells:
			for idx in index.get(key,[]): seen[idx]=true
		for j in seen:
			var pair := Geometry3D.get_closest_points_between_segments(q[0],q[1],_pa[j],_pa[j]+_ab[j])
			if q==pr[0] and pair[0].distance_to(h.pos) < h.r*1.35: continue
			if pair[0].distance_to(pair[1]) < 1.25*(q[2]+maxf(_ra[j],_rb[j]))+2.: return false
	for q in pr:
		_insert(index,_pa.size(),AABB(q[0],Vector3.ZERO).expand(q[1]).grow(q[2]*1.3+2.))
		_prim(q[0],q[1],q[2],q[3],q[4],q[5])
		var steps := ceili(q[0].distance_to(q[1])/5.)
		for n in steps+1: _occupy(q[0].lerp(q[1],float(n)/steps),q[2]*1.3)
	h.ports.append(angle)
	path_pts.append(e)
	ends.append({"hall":i,"kind":kind,"pos":e,"pts":path_pts,"first":first})
	match kind:
		"scorta": _cache(e,true)
		"riparo": shelters.append(e)
		"pozza":
			var water := e - Vector3.UP*(r*.42+.32)
			var bed := water - Vector3.UP*.15
			_prim(bed,bed+_dir(a)*.25,3.,3.,.46)
			lakes.append({"pos":water,"r":3.35,"fall":PackedVector3Array(),"pool":true})
	return true


func _init(p_seed: int, p_level: int, p_size := 1.0, dens := Bal.BORGHI, limite := Bal.BORGHI_MAX, form := Bal.CAVE_FORM, settori := Bal.SETTORI) -> void:
	if settori > 0: _settori = Settori.new()
	variety = clampi(form.x,1,5)
	high_ports = form.y > 0
	blind_paths = form.z > 0
	size = p_size
	seed_v = p_seed
	level = p_level
	_rng.seed = hash([p_seed, p_level])
	_n1.seed = _rng.randi() & 0xffffff
	_n1.frequency = 0.045
	_n1.fractal_octaves = 2
	_n2.seed = _n1.seed + 7
	_n2.frequency = 0.15
	_n2.fractal_octaves = 1
	_n3.seed = _n1.seed + 13
	_n3.frequency = 0.03
	_n3.fractal_octaves = 1
	var b := [0, 1, 2, 3]
	for i in range(3, 0, -1):
		var j := _rng.randi_range(0, i)
		var t: int = b[i]; b[i] = b[j]; b[j] = t
	if level == 1 and b[0] == 3:
		b[0] = b[3]; b[3] = 3
	_biomes = b.slice(0, 3)
	if _campo_esterno(): return
	_layout()
	_springs()
	_build_index()
	if _settori: _settori.apri_bordi(self)
	_clear_passages()
	_open_ways()
	_fill_lakes()
	_index_water()
	_busy.clear()
	for c in caches:
		c.pos = drop(c.pos, 14.0)
	for i in braziers.size():
		braziers[i] = drop(braziers[i], 16.0)
	for i in heaps.size():
		heaps[i] = drop(heaps[i], 8.0)
	for k in tops.size():      # un bivacco davanti a ogni entrata: rests[k]
		tops[k] = drop(tops[k], 20.0)
		var side := camp_side(k)
		rests.append({"pos": drop(tops[k] + side * 2.6 + Vector3.UP * 1.5), "kind": 0, "yaw": atan2(side.x, side.z)})
	start_pos = tops[0]
	# pochi ristori, ben distanziati lungo la discesa
	var want := maxi(1, roundi(_rng.randi_range(Bal.REST_PER_LEVEL.x, Bal.REST_PER_LEVEL.y) * size))
	for i in want:
		var y := -depth * (i + _rng.randf_range(0.35, 0.95)) / want
		var best := _spots[0]
		for s in _spots:
			if absf(s.y - y) < absf(best.y - y): best = s
		best = drop(best, 14.0)
		if best.distance_to(rests[-1].pos) > 60.0:
			rests.append({"pos": best, "kind": _rng.randi_range(0, 1), "yaw": _rng.randf() * TAU})
	for k in fins.size(): fins[k] = drop(fins[k], 30.0)
	if level > 1:
		for k in tops.size(): Passaggio.dig(self, true, k)
	for k in fins.size(): Passaggio.dig(self, false, k)
	enter(0)
	var old := _sc.size()
	_rubble()
	_open_ways(old)
	_folds()
	_mark_trail()
	_homes()
	_statues()
	_ways.clear()
	_scatter()
	if limite != 0 and (dens.x > 0 or dens.y > 0):
		preload("res://scripts/borghi.gd").new().genera(self, dens, limite)
	Insenature.dig(self)
	flow = Hydrology.new(self)
	_boulders()
	_reserved.clear()
	_walk_space.clear()

const Hydrology = preload("res://scripts/hydrology.gd")
var flow: Hydrology

## Case e gruppi di case (vedi Homes): contro le pareti di hall e sale, e dentro le rientranze scavate apposta.
## Come le statue non toccano mai le vie; per nemici e sguardi i muri sono roccia, la mesh della caverna non li vede.
var homes: Array[Dictionary] = []
var _hi := {}
var recesses: Array[Dictionary] = []      ## {pos: soglia sul pavimento, d: verso l'interno, n: celle affiancate, r}

func home_near(p: Vector3, m: float) -> bool:
	for i: int in _hi.get(cell(p), _none):
		if Homes.inside(homes[i], p, m, 3.0): return true
	return false

## Rientranze a livello del pavimento, nelle sale e lungo le gallerie. Alcune restano vuote.
func _recesses() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = hash([seed_v, level, "rientranze"])
	var all: Array[Dictionary] = halls + rooms
	var from := []      # [punto sul pavimento, verso, quanto dista la parete, vie da non toccare, sala]
	for i in range(tops.size(), all.size()):
		var X := all[i]
		if X.lake or X.r < 5.5: continue
		for t in (2 if i < halls.size() else 1):
			if g.randf() > (Bal.RECESS.x if i < halls.size() else Bal.RECESS.y): continue
			var ways := _through(X, i)
			var low: float = (X.pos.y - X.floor) / X.r
			for k in 8:
				var d := _dir(g.randf() * TAU)
				var hz: float = X.r * sqrt(maxf(0.2, 1.0 - low * low))
				var p: Vector3 = X.pos + d * hz
				p.y = _floor_at(X, p) + (g.randf_range(1.2, 3.4) if g.randf() < 0.45 else 0.0)      # rialzate: ci si arriva coi gradini
				if _recess(p, d, hz, 2 if g.randf() < 0.45 else 1, ways, X): break
	for l in links:
		if l.kind != "galleria" or l.get("settore","") in ["risalita","verticale"]: continue
		var pts: PackedVector3Array = l.pts
		for i in range(3, pts.size() - 3, 5):
			if g.randf() > Bal.RECESS.z: continue
			var v := pts[i + 1] - pts[i - 1]
			var flat := _flat(v).length()
			if flat < 3.0 or absf(v.y) > flat * 0.22: continue
			var d := Vector3(-v.z, 0, v.x) / flat * (1.0 if g.randf() < 0.5 else -1.0)
			var p := pts[i] + d * 2.7
			p.y = pts[i].y - 1.45
			if not _recess(p, d, 2.7, 1, [pts], {"pos": pts[i], "r": 4.0}):
				p = pts[i] - d * 2.7
				p.y = pts[i].y - 1.45
				_recess(p, -d, 2.7, 1, [pts], {"pos": pts[i], "r": 4.0})

func _recess(p: Vector3, d: Vector3, hz: float, n: int, ways: Array, X: Dictionary) -> bool:
	var r := 3.4
	var side := Vector3(-d.z, 0, d.x)
	var mid := p + Vector3.UP * r * 0.42
	for e: float in ([0.0] if n == 1 else [-1.7, 1.7]):
		var c := mid + d * 5.6 + side * e
		if not _free(c, r * 1.3 + 1.5, [X]) or _way_off(c, ways) < r * 1.3 + 2.6: return false
	for e: float in ([0.0] if n == 1 else [-1.7, 1.7]):
		_prim(mid - d * minf(hz * 0.4, 3.0) + side * e, mid + d * 6.0 + side * e, r, r, 0.42)
		_occupy(mid + d * 5.2 + side * e, r * 1.3, -1)
	recesses.append({"pos": p, "d": d, "n": n, "r": r})
	return true

func _homes() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = hash([seed_v, level, "case"])
	var keep := _posts()
	for c in caches: keep.append(c.pos)
	for r in rests: keep.append(r.pos)
	keep.append_array(braziers)
	keep.append_array(heaps)
	for n in niches: keep.append(n.lip)
	for end in ends: keep.append_array(end.pts)
	for k in marks:
		for m in marks[k]: keep.append(m[0])
	for R in recesses:
		if g.randf() > Bal.HOMES.z: continue
		var ctx := _home_ctx(R.pos, 16.0, keep)
		var done := false
		for n in range(R.n, 0, -1):
			var P := Homes.plan(g, n, 1, true)
			var side := Vector3(-R.d.z, 0, R.d.x)
			for t in 13:      # il piu' in fondo possibile: la facciata resta incassata
				var yaw := atan2(-R.d.x, -R.d.z)
				var o: Vector3 = R.pos + R.d * (3.6 - t * 0.35)
				for e: float in [0.0, 0.4, -0.4]:
					if _home_fits(P, o + side * e, yaw, ctx, 1.4): done = true; break
				if done: break
			if done: break
	var wide: Array[Dictionary] = halls + rooms
	for hi in range(1, wide.size()):
		var X: Dictionary = wide[hi]
		var hall := hi < halls.size()
		if X.r < 6.5 or g.randf() > (Bal.HOMES.x if hall else Bal.HOMES.y): continue
		var ctx := _home_ctx(X.pos, X.r * 1.8 + 12.0, keep)
		var sizes: Array = [[4, 2], [3, 2], [3, 1], [2, 2], [2, 1], [1, 1]] if hall else [[2, 2], [2, 1], [1, 1]]
		var left := g.randi_range(1, 2) if hall else 1
		# i posti lungo il bordo si cercano una volta sola: [punto sul pavimento, verso della parete, quanto dista]
		var edge := []
		for t in (26 if hall else 10):
			var d := _dir(g.randf() * TAU)
			var from: Vector3 = X.pos + Vector3(-d.z, 0, d.x) * X.r * g.randf_range(-0.5, 0.5)
			if bare(from) > -1.0: continue
			var y := _down(from, 34.0)
			if y < 0.0: continue
			from += Vector3.DOWN * (y - 1.6)
			var wall := march(from, d, X.r * 2.0)
			if wall > Homes.M + 1.0: edge.append([from, d, wall])
		for i in range(g.randi_range(0, 1), sizes.size()):
			if left <= 0: break
			for turn in (2 if hall and sizes[i][0] > 1 else 1):      # prima si prova col secondo piano
				for E: Array in edge:
					if left <= 0: break
					var depth_: float = sizes[i][1] * Homes.M
					if E[2] < depth_ + 1.0: continue
					var P := Homes.plan(g, sizes[i][0], sizes[i][1])
					if turn == 0 and hall and sizes[i][0] > 1 and P.stair == 0: continue
					var yaw := atan2(-E[1].x, -E[1].z) + g.randf_range(-0.2, 0.2)
					for k in 4:
						var o: Vector3 = E[0] + E[1] * (E[2] - depth_ - 0.1 - k * 0.6)
						var y := _down(o, 6.0)
						if y < 0.0: continue
						if _home_fits(P, o + Vector3.DOWN * y, yaw, ctx, 2.4, turn == 0 and hall and sizes[i][0] > 1):
							left -= 1
							break

	_fronts(g, keep)

## Facciate scolpite nelle pareti di hall e sale alte: gruppi di fatture diverse, sparse a piu' altezze.
func _fronts(g: RandomNumberGenerator, keep: PackedVector3Array) -> void:
	var wide: Array[Dictionary] = halls + rooms
	for hi in range(1, wide.size()):
		var X: Dictionary = wide[hi]
		var hall := hi < halls.size()
		if X.r < 7.5 or g.randf() > (Bal.FRONTS.x if hall else Bal.FRONTS.y): continue
		var ctx := _home_ctx(X.pos, X.r * 1.6 + 6.0, keep)
		var way := g.randf() * TAU      # stanno vicine, come in una necropoli
		var left := g.randi_range(4, 9) if hall else g.randi_range(2, 4)
		var styles: Array = Homes.STYLES[epoch(X.pos.y)]
		var temple: bool = hall and styles[0] == "tempio"      # uno grande a testa
		for t in left * 6:
			if left <= 0: break
			var style := "tempio" if temple else str(styles[g.randi() % styles.size()])
			var P := Homes.front(g, style)
			var d := _dir(way + g.randfn(0.0, 0.42))
			var from: Vector3 = X.pos + Vector3.UP * (lerpf(X.floor, X.pos.y + X.r * 0.5, g.randf()) + 0.6 - X.pos.y)
			if t > left * 3: temple = false
			if _front_fits(P, from, d, X.r * 2.0, ctx):
				left -= 1
				if style == "tempio": temple = false

func _front_fits(P: Dictionary, from: Vector3, d: Vector3, far: float, ctx: Array) -> bool:
	if bare(from) > -1.0: return false
	var l := march(from, d, far)
	if l < 3.0: return false
	var hit := from + d * l
	if near_opening(hit): return false
	var nn := normal(hit, 1.2)
	if absf(nn.y) > 0.55: return false
	var out := _flat(nn).normalized()
	var b := Basis(Vector3.UP, atan2(out.x, out.z))
	# quanto dista la roccia dietro ai quattro angoli e al centro: la facciata sta appena fuori dal punto piu' vicino
	var near := 9.0
	var last := 0.0
	for x: float in [-0.5, 0.0, 0.5]:
		for y: float in [0.05, 0.5, 0.95]:
			var q := hit + b * Vector3(x * P.w, (y - 0.5) * P.h, 2.4)
			if bare(q) > -0.3: return false
			var m := march(q, -out, 5.5)
			if m < 0.0: return false
			near = minf(near, m)
			last = maxf(last, m)
	if last - near > 1.9: return false
	# dietro serve roccia vera: la facciata chiude una nicchia scavata per lei
	for x: float in [-0.35, 0.0, 0.35]:
		for y: float in [-0.3, 0.3]:
			for z: float in [2.6, 4.2]:
				if bare(hit + out * (2.4 - last) + b * Vector3(x * P.w, y * P.h, -z)) < 0.3: return false
	# a filo della roccia, o un po' inghiottita
	var pos: Vector3 = hit + out * (2.4 - near + 0.1 - (P.seed as int) % 5 * 0.09) - Vector3.UP * P.h * 0.5
	var inv := b.inverse()
	var a: Rect2 = P.rect
	for s: Vector3 in ctx[0]:
		var q: Vector3 = inv * (s - pos)
		if q.y > -3.0 and q.y < P.h + 1.5 and a.grow(1.9).has_point(Vector2(q.x, q.z)): return false
	for k: Vector3 in ctx[1]:
		var q: Vector3 = inv * (k - pos)
		if q.y > -2.5 and q.y < P.h + 1.0 and a.grow(1.2).has_point(Vector2(q.x, q.z)): return false
	var mid: Vector3 = pos + Vector3.UP * P.h * 0.5
	var r := maxf(P.w, P.h) * 0.5
	for h in homes:
		if h.mid.distance_to(mid) < (h.r + r) * (0.95 if h.has("style") else 1.0) + 0.4: return false
	var tall: float = P.h * (0.70 if P.style == "tempio" else 0.86)
	var rows := 2 if tall > 3.4 else 1
	var rr := minf(tall / rows * 0.5 + 0.15 * (rows - 1), P.w * 0.5) * 0.98
	for i in rows:
		var half := maxf(0.0, P.w * 0.5 - rr - 0.1)
		var c := pos + b * Vector3(0, tall * (i + 0.5) / rows + 0.1, -0.95)
		_prim(c - b.x * half, c + b.x * half, rr, rr)
		_insert(_ip, _pa.size() - 1, AABB(c - b.x * half, Vector3.ZERO).expand(c + b.x * half).grow(rr * 1.4 + 3.5))
	P.pos = pos
	P.epoch = epoch(pos.y)
	P.inv = inv
	P.mid = mid
	P.r = r
	homes.append(P)
	var ex := Vector3.ONE * (r + 4.0)
	_insert(_hi, homes.size() - 1, AABB(mid - ex, ex * 2.0))
	return true

## Quanto dista il pavimento sotto un punto, a passi lunghi finche' c'e' aria; -1 se non c'e'.
func _down(p: Vector3, far: float) -> float:
	var y := 0.0
	while y < far:
		var s := bare(p + Vector3.DOWN * y)
		if s > -0.03: return y
		y += clampf(-s * 0.7, 0.08, 3.0)
	return -1.0

## Tratti di via e punti da rispettare attorno a un posto. Le vie si ordinano una volta sola per caselle da 32 m.
var _ways := {}
func _home_ctx(c: Vector3, m: float, keep: PackedVector3Array) -> Array:
	if _ways.is_empty():
		for l in _walk_space:
			var pts: PackedVector3Array = l.pts
			for i in range(1, pts.size()):
				var bb := AABB(pts[i - 1], Vector3.ZERO).expand(pts[i])
				var a := Vector3i((bb.position / 32.0).floor())
				var e := Vector3i((bb.end / 32.0).floor())
				for x in range(a.x, e.x + 1):
					for y in range(a.y, e.y + 1):
						for z in range(a.z, e.z + 1):
							var k := Vector3i(x, y, z)
							if not _ways.has(k): _ways[k] = []
							_ways[k].append([pts[i - 1], pts[i]])
		for p in keep:
			var k := Vector3i((p / 32.0).floor())
			if not _ways.has(k): _ways[k] = []
			_ways[k].append(p)
	var segs := PackedVector3Array()
	var near := PackedVector3Array()
	var r := m + 12.0
	var a := Vector3i(((c - Vector3.ONE * r) / 32.0).floor())
	var e := Vector3i(((c + Vector3.ONE * r) / 32.0).floor())
	for x in range(a.x, e.x + 1):
		for y in range(a.y, e.y + 1):
			for z in range(a.z, e.z + 1):
				for s in _ways.get(Vector3i(x, y, z), []):
					if s is Vector3: near.append(s)
					elif Geometry3D.get_closest_point_to_segment(c, s[0], s[1]).distance_to(c) < r:
						var n := ceili((s[1] - s[0]).length() / 0.9)
						for i in n + 1: segs.append((s[0] as Vector3).lerp(s[1], float(i) / n))
	return [segs, near]

## Libera lo spazio sopra una scalinata: la roccia che spunta fra gli scalini fermava chi sale. Il fondo segue la rampa,
## poco sotto, fino al terreno (deep = quanto sta sotto la cima) e li' resta piano: niente fossa al piede.
func _clear_stair(top: Vector3, b: Basis, w: float, deep: float) -> void:
	if deep < 0.05: return
	var run := deep / Homes.RISE * Homes.RUN
	var len := run + 1.4
	var half := Vector3(w, (deep + 3.4) * 0.5, len * 0.5)
	var o := top + b * Vector3(0, 0, len * 0.5) + Vector3.UP * (half.y - deep - 0.3)
	# y del fondo, misurata dalla base dello scavo: dalla soglia scende in linea retta fino al piede
	scavi.append({"o": o, "inv": b.transposed(), "half": half, "rough": 0.2, "scala": true, "via": Vector4(-half.z, run, deep, -deep)})
	var e := b.x.abs() * half.x + Vector3.UP * half.y + b.z.abs() * half.z
	_insert(_ip, -scavi.size(), AABB(o - e, e * 2.0).grow(4.0))

func _stair_fits(P: Dictionary, pos: Vector3, b: Basis, drop_: float) -> bool:
	var top := Homes.stair_top(P)
	var foot := top + Vector3(0, -Homes.H - drop_, (Homes.H + drop_) / Homes.RISE * Homes.RUN)
	# al piede c'e' gia' posto e il terreno non sta piu' in basso dell'ultimo scalino
	var end := pos + b * (foot + Vector3(0, 0, 0.6))
	if near_opening(end): return false
	if bare(end + Vector3.UP * 1.0) > -0.75 or bare(end + Vector3.UP * 1.9) > -0.75 or bare(end + Vector3.DOWN * 0.15) < 0.0: return false
	var shut := false
	for k in 6:
		var q := top.lerp(foot, k / 5.0) if k > 0 else top + Vector3(0, 0, -0.7)
		for y: float in [0.9, 1.9]: shut = shut or bare(pos + b * (q + Vector3.UP * y)) > -1.6
	# in cima si sta in piedi, e il secondo piano ci sta tutto
	for c: Vector2i in P.up:
		for y: float in [1.1, 1.9 if P.up[c] == 1 else Homes.H + 0.3]:
			for sx: float in [-1.3, 0.0, 1.3]:
				if bare(pos + b * (Homes.at(c) + Vector3(sx, (P.up[c] as int) * Homes.H + y - (Homes.H if P.up[c] == 2 else 0.0), 0))) > -0.3: return false
	P.carve = [b * (top + Vector3(-P.stair * 1.2, 1.5, -0.7)), b * (top + Vector3(0, 1.5, -0.6)), b * (foot + Vector3.UP * 1.5)] if shut else []
	return true

## Mette la casa con la facciata centrata in o, se ci sta: aria dentro, terreno quasi piano, porte raggiungibili, vie libere.
func _home_fits(P: Dictionary, o: Vector3, yaw: float, ctx: Array, off: float, must := false) -> bool:
	if near_opening(o): return false
	const M := Homes.M
	var b := Basis(Vector3.UP, yaw)
	var x0 := o - b * Vector3((P.nx - 1) * M * 0.5, 0, 0)      # origine: centro della facciata della prima cella
	var w0: float = P.nx * M
	var core := Rect2(-M * 0.5, -P.nz * M, w0, P.nz * M).grow(off * 0.9)
	var binv := b.inverse()
	var c0 := x0 + b * Vector3((P.nx - 1) * M * 0.5, 0, -P.nz * M * 0.5)
	for h in homes:
		if h.mid.distance_to(c0) < h.r + minf(w0, P.nz * M) * 0.5: return false
	for s: Vector3 in ctx[0]:
		if s.y - o.y < -2.0 or s.y - o.y > (14.0 if high_ports else 2.0): continue
		var q: Vector3 = binv * (s - x0)
		if core.has_point(Vector2(q.x, q.z)): return false
	for c: Vector2i in P.up:
		if bare(x0 + b * (Homes.at(c) + Vector3.UP * 1.7)) > -0.3: return false
	var lo := 1e9
	var hi := -1e9
	for c: Vector2i in P.up:
		var m := Homes.at(c)
		for sx: float in [-1.5, 0.0, 1.5]:
			for sz: float in [-1.5, 0.0, 1.5]:
				var q := x0 + b * (m + Vector3(sx, 1.7, sz))
				if bare(q) > -0.2: return false
				var y := 0.0
				while y < 3.4:
					var s := bare(q + Vector3.DOWN * y)
					if s > -0.03: break
					y += clampf(-s * 0.7, 0.08, 0.5)
				if y >= 3.4: return false
				lo = minf(lo, q.y - y)
				hi = maxf(hi, q.y - y)
				if hi - lo > (1.5 if P.nx < 3 else 2.0): return false
	var pos := Vector3(x0.x, hi + 0.12, x0.z)
	for c: Vector2i in P.up:
		var m := Homes.at(c)
		for l in (P.up[c] as int):
			for sx: float in [-1.45, 0.0, 1.45]:
				for sz: float in [-1.45, 0.0, 1.45]:
					for y: float in [1.2, 2.35]:
						if bare(pos + b * (m + Vector3(sx, y + l * Homes.H, sz))) > -0.35: return false
	var drop_ := pos.y - lo
	# porte: davanti alla prima cella libera e, a caso, alle altre
	var steps := {}
	var feet := {}
	for i: int in P.nx:
		var c := Vector2i(i, 0)
		if not P.up.has(c): c.y = 1
		if not P.up.has(c): continue
		var f := pos + b * Vector3(c.x * M, 1.3, -c.y * M + 1.1)
		if bare(f) > -0.75 or bare(f + b * Vector3(0, 0, 1.0)) > -0.75: continue
		if not steps.is_empty() and hash([P.seed, i]) % 100 >= 45: continue
		for n in (17 if P.wings else 6):      # scalini finche' l'ultimo non tocca il terreno vero
			var q := f + b * Vector3(0, 0, n * Homes.RUN - 0.85)
			var y := _down(q, 5.4)
			if y < 0.0: y = 5.4
			if y < 0.95 or bare(q + Vector3(0, 0.6 - n * Homes.RISE, 0)) > -0.4: break
			if y - 1.3 <= n * Homes.RISE + 0.12:
				# la scala prosegue quattro scalini sotto terra: anche li', e ai lati, il terreno non deve stare piu' in basso
				var firm := true
				var low := 9.0
				for sx: float in [-0.7, 0.0, 0.7]:
					var y2 := _down(q + b * Vector3(sx, 0, 4 * Homes.RUN + 0.4), 5.4)
					firm = firm and y2 >= 0.0 and y2 - 1.3 <= (n + 4) * Homes.RISE + 0.25
					low = minf(low, y2 - 1.3)
				if not firm: continue
				steps[c] = n * Homes.RISE
				feet[c] = clampf(low, steps[c], steps[c] + 4 * Homes.RISE)      # se oltre il piede si scende ancora, lo scavo segue la rampa fin li'
				break
	if steps.is_empty(): return false
	if P.stair != 0:
		var ok := false
		for turn in 2:      # se da una parte non ci sta, si prova dall'altra
			if ok: break
			if turn == 1:
				P.stair = -P.stair
				if P.nx > 1:
					for c in P.up: P.up[c] = 1
					P.up[Vector2i(P.nx - 2 if P.stair > 0 else 1, P.nz - 1)] = 2
			ok = _stair_fits(P, pos, b, drop_)
		if not ok:
			P.stair = 0
			for c in P.up: P.up[c] = 1
			if must: return false
	var a := Homes.area(P, drop_)
	var inv := b.inverse()
	for s: Vector3 in ctx[0]:
		var q: Vector3 = inv * (s - pos)
		if q.y < -7.0 or q.y > Homes.tall(P) + 3.0: continue
		if q.y > -4.0 and a.grow(off).has_point(Vector2(q.x, q.z)): return false
		if q.z < -1.0 or q.y > 3.0: continue
		for c in steps:      # nemmeno la scalinata sta sulla via
			# Ai bordi dei pozzi la via passa sopra il piede dei gradini.
			# Riservare anche le due spalle e l'ultimo appoggio della rampa.
			if _settori and absf(q.x - c.x * M) < 2.85:
				var punta: float = -c.y * M + (ceili(float(steps[c]) / Homes.RISE) + 4) * Homes.RUN
				if q.z < punta + 2.1: return false
			if steps[c] > 0.0 and absf(q.x - c.x * M) < 0.95 + off * 0.8 and q.z < -c.y * M + steps[c] / Homes.RISE * Homes.RUN + off * 0.7: return false
	for k: Vector3 in ctx[1]:
		var q := inv * (k - pos)
		if q.y > -6.0 and q.y < Homes.tall(P) + 3.0 and a.grow(1.5).has_point(Vector2(q.x, q.z)): return false
	var mid: Vector3 = pos + b * Vector3(a.get_center().x, 1, a.get_center().y)      # scala compresa
	var r := a.size.length() * 0.5
	for h in homes:
		if h.mid.distance_to(mid) < h.r + r + 1.5: return false
	if water_at(pos).x > 0.05 or water_at(pos + Vector3.DOWN * drop_).x > 0.05: return false
	for l in lakes:
		if Vector2(l.pos.x - mid.x, l.pos.z - mid.z).length() < l.r + r + 0.5 and absf(l.pos.y - pos.y) < 12.0: return false
	P.pos = pos
	P.epoch = epoch(pos.y)
	P.inv = inv
	P.mid = mid
	P.r = r
	if P.stair != 0 and not P.get("carve", []).is_empty():      # la scala si apre la strada nella roccia
		for i in 2:
			var from: Vector3 = pos + P.carve[i]
			var to: Vector3 = pos + P.carve[i + 1]
			_prim(from, to, 1.65, 1.65)
			_insert(_ip, _pa.size() - 1, AABB(from, Vector3.ZERO).expand(to).grow(5.5))
	for c in steps: _clear_stair(pos + b * Vector3(c.x * M, 0, -c.y * M), b, 1.4, feet[c])
	if P.stair != 0:
		var t := Homes.stair_top(P)
		var foot := pos + b * (t + Vector3(0, -Homes.H - drop_, (Homes.H + drop_) / Homes.RISE * Homes.RUN + 0.6))
		_clear_stair(pos + b * t, b, 1.05, pos.y + t.y - foot.y - 1.0 + maxf(_down(foot + Vector3.UP, 2.5), 0.0))
	Homes.raise(P, drop_, steps)
	homes.append(P)
	var ex := Vector3(r + 4.0, 0, r + 4.0)
	_insert(_hi, homes.size() - 1, AABB(mid - ex + Vector3.DOWN * (drop_ + 3.0), ex * 2.0 + Vector3.UP * (Homes.tall(P) + drop_ + 8.0)))
	if P.crate != Vector3.INF:
		var g := RandomNumberGenerator.new()
		g.seed = P.seed + 1
		var it := {"piton": g.randi_range(2, 4)}
		if g.randf() < 0.35: it["bandage"] = 1
		if g.randf() < 0.3: it["battery"] = 1
		if g.randf() < 0.25: it["ration"] = 1
		caches.append({"pos": pos + b * P.crate, "kind": "crate", "items": it, "loot": [g.randi_range(0, Bal.LOOT.size() - 1)] if g.randf() < 0.5 else [], "yaw": yaw})
	return true

## Tane possibili dei boss: quella solita e quella in fondo (opzione dell'host). Li' dentro niente colossi.
func lair() -> int:
	var last: int = halls[-1].band
	var out := -1
	var best := -1e9
	for i: int in inner():
		var H: Dictionary = halls[i]
		if H.band < 1 or H.band >= last or H.r < 8.0: continue
		if rests.any(func(r): return r.pos.distance_to(H.pos) < H.r + 8.0): continue
		var twin: bool = range(halls.size()).any(func(j): return j != i and halls[j].band == H.band)
		var s: float = H.r + H.band * 1.5 + (8.0 if twin else 0.0) - (12.0 if H.lake else 0.0)
		if s > best: best = s; out = i
	return out

func deep_lair() -> int:
	var end := halls.size() - 1
	var top: float = halls[0].pos.y
	var out := maxi(tops.size(), fin0() - 1)      # se nessuna va bene, l'ultima prima dei rifugi: mai dentro un rifugio
	var best := -1e9
	for i: int in inner():
		var H: Dictionary = halls[i]
		if (top - H.pos.y) / (top - halls[end].pos.y) < Bal.BOSS_DEEP or H.r < 8.0: continue
		if rests.any(func(r): return r.pos.distance_to(H.pos) < H.r + 8.0): continue
		var s: float = H.r - (12.0 if H.lake else 0.0)
		if s > best: best = s; out = i
	return out

## Statue nelle sale grandi: {pos, kind, look, h, inv, r}. Mai sulle vie, sugli orli o in acqua; quelle enormi si
## rimpiccioliscono finche' ci stanno. Per i nemici sono roccia (sdf), la mesh della caverna non le vede (bare).
var statues: Array[Dictionary] = []
var _si := {}                     ## cella -> statue che la toccano
func _statues() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = hash([seed_v, level, "statue"])
	var keep := _posts()
	for c in caches: keep.append(c.pos)
	for r in rests: keep.append(r.pos)
	keep.append_array(braziers)
	keep.append_array(heaps)
	for n in niches: keep.append(n.lip)
	for k in marks:
		for m in marks[k]: keep.append(m[0])
	# Le statue rispettano anche i punti di atterraggio e i percorsi a ritroso.
	var grid := {}
	for l in _walk_space:
		var pts: PackedVector3Array = l.pts
		for i in range(1,pts.size()):
			var from := _bcell(pts[i-1].min(pts[i]))
			var to := _bcell(pts[i-1].max(pts[i]))
			for x in range(from.x,to.x+1):
				for y in range(from.y,to.y+1):
					for z in range(from.z,to.z+1):
						var key := Vector3i(x,y,z)
						if not grid.has(key): grid[key]=[]
						grid[key].append([pts[i-1],pts[i]])
	var wide: Array[Dictionary] = halls + rooms
	var dens := [lair(), deep_lair()]
	for hi in wide.size():
		var H: Dictionary = wide[hi]
		var hall := hi < halls.size()
		if not hall and H.r < 7.0: continue
		if g.randf() > (Bal.STATUES.x if hall else Bal.STATUES.y) and hi >= tops.size(): continue
		var segs := []
		var radius: float = H.r*1.8+12.
		var low := _bcell(H.pos-Vector3.ONE*radius)
		var high := _bcell(H.pos+Vector3.ONE*radius)
		for x in range(low.x,high.x+1):
			for y in range(low.y,high.y+1):
				for z in range(low.z,high.z+1):
					for seg in grid.get(Vector3i(x,y,z),[]):
						if Geometry3D.get_closest_point_to_segment(H.pos,seg[0],seg[1]).distance_to(H.pos)<radius: segs.append(seg)
		var near := PackedVector3Array()
		for k in keep:
			if k.distance_to(H.pos) < H.r * 2.0 + 10.0: near.append(k)
		var tall := []
		if hall and hi in dens: tall.append(g.randf_range(2.2, 4.0))
		elif hall and g.randf() < Bal.STATUES.z: tall.append(H.r * 1.4)
		elif hall: tall.append(g.randf_range(4.0, 9.0))
		else: tall.append(g.randf_range(2.2, 5.0))
		for i in (g.randi_range(0, 3) if hall else 0): tall.append(g.randf_range(1.9, 4.5))
		for want: float in tall:
			if hi < tops.size(): want = 2.3 + want * 0.1      # al bivacco: una, sempre, ad altezza d'uomo
			var list: Array = ["incappucciato", "angelo", "velata", "monaci", "santa"] if hi < tops.size() else Statues.BIG if want > 5.0 else Statues.SMALL
			var kind: String = list[g.randi() % list.size()]
			for o in statues:      # due uguali nella stessa sala no
				if o.kind == kind and o.pos.distance_to(H.pos) < H.r * 2.0: kind = list[(list.find(kind) + 1) % list.size()]
			var lean := g.randf_range(0.05, 0.2) if g.randf() < 0.3 and want < 12.0 else 0.0
			var best := {}
			var giant := hi >= tops.size() and want > 12.0      # colossi: si cerca a lungo, e si prova anche con le figure piu' strette
			for t in (150 if giant else 120 if hi < tops.size() else 26):
				if giant and t % 14 == 13: kind = Statues.BIG[(t / 14 + hi) % Statues.BIG.size()]
				# le vie si fermano a mezzo raggio dal centro: i colossi stanno li' in mezzo, le altre dove capita
				var p: Vector3 = H.pos + _dir(g.randf() * TAU) * H.r * (g.randf() * 0.25 if t % (4 if giant else 2) == 0 and want > 9.0 else sqrt(g.randf()) * 0.95)
				var turn := g.randf_range(-0.5, 0.5)
				var side := g.randf() * TAU
				if sdf(p) > -1.5: continue
				var f := drop(p, 40.0)
				if p.y - f.y > 38.0: continue
				var h := want
				if giant:      # mai piu' alta del soffitto li' sopra: si evitano tentativi inutili
					var top := march(f + Vector3.UP * 2.0, Vector3.UP, want)
					if top >= 0.0: h = minf(h, top + 2.0)
				while h > maxf(1.8, want * 0.3):
					if not best.is_empty() and h <= best.h: break
					var to: Vector3 = H.pos - f
					var b := Basis(_dir(side), lean) * Basis(Vector3.UP, atan2(to.x, to.z) + turn)      # guarda verso il centro
					var st := _statue_fits(kind, f, b, h, segs, near)
					if not st.is_empty():
						best = st
						break
					h *= 0.85
				if not best.is_empty() and best.h > want * 0.9: break
			if best.is_empty(): continue
			best.look = "moss" if g.randf() < 0.35 else ("dirt" if g.randf() < 0.55 else "clean")
			statues.append(best)
			var ex: Vector3 = Vector3.ONE * (best.r + 3.0)
			_insert(_si, statues.size() - 1, AABB(best.pos - Vector3(ex.x, 3.0, ex.z), Vector3(ex.x * 2.0, best.h + 6.0, ex.z * 2.0)))

## La statua, se in quel punto ci sta: base sul pavimento, corpo all'aria, vie libere attorno. Altrimenti vuoto.
func _statue_fits(kind: String, f: Vector3, b: Basis, h: float, segs: Array, near: PackedVector3Array) -> Dictionary:
	var sh: Array = Statues.SHAPE[kind]
	var wide := 0.0
	for s: Vector3 in sh: wide = maxf(wide, Vector2(s.x, s.y).length() + s.z)
	wide *= h
	var low := 0.0      # ingombro ad altezza d'uomo: ali e braccia in alto non tolgono strada
	for i in clampi(ceili(3.5 / h * 12.0), 1, 12): low = maxf(low, Vector2(sh[i].x, sh[i].y).length() + sh[i].z)
	low *= h
	for s in segs:
		for y: float in [1.5, h * 0.5, h]:
			var q := Geometry3D.get_closest_point_to_segment(f + Vector3.UP * y, s[0], s[1])
			var up := q.y - f.y
			if up > -5.0 and up < maxf(h + 3.0, 14.0 if high_ports or variety > 1 else 0.) and Vector2(q.x - f.x, q.z - f.z).length() < (low if up < 5.0 and h > 5.0 else wide) + 2.3: return {}
	for k in near:
		if Vector2(k.x - f.x, k.z - f.z).length() < wide + 2.5 and k.y - f.y > -9.0 and k.y - f.y < h + 4.0: return {}
	for o in homes:
		var c: Vector3 = o.pos + (o.inv as Basis).inverse() * Vector3((o.nx - 1) * Homes.M * 0.5, 0, -o.nz * Homes.M * 0.5)
		if absf(c.y - f.y) < h + 8.0 and Homes.inside(o, Vector3(f.x, o.pos.y + 1.0, f.z), wide + 1.6): return {}
	for o in statues:
		if Vector2(o.pos.x - f.x, o.pos.z - f.z).length() < wide + o.r + 2.0 and absf(o.pos.y - f.y) < maxf(h, o.h) + 2.0: return {}
	# il corpo sta nell'aria, con un po' di spazio per girarci attorno in basso
	for i in range(2, 12):
		var s: Vector3 = sh[i]
		var c := f + b * (Vector3(s.x, (i + 0.5) / 12.0, s.y) * h)
		if bare(c) > -(s.z * h + 0.2): return {}
	# pavimento quasi piano sotto la base, senza orli
	var lo := f.y
	var hi := f.y
	var r0: float = maxf(sh[0].z, sh[1].z) * h
	for i in 10:
		var o := _dir(i * TAU / 10) * r0
		var y := 0.0
		var from := f + o + Vector3.UP * minf(2.0, 0.6 + h * 0.1)
		if bare(from) > -0.1: return {}
		while y < 5.0 and bare(from + Vector3.DOWN * y) < 0.0: y += 0.2
		lo = minf(lo, from.y - y)
		hi = maxf(hi, from.y - y)
	if hi - lo > 0.35 + h * 0.05: return {}
	if water_at(f).x > 0.05 or water_at(f + Vector3.DOWN * 0.5).x > 0.05: return {}
	for l in lakes:
		if Vector2(l.pos.x - f.x, l.pos.z - f.z).length() < l.r + wide + 1.0 and absf(l.pos.y - f.y) < 12.0: return {}
	return {"pos": Vector3(f.x, lo - 0.05 - h * 0.012, f.z), "kind": kind, "look": "clean", "h": h, "inv": b.inverse(), "r": wide}

func statue_near(p: Vector3, m: float) -> bool:
	if home_near(p, m): return true
	for i: int in _si.get(cell(p), _none):
		if Statues.dist(statues[i], p) < m: return true
	return boulder_near(p, m)

## Massi dietro cui ripararsi, solo nelle hall e nelle sale grandi (richiesta del committente), mai al bivacco.
## Ultimo passo, con un RNG suo: il resto della caverna non si sposta. Mai sulle vie, e attorno ci si gira sempre.
var boulders: Array[Dictionary] = []
var _bi := {}                     ## cella -> massi che la toccano

func boulder_near(p: Vector3, m: float) -> bool:
	for i: int in _bi.get(cell(p), _none):
		if Massi.dist(boulders[i], p) < m: return true
	return false

static var gentle := false      ## si sta giocando: lo scavo in sottofondo non prende tutti i processori, o la fisica si mette in coda e lo schermo si ferma

## Lo stesso lavoro su piu' processori, aspettando che finisca.
static func spread(work: Callable, count: int) -> void:
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(work, count, maxi(1, OS.get_processor_count() / 4) if gentle else -1, not gentle))

func _boulders() -> void:
	var keep := _posts()
	for list: Array in [caches, rests, traps, vaults, liquids]:
		for c in list: keep.append(c.pos)
	for list: PackedVector3Array in [braziers, heaps, piles, altars, pools]: keep.append_array(list)
	for n in niches: keep.append(n.lip)
	for c in coves: for e: Vector3 in c.mouths: keep.append(e)
	for k in marks:
		for m in marks[k]: keep.append(m[0])
	var grid := {}
	var segs := []
	for l in _walk_space:
		var pts: PackedVector3Array = l.pts
		for i in range(1, pts.size()):
			var bb := AABB(pts[i - 1], Vector3.ZERO).expand(pts[i]).grow(5.5)
			bb.position.y -= 9.0
			bb.size.y += 9.0
			_insert(grid, segs.size(), bb)
			segs.append([pts[i - 1], pts[i]])
	var wide: Array[Dictionary] = halls + rooms
	var dens := [lair(), deep_lair()]
	var big := range(1, wide.size()).filter(func(i): return wide[i].r >= Bal.BOULDER_HALL)
	if big.is_empty(): return
	# ogni sala per conto suo, su piu' processori: si legge solo la roccia, e l'ordine finale e' quello delle sale
	var got: Array[Array] = []
	got.resize(big.size())
	var look := func(i: int) -> void: got[i] = _boulders_in(wide[big[i]], big[i], big[i] in dens, keep, segs, grid)
	spread(look, big.size())
	for list: Array in got:
		for m: Dictionary in list:
			if boulders.any(func(o): return o.pos.distance_to(m.pos) < o.r + m.r + 1.5) or boulder_near(m.pos + Vector3.UP, m.r + 1.6): continue      # due sale che si toccano
			var e: float = m.far + 3.0
			boulders.append(m)
			_insert(_bi, boulders.size() - 1, AABB(m.pos - Vector3.ONE * e, Vector3.ONE * e * 2.0))

func _boulders_in(H: Dictionary, hi: int, boss: bool, keep: PackedVector3Array, segs: Array, grid: Dictionary) -> Array:
	var g := RandomNumberGenerator.new()
	g.seed = hash([seed_v, level, "massi", hi])
	var near := PackedVector3Array()
	for k in keep:
		if k.distance_to(H.pos) < H.r * 2.0 + 10.0: near.append(k)
	var many := clampi(roundi(H.r * H.r * Bal.BOULDERS * (0.5 if boss else 1.0)), 2, 26)
	var mine := []
	for t in many * 24:
		if mine.size() >= many: break
		var p: Vector3 = H.pos + _dir(g.randf() * TAU) * H.r * sqrt(g.randf()) * 1.05
		var tall := g.randf() < Bal.BOULDER_TALL
		var sd := g.randi()
		if mine.any(func(o): return Vector2(o.pos.x - p.x, o.pos.z - p.z).length() < o.r + 2.4 and absf(o.pos.y - p.y) < 6.0): continue
		var y := 0.0
		var gone := 0.0
		while y < 40.0:      # fino al pavimento, a passi lunghi quanto lo spazio libero
			gone = bare(p + Vector3.DOWN * y)
			if gone > -0.05 or y == 0.0 and gone > -1.0: break
			y += clampf(-gone * 0.7, 0.08, 4.0)
		if y == 0.0 or gone < -0.05: continue
		var f := p + Vector3.DOWN * y
		if not _boulder_fits({"pos": f, "r": 1.0, "h": 1.3}, segs, grid, near, true): continue      # prima i controlli che costano poco
		var own := RandomNumberGenerator.new()
		own.seed = sd
		var m := Massi.size(own, f, tall)
		var gap: float = m.r + (4.0 if boss else 1.5)      # fra due massi si passa
		if mine.any(func(o): return o.pos.distance_to(f) < o.r + gap): continue
		if not _boulder_fits(m, segs, grid, near): continue
		Massi.carve(m, own)
		mine.append(m)
	return mine

## Il masso, se in quel punto ci sta: pavimento quasi piano, un giro libero attorno, lontano da vie, acqua e oggetti.
func _boulder_fits(m: Dictionary, segs: Array, grid: Dictionary, near: PackedVector3Array, quick := false) -> bool:
	var f: Vector3 = m.pos
	var r: float = m.r
	var foot := fposmod(f.y, CELL)
	if foot < 0.3 or foot > CELL - 0.3: return false      # lo disegna il blocco della base: deve contenere anche il pavimento
	for i: int in grid.get(cell(f), _none):
		for y: float in [1.5, m.h]:
			var q := Geometry3D.get_closest_point_to_segment(f + Vector3.UP * y, segs[i][0], segs[i][1])
			if q.y - f.y > -5.0 and q.y - f.y < 7.0 and Vector2(q.x - f.x, q.z - f.z).length() < r + Bal.BOULDER_WAY: return false
		# una via puo' anche entrare dall'alto: conta pure chi ci passa sopra, misurato in pianta
		var a: Vector3 = segs[i][0]
		var v: Vector3 = segs[i][1] - a
		var t := clampf(((f.x - a.x) * v.x + (f.z - a.z) * v.z) / maxf(v.x * v.x + v.z * v.z, 0.01), 0.0, 1.0)
		var w := a + v * t
		if w.y - f.y > -5.0 and w.y - f.y < 13.0 and Vector2(w.x - f.x, w.z - f.z).length() < r + Bal.BOULDER_WAY: return false
	for k in near:
		if Vector2(k.x - f.x, k.z - f.z).length() < r + 1.6 and absf(k.y - f.y) < 7.0: return false
	if near_opening(f) or statue_near(f + Vector3.UP, r + 1.6) or water_at(f + Vector3.UP * 0.1).x > 0.0: return false
	for l in lakes:
		if Vector2(l.pos.x - f.x, l.pos.z - f.z).length() < l.r + r + 1.0 and absf(l.pos.y - f.y) < 12.0: return false
	if quick: return bare(f + Vector3.UP * 1.2) < -0.8
	if bare(f + Vector3.UP * (m.h + 0.5)) > -0.5 or bare(f + Vector3.UP * 1.2) > -0.8: return false
	var lo := f.y
	var hi := f.y
	for i in 24:
		var out := i >= 8      # prima la base, poi il giro di chi ci si ripara
		var o := _dir(i * TAU / (16.0 if out else 8.0)) * (r + 1.1 if out else r * 0.9)
		var p := f + o + Vector3.UP * 1.3
		if bare(p) > (-0.6 if out else -0.3): return false
		var y := 0.0
		while y < 2.6:
			var d := bare(p + Vector3.DOWN * y)
			if d > -0.04: break
			y += clampf(-d * 0.7, 0.06, 0.6)
		var at := p.y - y
		if absf(at - f.y) > (1.2 if out else 0.7): return false
		if not out:
			lo = minf(lo, at)
			hi = maxf(hi, at)
	if hi - lo > 0.9: return false
	m.pos.y = lerpf(lo, hi, 0.6)
	for i in 16:      # alla quota definitiva il giro e' ancora libero
		if bare(m.pos + _dir(i * TAU / 16.0) * (r + 0.9) + Vector3.UP * 1.2) > -0.4: return false
	return true

## Mucchi di rifiuti da frugare, all'asciutto e in piano. Solo aspetto: non chiudono niente.
var piles := PackedVector3Array()
var altars := PackedVector3Array()     ## altari runici
var pools := PackedVector3Array()      ## pozze di melma
var liquids: Array[Dictionary] = []    ## pozze di liquidi: {pos, k, full: quarti}
func _scatter() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = hash([seed_v, level, "mucchi"])
	var at := PackedVector3Array()
	for h in halls:
		for i in int(Bal.PILES.x) + g.randi_range(-1, 1): at.append(h.pos + _dir(g.randf() * TAU) * h.r * g.randf_range(0.3, 0.8))
	for r in rooms:
		if g.randf() < Bal.PILES.y: at.append(r.pos + _dir(g.randf() * TAU) * r.r * g.randf_range(0.2, 0.7))
	for l in links:
		if g.randf() < Bal.PILES.z: at.append(l.pts[g.randi_range(1, l.pts.size() - 2)] if l.pts.size() > 2 else l.pts[0])
	for p in at:
		if sdf(p) > -0.6: continue
		var q := drop(p, 34.0)
		if home_near(q, 1.2): continue
		if p.y - q.y > 32.0 or normal(q, 0.6).y < 0.75 or water_at(q).x > 0.1 or sdf(q + Vector3.UP * 1.3) > -0.7: continue
		var ok := off_top(q) > 8.0 and off_fin(q) > 5.0
		for o in piles: ok = ok and o.distance_to(q) > 5.0
		for c in caches: ok = ok and c.pos.distance_to(q) > 3.0
		if ok: piles.append(q)
	# pozze di melma, dove si riempie la borsa
	g.seed = hash([seed_v, level, "melma"])
	at.clear()
	for h in halls:
		if g.randf() < Bal.POOLS.x: at.append(h.pos + _dir(g.randf() * TAU) * h.r * g.randf_range(0.35, 0.85))
	for r in rooms:
		if g.randf() < Bal.POOLS.y: at.append(r.pos + _dir(g.randf() * TAU) * r.r * g.randf_range(0.2, 0.7))
	for p in at:
		if sdf(p) > -0.6: continue
		var q := drop(p, 34.0)
		if home_near(q, 1.5): continue
		if p.y - q.y > 32.0 or normal(q, 0.6).y < 0.85 or water_at(q).x > 0.1 or sdf(q + Vector3.UP * 1.3) > -0.7: continue
		var ok := off_top(q) > 15.0 and off_fin(q) > 5.0
		for o in pools: ok = ok and o.distance_to(q) > 25.0
		for o in piles: ok = ok and o.distance_to(q) > 2.5
		for c in caches: ok = ok and c.pos.distance_to(q) > 2.5
		if ok: pools.append(q)
	# altari runici: pochi, ma almeno uno. Senza corpo: non chiudono mai un passaggio
	g.seed = hash([seed_v, level, "altari"])
	for turn in 5:
		at.clear()
		for h in halls:
			if turn > 0 or g.randf() < Bal.ALTARS.x: at.append(h.pos + _dir(g.randf() * TAU) * h.r * g.randf_range(0.4, 0.85))
		for r in rooms:
			if turn > 1 or g.randf() < Bal.ALTARS.y: at.append(r.pos + _dir(g.randf() * TAU) * r.r * g.randf_range(0.3, 0.7))
		for p in at:
			if altars.size() >= clampi(int(halls.size() / 3.0), 1, int(Bal.ALTARS.z)) or turn > 0 and not altars.is_empty(): break
			if sdf(p) > -0.6: continue
			var q := drop(p, 34.0)
			if home_near(q, 1.5): continue
			if p.y - q.y > 32.0 or normal(q, 0.6).y < 0.88 or water_at(q).x > 0.05 or sdf(q + Vector3.UP * 1.3) > -1.0: continue
			var ok := off_top(q) > 18.0 and off_fin(q) > 6.0
			for o in altars: ok = ok and o.distance_to(q) > 30.0
			for o in pools: ok = ok and o.distance_to(q) > 3.0
			for o in piles: ok = ok and o.distance_to(q) > 3.0
			for o in braziers: ok = ok and o.distance_to(q) > 3.0
			for c in caches: ok = ok and c.pos.distance_to(q) > 3.0
			if ok: altars.append(q)
	# liquidi: urina, sangue, olio, linfa. Stanno al suolo e non hanno corpo
	g.seed = hash([seed_v, level, "liquidi"])
	at.clear()
	for h in halls:
		for i in int(Bal.PUDDLES.x) + int(g.randf() < fmod(Bal.PUDDLES.x, 1.0)): at.append(h.pos + _dir(g.randf() * TAU) * h.r * g.randf_range(0.25, 0.85))
	for r in rooms:
		if g.randf() < Bal.PUDDLES.y: at.append(r.pos + _dir(g.randf() * TAU) * r.r * g.randf_range(0.2, 0.7))
	for l in links:
		if g.randf() < Bal.PUDDLES.z: at.append(l.pts[g.randi_range(1, l.pts.size() - 2)] if l.pts.size() > 2 else l.pts[0])
	var tot := 0.0
	for k in Bal.LIQUIDS: tot += Bal.LIQUIDS[k]
	for p in at:
		var x := g.randf() * tot
		var full := g.randi_range(2, 4)
		if sdf(p) > -0.6: continue
		var q := drop(p, 34.0)
		if home_near(q, 1.5): continue
		if p.y - q.y > 32.0 or normal(q, 0.6).y < 0.88 or water_at(q).x > 0.05 or sdf(q + Vector3.UP * 1.3) > -0.7: continue
		var ok := off_top(q) > 8.0 and off_fin(q) > 5.0
		for o in liquids: ok = ok and o.pos.distance_to(q) > 12.0
		for o in pools: ok = ok and o.distance_to(q) > 4.0
		for o in altars: ok = ok and o.distance_to(q) > 3.0
		for o in piles: ok = ok and o.distance_to(q) > 2.5
		for o in braziers: ok = ok and o.distance_to(q) > 2.5
		for c in caches: ok = ok and c.pos.distance_to(q) > 2.5
		if not ok: continue
		for k in Bal.LIQUIDS:
			x -= Bal.LIQUIDS[k]
			if x <= 0.0:
				liquids.append({"pos": q, "k": k, "full": full})
				break

# ---------------------------------------------------------------- struttura
# Il livello e' una rete: grandi hall su fasce di profondita', unite da collegamenti.
# Ogni hall ha almeno una discesa "sicura" (percorribile a piedi, al massimo brevi risalite):
# da qualunque punto della rete si arriva quindi alla botola. Tutto il resto e' in piu'.

func _prim(a: Vector3, b: Vector3, ra: float, rb: float, fl := 0.0, te := 0.0) -> void:
	_pa.append(a); _ab.append(b - a)
	_il.append(1.0 / maxf((b - a).length_squared(), 0.0001))
	_ra.append(ra); _rb.append(rb); _fl.append(fl); _te.append(te)

func _solid(c: Vector3, r: Vector3, yaw: float) -> void:
	_sc.append(c); _sr.append(r); _sy.append(Vector2(cos(yaw), sin(yaw)))

static func _dir(h: float) -> Vector3:
	return Vector3(cos(h), 0, sin(h))

func _r(a: float, b: float) -> float:
	return _rng.randf_range(a, b)

static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)

const SAFE_SLOPE := 0.53          ## tangente della pendenza massima a piedi (28 gradi)
var _busy := {}                   ## spazio occupato: cella da 24 m -> [[punto, raggio, hall]]

func _layout() -> void:
	var target := _r(Bal.DEPTH_MIN, Bal.DEPTH_MAX) * size
	var h0 := _r(0, TAU)
	target = Bal.KM * size      # un chilometro tondo fra un giro di rifugi e l'altro (il sorteggio sopra resta: muove il caso di tutto il resto)
	_plan_up = [Vector3.ZERO] if level == 1 else refuges(seed_v, size)
	_plan_down = refuges(Bal.below(seed_v), size)
	var gates0 := []
	for k in _plan_up.size():
		var at: Vector3 = _plan_up[k]
		if k > 0: h0 = _r(0, TAU)
		halls.append({"pos": at, "floor": at.y - 3.6, "r": 9.0, "band": 0, "lake": false, "h": h0, "ports": [h0 - 1.9]})
		tops.append(at)
		gates0.append(k)
	start_pos = tops[0]
	var nb := maxi(3, int(round(target / 112.0)))
	var gap := target / nb
	var bands := [gates0]
	if _settori: _settori.pianifica(seed_v,level,nb,target)
	for b in range(1, nb):
		bands.append(_settori.fascia(self,b,nb,bands[b-1]) if _settori else _place_band(b,nb,gap,bands[b-1]))
	# le sale dei rifugi, sempre le ultime di halls
	var last := []
	for at: Vector3 in _plan_down: last.append(_hall(Vector3(at.x, at.y - target, at.z), _r(13, 16), nb, false))
	bands.append(last)
	depth = target
	if variety>1: _shape_halls()
	if _settori: _settori.modelli(self,bands)
	for i in halls.size(): _build_hall(i)

	# I volumi speciali sono riservati prima di tracciare tutte le altre vie.
	if _settori:
		for b in range(1,nb):
			var tipo: String = _settori.eventi.get(b,"")
			if tipo in ["verticale","risalita"]:
				_settori.unisci(self,bands[b][0],bands[b+1][0],tipo)
			elif tipo in ["piano","lungo"]:
				var fila: Array = bands[b].filter(func(i): return _settori.sue.has(i))
				for k in range(1,fila.size()):
					_settori.unisci(self,fila[k-1],fila[k],tipo)
				if tipo=="piano" and _settori.dado("anello",b).randf()<.64:
					_connect(fila.front(),fila.back(),"galleria",false)

	# 1) le discese sicure, che nessun altro collegamento potra' poi bucare
	for b in nb:
		var uscite: Array = _settori.estremi(bands[b],false) if _settori else bands[b]
		var arrivi: Array = _settori.estremi(bands[b+1],true) if _settori else bands[b+1]
		var fed := {}
		for i in uscite:
			var j := _safe_way(i, arrivi, true)
			if j >= 0: fed[j] = true
		for j in arrivi:
			if not fed.has(j): _safe_way(j, uscite, false)
		# e spesso una seconda discesa verso un'altra sala: la strada si sceglie piu' volte, e si cambia lato
		for i in uscite:
			if _rng.randf() > Bal.FORKS: continue
			var went := links.filter(func(l): return l.a == i and l.safe).map(func(l): return l.b)
			var j := _nearest(i, arrivi, went)
			if not j in went and _flat(halls[i].pos).distance_to(_flat(halls[j].pos)) < 330.0: _connect(i, j, "galleria", true, true)
	# 2) le alternative: verso il basso, di lato, due fasce piu' giu', da risalire
	for b in nb:
		for i in bands[b]:
			if _settori and _settori.sue.has(i): continue
			var used := []
			for l in links:
				if l.a == i: used.append(l.b)
			var more := 2 if b == 0 else _rng.randi_range(1, 3)
			for n in more:
				var x := _rng.randf()
				if x < 0.16 and b + 2 <= nb:
					_connect(i, _nearest(i, bands[b + 2], []), "abisso", false)
					continue
				var j := _nearest(i, bands[b + 1], used)
				used.append(j)
				var kind := "pozzo" if x < 0.58 else ("strettoia" if x < 0.74 else ("fiume" if x < 0.92 and b > 0 else "galleria"))
				_connect(i, j, kind, false)
			if b > 0 and _rng.randf() < 0.45 and bands[b].size() > 1:
				var j := _nearest(i, bands[b], [i])
				if not _linked(i, j):
					_connect(i, j, "camino" if _rng.randf() < 0.6 else "galleria", false)
			if b > 1 and _rng.randf() < 0.22:
				var j := _nearest(i, bands[b - 1], [])
				_connect(j, i, "camino", false)
	# 3) vicoli ciechi con qualcosa in fondo
	for i in inner():
		if not blind_paths and _rng.randf() < 0.45: _branch(i)

	for i: int in last:
		var fin: Dictionary = halls[i]
		fins.append(Vector3(fin.pos.x, fin.floor + 2.0, fin.pos.z))
		braziers.append(fin.pos + _dir(fin.h + 1.4) * 5.0)
	_rooms()
	_holes()
	_niches()
	_recesses()
	if blind_paths: _blind_alleys()
	_route()
	_reserve_landings()

## I rifugi fra una caverna e quella che nasce da key: x e z in pianta, y = quanto stanno sopra o sotto il chilometro tondo.
## Dipendono solo dal seme di sotto, cosi' le due caverne li mettono negli stessi punti senza doversi parlare.
static func refuges(key: int, sz: float) -> Array:
	var g := RandomNumberGenerator.new()
	g.seed = hash([key, "rifugi"])
	var wide := Bal.CAVE_WIDTH * 0.5 * minf(1.0, pow(sz, 0.7)) * Bal.REFUGE_REACH
	var room := int(PI * wide * wide / (Bal.REFUGE_GAP * Bal.REFUGE_GAP))      # quanti ce ne stanno senza toccarsi
	var n := clampi(g.randi_range(Bal.REFUGES.x, Bal.REFUGES.y), 2, maxi(2, mini(room, 10)))
	var out := []
	for k in n:
		var best := Vector3.ZERO
		var far := -1.0
		for t in 40:
			var p := _dir(g.randf() * TAU) * wide * sqrt(g.randf())
			var d := 1e9
			for o: Vector3 in out: d = minf(d, Vector2(o.x - p.x, o.z - p.z).length())
			if out.is_empty(): d = p.length()
			if d > far: far = d; best = p
		out.append(best)
	var step := Bal.REFUGE_RISE * minf(1.0, sz * 1.5)
	var order := range(n)
	for k in range(n - 1, 0, -1):
		var j := g.randi_range(0, k)
		var t: int = order[k]; order[k] = order[j]; order[j] = t
	for k in n: out[k].y = lerpf(-step, step, (order[k] + g.randf_range(0.1, 0.9)) / n)
	return out

## Prima sala in fondo, e tutte quelle di mezzo.
func fin0() -> int: return halls.size() - _plan_down.size()
func inner() -> Array: return range(_plan_up.size(), fin0())

## Da quale entrata si arriva. Vuoto o sbagliato: la piu' vicina che c'e'.
func enter(k: int) -> void:
	k = clampi(k, 0, tops.size() - 1)
	start_pos = tops[k]
	_route(k)

func camp_side(k: int) -> Vector3:
	return _flat(away[k] - tops[k]).normalized().rotated(Vector3.UP, 1.9)

## Quanto dista l'entrata piu' vicina: li' attorno si arriva, e niente deve aspettare chi arriva.
func off_top(p: Vector3) -> float:
	var d := INF
	for t in tops: d = minf(d, t.distance_to(p))
	return d

func off_fin(p: Vector3) -> float:
	var d := INF
	for t in fins: d = minf(d, t.distance_to(p))
	for G in gates: d = minf(d, G.o.distance_to(p))
	return d

func _posts() -> PackedVector3Array:
	var out := tops + fins
	for G in gates: out.append(G.o)
	return out

## La quota dell'entrata piu' alta: la nube parte da sopra.
func roof() -> float:
	var y := -INF
	for t in tops: y = maxf(y, t.y)
	return y

## Di quanto sale o scende la rete in quel punto per raccordare entrate e rifugi, che non stanno alla stessa quota. t = 0 in cima, 1 in fondo.
func _slant(p: Vector3, t: float) -> float:
	var out := 0.0
	for side in 2:
		var sum := 0.0
		var tot := 0.0
		for o: Vector3 in (_plan_up if side == 0 else _plan_down):
			var w := 1.0 / maxf(400.0, pow(Vector2(o.x - p.x, o.z - p.z).length_squared(), 1.5) * 0.05)
			sum += o.y * w
			tot += w
		out += sum / tot * (1.0 - t if side == 0 else t)
	return out

## Quanto lontano dall'asse puo' stare una hall: dal bivacco la rete si apre, e poi resta larga.
func _spread(b: int, nb: int) -> float:
	var mid := Bal.CAVE_WIDTH * _wide() * 0.5
	var t := float(b) / nb
	var s := sin(PI * pow(t, 0.85))
	return mid * (s + (1.0 - s) * Bal.REFUGE_REACH * (t if level == 1 else 1.0))

## I livelli corti sono anche piu' stretti; quelli lunghi non si allargano, o il PC fatica a generarli.
func _wide() -> float:
	return minf(1.0, pow(size, 0.7))

## had = sale gia' messe in questa fascia da un settore, shun = punti da cui stare alla larga.
func _place_band(b: int, nb: int, gap: float, up: Array, had := [], shun := PackedVector3Array()) -> Array:
	var out := had.duplicate()
	var rad := _spread(b, nb)
	var n := clampi(int(round(1.4 + Bal.HALLS_PER_BAND * _wide() * maxf(sin(PI * float(b) / nb), rad / (Bal.CAVE_WIDTH * _wide() * 0.5)))), 2, 12)
	var reach := maxf(150.0, absf(rad - _spread(b - 1, nb)) + 70.0)
	for k in (n if had.is_empty() else maxi(2, n - 1)):
		var best := Vector3.INF
		var bs := -1e9
		for t in 24:
			var u: Vector3 = halls[up[_rng.randi() % up.size()]].pos
			var p := _flat(u) + _dir(_r(0, TAU)) * _r(35, reach)
			if p.length() > rad + 25.0: continue
			var s := 260.0
			for o in out: s = minf(s, _flat(halls[o].pos).distance_to(p))
			if s < 85.0: continue
			if _crowd(p, shun) < 78.0: continue
			s += p.length() * 0.25
			if s > bs: bs = s; best = p
		if best != Vector3.INF:
			out.append(_hall(Vector3(best.x, -gap * b + _slant(best, float(b) / nb) + _r(-16, 16), best.z), _r(12, 22), b, _rng.randf() < Bal.LAKES))
	# nessuna hall sopra deve restare troppo lontana da questa fascia
	for i in up:
		var u := _flat(halls[i].pos)
		var near := 1e9
		for o in out: near = minf(near, _flat(halls[o].pos).distance_to(u))
		if near > 230.0 or out.is_empty():
			_extra(out, u.limit_length(maxf(rad, 30.0)), b, nb, gap, shun)
	if b == nb - 1:      # e nessun rifugio troppo lontano da questa: ci si deve poter arrivare senza gallerie interminabili
		for at: Vector3 in _plan_down:
			var near := 1e9
			for o in out: near = minf(near, _flat(halls[o].pos).distance_to(_flat(at)))
			if near > 170.0: _extra(out, _flat(at), b, nb, gap, shun)
	return out

func _crowd(p: Vector3, shun: PackedVector3Array) -> float:
	var d := 1e9
	for q in shun: d = minf(d, Vector2(q.x - p.x, q.z - p.z).length())
	return d

## Una sala in piu' vicino a u, dove c'e' piu' posto.
func _extra(out: Array, u: Vector3, b: int, nb: int, gap: float, shun: PackedVector3Array) -> void:
	var p := u
	var bs := -1.0
	for t in 12:
		var q := u + _dir(_r(0, TAU)) * _r(25.0, 45.0 + t * 8.0)
		var s := minf(90.0, _crowd(q, shun))
		for o in out: s = minf(s, _flat(halls[o].pos).distance_to(q))
		if s > bs + 1.0: bs = s; p = q
	if bs < 50.0: return
	out.append(_hall(Vector3(p.x, -gap * b + _slant(p, float(b) / nb) + _r(-16, 16), p.z), _r(12, 20), b, _rng.randf() < Bal.LAKES))

func _hall(p: Vector3, rad: float, band: int, lake: bool) -> int:
	halls.append({"pos": p, "floor": p.y - rad * 0.42, "r": rad, "band": band, "lake": lake, "h": _r(0, TAU), "ports": []})
	return halls.size() - 1

func _build_hall(i: int) -> void:
	var H: Dictionary = halls[i]
	var c: Vector3 = H.pos
	var rad: float = H.r
	var d := _dir(H.h)
	_occupy(c, rad * 1.45, i)
	if i < tops.size():
		_prim(c, c + d * 6.0, 9.0, 8.0, 0.4)
		return
	_prim(c - d * rad * 0.35, c + d * rad * 0.35, rad, rad * 0.92, 0.42)
	if H.band == halls[-1].band:
		return
	if H.lake:
		# conca sotto il pavimento: il livello dell'acqua si decide in _fill_lakes()
		var rl := rad * 0.55
		_prim(Vector3(c.x, H.floor - 2.3 + rl * 0.35, c.z), Vector3(c.x, H.floor - 2.3 + rl * 0.35, c.z) + d * rad * 0.2, rl, rl * 0.9, 0.35)
	if _settori and _settori.leve.has(i):
		_settori.modello(self,i)
	else:
		for k in _rng.randi_range(1, 4):
			_solid(c + _dir(_r(0, TAU)) * rad * _r(0.55, 0.8), Vector3(_r(1.4, 2.8), rad * 1.6, _r(1.4, 2.8)), _r(0, PI))
	if _rng.randf() < 0.3: braziers.append(c + _dir(_r(0, TAU)) * rad * 0.72)
	if _rng.randf() < 0.5: _cache(c + _dir(_r(0, TAU)) * rad * 0.7)
	_spots.append(c + _dir(_r(0, TAU)) * rad * 0.7)

## Una discesa sicura fra i e la sala piu' vicina di among. Con tante sale affiancate la prima scelta puo' dover bucare un'altra via:
## allora si provano le due dopo, e solo se non va nessuna si accetta l'incrocio. Restituisce la sala, -1 se niente.
func _safe_way(i: int, among: Array, down: bool) -> int:
	var skip := []
	var best := _nearest(i, among, [])
	var far := _flat(halls[i].pos).distance_to(_flat(halls[best].pos)) + 110.0
	for t in 3:
		var j := _nearest(i, among, skip)
		if j in skip or _flat(halls[i].pos).distance_to(_flat(halls[j].pos)) > far: break
		skip.append(j)
		if _connect(i if down else j, j if down else i, "galleria", true, true): return j
	return best if _connect(i if down else best, best if down else i, "galleria", true) else -1

func _nearest(i: int, among: Array, skip: Array) -> int:
	var best: int = among[0]
	var bd := 1e9
	for pass_n in 2:
		for j in among:
			if j == i or (pass_n == 0 and j in skip): continue
			var d := _flat(halls[i].pos).distance_to(_flat(halls[j].pos))
			if d < bd: bd = d; best = j
		if bd < 1e9: break
	return best

func _linked(a: int, b: int) -> bool:
	for l in links:
		if (l.a == a and l.b == b) or (l.a == b and l.b == a): return true
	return false

# ----- spazio occupato

static func _bcell(p: Vector3) -> Vector3i:
	return Vector3i((p / 24.0).floor())

func _occupy(p: Vector3, r: float, hall := -1) -> void:
	var e := [p, r, hall]
	var a := _bcell(p - Vector3.ONE * r)
	var b := _bcell(p + Vector3.ONE * r)
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				var k := Vector3i(x, y, z)
				if not _busy.has(k): _busy[k] = []
				_busy[k].append(e)

## Quante volte una lista di primitive urta cio' che esiste gia' (le due hall alle estremita' non contano).
func _hits(pr: Array, ha: int, hb: int, stop: int) -> int:
	var n := 0
	var A: Dictionary = halls[ha]
	var B: Dictionary = halls[hb]
	for w in pr.size():
		var q: Array = pr[w]
		var mid := w > 0 and w < pr.size() - 1
		var L: float = q[0].distance_to(q[1])
		var m := maxi(1, int(ceil(L / 7.0)))
		for s in m + 1:
			var t := float(s) / m
			var p: Vector3 = q[0].lerp(q[1], t)
			var r := lerpf(q[2], q[3], t) * 1.3 + 3.0
			var home: bool = p.distance_to(A.pos) < A.r * 1.4 + 1.0 or p.distance_to(B.pos) < B.r * 1.4 + 1.0
			# fuori dagli imbocchi non si passa ne' sopra ne' sotto le proprie hall
			var hit: bool = mid and (p.distance_to(A.pos) < A.r * 1.3 + r - 3.0 or p.distance_to(B.pos) < B.r * 1.3 + r - 3.0)
			var a := _bcell(p - Vector3.ONE * r)
			var b := _bcell(p + Vector3.ONE * r)
			for x in range(a.x, b.x + 1):
				for y in range(a.y, b.y + 1):
					for z in range(a.z, b.z + 1):
						for e in _busy.get(Vector3i(x, y, z), []):
							if home or e[2] == ha or e[2] == hb: continue
							if p.distance_to(e[0]) < r + e[1]: hit = true; break
						if hit: break
					if hit: break
				if hit: break
			if hit:
				n += 1
				if n > stop: return n
	return n

## Una spirale non deve sfondare il proprio pavimento un giro piu' sotto.
func _self_hits(all: Array) -> int:
	var n := 0
	# i pozzi delle voragini si toccano fra loro apposta: contano solo contro tratti lontani della stessa via
	var pr := []
	for i in all.size():
		if all[i].size() < 8:
			pr.append(all[i])
			continue
		for j in all.size():
			if absi(i - j) < 7 or all[j].size() > 7: continue
			var c := Geometry3D.get_closest_points_between_segments(all[i][0], all[i][1], all[j][0], all[j][1])
			if c[0].distance_to(c[1]) < (all[i][3] + maxf(all[j][2], all[j][3])) * 1.3 + 1.0: n += 1; break
	for i in pr.size():
		var walked := 0.0
		if i > 0:
			var u := _flat(pr[i - 1][1] - pr[i - 1][0])
			var v := _flat(pr[i][1] - pr[i][0])
			if u.length() > 1.0 and v.length() > 1.0 and u.normalized().dot(v.normalized()) < 0.5: n += 1
		for j in range(i + 1, pr.size()):
			if j > i + 1: walked += pr[j - 1][0].distance_to(pr[j - 1][1])
			if walked < 4.0: continue
			var c := Geometry3D.get_closest_points_between_segments(pr[i][0], pr[i][1], pr[j][0], pr[j][1])
			var gap := c[0].distance_to(c[1])
			# in linea retta gap e strada percorsa coincidono: se gap e' molto minore, si sta ripiegando
			if gap < walked * 0.7 and gap < (maxf(pr[i][2], pr[i][3]) + maxf(pr[j][2], pr[j][3])) * 1.3 + 2.0: n += 1
	return n

# ----- collegamenti

## Direzione libera attorno alla hall, la piu' vicina a quella voluta.
func _port(i: int, want: float, gap := 0.62) -> float:
	for k in 24:
		var h := want + (ceilf(k / 2.0) * (0.27 if k % 2 == 0 else -0.27))
		var ok := true
		for o in halls[i].ports:
			if absf(angle_difference(h, o)) < gap: ok = false; break
		if ok: return h
	return want + _r(-0.5, 0.5)

## Curva percorribile a piedi. Se il dislivello e' troppo per la distanza, inserisce giri completi
## di raggio costante, tangenti alla curva: una spirale vera, che non si ripiega mai su se' stessa.
func _curve(p: Vector3, dp: Vector3, q: Vector3, dq: Vector3, slope: float, step := 10.0) -> PackedVector3Array:
	var L := maxf(_flat(q - p).length(), 24.0)
	var c1 := p + dp * L * 0.38
	var c2 := q + dq * L * 0.38
	var base := PackedVector3Array()
	var n := maxi(12, int(L / 3.0))
	for i in n + 1:
		base.append(_flat(p.bezier_interpolate(c1, c2, q, float(i) / n)))
	var need := absf(q.y - p.y) / slope - length_of(base)
	var pts := base
	if need > 0.0:
		var k := maxi(1, int(round(need / (TAU * _r(17, 25)))))
		var rr := maxf(need / (TAU * k), 13.0)
		var at := clampi(int(n * _r(0.25, 0.75)), 1, n - 1)
		var sg := 1.0 if _rng.randf() < 0.5 else -1.0
		var f := (base[at + 1] - base[at - 1]).normalized()
		var out_n := Vector3(-f.z, 0, f.x) * sg      # dal centro del giro verso il punto di innesto
		var cen := base[at] - out_n * rr
		# senso di marcia concorde con la curva
		var tan0 := Vector3(-out_n.z, 0, out_n.x)
		var w := 1.0 if tan0.dot(f) > 0.0 else -1.0
		var a0 := atan2(out_n.z, out_n.x)
		pts = base.slice(0, at + 1)
		var m2 := 40 * k
		for i in range(1, m2 + 1):
			pts.append(cen + _dir(a0 + w * TAU * k * i / m2) * rr)
		pts.append_array(base.slice(at + 1))
	var acc := PackedFloat32Array([0.0])
	for i in range(1, pts.size()): acc.append(acc[i - 1] + pts[i].distance_to(pts[i - 1]))
	var total := acc[acc.size() - 1]
	var m := maxi(2, int(round(total / step)))
	var out := PackedVector3Array([p])
	var j := 0
	for i in range(1, m):
		var want := total * i / m
		while acc[j + 1] < want: j += 1
		var v := pts[j].lerp(pts[j + 1], (want - acc[j]) / maxf(acc[j + 1] - acc[j], 0.001))
		v.y = lerpf(p.y, q.y, float(i) / m)
		out.append(v)
	out.append(q)
	return out

## Galleria lungo una serie di punti. mode: 0 normale, 1 strettoia, 2 fiume.
func _tube(c: Dictionary, pts: PackedVector3Array, mode := 0) -> void:
	var r0 := 2.9
	var width := .55*_width + .45*_factor(_form.randf())
	for i in range(1, pts.size()):
		var r1 := 2.9 if i == pts.size() - 1 else _r(2.6, 4.4)
		if variety>1 and mode==0:
			var ramp := minf(1.,mini(i,pts.size()-1-i)*.48)
			r1=maxf(2.2,r1*lerpf(1.,width,ramp))
		if mode == 1: r0 = 1.65; r1 = 1.65
		elif mode == 2: r0 = 2.3; r1 = 2.3
		# pavimento continuo: la quota dell'asse segue il raggio
		var fl := 0.42 if mode == 1 else 0.5
		var base := 1.45 if mode == 0 else r0 * fl
		var te := _r(1.0, 1.7) if mode == 0 and _rng.randf() < 0.3 and i > 1 and i < pts.size() - 1 and absf(pts[i].y - pts[i - 1].y) > 2.0 else 0.0
		c.prims.append([pts[i - 1] + Vector3.UP * (r0 * fl - base), pts[i] + Vector3.UP * (r1 * fl - base), r0, r1, fl, te])
		r0 = r1
	c.pts.append_array(pts)

## Via fra due punti che scende a salti: tratti quasi piani interrotti da pozzetti verticali, a volte da pareti da risalire.
## A piedi non si perde quasi quota: per scendere davvero servono picchetti e corda.
func _descend(c: Dictionary, p: Vector3, dp: Vector3, q: Vector3, dq: Vector3, mode: int, ups: bool) -> void:
	var span := maxf(_flat(q - p).length(), 24.0)
	var net := p.y - q.y
	var walk := clampf(net, -span * 0.12, span * _r(0.05, 0.12))
	net -= walk
	var ev: Array[float] = []             # positivo = salto in basso, negativo = parete da risalire
	if net > 0.5:
		var rise := []
		if ups:
			for k in _rng.randi_range(1, 2): rise.append(_r(Bal.WALL_UP.x, Bal.WALL_UP.y))
		for h in rise: net += h
		var n := maxi(1, ceili(net / _r(Bal.LEDGE_DROP.x, Bal.LEDGE_DROP.y)))
		var w := []
		var tot := 0.0
		for k in n:
			w.append(_r(0.92, 1.08)); tot += w[k]
		for k in n: ev.append(net * w[k] / tot)
		for h in rise: ev.insert(_rng.randi_range(0, ev.size() - 1), -h)
	elif net < -0.5:
		var n := maxi(1, ceili(-net / Bal.WALL_UP.y))
		for k in n: ev.append(net / n)
	if ev.is_empty():
		_run(c, _curve(p, dp, q, dq, SAFE_SLOPE), mode, true, true)
		return
	# traversate: il pavimento sparisce in una voragine, si passa solo di lato aggrappati alla parete
	var cross := 0
	if mode != 2 and (ups or span > 30.0): cross = int(_rng.randf() < Bal.CROSSINGS.x) + int(_rng.randf() < Bal.CROSSINGS.y)
	# la strada in pianta, lunga abbastanza da distanziare i salti; se non basta _curve fa un giro
	var want := ev.size() * 20.0 * _stretch + cross * 32.0 + 24.0
	var e := Vector3(q.x, p.y - signf(walk if walk != 0.0 else 1.0) * maxf(absf(walk), 1.0), q.z)
	var pts := _curve(p, dp, e, dq, minf(maxf(absf(walk), 1.0) / want, SAFE_SLOPE))
	var m := pts.size() - 1
	var at := {}
	if variety==1 or m<=ev.size():
		for k in ev.size(): at[clampi(roundi(m * (k + 0.8) / (ev.size() + 0.6)), 1, m - 1)] = 0.0
	else:
		var step := [0.]
		for k in ev.size()+1: step.append(step.back()+_factor(_form.randf()))
		var prev := 0
		for k in ev.size():
			prev = clampi(roundi(m * float(step[k+1]) / float(step.back())),prev+1,m-ev.size()+k)
			at[prev] = 0.
	var ks := at.keys()
	for k in ev.size(): at[ks[mini(k, ks.size() - 1)]] += ev[k]
	var gaps := {}
	for t in 40:
		if gaps.size() >= cross or m < 4: break
		var i := _rng.randi_range(1, m - 2)
		var ok := not at.has(i) and not at.has(i + 1)
		for o in range(i - 2, i + 3): ok = ok and not gaps.has(o)
		if ok: gaps[i] = true
	var fix := q.y - e.y                   # quello che i salti devono togliere, preciso
	var off := 0.0
	var sum := 0.0
	for h in ev: sum += h
	for k in at: at[k] *= -fix / sum if absf(sum) > 0.1 else 1.0
	var run := PackedVector3Array([p])
	var first := true
	for i in range(1, m + 1):
		var v := pts[i] + Vector3.DOWN * off
		run.append(v)
		if gaps.has(i):
			_run(c, run, mode, first, false)
			first = false
			_chasm(c, v, pts[i + 1] + Vector3.DOWN * off, mode)
			run = PackedVector3Array()
			continue
		if not at.has(i): continue
		var h: float = at[i]
		if absf(h) < 0.1: continue
		_run(c, run, mode, first, false)
		first = false
		off += h
		var f := _flat(pts[i + 1] - pts[i]).normalized()
		if h < 0.0:
			var top := v + f * 2.2 + Vector3.UP * -h
			c.prims.append([v, top, 2.7, 2.7, 0.0, 0.0])
			c.climb = maxf(c.climb, -h)
			run = PackedVector3Array([top])
			continue
		var r := _r(2.3, 3.0) if mode == 1 else _r(3.4, 5.4)
		var bot := v + Vector3.DOWN * h
		var zr := r + _r(1.6, 4.0)
		var fy := bot.y - 1.45
		if h > 14.0 and _rng.randf() < Bal.BELLS:
			# a campana: imbocco stretto, poi la parete si allontana. A mani nude non si tiene, serve la corda
			var neck := _r(2.0, 4.0)
			var big := minf(r + _r(3.0, 5.0), (h - neck) * 0.42)
			c.prims.append([v + Vector3.UP, v + Vector3.DOWN * (neck + big), r, r, 0.0, 0.0, true])
			c.prims.append([v + Vector3.DOWN * (neck + big * 0.9), Vector3(v.x, fy + big * 0.95, v.z), big, big, 0.0, 0.0, true])
			zr = big + _r(0.3, 1.5)
		else:
			c.prims.append([v + Vector3.UP, Vector3(v.x, fy + r * 1.1, v.z), r, r * 1.1, 0.0, 0.0, true])
		var z := Vector3(v.x, fy + zr * 0.42, v.z)
		c.prims.append([z - f * zr * 0.2, z + f * zr * 0.3, zr, zr * 0.9, 0.42, 0.0])
		c.edges.append([v, f, r])
		c.drops += 1
		if mode == 2: c.falls.append([v - f * r, v, bot])
		if _rng.randf() < Bal.LEDGE_CACHE: c.caches.append(z - f * zr * 0.55)
		run = PackedVector3Array([bot])
	_run(c, run, mode, first, true)

## Funghi pallidi sull'orlo dei salti, dalla parte da cui si arriva.
func _rims(edges: Array, cross: Array) -> void:
	for e in cross:      # ambrati dove si passa in parete
		for k in 3: _mark(e[0] - e[1] * 0.6 + e[1].rotated(Vector3.UP, PI / 2) * (k - 1) * 1.5 + Vector3.UP * 0.2, 3)
	for e in edges:
		var back := atan2(-e[1].z, -e[1].x)
		for k in 5: _mark(e[0] + _dir(back + (k - 2) * 0.35) * (e[2] + 0.7) + Vector3.UP * 0.2, 1)

## Voragine fra due punti della via, alla stessa quota: una fila di pozzi uniti, larga quanto la galleria.
func _chasm(c: Dictionary, a: Vector3, b: Vector3, mode: int) -> void:
	var r := 2.5 if mode == 1 else 3.1
	var deep := _r(20.0, 28.0)
	var f := _flat(b - a).normalized()
	var s := Vector3(-f.z, 0, f.x) * (0.0 if mode == 1 else 2.3)      # due file: nessuna cengia lungo le pareti
	for t: float in [0.33, 0.67]:
		for k: float in ([0.0] if mode == 1 else [-1.0, 1.0]):
			var p := a.lerp(b, t) + s * k
			c.prims.append([p + Vector3.UP * 0.5, Vector3(p.x, a.y - deep + r, p.z), r, r * 1.05, 0.0, 0.0, true, true])
	c.gaps.append((a + b) * 0.5)
	c.rims.append([a, f]); c.rims.append([b, -f])
	if _rng.randf() < 0.6: c.caches.append(Vector3(a.x + b.x, 0.0, a.z + b.z) * 0.5 + Vector3.UP * (a.y - deep + 2.0))      # chi scende trova qualcosa

## Un tratto fra due salti. I fiumi e i rivoli si fermano sull'orlo.
func _run(c: Dictionary, pts: PackedVector3Array, mode: int, first: bool, last: bool) -> void:
	_tube(c, pts, mode)
	c.runs.append([pts.duplicate(), first, last])

## Pozzo con cenge a portata di corda e saletta sul fondo. Restituisce il punto di uscita in basso.
func _well(c: Dictionary, lip: Vector3, dep: float, r: float, d: Vector3) -> Vector3:
	var big := r > 12.0
	var top := lip + d * r * 0.95
	var bot := top + Vector3.DOWN * dep + Vector3(_r(-1, 1), 0, _r(-1, 1)) * dep * 0.07
	var r1 := r * _r(0.85, 1.2)
	c.prims.append([lip, top, 2.7, 2.7, 0.5, 0.0])
	c.prims.append([top, bot, r, r1, 0.0, 0.0])
	var y := _r(16, 26)
	var ang := atan2(d.z, d.x) + PI + _r(0.8, 2.0)
	while y < dep - 8.0:
		var ax := top.lerp(bot, y / dep)
		var rr := lerpf(r, r1, y / dep)
		var w := rr * 0.42 + 1.3
		c.solids.append([ax + _dir(ang) * rr * 1.02, Vector3(w, 1.2, w), 0.0])
		if _rng.randf() < 0.15: c.caches.append(ax + _dir(ang) * rr * 0.8 + Vector3.UP * 2.5)
		if big and _rng.randf() < 0.45:
			c.solids.append([ax + Vector3.DOWN * 6.0, Vector3(rr * 1.5, _r(1.2, 2.0), _r(1.6, 3.0)), _r(0, PI)])
		y += _r(17, 28)
		ang += _r(1.4, 3.4)
	var hr := maxf(r * 1.1, 5.5) if big or r < 4.0 else _r(7.5, 11)
	var hc := bot + Vector3.DOWN * hr * 0.3
	c.prims.append([hc - d * hr * 0.2, hc + d * hr * 0.4, hr, hr * 0.85, 0.42, 0.0])
	if _rng.randf() < 0.3: c.caches.append(hc)
	c.pts.append_array([lip, top, bot])
	return Vector3(hc.x, hc.y - hr * 0.42 + 1.45, hc.z)

## clean = niente incroci, a costo di rinunciare.
func _connect(ia: int, ib: int, kind: String, safe: bool, clean := false) -> bool:
	if ia == ib: return false
	if _settori and not safe and _settori.attraversa(ia): return false
	_form.seed = hash([seed_v,level,ia,ib,kind,"gallerie"])
	_stretch = _factor(_form.randf())
	_width = _factor(_form.randf())
	var best := {}
	var bh := 1 << 30
	var others := 0
	for t in (32 if safe else 22):
		var c := _candidate(ia, ib, kind, safe, t)
		if c.is_empty(): continue
		var h := _self_hits(c.prims)
		var o := _hits(c.prims, ia, ib, bh) if h < bh else 0
		h += o * (4 if safe else 1)      # meglio un tornante stretto che il pavimento bucato da un'altra via
		if _settori and safe and _settori.pozzo_sul_portale(c.pts): h += 50
		if h < bh: bh = h; best = c; others = o
		if h == 0: break
	if best.is_empty() or (bh > 0 and not safe) or (clean and others > 0):
		return false
	crossed += int(others > 0)
	_registra(ia,ib,kind,safe,best)
	return true

var crossed := 0      ## discese sicure che ne incrociano un'altra: per le prove, meno sono meglio e'
func _registra(ia: int, ib: int, kind: String, safe: bool, best: Dictionary, settore := "") -> void:
	for q in best.prims:
		if q.size() > 6: _shaft[_pa.size()] = true
		_prim(q[0], q[1], q[2], q[3], q[4], q[5])
		var m := maxi(1, int(ceil(q[0].distance_to(q[1]) / 7.0)))
		for s in m + 1:
			_occupy(q[0].lerp(q[1], float(s) / m), lerpf(q[2], q[3], float(s) / m) * 1.3, -2 - links.size())
	for s in best.solids: _solid(s[0], s[1], s[2])
	for p in best.caches: _cache(p)
	halls[ia].ports.append(best.ha)
	halls[ib].ports.append(best.hb)
	if best.has("heap"): heaps.append(best.heap)
	if best.inlet=="pavimento": _floor_ports[ia]=true
	if best.outlet=="volta": _roof_ports[ib]=true
	links.append({"a": ia, "b": ib, "kind": kind, "safe": safe, "hidden": best.hidden, "pts": best.pts, "climb": best.climb, "drops": best.drops, "gaps": best.gaps, "inlet": best.inlet, "outlet": best.outlet})
	_rims(best.edges, best.rims)
	if not settore.is_empty():
		links[-1].settore = settore
		return
	if kind == "fiume":
		for r in best.runs: _add_river(r[0], 1.9, true, r[1], r[2])
		falls.append_array(best.falls)
	elif kind == "galleria" and best.climb == 0.0 and _rng.randf() < Bal.BROOKS:
		for r in best.runs: _add_river(r[0], 0.8, false, r[1], r[2])

func _candidate(ia: int, ib: int, kind: String, safe: bool, tries: int) -> Dictionary:
	var A: Dictionary = halls[ia]
	var B: Dictionary = halls[ib]
	var c := {"prims": [], "solids": [], "caches": [], "pts": PackedVector3Array(), "climb": 0.0, "hidden": false, "edges": [], "falls": [], "runs": [], "drops": 0, "gaps": [], "rims": []}
	var to := _flat(B.pos - A.pos)
	var want := atan2(to.z, to.x) if to.length() > 1.0 else _r(0, TAU)
	var wob := minf(0.25 + tries * 0.15, 2.6)
	var ha := _port(ia, want + _r(-wob, wob))
	var hb := _port(ib, want + PI + _r(-wob, wob))
	c.ha = ha; c.hb = hb
	var da := _dir(ha)
	var db := _dir(hb)
	var fa := Vector3(A.pos.x, A.floor + 1.45, A.pos.z)
	var fb := Vector3(B.pos.x, B.floor + 1.45, B.pos.z)
	var mode := 1 if kind == "strettoia" else (2 if kind == "fiume" else 0)
	# le scorciatoie si nascondono: in alto sulla parete, o dietro un cumulo di rifiuti
	if not safe and ia >= tops.size() and kind != "fiume" and (not high_ports or tries>=17) and _rng.randf() < Bal.HIDDEN:
		c.hidden = true
		if _rng.randf() < 0.55:
			fa.y += _r(4.5, 8.0)
			c.solids.append([fa + da * A.r * 1.0 + Vector3.DOWN * 2.3, Vector3(3.2, 0.9, 3.2), 0.0])
		else:
			c.heap = fa + da * A.r * 0.92
	var a0: Vector3 = fa + da * A.r * (0.72 if c.hidden else 0.55)
	var a1: Vector3 = fa + da * (A.r * 1.4 + 3.0)
	var b1: Vector3 = fb + db * (B.r * 1.4 + 3.0)
	var b0: Vector3 = fb + db * B.r * 0.55
	c.inlet = "lato"
	c.outlet = "lato"
	if high_ports and not safe and kind != "fiume" and not c.hidden:
		c.a0 = a0; c.a1 = a1; c.b0 = b0; c.b1 = b1
		_mouths(c, ia, ib, da, db, tries)
		a0=c.a0; a1=c.a1; b0=c.b0; b1=c.b1
		if c.inlet == "pavimento": da = _flat(b1-a1).normalized()
		if c.outlet == "volta": db = _flat(a1-b1).normalized()
	var small := 1.65 if c.hidden or mode == 1 else (2.3 if mode == 2 else 2.9)
	if c.inlet == "pavimento":
		c.prims.append([a0, a1, small, small, 0., 0., true])
		c.edges.append([a0,da,small])
		c.drops += 1
	else:
		c.prims.append([a0,a1,small,small,0.5,0.])
	c.pts.append(a0)
	match kind:
		"pozzo", "abisso", "camino" when c.inlet == "pavimento" or c.outlet == "volta":
			_descend(c, a1, da, b1, db, 0, false)
		"pozzo", "abisso", "camino":
			var r := _r(4.5, 8.5) if kind == "pozzo" else (_r(14, 19) if kind == "abisso" else _r(2.7, 3.6))
			var gap_h := _flat(b1 - a1).length()
			var u := _r(0.2, 0.7)
			var side := to.normalized().rotated(Vector3.UP, PI / 2) if to.length() > 1.0 else da
			var lip: Vector3 = a1.lerp(b1, u) + side * _r(-1, 1) * (15.0 + tries * 6.0)
			if _flat(lip - a1).length() < 12.0: lip = a1 + da * 14.0
			var walk1 := _flat(lip - a1).length()
			lip.y = a1.y - walk1 * _r(0.04, 0.12)
			var d := _flat(b1 - lip).normalized()
			if d.length() < 0.5: d = da
			var rest := maxf(_flat(b1 - lip).length() - r * 2.0, 10.0)
			var dep: float = lip.y - b1.y - rest * _r(0.04, 0.12)
			if kind == "camino": dep = _r(15, 34)
			if dep < 15.0 or gap_h < 8.0: return {}
			_tube(c, _curve(a1, da, lip, -d, SAFE_SLOPE))
			var ex := _well(c, lip, dep, r, d)
			var ed := ex + d * maxf(r, 6.0) * 1.7
			_tube(c, PackedVector3Array([ex, ed]))
			_descend(c, ed, d, b1, db, 0, false)
			c.drops += 1
		"strettoia":
			_descend(c, a1, da, b1, db, 1, false)
		"fiume":
			_descend(c, a1, da, b1, db, 2, false)
		_:
			_descend(c, a1, da, b1, db, 0, tries < 20 and _rng.randf() < Bal.SAFE_CLIMBS)
	if c.outlet == "volta":
		c.prims.append([b1,b0,small,small,0.,0.,true])
		c.edges.append([b1,-db,small])
		c.drops += 1
	else:
		c.prims.append([b1, b0, 2.9 if mode == 0 else small, 2.9 if mode == 0 else small, 0.5, 0.0])
	c.pts.append(b0)
	return c

func _branch(i: int) -> void:
	var H: Dictionary = halls[i]
	var h := _port(i, _r(0, TAU))
	var f := Vector3(H.pos.x, H.floor + 1.3, H.pos.z)
	var p: Vector3 = f + _dir(h) * H.r * 0.6
	var pr := []
	var a := h
	for k in _rng.randi_range(1, 3):
		var l: float = _r(9, 17) + (H.r * 0.9 if k == 0 else 0.0)
		var q: Vector3 = p + _dir(a) * l + Vector3.UP * (0.0 if k == 0 else l * _r(-0.35, 0.3))
		pr.append([p, q, _r(1.9, 3.0), _r(1.9, 3.0), 0.5, 0.0])
		p = q
		a += _r(-0.8, 0.8)
	var e: Vector3 = p + _dir(a) * 3.0
	pr.append([p, e, 4.2, 3.4, 0.45, 0.0])
	if _hits(pr, i, i, 0) > 0: return
	for q in pr:
		_prim(q[0], q[1], q[2], q[3], q[4], q[5])
		_occupy(q[0], q[2] * 1.3); _occupy(q[1], q[3] * 1.3)
	H.ports.append(h)
	_cache(e, true)

## Sale di ogni misura infilate nelle gallerie, cosi' i tunnel restano brevi. Il pavimento della sala e' lo stesso
## piano inclinato della galleria (te >= 100: non si ferma alle estremita'), quindi non nascono gradini.
func _rooms() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = hash([seed_v, level, "sale"])
	for li in links.size():
		var l: Dictionary = links[li]
		if l.has("settore"): continue
		if l.kind == "fiume" or l.kind == "strettoia": continue
		var pts: PackedVector3Array = l.pts
		var acc := PackedFloat32Array([0.0])
		for i in range(1, pts.size()): acc.append(acc[i - 1] + pts[i].distance_to(pts[i - 1]))
		var total := acc[acc.size() - 1]
		var from: float = halls[l.a].r * 0.9          # fin qui si e' ancora nella hall di partenza
		var end: float = total - halls[l.b].r * 0.9
		var s := from + _spacing(g)
		while s < end - Bal.TUNNEL.x:
			var x := g.randf()
			var r := g.randf_range(5.5, 7.5) if x < Bal.ROOMS.x else (g.randf_range(7.5, 11.5) if x < Bal.ROOMS.y else g.randf_range(11.5, 18.0))
			if variety>1: r=maxf(5.,r*_factor(g.randf()))
			var fl := g.randf_range(0.2, 0.5)
			var long := g.randf_range(0.15, 0.75)
			var off := g.randf_range(-0.35, 0.35)
			var te := g.randf_range(0.7, 1.4) if g.randf() < 0.4 else 0.0
			if l.safe: te = 0.0      # i gradoni si sommerebbero alla pendenza
			var done := false
			while r > 4.8 and not done:
				done = _room(li, acc, s + r * 0.6, r, long, fl, off, te, g)
				if not done: r *= 0.78
			s += (r * (1.6 + long) if done else 4.0) + (_spacing(g) if done else 0.0)

static func _along(pts: PackedVector3Array, acc: PackedFloat32Array, s: float) -> Vector3:
	var i := 1
	while i < acc.size() - 1 and acc[i] < s: i += 1
	return pts[i - 1].lerp(pts[i], clampf((s - acc[i - 1]) / maxf(acc[i] - acc[i - 1], 0.001), 0.0, 1.0))

func _room(li: int, acc: PackedFloat32Array, s: float, r: float, long: float, fl: float, off: float, te: float, g: RandomNumberGenerator) -> bool:
	var l: Dictionary = links[li]
	var pts: PackedVector3Array = l.pts
	var h := r * long
	if s - h < 0.0 or s + h > acc[acc.size() - 1]: return false
	var a := _along(pts, acc, s - h)
	var b := _along(pts, acc, s + h)
	# dove la via e' ripida (pozzi, gradoni) o curva stretta il pavimento non combacerebbe
	var flat := _flat(b - a).length()
	if flat < h * 1.7 or absf(b.y - a.y) > flat * 0.75: return false
	var slope := (b.y - a.y) / flat
	var fwd := _flat(b - a) / flat
	for k: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		var q := _along(pts, acc, clampf(s + k * (h + r), 0.0, acc[acc.size() - 1]))
		if absf(a.y + (q - a).dot(fwd) * slope - q.y) > (0.45 if l.safe else 0.9): return false
	var side := Vector3(-fwd.z, 0, fwd.x) * off * r
	var up := Vector3.UP * (r * fl - 1.45)
	var A := a + side + up
	var B := b + side + up
	var mid := (A + B) * 0.5
	var R := r * 1.3 + 2.0
	for q: Vector3 in l.get("gaps", []):      # una sala sopra una voragine offrirebbe un giro a piedi
		if q.distance_to(mid) < h + R + 9.0: return false
	# la propria galleria qui dentro va bene, un altro suo giro no
	for i in pts.size():
		if absf(acc[i] - s) > h + R + 5.0 and pts[i].distance_to(mid) < h + R + 4.0: return false
	for c: Vector3 in [A, mid, B]:
		var ca := _bcell(c - Vector3.ONE * R)
		var cb := _bcell(c + Vector3.ONE * R)
		for x in range(ca.x, cb.x + 1):
			for y in range(ca.y, cb.y + 1):
				for z in range(ca.z, cb.z + 1):
					for e in _busy.get(Vector3i(x, y, z), []):
						if e[2] != -2 - li and c.distance_to(e[0]) < R + e[1]: return false
	_prim(A, B, r, r * g.randf_range(0.85, 1.0) if absf(slope) < 0.05 else r, fl, 100.0 + te)
	for c: Vector3 in [A, mid, B]: _occupy(c, r * 1.3, -2 - li)
	if r > 7.0:      # colonne: quelle sulla via le toglie _clear_passages
		for k in g.randi_range(0, 3):
			_solid(mid + _dir(g.randf() * TAU) * r * g.randf_range(0.5, 0.85), Vector3(g.randf_range(1.0, 2.4), r * 1.7, g.randf_range(1.0, 2.4)), g.randf() * PI)
	var fy := (a.y + b.y) * 0.5 - 1.45
	rooms.append({"pos": Vector3(mid.x, fy + r * 0.42, mid.z), "floor": fy, "r": r, "link": li, "band": halls[l.a].band, "h": g.randf() * TAU, "fwd": fwd, "slope": slope, "lake": false})
	if r > 6.5 and g.randf() < Bal.ROOM_CACHE: _cache(Vector3(mid.x, fy + 1.5, mid.z) + side.normalized() * r * 0.6)
	return true

# ----- buchi e nicchie

var _shaft := {}                  ## primitive verticali da tenere sgombre
var marks := {}                   ## cella -> [[punto vicino al pavimento, 1 = orlo di un buco, 2 = nicchia da scalare]]
var _spot_grid := {}              ## cella da 64 m -> hall e sale

func _mark(p: Vector3, kind: int) -> void:
	var k := cell(p)
	if not marks.has(k): marks[k] = []
	marks[k].append([p, kind])

func _file(X: Dictionary) -> void:
	var k := Vector3i((X.pos / 64.0).floor())
	if not _spot_grid.has(k): _spot_grid[k] = []
	_spot_grid[k].append(X)

func _floor_at(X: Dictionary, p: Vector3) -> float:
	if not X.has("fwd"): return X.floor
	return X.floor + (p - X.pos).dot(X.fwd) * float(X.slope)

## I collegamenti che passano per una hall o sala.
func _through(X: Dictionary, hi: int) -> Array:
	var out := []
	if X.has("link"):      # la sua galleria e quelle che partono dalle stesse hall
		var me: Dictionary = links[X.link]
		for l in links:
			if l.a == me.a or l.b == me.b or l.a == me.b or l.b == me.a: out.append(l.pts)
		return out
	for l in links:
		if l.a == hi or l.b == hi: out.append(l.pts)
	return out

static func _way_off(p: Vector3, ways: Array) -> float:
	var d := 1e9
	for w: PackedVector3Array in ways:
		for i in range(1, w.size()):
			if absf(w[i].x - p.x) > 45.0 or absf(w[i].z - p.z) > 45.0: continue
			d = minf(d, Geometry3D.get_closest_point_to_segment(p, w[i - 1], w[i]).distance_to(p))
	return d

## Vero se una sfera non tocca nulla, a parte cio' che sta dentro le sale indicate.
func _free(p: Vector3, R: float, homes: Array) -> bool:
	var a := _bcell(p - Vector3.ONE * R)
	var b := _bcell(p + Vector3.ONE * R)
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				for e in _busy.get(Vector3i(x, y, z), []):
					if p.distance_to(e[0]) >= R + e[1]: continue
					var mine := false
					for H in homes: mine = mine or e[0].distance_to(H.pos) < H.r * 1.7 + 2.0
					if not mine: return false
	return true

## Buchi a strapiombo nel pavimento: scendono dritti in una sala nuova, che puo' bucarsi ancora
## e alla fine ritrova la rete con una breve galleria. Sono la via veloce, per chi ha picchetti e corda.
func _holes() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = hash([seed_v, level, "buchi"])
	var all: Array[Dictionary] = halls + rooms
	for X in all: _file(X)
	for i in range(tops.size(), all.size()):
		var X := all[i]
		if i in range(fin0(), halls.size()) or X.lake or X.r < 7.0: continue
		var odds: float = Bal.HOLES.x if i < halls.size() else (Bal.HOLES.y if links[X.link].safe else Bal.HOLES.z)
		if g.randf() > odds: continue
		for t in 9:
			if _hole(X, i, g): break

func _hole(first: Dictionary, hi: int, g: RandomNumberGenerator) -> bool:
	var X := first
	var ways := _through(X, hi)
	var chain := []
	for k in 3:
		var got := {}
		for t in 10:
			var hr := g.randf_range(1.9, 3.1)
			var p: Vector3 = X.pos + _dir(g.randf() * TAU) * X.r * g.randf_range(0.25, 0.65)
			p.y = _floor_at(X, p)
			var dep := g.randf_range(Bal.HOLE_DROP.x, Bal.HOLE_DROP.y)
			var zr := g.randf_range(5.5, 12.0)
			if _way_off(p + Vector3.UP * 1.45, ways) < hr + 3.4: continue
			var o := _dir(g.randf() * TAU) * zr * 0.4
			var Z := {"pos": Vector3(p.x + o.x, p.y - dep + zr * 0.42, p.z + o.z), "floor": p.y - dep, "r": zr, "band": X.band, "h": g.randf() * TAU, "lake": false, "link": links.size()}
			if not _free(Z.pos, zr * 1.3 + 2.5, []): continue
			var ok := true
			var y := 5.0
			while ok and y < dep - zr:
				ok = _free(p + Vector3.DOWN * y, hr * 1.3 + 2.0, [X])
				y += 5.0
			if ok: got = {"p": p, "r": hr, "Z": Z}; break
		if got.is_empty(): return false
		chain.append(got)
		X = got.Z
		ways = [PackedVector3Array([got.p + Vector3.UP * 3.0, got.p + Vector3.DOWN * 40.0])]      # il prossimo buco non sotto questo
		if (k > 0 or g.randf() < 0.6) and _hole_exit(chain, first, hi): return true
	return false

func _hole_exit(chain: Array, first: Dictionary, hi: int) -> bool:
	var Z: Dictionary = chain[-1].Z
	var near := []
	var c := Vector3i((Z.pos / 64.0).floor())
	for x in range(-2, 3):
		for y in range(-1, 2):
			for z in range(-2, 3):
				for W in _spot_grid.get(c + Vector3i(x, y, z), []):
					var d: float = _flat(W.pos - Z.pos).length() - W.r - Z.r
					if d < 9.0 or d > 105.0 or W.lake or first.floor - W.floor < 14.0: continue
					var dy: float = Z.floor - W.floor
					if dy > d * 0.1 + Bal.LEDGE_DROP.y or dy < -4.0: continue
					near.append([d, W])
	near.sort_custom(func(u, v): return u[0] < v[0])
	for i in mini(7, near.size()):
		var W: Dictionary = near[i][1]
		if _settori and _settori.attraversa(hi if hi < halls.size() else int(links[first.link].a)): continue
		var da := _flat(W.pos - Z.pos).normalized()
		var a0: Vector3 = Vector3(Z.pos.x, Z.floor + 1.45, Z.pos.z) + da * Z.r * 0.5
		var a1: Vector3 = Vector3(Z.pos.x, Z.floor + 1.45, Z.pos.z) + da * (Z.r * 1.1 + 2.0)
		var b1: Vector3 = W.pos - da * (W.r * 1.1 + 2.0)
		b1.y = _floor_at(W, b1) + 1.45
		var b0: Vector3 = W.pos - da * W.r * 0.5
		b0.y = _floor_at(W, b0) + 1.45
		var t := {"prims": [[a0, a1, 2.9, 2.9, 0.5, 0.0]], "pts": PackedVector3Array([a0]), "climb": 0.0, "caches": [], "edges": [], "falls": [], "runs": [], "drops": 0, "gaps": [], "rims": []}
		_descend(t, a1, da, b1, -da, 0, false)
		t.prims.append([b1, b0, 2.9, 2.9, 0.5, 0.0])
		t.pts.append(b0)
		var ok := true
		for q in t.prims:
			for s: float in [0.0, 0.5, 1.0]:
				var p: Vector3 = q[0].lerp(q[1], s)
				ok = ok and _free(p, lerpf(q[2], q[3], s) * 1.3 + 2.0, [W])
			if not ok: break
		if not ok: continue
		_dig(chain, t, W, hi)
		return true
	return false

func _dig(chain: Array, t: Dictionary, W: Dictionary, hi: int) -> void:
	var li := links.size()
	var tag := -2 - li
	var pts := PackedVector3Array()
	for h in chain:
		var Z: Dictionary = h.Z
		var top: Vector3 = h.p + Vector3.UP * 1.2
		var bot := Vector3(h.p.x, Z.floor + 2.5, h.p.z)
		_shaft[_pa.size()] = true
		_prim(top, bot, h.r, h.r * 1.1)
		for i in int((top.y - bot.y) / 5.0): _occupy(top + Vector3.DOWN * i * 5.0, h.r * 1.3, tag)
		var d: Vector3 = _dir(Z.h) * Z.r * 0.25
		_prim(Z.pos - d, Z.pos + d, Z.r, Z.r * 0.93, 0.42)
		_occupy(Z.pos, Z.r * 1.4, tag)
		rooms.append(Z)
		_file(Z)
		pts.append(top)
		pts.append(bot)
		for i in 7: _mark(h.p + _dir(TAU * i / 7.0) * (h.r + 0.7) + Vector3.UP * 1.2, 1)
	for q in t.prims:
		if q.size() > 6: _shaft[_pa.size()] = true
		_prim(q[0], q[1], q[2], q[3], q[4], q[5])
		for s in maxi(1, ceili(q[0].distance_to(q[1]) / 10.0)): _occupy(q[0].move_toward(q[1], 5.0 + s * 10.0), maxf(q[2], q[3]) * 1.3 + 1.0, tag)
	for c in t.caches: _cache(c)
	_rims(t.edges, t.rims)
	pts.append_array(t.pts)
	var from: int = hi if hi < halls.size() else links[rooms[hi - halls.size()].link].a
	var to: int = links[W.link].b if W.has("link") else halls.find(W)
	links.append({"a": from, "b": to, "kind": "buco", "safe": false, "hidden": false, "pts": pts, "climb": 0.0, "drops": chain.size() + t.drops, "gaps": t.gaps})

## Nicchie in alto sulle pareti: si raggiungono solo scalando e non portano piu' in basso.
## Spesso nascondono risorse buone; alcune proseguono in un camino verso una seconda nicchia, sempre ricca.
var niches: Array[Dictionary] = []
func _niches() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = hash([seed_v, level, "nicchie"])
	var all: Array[Dictionary] = halls + rooms
	for i in range(tops.size(), all.size()):
		var X := all[i]
		if i in range(fin0(), halls.size()) or X.r < 6.5: continue
		if g.randf() > (Bal.NICHES.x if i < halls.size() else Bal.NICHES.y): continue
		var ways := _through(X, i)
		for t in 6:
			var hgt: float = maxf(5.0, X.r * g.randf_range(0.6, 0.98))
			var dy: float = hgt - X.r * 0.42
			var hz := sqrt(maxf(X.r * X.r - dy * dy, 1.0))
			var d := _dir(g.randf() * TAU)
			var r := g.randf_range(2.8, 4.6)
			var fy: float = X.floor + hgt
			var c := Vector3(X.pos.x, fy + r * 0.42, X.pos.z) + d * (hz * 1.12 + r * 0.6 + 2.5)
			if not _free(c, r * 1.3 + 2.0, [X]) or _way_off(c, ways) < r * 1.3 + 6.0: continue
			var lip := Vector3(X.pos.x, fy + 1.0, X.pos.z) + d * hz
			_prim(lip - d * hz * 0.25, Vector3(c.x, fy + 1.0, c.z), 2.0, 2.0, 0.5)
			_prim(c, c + d, r, r * 0.9, 0.42)
			_occupy(c, r * 1.4, -1)
			_solid(lip + Vector3.DOWN * 2.0, Vector3(2.4, 0.8, 2.4), 0.0)
			for s: float in [-1.0, 0.0, 1.0]: _mark(Vector3(lip.x, fy + 1.0, lip.z) + d * 1.6 + Vector3(-d.z, 0, d.x) * s, 2)
			var end := c + d * r * 0.4
			var up := g.randf_range(9.0, 15.0)
			var c2 := c + d * (r + 1.0) + Vector3.UP * (up + 2.0)
			var more := g.randf() < 0.35 and _free(c2, 6.0, [X]) and _free(c + Vector3.UP * up * 0.6, 4.0, [X])
			if more:
				_shaft[_pa.size()] = true
				_prim(c, c + Vector3.UP * up, 1.9, 1.8)
				_prim(c + Vector3.UP * up, c2, 2.0, 2.0, 0.5)
				_prim(c2, c2 + d * 2.0, 3.4, 3.0, 0.42)
				_occupy(c2, 5.0, -1)
				_occupy(c + Vector3.UP * up * 0.5, 4.0, -1)
				end = c2 + d * 1.5
			if more or g.randf() < Bal.TREASURE: _treasure(end, more, g)
			elif g.randf() < 0.5: _cache(end)
			niches.append({"pos": end, "lip": lip, "h": hgt + (up if more else 0.0), "from": X.pos})
			break

func _treasure(p: Vector3, best: bool, g: RandomNumberGenerator) -> void:
	var it := {"bullets": g.randi_range(16, 36), "shells": g.randi_range(6, 14), "battery": 1, "piton": g.randi_range(3, 6)}
	if g.randf() < 0.6: it["bandage"] = g.randi_range(1, 2)
	if g.randf() < 0.5: it["ration"] = 1
	if g.randf() < 0.35: it["rope"] = 1
	var lt := []
	for i in g.randi_range(2, 3) + int(best): lt.append(g.randi_range(0, Bal.LOOT.size() - 1))
	caches.append({"pos": p, "kind": "crate", "items": it, "loot": lt, "yaw": g.randf() * TAU, "rich": true})

## Il percorso a piedi piu' corto da un'entrata al rifugio piu' vicino, usando solo discese sicure.
func _route(start := 0) -> void:
	var dist := {start: 0.0}
	var from := {}
	# Dijkstra: la quota e l'ordine degli id non stabiliscono più la progressione.
	var adiacenze := {}
	for l in links:
		if not l.safe: continue
		if not adiacenze.has(l.a): adiacenze[l.a] = []
		adiacenze[l.a].append(l)
	var aperti := {start:true}
	var k := -1
	while not aperti.is_empty():
		var i: int = aperti.keys()[0]
		for j in aperti:
			if dist[j]<dist[i] or (dist[j]==dist[i] and j<i): i=j
		aperti.erase(i)
		if i >= fin0() and (gates.is_empty() or not gate_of(false, i - fin0()).is_empty()):
			k = i
			break
		for l in adiacenze.get(i,[]):
			var d: float = dist[i] + length_of(l.pts)
			if d < dist.get(l.b, INF):
				dist[l.b] = d
				from[l.b] = l
				aperti[l.b] = true
	var fin := maxi(k - fin0(), 0)
	var seq := []
	while k != start and from.has(k):
		seq.push_front(from[k]); k = from[k].a
	path = PackedVector3Array([tops[start]])
	for l in seq: path.append_array(l.pts)
	exit_pos = fins[fin]
	path.append(exit_pos)
	var G := gate_of(false, fin)
	if not G.is_empty():
		exit_pos = G.o
		path.append(G.door)
		path.append(G.o)
	if not away.is_empty(): return
	for i in tops.size():
		var to: Vector3 = tops[i] + _dir(halls[i].h)
		for l in links:
			if l.a == i and l.safe: to = l.pts[0]; break
		away.append(path[1] if i == start else to)

static func length_of(p: PackedVector3Array) -> float:
	var t := 0.0
	for i in range(1, p.size()): t += p[i].distance_to(p[i - 1])
	return t

# ------------------------------------------------------------------- acqua

## Fiumi: punti ogni 2 m lungo l'asse. push = corrente che trascina verso valle.
func _add_river(pts: PackedVector3Array, w: float, push: bool, first: bool, last: bool) -> void:
	if pts.size() < 2: return
	# si ferma poco oltre gli imbocchi: nelle hall il pavimento e' troppo mosso per un nastro
	pts = pts.duplicate()
	if first: pts[0] = pts[1].lerp(pts[0], 0.35)
	if last: pts[pts.size() - 1] = pts[pts.size() - 2].lerp(pts[pts.size() - 1], 0.35)
	var out := PackedVector3Array([pts[0]])
	for i in range(1, pts.size()):
		var n := maxi(1, int(round(pts[i].distance_to(pts[i - 1]) / 2.0)))
		for k in range(1, n + 1): out.append(pts[i - 1].lerp(pts[i], float(k) / n))
	rivers.append({"pts": out, "w": w, "push": push, "edge": not last})

## Livello dei laghi: appena sotto il punto piu' basso della riva, cosi' l'acqua non trabocca mai.
func _fill_lakes() -> void:
	for H in halls:
		if not H.lake: continue
		var c: Vector3 = Vector3(H.pos.x, H.floor + 1.5, H.pos.z) + _dir(H.h) * H.r * 0.1
		var bed := drop(c, 8.0).y
		var best := {}
		for f: float in [0.8, 0.7, 0.6, 0.5, 0.4]:
			var rr: float = H.r * f
			var low := 1e9
			for k in 20:
				var q: Vector3 = c + _dir(TAU * k / 20.0) * rr
				if sdf(q) > -0.2: continue
				low = minf(low, drop(q, 8.0).y)
			if low < 1e8 and low - 0.12 - bed > best.get("dep", 0.45):
				best = {"dep": low - 0.12 - bed, "y": low - 0.12, "r": rr}
		if best.is_empty(): continue
		var lk := {"pos": Vector3(c.x, best.y, c.z), "r": best.r, "fall": PackedVector3Array()}
		lakes.append(lk)
		if H.has("spring"):
			# la cascata parte dal labbro del cunicolo da cui esce l'acqua
			var sp: Array = H.spring
			for k in 60:
				var q: Vector3 = sp[1].lerp(sp[0], k / 59.0)
				if sdf(q) > -0.3: continue
				var fl := drop(q, 14.0)
				if q.y - fl.y > 2.6:
					lk.fall = PackedVector3Array([sp[1].lerp(q, 0.2) + Vector3.DOWN * 0.7, q + Vector3.DOWN * 0.6, Vector3(q.x, minf(fl.y, best.y), q.z) + _flat(q - sp[1]).normalized() * 0.7])
					break

## Cunicoli in alto da cui l'acqua cade nei laghi: troppo stretti e ripidi per passarci.
func _springs() -> void:
	for i in halls.size():
		var H: Dictionary = halls[i]
		if not H.lake or _rng.randf() > 0.6: continue
		var h := _port(i, _r(0, TAU), 0.5)
		var c := Vector3(H.pos.x, H.floor + _r(6.0, 8.5), H.pos.z)
		var a: Vector3 = c + _dir(h) * H.r * 0.6
		var b: Vector3 = c + _dir(h) * (H.r * 1.5 + 3.0) + Vector3.UP * 2.0
		if _hits([[a, b, 1.3, 1.3]], i, i, 0) > 0: continue
		_prim(a, b, 1.3, 1.1, 0.0)
		H.spring = [a, b]

func _index_water() -> void:
	for i in rivers.size():
		var p: PackedVector3Array = rivers[i].pts
		for j in p.size() - 1:
			var a := cell(p[j] - Vector3(2.5, 3, 2.5))
			var b := cell(p[j] + Vector3(2.5, 3, 2.5))
			for x in range(a.x, b.x + 1):
				for y in range(a.y, b.y + 1):
					for z in range(a.z, b.z + 1):
						var k := Vector3i(x, y, z)
						if not _iw.has(k): _iw[k] = PackedInt32Array()
						_iw[k].append(i << 16 | j)

func river_points(k: Vector3i) -> PackedInt32Array:
	return _iw.get(k, _none)

## Acqua nel punto p (i piedi): x = profondita' sopra i piedi, yzw = corrente.
func water_at(p: Vector3) -> Vector4:
	if flow != null:
		for l in lakes:
			if p.y < l.pos.y and p.y > l.pos.y - 5.0 and Hydrology.lake_contains(l,p):
				return Vector4(l.pos.y-p.y,0,0,0)
		return flow.at(p)
	# Durante il layout conserva le esclusioni originali per non alterare il seed.
	for l in lakes:
		if p.y < l.pos.y and p.y > l.pos.y - 5.0 and Vector2(p.x - l.pos.x, p.z - l.pos.z).length() < l.r:
			return Vector4(l.pos.y - p.y, 0, 0, 0)
	var bd := 1e9
	var bk := -1
	for k in river_points(cell(p)):
		var d: float = rivers[k >> 16].pts[k & 0xffff].distance_squared_to(p)
		if d < bd: bd = d; bk = k
	if bk < 0:
		var c := cove_at(p + Vector3.UP * 0.25)
		return Vector4(0.08, 0, 0, 0) if not c.is_empty() and coves[c[1]].wet else Vector4.ZERO
	var R: Dictionary = rivers[bk >> 16]
	var j := bk & 0xffff
	var q: Vector3 = R.pts[j]
	if _flat(p - q).length() > R.w + 0.6 or absf(p.y - q.y + 1.2) > 1.2: return Vector4.ZERO
	if not R.push: return Vector4(0.1, 0, 0, 0)
	var f: Vector3 = (R.pts[j + 1] - q).normalized() * Bal.RIVER_PUSH
	if R.edge: f *= clampf((R.pts.size() - 6 - j) / 5.0, 0.0, 1.0)      # prima di un salto la corrente si calma: non butta di sotto
	return Vector4(0.4, f.x, f.y, f.z)

## Quanto si sente l'acqua da qui: 0..1.
func water_near(p: Vector3) -> float:
	var v := 0.0
	if flow != null:
		for h in flow.impacts:
			v = maxf(v, minf(h.v/12.0,1.0) * (1.0 - p.distance_to(h.p)/32.0))
	for l in lakes:
		if not l.fall.is_empty():
			v = maxf(v, 1.0 - l.fall[2].distance_to(p) / 34.0)
	for k in river_points(cell(p)):
		v = maxf(v, 0.75 if rivers[k >> 16].push else 0.3)
	return clampf(v, 0.0, 1.0)

func _cache(p: Vector3, rich := false) -> void:
	var it := {"piton": _rng.randi_range(2, 5)}
	if _rng.randf() < 0.3: it["rope"] = 1
	if _rng.randf() < 0.12: it["ladder"] = 1
	if _rng.randf() < 0.4: it["ration"] = 1
	if _rng.randf() < 0.3: it["bandage"] = 1
	if _rng.randf() < 0.45: it["battery"] = 1
	var lt := []
	for i in (_rng.randi_range(1, 3) if rich else (1 if _rng.randf() < 0.5 else 0)):
		lt.append(_rng.randi_range(0, Bal.LOOT.size() - 1))
	caches.append({"pos": p, "kind": "corpse" if _rng.randf() < 0.6 else "crate", "items": it, "loot": lt, "yaw": _r(0, TAU)})

# --------------------------------------------------------- rocce e crateri

## Rocce sporgenti, crateri e buchi. RNG separato e ultimo passo: la rete non cambia.
## Restano lontani dai collegamenti, cosi' nessuna discesa viene chiusa o interrotta.
func _rubble() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = hash([seed_v, level, "rocce"])
	var keep := _posts()
	for c in caches: keep.append(c.pos)
	for r in rests: keep.append(r.pos)
	keep.append_array(braziers)
	keep.append_array(heaps)
	for n in niches: keep.append(n.lip)
	var wide: Array[Dictionary] = halls + rooms      # indice oltre le hall: sala di galleria
	# tratti dei collegamenti per cella: cercarli tutti per ogni sala costava due terzi della generazione
	var grid := {}
	var count := 0
	for l in _walk_space:
		var pts: PackedVector3Array = l.pts
		for i in range(1, pts.size()):
			var lo := _bcell(pts[i - 1].min(pts[i]))
			var up := _bcell(pts[i - 1].max(pts[i]))
			count += 1
			for x in range(lo.x, up.x + 1):
				for y in range(lo.y, up.y + 1):
					for z in range(lo.z, up.z + 1):
						var k := Vector3i(x, y, z)
						if not grid.has(k): grid[k] = []
						grid[k].append([pts[i - 1], pts[i], count])
	for hi in wide.size():
		var H: Dictionary = wide[hi]
		var hr: float = H.r
		var hp: Vector3 = H.pos
		var segs := []
		var reach := Vector3.ONE * (hr * 1.6 + 14.0)
		var ca := _bcell(hp - reach)
		var cb := _bcell(hp + reach)
		var seen := {}
		for x in range(ca.x, cb.x + 1):
			for y in range(ca.y, cb.y + 1):
				for z in range(ca.z, cb.z + 1):
					for e in grid.get(Vector3i(x, y, z), []):
						if seen.has(e[2]): continue
						seen[e[2]] = true
						if Geometry3D.get_closest_point_to_segment(hp, e[0], e[1]).distance_to(hp) < reach.x: segs.append(e)
		var near := PackedVector3Array()
		for k in keep:
			if k.distance_to(hp) < hr * 2.0 + 8.0: near.append(k)
		var free := func(p: Vector3, m: float) -> bool:
			for s in segs:
				if Geometry3D.get_closest_point_to_segment(p, s[0], s[1]).distance_to(p) < m + 2.6: return false
			for k in near:
				if k.distance_to(p) < m + 2.5: return false
			for l in lakes:
				if Vector2(l.pos.x - p.x, l.pos.z - p.z).length() < l.r + m + 1.5 and absf(l.pos.y - p.y) < 12.0: return false
			return true
		for i in int(hr * Bal.ROCKS):
			# il quadrato rende comuni i piccoli e rari i grandi
			var big := pow(g.randf(), 2.2)
			var wall := g.randf() < 0.4
			var hole := g.randf() < 0.33
			var size := lerpf(0.8, 3.0, big)
			var a := g.randf() * TAU
			var up := g.randf_range(-0.1, 0.8)
			var q := Vector3(g.randf_range(0.7, 1.3), g.randf_range(0.7, 1.7), g.randf_range(0.7, 1.3))
			var yaw := g.randf() * PI
			var well := g.randf() < 0.25
			var away := sqrt(g.randf()) * hr * 0.95
			var p := Vector3.ZERO
			if wall:
				var d := Vector3(cos(a), up, sin(a)).normalized()
				var t := march(hp, d, hr * 2.0)
				if t < 3.0: continue
				p = hp + d * t
				if hole: p += d * size * 0.35
			else:
				var o := hp + _dir(a) * away
				if sdf(o) > -1.0: continue
				p = drop(o, hr * 2.5)
				if sdf(p + Vector3.DOWN * 0.6) < 0.0: continue
			if not free.call(p, size * 1.4): continue
			if hole:
				var deep := Vector3.ZERO
				if not wall and size > 1.6 and well: deep = Vector3.DOWN * g.randf_range(2.5, 4.5)
				var c := p if wall else p + Vector3.UP * size * 0.25
				_prim(c, c + deep + Vector3.DOWN * 0.01, size, size * 0.8)
				var n := _pa.size() - 1
				_insert(_ip, n, AABB(c, Vector3.ZERO).expand(c + deep).grow(size * 1.4 + 3.5))
			else:
				var r := q * size
				if not wall:      # dal pavimento spunta per meta' abbondante
					r.y *= 1.25
					p += Vector3.UP * r.y * 0.3
				_solid(p, r, yaw)
				var m := maxf(r.x, r.z)
				_insert(_is, _sc.size() - 1, AABB(p - Vector3(m, r.y, m), Vector3(m, r.y, m) * 2.0).grow(2.0))
			if size > 0.9: hides.append({"pos": p, "r": size, "hall": hi, "solid": -1 if hole else _sc.size() - 1})

## Pieghe nei tunnel: sacche nel soffitto e conche basse a lato del pavimento. Da li' sbucano i nemici.
## RNG a parte. Le conche hanno bordi dolci (si attraversano a piedi) e non toccano mai acqua, casse o ristori.
var nooks := {}                   ## cella -> [[fondo, imbocco, verso della roccia]]
func _folds() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = hash([seed_v, level, "pieghe"])
	var keep := _posts()
	for c in caches: keep.append(c.pos)
	for r in rests: keep.append(r.pos)
	keep.append_array(braziers)
	keep.append_array(heaps)
	for l in links:
		if l.kind == "fiume" or l.kind == "buco" or l.get("settore","") in ["risalita","verticale"]: continue
		var pts: PackedVector3Array = l.pts
		var left := g.randf_range(8.0, 16.0)
		for i in range(1, pts.size()):
			var len := pts[i].distance_to(pts[i - 1])
			while left < len:
				var q := pts[i - 1].lerp(pts[i], left / len)
				left += g.randf_range(Bal.FOLD_STEP.x, Bal.FOLD_STEP.y)
				var roof := g.randf() < 0.6
				var a := g.randf() * TAU
				var r := g.randf_range(0.9, 1.4) if roof else g.randf_range(2.0, 2.5)
				var deep := g.randf_range(1.0, 2.2)
				if sdf(q) > -0.8: continue
				var up := Vector3.UP if roof else Vector3.DOWN
				var t := march(q if roof else q + Vector3(cos(a), 0, sin(a)) * 1.5, up, 9.0)
				if t < 0.6: continue
				var p := q + up * t
				if not roof: p = q + Vector3(cos(a), 0, sin(a)) * 1.5 + up * t
				# serve roccia piena oltre la piega, o si sfonda in un altro passaggio
				if sdf(p + up * ((deep + r) if roof else 1.2)) < 1.2: continue
				if water_at(p - up * 0.3).x > 0.0 or water_near(p) > 0.25: continue
				var ok := true
				for k in keep: ok = ok and k.distance_to(p) > 5.0
				if not ok: continue
				var c0 := p if roof else p + Vector3.UP * r * 0.66
				var c1 := p + up * deep if roof else c0 + Vector3.DOWN * 0.01
				_prim(c0, c1, r, r * 0.85 if roof else r)
				_insert(_ip, _pa.size() - 1, AABB(c0, Vector3.ZERO).expand(c1).grow(r * 1.4 + 3.5))
				var bed := c1 + up * r * (0.5 if roof else 0.9)
				var k0 := cell(p)
				if not nooks.has(k0): nooks[k0] = []
				nooks[k0].append([bed, p - up * 0.7, up])
			left -= len

## Pieghe entro una certa distanza (al massimo 16 m).
func nooks_near(p: Vector3, r: float) -> Array:
	var out := []
	var c := cell(p)
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				for n in nooks.get(c + Vector3i(x, y, z), []):
					if n[1].distance_to(p) < r: out.append(n)
	return out

## Pericolo da 0 a 1: cresce scendendo, da un livello all'altro, e nei livelli lunghi arriva piu' in alto.
func danger(y: float) -> float:
	return clampf(minf(Bal.DANGER_LEVEL * (level - 1), 0.5) + clampf(-y / depth, 0.0, 1.0) * minf(1.0, sqrt(size)), 0.0, 1.0)

## Funghi blu lungo le discese sicure: al buio ci si orienta con quelli. L'altezza vera la trova il blocco.
var _trail := {}
func _mark_trail() -> void:
	for l in links:
		if not l.safe: continue
		var pts: PackedVector3Array = l.pts
		var left := 0.0
		for i in range(1, pts.size()):
			var len := pts[i].distance_to(pts[i - 1])
			while left < len:
				var p := pts[i - 1].lerp(pts[i], left / len)
				var k := cell(p)
				if not _trail.has(k): _trail[k] = PackedVector3Array()
				_trail[k].append(p)
				left += Bal.TRAIL_STEP
			left -= len

## Vero lungo la discesa a piedi, quella segnata dai funghi blu.
func on_trail(p: Vector3) -> bool:
	var k := cell(p)
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				for q in trail_of(k + Vector3i(x, y, z)):
					if q.distance_squared_to(p) < 196.0: return true
	return false

func trail_of(k: Vector3i) -> PackedVector3Array:
	return _trail.get(k, PackedVector3Array())

# ------------------------------------------------------------------- indice

## Toglie colonne e cenge che tapperebbero una galleria. Usa l'indice delle primitive gia' pronto.
func _clear_passages() -> void:
	for i in range(_sc.size() - 1, -1, -1):
		var seen := {}
		var g := _sr[i] + Vector3.ONE * 3.3
		var a := cell(_sc[i] - g)
		var b := cell(_sc[i] + g)
		for x in range(a.x, b.x + 1):
			for y in range(a.y, b.y + 1):
				for z in range(a.z, b.z + 1):
					for j in prims_of(Vector3i(x, y, z)): seen[j] = true
		for j in seen:
			if not _shaft.has(j) and (_fl[j] <= 0.0 or minf(_ra[j], _rb[j]) > 5.3):
				continue
			var t := clampf((_sc[i] - _pa[j]).dot(_ab[j]) * _il[j], 0.0, 1.0)
			var q := _pa[j] + _ab[j] * t - _sc[i]
			var s := _sr[i] + Vector3.ONE * (minf(maxf(_ra[j], _rb[j]), 3.0) + 0.3)
			if Vector2(q.x, q.z).length() < maxf(s.x, s.z) and absf(q.y) < s.y:
				_sc.remove_at(i); _sr.remove_at(i); _sy.remove_at(i)
				break
	for i in _sc.size():
		var r := _sr[i]
		var h := maxf(r.x, r.z)
		_insert(_is, i, AABB(_sc[i] - Vector3(h, r.y, h), Vector3(h, r.y, h) * 2.0).grow(2.0))

## Nessun solido (colonna, lastra, masso) puo' stare dove si cammina: percorre ogni via a piedi e toglie dall'indice
## quelli che entrano in un corridoio largo 3,6 m e alto quanto una persona. first = primo solido da controllare.
func _open_ways(first := 0) -> void:
	var gone := {}
	for l in _walk_space:
		var pts: PackedVector3Array = l.pts
		for i in range(1, pts.size()):
			var v := pts[i] - pts[i - 1]
			var flat := Vector2(v.x, v.z).length()
			if flat < 1.0 or absf(v.y) > flat * 1.3: continue
			var side := Vector3(-v.z, 0, v.x) / flat
			var n := ceili(v.length() / 0.8)
			for k in n + 1:
				var c := pts[i - 1] + v * (float(k) / n)
				var near := PackedInt32Array()
				for w: Vector3 in [c, c + side * 1.8, c - side * 1.8, c + Vector3.DOWN * 3.0, c + Vector3.DOWN * 10.0]:
					for j in solids_of(cell(w)):
						if j < first or gone.has(j) or near.has(j): continue
						var q := _sc[j] - c
						var m := maxf(_sr[j].x, _sr[j].z) + 2.6
						if q.x * q.x + q.z * q.z < m * m and absf(q.y) < _sr[j].y + 13.0: near.append(j)
				if near.is_empty(): continue
				# il pavimento che ci sarebbe senza solidi
				var f := c
				for q in 36:
					if sdf_with(f, prims_of(cell(f)), _none) > -0.1: break
					f.y -= 0.35
				for o: float in [-1.8, -0.9, 0.0, 0.9, 1.8]:
					for y: float in [0.5, 1.2, 1.9]:
						var p := f + side * o + Vector3.UP * y
						var ce := cell(p)
						for j in near:
							if gone.has(j) or _solid_at(j, p) < -0.6: continue
							if sdf_with(p, prims_of(ce), _none) < -0.3: gone[j] = true
	if gone.is_empty(): return
	for k in _is:
		var keep := PackedInt32Array()
		for j in _is[k]:
			if not gone.has(j): keep.append(j)
		_is[k] = keep
	hides = hides.filter(func(h): return not gone.has(h.get("solid", -1)))

## Quanto un punto e' dentro un solido (positivo = dentro), in metri circa.
func _solid_at(i: int, p: Vector3) -> float:
	var q := p - _sc[i]
	var cs := _sy[i]
	q = Vector3(q.x * cs.x + q.z * cs.y, q.y, q.z * cs.x - q.x * cs.y)
	var k0 := (q / _sr[i]).length()
	return -(k0 * (k0 - 1.0) / maxf((q / (_sr[i] * _sr[i])).length(), 0.0001))

func _build_index() -> void:
	for i in _pa.size():
		var m := maxf(_ra[i], _rb[i]) * 1.4 + 3.5
		_insert(_ip, i, AABB(_pa[i], Vector3.ZERO).expand(_pa[i] + _ab[i]).grow(m))

func _insert(d: Dictionary, i: int, bb: AABB) -> void:
	var a := cell(bb.position)
	var b := cell(bb.end)
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				var k := Vector3i(x, y, z)
				if not d.has(k):
					d[k] = PackedInt32Array()
				d[k].append(i)

static func cell(p: Vector3) -> Vector3i:
	return Vector3i((p / CELL).floor())

func has_cell(k: Vector3i) -> bool:
	return _ip.has(k)

## Il passaggio dell'entrata in uso (up) o del rifugio piu' vicino ad essa; vuoto se non c'e'.
func gate(up: bool) -> Dictionary:
	return gate_of(up, maxi(tops.find(start_pos), 0)) if up else gate_near_to(false, exit_pos)

func gate_of(up: bool, n: int) -> Dictionary:
	for G in gates:
		if G.up == up and G.n == n: return G
	return {}

func gate_near_to(up: bool, p: Vector3) -> Dictionary:
	var best := {}
	for G in gates:
		if G.up == up and (best.is_empty() or G.o.distance_squared_to(p) < best.o.distance_squared_to(p)): best = G
	return best

func gate_near(p: Vector3, m: float) -> bool:
	for i in _gi.get(cell(p), _none):
		if Passaggio.near(gates[i], p, m): return true
	return false

func prims_of(k: Vector3i) -> PackedInt32Array:
	return _ip.get(k, _none)

func solids_of(k: Vector3i) -> PackedInt32Array:
	return _is.get(k, _none)

# --------------------------------------------------------------------- SDF

## Schiuma indurita: vale come roccia per nemici, sguardi e picchetti. I blocchi si generano in altri thread e non la vedono.
var foams := {}                   ## id -> [centro, raggio]
var _fi := {}
var _main_id := OS.get_thread_caller_id()

func add_foam(id: int, c: Vector3, r: float) -> void:
	foams[id] = [c, r]
	_foam_cells(id, c, r, true)

func del_foam(id: int) -> void:
	if not foams.has(id): return
	_foam_cells(id, foams[id][0], foams[id][1], false)
	foams.erase(id)

func _foam_cells(id: int, c: Vector3, r: float, on: bool) -> void:
	var a := cell(c - Vector3.ONE * (r + 1.5))
	var b := cell(c + Vector3.ONE * (r + 1.5))
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for z in range(a.z, b.z + 1):
				var k := Vector3i(x, y, z)
				if on:
					if not _fi.has(k): _fi[k] = {}
					_fi[k][id] = true
				elif _fi.has(k): _fi[k].erase(id)

func foam_near(p: Vector3, m: float) -> int:
	for id in _fi.get(cell(p), {}):
		if foams[id][0].distance_to(p) < foams[id][1] + m: return id
	return 0

func sdf(p: Vector3) -> float:
	var k := cell(p)
	var d := sdf_with(p, _ip.get(k, _none), _is.get(k, _none))
	if _ki.has(k): d = minf(d, Insenature.near(self, k, p)[0])
	if _hi.has(k):
		for i in _hi[k]: d = maxf(d, -Homes.dist(homes[i], p))
	if _si.has(k):
		for i in _si[k]: d = maxf(d, -Statues.dist(statues[i], p))
	if _bi.has(k):
		for i in _bi[k]: d = maxf(d, -Massi.dist(boulders[i], p))
	if _gi.has(k):
		for i in _gi[k]: d = maxf(d, Passaggio.dist(gates[i], p))
	if foams.is_empty() or OS.get_thread_caller_id() != _main_id: return d
	for id in _fi.get(k, {}): d = maxf(d, foams[id][1] - foams[id][0].distance_to(p))
	return d

## Solo roccia, senza statue, stanze ne' schiuma: la forma vera della caverna.
func bare(p: Vector3) -> float:
	var k := cell(p)
	var d := sdf_with(p, _ip.get(k, _none), _is.get(k, _none))
	return minf(d, Insenature.near(self, k, p)[0]) if _ki.has(k) else d

## L'insenatura in cui sta p: [distanza, indice, tratto, quota del fondo], [] se non e' dentro a nessuna.
func cove_at(p: Vector3) -> Array:
	var k := cell(p)
	if not _ki.has(k): return []
	var n: Array = Insenature.near(self, k, p)
	return n if n[0] < 0.05 else []

## Dentro un'insenatura e non nella caverna davanti al suo imbocco: indice, -1 altrimenti. Ci entrano solo bestiole e ragni piccoli.
func in_cove(p: Vector3) -> int:
	if not _ki.has(cell(p)): return -1
	var c := cove_at(p)
	return c[1] if not c.is_empty() and rock(p) > -0.2 else -1

## Verso in cui l'acqua di un'insenatura fa scivolare chi striscia, ZERO all'asciutto.
func slide_at(p: Vector3) -> Vector3:
	var c := cove_at(p + Vector3.UP * 0.25)
	if c.is_empty() or not coves[c[1]].wet: return Vector3.ZERO
	if flow != null and flow.at(p).x <= 0.0: return Vector3.ZERO
	var q: PackedVector3Array = coves[c[1]].pts
	return _flat(q[c[2] + 1] - q[c[2]]).normalized()

func sdf_with(p: Vector3, pl: PackedInt32Array, sl: PackedInt32Array) -> float:
	var campione := p
	if passo_continuo>0.0:
		# La roccia ai due lati del confine ha lo stesso rumore, anche
		# nel metro di sovrapposizione usato per costruire le superfici.
		campione.y = absf(absf(p.y + passo_continuo*.5) - passo_continuo*.5)
	var n := _n1.get_noise_3dv(campione)
	var n2 := _n2.get_noise_3dv(campione)
	var d := 12.0
	var free := 12.0      # sopra le scalinate non resta nemmeno una cengia
	var gr := 1.0 + 0.5 * n
	# strati di roccia: mensole e rientranze a cui aggrapparsi
	var st := absf(fposmod(campione.y * 0.23 + n * 1.3, 1.0) - 0.5) - 0.25
	for i in pl:
		if i < 0:
			# Sale e nicchie nella parete. Pavimento regolare, soffitto e fianchi irregolari.
			var cut: Dictionary = scavi[-1 - i]
			var qv: Vector3 = (cut.inv as Basis) * (p - (cut.o as Vector3))
			var marg: Vector3 = qv.abs() - (cut.half as Vector3)
			var parete := maxf(marg.x, marg.z) + (n * 0.73 + n2 * 0.46) * float(cut.rough)
			var sopra := marg.y + (n * 0.8 if qv.y > 0 else -n2 * 0.30)
			if cut.has("via"):
				var via: Vector4=cut.via
				var y:=via.z+via.w*clampf((qv.z-via.x)/via.y,0.0,1.0)
				sopra=maxf(sopra,-qv.y-cut.half.y+y-n2*0.30)
				sopra=maxf(sopra,qv.y+cut.half.y-y-3.68+n*0.46)
			if cut.has("discesa"):
				# Il fondo risale fino alla piazza. La stessa superficie genera mesh e collisione.
				var piano: Vector3 = cut.discesa
				var t := clampf((qv.z - piano.x) / piano.y, 0.0, 1.0)
				sopra = maxf(sopra, -qv.y - cut.half.y + piano.z * (1.0 - t) - n2 * 0.30)
			if cut.has("scala"): free = minf(free, maxf(parete, sopra))
			else: d = minf(d, maxf(parete, sopra))
			continue
		var ap := p - _pa[i]
		var ab := _ab[i]
		var t := clampf(ap.dot(ab) * _il[i], 0.0, 1.0)
		var r := lerpf(_ra[i], _rb[i], t)
		var ln := (ap - ab * t).length()
		var e := ln - maxf(r * gr, minf(r, 2.0))
		if r > 3.6:
			e += st * minf(r * 0.24, 2.0) + n2 * minf(r * 0.12, 1.1)
		var fl := _fl[i]
		if fl > 0.0 and e < 4.0:
			var fy := _pa[i].y + ab.y * t - r * fl
			var te := _te[i]
			if te >= 100.0:
				te -= 100.0
				fy = _pa[i].y + ab.y * ap.dot(ab) * _il[i] - r * fl
			if te > 0.0:
				var f := fy / te
				var ff := floorf(f)
				fy = te * (ff + smoothstep(0.62, 1.0, f - ff))
			var g := fy - p.y + n2 * 0.45 + n * minf(r * 0.12, 1.6)
			# smax
			var hh := maxf(1.0 - absf(e - g), 0.0)
			e = maxf(e, g) + hh * hh * 0.25
			if r < 2.0:      # strettoie: un budello minimo sempre libero
				e = minf(e, ln - 0.95)
		var h := maxf(2.0 - absf(d - e), 0.0) * 0.5
		d = minf(d, e) - h * h * 0.5
	for i in sl:
		var q := p - _sc[i]
		var cs := _sy[i]
		q = Vector3(q.x * cs.x + q.z * cs.y, q.y, q.z * cs.x - q.x * cs.y)
		var sr := _sr[i]
		var u := (q / sr).abs()
		# blocco squadrato e smussato, sempre dentro l'ellissoide di raggi sr
		var k0 := maxf(maxf(u.x, maxf(u.y, u.z)) * 1.13, (u.x + u.y + u.z) * 0.71)
		var k1 := (q / (sr * sr)).length()
		var e := -(u.length() * (k0 - 1.0) / maxf(k1, 0.0001)) + n2 * 0.35
		var h := maxf(1.0 - absf(d - e), 0.0)
		d = maxf(d, e) + h * h * 0.25
	return minf(d, free) + n2 * 0.3

## Normale della parete, rivolta verso l'aria.
func normal(p: Vector3, e := 0.45) -> Vector3:
	var g := Vector3(
		sdf(p + Vector3(e, 0, 0)) - sdf(p - Vector3(e, 0, 0)),
		sdf(p + Vector3(0, e, 0)) - sdf(p - Vector3(0, e, 0)),
		sdf(p + Vector3(0, 0, e)) - sdf(p - Vector3(0, 0, e)))
	return -g.normalized() if g.length_squared() > 1e-8 else Vector3.UP

## Lascia cadere un punto fino al pavimento.
func drop(p: Vector3, maxd := 40.0) -> Vector3:
	var low := cove_at(p)
	if not low.is_empty() and sdf_with(p, _ip.get(cell(p), _none), _is.get(cell(p), _none)) > 0.2: return Vector3(p.x, low[3], p.z)      # troppo basso per cercare il pavimento a tentoni
	var guard := 0
	while sdf(p) > -0.4 and guard < 40:
		p += normal(p, 0.8) * 0.4
		guard += 1
	var y := 0.0
	while y < maxd:
		if sdf(p + Vector3.DOWN * (y + 0.25)) > 0.0:
			break
		y += 0.25
	return p + Vector3.DOWN * y

## La roccia dei cubi soltanto, come se le insenature non ci fossero.
func rock(p: Vector3) -> float:
	var k := cell(p)
	return sdf_with(p, _ip.get(k, _none), _is.get(k, _none))

func march_rock(p: Vector3, d: Vector3, maxd: float) -> float:
	var t := 0.0
	while t < maxd:
		var s := rock(p + d * t)
		if s > -0.02: return t
		t += clampf(-s * 0.6, 0.05, 1.0)
	return -1.0

## Avanza nell'aria lungo una direzione: distanza dalla roccia o -1.
func march(p: Vector3, d: Vector3, maxd: float) -> float:
	var t := 0.0
	while t < maxd:
		var s := sdf(p + d * t)
		if s > -0.02:
			return t
		t += clampf(-s * 0.6, 0.15, 3.0)
	return -1.0

# ------------------------------------------------------------ zone e roccia

func biome_f(y: float) -> float:
	return clampf(-y / maxf(depth, 1.0), 0.0, 0.999) * 3.0

## Eta' della pietra, da 0 (la piu' recente) a 3: cresce scendendo nel livello e di livello in livello.
const AGE := [Color(1.08, 1.0, 0.90), Color(1.08, 0.92, 0.84), Color(0.88, 1.02, 0.92), Color(0.78, 0.98, 1.06)]
## Funghi della via: restano petrolio, ma cambiano un poco con l'epoca.
const GLOW := [Color(0.010, 0.24, 0.25, 0.85), Color(0.015, 0.26, 0.19, 0.85), Color(0.010, 0.17, 0.27, 0.90), Color(0.06, 0.28, 0.27, 0.95)]
func age(y: float) -> float:
	return clampf(biome_f(y) * 0.75 + (level - 1) * 0.75, 0.0, 3.0)

func epoch(y: float) -> int:
	return mini(int(age(y) + 0.25), 3)

func biome_at(y: float) -> int:
	return _biomes[int(biome_f(y))]

## 0 solida, 1 bagnata, 2 friabile, 3 ghiacciata
func rock_kind(p: Vector3) -> int:
	var v := _n3.get_noise_3dv(p)
	match biome_at(p.y):
		0: return 2 if v > 0.22 else (1 if v < -0.42 else 0)
		1: return 1 if v > 0.05 else 0
		2: return 3 if v > 0.18 else (1 if v < -0.4 else 0)
		_: return 1 if v > 0.25 else (2 if v < -0.2 else 0)

func tint(p: Vector3) -> Color:
	var f := biome_f(p.y + _n1.get_noise_3dv(p) * 14.0)
	var i := int(f)
	var c: Color = BIOME_COL[_biomes[i]]
	if i < 2:
		c = c.lerp(BIOME_COL[_biomes[i + 1]], smoothstep(0.85, 1.0, f - i))
	var wet := clampf(0.5 + _n3.get_noise_3dv(p * 2.0 + Vector3(0, 300, 0)) * 0.9, 0.2, 0.85)
	var a := age(p.y)      # piu' si scende, piu' la roccia si fa fredda
	var k := mini(int(a), 2)
	c *= (AGE[k] as Color).lerp(AGE[k + 1], a - k)
	c = c.darkened(wet * 0.22)
	match rock_kind(p):
		1: c = c.darkened(0.42); wet = 0.95
		2: c = c.lerp(Color(0.72, 0.66, 0.55), 0.5); wet *= 0.45
		3: c = c.lerp(Color(0.48, 0.80, 0.74), 0.65); wet = 1.0
	c.a = wet
	return c
