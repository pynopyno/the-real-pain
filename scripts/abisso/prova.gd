extends Node3D
## Scena di laboratorio indipendente. Non apre la lobby e non salva il profilo.
const Flusso = preload("res://scripts/abisso/flusso.gd")
const Tratto = preload("res://scripts/abisso/tratto.gd")
const Registro = preload("res://scripts/abisso/registro.gd")
const Esploratore = preload("res://scripts/abisso/esploratore.gd")
var f := Flusso.new()
var p := Esploratore.new()
var seme := 1031
var registro: Registro
var archivio: String
var stato := "menu"
var arrivo := {}
var menu := PanelContainer.new()
var box := VBoxContainer.new()
var hud := Label.new()
var guida := Label.new()
var avviso := ""
var fine_avviso := 0
var scadenza := 0
var kit := 0
var demo := false
var laboratorio := false
var scrivibile := true
var arrivo_fisico := false

func _ready():
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="): seme=int(arg.trim_prefix("--seed="))
		if arg=="--collaudo": demo=true
		if arg=="--anteprima": laboratorio=true
	if has_meta("menu"):      # dal menu del gioco: sempre lo stesso mondo, cosi' i rifugi scoperti restano
		seme=704
		laboratorio=true
	registro=Registro.new(seme)
	archivio="user://abisso_v%d_%d.bin"%[Tratto.VERSIONE,seme]
	if laboratorio: archivio="user://prova_abisso_v%d_%d.bin"%[Tratto.VERSIONE,seme]
	if not demo and FileAccess.file_exists(archivio):
		scrivibile=registro.carica(archivio)
	var env := Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("050c10")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color(.33,.56,.58)
	env.ambient_light_energy=.55
	env.fog_enabled=true
	env.fog_light_color=Color(.035,.07,.085)
	env.fog_density=.028
	var we := WorldEnvironment.new()
	we.environment=env
	add_child(we)
	add_child(f)
	add_child(p)
	p.flusso=f
	p.percorso.connect(_scoperta)
	var ui := CanvasLayer.new()
	add_child(ui)
	if has_meta("tema"):      # stessi caratteri e tasti del menu
		for c: Control in [menu,hud,guida]: c.theme=get_meta("tema")
	ui.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	menu.grow_horizontal=Control.GROW_DIRECTION_BOTH
	menu.grow_vertical=Control.GROW_DIRECTION_BOTH
	menu.custom_minimum_size.x=530
	var stile := StyleBoxFlat.new()
	stile.bg_color=Color(Hud.NIGHT,.96)
	stile.set_content_margin_all(28.)
	stile.border_color=Hud.OCHRE
	stile.border_width_top=3
	menu.add_theme_stylebox_override("panel",stile)
	menu.add_child(box)
	box.add_theme_constant_override("separation",10)
	ui.add_child(hud)
	hud.position=Vector2(35,28)
	hud.add_theme_font_size_override("font_size",22)
	hud.add_theme_constant_override("outline_size",6)
	ui.add_child(guida)
	guida.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	guida.grow_horizontal=Control.GROW_DIRECTION_BOTH
	guida.position.y-=84.
	guida.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	guida.add_theme_font_size_override("font_size",21)
	guida.add_theme_constant_override("outline_size",6)
	_mostra()
	if demo: _collaudo.call_deferred()

func _testo(t: String, grande:=false):
	var l := Label.new()
	l.text=t
	l.add_theme_font_size_override("font_size",31 if grande else 17)
	l.modulate=Hud.BONE if grande else Color(Hud.BONE,.72)
	box.add_child(l)

func _tasto(t: String,azione: Callable,genitore: Control=box) -> Button:
	var btn := Button.new()
	btn.text=t
	btn.custom_minimum_size.y=41
	btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	btn.pressed.connect(azione)
	genitore.add_child(btn)
	return btn

