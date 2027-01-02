extends SceneTree
## godot --headless --path . -s res://tests/settori.gd -- 1000 1014 0.5
## Dopo la taglia si possono indicare livello, copertura richiesta (nomi separati da virgola) e modalità 0/1.
## Le prove di percorrenza fisica restano in passaggi, rete_hall e salti.

var errori := 0
var copertura := {}

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var primo := int(args[0]) if args.size() > 0 else 704
	var ultimo := int(args[1]) if args.size() > 1 else primo
	var taglia := float(args[2]) if args.size() > 2 else 0.5
	var livello := int(args[3]) if args.size() > 3 else 1
	var modo := int(args[5]) if args.size() > 5 else 1
	if ultimo < primo or taglia <= 0.0 or livello < 1 or modo not in [0, 1]:
		printerr("Argomenti non validi: primo ultimo taglia livello copertura modo")
		quit(2)
		return
	for seme in range(primo, ultimo + 1):
		verifica(seme, taglia, livello, modo)
	if args.size() > 4:
		for nome in args[4].split(",", false):
			if not copertura.has(nome.strip_edges()):
				printerr("Nessuna occorrenza per ", nome)
				errori += 1
	print("SETTORI | semi ", ultimo - primo + 1, " | livelli con ciascuna variante ", copertura, " | FALLITI ", errori)
	quit(1 if errori else 0)

func verifica(seme: int, taglia: float, livello: int, modo: int) -> void:
	var gen = load("res://scripts/cave_gen.gd")
	var t := Time.get_ticks_msec()
	var g = gen.new(seme, livello, taglia, Bal.BORGHI, Bal.BORGHI_MAX, Bal.CAVE_FORM, modo)
	var ms := Time.get_ticks_msec() - t
	var err: Array[String] = []
	var presenti := {}
	var piani := {}
	var tagli := {}
	var con_sale := {}
	var copia = gen.new(seme, livello, taglia, Bal.BORGHI, Bal.BORGHI_MAX, Bal.CAVE_FORM, modo)
	# Non basta confrontare il numero di sale. Stessa geometria, stessi imbocchi e stessa via.
	for campo in ["depth", "halls", "rooms", "links", "path", "ends", "lakes", "rivers", "scavi",
			"_pa", "_ab", "_ra", "_rb", "_fl", "_te", "_sc", "_sr", "_sy"]:
		if var_to_bytes(g.get(campo)) != var_to_bytes(copia.get(campo)):
			err.append("generazione non ripetibile: " + campo)
	copia = null
	for stanza in g.rooms:
		con_sale[stanza.link] = true
	for i in g.halls.size():
		var h: Dictionary = g.halls[i]
		var schema: String = h.get("schema", "")
		if schema.is_empty(): continue
		if schema not in ["borgo", "cisterna", "gola"]:
			err.append("schema ignoto " + schema)
		presenti[schema] = int(presenti.get(schema, 0)) + 1
		print("  ", schema, " | hall ", i, " | quota ", roundi(-h.floor), " m")
	for i in g.links.size():
		var arco: Dictionary = g.links[i]
		var nome: String = arco.get("settore", "")
		if nome.is_empty(): continue
		presenti[nome] = int(presenti.get(nome, 0)) + 1
		var a: Dictionary = g.halls[arco.a]
		var b: Dictionary = g.halls[arco.b]
		var pts: PackedVector3Array = arco.pts
		var tratto := "%s %d->%d" % [nome, arco.a, arco.b]
		if pts.size() < 2:
			err.append(tratto + " senza percorso")
			continue
		var metri: float = g.length_of(pts)
		var salita := 0.0
		var calata := 0.0
		for j in range(1, pts.size()):
			var dy := pts[j].y - pts[j - 1].y
			salita = maxf(salita, dy)
			calata = maxf(calata, -dy)
		print("  %s | quota %.1f -> %.1f m | sviluppo %.1f m | salita max %.1f m | calata max %.1f m" % [tratto, -a.floor, -b.floor, metri, salita, calata])
		match nome:
			"lungo":
				if metri < 149.99 or con_sale.has(i):
					err.append(tratto + " corto o interrotto da sale automatiche")
			"verticale":
				if a.floor - b.floor <= Bal.ROPE_LENGTH:
					err.append(tratto + " dislivello insufficiente")
				if calata > Bal.ROPE_LENGTH + 0.01:
					err.append(tratto + " calata oltre la lunghezza della corda")
			"piano":
				if a.band != b.band: err.append(tratto + " fuori fascia")
				if not piani.has(a.band): piani[a.band] = {}
				piani[a.band][arco.a] = a.floor
				piani[a.band][arco.b] = b.floor
			"risalita":
				if salita <= 2.6 or salita > Bal.WALL_UP.y + 0.01:
					err.append(tratto + " parete assente o eccessiva")
				if not tagli.has(a.band): tagli[a.band] = {}
				tagli[a.band][i] = true
			_:
				err.append("settore ignoto " + nome)
	for fascia in piani:
		var quote: Array = piani[fascia].values()
		if quote.size() < 3 or quote.size() > 7 or quote.max() - quote.min() > 15.01:
			err.append("complesso fuori misura nella fascia %d" % fascia)
	if not arriva(g, {}, true):
		err.append("nessuna via sicura fino alla botola")
	# La rete gira attorno al settore, ma chi entra nella conca ne esce solo risalendo (0.63). Una risalita per volta. Includere pozzi, buchi e scorciatoie:
	# testare solo la via sicura o tagliare tutte le salite insieme nasconderebbe i bypass.
	for fascia in tagli:
		if tagli[fascia].keys().any(func(i): return arriva(g, tagli[fascia], false, g.links[i].a)):
			err.append("risalita aggirabile nella fascia %d" % fascia)
	if modo == 0 and not presenti.is_empty():
		err.append("settori attivi nella modalità classica")
	for nome in presenti: copertura[nome] = int(copertura.get(nome, 0)) + 1
	for messaggio in err: printerr("SEME ", seme, " | ", messaggio)
	errori += err.size()
	print("SEME ", seme, " | ", ms, " ms | ", presenti, " | ", "OK" if err.is_empty() else "FAIL")

func arriva(g, esclusi: Dictionary, sicuri: bool, da := 0) -> bool:
	var vicini := {}
	for i in g.links.size():
		var arco: Dictionary = g.links[i]
		if esclusi.has(i) or (sicuri and not arco.safe): continue
		if not vicini.has(arco.a): vicini[arco.a] = []
		vicini[arco.a].append(arco.b)
	var visti := {da: true}
	var pila: Array[int] = [da]
	while not pila.is_empty():
		var nodo: int = pila.pop_back()
		if nodo >= g.fin0(): return true
		for altro in vicini.get(nodo, []):
			if visti.has(altro): continue
			visti[altro] = true
			pila.append(altro)
	return false
