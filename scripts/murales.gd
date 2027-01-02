class_name Murales
extends RefCounted
## Murales e segni di Codex sulle pareti (0.63). Il piano si fa una volta per caverna, su un worker, solo dal seme: uguale per tutti.
## Pochi: uno ogni RARI metri nelle gallerie, firme e tacche piu' spesso, e qualche hall dipinta tutt'attorno fino a 10 m.
## Le varianti (1-4) hanno meno dettaglio: dai 5 metri in su solo l'originale, che resta netto anche a un passo.
## Ogni disegno si proietta in coordinate di mondo su tutti i blocchi che tocca, cosi' non si taglia dove un blocco finisce.

const CARTELLA := "res://assets/murali/"      ## se manca, niente murales
const OPERE := ["gabbia", "ascolto", "veggente", "mattone", "fumo", "collo", "profili", "fauci", "labirinto", "falce", "citta", "tricefalo", "grido", "folla"]
const SEGNI := ["anello", "mara", "nur", "mio", "nilo", "arco", "borgo"]
const GRANDI := ["gabbia", "ascolto", "veggente", "mattone", "fumo", "collo", "citta", "tricefalo", "folla"]      ## originali abbastanza fitti per 10 m
const LARGHI := {"ascolto": 0.67, "citta": 0.51, "collo": 0.50, "falce": 0.99, "fauci": 1.01, "folla": 1.48, "fumo": 0.51, "gabbia": 0.67, "grido": 1.02, "labirinto": 1.02, "mattone": 0.75, "profili": 0.99, "tricefalo": 0.53, "veggente": 0.75}
const RARI := 130.0                         ## la rete e' lunga chilometri: cosi' se ne incontra uno ogni tanto
const RARI_SEGNI := 60.0
const HALL := 0.05                            ## quota di hall dipinte; almeno una per caverna, se c'e' dove
const POSTI := 4                              ## per blocco, come in murales.gdshaderinc

static func ci_sono() -> bool: return ResourceLoader.exists(CARTELLA + "gabbia/0.webp")

## {"opere": [{slug, n, base, fronte, alto, largo, spesso, pende, usura, hall}], "blocchi": {cella: [indici]}}
static func piano(g: CaveGen) -> Dictionary:
	var out := {"opere": [], "blocchi": {}}
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([g.seed_v, g.level, "murales"])
	_hall(g, rng, out)
	var siti := _gallerie(g)
	var mazzo := []
	for s: Array in siti:
		var c: Vector3 = s[1]
		if not _lontano(out, c, RARI): continue
		if mazzo.is_empty(): mazzo = _mischia(OPERE, rng)
		var alto := 1.8
		if s[5] >= 5.4 and rng.randf() < 0.5: alto = 5.4
		elif s[5] >= 3.6 and rng.randf() < 0.85: alto = 3.6
		var slug: String = mazzo.pop_back()
		var o := _opera(slug, rng.randi_range(0, 4) if alto < 5.0 else 0, s[3], s[2], alto, 1.9, s[4], g, rng)
		if _metti(out, g, o) and rng.randf() < 0.4:      # una firma in basso, di lato
			var lato := Vector3.UP.cross(s[2] as Vector3) * (1.0 if rng.randf() < 0.5 else -1.0)
			_metti(out, g, _opera(SEGNI[rng.randi() % SEGNI.size()], rng.randi_range(0, 4), o.base + lato * (o.alto * o.largo * 0.5 + 0.5) + Vector3.UP * 0.25, s[2], 1.1, 1.9, 0.0, g, rng))
	for s: Array in siti:
		if not _lontano(out, s[1], RARI_SEGNI): continue
		_metti(out, g, _opera(SEGNI[rng.randi() % SEGNI.size()], rng.randi_range(0, 4), s[3] + Vector3.UP * rng.randf_range(0.3, 0.8), s[2], rng.randf_range(1.1, 1.7), 1.9, s[4], g, rng))
	return out

