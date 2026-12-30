class_name Homes
extends RefCounted
## Le case di chi abitava qui centomila anni fa: celle di pietra a gruppi, con porte ad arco, finestrelle, scale e terrazze.
## Il posto lo decide il seed (CaveGen.homes), uguale su ogni PC. La mesh della caverna non le vede; nemici e sguardi si' (dist).
## Nello spazio della casa: la facciata sta sul piano z = 0 e guarda +Z, la cella (i, j) va da -M*(j+1) a -M*j, il pavimento e' a y = 0.

const M := 3.4            ## lato di una cella
const H := 2.75           ## altezza di un piano, tetto compreso
const W := 0.34           ## spessore dei muri
const DOOR := Vector2(1.45, 2.2)
const RISE := 0.25        ## alzata e pedata degli scalini
const RUN := 0.31

const CLAY := [Color(0.40, 0.19, 0.10), Color(0.30, 0.13, 0.08), Color(0.42, 0.30, 0.18), Color(0.22, 0.24, 0.20)]
const FUR := [Color(0.20, 0.13, 0.08), Color(0.30, 0.20, 0.12), Color(0.12, 0.09, 0.07)]
const WICKER := Color(0.34, 0.22, 0.11)
const ROPE := Color(0.26, 0.17, 0.09)
const RUST := Color(0.24, 0.10, 0.05)
## Funghetti delle case, uno per epoca: verdi in alto, sempre piu' pallidi e freddi scendendo. Mai color petrolio come quelli della via.
const GLOW := [Color(0.12, 0.44, 0.22, 0.95), Color(0.17, 0.40, 0.17, 0.95), Color(0.40, 0.34, 0.12, 0.90), Color(0.34, 0.46, 0.38, 0.85)]
const LIGHT := [Color(0.36, 0.86, 0.52), Color(0.46, 0.76, 0.42), Color(0.88, 0.70, 0.34), Color(0.70, 0.92, 0.80)]
## Quattro epoche, dalla piu' recente in alto alla piu' antica in fondo: colore della pietra lavorata e fatture che si trovano.
const STONE := [Color(0.50, 0.38, 0.24), Color(0.42, 0.23, 0.14), Color(0.27, 0.31, 0.24), Color(0.20, 0.30, 0.31)]
const STYLES := [["tempio", "tempio", "telaio", "foro"], ["telaio", "telaio", "telaio", "tempio", "foro"], ["foro", "foro", "telaio", "monolite"], ["monolite", "monolite", "monolite", "foro"]]

## Disegna una casa: nx celle di facciata, nz di profondita'. Restituisce pianta, muri e arredi, ancora senza un posto.
static func plan(g: RandomNumberGenerator, nx: int, nz: int, wings := false) -> Dictionary:
	var P := {"epoch": 0, "nx": nx, "nz": nz, "up": {}, "stair": 0, "wings": wings, "boxes": [], "soft": [], "doors": [], "spots": [], "lamps": [], "crate": Vector3.INF, "seed": g.randi()}
	for i in nx:
		for j in nz:
			if j == nz - 1 or g.randf() < 0.6: P.up[Vector2i(i, j)] = 1
	if not wings and g.randf() < (0.85 if nx > 1 else 0.5):      # scala di fianco, fino al tetto dell'ultima cella
		P.stair = 1 if g.randf() < 0.5 else -1
		if nx > 1: P.up[Vector2i(nx - 2 if P.stair > 0 else 1, nz - 1)] = 2
	return P

static func at(c: Vector2i) -> Vector3:
	return Vector3(c.x * M, 0, -(c.y + 0.5) * M)

## Rettangolo occupato in pianta, scala compresa: [x0, z0, x1, z1]. drop = quanto scende il terreno sotto il pavimento.
static func area(P: Dictionary, drop := 0.0) -> Rect2:
	if P.has("rect"): return P.rect
	var x0 := -M * 0.5
	var x1: float = (P.nx - 0.5) * M
	var z1 := 0.0
	if P.stair != 0:
		if P.stair > 0: x1 += 1.4
		else: x0 -= 1.4
		z1 = maxf(0.0, stair_top(P).z + (H + drop) / RISE * RUN)
	if P.wings: x0 -= 2.0; x1 += 2.0
	return Rect2(x0, -P.nz * M, x1 - x0, P.nz * M + z1)

## Primo scalino in alto: la scala scende di fianco alla casa verso la sala, davanti a un pianerottolo.
static func stair_top(P: Dictionary) -> Vector3:
	return Vector3((P.nx - 1 if P.stair > 0 else 0) * M + P.stair * (M * 0.5 + 0.72), H, -(P.nz - 0.5) * M + 0.1)

static func tall(P: Dictionary) -> float:
	if P.has("top"): return P.top
	return H * (P.up.values().max() as int) + 0.5

