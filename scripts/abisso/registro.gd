extends RefCounted
## Registro locale della demo. La prenotazione vive solo durante il trasporto.
const VERSIONE := 1
const COSTO_KM := 40
const FORMATO := "TRP-ABISSO"
const MAX_KM := 230584300921369395 # limite del prodotto 40 * km in int64

var crediti: int
var scoperti: Dictionary = {}
var _radice: int
var _destinazione := ""
var _prezzo := 0

func _init(radice: int, saldo_iniziale: int = 500) -> void:
	_radice = radice
	crediti = maxi(0, saldo_iniziale)

# Selezione esplicita dei campi. Niente nodi o riferimenti al tratto in memoria.
static func _scheda(r: Dictionary) -> Dictionary:
	if not r.get("id") is String or r.id.strip_edges().is_empty(): return {}
	for campo in ["km", "quota", "indice"]:
		if not r.get(campo) is int or r[campo] < 0: return {}
	if r.km > MAX_KM or not r.get("pos") is Vector3 or not r.pos.is_finite(): return {}
	return {"id":r.id, "km":r.km, "quota":r.quota, "indice":r.indice, "pos":r.pos}

func scopri(rifugio: Dictionary) -> bool:
	var r := _scheda(rifugio)
	if r.is_empty() or scoperti.has(r.id): return false
	scoperti[r.id] = r
	return true

func costo(id: String) -> int:
	var r: Variant = scoperti.get(id)
	if not r is Dictionary or _scheda(r).is_empty() or r.id != id: return -1
	return COSTO_KM * r.km

func prenota(id: String) -> bool:
	if not _destinazione.is_empty(): return false
	var prezzo := costo(id)
	if prezzo < 0 or prezzo > crediti: return false
	_destinazione = id
	_prezzo = prezzo
	return true

func conferma() -> bool:
	if _destinazione.is_empty() or costo(_destinazione) != _prezzo or _prezzo > crediti: return false
	crediti -= _prezzo
	annulla()
	return true

func annulla() -> void:
	_destinazione = ""
	_prezzo = 0

func compra(prezzo: int) -> bool:
	if not _destinazione.is_empty() or prezzo <= 0 or prezzo > crediti: return false
	crediti -= prezzo
	return true

static func _percorso_valido(p: String) -> bool:
	if not p.begins_with("user://") or p.contains("..") or p.contains("\\"): return false
	var nome := p.trim_prefix("user://")
	return nome.is_valid_filename() and nome.get_extension().to_lower() in ["bin", "dat", "sav"]

func salva(percorso: String) -> bool:
	if not _percorso_valido(percorso) or crediti < 0: return false
	var elenco := []
	for id in scoperti:
		if not id is String or costo(id) < 0: return false
		elenco.append(_scheda(scoperti[id]))
	var dati := var_to_bytes([FORMATO, VERSIONE, _radice, crediti, elenco])
	var tmp := percorso + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if not file: return false
	file.store_buffer(dati)
	file.flush()
	var ok := file.get_error() == OK and file.get_length() == dati.size()
	file.close()
	if not ok: return false
	return DirAccess.rename_absolute(tmp, percorso) == OK

func carica(percorso: String) -> bool:
	if not _percorso_valido(percorso) or not FileAccess.file_exists(percorso): return false
	var dati := FileAccess.get_file_as_bytes(percorso)
	if dati.size() < 8: return false
	var stato: Variant = bytes_to_var(dati)
	if not stato is Array or stato.size() != 5: return false
	if not stato[0] is String or stato[0] != FORMATO: return false
	if not stato[1] is int or stato[1] != VERSIONE: return false
	if not stato[2] is int or stato[2] != _radice: return false
	if not stato[3] is int or stato[3] < 0 or not stato[4] is Array: return false
	var nuovi := {}
	for valore in stato[4]:
		if not valore is Dictionary: return false
		var r := _scheda(valore)
		if r.is_empty() or nuovi.has(r.id): return false
		nuovi[r.id] = r
	# Il salvataggio resta coerente anche se l'app viene chiusa durante l'ingresso.
	scoperti = nuovi
	crediti = stato[3]
	annulla()
	return true
