extends RefCounted
## Pianificazione dei tratti speciali prima dello scavo. Tutti gli indici sono
## locali al livello. Le quote sono in metri positivi sotto l'ingresso.
const Sale := preload("res://scripts/sale_guidate.gd")
var quote: Array[float] = [0.0]
var eventi := {}       # fascia di partenza -> tipo
var occupate := {}     # anche l'eventuale seconda fascia di un settore
var tagli: Array[int] = []
var sue := {}          # le sale dei settori: la rete normale della stessa fascia gli passa accanto
var chiuse_in := {}    # sale a cui si arriva, o da cui si esce, solo per la via del settore
var chiuse_out := {}
var conche := {}       # sale da cui si esce solo risalendo
var leve := {}         # indice Hall -> tipo di sala guidata
var centri := {}       # per le coppie verticali o in contropendenza
var versi := {}
var _seme: int
var _livello: int

func dado(key: String, k: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([_seme, _livello, "geografia", key, k])
	return r

func pianifica(seme: int, livello: int, n: int, target: float) -> void:
	_seme = seme
	_livello = livello
	var passi: Array[float] = []
	var totale := 0.0
	for k in n:
		var peso := dado("passo",k).randf_range(Bal.SETTORI_PASSO.x, Bal.SETTORI_PASSO.y)
		passi.append(peso)
		totale += peso
	# Ordine sorteggiato anche sui livelli corti, per non privilegiare il primo tipo.
	for inizio in range(1, n, 6):
		var r := dado("ordine", inizio)
		var tipi := ["verticale", "piano", "lungo", "risalita"]
		for j in range(tipi.size()-1,0,-1):
			var other := r.randi_range(0,j)
			var tmp: String = tipi[j]
			tipi[j] = tipi[other]
			tipi[other] = tmp
		for tipo in tipi:
			var g := dado(tipo, inizio)
			# Un livello breve deve avere spazio anche per la rete tradizionale.
			var quota := minf(1.,float(n-inizio)/5.)
			if g.randf() >= float(Bal.SETTORI_PESI[tipo])*quota: continue
			var doppia: bool = tipo in ["verticale","risalita"]
			if occupate.size()+(2 if doppia else 1)>maxi(1,floori((n-1)*.76)): continue
			var possibili := []
			for k in range(inizio, mini(n,inizio+6)):
				if occupate.has(k): continue
				if doppia and (k+1>=n or occupate.has(k+1)): continue
				if tipo=="risalita" and n<4: continue
				possibili.append(k)
			if possibili.is_empty(): continue
			var b: int = possibili[g.randi_range(0,possibili.size()-1)]
			eventi[b] = tipo
			occupate[b] = b
			if doppia: occupate[b+1] = b
			if tipo=="risalita": tagli.append(b)
	# Trasferisce il dislivello della contropendenza ai tratti attigui.
	# La botola resta alla profondità originale anche con più conche.
	for b in tagli:
		var e := passi[b]+0.08
		passi[b] = -0.08
		passi[b-1] += e*0.5
		passi[b+1] += e*0.5
	for t in passi: quote.append(quote.back()+target*t/totale)

func _nodo(g, p: Vector3, pav: float, r: float, b: int, lago: bool) -> int:
	p.y = pav + 0.42*r
	var i: int = g._hall(p,r,b,lago)
	g.halls[i].fisso = true
	return i

func fascia(g, b: int, n: int, sopra: Array) -> Array:
	if not occupate.has(b):
		return g._place_band(b,n,quote[b]/b,sopra)
	var primo: int = occupate[b]
	var tipo: String = eventi[primo]
	var r := dado("impianto",primo)
	var ang := r.randf_range(0.0,TAU)
	var d := Vector3(cos(ang),0,sin(ang))
	var fianco := Vector3(-d.z,0,d.x)
	var out := []
	if primo == b:
		var punto: Vector3 = g._flat(g.halls[sopra[r.randi_range(0,sopra.size()-1)]].pos)
		centri[b] = punto.limit_length(g._spread(b,n)*0.63) + fianco*r.randf_range(-48.,48.)
		versi[b] = d
	var c: Vector3 = centri[primo]
	# tutto il settore segue la pendenza che la rete ha al suo centro: dentro le quote relative restano quelle
	var alto: float = g._slant(c,float(b if tipo!="risalita" else primo)/n)
	var largo := PackedVector3Array([c])
	if tipo=="verticale":
		# La spina verticale rimane fuori dalle due piazze: nessun vuoto sotto i piedi.
		var dir := -1. if b==primo else 1.
		var raggio := r.randf_range(16.,21.)
		out.append(_nodo(g,c+d*dir*53.,-quote[b]+alto,raggio,b,b!=primo and r.randf()<0.48))
	elif tipo=="risalita":
		var rialzo := r.randf_range(7.0,8.5)
		var pav := -quote[primo] + alto + (0. if b==primo else rialzo)
		out.append(_nodo(g,c+d*(-52. if b==primo else 52.),pav,15.,b,false))
	else:
		var count := 2 if tipo=="lungo" else r.randi_range(Bal.SETTORI_PIANO.x,Bal.SETTORI_PIANO.y)
		var tratto := r.randf_range(Bal.SETTORI_TUNNEL.x+45.,Bal.SETTORI_TUNNEL.y-13.) if tipo=="lungo" else r.randf_range(73.,92.)
		var piega := r.randf_range(0.28,0.64)
		for j in count:
			var s := float(j) - (count-1)*0.5
			var p := c+d*tratto*s+fianco*(sin(s*piega+1.4)*tratto*.75+r.randf_range(-5.,5.))
			var pav := -quote[b]+alto+r.randf_range(-5.,5.)
			out.append(_nodo(g,p,pav,r.randf_range(12.,20.),b,tipo=="piano" and r.randf()<.21))
		for j in count:
			if j>0: chiuse_in[out[j]] = true
			if j<count-1: chiuse_out[out[j]] = true
			if j==0: continue
			for t in range(1,6): largo.append(g.halls[out[j-1]].pos.lerp(g.halls[out[j]].pos,t/6.))
	if tipo in ["verticale","risalita"]:
		for t: float in [-90.,-45.,45.,90.]: largo.append(c+d*t)
		(chiuse_out if b==primo else chiuse_in)[out[0]] = true
		if tipo=="risalita" and b==primo: conche[out[0]] = true
	for i in out: sue[i] = true
	# Il settore non si prende piu' la fascia intera: attorno la rete continua, e nessuno e' costretto a passare di qui.
	return g._place_band(b,n,quote[b]/b,sopra,out,largo)

func modelli(g, fasce: Array) -> void:
	for b in range(1,fasce.size()-1):
		var rng := dado("modelli",b)
		if rng.randf()>=Bal.SETTORI_PESI.schema: continue
		var candidate := []
		for i in fasce[b]:
			if g.halls[i].r>=15.0 and not tagli.has(b) and not tagli.has(b-1): candidate.append(i)
		if candidate.is_empty(): continue
		var i: int = candidate[rng.randi_range(0,candidate.size()-1)]
		var tipo := rng.randi_range(0,2)
		if eventi.get(b,"")=="verticale": tipo=0
		if eventi.get(b-1,"")=="verticale" and g.halls[i].lake: tipo=1
		leve[i] = tipo
		g.halls[i].lake = tipo==1

func modello(g, i: int) -> void:
	Sale.scava(g,i,leve[i],dado("scultura",i))

## Da una conca si esce solo risalendo: niente scorciatoie.
func attraversa(da: int) -> bool:
	return conche.has(da)

func estremi(sale: Array, entrata: bool) -> Array:
	return sale.filter(func(i): return not (chiuse_in if entrata else chiuse_out).has(i))

# Se la prima calata curva indietro sul portale, il pozzo può mangiare il
# pavimento prima della curva. Preferire un altro tracciato fra i candidati.
func pozzo_sul_portale(p: PackedVector3Array) -> bool:
	if p.size()<4 or p[2].y-p[3].y<5.: return false
	var vicino := Geometry3D.get_closest_point_to_segment(p[2],p[0],p[1])
	return vicino.distance_to(p[2])<8.5

# Tra le due file di pozzi di una traversata il rumore della roccia può
# richiudere il labbro. Si toglie solo roccia, senza riempire il vuoto.
func apri_bordi(g) -> void:
	var nessuno := PackedInt32Array()
	for l in g.links:
		if not l.safe or l.gaps.is_empty(): continue
		var pts: PackedVector3Array = l.pts
		for i in range(1,pts.size()):
			var a := pts[i-1]
			var b := pts[i]
			var centro := (a+b)*.5
			if not l.gaps.any(func(v): return v.distance_squared_to(centro)<.01): continue
			var n := ceili(a.distance_to(b)/.4)
			for j in range(1,n):
				var p := a.lerp(b,float(j)/n)
				if g.sdf_with(p,g.prims_of(g.cell(p)),nessuno)<-.65: continue
				g._prim(a,b,1.9,1.9)
				g._insert(g._ip,g._pa.size()-1,AABB(a,Vector3.ZERO).expand(b).grow(6.2))
				break

func _inizio(a: Dictionary, d: Vector3) -> Vector3:
	return Vector3(a.pos.x,a.floor+1.45,a.pos.z)+d*a.r*0.51

# Scavo tubolare con pavimento continuo e raggio modulato, senza gradini casuali.
func _passo(c: Dictionary, a: Vector3, b: Vector3, ra:=2.9, rb:=2.9) -> void:
	c.prims.append([a+Vector3.UP*(ra*.5-1.45),b+Vector3.UP*(rb*.5-1.45),ra,rb,.5,0.])
	c.pts.append(b)

func unisci(g, ia: int, ib: int, tipo: String) -> void:
	var a: Dictionary = g.halls[ia]
	var b: Dictionary = g.halls[ib]
	var d: Vector3 = g._flat(b.pos-a.pos).normalized()
	var orto := Vector3(-d.z,0,d.x)
	var rng := dado(tipo,ia)
	var p := _inizio(a,d)
	var q := _inizio(b,-d)
	var c := {"prims":[],"pts":PackedVector3Array([p]),"climb":0.0,"drops":0,"gaps":[],
		"solids":[],"runs":[],"falls":[],"edges":[],"rims":[],"caches":[],"hidden":false,
		"inlet":"lato","outlet":"lato","ha":atan2(d.z,d.x),"hb":atan2(-d.z,-d.x)}
	match tipo:
		"risalita":
			# Conca chiusa, parete al centro e piano di riposo prima e dopo.
			var piede := p.lerp(q,rng.randf_range(.43,.58))
			piede.y = p.y
			var cima := piede+d*1.6
			cima.y = q.y
			_passo(c,p,piede)
			c.prims.append([piede,cima,2.7,2.7,0.,0.])
			c.pts.append(cima)
			_passo(c,cima,q)
			c.climb = cima.y-piede.y
			c.rims.append([piede-d*2.7,d])
			c.rims.append([cima+d*3.1,-d])
		"verticale":
			_verticale(g,c,p,q,d,orto,rng)
		_:
			# Due sinusoidi a frequenza diversa lasciano rettilinei e strettoie.
			var lungo := tipo=="lungo"
			var campioni := ceili(p.distance_to(q)/7.)
			var fase := rng.randf_range(0.,TAU)
			var r0 := 2.9
			var amp := rng.randf_range(6.,12.) if lungo else 4.
			for j in range(1,campioni+1):
				var t := float(j)/campioni
				var v := p.lerp(q,t)
				v += orto*amp*sin(PI*t)*sin(fase+t*PI*(4. if lungo else 1.5))
				v.y += sin(PI*t)*sin(3.*PI*t)*(2.2 if lungo else .7)
				var r1 := 2.9 if j==campioni else 3.15+.76*sin(fase+10.*t)+rng.randf_range(-.24,.24)
				_passo(c,c.pts[-1],v,r0,r1)
				r0 = r1
	g._registra(ia,ib,"galleria",true,c,tipo)
	g._protect(c.pts)

func _verticale(_g,c: Dictionary,p: Vector3,q: Vector3,d: Vector3,side: Vector3,rng: RandomNumberGenerator) -> void:
	# La grande navata centrale comunica con calate laterali sfalsate.
	# Ogni pianerottolo è roccia integra, non una piattaforma rimovibile.
	var h := p.y-q.y
	var n := maxi(2,ceili(h/minf(27.,Bal.ROPE_LENGTH-6.)))
	var asse := p.lerp(q,.5)
	asse.y = p.y+6.
	var rad := rng.randf_range(14.5,17.5)
	var base := Vector3(asse.x,q.y+rad*.42-1.45,asse.z)
	c.prims.append([asse,base,rad,rad,.42,0.])
	var s := side * (-1.0 if rng.randf()<.5 else 1.)
	var prima := p
	for j in range(n+1):
		var y := lerpf(p.y,q.y,float(j)/n)
		# Alterna due pozzi paralleli, senza sovrapporre pozzi consecutivi.
		var bordo := asse + s*(rad+12.) + d*(-10. if j%2==0 else 10.)
		bordo.y=y
		var centro := asse+s*(rad+12.)
		centro.y=y
		if j==0:
			var arrivo := bordo-d*15.
			_passo(c,p,arrivo)
			_passo(c,arrivo,bordo)
		elif j<n:
			_passo(c,prima,centro,3.,4.8)
			_passo(c,centro,bordo,4.8,3.)
		else:
			var uscita := prima+d*11.
			_passo(c,prima,uscita)
			_passo(c,uscita,q)
		var finestra := centro if j>0 and j<n else (bordo-d*9. if j==0 else prima+d*8.)
		var sponda := asse+s*(rad*.70)+d*(finestra-asse).dot(d)*.39
		sponda.y=y
		# Un affaccio laterale e un ripiano riparato ad ogni quota.
		c.prims.append([finestra,sponda,3.8,3.5,.38,0.])
		if j==n: break
		if j>0:
			# Cenge a picco sul vano centrale, sfalsate rispetto agli affacci.
			var lato := d.rotated(Vector3.UP, rng.randf_range(-.42,.42))
			if j%2==0: lato = -lato
			var terrazza := Vector3(asse.x,y-2.7,asse.z)+lato*rad*.98
			c.solids.append([terrazza,Vector3(rad*.44,1.42,rad*.40),0.])
		var basso := bordo+Vector3.DOWN*h/n
		c.prims.append([bordo+Vector3.UP,basso+Vector3.UP*2.15,3.1,3.15,0.,0.,true])
		c.pts.append(basso)
		c.edges.append([bordo,(bordo-prima).normalized(),3.1])
		c.drops += 1
		prima=basso
