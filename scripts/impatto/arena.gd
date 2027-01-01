extends Node3D
## Laboratorio ripetibile, senza rete, salvataggi o modifiche all'inventario reale.
## I due corpi e le mani usano i controller di gioco. Gli eventi sono simulati.
const ARMI := ["machete","axe","fist"]
const NOMI := ["Machete","Ascia","Pugni"]
const ZONE := ["spalla","testa","gamba","petto","addome","schiena"]
const ESITI := ["carne","vuoto","parata","roccia"]
const MENTA := Color("87e4c2")
const ORO := Color("ffc47f")
const AVORIO := Color("f5eddf")
const SERIE := [
	[0,0,0,false,false,false,0],[0,0,0,false,true,false,0],
	[0,0,1,true,true,true,1],[0,1,1,true,true,true,1],
	[1,0,2,true,true,false,2],[1,1,3,true,true,false,2],
	[2,0,4,false,true,true,0],[2,0,3,false,true,false,1],
	[0,2,3,false,true,false,0],[1,3,3,false,true,true,2],
	[0,0,5,false,true,false,1],[1,0,0,false,true,false,0],
	[0,0,3,false,false,false,0,"passo"],[0,0,3,false,true,false,0,"passo"],
	[0,0,3,false,true,true,0,"difesa"],[0,2,3,false,true,true,0,"difesa"]]
var cam := Camera3D.new()
var pg := Player.new()
var mani := ViewModel.new()
var attore: Avatar
var bersaglio: Avatar
var masso: MeshInstance3D
var avviso := Label.new()
var titolo := Label.new()
var legenda := Label.new()
var categoria := Label.new()
var aiuto := Label.new()
var barra := ColorRect.new()
var segno := ColorRect.new()
var lampo: OmniLight3D
var scaglie: Array[MeshInstance3D]=[]
var moto := PackedVector3Array()
var rng := RandomNumberGenerator.new()
var tempo := 0.
var durata := 1.24
var latenza := .13
var attacco := .32
var arma := 0
var esito := 0
var zona := 0
var taglio := 0
var zombi := false
var nuovo := true
var prima := false
var razza := 0
var sequenza := true
var difesa := false
var passo_laterale := false
var indice := 0
var pausa := false
var lenta := true
var film := false
var verifica := false
var avviato := false
var contatto := false
var fotogramma := -8
var lato := 1.
var per_scena := 65
var fondo := Node3D.new()
var rotazione := 0.

func _ready():
	var args := OS.get_cmdline_user_args()
	film="--film" in args
	verifica="--collaudo" in args
	if verifica: per_scena=48
	rng.seed=18021
	_ambiente()
	add_child(cam)
	cam.current=true
	cam.near=.035
	pg.cam=cam
	pg.hand=Bal.HAND_ITEMS.find("machete")
	pg.bag=Bag.new(3)
	for k in ["machete","axe"]: pg.bag.put(k,1)
	mani.player=pg
	cam.add_child(mani)
	mani.set_process(false)
	_interfaccia()
	_scegli(0)
	DisplayServer.window_set_title("The Real Pain   /   Prova di combattimento")
	if film or verifica: Input.mouse_mode=Input.MOUSE_MODE_HIDDEN

func _exit_tree():
	if is_instance_valid(pg):
		if not pg.col.is_inside_tree(): pg.col.free()
		pg.free()

func _luce(p: Vector3,c: Color,energia: float,raggio: float,ombre:=false) -> OmniLight3D:
	var l := OmniLight3D.new()
	add_child(l)
	l.position=p
	l.light_color=c
	l.omni_range=raggio
	l.light_energy=energia
	l.shadow_enabled=ombre
	l.shadow_bias=.046
	l.light_cull_mask=1
	return l

