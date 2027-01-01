extends RefCounted
## Insediamenti laterali. Solo dati, nessun accesso all'albero, al profilo o alla rete.
## Un generatore nuovo per livello. L'RNG della grotta non viene mai consumato.
const M := Homes.M
const SU := Vector3.UP
const DX := Vector3.RIGHT
const AV := Vector3.BACK
const FR := Vector2i(0,-1)
var gen
var rng := RandomNumberGenerator.new()
var riserve := []
var dati: Dictionary

func genera(g, dens: Vector4i, limite: int) -> void:
	gen = g
	var siti := []
	var lo := clampi(dens.z, 20, 100)
	var hi := clampi(dens.w, lo, 100)
	for i in range(1, g.halls.size() - 1):
		var h: Dictionary = g.halls[i]
		if not h.lake:
			siti.append(["hall", i, Vector3(h.pos.x,h.floor + 1.65,h.pos.z), Vector3.ZERO, h.r, dens.x])
	# Un candidato per tratto percorribile di circa 45 metri. Evita pozzi, fiumi e salti.
	for i in g.links.size():
		var l: Dictionary = g.links[i]
		if l.kind != "galleria" or l.has("settore"): continue
		var acc := 15.0
		for j in range(2, l.pts.size() - 2):
			var delta: Vector3 = l.pts[j] - l.pts[j-1]
			acc += delta.length()
			if acc < 43.0 or delta.length() < 0.1 or absf(delta.normalized().y) > 0.18: continue
			acc = 0.0
			siti.append(["tunnel", Vector2i(i,j), l.pts[j], Vector3(-delta.z,0,delta.x).normalized(), 3.0, dens.y])
	# Ordine stabile, intercalato fra hall e gallerie anche con un tetto basso.
	for s in siti:
		s.append(hash([g.seed_v,g.level,"borgo",s[0],s[1]]))
		# La Hall a terrazze ha precedenza solo fra i candidati abilitati.
		# Rimangono invariati il tiro di densità, il limite e i controlli fisici.
		s.append(s[0] == "hall" and dens.x > 0 and g.halls[s[1]].get("schema", "") == "borgo")
	siti.sort_custom(func(a,b): return a[7] if a[7] != b[7] else a[6] < b[6])
	for s in siti:
		if limite > 0 and g.borghi.size() >= limite: break
		rng.seed = s[6]
		if rng.randi_range(1,100) > s[5]: continue
		var piccolo: bool = s[0] == "tunnel" and rng.randf() < 0.52
		var pop := rng.randi_range(lo,hi) if not piccolo else 0
		var f := 3 if pop<=32 else (4 if pop<=61 else 5)
		var r := 2.0 if piccolo else maxf(7.5,f*M*0.5+1.5)
		var alto: bool = s[0]=="hall" and s[4]>=15.0 and (s[7] or s[6]%8!=1)
		var sito := _trova(s, r, piccolo,alto)
		if sito.is_empty() and alto: sito=_trova(s,r,piccolo,false)
		if sito.is_empty(): continue
		var o: Vector3 = sito[0]
		var b: Basis = sito[1]
		var lung: float = sito[2]
		dati = {"tipo":s[0],"sito":s[1],"seed":s[6],"centro":o,"base":b,"innesto":o+b.z*lung,
			"posti":pop,"letti":0,"piazza":"","ali":[],"celle":0,"fossa":false,"luce":0,"raggio":r}
		dati.transiti=[]
		dati.primo=gen.caches.size()
		dati.quota=0.0
		dati.vie=[]
		dati.forma="nicchia"
		dati.sbocchi=[dati.innesto]
		if sito.size()>3:
			dati.forma="loggia"
			dati.quota=sito[3][0].y-o.y
			o=sito[3][0]
			dati.centro=o
			dati.vie=sito[3][1]
			dati.vista=sito[3][2]
		elif s[6]%7!=1:
			dati.vie=_anello(s,o,b,r,dati.innesto,piccolo)
			if not dati.vie.is_empty(): dati.forma="attraversamento"
		if dati.vie.is_empty():
			_scava(o+b.z*(lung+r)*0.5,b,Vector3(1.82,0,(lung-r)*0.5+1.8),-0.09,3.8,0.75)
		else:
			dati.sbocchi.clear()
			for t in dati.vie:
				_galleria(t)
				dati.sbocchi.append(t.z)
			dati.innesto=dati.sbocchi[0]
		if piccolo:
			var n := rng.randi_range(1,2)
			_scava(o,b,Vector3(2+n,0,2.7),-0.1,4.7,1.0)
			var a := []
			for j in n: a.append(["casa"])
			_ala(o,b,2.0,a,0)
		else:
			_grande(o,b,r,f,pop)
		if dati.forma=="loggia": _loggia(o,b,r)
		for t in dati.vie:
			if t.n>0: _passanti(t)
		if pop>0: _segreti()
		g.borghi.append(dati)
	for d in g.borghi:
		if d.posti>0: d.fuoco=_focolare(d)