func _mostra():
	registro.annulla()
	p.attivo=false
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	menu.visible=true
	for n in box.get_children():
		box.remove_child(n)
		n.queue_free()
	_testo("THE REAL PAIN    /    SEME %d     ·     %d CREDITI"%[seme,registro.crediti])
	_testo("Discesa continua",true)
	if stato=="esplora":
		_tasto("Continua la spedizione",_riprendi)
	_testo("Nuova partita   ·   Scegli il punto di partenza")
	_tasto("Bivacco in superficie     ·     Gratis",_parti.bind(""))
	if laboratorio:
		_tasto("Prova il primo rifugio     ·     Arrivo dal tunnel",_anteprima)
		_testo("Anteprima   ·   Saldo e scoperte separati")
	if not scrivibile: _testo("Registro illeggibile. Nessuna modifica al salvataggio.")
	if registro.scoperti.is_empty():
		_testo("Entra nei rifugi con le luci verdi per sbloccarli.")
	else:
		var elenco := ScrollContainer.new()
		elenco.custom_minimum_size.y=minf(225.,registro.scoperti.size()*46.)
		box.add_child(elenco)
		var righe := VBoxContainer.new()
		righe.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		elenco.add_child(righe)
		var dati := registro.scoperti.values()
		dati.sort_custom(func(a,b):return a.quota>b.quota)
		for r in dati:
			var prezzo := registro.costo(r.id)
			var btn := _tasto("Rifugio %s     ·     %d m     ·     %d crediti"%[r.id,r.quota,prezzo],_parti.bind(r.id),righe)
			btn.disabled=prezzo>registro.crediti or not scrivibile
	_testo("Prova da soli, senza mostri. Il tuo esploratore e i tuoi crediti non c'entrano.")
	_testo("WASD   Movimento    ·    Shift   Corsa    ·    Spazio   Salto\nE   Mercante    ·    Esc   Menu    ·    F   Torcia")
	_tasto("Esci dalla prova",func():
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		if has_meta("menu"): queue_free()
		else: get_tree().quit())
	_centra.call_deferred()

## Il pannello cambia altezza con le righe: si rimette al centro.
func _centra():
	menu.reset_size()
	menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER)

func _riprendi():
	menu.hide()
	stato="esplora"
	p.attivo=true
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED

func _anteprima():
	if stato=="carica": return
	var id: int=Tratto.piano(seme,1)[0].indice
	var g := Tratto.new(seme,id)
	var r := g.rifugi[0]
	_avvia(id,r.imbocco,r.dir,"",true)

func _parti(id: String):
	if stato=="carica": return
	if id=="":
		var g := Tratto.new(seme,0)
		_avvia(0,g.raccordo_a+Vector3.DOWN*.45,g.nodi[1]-g.nodi[0],"",false)
		return
	if not scrivibile or not registro.prenota(id): return
	var r: Dictionary=registro.scoperti[id]
	var valido := false
	# Ricontrollo la stanza nel generatore attuale. Le coordinate del file
	# non fanno fede per la posizione né per il costo.
	if r.km>=1 and r.km<=9000000000000000:
		for s in Tratto.piano(seme,r.km):
			if s.id==id and s.quota==r.quota and s.indice==r.indice:
				valido=true
	if valido:
		var g := Tratto.new(seme,r.indice)
		for q in g.rifugi:
			if q.id==id:
				_avvia(q.indice,q.pos,q.dir,id,false)
				return
	registro.annulla()
	_notifica("Rifugio non disponibile. Nessun addebito.")

func _avvia(i: int,pos: Vector3,dir: Vector3,id: String,prova: bool):
	stato="carica"
	arrivo={"id":id,"pos":pos,"prova":prova}
	scadenza=Time.get_ticks_msec()+60000
	arrivo_fisico=false
	menu.hide()
	p.attivo=false
	p.velocity=Vector3.ZERO
	p.position=pos
	p.orienta(dir)
	f.inizia(seme,i,pos)
	guida.text="Preparazione della spedizione…"
	hud.text=""
	kit=0

func _salva() -> bool:
	return demo or (scrivibile and registro.salva(archivio))

func _annulla():
	registro.annulla()
	stato="menu"
	_mostra()
	_notifica("Partenza annullata. Nessun addebito.")

func _physics_process(dt: float):
	if stato!="carica": return
	if Time.get_ticks_msec()>scadenza:
		_annulla()
		return
	if not f.pronto(p.position): return
	p.passo(dt,Vector3.ZERO,false,false)
	if not p.is_on_floor(): return
	if not arrivo.id.is_empty():
		var posto := f.vicino(p.position,"rifugi",4.)
		if posto.get("id","")!=arrivo.id or not f.protetto(p.position):
			_annulla()
			return
		var saldo := registro.crediti
		if not registro.conferma() or not _salva():
			registro.crediti=saldo
			_annulla()
			return
	arrivo_fisico=true
	_riprendi()
	_notifica("Segui le luci verdi verso il rifugio." if arrivo.prova else "Spedizione iniziata")