func _ambiente():
	var ambiente := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("111c22")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color(.57,.68,.77)
	env.ambient_light_energy=.42
	env.fog_enabled=true
	env.fog_light_color=Color(.115,.19,.24)
	env.fog_density=.021
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	ambiente.environment=env
	add_child(ambiente)
	add_child(fondo)
	var pietra := ViewModel.mat(Color("6e746d"),.75)
	Patina.surface(pietra,Patina.STONE)
	pietra.uv1_triplanar=true
	pietra.uv1_world_triplanar=true
	pietra.uv1_scale=Vector3.ONE*.66
	var terra := pietra.duplicate() as StandardMaterial3D
	terra.albedo_color=Color("414a4e")
	terra.roughness=.79
	ViewModel.part(fondo,ViewModel.box(Vector3(22,.24,24)),terra,Vector3(0,-.12,0))
	var roccia := SphereMesh.new()
	roccia.radial_segments=6
	roccia.rings=3
	roccia.radius=1.
	roccia.height=2.
	var ferro := ViewModel.mat(Color("392d25"),.55,Color.BLACK,.36)
	var filo := ViewModel.mat(Color("9a8768"),.82)
	var calda := Magic.glow(Color("fda664"),3.)
	for i in 168:
		var x := rng.randf_range(-8.,8.)
		var p := Vector3(x,rng.randf_range(-.25,4.2),rng.randf_range(-6.,-4.1))
		if i%2==1: p=Vector3(rng.randf_range(4.5,6.2),p.y,rng.randf_range(-6.,5.))
		if absf(x)<1.07 and p.y<2.1: continue
		var sz := rng.randf_range(.60,1.66)
		ViewModel.part(fondo,roccia,pietra,p,Vector3(rng.randf(),rng.randf(),rng.randf()),Vector3(sz,sz*1.35,sz*.59))
	ViewModel.part(fondo,ViewModel.box(Vector3(.5,8,15)),pietra,Vector3(6,2,0))
	ViewModel.part(fondo,ViewModel.box(Vector3(15,8,.5)),pietra,Vector3(0,2,-7))
	for i in 170:
		var a := rng.randf_range(0.,TAU)
		var dist := rng.randf_range(1.82,5.)
		var sz := rng.randf_range(.014,.205)
		ViewModel.part(fondo,roccia,pietra,Vector3(cos(a)*dist,0.,sin(a)*dist),Vector3(.32,a,.21),Vector3(sz,sz*.6,sz))
	for i in [-1,1]:
		var p := Vector3(i*1.74,0.,-2.42)
		ViewModel.part(fondo,ViewModel.box(Vector3(.19,4.5,.20)),ferro,p+Vector3.UP*2.)
		ViewModel.part(fondo,ViewModel.box(Vector3(.14,1.52,.19)),ferro,p+Vector3.UP*2.7-Vector3.RIGHT*i*.44,Vector3(0,0,i*.73))
		for y in [.34,.40,1.7,1.76]:
			ViewModel.part(fondo,ViewModel.box(Vector3(.21,.024,.22)),filo,p+Vector3.UP*y)
		ViewModel.part(fondo,ViewModel.box(Vector3(.11,.27,.12)),calda,p+Vector3(0,1.29,.17))
		for y in [1.13,1.45]: ViewModel.part(fondo,ViewModel.box(Vector3(.18,.05,.22)),ferro,p+Vector3(0,y,.17))
		_luce(p+Vector3(0,1.3,.46),Color("ff934e"),3.,3.3)
	ViewModel.part(fondo,ViewModel.box(Vector3(4.,.23,.25)),ferro,Vector3(0,3.2,-2.42))
	for i in 25:
		var p := Vector3(rng.randf_range(-.98,.98),.04,rng.randf_range(-5.4,-3.15))
		var h := rng.randf_range(.045,.22)
		ViewModel.part(fondo,ViewModel.cyl(.011,.022,h),filo,p+Vector3.UP*h*.5)
		ViewModel.part(fondo,roccia,Magic.glow(Color("49bfb5"),1.2),p+Vector3.UP*h,Vector3(0,0,.2),Vector3(.052,.026,.052))
	_luce(Vector3(-.2,1.82,-2.72),Color("76c6cc"),4.,5.,true)
	_luce(Vector3(-1.32,2.95,1.6),Color("ffdeb5"),5.9,6.5,true)
	_luce(Vector3(2.24,2.3,.8),Color("bdd9ee"),3.2,5.)
	masso=ViewModel.part(fondo,roccia,pietra,Vector3(.9,.48,0),Vector3(0,.35,-.18),Vector3(.58,1.33,.79))
	lampo=_luce(Vector3.ZERO,ORO,0.,1.4)
	for i in 12:
		var v := ViewModel.part(self,ViewModel.box(Vector3(.012,.012,.05)),calda,Vector3.ZERO)
		scaglie.append(v)
		moto.append(Vector3(rng.randf_range(-1.7,.6),rng.randf_range(-1.,1.85),rng.randf_range(-1.5,1.5)))