func _trova(s: Array, r: float, piccolo: bool, alto: bool) -> Array:
	var tunnel: bool = s[0] == "tunnel"
	var fase := rng.randf()*TAU
	if s[7]:
		# La prima prova guarda la parete libera di fronte alle terrazze.
		fase = PI - gen.halls[s[1]].schema_angolo
	var p: Vector3 = s[2]
	if not tunnel: p.y+=1.2
	if gen.sdf(p) > -0.45: return []
	var base: Vector3 = gen.drop(p,5.0)
	if p.y-base.y > 4.5: return []
	var inv := 1.0 if rng.randf()<0.5 else -1.0
	for k in (4 if tunnel else 36):
		var d: Vector3 = s[3]*inv if tunnel else DX.rotated(SU,fase+k*2.39996)
		if tunnel:
			if k%2 == 1: d = -d
			if k>=2: d = d.rotated(SU,0.46)
		var port: Vector3 = base
		if not tunnel:
			var pre: Vector3 = p+d*s[4]*0.55
			if gen.sdf(pre)>-0.65: continue
			port=gen.drop(pre,5.5)
			if absf(port.y-base.y)>1.65 or gen.sdf(port+SU*1.1)>-0.62: continue
		var orig:=port
		var ok := true
		# Si raggiunge l'innesto camminando su suolo esistente.
		for j in range(1,ceili(float(s[4])*1.6)+2):
			var q: Vector3 = orig + d*j
			q.y = port.y
			if gen.bare(q+SU*1.25) > -0.62: break
			if gen.sdf(q+SU*1.2) > -0.52 or gen.sdf(q+SU*0.55) > -0.31:
				ok = false
				break
			var foot: Vector3 = gen.drop(q+SU*1.25,2.6)
			if absf(foot.y-port.y)>0.51 or gen.water_at(foot).x > 0.05:
				ok = false
				break
			port = foot
		if not ok or (not tunnel and port.distance_to(base)<s[4]*0.45): continue
		if gen.near_opening(port) or gen.statue_near(port,1.5) or gen.bare(port+SU*1.4) > -0.55: continue
		var b := Basis.looking_at(d,SU)
		var lung := r + (8.5 if piccolo else (12.0 if tunnel else (21.5 if alto else 17.0)))
		var o := port + d*lung
		var extent := 10.0 if piccolo else r+20.0
		var centro := o+d*(3.0 if piccolo else 5.0)
		for a in riserve:
			if a[0].distance_to(centro) < a[1]+extent+3: ok = false; break
		if not ok: continue
		for j in range(1,ceili(lung-r)+2):
			var q := port+d*j+SU*1.3
			if gen.near_opening(q) or gen.statue_near(q,2.0) or (j>(6 if tunnel else 10) and gen.bare(q)<0.55): ok=false; break
			if gen.bare(q-SU*3.0)<0.25: ok=false; break
		if not ok: continue
		# No scavi a contatto con un'altra sala o con pilastri. Sonda anche sotto il pavimento.
		var step := 3.5
		for x in range(-ceili(extent/step),ceili(extent/step)+1):
			if not ok: break
			for z in range(-ceili(extent/step),roundi((r+0.3)/step)+1):
				if absf(x*step)>r+2 and (absf(z*step)>r+2 or z*step>r-1): continue
				var q := o+b*Vector3(x*step,0,z*step)
				if gen.near_opening(q) or gen.bare(q+SU*1.5)<2.9 or gen.bare(q-SU*2.5)<2.8 or gen.bare(q+SU*5.0)<2.7:
					ok=false; break
				if not gen.solids_of(gen.cell(q)).is_empty():
					for i in gen.solids_of(gen.cell(q)):
						if (q-gen._sc[i]).abs().y < gen._sr[i].y+6 and Vector2(q.x-gen._sc[i].x,q.z-gen._sc[i].z).length() < maxf(gen._sr[i].x,gen._sr[i].z)+3.0:
							ok=false; break
		if not ok: continue
		if alto:
			var progetto:=_quota(s,o,b,r,port)
			if progetto.is_empty(): continue
			riserve.append([centro,extent+3])
			return [o,b,lung,progetto]
		riserve.append([centro,extent])
		return [o,b,lung]
	return []

func _scava(o: Vector3,b: Basis,mezzo: Vector3,basso: float,alto: float,rough: float) -> void:
	o.y += (alto+basso)*0.5
	mezzo.y = (alto-basso)*0.5
	gen.scavi.append({"o":o,"inv":b.transposed(),"half":mezzo,"rough":rough})
	var e := b.x.abs()*mezzo.x + SU*mezzo.y + b.z.abs()*mezzo.z
	gen._insert(gen._ip,-gen.scavi.size(),AABB(o-e,e*2.0).grow(4.0))

func _grande(o: Vector3,b: Basis,r: float,f: int,pop: int) -> void:
	_scava(o,b,Vector3(r,0,r),-0.085,rng.randf_range(7.5,11.5),1.25)
	var celle := rng.randi_range(1,5) if rng.randf()<0.7 else 0
	dati.celle = celle
	var lavori := ["mensa","mercato","cura","scuola","ignota"]
	var code := []
	var ncase := rng.randi_range(1, maxi(2,pop/9))
	var left := pop
	for i in ncase:
		code.append("casa")
		left -= 2
	while left>0:
		code.append("dormitorio")
		left -= 4
	for k in lavori:
		if k=="ignota" or rng.randf() < 0.50+pop*0.0045: code.append(k)
	# Gruppi contigui di letti, servizi e alloggi. I vicoli laterali possono chiudersi ad anello.
	var ali := [[],[],[]]
	var ordine := 0 if celle>f else rng.randi_range(0,2)
	var tutte := []
	for i in 3:
		var nx := rng.randi_range(f-1,f) if i==ordine or (i==1 and f>=4 and pop<80) else f
		if i==ordine: nx=maxi(nx,celle)
		for x in nx:
			ali[i].append([])
			tutte.append([i,x])
	if celle>0:
		var idx := rng.randi_range(0,ali[ordine].size()-celle)
		for i in range(idx,idx+celle): ali[ordine][i].assign(["guardia","cella"])
	var ordine_libero := []
	for v in tutte:
		if ali[v[0]][v[1]].is_empty(): ordine_libero.append(v)
	for i in range(ordine_libero.size()-1,0,-1):
		var j := rng.randi_range(0,i)
		var tmp = ordine_libero[i]; ordine_libero[i]=ordine_libero[j]; ordine_libero[j]=tmp
	# Aggiunge ulteriori file se il carcere occupa un intero fronte.
	var next := 0
	for k in code:
		var v: Array = ordine_libero[next%ordine_libero.size()]
		ali[v[0]][v[1]].append(k)
		next += 1
	for v in ordine_libero:
		var a: Array = ali[v[0]][v[1]]
		if a.is_empty(): a.append("crollo" if rng.randf()<0.5 else "ignota")
		elif a.size()<3 and rng.randf()<0.19: a.append("crollo")
		if a.size()<4 and rng.randf()<0.57: a.push_front("vicolo")
	for i in 3:
		var bordo := r if i==0 else maxf(r,ali[0].size()*M*0.5+0.9)
		_ala(o,b*Basis(SU,[0.0,PI*0.5,-PI*0.5][i]),bordo,ali[i],i)
	_piazza(o,b,r)


func _nuovo(o: Vector3,b: Basis,nx: int,nz: int) -> Dictionary:
	return {"pos":o,"inv":b.transposed(),"nx":nx,"nz":nz,"epoch":gen.epoch(o.y),"stair":0,"wings":true,
		"up":{},"boxes":[],"soft":[],"doors":[],"spots":[],"lamps":[],"crate":Vector3.INF,
		"drop":2.5,"top":3.4,"seed":rng.randi(),"borgo":gen.borghi.size(),"stanze":{},"passaggi":[]}