func _notifica(t: String):
	avviso=t
	fine_avviso=Time.get_ticks_msec()+2800
	guida.text=t

func _scoperta(da: Vector3,a: Vector3) -> void:
	if stato!="esplora": return
	for z in f.zone.values():
		for r in z.gen.rifugi:
			if registro.scoperti.has(r.id): continue
			var centro: Vector3=r.pos+z.position
			var q := da if da==a else Geometry3D.get_closest_point_to_segment(centro,da,a)
			if q.distance_to(centro)<=r.raggio: _registra(r)

func _registra(r: Dictionary) -> void:
	if not r.is_empty() and registro.scopri(r):
		if not _salva():
			registro.scoperti.erase(r.id)
			_notifica("Impossibile salvare il rifugio.")
		else: _notifica("Rifugio %s scoperto    ·    Ripartenza sbloccata"%r.id)

func _compra() -> bool:
	if f.protetto(p.position) or f.vicino(p.position,"mercanti",4.8).is_empty(): return false
	if not registro.compra(10):
		_notifica("Crediti insufficienti")
		return false
	if not _salva():
		registro.crediti+=10
		_notifica("Operazione annullata")
		return false
	kit+=1
	_notifica("Kit medico acquistato    ·    −10 crediti")
	return true

func _unhandled_input(e: InputEvent):
	if not e is InputEventKey or not e.pressed or e.echo: return
	if e.keycode==KEY_ESCAPE:
		if stato=="carica": _annulla()
		elif menu.visible and stato=="esplora": _riprendi()
		else: _mostra()
	elif p.attivo:
		if e.keycode==KEY_E: _compra()
		if e.keycode==KEY_F: p.luce.visible=not p.luce.visible

func _process(_dt: float):
	if not p.attivo or stato!="esplora":
		if menu.visible and Time.get_ticks_msec()>fine_avviso: guida.text=""
		return
	var sicuro := f.protetto(p.position)
	var vicino := f.vicino(p.position,"mercanti",4.8)
	hud.text="%d m    ·    %d crediti    ·    %d kit"%[f.quota(p.position),registro.crediti,kit]
	if sicuro: hud.text+="    /    RIFUGIO SICURO"
	if Time.get_ticks_msec()<fine_avviso: return
	guida.text=""
	if p.bloccato: guida.text="Attesa del terreno…"
	elif sicuro: guida.text="Zona sicura    ·    Esc   Punti di partenza"
	elif not vicino.is_empty(): guida.text="E    Mercante    ·    Kit medico per 10 crediti"

func _collaudo():
	_anteprima()
	while stato=="carica": await get_tree().physics_frame
	if not arrivo_fisico:
		get_tree().quit(2)
		return
	p.attivo=false
	var g: Tratto=f.zone[f.origine].gen
	var r := g.rifugi[0]
	var m := g.mercanti[0]
	var n:=0
	var ok:=true
	for target: Vector3 in [m.pos,r.pos,r.pos+r.dir*24.]:
		for j in 1600:
			await get_tree().physics_frame
			var d := target-p.position
			d.y=0
			if d.length()<1.2 and p.is_on_floor(): break
			p.passo(1./60.,d.normalized(),false,j%110==76)
			n+=1
		if target==m.pos:
			ok=ok and _compra() and kit==1
			print("MERCANTE ",ok," fuori ",not f.protetto(p.position)," saldo ",registro.crediti)
		elif target==r.pos:
			ok=ok and f.protetto(p.position) and registro.scoperti.has(r.id)
			print("RIFUGIO ",r.id," scoperto ",ok," saldo ",registro.crediti," passi ",n)
		else:
			ok=ok and not f.protetto(p.position) and p.position.z>20 and registro.scoperti.size()==1
			print("OLTRE ",ok," quota ",f.quota(p.position)," saldo ",registro.crediti)
	if ok:
		_mostra()
		_parti(r.id)
		while stato=="carica": await get_tree().physics_frame
		ok=arrivo_fisico and f.protetto(p.position) and registro.crediti==450 and kit==0
		print("RIPARTENZA ",ok," saldo ",registro.crediti," profondita ",f.quota(p.position))
	if ok:
		_mostra()
		_parti("")
		while stato=="carica": await get_tree().physics_frame
		ok=arrivo_fisico and registro.crediti==450 and abs(f.quota(p.position))<8
		print("SUPERFICIE ",ok," saldo ",registro.crediti," profondita ",f.quota(p.position))
	print("ESITO ",ok)
	get_tree().quit(0 if ok else 1)