func _label(s: Label,x: float,y: float,sz: int,col: Color,font: String):
	add_child(s)
	s.position=Vector2(x,y)
	s.add_theme_font_override("font",load("res://assets/fonts/"+font+".woff2"))
	s.add_theme_font_size_override("font_size",sz)
	s.add_theme_color_override("font_color",col)
	s.add_theme_color_override("font_outline_color",Color(0,0,0,.58))
	s.add_theme_constant_override("outline_size",5)
	s.mouse_filter=Control.MOUSE_FILTER_IGNORE

func _interfaccia():
	for basso in [false,true]:
		var gradiente:=Gradient.new()
		gradiente.colors=PackedColorArray([Color(.009,.021,.022,.7),Color(.009,.021,.022,0.)])
		var sfondo:=GradientTexture2D.new()
		sfondo.gradient=gradiente
		sfondo.fill_from=Vector2(0,float(basso))
		sfondo.fill_to=Vector2(0,1.-float(basso))
		var fascia:=TextureRect.new()
		fascia.texture=sfondo
		fascia.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		fascia.mouse_filter=Control.MOUSE_FILTER_IGNORE
		fascia.position=Vector2(0,708 if basso else 0)
		fascia.size=Vector2(1600,192 if basso else 230)
		add_child(fascia)
	_label(categoria,62,38,21,MENTA,"bold")
	_label(titolo,60,65,47,AVORIO,"bold")
	_label(avviso,62,123,26,AVORIO,"body")
	_label(legenda,62,771,24,AVORIO,"bold")
	_label(aiuto,62,848,19,Color("d4e4e6"),"body")
	for n in [ColorRect.new(),barra,segno]:
		add_child(n)
		n.color=Color(1,1,1,.20)
		n.position=Vector2(62,819)
		n.size=Vector2(1476,4)
	barra.color=MENTA
	segno.color=AVORIO
	segno.size=Vector2(3,19)
	segno.position.y=811

func _crea(pos: Vector3, ang: float, nemico: bool) -> Avatar:
	var a := Avatar.new()
	a.zed=nemico and zombi
	a.mate=not nemico
	a.position=pos
	var scudo:= (10 if difesa else 11) if nemico!=difesa and esito==2 else 0
	a.ext=[pos,ang,0.,0,false,("zed" if zombi else "blade") if nemico else ARMI[arma],100.,0,PackedVector3Array(),0.,Vector3.BACK,false,scudo]
	add_child(a)
	a.setup(77 if nemico else 21,Body.ZED if a.zed else Color("506e77") if nemico else Color("ae5026"),"",razza if nemico else 0)
	a._yaw=ang
	a.apply(a.ext)
	a.set_process(false)
	a._man.impatto_attivo=nuovo
	for j in 17: a._process(.02)
	return a

func _scegli(i: int):
	indice=i%SERIE.size()
	var s: Array=SERIE[indice]
	arma=s[0]
	esito=s[1]
	zona=s[2]
	zombi=s[3]
	nuovo=s[4]
	prima=s[5]
	taglio=s[6]
	difesa=s.size()>7 and s[7]=="difesa"
	passo_laterale=s.size()>7 and s[7]=="passo"
	_ripeti()

