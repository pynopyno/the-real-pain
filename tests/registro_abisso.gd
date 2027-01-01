extends SceneTree
## godot --headless --path . -s res://tests/registro_abisso.gd
const Registro = preload("res://scripts/abisso/registro.gd")
var eseguite := 0
var errori := 0

func prova(ok: bool, nome: String) -> void:
	eseguite += 1
	if not ok:
		errori += 1
		printerr("FAIL ", nome)

func _initialize() -> void:
	var percorso := "user://abisso_test_%d.bin" % OS.get_process_id()
	var registro := Registro.new(1031)
	var rif := {"id":"R2","km":2,"quota":2000,"indice":15,"pos":Vector3(1,-80,2),"extra":self}
	prova(registro.scopri(rif) and registro.crediti == 500, "scoperta gratuita")
	rif.km = 50
	prova(registro.costo("R2") == 80 and not registro.scoperti.R2.has("extra"), "copia isolata")
	prova(not registro.scopri(rif) and not registro.scopri({"id":"x"}), "duplicato o incompleto")
	rif.id = "R50"
	prova(registro.scopri(rif) and not registro.prenota("R50"), "credito insufficiente")
	prova(not registro.prenota("R1") and registro.costo("R1") == -1, "rifugio ignoto")
	prova(registro.prenota("R2") and registro.crediti == 500, "riserva gratuita")
	prova(not registro.prenota("R2") and not registro.compra(15), "riserva esclusiva")
	registro.annulla()
	prova(registro.crediti == 500 and not registro.conferma(), "annullamento")
	prova(registro.prenota("R2") and registro.conferma(), "arrivo")
	prova(not registro.conferma() and registro.crediti == 420, "un solo pagamento")
	prova(not registro.compra(-1) and not registro.compra(421) and registro.compra(20) and registro.crediti == 400, "mercante")
	prova(not registro.salva("user://profilo.json") and not registro.salva("user://../x.bin"), "profilo protetto")
	prova(registro.prenota("R2") and registro.salva(percorso) and registro.salva(percorso), "due scritture")
	var nuovo := Registro.new(1031)
	prova(nuovo.carica(percorso) and nuovo.crediti == 400 and nuovo.scoperti == registro.scoperti, "ripresa")
	prova(not nuovo.conferma() and nuovo.compra(1), "nessun addebito al riavvio")
	prova(not Registro.new(4).carica(percorso), "altro seme")
	for payload in [[Registro.FORMATO, 99, 1031, 2, []], [Registro.FORMATO, 1, 1031, 2, [{}]]]:
		var file := FileAccess.open(percorso, FileAccess.WRITE)
		file.store_buffer(var_to_bytes(payload))
		file.close()
		prova(not nuovo.carica(percorso) and nuovo.crediti == 399 and nuovo.scoperti.size() == 2, "stato incoerente")
	DirAccess.remove_absolute(percorso)
	print("REGISTRO prove ", eseguite, " errori ", errori)
	quit(0 if errori == 0 else 1)