## Muri, pavimenti, tetti, scale e arredi. drop: profondita' del basamento; steps: quanto scende il terreno davanti a ogni porta.
static func raise(P: Dictionary, drop: float, steps: Dictionary) -> void:
	var g := RandomNumberGenerator.new()
	g.seed = P.seed
	var up: Dictionary = P.up
	P.drop = drop
	var deep := -drop - 0.5
	var ruin := g.randf() < 0.5
	var broken := Vector2i(-9, -9)
	if ruin and up.size() > 1:
		for c: Vector2i in up:
			if up[c] == 1 and not (P.stair != 0 and c.y == P.nz - 1) and not up.has(c + Vector2i(0, -1)): broken = c
	elif ruin and P.stair == 0 and not P.wings: broken = Vector2i(0, P.nz - 1)
	if broken.x >= 0: P.soft.append(["rubble", at(broken) + Vector3(0, 0, 0.9), Vector2i.ZERO, g.randi(), 1.5])
	elif g.randf() < 0.35: P.soft.append(["rubble", at(up.keys()[0]) + Vector3(-0.9, 0, 0.6), Vector2i.ZERO, g.randi(), 0.6])
	for c: Vector2i in up:
		var o := at(c)
		_box(P, Vector3(o.x - M * 0.5, deep, o.z - M * 0.5), Vector3(o.x + M * 0.5, 0.0, o.z + M * 0.5), 0.8)
		for l in (up[c] as int):
			var y := l * H
			var open := []      # lati con un varco: li' niente arredi
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n := c + d
				var there: int = up.get(n, 0)
				var kind := ""
				if there > l:
					open.append(d)
					if d.x + d.y < 0: continue      # il muro in comune si fa una volta sola
					kind = "door"
				elif l > 0 and there == l: kind = "door"      # esce sul terrazzo accanto
				elif l == 0 and d.y < 0:
					if steps.has(c): kind = "door"
					else: kind = "window"
				elif d.y > 0: kind = ""
				else: kind = "window" if g.randf() < 0.6 else ""
				if kind == "door" and not d in open: open.append(d)
				_wall(P, o, d, y, kind, g, c == broken)
				if kind == "window" and g.randf() < 0.5: P.soft.append(["cloth", o + Vector3(d.x, 0, -d.y) * (M * 0.5 + 0.06) + Vector3.UP * (y + 1.12), d, g.randi()])
			if c != broken or l + 1 < up[c]:
				# tetto: sporge un poco, e dove si arriva con la scala fa da terrazzo
				_box(P, Vector3(o.x - M * 0.5 - 0.1, y + H - 0.25, o.z - M * 0.5 - 0.1), Vector3(o.x + M * 0.5 + 0.1, y + H, o.z + M * 0.5 + 0.1), 0.95)
			_furnish(P, o + Vector3.UP * y, c, l, open, c == broken, g)
			P.spots.append(o + Vector3(0, y + 0.1, 0.2))
		# travi che sporgono e merli rotti sul bordo
		var top: float = up[c] * H
		if not up.has(c + Vector2i(0, -1)) and c != broken:
			for k: float in [-1.1, -0.35, 0.4, 1.15]: P.soft.append(["beam", Vector3(o.x + k, top - 0.36, o.z + M * 0.5 + 0.12), Vector2i(0, -1), g.randi()])
			for k: float in [-1.4, 1.4]:
				if g.randf() < 0.55: _box(P, Vector3(o.x + k - 0.25, top, o.z + M * 0.5 - 0.3), Vector3(o.x + k + 0.25, top + g.randf_range(0.2, 0.5), o.z + M * 0.5), 0.9)
	for c: Vector2i in steps:      # scalini davanti alle porte
		var o := at(c)
		var n := ceili(float(steps[c]) / RISE) + 4      # gli ultimi affondano nel terreno, che ai lati puo' essere piu' basso: niente bordo che fa inciampare
		var z0 := -c.y * M
		for k in n:
			var y := -RISE * (k + 1)
			_box(P, Vector3(o.x - 0.95, minf(deep, -float(steps[c]) - 1.5), z0 + k * RUN), Vector3(o.x + 0.95, y, z0 + (k + 1) * RUN), 0.85, true)
		P.doors.append([Vector3(o.x, 0, z0), Vector3(0, 0, 1), n, 1.9])
	if P.stair != 0:
		var t := stair_top(P)
		var n := ceili((H + drop) / RISE) + 4
		_box(P, Vector3(t.x - 0.62, H - 1.1, t.z - 1.3), Vector3(t.x + 0.62, H, t.z), 0.9)
		_box(P, Vector3(t.x - 0.5, deep, t.z - 1.2), Vector3(t.x + 0.5, H - 1.1, t.z - 0.75), 0.85)      # pilastro
		for k in n:
			var y := H - RISE * (k + 1)
			_box(P, Vector3(t.x - 0.62, maxf(deep, y - 1.1) if k < 7 else minf(deep, y - 0.3), t.z + k * RUN), Vector3(t.x + 0.62, y, t.z + (k + 1) * RUN), 0.85, true)
		P.doors.append([t, Vector3(0, 0, 1), n, 1.24])
	if P.wings:      # ali della facciata: entrano nella roccia attorno alla rientranza
		var x0 := -M * 0.5
		var x1: float = (P.nx - 0.5) * M
		_box(P, Vector3(x0 - 2.0, deep, -W), Vector3(x0 + 0.1, H + 1.8, 0.0), 0.95)
		_box(P, Vector3(x1 - 0.1, deep, -W), Vector3(x1 + 2.0, H + 1.8, 0.0), 0.95)
		_box(P, Vector3(x0, H - 0.1, -W), Vector3(x1, H + 1.8, 0.0), 0.95)
	_grid(P)

## Un muro col suo varco. d: verso in cui guarda, nelle celle (y negativa = facciata).
static func _wall(P: Dictionary, o: Vector3, d: Vector2i, y: float, kind: String, g: RandomNumberGenerator, broken: bool) -> void:
	var out := Vector3(d.x, 0, -d.y)
	var c := o + out * (M * 0.5 - (0.0 if P.up.has(Vector2i(roundi(o.x / M), roundi(-o.z / M - 0.5)) + d) and kind == "door" else W * 0.5))
	var side := Vector3(absf(out.z), 0, absf(out.x))
	var h := H - 0.2
	var put := func(a: float, b: float, y0: float, y1: float) -> void:
		if y1 - y0 < 0.02 or b - a < 0.02: return
		var p := c + side * a - out.abs() * W * 0.5
		var q := c + side * b + out.abs() * W * 0.5
		_box(P, Vector3(p.x, y + y0, p.z), Vector3(q.x, y + y1, q.z), 1.0)
	var e := M * 0.5
	if broken and kind != "door":      # crollato: resta un moncone a gradoni
		for k in 4: put.call(-e + k * M / 4, -e + (k + 1) * M / 4, 0.0, g.randf_range(0.5, 1.9))
		return
	if kind == "":
		put.call(-e, e, 0.0, h)
		return
	var w: float = DOOR.x * 0.5 if kind == "door" else g.randf_range(0.26, 0.42)
	var x := 0.0 if kind == "door" else g.randf_range(-0.5, 0.5)
	var y0 := 0.0 if kind == "door" else 1.15
	var y1 := DOOR.y if kind == "door" else 1.15 + g.randf_range(0.55, 0.8)
	put.call(-e, x - w, 0.0, h)
	put.call(x + w, e, 0.0, h)
	put.call(x - w, x + w, y1, h if not broken else y1 + 0.3)
	if y0 > 0.0:
		put.call(x - w, x + w, 0.0, y0)
		var s := c + side * x + out * W * 0.55 + Vector3.UP * (y + y0)
		P.soft.append(["sill", s, d, w])
	# spicchi negli angoli in alto: il varco diventa un arco
	if (P.epoch as int) < 2: P.soft.append(["arch", c + side * x + Vector3.UP * (y + y1), d, w])

