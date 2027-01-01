extends "res://scripts/cave_gen.gd"
## Lo stesso bordo è determinato unicamente da (spedizione, numero del bordo).
## L'asse Y rimane locale. L'indice intero sopravvive al cambio d'origine.
const H := 128
const CELLE := 8
const PRESA := 9.0
const R := 3.35
const PAV := 1.65
const VERSIONE := 2
const PIANO := 1
var indice: int
var seme: int
var nodi := PackedVector3Array()
var vie: Array[PackedVector3Array] = []
var varchi: Array[PackedVector3Array] = []
var _sopra := PackedInt32Array()
var _sotto := PackedInt32Array()
var _rampe: Array[Vector3] = []
var rifugi: Array[Dictionary] = []
var mercanti: Array[Dictionary] = []
var traverse: Array[PackedVector3Array] = []
var _asse := Vector3.ZERO
var _verso := 1.
var sale := PackedInt32Array()
var raccordo_a: Vector3
var raccordo_b: Vector3

func _campo_esterno() -> bool:
	return true

func _init(radice: int, numero: int) -> void:
	super(radice,1)
	assert(numero>=0)
	seme=radice
	indice=numero
	passo_continuo=H
	depth=H
	seed_v=hash([VERSIONE,radice,numero,"roccia"])
	_rng.seed=seed_v
	var km := fascia(radice,numero)
	if km!=0:
		_valico(km)
	else:
		for lato in 2:
			_galleria(lato)
		_passanti()
	nodi=vie[0]
	for via in vie:
		_rampe.append_array([via[0],via[1]-via[0],via[-1],via[-1]-via[-2]])
	raccordo_a=nodi[0]
	raccordo_b=nodi[-1]
	path=nodi.duplicate()
	_mark_trail()
	_build_index()
	start_pos=nodi[1]
	exit_pos=raccordo_b # solo riferimento geometrico, nessuna botola

func _galleria(lato: int) -> void:
	_rng.seed=hash([seed_v,lato])
	_verso=1. if lato==0 else -1.
	_asse=Vector3(-150.*_verso,0,0)
	nodi=PackedVector3Array()
	sale=PackedInt32Array()
	var sopra := bordo(seme,indice,lato)
	var sotto := bordo(seme,indice+1,lato)
	var ingresso: Vector3=sopra.p
	var uscita: Vector3=sotto.p+Vector3.DOWN*H
	var a: Vector3=ingresso+sopra.t
	var b: Vector3=uscita-sotto.t
	# Entrambe le metà campionano la stessa capsula completa, incluse le
	# celle di margine. Al bivacco iniziale c'è invece una nicchia cieca.
	_sopra.append(_pa.size())
	if indice==0:
		_tratto(ingresso,a,R,R)
	else:
		_tratto(ingresso-sopra.t,a,R,R)
	_sotto.append(_pa.size())
	_tratto(b,uscita+sotto.t,R,R)
	nodi.append(ingresso)
	nodi.append(a)
	_percorso(a,b)
	nodi.append(uscita)
	vie.append(nodi)
	links.append({"safe":true,"pts":nodi,"kind":"galleria"})