func _registra(h: Dictionary) -> void:
	var a := Homes.area(h,h.drop)
	var b: Basis = h.inv.transposed()
	h.mid = h.pos+b*Vector3(a.get_center().x,1,a.get_center().y)
	h.r = a.size.length()*0.5+1
	Homes._grid(h)
	dati.ali.append(gen.homes.size())
	gen.homes.append(h)
	var e := b.x.abs()*a.size.x*0.5 + b.z.abs()*a.size.y*0.5 + Vector3(3,8,3)
	gen._insert(gen._hi,gen.homes.size()-1,AABB(h.mid-e,e*2.0).merge(AABB(h.pos-Vector3(e.x,1.0,e.z),Vector3(e.x*2.0,Homes.tall(h)+3.0,e.z*2.0))))      # anche i tetti alti sono muro

func _ala(o: Vector3,b: Basis,r: float,cols: Array,idx: int) -> void:
	var nx := cols.size()
	var nz := 1
	for col in cols: nz = maxi(nz,col.size())
	var n := rng.randi_range(0,6) if idx!=1 else rng.randi_range(2,6)
	var lift := n*Homes.RISE
	var dentro := rng.randf_range(0.65,3.55)
	# Una sola scala per un gruppo di stanze. Ogni ingresso omesso ha un passaggio laterale.
	var ingressi := {}
	var uniti := {}
	var x0 := 0
	while x0<nx:
		var blocco := mini(nx-x0, rng.randi_range(1,3) if nx>2 else 1)
		var accesso := x0+rng.randi_range(0,blocco-1)
		ingressi[accesso] = true
		if blocco>1:
			for j in range(x0,x0+blocco):
				if j>x0: uniti[j-1]=true
				if cols[j][0] not in ["vicolo","guardia"]: cols[j].push_front("vicolo")
				nz=maxi(nz,cols[j].size())
		x0+=blocco
	var face := o-b.z*(r+dentro)+SU*lift
	var h := _nuovo(face-b.x*((nx-1)*M*0.5),b,nx,nz)
	h.drop = lift + 0.6
	h.rialzo = n
	h.ingressi = ingressi
	h.rect = Rect2(-M/2,-nz*M,nx*M,nz*M+n*Homes.RUN+0.8)
	for x in nx:
		for z in cols[x].size():
			var c := Vector2i(x,z)
			h.up[c] = 1
			h.stanze[c] = cols[x][z]
	# Fianchi scavati singolarmente. La roccia avvolge gli archi e segue la lunghezza di ogni fila.
	for x in nx:
		var lenz: float = cols[x].size()*M
		var org: Vector3 = h.pos+b.x*x*M
		_scava(org-b.z*lenz*0.5,b,Vector3(2.51,0,lenz*0.5+0.87),-0.18,3.12,0.22)
		if not ingressi.has(x): continue
		var neck := dentro+maxf(2.4,r-float(dati.raggio)+2.25)
		_scava(org+b.z*neck*0.5,b,Vector3(1.47,0,neck*0.5+0.85),-lift-0.09,2.93,0.45)
	# Brevi anelli tra servizi adiacenti, anche dietro la facciata.
	var croci:={}
	var varchi:={}
	var comuni:=["vicolo","mensa","mercato","ignota","scuola","guardia"]
	for c: Vector2i in h.up:
		var a:=c+Vector2i.RIGHT
		if h.stanze[c] not in comuni or h.stanze.get(a,"") not in comuni: continue
		if hash([dati.seed,idx,c,"traversa"])%5>2: continue
		croci[c]=true
		croci[a]=true
		varchi[c]=true
	# Ogni colonna comunica direttamente con la piazza. Le aperture laterali creano percorsi alternativi.
	for c: Vector2i in h.up:
		var p := Homes.at(c)
		var ruolo: String = h.stanze[c]
		var moncone := ruolo=="crollo"
		var dz := -c.y*M
		_box(h,p+Vector3(0,-(lift+0.54)*0.5,0),Vector3(M,lift+0.54,M),0.86)
		if not moncone: _box(h,p+SU*2.65,Vector3(M,0.30,M),0.9)
		for d: Vector2i in [FR,-FR,Vector2i.LEFT,Vector2i.RIGHT]:
			var vicino := c+d
			var kind := ""
			if h.up.has(vicino):
				if d.x+d.y<0: continue
				var altro: String = h.stanze[vicino]
				if d.y!=0 or varchi.has(c) or (c.y==0 and uniti.has(c.x)) or (ruolo in ["guardia","vicolo"] and altro in ["guardia","vicolo"]):
					kind="door"
					h.passaggi.append([c,vicino])
			elif d==FR and ingressi.has(c.x):
				kind="door"
				h.passaggi.append([c,Vector2i(c.x,-1)])
			if d.y>0 and h.stanze.get(vicino,"")=="cella":
				_sbarre(h,p-AV*(M*0.5))
			elif moncone and (kind!="" or d.x!=0):
				if kind=="": Homes._wall(h,p,d,0.0,kind,rng,true)
			else:
				Homes._wall(h,p,d,0.0,kind,rng,false)
		if c.y==0 and ingressi.has(c.x):
			var start := Vector3(p.x,0,dz)
			for j in n:
				var sy := -(j+1)*Homes.RISE
				var a := start + Vector3(-1.04,-lift-0.5,j*Homes.RUN)
				var u := start + Vector3(1.04,sy,(j+1)*Homes.RUN)
				Homes._box(h,a,u,0.8,true)
			h.doors.append([start,AV,n+2,2.08]) # rampa sotto il terreno anche per le soglie a raso
		_arreda(h,p,ruolo,croci.has(c))
		if c.y==0 and ingressi.has(c.x):
			if rng.randf()<0.56:
				h.soft.append(["cloth",p+Vector3(0.98,1.96,1.78),FR,rng.randi()])
			if rng.randf()<0.72:
				h.soft.append(["basket",p+Vector3(-1.04,-lift,2.2+n*Homes.RUN),FR,rng.randi()])
			h.soft.append(["caps",p+Vector3(-1.06,0.01,1.05),FR,rng.randi()])
			if c.x==ingressi.keys()[0] or c.x%2==0: h.lamps.append(p+Vector3(-0.75,0.85,0.8))
		# dove aspettano gli zombie: il centro delle stanze vissute, mai i vicoli e le vie di passaggio
		if ruolo not in ["vicolo","guardia","crollo"]: h.spots.append(p+SU*0.15)
	_registra(h)

func _box(h: Dictionary,p: Vector3,s: Vector3,tone:=0.64) -> void:
	Homes._box(h,p-s*0.5,p+s*0.5,tone)

func _sbarre(h: Dictionary,p: Vector3) -> void:
	for sign_ in [-1,1]:
		for i in 5: _box(h,p+Vector3(sign_*(0.78+0.21*i),1.25,0),Vector3(0.10,2.5,0.13),0.24)
	_box(h,p+SU*2.36,Vector3(M,0.23,0.24),0.3)