static func _furnish(P: Dictionary, o: Vector3, c: Vector2i, l: int, open: Array, broken: bool, g: RandomNumberGenerator) -> void:
	var e := M * 0.5 - W
	var free := []
	for d: Vector2i in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
		if not d in open: free.append(d)
	var jobs := ["table", "bed", "shelf", "hearth"]
	if c == Vector2i(0, P.nz - 1) and l == 0: jobs = ["table", "hearth" if g.randf() < 0.5 else "bed", "shelf"]      # la prima ha sempre la tavola
	else:
		for i in range(3, 0, -1):
			var j := g.randi_range(0, i)
			var t: String = jobs[i]; jobs[i] = jobs[j]; jobs[j] = t
	var sides := []
	for i in mini(2 if g.randf() < 0.7 else 3, free.size()):
		var d: Vector2i = free[i]
		sides.append(d.x)
		var out := Vector3(d.x, 0, -d.y)
		var side := Vector3(absf(out.z), 0, absf(out.x))
		var p := o + out * e      # ai piedi del muro
		var slab := func(a: float, b: float, from: float, to: float, y0: float, y1: float) -> void:
			var u := p + side * a - out * from
			var v := p + side * b - out * to
			_box(P, Vector3(minf(u.x, v.x), o.y + y0, minf(u.z, v.z)), Vector3(maxf(u.x, v.x), o.y + y1, maxf(u.z, v.z)), 0.72)
		match jobs[i]:
			"table":
				slab.call(-0.85, 0.85, 0.06, 0.72, 0.66, 0.78)
				slab.call(-0.62, -0.40, 0.16, 0.62, 0.0, 0.66)
				slab.call(0.40, 0.62, 0.16, 0.62, 0.0, 0.66)
				P.soft.append(["meal", p - out * 0.40 + Vector3.UP * 0.78, d, g.randi()])
				P.soft.append(["stools", p - out * 0.98, d, g.randi()])
			"bed":
				slab.call(-0.98, 0.98, 0.0, 0.82, 0.0, 0.42)
				P.soft.append(["furs", p - out * 0.41 + Vector3.UP * 0.42, d, g.randi()])
			"shelf":      # come a Skara Brae: lastre su pilastrini
				for y: float in [0.62, 1.22]: slab.call(-0.92, 0.92, 0.0, 0.40, y, y + 0.09)
				for x: float in [-0.92, -0.08, 0.76]: slab.call(x, x + 0.16, 0.0, 0.38, 0.0, 1.22)
				P.soft.append(["wares", p - out * 0.20 + Vector3.UP * 0.71, d, g.randi()])
				P.soft.append(["wares", p - out * 0.20 + Vector3.UP * 1.31, d, g.randi()])
			"hearth":
				slab.call(-0.62, 0.62, 0.0, 0.70, 0.0, 0.16)
				slab.call(-0.62, -0.46, 0.0, 0.62, 0.16, 0.60)
				slab.call(0.46, 0.62, 0.0, 0.62, 0.16, 0.60)
				P.soft.append(["fire", p - out * 0.36 + Vector3.UP * 0.16, d, g.randi()])
				if not broken: P.soft.append(["cauldron", Vector3(p.x, o.y + H - 0.25, p.z) - out * 0.36, d, g.randi()])
	# angoli: funghetti, brocche, ceste. Uno resta libero per una cassa
	var corners := [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, 1)]
	var lit := g.randi() % 4
	for i in 4:
		var q: Vector3 = o + corners[i] * (e - 0.24)
		if i == lit:
			P.soft.append(["caps", q, Vector2i.ZERO, g.randi()])
			P.lamps.append(o + corners[i] * (e - 0.55) + Vector3.UP * 0.75)
		elif i >= 2 and l == 0 and P.crate == Vector3.INF and not (-1 if i == 2 else 1) in sides and g.randf() < 0.35: P.crate = o + corners[i] * (e - 0.45)
		elif g.randf() < 0.55: P.soft.append(["jar" if g.randf() < 0.6 else "basket", q, Vector2i.ZERO, g.randi()])
	if not broken:      # appesi al soffitto
		for i in g.randi_range(1, 3): P.soft.append(["bundle", o + Vector3(g.randf_range(-1.1, 1.1), H - 0.25, g.randf_range(-1.1, 1.1)), Vector2i.ZERO, g.randi()])

