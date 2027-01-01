class_name Massi
extends RefCounted
## Massi di copertura nelle hall e nelle sale grandi (richiesta del committente): bassi fino al petto, alti piu' di una persona.
## Un masso e' un solido convesso fatto di piani: cio' che si vede, cio' che urta e cio' che ferma sguardi e colpi
## sono la stessa forma. Sta in CaveGen.sdf ma non in bare(), come le statue. Lo disegna il blocco che ne contiene la base.
## Qui dentro mai CaveWorld ne' Net: lo usa CaveGen.

const DEEP := 1.2                  ## quanto affonda sotto il pavimento

## Le misure soltanto: per cercare il posto bastano. r = ingombro in piano, che la forma finita non supera mai.
static func size(g: RandomNumberGenerator, pos: Vector3, tall: bool) -> Dictionary:
	var h := g.randf_range(2.2, 3.3) if tall else g.randf_range(1.2, 1.42)
	var a := g.randf_range(1.05, 1.7)
	return {"pos": pos, "h": h, "a": a, "b": a * g.randf_range(0.62, 0.92), "r": a * 1.1, "tall": tall}

## Scheggia un uovo squadrato con una ventina di tagli. cut: [[normale, distanza]], far: raggio che lo contiene.
static func carve(m: Dictionary, g: RandomNumberGenerator) -> void:
	var yaw := g.randf() * TAU
	var lean := Vector3(g.randf_range(-0.22, 0.22), 0, g.randf_range(-0.22, 0.22))
	var cut := []
	for ring: Array in [[7, -0.02, 0.2], [6, 0.35, 0.8], [4, 1.1, 2.2], [1, 6.0, 9.0]]:
		var off := g.randf() * TAU
		for i: int in ring[0]:
			var t: float = off + (i + g.randf_range(-0.3, 0.3)) * TAU / ring[0]
			var n := Vector3(cos(t), g.randf_range(ring[1], ring[2]), sin(t)).normalized()
			# fianchi ripidi e testa tonda: distanza di un superellissoide, piu' un po' di caso
			var c := pow(pow(m.a * absf(n.x), 1.4) + pow(m.h * absf(n.y), 1.4) + pow(m.b * absf(n.z), 1.4), 1.0 / 1.4)
			c *= g.randf_range(0.84, 1.0) if ring[1] < 6.0 else 1.0
			cut.append([(n.rotated(Vector3.UP, yaw) - lean * n.y * 0.6).normalized(), c])
	# niente punte oltre l'altezza voluta: da dietro i bassi, in piedi, si deve vedere e sparare
	cut.append([Vector3(g.randf_range(-0.1, 0.1), 1, g.randf_range(-0.1, 0.1)).normalized(), m.h])
	cut.append([Vector3.DOWN, DEEP])
	m.cut = cut
	var wide := 0.0
	for p in faces(m): wide = maxf(wide, Vector2(p.x, p.z).length())
	if wide > m.r:
		var k: float = m.r / wide
		for c: Array in cut: if c[0] != Vector3.DOWN: c[1] *= lerpf(k, 1.0, absf(c[0].y))
	m.far = 0.0
	for p in faces(m): m.far = maxf(m.far, p.length())

## La stessa forma da vedere: facce spezzate e mosse di pochi centimetri, cosi' non sembra tagliata a macchina.
static func skin(m: Dictionary) -> PackedVector3Array:
	var f := faces(m)
	var out := PackedVector3Array()
	for i in range(0, f.size(), 3):
		var a := f[i]
		var b := f[i + 1]
		var c := f[i + 2]
		var ab := (a + b) * 0.5
		var bc := (b + c) * 0.5
		var ca := (c + a) * 0.5
		for p: Vector3 in [a, ab, ca, ab, b, bc, ca, bc, c, ab, bc, ca]:
			out.append(p + p.normalized() * 0.07 * (sin(p.x * 5.1 + p.y * 3.3) + sin(p.z * 4.7 - p.y * 4.1 + 1.3)))
	return out

## Distanza dal masso, negativa dentro. Da lontano basta la sfera che lo contiene.
static func dist(m: Dictionary, p: Vector3) -> float:
	var o := p - (m.pos as Vector3)
	var l: float = o.length() - m.far
	if l > 2.5: return l
	var d := -1e9
	for c: Array in m.cut: d = maxf(d, (c[0] as Vector3).dot(o) - c[1])
	return d

## Triangoli del solido, rispetto alla base: ogni piano ritagliato da tutti gli altri.
static func faces(m: Dictionary) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in m.cut.size():
		var n: Vector3 = m.cut[i][0]
		var u := n.cross(Vector3.RIGHT if absf(n.x) < 0.8 else Vector3.UP).normalized() * 9.0
		var v := n.cross(u)
		var o: Vector3 = n * m.cut[i][1]
		var poly := PackedVector3Array([o - u - v, o - u + v, o + u + v, o + u - v])
		for j in m.cut.size():
			if j == i: continue
			var q := PackedVector3Array()
			var nj: Vector3 = m.cut[j][0]
			var c: float = m.cut[j][1]
			for k in poly.size():
				var a := poly[k]
				var b := poly[(k + 1) % poly.size()]
				var da := nj.dot(a) - c
				var db := nj.dot(b) - c
				if da <= 0.0: q.append(a)
				if (da < 0.0) != (db < 0.0) and absf(da - db) > 1e-6: q.append(a.lerp(b, da / (da - db)))
			poly = q
			if poly.size() < 3: break
		for k in range(1, poly.size() - 1):
			for x: Vector3 in [poly[0], poly[k], poly[k + 1]]: out.append(x)
	return out