func _arreda(h: Dictionary,p: Vector3,k: String,croce:=false) -> void:
	# La croce centrale resta libera anche se si apre una porta laterale.
	var s := -1 if rng.randf()<0.5 else 1
	var d := Vector2i(s,0)
	var u := p+DX*s*1.04
	match k:
		"casa","dormitorio","cura","cella":
			var posti := 1 if k=="cella" else (4 if k=="dormitorio" else 2)
			if k in ["casa","dormitorio"] and dati.posti>0: posti=mini(posti,dati.posti-dati.letti)
			for i in posti:
				var sign_ := s if i%2==0 else -s
				var bed := p+Vector3(sign_*1.055,0.36+(i/2)*1.01,0)
				_box(h,bed,Vector3(0.68,0.15,1.95))
				for z in [-0.83,0.83]:
					_box(h,bed+Vector3(0,-bed.y*0.5,z),Vector3(0.49,bed.y,0.12),0.5)
				h.soft.append(["furs",bed+SU*0.09,Vector2i(sign_,0),rng.randi()])
			if k in ["casa","dormitorio"]: dati.letti+=posti
			if k=="cura":
				for xx in [-1,1]: h.soft.append(["cloth",p+Vector3(xx,1.8,-1.3),FR,rng.randi()])
				h.soft.append(["jar",p+Vector3(1.14,0,1.18),FR,rng.randi()])
			if k=="casa": h.soft.append(["bundle",p+Vector3(1.03,2.48,-1.05),FR,rng.randi()])
		"mensa","mercato","scuola":
			for e in [-1,1]:
				var at: Vector3 = p+DX*e*1.08
				if croce: at+=AV*e*1.04
				var aula := k=="scuola"
				_box(h,at+SU*(0.38 if aula else 0.75),Vector3(0.59,0.13,0.6 if croce else 1.94))
				for z in ([-0.19,0.19] if croce else [-0.68,0.68]):
					_box(h,at+Vector3(0,0.19 if aula else 0.35,z),Vector3(0.45,0.38 if aula else 0.70,0.16))
				if not aula:
					h.soft.append(["meal" if k=="mensa" else "wares",at+SU*0.82,Vector2i(e,0),rng.randi()])
				if k=="mercato": h.soft.append(["cloth",at+SU*2.05,Vector2i(e,0),rng.randi()])
			if k=="scuola":
				_box(h,u+Vector3(0,1.57,-1.21),Vector3(0.73,0.76,0.11),0.32)
				for i in 3: _box(h,u+Vector3(0,1.43+i*0.13,-1.14),Vector3(0.42-i*0.075,0.027,0.028),1.6)
		"vicolo":
			h.soft.append(["caps",p+Vector3(-1,0,1.08),FR,rng.randi()])
		"guardia":
			h.soft.append(["basket",p+Vector3(1.13,0,1.10),d,rng.randi()])
		"crollo":
			for i in 9:
				var t := rng.randf_range(0.22,0.75)
				var q := p+Vector3(rng.randf_range(-1.05,1.05),t*0.35,-rng.randf_range(0.85,1.11))
				_box(h,q,Vector3(t,t,t),rng.randf_range(0.4,0.9))
			h.soft.append(["beam",p+Vector3(-1,0.22,0.8),d,rng.randi()])
		_:
			if not croce: _cassa(h,p-DX*s*1.02,-s)
			for i in rng.randi_range(1,3):
				h.soft.append([["jar","fire","caps","basket"][rng.randi()%4],u+AV*((1.06 if i%2 else -1.06) if croce else (i-1)*0.78),d,rng.randi()])


const SCORTE := {
	"cura": {"bandage":[1.0,1,2],"serum":[0.22,1,1],"cloth":[0.5,1,2],"odd_brew":[0.35,1,1]},
	"mensa": {"ration":[0.5,1,2],"meat":[0.6,1,3],"root":[0.5,1,2],"fungus":[0.5,1,3]},
	"mercato": {"metal":[0.6,1,3],"rubber":[0.5,1,2],"wood":[0.6,3,9],"parts":[0.4,1,2],"battery":[0.3,1,1],"lamp":[0.2,1,1]},
	"guardia": {"bullets":[0.8,6,14],"shells":[0.6,3,6],"powder":[0.4,1,2],"club":[0.15,1,1],"blade":[0.12,1,1],"arrow":[0.5,4,9],"spear":[0.12,1,1],"bow":[0.08,1,1],"buckler":[0.10,1,1]},
	"dormitorio": {"cloth":[1.0,1,3],"clothes":[0.35,1,1],"battery":[0.2,1,1]},
	"scuola": {"odd_relic":[0.35,1,1],"exotic":[0.3,1,1],"powder":[0.6,1,2],"parts":[0.6,1,2]},
}

