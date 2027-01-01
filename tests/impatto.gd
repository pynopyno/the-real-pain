extends Node3D
## godot --headless --path . res://tests/impatto.tscn
## Pilota Avatar a passo fisso. Non crea partite e non accede al profilo.
const DT := 1.0 / 60.0
const ESITI := ["vuoto", "carne", "parata", "roccia"]
var totale := 0
var errori := 0
var scarto_piedi := 0.0

func prova(ok: bool, nome: String) -> void:
	totale += 1
	if not ok:
		errori += 1
		printerr("FAIL ", nome)

func attore(razza: int, infetto := false) -> Avatar:
	var v := Avatar.new()
	v.zed = infetto
	v.position = Vector3(3.0, 0.5, 1.0)
	v.ext = [v.position, 0.7, 0.0, Player.M.WALK, false, "zed" if infetto else "machete", 100.0,
		0, PackedVector3Array(), 0.0, Vector3.BACK]
	add_child(v)
	v.setup(32000 + razza, Body.ZED if infetto else Body.FOE, "", razza)
	v._yaw = v.ext[1]
	v.apply(v.ext)
	v.set_process(false)
	for i in 18: v._process(DT)
	return v

func colpisci(v: Avatar, punto: Vector3) -> void:
	v.flinch(v._body.global_basis.z, 1.0, v._body.to_global(punto * v._man.size))

func verifica_corpo(razza: int) -> void:
	var v := attore(razza)
	var base := attore(razza)
	var m := v._man
	var prefisso: String = Body.NAMES[razza] + " "
	var t := m.trauma
	var inizio := v.position
	colpisci(v, Vector3(-0.15, 0.53, 0.0))
	var scarto := 0.0
	for i in 18:
		v._process(DT)
		base._process(DT)
		for osso in ["Foot_L", "Foot_R"]:
			var a := m._to.affine_inverse() * m._at(osso)
			var b := base._man._to.affine_inverse() * base._man._at(osso)
			scarto = maxf(scarto, a.distance_to(b))
	scarto_piedi = maxf(scarto_piedi, scarto)
	prova(t.zona == "gamba" and t.bacino.y < -0.02, prefisso + "cedimento")
	prova(scarto < 0.05 * m.size, prefisso + "piedi rispetto alla posa base, metri %f" % scarto)
	prova(v.position == inizio and v._body.position.is_zero_approx(), prefisso + "nessuno spostamento della radice")
	base.free()
	colpisci(v, Vector3(0.27, 1.24, 0))
	v._process(DT)
	prova(t.zona == "spalla" and t.mano_dx.y < t.mano_sx.y, prefisso + "spalla locale")
	colpisci(v, Vector3(0.0, 1.59, 0))
	v._process(DT)
	prova(t.zona == "testa" and m.head_rot.is_finite(), prefisso + "testa scalata")
	v.flinch(v._body.global_basis.z, 0.9, v._body.to_global(Vector3.UP * m.size), true)
	prova(t.zona == "parata", prefisso + "parata")
	for i in 60: v._process(DT)
	prova(not t.attivo and t.busto.is_zero_approx(), prefisso + "recupero")
	v.ext[0] = inizio + v._body.global_basis.x
	v.apply(v.ext)
	for i in 6: v._process(DT)
	prova(m._inclina.z < -0.01 and m._now == "Run_Right", prefisso + "cambio di direzione")
	for condizione in [Player.M.CLIMB, 10, Player.M.WALK]:
		v.ext[3] = condizione
		v.swing(1, "machete")
		colpisci(v, Vector3.UP)
		v.down = condizione == Player.M.WALK
		v._process(DT)
		prova(not t.attivo and not m.gesto.attivo and m._inclina.is_zero_approx(), prefisso + "sospensione %d" % condizione)
		prova(m.head.is_finite() and m.palm("_R").is_finite(), prefisso + "scheletro valido")
	colpisci(v, Vector3.UP)
	prova(m._now == "Death" and not t.attivo, prefisso + "a terra")
	v.down = false
	v.swing(0, "machete")
	v._process(DT)
	prova(m.gesto.attivo and m.gesto.esito == "vuoto" and not t.attivo, prefisso + "ripresa")
	v.free()
	var z := attore(razza, true)
	colpisci(z, Vector3(0.25, 1.23, -0.1))
	z._process(DT)
	prova(z._man.trauma.zona == "spalla" and z._man.reaction.active, prefisso + "reazioni zombie sovrapposte")
	for i in 55: z._process(DT)
	prova(not z._man.trauma.attivo and not z._man.reaction.active, prefisso + "recupero zombie")
	z.free()