## Facciate scolpite in parete, anche in alto, di epoche e mani diverse: "foro" squadrato, "telaio" che imita il legno, "tempio".
## Affondano nella roccia dietro z = 0 e si possono scalare. Dietro non c'e' niente: solo un vano poco profondo.
static func front(g: RandomNumberGenerator, style: String) -> Dictionary:
	var w: float = {"foro": g.randf_range(1.5, 2.4), "telaio": g.randf_range(2.8, 4.2), "tempio": g.randf_range(4.4, 6.2), "monolite": g.randf_range(2.6, 4.6)}[style]
	var h: float = {"foro": g.randf_range(1.7, 2.3), "telaio": g.randf_range(2.9, 3.6), "tempio": g.randf_range(5.6, 7.6), "monolite": g.randf_range(2.8, 4.8)}[style]
	var P := {"style": style, "nx": 1, "nz": 1, "up": {}, "stair": 0, "wings": true, "boxes": [], "soft": [], "doors": [], "spots": [], "lamps": [], "crate": Vector3.INF, "seed": g.randi(), "drop": 0.0, "top": h,
		"rect": Rect2(-w * 0.5, -2.6, w, 2.9), "w": w, "h": h, "age": g.randf_range(0.75, 1.15)}
	var x := w * 0.5
	var put := func(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, tone := 1.0) -> void: _box(P, Vector3(x0, y0, z0), Vector3(x1, y1, z1), tone * float(P.age))
	const BACK := -2.6
	match style:
		"foro":
			put.call(-x, -x + 0.28, 0.0, h, BACK, 0.0)
			put.call(x - 0.28, x, 0.0, h, BACK, 0.0)
			put.call(-x, x, h - 0.28, h, BACK, 0.08)
			put.call(-x, x, 0.0, 0.25, BACK, 0.1)
			put.call(-x, x, 0.0, h, BACK, -1.15, 0.38)
		"telaio":
			put.call(-x, x, 0.0, h, BACK, -0.75, 0.42)
			put.call(-x, x, 0.0, 0.22, BACK, 0.12)
			var bays := 2 if w < 3.6 else 3
			for i in bays + 1:      # montanti a doppio risalto
				var c := lerpf(-x + 0.14, x - 0.14, float(i) / bays)
				put.call(c - 0.14, c + 0.14, 0.22, h - 0.5, BACK, 0.0)
			for i in bays:
				var a := lerpf(-x + 0.14, x - 0.14, float(i) / bays) + 0.14
				var b := lerpf(-x + 0.14, x - 0.14, float(i + 1) / bays) - 0.14
				put.call(a, a + 0.12, 0.22, h - 0.5, BACK, -0.22, 0.92)
				put.call(b - 0.12, b, 0.22, h - 0.5, BACK, -0.22, 0.92)
				put.call(a, b, h - 0.68, h - 0.5, BACK, -0.22, 0.92)
				if g.randf() < 0.55:      # specchiature cieche, le altre restano aperte
					put.call(a, b, (h - 0.6) * 0.52, (h - 0.6) * 0.52 + 0.16, BACK, -0.30, 0.92)
					put.call(a + 0.12, b - 0.12, 0.22, (h - 0.6) * 0.52, BACK, -0.45, 0.85)
			var n := int(w / 0.3)
			for i in n: put.call(-x + (i + 0.25) * w / n, -x + (i + 0.72) * w / n, h - 0.5, h - 0.34, BACK, 0.16, 0.9)      # testate delle travi
			put.call(-x - 0.12, x + 0.12, h - 0.34, h - 0.17, BACK, 0.24)
			put.call(-x - 0.22, x + 0.22, h - 0.17, h, BACK, 0.34)
		"monolite":      # il piu' antico: due pietroni e un architrave storto, messi su prima di ogni scalpello
			put.call(-x, x, 0.0, h * 0.72, BACK, -1.0, 0.32)
			for s: float in [-1.0, 1.0]:
				var a := x * g.randf_range(0.36, 0.52)
				put.call(minf(s * x, s * (x - a)), maxf(s * x, s * (x - a)), 0.0, h * 0.70, BACK, g.randf_range(-0.05, 0.25))
			put.call(-x - g.randf_range(0.1, 0.5), x + g.randf_range(0.1, 0.5), h * 0.70, h * g.randf_range(0.90, 1.0), BACK, g.randf_range(0.25, 0.5), 1.05)
			if g.randf() < 0.5: put.call(-x * 0.5, x * 0.6, h * 0.98, h * 1.12, BACK, 0.1, 0.9)
		"tempio":
			var e := h * 0.70      # sotto l'architrave
			for i in 3: put.call(-x - 0.1 * (3 - i), x + 0.1 * (3 - i), i * 0.16, (i + 1) * 0.16, BACK, 0.45 - i * 0.14)
			put.call(-x, x, 0.48, e, BACK, -1.5, 0.42)
			for s: float in [-1.0, 1.0]: put.call(minf(s * x, s * (x - 0.42)), maxf(s * x, s * (x - 0.42)), 0.48, e, BACK, 0.0)
			for s: float in [-1.0, 1.0]:      # colonne: di fusto tondo, con base e abaco
				var c := s * w * 0.17
				put.call(c - 0.30, c + 0.30, 0.48, 0.62, -0.62, -0.02)
				put.call(c - 0.32, c + 0.32, e - 0.16, e, -0.64, 0.0)
				if g.randf() < 0.8:
					put.call(c - 0.16, c + 0.16, 0.62, e - 0.16, -0.48, -0.16)
					P.boxes[-1][2] = 0.0      # si vede il fusto, non la scatola
					P.soft.append(["shaft", Vector3(c, 0.62, -0.32), Vector2i.ZERO, 0.24, e - 0.78])
			# porta in fondo al vano
			for s: float in [-1.0, 1.0]: put.call(s * 0.62 - 0.12, s * 0.62 + 0.12, 0.48, e * 0.78, -1.6, -1.36, 0.95)
			put.call(-0.85, 0.85, e * 0.78, e * 0.78 + 0.22, -1.6, -1.30, 0.95)
			put.call(-x, x, e, e + 0.38, BACK, 0.05)
			var n := int(w / 0.34)
			for i in n: put.call(-x + (i + 0.22) * w / n, -x + (i + 0.72) * w / n, e + 0.38, e + 0.55, BACK, 0.22, 0.9)
			put.call(-x - 0.2, x + 0.2, e + 0.55, e + 0.70, BACK, 0.36)
			P.soft.append(["gable", Vector3(0, e + 0.70, 0), Vector2i.ZERO, x + 0.2, h - e - 0.70])
			for i in 3:      # il frontone, a scaglioni per chi ci cammina sopra
				var k := (i + 1) / 4.0
				put.call(-(x + 0.2) * (1.0 - k), (x + 0.2) * (1.0 - k), e + 0.70, e + 0.70 + (h - e - 0.70) * k, BACK, 0.2)
				P.boxes[-1][2] = 0.0
			for q: float in [-x, 0.0, x]:
				if g.randf() < 0.7: put.call(q - 0.15, q + 0.15, (h if q == 0.0 else e + 0.70) - 0.05, (h if q == 0.0 else e + 0.70) + 0.42, -0.35, 0.05)
	if g.randf() < 0.35:      # mai finita, o caduta a pezzi
		for i in g.randi_range(1, 3):
			if P.boxes.size() > 4: P.boxes.remove_at(g.randi_range(2, P.boxes.size() - 1))
	if g.randf() < 0.45:
		var y: float = {"foro": 0.25, "telaio": 0.22, "tempio": 0.48, "monolite": 0.0}[style]
		var z: float = {"foro": -0.5, "telaio": -0.05, "tempio": -0.95, "monolite": -0.5}[style]
		P.soft.append(["caps", Vector3(g.randf_range(-0.3, 0.3), y, z), Vector2i.ZERO, g.randi()])
		P.lamps.append(Vector3(0, y + 0.7, z + 0.35))
	_grid(P)
	return P