## Stanza sigillata, chiave, trappole e scorte secondo il mestiere della stanza. Con un RNG suo: la pianta e' gia' fatta.
## Si chiude solo un vicolo cieco, con una porta sola: di li' non passa nessuna via.
func _segreti() -> void:
	var g := RandomNumberGenerator.new()
	g.seed = hash([dati.seed,"segreti"])
	var chiuse := []
	var stanze := []      # [casa, cella, ruolo]
	for i in dati.ali:
		var h: Dictionary = gen.homes[i]
		if not h.has("ingressi") or h.get("transito",false): continue
		for c: Vector2i in h.up:
			var ruolo: String = h.stanze.get(c,"crollo")
			if ruolo=="crollo": continue
			stanze.append([i,c,ruolo])
			if ruolo in ["cella","vicolo","guardia"]: continue
			var porte: Array = h.passaggi.filter(func(e): return e[0]==c or e[1]==c)
			if porte.size()!=1: continue
			var fuori: Vector2i = porte[0][1] if porte[0][0]==c else porte[0][0]
			if not h.up.has(fuori) or fuori.x!=c.x or h.stanze.get(fuori,"")=="cella": continue
			var intera := true
			for d in [FR,-FR,Vector2i.LEFT,Vector2i.RIGHT]: intera = intera and h.stanze.get(c+d,"")!="crollo"
			if intera: chiuse.append([i,c,fuori])
	var chiusa := []
	if not chiuse.is_empty() and g.randf()<Bal.VAULT_ODDS:
		chiusa = chiuse[g.randi()%chiuse.size()]
		_sigilla(chiusa,g)
	# trappole: al centro di una stanza interna, mai negli ingressi, nei vicoli e nei passaggi coperti
	var posti := stanze.filter(func(s): return s[1].y>0 and s[2] not in ["vicolo","cella"] and not (not chiusa.is_empty() and s[0]==chiusa[0] and s[1]==chiusa[1]))
	for j in g.randi_range(0,1)+int(dati.posti)/45:
		if posti.is_empty(): break
		_trappola(posti.pop_at(g.randi()%posti.size()))
	if not chiusa.is_empty() and g.randf()<0.5: _trappola(chiusa)
	# scorte
	var fatte := 0
	for s in stanze:
		if fatte>=2+int(dati.posti)/25 or not SCORTE.has(s[2]) or g.randf()>Bal.STASH_ODDS: continue
		if not chiusa.is_empty() and s[0]==chiusa[0] and s[1]==chiusa[1]: continue
		var h: Dictionary = gen.homes[s[0]]
		var it := {}
		var tab: Dictionary = SCORTE[s[2]]
		for k in tab:
			if g.randf()<tab[k][0]: it[k]=g.randi_range(tab[k][1],tab[k][2])
		if it.is_empty(): continue
		var tavolo: bool = s[2] in ["mensa","mercato","scuola"]
		var p := Homes.at(s[1])+(Vector3(1.02,0.82 if s[2]!="scuola" else 0.46,0.45) if tavolo else Vector3(-1.18,0.0,-1.22))
		var b: Basis = h.inv.transposed()
		var w: Vector3 = h.pos+b*p
		if tavolo:      # con le traverse i tavoli stanno altrove: se sotto non c'e' il piano, si posa in terra
			if gen.sdf(w-SU*0.14)>0.0 or gen.sdf(w-SU*0.14)<-0.10: w=h.pos+b*(Homes.at(s[1])+Vector3(-1.18,0.0,-1.22))
		if gen.sdf(w+SU*0.3)>-0.08: continue
		var k := {"pos":w,"kind":"stash","tema":s[2],"items":it,"loot":[],"yaw":atan2(b.z.x,b.z.z)+g.randf_range(-0.4,0.4)}
		if s[2]=="scuola" and g.randf()<0.12: k.schema=g.randi()
		gen.caches.append(k)
		fatte+=1

func _sigilla(s: Array,g: RandomNumberGenerator) -> void:
	var h: Dictionary = gen.homes[s[0]]
	var b: Basis = h.inv.transposed()
	var p := Homes.at(s[1])
	var q := Homes.at(s[2])
	var verso := (q-p).normalized()
	var fuori: Vector3 = b*verso
	var mezzo: Vector3 = h.pos+b*((p+q)*0.5)
	# niente casse comuni e niente zombie chiusi dentro
	for i in range(gen.caches.size()-1,int(dati.primo)-1,-1):
		if (h.inv*(gen.caches[i].pos-h.pos)-p).length()<1.7: gen.caches.remove_at(i)
	h.spots = h.spots.filter(func(x): return Vector2(x.x-p.x,x.z-p.z).length()>1.0)
	var v := {"pos":mezzo,"yaw":atan2(fuori.x,fuori.z),"borgo":gen.borghi.size(),"home":s[0],"cella":s[1]}
	# la chiave: in una cassa del villaggio, o addosso al guardiano
	var casse := range(int(dati.primo),gen.caches.size()).filter(func(i): return gen.caches[i].kind=="crate")
	var tane := []
	for i in dati.ali:
		for x: Vector3 in gen.homes[i].spots: tane.append(gen.homes[i].pos+(gen.homes[i].inv as Basis).transposed()*x)
	if not casse.is_empty() and (tane.is_empty() or g.randf()<0.45):
		gen.caches[casse[g.randi()%casse.size()]].items["key"]=1
	elif not tane.is_empty():
		dati.guardiano=tane[g.randi()%tane.size()]
	var it := {"odd_relic":1,"exotic":g.randi_range(1,2),Bal.WEAR_RARE[g.randi()%Bal.WEAR_RARE.size()]:1}
	if g.randf()<0.35: it[Bal.RUNES.keys()[g.randi()%Bal.RUNES.size()]]=1
	var k := {"pos":h.pos+b*(p-verso*1.05),"kind":"crate","vault":gen.vaults.size(),"rich":true,"items":it,"loot":[g.randi_range(1,Bal.LOOT.size()-1),g.randi_range(0,Bal.LOOT.size()-1)],"yaw":v.yaw}
	if g.randf()<0.35: k.schema=g.randi()
	gen.caches.append(k)
	gen.vaults.append(v)

func _trappola(s: Array) -> void:
	var h: Dictionary = gen.homes[s[0]]
	var b: Basis = h.inv.transposed()
	var p := Homes.at(s[1])
	h.spots = h.spots.filter(func(x): return Vector2(x.x-p.x,x.z-p.z).length()>1.0)
	gen.traps.append({"pos":h.pos+b*p,"yaw":atan2(b.z.x,b.z.z),"borgo":gen.borghi.size()})

## Dove si accende il fuoco quando il villaggio e' ripulito: un punto libero e piano della piazza.
func _focolare(d: Dictionary) -> Vector3:
	var o: Vector3 = d.centro
	for r: float in [3.0,2.4,3.8,4.6]:
		if r>d.raggio-1.6: continue
		for i in 12:
			var a := (i*5%12+0.5)*TAU/12.0
			var p: Vector3 = o+(d.base as Basis)*Vector3(cos(a),0,sin(a))*r+SU*0.9
			if gen.sdf(p)>-0.75: continue
			var q: Vector3 = gen.drop(p,3.0)
			if absf(q.y-o.y)<0.35 and gen.sdf(q+SU*1.7)<-0.6: return q
	return Vector3.INF

## Una cassa contro il muro libero di una stanza. RNG a parte: la pianta del villaggio non cambia.
func _cassa(h: Dictionary,p: Vector3,lato: int) -> void:
	var g := RandomNumberGenerator.new()
	g.seed = hash([dati.seed,gen.homes.size(),p])
	var casse: int = dati.get("casse",0)
	if g.randf() > Bal.BORGHI_CASSE or casse >= 1+int(dati.posti)/40: return
	dati.casse = casse+1
	var b: Basis = h.inv.transposed()
	var it := {"piton":g.randi_range(2,4)}
	for k in [["bandage",0.35],["battery",0.35],["ration",0.3]]:
		if g.randf() < k[1]: it[k[0]] = 1
	var d: Vector3 = b*Vector3(-lato,0,0)
	gen.caches.append({"pos":h.pos+b*p,"kind":"crate","items":it,"loot":[g.randi_range(0,Bal.LOOT.size()-1)] if g.randf()<0.6 else [],"yaw":atan2(d.x,d.z)})