func _ripeti():
	for a in [attore,bersaglio]:
		if is_instance_valid(a):
			a.hide()
			a.queue_free()
	tempo=0.
	avviato=false
	contatto=false
	pausa=false
	latenza=Bal.MELEE[ARMI[arma]].get("land",Bal.BLOW_LAND)
	durata=1.32 if arma==1 else 1.13
	lato=.54 if arma==2 else .89
	if esito==0 and zona==5: lato-=.14
	if esito==2: lato+=.12
	if esito==0 and zona==2: lato-=.14
	if esito==0 and zombi and zona==1: lato+=.06
	if difesa:
		lato=.69
		latenza=.32
		durata=1.36
	if passo_laterale:
		lato=.87
		durata=1.78
	var ang := -PI*.5
	attore=_crea(Vector3(-lato-(0. if difesa or passo_laterale else .34),0,0),(0. if prima else PI) if passo_laterale else ang,false)
	bersaglio=_crea(Vector3(lato+(.34 if difesa else 0.),0,0),ang if zona==5 and esito==0 else -ang,true)
	attore.ext[2]=[.06,.14,-.48,.0,-.25,0.][zona] if esito==0 else 0.
	attore.visible=not prima
	bersaglio.visible=esito!=3 and not passo_laterale
	masso.visible=esito==3
	masso.position.x=lato+.39
	for n in scaglie: n.hide()
	lampo.light_energy=0.
	mani.visible=prima
	mani.impatto_attivo=nuovo
	mani._cut_t=-1.
	mani._swing=0.
	mani._pugno_t=-1.
	mani._stick=0.
	mani._swap=0.
	mani._arma_colpo=""
	mani._tempo_urto=1.
	mani._jolt=0.
	mani.position=Vector3.ZERO
	mani.rotation=Vector3.ZERO
	pg.guarding=difesa and esito==2
	pg.moving=0.
	pg._step=0.
	pg._gait=0.
	pg.hand=Bal.HAND_ITEMS.find(ARMI[arma])
	for j in 21: mani._process(.022)
	categoria.text="THE REAL PAIN     /     MISCHIA       %02d   ·   %02d"%[indice+1,SERIE.size()] if sequenza else "THE REAL PAIN     /     MISCHIA"
	var chi := "Zombie" if zombi else "Predone"
	var cosa := [chi+"   /   "+ZONE[zona],"A vuoto","Parata","Roccia"][esito] as String
	titolo.text=NOMI[arma]+"   ·   "+cosa
	if difesa: titolo.text="Attacco del predone   /   "+("Parata" if esito==2 else "Colpo subito")
	if passo_laterale: titolo.text="Passo laterale   /   Cambio di direzione"
	avviso.text=("Nuova animazione" if nuovo else "Versione precedente")+"     /     "+("Prima persona" if prima else "Vista esterna")
	avviso.modulate=MENTA if nuovo else ORO
	segno.position.x=62.+1476.*(attacco+latenza)/durata
	if passo_laterale: segno.position.x=62.+1476.*.76/durata
	aiuto.text="1–3   Arma     Q   Esito     Z   Zona     T   Bersaglio     G   Razza     D   Difesa     V   Vista     A   Prima / dopo     R   Velocità     Spazio   Pausa     Invio   Ripeti     0   Serie" if not film else "Prova di animazione     /     Riproduzione al rallentatore"
	_camera()

func _camera():
	if passo_laterale:
		cam.position=Vector3(attore.position.x,1.46,0.) if prima else Vector3(.36,1.15,3.54).rotated(Vector3.UP,rotazione)
		cam.fov=Player.FOV if prima else 37.
		if prima: cam.rotation=Vector3.ZERO
		else: cam.look_at(Vector3(0,.96,0))
	elif prima:
		cam.position=Vector3(attore.position.x-.24,1.46,.06)
		cam.fov=Player.FOV
		var h := [1.23,1.31,.75,1.16,1.03,1.18][zona] as float
		cam.look_at(Vector3(lato,h,0))
	else:
		var focus := Vector3(0,.99,0)
		var delta := Vector3(-.72,.19,3.60).rotated(Vector3.UP,rotazione)
		cam.position=focus+delta
		cam.fov=40.
		cam.look_at(focus)