static func bordo(radice: int, id: int, lato:=0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed=hash([VERSIONE,radice,id,"innesto",lato])
	var verso := 1. if lato==0 else -1.
	# Il raccordo può aprirsi in qualunque direzione, anche sul retro della sala.
	var ang := rng.randf_range(-PI,PI)
	if fascia(radice,id)>0: ang=rng.randf_range(-.43,.43)
	elif id>0 and fascia(radice,id-1)>0: ang=PI+rng.randf_range(-.43,.43)
	var p := Vector3(sin(ang)*verso,0,-cos(ang))*rng.randf_range(61.,78.)
	var t := Vector3(cos(ang)*24.*verso,-PRESA,sin(ang)*24.)
	if fascia(radice,id)>0 or (id>0 and fascia(radice,id-1)>0):
		var inclinazione := rng.randf_range(-.26,.26)
		t=Vector3(sin(inclinazione)*24.,-PRESA,-cos(inclinazione)*24.)
	return {"p":p+Vector3(-150.*verso,0,0),"t":t}

func has_cell(k: Vector3i) -> bool:
	# Semispazio superiore solo all'imbocco. Ogni blocco ha un unico proprietario.
	return k.y>=-CELLE and (k.y<0 or (indice==0 and k.y==0)) and super(k)

func _tratto(a: Vector3,b: Vector3,ra: float,rb: float) -> void:
	_prim(a+Vector3.UP*(ra*.5-PAV),b+Vector3.UP*(rb*.5-PAV),ra,rb,.5)

func _percorso(a: Vector3,b: Vector3) -> void:
	var start := atan2((a.x-_asse.x)*_verso,-a.z)
	# Angolo variabile fra circa due terzi di giro e un giro e due terzi.
	var giro := 4.25+fposmod(atan2((b.x-_asse.x)*_verso,-b.z)-start-4.25,TAU)
	var r0 := _flat(a-_asse).length()
	var r1 := _flat(b-_asse).length()
	var fase := _r(0.,TAU)
	var onde := _rng.randi_range(2,5)
	var amp := _r(5.,14.)
	var punti := maxi(30,ceili(giro*(r0+r1)*.5/10.))
	var num := _rng.randi_range(2,5)
	var lunga := _rng.randf()<.26
	for j in range(1,num+1):
		var k := roundi(punti*(j+_r(-.26,.26))/(num+1.))
		if lunga and k>punti*.25 and k<punti*.65: continue
		sale.append(clampi(k,4,punti-4))
	var r := R
	var prima := a
	var dislivello := _r(-5.0,5.0)
	var curve := PackedVector3Array([a])
	var s := PackedFloat32Array([0.])
	for j in range(1,punti+1):
		var t := float(j)/punti
		var alfa := start+giro*t
		var rad := lerpf(r0,r1,t)+sin(PI*t)*(sin(t*onde*TAU+fase)*amp+sin(t*TAU)*9.)
		var p := _asse+Vector3(sin(alfa)*rad*_verso,0.,-cos(alfa)*rad)
		if j==punti: p=b
		s.append(s[-1]+_flat(p-curve[-1]).length())
		curve.append(p)
	# Distribuire il dislivello sui metri percorsi evita rampe brusche nelle curve strette.
	for j in range(1,punti+1):
		var t := s[j]/s[-1]
		var p := curve[j]
		p.y=lerpf(a.y,b.y,t)+dislivello*sin(t*TAU*2.)*sin(t*PI)
		var dopo := 3.75+.68*sin(t*19.+fase)+_r(-.32,.32)
		if j==punti:
			p=b
			dopo=R
		_tratto(prima,p,r,dopo)
		nodi.append(p)
		prima=p
		r=dopo
	for j in sale:
		var p := nodi[j+1]
		var fuori := _flat(p-_asse).normalized()
		var tangente := _flat(nodi[j+2]-nodi[j]).normalized()
		# La caverna si allarga sopra il percorso, senza seppellire la rampa.
		var raggio := minf(_r(8.,20.),minf(-p.y,p.y+H)*.55)
		var centro := p+Vector3.UP*(raggio*.42-PAV)
		var id := _hall(centro,raggio,0,false)
		_prim(centro-tangente*raggio*.3,centro+tangente*raggio*.3,raggio,raggio,.42)
		if _rng.randf()<.42:
			var cupola := centro+Vector3.UP*minf(-p.y*.28,12.)+fuori*(raggio*.3)
			_prim(centro,cupola,raggio*.72,raggio*.48,.4)
		# Ansa che rientra in galleria oppure camera laterale a fondo cieco.
		var ramo := PackedVector3Array([p])
		var target := p+fuori*_r(25.,47.)+tangente*_r(-13.,12.)+Vector3.UP*_r(-4.,5.)
		var gomito := p.lerp(target,.56)+tangente*_r(-6.,6.)
		_tratto(p,gomito,3.8,3.1)
		_tratto(gomito,target,3.1,3.6)
		ramo.append(gomito)
		ramo.append(target)
		var nicchia := _r(5.5,10.)
		var centro_ramo := target+Vector3.UP*(nicchia*.42-PAV)
		_prim(centro_ramo,centro_ramo+fuori*3.,nicchia,nicchia*.9,.42)
		var anello := j+5<punti and _rng.randf()<.52
		if anello:
			var fine := nodi[j+6]
			var piega := fine+_flat(fine-_asse).normalized()*17.
			_tratto(target,piega,3.6,3.)
			_tratto(piega,fine,3.,R)
			ramo.append(piega)
			ramo.append(fine)
		ends.append({"pts":ramo,"hall":id,"anello":anello})
		_mark(gomito,1)

func firma() -> int:
	return hash(var_to_bytes([indice,vie,halls,ends,rifugi,mercanti,_pa,_ab,_ra,_rb]))

func punto_a_quota(metri: float,lato:=0) -> Vector3:
	var d := clampf(metri,0.,float(H))
	var v := vie[lato]
	for j in range(1,v.size()):
		if -v[j].y>=d:
			return v[j-1].lerp(v[j],inverse_lerp(v[j-1].y,v[j].y,-d))
	return v[-1]

func _passanti() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed=hash([seme,indice,"traverse"])
	var quote := []
	# Ogni coppia di tratti conserva almeno una traversa. Nell'altro tratto
	# sono possibili due collegamenti, uno solo o una lunga separazione.
	if indice%2==0 or rng.randf()<.64:
		if rng.randf()<.46:
			quote=[rng.randf_range(20.,51.),rng.randf_range(75.,108.)]
		else: quote=[rng.randf_range(22.,106.)]
	if indice==0: quote.push_front(PRESA)
	for quota in quote:
		var a := punto_a_quota(quota)
		var b := punto_a_quota(clampf(quota+rng.randf_range(-29.,29.),PRESA,H-PRESA),1)
		var via := PackedVector3Array([a])
		var svolte := rng.randi_range(3,8)
		var fase := rng.randf_range(0.,TAU)
		var amp := rng.randf_range(11.,45.)
		for i in range(1,svolte+1):
			var t := float(i)/(svolte+1)
			var p := a.lerp(b,t)
			p.z+=amp*sin(t*PI)*sin(fase+t*TAU)
			p.y+=sin(t*PI)*sin(fase+t*PI)*minf(8.,absf(b.x-a.x)*.04)
			via.append(p)
		via.append(b)
		for i in range(1,via.size()): _tratto(via[i-1],via[i],3.8,3.8)
		if rng.randf()<.57:
			var p := via[rng.randi_range(1,svolte)]
			var r := minf(rng.randf_range(7.,17.),minf(-p.y,p.y+H)*.6)
			var centro := p+Vector3.UP*(r*.42-PAV)
			_hall(centro,r,0,false)
			_prim(centro-Vector3.RIGHT*3.,centro+Vector3.RIGHT*3.,r,r,.42)
		traverse.append(via)
		links.append({"safe":true,"pts":via,"kind":"galleria"})

# Il tratto di passaggio è riconoscibile anche ricostruendo un vicino da solo.
# Se il chilometro è vicino al bordo, può essere scelto anche il vicino
# che ha spazio per più rifugi. L'indice dipende solo da seme e chilometro.
static func _indice(radice: int,km: int) -> int:
	@warning_ignore("integer_division")
	var i: int=km*1000/H
	var resto := (km*1000)%H
	if (hash([radice,km,"prima o dopo"])%2)==0:
		if resto<=40: return i-1
		if resto>=H-40: return i+1
	return i

static func fascia(radice: int,numero: int) -> int:
	@warning_ignore("integer_division")
	var km: int=(numero*H+H/2+500)/1000
	return km if km>0 and _indice(radice,km)==numero else 0

static func piano(radice: int,km: int) -> Array[Dictionary]:
	var out: Array[Dictionary]=[]
	if km<1: return out
	var rng := RandomNumberGenerator.new()
	rng.seed=hash([PIANO,radice,km,"rifugi"])
	var tiro := rng.randi_range(1,100)
	var n := 2
	if tiro>3 and tiro<=76: n=rng.randi_range(2,5)
	if tiro>76 and tiro<=96: n=rng.randi_range(6,8)
	if tiro>96: n=rng.randi_range(9,10)
	var tratto := _indice(radice,km)
	var lo := maxi(km*1000-100,tratto*H+23)
	var hi := mini(km*1000+97,tratto*H+H-23)
	var posti := []
	var dx := minf(110.,442./(n-1))
	for i in n:
		posti.append((i-(n-1)*.5)*dx+rng.randf_range(-.19,.19)*dx)
	for i in range(n-1,0,-1):
		var j := rng.randi_range(0,i)
		var x: float=posti[i]
		posti[i]=posti[j]
		posti[j]=x
	for i in n:
		var quota := lo+floori((hi-lo+1)*(i+rng.randf_range(.04,.96))/n)
		out.append({"id":"%d-%02d"%[km,i+1],"km":km,"indice":tratto,"quota":quota,
			"lato":0 if posti[i]<0. else 1,"x":posti[i],"bottega":i==0 or rng.randf()<.32})
	return out

func _scava(via: PackedVector3Array):
	for i in range(1,via.size()): _tratto(via[i-1],via[i],R,R)
	links.append({"safe":true,"pts":via,"kind":"galleria"})

# Nell'intero tratto solo le camere attraversano Z=0. I due imbocchi alti
# sono a Z negativo, entrambi quelli bassi a Z positivo. Nessun teletrasporto.
func _valico(km: int) -> void:
	var su := []
	var giu := []
	for lato in 2:
		var sup := bordo(seme,indice,lato)
		var inf := bordo(seme,indice+1,lato)
		var e: Vector3=sup.p
		var u: Vector3=inf.p+Vector3.DOWN*H
		var a: Vector3=e+sup.t
		var b: Vector3=u-inf.t
		_sopra.append(_pa.size())
		_tratto(e-sup.t,a,R,R)
		_sotto.append(_pa.size())
		_tratto(b,u+inf.t,R,R)
		var x := -1. if lato==0 else 1.
		var s1 := Vector3(x*_r(88.,170.),-_r(32.,43.),-_r(182.,232.))
		var s2 := Vector3(x*_r(88.,170.),-H+_r(32.,43.),_r(182.,232.))
		for q in [s1,s2]:
			var r := _r(8.,14.)
			var c: Vector3=q+Vector3.UP*(r*.42-PAV)
			_hall(c,r,0,false)
			_prim(c-Vector3.RIGHT*2.,c+Vector3.RIGHT*2.,r,r,.42)
		var sopra := PackedVector3Array([e,a,a.lerp(s1,.5)+Vector3.RIGHT*_r(-39.,39.),s1])
		var sotto := PackedVector3Array([s2,b.lerp(s2,.5)+Vector3.RIGHT*_r(-39.,39.),b,u])
		su.append(sopra)
		giu.append(sotto)
		_scava(sopra.slice(1))
		_scava(sotto.slice(0,3))
		vie.append(PackedVector3Array())
	# Si può cambiare lato sia prima che dopo la scelta.
	for pair in [[su[0][-1],su[1][-1]],[giu[0][0],giu[1][0]]]:
		var via := PackedVector3Array([pair[0],pair[0].lerp(pair[1],.45)+Vector3.BACK*_r(-52.,52.),pair[1]])
		traverse.append(via)
		_scava(via)
	for scheda in piano(seme,km):
		var lato: int=scheda.lato
		var v := Vector3(scheda.x,-(scheda.quota%H),0)
		var prima := v+Vector3.FORWARD*29.
		var dopo := v+Vector3.BACK*29.
		var alto: Vector3=su[lato][-1]
		var basso: Vector3=giu[lato][0]
		var ramo := PackedVector3Array([alto,alto.lerp(prima,.53)+Vector3.RIGHT*_r(-32.,32.),prima,v,dopo,
			dopo.lerp(basso,.47)+Vector3.RIGHT*_r(-32.,32.),basso])
		_scava(ramo)
		var completa: PackedVector3Array=su[lato].duplicate()
		completa.append_array(ramo.slice(1,-1))
		completa.append_array(giu[lato])
		varchi.append(completa)
		if vie[lato].is_empty(): vie[lato]=completa
		else: traverse.append(ramo)
		var c := v+Vector3.UP*(6.4*.42-PAV)
		_prim(c-Vector3.BACK*2.,c+Vector3.BACK*2.,6.4,6.4,.42)
		scheda.pos=v
		scheda.imbocco=prima
		scheda.raggio=11.
		scheda.dir=Vector3.BACK
		rifugi.append(scheda)
		if scheda.bottega:
			var svolta := v+Vector3.FORWARD*18.
			var banco := svolta+Vector3.RIGHT*3.1
			_tratto(svolta,banco,3.1,4.5)
			mercanti.append({"id":scheda.id,"pos":banco,"dir":Vector3.LEFT})

func sdf_with(p: Vector3, pl: PackedInt32Array, sl: PackedInt32Array) -> float:
	var valore := super(p,pl,sl)
	# Il solo negativo ammesso sulla saldatura appartiene ai tubi condivisi.
	# Isola anche la sfumatura prodotta da camere e biforcazioni adiacenti.
	var bordo_y := minf(absf(p.y),absf(p.y+H))
	if bordo_y<4. and (indice!=0 or p.y< -H*.5):
		var tubi := _sopra if p.y> -H*.5 else _sotto
		var giunto := super(p,tubi,sl)
		valore=lerpf(giunto,valore,smoothstep(1.5,4.,bordo_y))
	# Fra le due superfici lo stesso piano inclinato definisce il sentiero.
	# Riduce le asperità in risalita e conserva la parete grezza ai due lati.
	if bordo_y<15.:
		var i := 0 if p.y> -H*.5 else 2
		for j in [i,i+4]:
			var q: Vector3=p-_rampe[j]
			var t: Vector3=_rampe[j+1]
			var lungo := Vector2(q.x,q.z).dot(Vector2(t.x,t.z))/576.
			var lato := absf(q.x*t.z-q.z*t.x)/24.
			var h := q.y-lungo*t.y
			if absf(lungo)>1. or lato>2.65 or absf(h)>4.: continue
			var peso := (1.-smoothstep(.77,1.,absf(lungo)))*(1.-smoothstep(1.45,2.65,lato))
			valore=lerpf(valore,-PAV-h,peso*(1.-smoothstep(2.4,4.,absf(h))))
	var distanza := INF
	for r in rifugi:
		var v: Vector3=p-r.pos
		distanza=minf(distanza,v.length())
		if absf(v.y)>7. or absf(v.x)>6. or absf(v.z)>6.: continue
		# Piedistallo naturale con un piano orizzontale e due metri liberi.
		var rho := Vector2(v.x,v.z).length()
		var peso := (1.-smoothstep(3.,6.,rho))*(1.-smoothstep(3.,7.,absf(v.y)))
		valore=lerpf(valore,-PAV-v.y,peso)
	# In una sezione interna di 4 m lo spazio percorribile è interamente
	# dentro la zona protetta, anche con rumore, salti o rami futuri.
	if not rifugi.is_empty() and absf(p.z)<6.:
		valore=lerpf(maxf(valore,distanza-9.),valore,smoothstep(2.,6.,absf(p.z)))
	return valore

func sicuro(p: Vector3, margine:=0.) -> bool:
	for rif in rifugi:
		if p.distance_to(rif.pos)<=rif.raggio+margine: return true
	return false

func ammesso(a: Vector3,b: Vector3,raggio:=.5) -> bool:
	# Usare per spawn, segmenti di movimento e traiettorie dei colpi.
	for rif in rifugi:
		var q := a if a==b else Geometry3D.get_closest_point_to_segment(rif.pos,a,b)
		if q.distance_to(rif.pos)<=rif.raggio+raggio: return false
	return true