func _piazza(o: Vector3,b: Basis,r: float) -> void:
	var h := _nuovo(o,b,1,1)
	h.rect = Rect2(-r,-r,2*r,2*r)
	h.up[Vector2i.ZERO]=1
	h.drop = 3.2
	var k: String = ["statua","masso","panche","spiazzo","focolare"][rng.randi()%5]
	dati.piazza=k
	# Vasi abbandonati, ceste e una mensola improvvisata fuori dalla fascia di passaggio.
	for side in [-1,1]:
		var gruppo := Vector3(side*(r-1.42),0,-r+1.54)
		if gen.homes[dati.ali[0]].nx*M*0.5 > r-1.3:
			gruppo.z = r-1.04
			gruppo.x = side*maxf(r-1.42,6.51) # corsia libera anche nelle piazze piccole
		for i in 5:
			var q := gruppo+Vector3(rng.randf_range(-0.88,0.88),-0.045,rng.randf_range(-0.6,0.6))
			h.soft.append([["jar","basket","stools","caps"][rng.randi()%4],q,FR,rng.randi()])
		_box(h,gruppo+SU*0.24,Vector3(1.35,0.68,0.63))
		h.soft.append(["wares",gruppo+SU*0.58,FR,rng.randi()])
	match k:
		"statua":
			# Idolo geometrico, indipendente dal pacchetto di statue opzionale.
			_box(h,SU*0.19,Vector3(1.95,0.65,1.95))
			_box(h,SU*0.8,Vector3(1.45,0.65,1.45),0.87)
			_box(h,SU*1.94,Vector3(0.9,1.7,0.72),0.75)
			_box(h,SU*3.03,Vector3(0.67,0.63,0.7),0.95)
			for s in [-1,1]:
				_box(h,Vector3(s*0.57,2.18,0.07),Vector3(0.32,1.2,0.47),0.68)
				_box(h,Vector3(s*0.16,3.04,0.362),Vector3(0.10,0.065,0.07),0.18)
		"masso":
			# Pilastro di roccia frammentato.
			for i in 7:
				var y := rng.randf_range(0.42,1.72)
				var u := Vector3(rng.randf_range(-0.65,0.65),y*0.5-0.1,rng.randf_range(-0.65,0.65))
				_box(h,u,Vector3(0.95,y,0.87),rng.randf_range(0.58,0.86))
		"panche","focolare":
			for s in [-1,1]:
				var u: Vector3 = DX*s*1.92
				_box(h,u+SU*0.44,Vector3(0.57,0.16,2.8))
				for z in [-1,1]: _box(h,u+AV*z+SU*0.11,Vector3(0.48,0.55,0.29))
			if k=="focolare":
				_box(h,SU*0.05,Vector3(1.02,0.35,1.02))
				h.soft.append(["fire",SU*0.23,FR,rng.randi()])
		_:
			_box(h,Vector3(0,-0.65,0),Vector3(0.5,0.25,0.5))
	for sign_ in [-1,1]:
		var u := Vector3(sign_*(r-1.6),-0.04,-r+1.6)
		for j in 4: h.soft.append(["caps",u+Vector3(rng.randf_range(-0.45,0.45),0,rng.randf_range(-0.4,0.4)),FR,rng.randi()])
		h.lamps.append(u+SU*0.76)
	if rng.randf()<0.45:
		_fossa(h,o,b,r)
	if rng.randf()<0.56:
		# Lucernario cieco, mai una scorciatoia verso un livello superiore.
		var col := Vector3(2.6,0,2.4)
		var height := rng.randi_range(27,65)
		for j in range(16,height+4,2):
			if gen.bare(o+b*col+SU*j)<3.6: height=j-5; break
		if height>=18:
			dati.luce=height
			_scava(o+b*col,b,Vector3(1.22,0,1.22),5.5,height,0.38)
			h.camino=col+SU*10.6
			Homes._box(h,col+Vector3(-1.86,11.0,-1.86),col+Vector3(1.86,11.21,1.86),0.0)
			for i in range(-3,4):
				_box(h,col+Vector3(i*0.46,10.94,0),Vector3(0.095,0.15,3.12),0.31)
			h.top=11.3
			h.lamps.append(col+SU*9.8)
	_registra(h)

# Nicchia di servizio a lato dell'innesto. Niente scale o forme di collisione nella piazza.
const LUNG := 6.4
const BORDO := 0.2
const FONDO := 3.0
const PIANO := -0.085

func _libero(o: Vector3,b: Basis,r: float,x: float) -> bool:
	# Sonda il diaframma verso altri rami e il letto sotto il pendio.
	for j in range(0,11):
		var y := lerpf(PIANO,-FONDO,clampf((j-BORDO)/LUNG,0.0,1.0))
		for dx: float in [-1.52,0.0,1.52]:
			var q := o+b*Vector3(x+dx,0,r+j)
			if gen.bare(q+SU*(y-1.6))<0.92: return false
			if j>=2 and (gen.bare(q+SU*1.0)<0.55 or gen.bare(q+SU*3.0)<0.55): return false
			if gen.statue_near(q,2.4) or gen.water_at(q+SU*y).x>0.04: return false
			for i in gen.solids_of(gen.cell(q)):
				var delta: Vector3 = (q-gen._sc[i]).abs()
				var sr: Vector3 = gen._sr[i]
				if delta.y<sr.y+4 and Vector2(delta.x,delta.z).length()<maxf(sr.x,sr.z)+1.55: return false
	return true

func _fossa(h: Dictionary,o: Vector3,b: Basis,r: float) -> void:
	var x := 0.0
	for lato: float in [-4.45,4.45]:
		if dati.forma=="loggia": break
		if not dati.vie.is_empty() and (b.x.dot(dati.vie[1].a-o))*lato>0: continue
		if _libero(o,b,r,lato):
			x=lato
			break
	if x!=0.0:
		# Tratto piano all'imbocco e pianerottolo di circa 3 m in fondo.
		var q := Vector3(x,0,r+3.8)
		_scava(o+b*q,b,Vector3(1.95,0,5.9),-FONDO,3.55,0.42)
		gen.scavi.back().discesa = Vector3(BORDO-3.8,LUNG,FONDO+PIANO)
		dati.fossa = true
		dati.pendio = Vector3(x,0,r+BORDO)
		h.pendio = dati.pendio
		h.piano = Vector3(PIANO,-FONDO,LUNG)
		h.rect = h.rect.expand(Vector2(x,r+9.9))
		h.lamps.append(Vector3(x+signf(x)*1.25,-2.36,r+8.45))
	# Anche se il tentativo salta, il sorteggio degli altri elementi resta invariato.
	for j in 16:
		var u := Vector3(x+signf(x)*rng.randf_range(0.94,1.42),-2.95,r+rng.randf_range(6.78,9.08))
		var obj = ["jar","basket","fire","caps"][rng.randi()%4]
		var seme := rng.randi()
		if x!=0.0: h.soft.append([obj,u,FR,seme])

