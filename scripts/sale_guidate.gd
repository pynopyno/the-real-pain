extends RefCounted
## Volumi locali di una Hall. La stessa SDF genera superficie e collisioni.
## Le coordinate sono frazioni del raggio. Il piano di transito resta a -0.42.
const NOMI := ["borgo", "cisterna", "gola"]
const SU := Vector3.UP

static func scava(g, i: int, tipo: int, rng: RandomNumberGenerator) -> void:
	var h: Dictionary = g.halls[i]
	if tipo < 0 or tipo >= NOMI.size() or h.r < 15.0: return
	var r: float = h.r
	var c: Vector3 = h.pos
	var specchio := 1 if rng.randi_range(0, 1) == 1 else -1
	# Il lato corto della Hall offre due pareti vicine su cui fondare le mensole.
	var angolo: float = h.h + specchio * PI * 0.5 + rng.randf_range(-0.31, 0.31)
	var x := Vector3(cos(angolo), 0.0, sin(angolo))
	var z := Vector3(-x.z, 0.0, x.x) * specchio
	var scala := rng.randf_range(0.90, 1.08)
	h.schema = NOMI[tipo]
	h.schema_angolo = angolo
	h.schema_specchio = specchio
	h.schema_scala = scala
	# La sfera di rispetto (1.45 r) già prenotata da _build_hall contiene
	# tutti i nuovi scavi. Nessuna prenotazione fittizia fra le porte vere.
	match tipo:
		0:
			# Terrazze degradanti su una parete. Sulla parete opposta Borghi
			# può innestare una loggia se trova un accesso percorribile.
			for j in 3:
				var salita := 0.035 + 0.235 * j
				var p := c + (x * 0.83 + SU * salita + z * (j - 1) * 0.32) * r
				var a := p + SU * (r * 0.16)
				# Scavo libero in alto. Il ripiano è un solido, non un tunnel
				# pedonale da cui _clear_passages dovrebbe rimuovere i solidi.
				g._prim(a - x * r * 0.25, a + x * r * 0.09, r * 0.21, r * 0.19)
				g._solid(p, Vector3(0.41 * scala, 0.085, 0.235) * r, angolo)
			# Costola di roccia al margine, lontana dal centro calpestabile.
			g._solid(c + (x * 0.76 - z * 0.48) * r, Vector3(0.16, 1.25, 0.14) * r, angolo)
		1:
			# Corona in due tronconi, con una breccia larga e una stretta.
			# L'invaso è quello creato da _build_hall e riempito da _fill_lakes.
			var passo := TAU / 12.0
			var quota := 0.12 * scala
			for j in [2, 3, 4, 5, 7, 8, 9, 10]:
				var theta: float = j * passo
				var radiale := x * cos(theta) + z * sin(theta)
				var verso := atan2(radiale.z, radiale.x)
				var mensola := c + (radiale * 0.87 + SU * quota) * r
				g._solid(mensola, Vector3(0.37, 0.088, 0.325) * r, verso)
				if j in [2, 5, 7, 10]:
					var piede := c + radiale * r * 0.79
					g._solid(piede, Vector3(0.13, 1.23, 0.11) * r, verso)
			var volta := c + SU * r * 0.74
			g._prim(volta, volta + x * r * 0.42, r * 0.44, r * 0.31)
		2:
			# Fenditura nella volta, due spalle a quote diverse e impalcati
			# spezzati. Il percorso obbligatorio passa sotto la campata.
			var cima := c + SU * r * 0.91
			g._prim(cima - z * r * 0.54, cima + z * r * 0.54, r * 0.30, r * 0.245)
			for lato: float in [-1.0, 1.0]:
				var quota := (0.32 + lato * 0.072) * scala
				var asse := c + z * r * 0.13
				var radice := asse + x * r * lato * 0.81
				g._solid(radice - SU * r * 0.17, Vector3(0.17, 0.63, 0.18) * r, angolo)
				var bordo := asse + (x * lato * 0.66 + SU * quota) * r
				g._solid(bordo, Vector3(0.51 * scala, 0.09, 0.16) * r, angolo)
				var moncone := bordo - (x * lato * 0.335 + SU * 0.035 - z * 0.075) * r
				g._solid(moncone, Vector3(0.145, 0.082, 0.085) * r, angolo + 0.18 * lato)