static func _mischia(a: Array, rng: RandomNumberGenerator) -> Array:
	var m := a.duplicate()
	for i in range(m.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: Variant = m[i]; m[i] = m[j]; m[j] = t
	return m

static func _lontano(out: Dictionary, p: Vector3, d: float) -> bool:
	for o: Dictionary in out.opere:
		if (o.base as Vector3).distance_squared_to(p) < d * d: return false
	return true

static func _opera(slug: String, n: int, base: Vector3, fronte: Vector3, alto: float, spesso: float, pende: float, g: CaveGen, rng: RandomNumberGenerator) -> Dictionary:
	# piu' giu' sono piu' vecchi e consumati, ma sempre leggibili
	var giu := clampf(-base.y / maxf(g.depth, 1.0), 0.0, 1.0)
	return {"slug": slug, "n": n, "base": base, "fronte": fronte, "alto": alto, "largo": LARGHI.get(slug, 1.0) if n == 0 else (1.48 if slug == "folla" else 0.99),
		"spesso": spesso, "pende": pende, "usura": (0.10 + 0.25 * giu + rng.randf_range(0.0, 0.15)) * (0.5 if slug in SEGNI else 1.0), "hall": false}

## Segna i blocchi che tocca. Se uno e' gia' pieno il disegno non si fa: meglio niente che mezzo.
static func _metti(out: Dictionary, g: CaveGen, o: Dictionary) -> bool:
	var f: Vector3 = o.fronte
	var x := Vector3(f.z, 0, -f.x)
	var mezzo: float = o.alto * o.largo * 0.5
	var mid: Vector3 = o.base + Vector3.UP * o.alto * 0.5
	if g.off_top(mid) < 9.0 or g.off_fin(mid) < 9.0 or g.near_opening(mid + f * 1.5) or g.statue_near(mid + f, 1.5): return false
	var box := AABB(o.base, Vector3.ZERO)
	for a: float in [-mezzo, mezzo]:
		for b: float in [-o.spesso, o.spesso]:
			for h: float in [0.0, o.alto]: box = box.expand(o.base + x * a + f * b + Vector3.UP * (h + a * o.pende))
	box = box.grow(1.2)
	var celle := []
	var lo := CaveGen.cell(box.position)
	var hi := CaveGen.cell(box.end)
	for i in range(lo.x, hi.x + 1):
		for j in range(lo.y, hi.y + 1):
			for k in range(lo.z, hi.z + 1):
				var c := Vector3i(i, j, k)
				if out.blocchi.get(c, []).size() >= POSTI: return false
				celle.append(c)
	for c: Vector3i in celle:
		if not out.blocchi.has(c): out.blocchi[c] = []
		out.blocchi[c].append(out.opere.size())
	out.opere.append(o)
	return true

## Quanto e' piana e libera la parete per un disegno alto e largo cosi': -1 se non va.
static func _parete(g: CaveGen, c: Vector3, n: Vector3, d: float, sotto: float, alto: float, mezzo: float, fuori: float, colonne: int, righe: int) -> float:
	var x := Vector3(n.z, 0, -n.x)
	var male := 0.0
	var tot := 0
	for i in colonne:
		for j in righe:
			var q := c + x * lerpf(-mezzo, mezzo, (i + 0.5) / colonne) + Vector3.UP * (lerpf(0.0, alto, (j + 0.5) / righe) - sotto)
			tot += 1
			if g.sdf(q) > -0.3: male += 1.0; continue
			var r := g.march(q, -n, d + fuori + 1.0)
			if r < 0.0 or absf(r - d) > fuori: male += 1.0
			elif g.normal(q - n * r, 0.4).dot(n) < 0.4: male += 0.7
	return -1.0 if male > tot * 0.2 else 1.0 - male / tot

## [voto, centro del passaggio, normale, base, pendenza, altezza libera], dal migliore. Parte dalla ricerca di Codex, sfoltita.
static func _gallerie(g: CaveGen) -> Array:
	var res := []
	for l: Dictionary in g.links:
		if l.kind in ["buco", "abisso", "strettoia"]: continue
		var pts: PackedVector3Array = l.pts
		for j in range(1, pts.size() - 1):
			var c := pts[j]
			var dir := (pts[j + 1] - pts[j - 1]).normalized()
			if absf(dir.y) > 0.19 or g.sdf(c) > -1.2: continue
			dir = Vector3(dir.x, 0, dir.z).normalized()
			if dir.is_zero_approx(): continue
			var sotto := g.march(c, Vector3.DOWN, 4.4)
			var sopra := g.march(c, Vector3.UP, 6.0)
			if sopra < 0.0: sopra = 6.0
			if sotto < 0.6: continue
			var a := g.march(c - dir * 3.0, Vector3.DOWN, 5.0)
			var b := g.march(c + dir * 3.0, Vector3.DOWN, 5.0)
			if minf(a, b) < 0.5 or absf(a - b) > 1.4: continue
			for s: float in [-1.0, 1.0]:
				var n := dir.cross(Vector3.UP) * s
				var d := g.march(c, -n, 6.0)
				if d < 1.4: continue
				var libera := (sotto + sopra) * 0.88
				var alto := 5.4 if libera >= 5.4 else 3.6 if libera >= 3.6 else 1.8
				if libera < 1.9: continue
				var v := _parete(g, c, n, d, sotto - 0.25, alto, alto * 0.5, 1.6, 4, 3)
				if v < 0.0: continue
				var x := Vector3(n.z, 0, -n.x)
				res.append([v + alto * 0.05 + _sorte(g, c), c, n, c - n * d + Vector3.DOWN * (sotto - 0.25), (a - b) / 6.0 * signf(x.dot(dir)), libera])
	res.sort_custom(func(p: Array, q: Array) -> bool: return p[0] > q[0])
	return res

static func _sorte(g: CaveGen, p: Vector3) -> float: return (hash([g.seed_v, Vector3i(p)]) % 1000) / 2000.0

## Hall dipinte: disegni giganti in fila su tutta la parete, quanti ce ne stanno.
static func _hall(g: CaveGen, rng: RandomNumberGenerator, out: Dictionary) -> void:
	var order := _mischia(range(g.tops.size(), g.fin0()), rng)
	var voglio := maxi(1, roundi(order.size() * HALL))
	for i: int in order:
		if voglio <= 0: return
		var H: Dictionary = g.halls[i]
		if H.r < 9.0: continue
		var prove := []
		var mazzo := _mischia(GRANDI, rng)
		var ang := rng.randf() * TAU
		var fine := ang + TAU
		while ang < fine - 0.15:
			var n := -Vector3(cos(ang), 0, sin(ang))
			var fatto := false
			for alto: float in [10.0, 8.0, 6.0]:
				var c := Vector3(H.pos.x, H.floor + 1.6, H.pos.z)
				if g.sdf(c) > -1.0: break
				var d := g.march(c, -n, H.r * 1.8 + 6.0)
				if d < 5.0: break
				# il pavimento ai piedi della parete, non al centro
				var piede := c - n * (d - 1.6)
				var giu := g.march(piede, Vector3.DOWN, 7.0)
				if giu < 0.3: continue
				var slug: String = mazzo.back()
				var largo: float = alto * LARGHI[slug]
				if _parete(g, piede, n, 1.6, giu - 0.3, alto, largo * 0.5, 2.6, 5, 5) < 0.0: continue
				prove.append(_opera(slug, 0, piede - n * 1.6 + Vector3.DOWN * (giu - 0.3), n, alto, 3.0, 0.0, g, rng))
				prove[-1].hall = true
				mazzo.pop_back()
				if mazzo.is_empty(): mazzo = _mischia(GRANDI, rng)
				ang += (largo + 1.2) / d
				fatto = true
				break
			if not fatto: ang += 0.14
		if prove.size() < 3: continue      # una hall o e' dipinta davvero o niente
		var messi := 0
		for o: Dictionary in prove: messi += int(_metti(out, g, o))
		if messi >= 2: voglio -= 1

## Lo shader della roccia con i murales dentro. Uno solo per tutti i blocchi: nessuno scatto quando ne appare uno.
static func innesta(m: ShaderMaterial) -> bool:
	var src := m.shader.code
	var crosta := "{crosta(ALBEDO,ROUGHNESS,NORMAL,wp,n,UV,UV2.x,1.-smoothstep(24.,33.,dist),"
	if not src.contains("void fragment()") or src.contains("murales.gdshaderinc"): return false
	src = src.replace("void fragment()", "#include \"res://shaders/murales.gdshaderinc\"\nvoid fragment()")
	var riga := "float mur=ground>.5 && dist<70. ? murales(wp,n,dist,wet,grain,ALBEDO,ROUGHNESS) : 0.;\n"
	var at := src.find("if(ground>.5 && dist<33.)" + crosta)
	if at >= 0:
		src = src.insert(at, riga).replace(crosta, crosta.replace(",1.-smoothstep(24.,33.,dist),", ",(1.-.9*mur)*(1.-smoothstep(24.,33.,dist)),"))
	else: src = src.insert(src.rfind("}"), riga)
	var sh := Shader.new()
	sh.code = src
	m.shader = sh
	return true

static func percorso(o: Dictionary) -> String: return CARTELLA + "%s/%d.webp" % [o.slug, o.n]

static func materiale(base: ShaderMaterial, opere: Array) -> ShaderMaterial:
	var m := base.duplicate(false) as ShaderMaterial
	var tex := []
	var b := PackedVector4Array()
	var f := PackedVector4Array()
	var k := PackedVector4Array()
	for i in POSTI:
		if i >= opere.size():
			tex.append(null)
			b.append(Vector4.ZERO); f.append(Vector4.ZERO); k.append(Vector4.ZERO)
			continue
		var o: Dictionary = opere[i]
		tex.append(load(percorso(o)))
		b.append(Vector4(o.base.x, o.base.y, o.base.z, o.alto))
		f.append(Vector4(o.fronte.x, o.fronte.z, o.spesso, o.pende))
		var t := tex[-1] as Texture2D
		k.append(Vector4(float(t.get_width()) / t.get_height(), o.usura, 0.95, 0))
	m.set_shader_parameter("mur_tex", tex)
	m.set_shader_parameter("mur_base", b)
	m.set_shader_parameter("mur_fronte", f)
	m.set_shader_parameter("mur_modo", k)
	return m