static func _box(P: Dictionary, a: Vector3, b: Vector3, tone: float, step := false) -> void:
	P.boxes.append([a, b, tone, step])

## Muri divisi per caselle: dist() ne guarda pochi per volta.
const G := 1.7
const REACH := 1.1
static func _grid(P: Dictionary) -> void:
	var grid := {}
	for i in P.boxes.size():
		var a: Vector3 = P.boxes[i][0] - Vector3.ONE * REACH
		var b: Vector3 = P.boxes[i][1] + Vector3.ONE * REACH
		for x in range(floori(a.x / G), floori(b.x / G) + 1):
			for y in range(floori(a.y / G), floori(b.y / G) + 1):
				for z in range(floori(a.z / G), floori(b.z / G) + 1):
					var k := Vector3i(x, y, z)
					if not grid.has(k): grid[k] = PackedVector3Array()
					grid[k].append((P.boxes[i][0] + P.boxes[i][1]) * 0.5)
					grid[k].append((P.boxes[i][1] - P.boxes[i][0]) * 0.5)
	P.grid = grid

## Distanza dai muri, positiva fuori: oltre un metro vale un metro e basta.
static func dist(h: Dictionary, p: Vector3) -> float:
	var q: Vector3 = (h.inv as Basis) * (p - (h.pos as Vector3))
	var l: PackedVector3Array = h.grid.get(Vector3i((q / G).floor()), PackedVector3Array())
	var best := REACH
	for i in range(0, l.size(), 2):
		var d := (q - l[i]).abs() - l[i + 1]
		var m := maxf(d.x, maxf(d.y, d.z))
		if m >= best: continue
		best = minf(best, d.max(Vector3.ZERO).length() if m > 0.0 else m)
	return best

## Vero se il punto cade dentro la casa o a meno di m dal suo perimetro.
static func inside(h: Dictionary, p: Vector3, m: float, above := 1.0) -> bool:
	var q: Vector3 = (h.inv as Basis) * (p - (h.pos as Vector3))
	if q.y < -h.drop - 1.5 or q.y > tall(h) + above: return false
	return area(h, h.drop).grow(m).has_point(Vector2(q.x, q.z)) or absf(q.x - (h.nx - 1) * M * 0.5) < h.nx * M * 0.5 + m and q.z > -1.0 and q.z < 1.5 + m

# ------------------------------------------------------------------ aspetto

## Spostamento di uno spigolo: dipende solo da dove sta, cosi' i pezzi vicini combaciano.
static func _bump(p: Vector3, k: float) -> Vector3:
	var h := hash(Vector3i((p * 50.0).round()))
	return p + Vector3((h & 255) / 127.5 - 1.0, (h >> 8 & 255) / 127.5 - 1.0, (h >> 16 & 255) / 127.5 - 1.0) * k

