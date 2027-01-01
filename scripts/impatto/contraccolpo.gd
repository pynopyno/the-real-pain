extends RefCounted
## Posa additiva nello spazio del corpo, con il viso verso -Z.
## Le rotazioni sono in radianti e le traslazioni in metri prima della scala della razza.
const MASSIMO := 5

class Impulso:
	var tempo := 0.0
	var velocita := 1.0
	var anca := Vector3.ZERO
	var torace := Vector3.ZERO
	var collo := Vector3.ZERO
	var sx := Vector3.ZERO
	var dx := Vector3.ZERO

var attivo := false
var zona := ""
var bacino := Vector3.ZERO
var busto := Vector3.ZERO
var testa := Vector3.ZERO
var mano_sx := Vector3.ZERO
var mano_dx := Vector3.ZERO
var _colpi: Array[Impulso] = []
var _numero := 0

func ricevi(dir: Vector3, forza: float, punto: Vector3, zombi: bool, parato := false) -> void:
	if not is_finite(forza) or forza <= 0.0: return
	if not punto.is_finite(): punto = Vector3(0, 1.18, 0)
	if not dir.is_finite() or dir.is_zero_approx(): dir = Vector3.BACK
	var d := dir.normalized()
	_numero += 1
	# Il braccio della leva rispetto allo sterno determina il verso della torsione.
	var lato := signf(punto.x)
	if absf(punto.x) < 0.04:
		lato = -signf(d.x) if absf(d.x) > 0.25 else (1.0 if _numero % 2 else -1.0)
	var torsione := clampf((punto.z * d.x - punto.x * d.z) * 2.8, -1.0, 1.0)
	var h := Impulso.new()
	if parato: zona = "parata"
	elif punto.y > 1.43: zona = "testa"
	elif punto.y < 0.86: zona = "gamba"
	elif absf(punto.x) > 0.19 and punto.y >= 1.10: zona = "spalla"
	elif d.z < -0.45: zona = "schiena"
	elif punto.y < 1.09: zona = "addome"
	else: zona = "petto"

	var colpita := Vector3(lato * 0.11, -0.15, 0.16)
	var libera := Vector3(-lato * 0.07, -0.04, 0.09)
	h.anca = Vector3(d.x * 0.092, -0.085 + d.y * 0.045, d.z * 0.11)
	h.torace = Vector3(d.z * 0.39, torsione * 0.32 - lato * 0.055, -d.x * 0.43)
	h.collo = Vector3(d.z * 0.14, torsione * 0.13, -d.x * 0.17)
	match zona:
		"testa":
			h.anca *= 0.50
			h.torace *= 0.74
			h.collo = Vector3(0.52 * d.z + 0.18 * d.y, torsione * 0.34 - lato * 0.14, -0.52 * d.x)
			libera.y = -0.14
		"spalla":
			h.torace.y += -lato * d.z * 0.23
			h.torace.z -= lato * 0.16
			colpita = Vector3(lato * 0.17, -0.25, 0.22)
			libera = Vector3(-lato * 0.06, 0.10, -0.08)
		"addome":
			h.anca += Vector3(0, -0.068, 0.061)
			h.torace.x = -0.47
			h.collo.x = -0.18
			colpita = Vector3(-lato * 0.078, -0.19, 0.18)
			libera = Vector3(lato * 0.09, -0.11, 0.17)
		"gamba":
			h.anca = Vector3(-lato * 0.096, -0.235, d.z * 0.053)
			h.torace = Vector3(-0.25, torsione * 0.19, lato * 0.31 - d.x * 0.14)
			h.collo.x += 0.12
			libera = Vector3(-lato * 0.24, 0.13, -0.07)
			h.velocita = 0.89
		"schiena":
			h.torace.x -= 0.19
			h.anca.z -= 0.048
			colpita.z = -0.16
			libera.z = -0.12
		"parata":
			h.torace *= 0.34
			h.anca *= 0.31
			h.collo *= 0.26
			colpita = Vector3(d.x * 0.065, 0.043, 0.145)
			libera = colpita * 0.76
			h.velocita = 1.55

	# Lo zombie ha già una risposta di base. Si aggiunge soprattutto la torsione locale.
	var intensita := clampf(forza, 0.05, 1.4) * (0.27 if zombi else 1.0)
	h.velocita *= 1.0 + 0.042 * float(_numero % 3 - 1)
	h.anca *= intensita
	h.torace *= intensita
	h.collo *= intensita
	h.sx = (colpita if lato < 0 else libera) * intensita
	h.dx = (colpita if lato > 0 else libera) * intensita
	if _colpi.size() >= MASSIMO: _colpi.pop_front()
	_colpi.append(h)
	attivo = true

func _onda(t: float, picco: float, fine: float, ritorno: float) -> float:
	# Risposta immediata, frenata più lunga e un solo rimbalzo smorzato.
	if t < picco: return 1.0 - pow(1.0 - t / picco, 2.0)
	if t < fine: return 1.0 - (1.0 + ritorno) * smoothstep(picco, fine, t)
	return -ritorno * (1.0 - smoothstep(fine, fine * 1.56, t))

func avanza(dt: float) -> void:
	if not attivo: return
	_neutro()
	for i in range(_colpi.size() - 1, -1, -1):
		var h := _colpi[i]
		h.tempo += maxf(0.0, dt) * h.velocita
		var t := h.tempo
		if t >= 0.65:
			_colpi.remove_at(i)
			continue
		testa += h.collo * _onda(t, 0.048, 0.21, 0.23)
		busto += h.torace * _onda(t, 0.093, 0.33, 0.13)
		bacino += h.anca * _onda(t, 0.154, 0.414, 0.046)
		var braccia := _onda(t, 0.115, 0.308, 0.10)
		mano_sx += h.sx * braccia
		mano_dx += h.dx * braccia
	attivo = not _colpi.is_empty()
	bacino = bacino.limit_length(0.28)
	busto = busto.limit_length(0.74)
	testa = testa.limit_length(0.68)
	mano_sx = mano_sx.limit_length(0.33)
	mano_dx = mano_dx.limit_length(0.33)

func _neutro() -> void:
	bacino = Vector3.ZERO
	busto = Vector3.ZERO
	testa = Vector3.ZERO
	mano_sx = Vector3.ZERO
	mano_dx = Vector3.ZERO

func azzera() -> void:
	_colpi.clear()
	_neutro()
	attivo = false
	zona = ""
	_numero = 0