# Un itinerario alternativo non modifica la sequenza dei passaggi obbligati.
# Gli estremi si campionano PRIMA di scavare qualunque stanza del sito.
func _piede(p: Vector3) -> Vector3:
	if gen.sdf(p)>-0.42: return Vector3.INF
	var q: Vector3=gen.drop(p,5.2)
	if p.y-q.y>4.9 or gen.water_at(q).x>0.04 or gen.statue_near(q,1.35): return Vector3.INF
	if gen.sdf(q+SU*1.7)>-0.42 or gen.sdf(q+SU*0.52)>-0.32: return Vector3.INF
	if gen.sdf(q-SU*0.33)<0.0: return Vector3.INF
	return q

func _libera_via(p: Vector3) -> bool:
	if gen.near_opening(p) or gen.statue_near(p+SU,1.75) or gen.water_at(p).x>0.04: return false
	for i in gen.solids_of(gen.cell(p)):
		var delta: Vector3=(p-gen._sc[i]).abs()
		var sr: Vector3=gen._sr[i]
		if delta.y<sr.y+3.3 and Vector2(delta.x,delta.z).length()<maxf(sr.x,sr.z)+1.85: return false
	return true

# Da un bordo della piazza verso un tratto di grotta naturale.
func _tratto(a: Vector3,z: Vector3,alto: bool,camere: int) -> Dictionary:
	var delta:=z-a
	var dy:=delta.y
	delta.y=0
	var l:=delta.length()
	if l<6.0 or l>35.0: return {}
	var b:=Basis.looking_at(-delta,SU)
	var fine:=l-(6.4 if alto else 1.15)
	var piano:=2.8+camere*M if camere>0 else 1.65
	if fine-piano<1.6 or absf(dy)>(fine-piano)*0.46: return {}
	var tr:={"a":a,"z":z,"l":l,"b":b,"p":piano,"fine":fine,"dy":dy,"n":camere}
	for j in range(ceili(l*2.0)+1):
		var d:=minf(j*0.5,l)
		var q:=_lungo(tr,d)
		if not _libera_via(q): return {}
		for x: float in [-0.86,0.0,0.86]:
			var u:=q+b.x*x
			if gen.bare(u-SU*(0.46 if x==0.0 else 0.68))<0.015: return {}
			if d>2.0 and d<l-(9.0 if alto else 6.5) and gen.bare(u+SU*1.4)<-0.42: return {}
	return tr

func _lungo(t: Dictionary,d: float) -> Vector3:
	return t.a+t.b.z*d+SU*t.dy*clampf((d-t.p)/(t.fine-t.p),0.0,1.0)

func _anello(s: Array,o: Vector3,b: Basis,r: float,port: Vector3,piccolo: bool) -> Array:
	var candidati:=[]
	if s[0]=="tunnel":
		var l: Dictionary=gen.links[s[1].x]
		# Rimani sullo stesso tratto camminabile. Mai oltre pozzi, salti o pareti verticali.
		var pts: PackedVector3Array=l.pts
		for verso: int in [-1,1]:
			var idx: int=s[1].y
			for k in 2:
				var p:=pts[idx]
				idx+=verso
				var diff:=pts[idx]-p
				if diff.length()<1 or absf(diff.normalized().y)>0.20: break
				for f: float in [0.86,0.67]:
					if k==1 and f>0.7: continue
					candidati.append(p+diff*f)
	else:
		for x: float in [9.5,-9.5,7.5,-7.5]:
			for dz: float in [1.5,3.8,5.8]:
				candidati.append(port+b*Vector3(x,1.55,dz))
	for p: Vector3 in candidati:
		var q:=_piede(p)
		if not q.is_finite() or absf(q.y-port.y)>2.25: continue
		var loc:=b.transposed()*(q-port)
		if absf(loc.x)<6.0 or absf(loc.x)>17.5 or loc.z< -1.6: continue
		var lato:=signf(loc.x)
		var a:=o+b*Vector3(lato*(1.55 if piccolo else 3.95),0.0,0.15 if piccolo else r-2.55)
		var tr:={}
		for n in ([1] if piccolo else [2,1]):
			tr=_tratto(a,q,false,n)
			if not tr.is_empty(): break
		if tr.is_empty(): continue
		# Una porta esterna non deve intersecare il fronte delle case o il passaggio originario.
		var via1:=_tratto(o+b.z*(0.15 if piccolo else r-2.55),port,false,0)
		if via1.is_empty(): continue
		return [via1,tr]
	return []

func _quota(s: Array,o: Vector3,b: Basis,r: float,port: Vector3) -> Array:
	var dislivello:=clampf(s[4]*0.32,4.8,6.6)
	var alto:=o+SU*dislivello
	# La piazza resta nella roccia sopra la quota della Hall. Il pavimento naturale resta sotto.
	for x in [-r,0.0,r]:
		for z in [-r,0.0,r]:
			var q: Vector3=alto+b*Vector3(x,0,z)
			for y: float in [-1.4,1.5,5.0,9.0]:
				if gen.bare(q+SU*y)<1.9 or not _libera_via(q+SU*y): return []
	# Un affaccio aperto, visibile dall'interno della Hall.
	var vista:=Vector3.INF
	for j in range(1,10):
		var q:=port+SU*dislivello+b.z*j
		if gen.bare(q+SU*1.65)<-1.0:
			vista=q
			break
	if not vista.is_finite(): return []
	# Trova la parete alla quota degli archi, non al piede della parete.
	var incastro:=Vector3.INF
	for j in range(0,20):
		var q:=vista-b.z*j
		if (q-o).dot(b.z)-r<12.15: break
		if gen.bare(q+SU*1.35)>0.42 and gen.bare(q-SU*0.55)>0.24:
			incastro=q
			break
	if not incastro.is_finite(): return []
	vista=incastro
	for z in range(-20,ceili((vista-port).dot(b.z))+1,2):
		for x: float in [-2.4,0.0,2.4]:
			var q:=port+b*Vector3(x,dislivello,z)
			if not _libera_via(q): return []
			if z< -13 and gen.bare(q-SU)<0.15: return []
	var vie:=[]
	for lato: float in [-1,1]:
		var trovata:={}
		for x: float in [6.1,7.6,5.45,9.0]:
			for z: float in [0.0,1.8,3.8,5.8,7.8,9.8,-1.7,-3.3]:
				var p:=_piede(port+b*Vector3(x*lato,1.7,z))
				if not p.is_finite() or absf(p.y-port.y)>1.05: continue
				var a:=alto+b*Vector3(4.65*lato,0,r-2.55)
				trovata=_tratto(a,p,true,0)
				if not trovata.is_empty(): break
			if not trovata.is_empty(): break
		if not trovata.is_empty(): vie.append(trovata)
	if vie.is_empty(): return []
	return [alto,vie,vista]