func _avvia():
	avviato=true
	if difesa:
		bersaglio.swing(taglio,"blade",latenza)
		return
	attore.swing(taglio,ARMI[arma],latenza)
	mani._last=Time.get_ticks_msec()
	mani._combo=1-taglio%2 if arma==2 else (taglio+2)%3
	mani.strike()

func _impatto():
	contatto=true
	if difesa:
		bersaglio.esito_impatto(ESITI[esito])
		var punto:=attore._body.to_global(Vector3(.04,1.21,-.19))
		attore.flinch(Vector3(-1.,0.,.21),1.,punto,esito==2)
		if esito==2:
			mani.jolt()
			lampo.position=attore.position+Vector3(.58,1.29,0.)
		else:
			mani.ricevi_urto(Vector3(.66,-.05,.84),1.08)
		if verifica: print("DIFESA ",indice+1," tipo ",ESITI[esito]," fase ",bersaglio._man.swing)
		return
	if verifica:
		var punta: Vector3=attore._man.palm("_L" if taglio==1 else "_R")
		if arma!=2:
			punta=attore._guns[ARMI[arma]].transform*(Basis(Vector3.RIGHT,-.35)*Vector3(0.,.61 if arma==0 else .53,-.115))
		print("PUNTA ",indice," ",attore._body.to_global(punta)," petto ",bersaglio._body.to_global(bersaglio._man.chest)," viso ",bersaglio._body.to_global(bersaglio._man.head))
	var tipo: String=ESITI[esito]
	attore.esito_impatto(tipo)
	mani.esito_impatto(tipo)
	mani.land([Bal.BLOW_STOP,0.,.04,.03][esito])
	var p: Vector3=[Vector3(.255,1.28,-.04),Vector3(.04,1.56,-.1),Vector3(-.14,.58,0),Vector3(.01,1.21,-.19),Vector3(.05,.95,-.14),Vector3(-.016,1.18,.15)][zona]
	var pos := bersaglio._body.to_global(p*bersaglio._man.size)
	if esito==0 or esito==2:
		var d := Vector3(1.,-.12 if arma==1 else .01,.36 if taglio==0 else -.28).normalized()
		var forza: float=[.96,1.23,.76][arma]
		bersaglio.flinch(d,forza,pos,esito==2)
		if verifica and nuovo:
			var attesa: String="parata" if esito==2 else ZONE[zona]
			if bersaglio._man.trauma.zona!=attesa:
				push_error("Zona inattesa "+bersaglio._man.trauma.zona+" / "+attesa)
	if esito>=2:
		lampo.position=Vector3(lato-.35,1.23,0)
		for n in scaglie: n.show()
	if verifica: print("AZIONE ",indice+1," tipo ",tipo," arma ",ARMI[arma]," fase ",attore._man.swing," mani ",mani._shown," nuovo ",nuovo)