class Stone:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var mid := PackedFloat32Array()
	func tri(a: Vector3, b: Vector3, d: Vector3, col: Color) -> void:
		var nn := (d - a).cross(b - a).normalized()
		var ce := (a + b + d) / 3.0
		for q: Vector3 in [a, b, d]: v.append(q); n.append(nn); c.append(col); mid.append_array([ce.x, ce.y, ce.z])
	## Quattro vertici ordinati rispetto alla faccia visibile.
	func panel(a:Vector3,b:Vector3,d:Vector3,e:Vector3,face:Vector3,col:Color) -> void:
		if (d-a).cross(b-a).dot(face)>0.:
			tri(a,b,d,col)
			tri(a,d,e,col)
		else:
			tri(a,d,b,col)
			tri(a,e,d,col)

	func arc(p:Vector3,side:Vector3,out:Vector3,w:float,tint:Color) -> void:
		var door := w>.55
		var rise := minf(w*.70,.39)
		var center := p-Vector3.UP*rise
		var lip := .138 if door else .085
		var count := 15 if door else 9
		var stone := Color(tint*.94,.25)
		var o := out*Homes.W*.5
		var point := func(angle:float,add:float)->Vector3:
			return center+side*sin(angle)*(w+add)+Vector3.UP*cos(angle)*(rise+add)
		for i in count:
			var a := PI*(float(i)/count-.5)
			var b := PI*(float(i+1)/count-.5)
			var u:Vector3=point.call(a,0.)
			var v2:Vector3=point.call(b,0.)
			panel(u-o,v2-o,v2+o,u+o,center-(u+v2)*.5,stone)
			var key := i==count/2
			var edge := lip*(1.24 if key else 1.)
			var shade := Color(tint*(1.16 if key else 1.03+.086*sin(i*31.)),.25)
			for signum:float in [-1.,1.]:
				var normal:=out*signum
				var offset:=o*signum
				var top:=Vector3.UP*(p.y+.024)
				panel(u+offset,v2+offset,Vector3(v2.x,0,v2.z)+top+offset,Vector3(u.x,0,u.z)+top+offset,normal,stone)
				var lift:=normal*(.067 if key else .043+.006*sin(i*21.))
				var base:Array[Vector3]=[]
				var front:Array[Vector3]=[]
				for t:Vector2 in [Vector2(a,0.),Vector2(b,0.),Vector2(b,edge),Vector2(a,edge)]:
					var f:float = 1. if t.x<(a+b)*.5 else -1.
					base.append(point.call(t.x+f*.004,t.y)+offset-normal*.012)
					front.append(point.call(t.x+f*.014,t.y+(.009 if t.y==0. else -.009))+offset+lift)
				panel(front[0],front[1],front[2],front[3],normal,shade)
				var mid:Vector3=(front[0]+front[1]+front[2]+front[3])*.25
				for j in 4:
					var h:=(j+1)%4
					panel(base[j],base[h],front[h],front[j],(front[j]+front[h])*.5-mid,shade)
		if door:
			for e:float in [-1.,1.]:
				var length:=Homes.DOOR.y-rise
				for j in 5:
					var q:=center+side*e*(w+lip*.5)+Vector3.DOWN*(j+.5)*length/5.
					var ext:=side*lip*.5+out.abs()*(Homes.W*.5+.042)+Vector3.UP*(length*.1-.005)
					block(q-ext,q+ext,Color(tint*(1.035+.05*sin(5.*j)),.25),.003)

	## Un blocco sbozzato: facce divise in pezzi da un metro scarso, spigoli mossi.
	func block(a: Vector3, b: Vector3, col: Color, j: float) -> void:
		var s := b - a
		var bevel := minf(.036,s[s.min_axis_index()]*.114)
		var cut := 1 if bevel>=.011 and s[s.max_axis_index()]>.30 else 0
		var inset := Vector3.ONE*bevel
		for ax in 3:
			var u := (ax + 1) % 3
			var w := (ax + 2) % 3
			var nu := maxi(1, roundi(s[u] / 0.73))+cut*2
			var nw := maxi(1, roundi(s[w] / 0.73))+cut*2
			for e in 2:
				for i in nu:
					for k in nw:
						var P := []
						for t: Vector2i in [Vector2i(i, k), Vector2i(i + 1, k), Vector2i(i + 1, k + 1), Vector2i(i, k + 1)]:
							var q := a
							q[ax] = b[ax] if e == 1 else a[ax]
							q[u] = a[u] + s[u] * t.x / nu
							q[w] = a[w] + s[w] * t.y / nw
							if cut>0:
								if t.x>0 and t.x<nu: q[u]=a[u]+bevel+(s[u]-bevel*2.)*(t.x-1)/(nu-2)
								if t.y>0 and t.y<nw: q[w]=a[w]+bevel+(s[w]-bevel*2.)*(t.y-1)/(nw-2)
								var core:=q.clamp(a+inset,b-inset)
								q=core+(q-core).normalized()*bevel
							P.append(Homes._bump(q, minf(j,.008) if cut>0 else j*.48))
						var h := hash(Vector3i((P[0] * 40.0).round()))
						var tone := col * (0.982 + (h & 63) / 1750.0)
						tone.a = col.a
						if e == 0: P.reverse()
						if h & 64: tri(P[0], P[2], P[1], tone); tri(P[0], P[3], P[2], tone)
						else: tri(P[0], P[3], P[1], tone); tri(P[1], P[3], P[2], tone)
	func mesh() -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_COLOR] = c; arr[Mesh.ARRAY_CUSTOM0] = mid
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		return m

## Muri e arredi pronti da disegnare. Lento: va chiamato in un altro filo.
static func draw(h: Dictionary, tint: Color, merge: Callable) -> Array:
	var s := Stone.new()
	tint = tint.lerp(STONE[h.get("epoch", 0)], 0.8 if h.has("style") else 0.45)
	var rough: float = 0.05 + 0.03 * (h.get("epoch", 0) as int)      # piu' antiche, piu' consumate
	for b: Array in h.boxes:
		if b[2] <= 0.0: continue
		var c := tint * (b[2] as float)
		c.a = 0.25
		s.block(b[0], b[1], c, 0.02 if b[3] or b[2] < 0.75 and not h.has("style") else rough)
	var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray()
	var tags:=PackedVector2Array()
	for x: Array in h.soft:
		var start:=v.size()
		_soft(x, tint, s, v, n, c, merge, GLOW[h.get("epoch", 0)])
		tags.resize(v.size())
		var finish:=Vector2(0,{"furs":9,"cloth":4,"stools":1,"beam":1,"meal":8,"wares":3}.get(x[0],0))
		for j in range(start,v.size()): tags[j]=finish
	# Conserva le normali degli arredi torniti.
	for i in range(0, v.size(), 3):
		if n[i].length_squared()>.01: continue
		var nn := (v[i + 2] - v[i]).cross(v[i + 1] - v[i]).normalized()
		n[i] = nn; n[i + 1] = nn; n[i + 2] = nn
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_TEX_UV] = tags
	var m := ArrayMesh.new()
	if not v.is_empty(): m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return [s.mesh(), m]