# Suolo continuo a partire dalle quote dei due innesti. Il terreno crea anche il collider.
func _galleria(t: Dictionary) -> void:
	var l: float=t.l
	var b: Basis=t.b
	var a: Vector3=t.a
	var y0:=minf(0,t.dy)+PIANO
	var y1:=maxf(0,t.dy)+3.6
	_scava(a+b.z*l*0.5,b,Vector3(1.95,0,l*0.5+1.35),y0,y1,0.38)
	var cut: Dictionary=gen.scavi.back()
	cut.via=Vector4(t.p-l*0.5,t.fine-t.p,maxf(0,-t.dy),t.dy)
	if t.n>0:
		_scava(a+b.z*(2.25+t.n*M*0.5),b,Vector3(2.42,0,t.n*M*0.5+0.65),PIANO,3.4,0.2)
	# Memorizza la fascia da proteggere nella stessa griglia spaziale della roccia.
	var bb:=AABB(a,Vector3.ZERO).expand(t.z).grow(4.9)
	gen.corsie.append(t)
	gen._insert(gen._ci,gen.corsie.size()-1,bb)

func _passanti(t: Dictionary) -> void:
	var b: Basis=t.b
	var n: int=t.n
	var h:=_nuovo(t.a+b.z*(2.25+n*M),b,1,n)
	h.rect=Rect2(-2.15,-n*M,4.3,n*M)
	h.transito=true
	h.drop=0.44
	h.top=3.0
	for j in n: h.up[Vector2i(0,j)]=1
	for j in n:
		var c:=Vector2i(0,j)
		var p:=Homes.at(c)
		var k: String=["mercato","mensa","ignota","scuola"][(dati.seed+j)%4]
		h.stanze[c]=k
		_box(h,p-SU*0.23,Vector3(4.02,0.46,M),0.84)
		_box(h,p+SU*2.92,Vector3(4.0,0.32,M),0.9)
		for lato: float in [-1.0,1.0]:
			_box(h,p+DX*lato*1.84+SU*1.38,Vector3(0.32,2.76,M),0.8)
		for faccia: int in ([1,-1] if j==n-1 else [1]):
			var q:=p+AV*faccia*M*0.5
			for lato: float in [-1.0,1.0]:
				_box(h,q+DX*lato*1.47+SU*1.24,Vector3(0.94,2.48,0.34),0.7)
			_box(h,q+SU*2.6,Vector3(3.9,0.44,0.34),0.83)
			h.soft.append(["arch",q+SU*2.38,FR,1.0])
		_arreda(h,p,k)
		h.lamps.append(p+Vector3(-1.22,1.55,0))
		h.passaggi.append([c,c+FR])
		if j==n-1: h.passaggi.append([c,c-FR])
	# Smusso fisico tra i pavimenti, affondato sotto il suolo della grotta.
	h.doors.append([Vector3.ZERO,AV,1,2.0])
	h.doors.append([-AV*n*M,-AV,1,2.0])
	_registra(h)
	dati.transiti.append(dati.ali.back())

func _loggia(o: Vector3,b: Basis,r: float) -> void:
	var fine: Vector3=dati.vista
	var l: float=(fine-o).dot(b.z)-r
	_scava(o+b.z*(r+l*0.5),b,Vector3(2.2,0,l*0.5+1.05),PIANO,3.85,0.25)
	_scava(fine-b.z*3.1,b,Vector3(3.68,0,5.25),PIANO,4.15,0.36)
	var h:=_nuovo(fine,b,2,2)
	h.rect=Rect2(-3.45,-l-0.35,6.9,l+0.65)
	h.up[Vector2i.ZERO]=1
	h.belvedere=true
	h.drop=0.52
	h.top=3.84
	# Un solo pavimento per ciascun tratto tra soglia, stanze e affaccio.
	var lunghezza:=minf(6.6,l-9.05)
	if l>15.65: _box(h,Vector3(0,-0.23,-6.6-(l-15.65)*0.5),Vector3(3.95,0.46,l-15.65),0.7)
	_box(h,Vector3(0,-0.24,-lunghezza*0.5),Vector3(6.76,0.48,lunghezza),0.74)
	_box(h,Vector3(0,3.46,-3.3),Vector3(6.8,0.39,6.72),0.78)
	_box(h,Vector3(0,0.42,-0.14),Vector3(6.76,0.84,0.29),0.86)
	for x: float in [-2.12,0,2.12]:
		h.soft.append(["arch",Vector3(x,3.265,-0.22),FR,0.90])
	for side: int in [-1,1]:
		_box(h,Vector3(3.21*side,0.47,-3.3),Vector3(0.32,0.94,6.6))
		for z: float in [-0.28,-3.24,-6.23]:
			_box(h,Vector3(side*3.15,1.69,z),Vector3(0.49,3.38,0.5))
		_box(h,Vector3(side*1.1,1.69,-0.28),Vector3(0.37,3.38,0.5))
		h.lamps.append(Vector3(side*1.62,1.47,-0.65))
		h.soft.append(["caps",Vector3(side*1.63,0.86,-0.15),FR,rng.randi()])
		h.soft.append(["jar",Vector3(side*2.46,0.03,-1.5),FR,rng.randi()])
	h.lamps.append(Vector3(0,1.92,-5.7))
	_registra(h)
	# Protegge il passaggio coperto anche da stalattiti e sassi di superficie.
	var via:={"a":o+b.z*r,"b":b,"l":l,"p":0.0,"fine":l,"dy":0.0}
	gen.corsie.append(via)
	gen._insert(gen._ci,gen.corsie.size()-1,AABB(via.a,Vector3.ZERO).expand(fine).grow(4.9))
	_passanti({"a":o+b.z*r,"b":b,"n":2})