func verifica_colpi() -> void:
	var v := attore(0)
	var m := v._man
	var g := m.gesto
	# Senza _ready dell'intera partita si esercitano direttamente i segnali delle mani.
	var p := Player.new()
	var mani := ViewModel.new()
	mani.player = p
	for arma: String in ["machete", "axe", "axe3", "fist"]:
		p.hand = Bal.HAND_ITEMS.find(arma)
		v.ext[5] = arma
		var ritardo: float = Bal.MELEE[arma].get("land", Bal.BLOW_LAND)
		for n in (2 if arma == "fist" else 3):
			var davanti := Vector3.ZERO
			var profilo := Vector3.ZERO
			var finali: Array[Vector3] = []
			var polsi: Array[Vector3] = []
			for tipo: String in ESITI:
				var nome := "%s %d %s " % [arma, n, tipo]
				mani.strike()
				mani._combo = n
				v.swing(n, arma)
				prova(g.attivo and g.esito == "vuoto" and mani._esito == "vuoto", nome + "ripartenza")
				prova(is_equal_approx(g.contatto, ritardo) and is_equal_approx(ritardo * mani._ritmo, Bal.BLOW_LAND), nome + "tempo comune")
				v._process(ritardo * 0.6)
				v.esito_impatto(tipo)
				mani.esito_impatto(tipo)
				v._process(0.0)
				prova(is_equal_approx(m.swing, ritardo) and g.esito == tipo and mani._esito == tipo, nome + "evento")
				var prima: Vector3
				var terza: Vector3
				if arma == "fist":
					prima = Vector3.FORWARD * ViewModel.estensione_pugno(mani._pugno_t, tipo)
					terza = g.pugno(m.swing, n == 1)
					prova(terza.z < -0.67 and prima.z <= -0.99, nome + "pugno esteso")
					prova(m.palm("_L" if n == 1 else "_R").z < m.palm("_R" if n == 1 else "_L").z, nome + "braccio in avanti")
				else:
					prima = mani._posa_lama(mani._cut_t)[1]
					terza = g.presa(m.swing)[0]
					prova(v._guns[arma].transform.is_finite() and m.both == (Bal.kin(arma) == "axe"), nome + "impugnatura")
				if tipo == "vuoto":
					davanti = prima
					profilo = terza
				prova(davanti.is_equal_approx(prima) and profilo.is_equal_approx(terza), nome + "identica posa al contatto")
				v._process(0.10)
				var a: Vector3
				var b: Vector3
				if arma == "fist":
					a = Vector3.FORWARD * ViewModel.estensione_pugno(Bal.BLOW_LAND + 0.10, tipo)
					b = g.pugno(m.swing, n == 1)
				else:
					a = mani._posa_lama(Bal.BLOW_LAND + 0.10)[1]
					b = g.presa(m.swing)[0]
				for i in finali.size():
					prova(a.distance_to(finali[i]) > 0.001 and b.distance_to(polsi[i]) > 0.001, nome + "seguito distinto da " + ESITI[i])
				finali.append(a)
				polsi.append(b)
				for i in 50: v._process(DT)
				prova(m.swing < 0 and not g.attivo and g.bacino.is_zero_approx(), nome + "ritorno")
	for attesa in [0.32, 0.42]:
		v.ext[5] = "blade"
		v.swing(0, "blade", attesa)
		v._process(attesa * 0.5)
		prova(is_equal_approx(g.contatto, attesa) and g.spinta < 0.1, "anticipo predone")
		v._process(attesa * 0.5)
		prova(g.spinta > 0.99, "contatto predone")
	m.impatto_attivo = false
	mani.impatto_attivo = false
	p.hand = Bal.HAND_ITEMS.find("machete")
	mani.strike()
	v.swing(0, "machete")
	prova(not g.attivo and mani._arma_colpo == "", "confronto originale")
	mani.left.free()
	mani.right.free()
	mani.free()
	p.col.free()
	p.free()
	v.free()

func _ready() -> void:
	for i in 4: verifica_corpo(i)
	verifica_colpi()
	print("IMPATTO prove ", totale, " errori ", errori, " scarto massimo piedi (m) ", scarto_piedi)
	get_tree().quit(1 if errori else 0)