static func _soft(x: Array, tint: Color, s: Stone, v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, merge: Callable, glow: Color) -> void:
	var p: Vector3 = x[1]
	var d: Vector2i = x[2]
	var out := Vector3(d.x, 0, -d.y)
	var side := Vector3(absf(out.z), 0, absf(out.x))
	var g := RandomNumberGenerator.new()
	g.seed = x[3] if x[3] is int else 1
	var turn := func() -> Basis: return Basis(Vector3.UP, g.randf() * TAU)
	var put := func(k: String, q: Vector3, col: Color, b := Basis()) -> void:
		merge.call(k, Transform3D(b, q), Color(col.r, col.g, col.b, 0.0) if col.a >= 1.0 else col, v, n, c)
	var clay: Color = CLAY[g.randi() % CLAY.size()].darkened(g.randf() * 0.3)
	match x[0]:
		"arch":
			s.arc(p,side,out,x[3],tint)
		"shaft":
			var r: float = x[3]
			var l: float = x[4]
			var col := Color(tint, 0.25)
			var rows := maxi(3, roundi(l / 0.8))
			for i in rows:
				for j in 16:
					var q := []
					for t: Vector2i in [Vector2i(i, j), Vector2i(i, j + 1), Vector2i(i + 1, j + 1), Vector2i(i + 1, j)]:
						var a := (t.y % 16) * TAU / 16.0
						q.append(_bump(p + Vector3(cos(a), 0, sin(a)) * r * (1.0 - 0.18 * t.x / rows) + Vector3.UP * l * t.x / rows, 0.018))
					var tone := col * (0.9 + (j * 7 + i * 3) % 5 * 0.04)
					tone.a = 0.25
					s.tri(q[0], q[1], q[2], tone); s.tri(q[0], q[2], q[3], tone)
		"gable":
			var w: float = x[3]
			var h: float = x[4]
			var col := Color(tint, 0.25)
			for z: float in [0.2, 0.0]:      # cornice sporgente, timpano piu' indietro
				var k := 1.0 if z > 0.1 else 0.72
				var a := p + Vector3(-w * k, 0.02, z); var b := p + Vector3(w * k, 0.02, z); var t := p + Vector3(0, h * k, z)
				if z > 0.1:
					for q: Array in [[a, p + Vector3(-w * 0.72, 0.02, z), t], [p + Vector3(-w * 0.72, 0.02, z), p + Vector3(0, h * 0.72, z), t], [b, t, p + Vector3(w * 0.72, 0.02, z)], [p + Vector3(w * 0.72, 0.02, z), t, p + Vector3(0, h * 0.72, z)]]:
						s.tri(q[0], q[1], q[2], col); s.tri(q[0], q[2], q[1], col)
				else: s.tri(a, t, b, Color(tint * 0.8, 0.25)); s.tri(a, b, t, Color(tint * 0.8, 0.25))
			for e: float in [-1.0, 1.0]:      # spioventi
				var a := p + Vector3(e * w, 0, 0.3); var t := p + Vector3(0, h + 0.05, 0.3)
				var u := Vector3(0, 0, -2.9)
				for q: Array in [[a, t, t + u], [a, t + u, a + u]]: s.tri(q[0], q[1], q[2], col); s.tri(q[0], q[2], q[1], col)
				var i0 := p + Vector3(e * w * 0.72, 0, 0.2); var i1 := p + Vector3(0, h * 0.72, 0.2)
				for q: Array in [[i0, i1, i1 - Vector3(0, 0, 0.2)], [i0, i1 - Vector3(0, 0, 0.2), i0 - Vector3(0, 0, 0.2)]]: s.tri(q[0], q[1], q[2], col); s.tri(q[0], q[2], q[1], col)
		"rubble":
			for i in int(9 * (x[4] as float)) + 4:
				var r := g.randf_range(0.08, 0.34)
				var q := p + Vector3(g.randfn(0.0, 0.55), 0, g.randfn(0.0, 0.5)) * float(x[4])
				if q.z > 1.2 - M * 0.5 and absf(q.x - p.x) < 0.5: continue      # la porta resta sgombra
				q.x = clampf(q.x, p.x - 1.3, p.x + 1.3); q.z = clampf(q.z, p.z - 2.1, p.z + 0.45)
				s.block(q - Vector3(r, 0.05, r * 0.7), q + Vector3(r, r * 1.1, r * 0.7), Color(tint * g.randf_range(0.7, 0.95), 0.25), r * 0.22)
		"sill":
			var w: float = x[3]
			var a := p - side * (w + 0.12) - out.abs() * 0.12 - Vector3.UP * 0.09
			var b := p + side * (w + 0.12) + out.abs() * 0.12
			s.block(a.min(b), a.max(b), Color(tint * 0.8, 0.25), 0.015)
		"beam": put.call("beam", p, Color(0.13, 0.085, 0.05).darkened(g.randf() * 0.3), Basis(Vector3.BACK, g.randf_range(-0.1, 0.1)))
		"cloth": put.call("cloth", p, [RUST, Color(0.20, 0.17, 0.10), Color(0.10, 0.16, 0.12)][g.randi() % 3], Basis(Vector3.UP, atan2(out.x, out.z)) * Basis.from_scale(Vector3(g.randf_range(0.8, 1.3), g.randf_range(0.7, 1.3), 1)))
		"meal":
			for i in g.randi_range(1, 2): put.call("jug", p + side * (g.randf_range(-0.75, -0.35) + i * 1.05), CLAY[g.randi() % 4], turn.call() * Basis.from_scale(Vector3.ONE * g.randf_range(0.65, 0.95)))
			for i in 2:
				var q := p + side * (i * 0.42 - 0.2) - out * g.randf_range(-0.05, 0.14)
				put.call("bowl", q, clay, turn.call())
				if g.randf() < 0.7: put.call("cob%d" % (3 + g.randi() % 3), q + Vector3.UP * 0.045, [Color(0.24, 0.16, 0.08), Color(0.16, 0.18, 0.08), Color(0.20, 0.07, 0.05)][g.randi() % 3], turn.call() * Basis.from_scale(Vector3(0.065, 0.05, 0.065)))
			for i in g.randi_range(1, 3): put.call("bone", p + side * g.randf_range(-0.6, 0.6) - out * g.randf_range(-0.2, 0.2) + Vector3.UP * 0.02, Color(0.50, 0.44, 0.33), turn.call() * Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3.ONE * 0.24))
			if g.randf() < 0.6: put.call("cap", p + side * 0.72 - Vector3.UP * 0.01, glow, turn.call() * Basis.from_scale(Vector3.ONE * 0.10))
		"stools":
			for e: float in [-0.42, 0.42]:
				if g.randf() < 0.2: continue
				var b: Basis = turn.call()
				if g.randf() < 0.25: put.call("stool", p + side * e - out * 0.25 + Vector3.UP * 0.17, Color(tint * 0.5), b * Basis(Vector3.RIGHT, PI / 2))      # rovesciato
				else: put.call("stool", p + side * e, Color(tint * 0.5), b)
		"furs":
			for i in 3: put.call("moss", p + side * (i - 1) * 0.55, FUR[g.randi() % 3], turn.call() * Basis.from_scale(Vector3(1.45, 1.3, 1.25)))
			put.call("moss", p + side * 0.72 + Vector3.UP * 0.05, RUST, Basis(Vector3.UP, atan2(out.x, out.z)) * Basis.from_scale(Vector3(0.75, 2.0, 1.0)))
		"wares":
			for i in 4:
				if g.randf() < 0.25: continue
				var q := p + side * (i * 0.44 - 0.66 + g.randf_range(-0.06, 0.06))
				var k: String = ["jug", "bowl", "basket", "jug"][g.randi() % 4]
				put.call(k, q, WICKER.darkened(g.randf() * 0.3) if k == "basket" else CLAY[g.randi() % 4].darkened(g.randf() * 0.3), turn.call() * Basis.from_scale(Vector3.ONE * (g.randf_range(0.55, 0.85) if k != "bowl" else 1.0)))
		"fire":
			for i in 5: put.call("beam", p + Vector3(g.randf_range(-0.2, 0.2), 0.05 + i * 0.03, g.randf_range(-0.16, 0.16)), Color(0.05, 0.035, 0.028), turn.call() * Basis.from_scale(Vector3(0.6, 0.6, 1.5)))
			for i in 5: put.call("pebble%d" % (g.randi() % 3), p + Vector3(g.randf_range(-0.3, 0.3), 0, g.randf_range(-0.2, 0.2)), Color(0.09, 0.08, 0.07), turn.call() * Basis.from_scale(Vector3.ONE * 0.9))
		"cauldron":
			put.call("cord", p, Color(0.16, 0.12, 0.09), Basis.from_scale(Vector3(1.4, 1.15, 1.4)))
			put.call("pot", p - Vector3.UP * 1.62, Color(0.07, 0.06, 0.055), turn.call())
		"caps":
			for i in g.randi_range(4, 7): put.call("cap", p + Vector3(g.randf_range(-0.22, 0.22), -0.01, g.randf_range(-0.22, 0.22)), glow, turn.call() * Basis.from_scale(Vector3.ONE * g.randf_range(0.10, 0.24)))
		"jar":
			put.call("jug", p, clay, turn.call() * Basis.from_scale(Vector3.ONE * g.randf_range(1.2, 1.7)))
			if g.randf() < 0.5: put.call("jug", p + Vector3(0.22, 0, 0.05) * signf(-p.x if p.x != 0.0 else 1.0), CLAY[g.randi() % 4], turn.call() * Basis.from_scale(Vector3.ONE * 0.8))
		"basket": put.call("basket", p, WICKER, turn.call() * Basis.from_scale(Vector3.ONE * g.randf_range(1.0, 1.4)))
		"bundle":
			var l := g.randf_range(0.35, 0.7)
			put.call("cord", p, ROPE, Basis.from_scale(Vector3(1, l, 1)))
			match g.randi() % 3:
				0: for i in 5: put.call("twig", p - Vector3.UP * (l - 0.05), Color(0.17, 0.16, 0.07), turn.call() * Basis(Vector3.RIGHT, PI - g.randf_range(0.05, 0.3)))
				1: put.call("basket", p - Vector3.UP * (l + 0.2), WICKER, turn.call() * Basis.from_scale(Vector3.ONE * 0.8))
				_: for i in 3: put.call("bone", p - Vector3.UP * (l - 0.03 + i * 0.03), Color(0.46, 0.40, 0.30), turn.call() * Basis(Vector3.RIGHT, PI + 0.2) * Basis.from_scale(Vector3.ONE * 0.3))

