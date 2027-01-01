extends SceneTree
## godot --headless --path . -s res://tests/contraccolpo.gd
const Colpo = preload("res://scripts/impatto/contraccolpo.gd")
var totale := 0
var errori := 0

func prova(ok: bool, nome: String) -> void:
	totale += 1
	if not ok:
		errori += 1
		printerr("FAIL ", nome)

func risposta(p: Vector3, d := Vector3.BACK, forza := 1.0, zombi := false, parato := false) -> Colpo:
	var c := Colpo.new()
	c.ricevi(d, forza, p, zombi, parato)
	c.avanza(0.08)
	return c

func neutro(c: Colpo) -> bool:
	return not c.attivo and c.bacino == Vector3.ZERO and c.busto == Vector3.ZERO and c.testa == Vector3.ZERO and c.mano_sx == Vector3.ZERO and c.mano_dx == Vector3.ZERO

func _initialize() -> void:
	var petto := Vector3(0, 1.21, -0.15)
	var umano := risposta(petto)
	var testa := risposta(Vector3(0, 1.57, 0))
	var gamba := risposta(Vector3(-0.15, 0.62, 0))
	var addome := risposta(Vector3(0, 0.98, 0))
	var schiena := risposta(petto, Vector3.FORWARD)
	var guardia := risposta(petto, Vector3.BACK, 1.0, false, true)
	var destra := risposta(Vector3(0.24, 1.30, 0))
	var sinistra := risposta(Vector3(-0.24, 1.30, 0))
	prova(umano.zona == "petto" and umano.busto.x > 0.30, "petto")
	prova(testa.zona == "testa" and testa.testa.length() > umano.testa.length() * 2.0, "testa")
	prova(gamba.zona == "gamba" and gamba.bacino.y < umano.bacino.y, "cedimento")
	prova(addome.zona == "addome" and addome.busto.x < 0 and addome.bacino.z > 0, "addome")
	prova(schiena.zona == "schiena" and schiena.busto.x < 0 and schiena.bacino.z < 0, "schiena")
	prova(guardia.zona == "parata" and guardia.busto.length() < umano.busto.length() * 0.5, "parata")
	prova(destra.zona == "spalla" and destra.busto.y * sinistra.busto.y < 0, "torsione")
	prova(destra.mano_dx.y < destra.mano_sx.y and sinistra.mano_dx.y > sinistra.mano_sx.y, "braccio")
	prova(risposta(petto, Vector3.RIGHT).busto.z < 0 and risposta(petto, Vector3.LEFT).busto.z > 0, "laterale")
	prova(risposta(petto, Vector3.BACK, 0.4).busto.length() < umano.busto.length(), "forza")
	prova(risposta(petto, Vector3.BACK, 1.0, true).busto.length() < umano.busto.length() * 0.35, "zombie additivo")
	var c := Colpo.new()
	c.ricevi(Vector3.BACK, 0.0, petto, false)
	prova(neutro(c), "nessuna forza")
	c.ricevi(Vector3.ZERO, 1.0, Vector3.INF, false)
	c.avanza(1.0 / 60.0)
	prova(c.busto.is_finite() and c.busto.length() > 0.01, "primo fotogramma e dati mancanti")
	c.avanza(0.33)
	prova(c.busto.x < 0, "ritorno smorzato")
	c.azzera()
	prova(neutro(c) and c.zona.is_empty(), "reset")
	for i in 8: c.ricevi(Vector3.BACK, 1.4, Vector3(0.3, 1.27, 0), false)
	c.avanza(0.082)
	prova(c.attivo and c.busto.length() <= 0.741 and c.mano_dx.length() <= 0.331 and c.bacino.length() <= 0.281, "raffica limitata")
	c.avanza(1.0)
	prova(neutro(c), "fine della raffica")
	var riferimento := Vector3.ZERO
	for fps in [30, 60, 120]:
		c.azzera()
		c.ricevi(Vector3.BACK, 1.0, petto, false)
		for i in range(roundi(fps * 0.1)): c.avanza(1.0 / fps)
		if fps == 30: riferimento = c.busto
		prova(c.busto.is_equal_approx(riferimento), "tempo a %d fps" % fps)
		for i in fps: c.avanza(1.0 / fps)
		prova(neutro(c), "nessuna deriva a %d fps" % fps)
	print("CONTRACCOLPO prove ", totale, " errori ", errori)
	quit(1 if errori else 0)
