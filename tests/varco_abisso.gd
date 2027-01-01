extends SceneTree
## godot --headless --path . -s res://tests/varco_abisso.gd
## Verifica il piano di separazione sulla geometria generata, non solo sul grafo.
const Tratto = preload("res://scripts/abisso/tratto.gd")
const PASSO := 0.5
var errori := 0
var celle := 0
var campioni := 0
var aria := 0
var percorsi := 0
var passi := 0
var luce_min := INF
var caso := ""

func controlla(ok: bool, motivo: String) -> void:
	if ok: return
	errori += 1
	if errori <= 12: printerr("FAIL ", caso, " ", motivo)

func _initialize() -> void:
	var inizio := Time.get_ticks_msec()
	var visti := {}
	# Cercare i casi con il pianificatore reale senza fissare il suo RNG.
	for km in range(1, 2001):
		var seme: int = [704, 1001, 1031, 2027][km % 4]
		var programma := Tratto.piano(seme, km)
		var n := programma.size()
		if visti.has(n): continue
		caso = "seme %d km %d" % [seme, km]
		if n < 2 or n > 10:
			controlla(false, "numero rifugi %d" % n)
			continue
		var indice: int = programma[0].indice
		var attesi := {}
		for r in programma:
			controlla(r.indice == indice, "rifugi in tratti distinti")
			controlla(not attesi.has(r.id), "id ripetuto")
			attesi[r.id] = true
		var t := Tratto.new(seme, indice)
		var prima := campioni
		var prima_aria := aria
		verifica_percorsi(t, attesi)
		scansiona(t)
		print(caso, " tratto ", indice, " rifugi ", n, " piano ", campioni - prima, " aria ", aria - prima_aria)
		visti[n] = true
		if visti.size() == 9: break
	caso = "copertura"
	for n in range(2, 11): controlla(visti.has(n), "manca il caso da %d rifugi" % n)
	print("VARCO | tratti ", visti.size(), " celle ", celle, " campioni piano ", campioni,
		" aria ", aria, " percorsi ", percorsi, " campioni vie ", passi, " luce min ", luce_min,
		" ms ", Time.get_ticks_msec() - inizio, " FALLITI ", errori)
	quit(1 if errori else 0)

func verifica_percorsi(t: Tratto, attesi: Dictionary) -> void:
	controlla(t.rifugi.size() == attesi.size(), "numero di rifugi diverso dal piano")
	controlla(t.varchi.size() == t.rifugi.size(), "manca un percorso per rifugio")
	controlla(t.vie.size() == 2, "attese due vie")
	if t.vie.size() != 2: return
	var sopra := PackedVector3Array()
	var sotto := PackedVector3Array()
	for lato in 2:
		var a: Vector3 = Tratto.bordo(t.seme, t.indice, lato).p
		var b: Vector3 = Tratto.bordo(t.seme, t.indice + 1, lato).p + Vector3.DOWN * Tratto.H
		sopra.append(a)
		sotto.append(b)
		controlla(t.vie[lato].size() >= 2 and t.vie[lato][0].is_equal_approx(a)
			and t.vie[lato][-1].is_equal_approx(b), "imbocchi incoerenti lato %d" % lato)
		controlla(a.z * b.z < 0.0 and a.z * sopra[0].z > 0.0, "porte non separate da z=0")
	var ingressi := {}
	var uscite := {}
	for i in mini(t.rifugi.size(), t.varchi.size()):
		var r := t.rifugi[i]
		var via := t.varchi[i]
		controlla(attesi.erase(r.id), "id estraneo o duplicato " + str(r.id))
		controlla(is_zero_approx(r.pos.z) and t.sicuro(r.pos), "centro fuori dal varco")
		controlla(is_equal_approx(r.raggio, 11.0), "raggio del rifugio")
		if via.size() < 3:
			controlla(false, "via incompleta")
			continue
		var partenza := porta(sopra, via[0])
		var arrivo := porta(sotto, via[-1])
		var centro := false
		var libera := true
		for j in range(1, via.size()):
			if via[j].is_equal_approx(r.pos): centro = true
			var segmenti := maxi(1, ceili(via[j - 1].distance_to(via[j])))
			for k in range(0 if j == 1 else 1, segmenti + 1):
				var p := via[j - 1].lerp(via[j], float(k) / segmenti)
				var luce := -t.sdf(p)
				passi += 1
				luce_min = minf(luce_min, luce)
				if not (luce > 0.38):
					if libera: controlla(false, "via %d ostruita in %s, luce %.3f" % [i, p, luce])
					libera = false
		controlla(partenza >= 0 and arrivo >= 0 and centro, "via %d non collega porte e centro" % i)
		if libera and centro and partenza >= 0 and arrivo >= 0:
			ingressi[partenza] = true
			uscite[arrivo] = true
			percorsi += 1
	controlla(attesi.is_empty(), "rifugi previsti mancanti")
	controlla(ingressi.size() == 2 and uscite.size() == 2, "percorso completo assente per una porta")

func porta(punti: PackedVector3Array, p: Vector3) -> int:
	for i in punti.size():
		if punti[i].is_equal_approx(p): return i
	return -1

func scansiona(t: Tratto) -> void:
	var aperti := {}
	var n := roundi(Tratto.CELL / PASSO)
	for c: Vector3i in t._ip:
		if c.z != 0 or c.y < -Tratto.CELLE or c.y >= 0: continue
		celle += 1
		var base := Vector3(c) * Tratto.CELL
		for ix in n:
			for iy in n:
				var p := base + Vector3(ix * PASSO, iy * PASSO, 0)
				campioni += 1
				var d := t.sdf(p)
				if not is_finite(d):
					controlla(false, "SDF non finita in " + str(p))
					continue
				if d >= 0.0: continue
				aria += 1
				var zone := 0
				for r in t.rifugi:
					if p.distance_to(r.pos) <= r.raggio:
						zone += 1
						aperti[r.id] = true
				if zone != 1 or not t.sicuro(p):
					controlla(false, "aria in %s, zone sicure %d" % [p, zone])
	controlla(aperti.size() == t.rifugi.size(), "rifugio senza aria nel piano")