## Corpo della casa: muri a scatole, scale come rampe. drawn = [pietra, oggetti] di draw().
static func node(h: Dictionary, drawn: Array, stone: Material, props: Material) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.transform = Transform3D((h.inv as Basis).inverse(), h.pos)
	for i in 2:
		if (drawn[i] as ArrayMesh).get_surface_count() == 0: continue
		var m := MeshInstance3D.new()
		m.mesh = drawn[i]
		m.material_override = stone if i == 0 else props
		b.add_child(m)
	for x: Array in h.boxes:
		if x[3]: continue      # scalini: ci pensa la rampa
		var s := BoxShape3D.new()
		s.size = x[1] - x[0]
		var cs := CollisionShape3D.new()
		cs.shape = s
		cs.position = (x[0] + x[1]) * 0.5
		b.add_child(cs)
	for x: Array in h.doors:
		var o: Vector3 = x[0]
		var d: Vector3 = x[1]
		var l: float = x[2] * RUN
		var y: float = x[2] * RISE
		var w := Vector3(d.z, 0, -d.x) * float(x[3]) * 0.5
		var cv := ConvexPolygonShape3D.new()
		var pts := PackedVector3Array()
		for e: float in [-1.0, 1.0]:
			for q: Vector3 in [o, o + d * l - Vector3.UP * y, o - Vector3.UP * minf(y, 1.4), o + d * l - Vector3.UP * (y + 0.3)]: pts.append(q + w * e)
		cv.points = pts
		var cs := CollisionShape3D.new()
		cs.shape = cv
		b.add_child(cs)
	for q: Vector3 in h.lamps:
		var l := OmniLight3D.new()
		l.position = q
		l.light_color = LIGHT[h.get("epoch", 0)]
		l.light_energy = 0.75
		l.omni_range = 5.5
		l.distance_fade_enabled = true
		l.distance_fade_begin = 34.0
		b.add_child(l)
	if h.has("camino"):
		var light := SpotLight3D.new()
		light.position = h.camino
		light.rotation.x = -PI / 2.0
		light.spot_range = 17.0
		light.spot_angle = 12.0
		light.light_color = Color(0.77, 0.88, 1.0)
		light.light_energy = 16.0
		b.add_child(light)
	return b