func _passo(dt: float):
	if passo_laterale:
		tempo+=dt
		var x:=-lato+2.*lato*smoothstep(.04,.76,tempo)-1.12*smoothstep(.76,1.31,tempo)
		var dx:=absf(x-attore.position.x)
		pg.moving=dx/dt
		pg._step+=dx*.55
		pg._gait=lerpf(pg._gait,clampf(pg.moving/Bal.WALK,0.,1.5),1.-exp(-dt*8.))
		attore.position.x=x
		attore._to=attore.position
		attore._process(dt)
		mani._process(dt)
		barra.size.x=1476.*clampf(tempo/durata,0.,1.)
		legenda.text=("Spostamento" if tempo<.62 else "Inversione" if tempo<.96 else "Frenata" if tempo<1.38 else "In guardia")+"     /     "+("Rallentatore" if lenta or film else "Tempo reale")
		_camera()
		return
	if not avviato and tempo>=attacco-.00001: _avvia()
	if not contatto and tempo>=attacco+latenza-.00001: _impatto()
	tempo+=dt
	var avanti := -.34*(1.-smoothstep(.015,.38,tempo))+.015
	var via := .64*smoothstep(.15,.43,tempo) if esito==1 else 0.
	attore.position.x=-lato+(0. if difesa else avanti)
	attore._to=attore.position
	bersaglio.position.x=lato+via-(avanti if difesa else 0.)
	bersaglio._to=bersaglio.position
	attore._process(dt)
	bersaglio._process(dt)
	mani._process(dt)
	var t := tempo-attacco-latenza
	if esito>=2 and contatto:
		lampo.light_energy=2.8*(1.-smoothstep(0.,.10,t))
		for j in scaglie.size():
			var n:=scaglie[j]
			n.visible=t<.21
			n.position=lampo.position+moto[j]*t+Vector3.DOWN*4.9*t*t
			n.look_at(n.position+moto[j])
	barra.size.x=1476.*clampf(tempo/durata,0.,1.)
	var fase := "Avvicinamento" if not avviato else "Carica" if not contatto else ("Mancato" if esito==1 else "Impatto") if t<.16 else "Recupero"
	legenda.text=fase+"     /     "+str(roundi(latenza*1000.))+" ms di preparazione"+"     /     "+("Pausa" if pausa else "Rallentatore" if lenta or film else "Tempo reale")
	_camera()

func _process(dt: float):
	if film or verifica:
		if fotogramma>=0:
			var quale := floori(float(fotogramma)/per_scena)
			if quale>=SERIE.size():
				print("ARENA OK  ",SERIE.size()," scene  ",fotogramma," fotogrammi")
				get_tree().quit()
				return
			if quale!=indice: _scegli(quale)
			_avanza(durata/per_scena)
		fotogramma+=1
	elif not pausa:
		_avanza(minf(.06,dt)*(.38 if lenta else 1.))
		if tempo>=durata:
			if sequenza: _scegli(indice+1)
			else: _ripeti()

func _avanza(dt: float):
	while dt>.000001:
		var passo := minf(dt,1./120.)
		for soglia in [attacco,attacco+latenza]:
			if soglia>tempo+.00001: passo=minf(passo,soglia-tempo)
		_passo(passo)
		dt-=passo

func _unhandled_input(e: InputEvent):
	if film or verifica: return
	if e is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not prima:
		rotazione-=e.relative.x*.008
		_camera()
	if not e is InputEventKey or not e.pressed or e.echo: return
	match e.keycode:
		KEY_ESCAPE: get_tree().quit(); return
		KEY_SPACE: pausa=not pausa; return
		KEY_R: lenta=not lenta; return
		KEY_ENTER: _ripeti(); return
		KEY_0: sequenza=true; _scegli(0); return
		KEY_P: passo_laterale=not passo_laterale; difesa=false; arma=0; esito=0; zona=3; taglio=0; zombi=false
		KEY_1,KEY_2,KEY_3: difesa=false; arma=e.keycode-KEY_1; taglio=2 if arma==1 else 0
		KEY_Q: esito=(2-esito) if difesa else (esito+1)%4
		KEY_D: difesa=not difesa; zombi=false; arma=0; esito=0; zona=3; taglio=0
		KEY_Z: difesa=false; zona=(zona+1)%ZONE.size(); esito=0
		KEY_G: razza=(razza+1)%4
		KEY_V: prima=not prima
		KEY_A: nuovo=not nuovo
		KEY_T: difesa=false; zombi=not zombi
		KEY_C: taglio=(taglio+1)%(2 if arma==2 else 3)
		_: return
	if esito==2: zombi=false
	if e.keycode not in [KEY_P,KEY_V,KEY_A,KEY_G]: passo_laterale=false
	sequenza=false
	_ripeti()
