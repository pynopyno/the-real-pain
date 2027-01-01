extends Node3D
## Finestra mobile. Ogni CaveWorld mantiene superfici e corpi propri, senza
## svuotare né cambiare generatore mentre sono in volo richieste dei worker.
const Tratto = preload("res://scripts/abisso/tratto.gd")
const H := Tratto.H
var seme: int
var origine := 0
var zone := {}
var cambi := 0
var picco := 0

class Zona extends CaveWorld:
	var numero: int
	var punti: Array[Node3D]=[]
	func _visibility() -> void:
		# La camera globale non appartiene necessariamente alla stessa zona.
		# Per la demo si vede fino al limite della nebbia sul piccolo insieme residente.
		for k in chunks:
			var n: Node3D=chunks[k]
			if n and not n.visible: n.visible=true
		for n in punti:
			n.visible=n.position.distance_squared_to(focus)<70.*70.
	func _scan() -> void:
		if focus.y>42. or focus.y< -Tratto.H-42.:
			if not chunks.is_empty() or not _pending.is_empty(): clear()
			return
		super()
	func _attach(r: Dictionary) -> void:
		# In questa demo gli scavi non sono interattivi. Niente ID del gioco.
		if not r.empty: r.digs=[]
		super(r)
	func avvia(g: Tratto,centro: Vector3):
		numero=g.indice
		start(g,centro)
		for r in g.rifugi:
			var base := Node3D.new()
			base.position=r.pos-Vector3.UP*Tratto.PAV
			add_child(base)
			punti.append(base)
			var d: Vector3=r.dir
			var palo := d*3.1
			var lampada := Magic.glow(Hud.MINT.darkened(.35),.7)
			var ferro := ViewModel.mat(Color(.19,.25,.24),.73)
			ViewModel.part(base,ViewModel.cyl(.11,.18,2.4),ferro,palo+Vector3.UP*1.2)
			for j in 3:
				ViewModel.part(base,ViewModel.cyl(.16,.16,.12),lampada,palo+Vector3.UP*(1.7+j*.25))
			_luce(base,palo+Vector3.UP*2.,Hud.MINT)
			var segnale := Node3D.new()
			segnale.position=g.drop(r.imbocco,8.)
			add_child(segnale)
			punti.append(segnale)
			var verso: Vector3=(r.pos-r.imbocco).normalized()
			for j in 4:
				var p: Vector3=segnale.position+verso*(j*1.6+1.)
				ViewModel.part(segnale,ViewModel.cyl(.13,.15,.22),lampada,g.drop(p+Vector3.UP*1.55,5.)-segnale.position+Vector3.UP*.15)
		for m in g.mercanti:
			var banco := Node3D.new()
			banco.position=g.drop(m.pos,8.)
			banco.rotation.y=atan2(-m.dir.x,-m.dir.z)
			add_child(banco)
			punti.append(banco)
			var uomo := Body.make(Bottega.KIN,Bottega.CLOTH)
			uomo.breathe=true
			banco.add_child(uomo)
			var legno := ViewModel.mat(Color(.25,.145,.09),.88)
			ViewModel.part(banco,ViewModel.box(Vector3(1.7,.74,.62)),legno,Vector3(0,.37,-.92))
			ViewModel.part(banco,ViewModel.cyl(.09,.13,.23),Magic.glow(Magic.WARM,1.3),Vector3(-.5,.85,-.91))
			_luce(banco,Vector3(-.48,1.4,-1.15),Color(1.,.58,.27))
	func _luce(n: Node3D,p: Vector3,c: Color):
		var l := OmniLight3D.new()
		l.position=p
		l.light_color=c
		l.omni_range=10.
		l.light_energy=2.
		n.add_child(l)

func inizia(s: int,i: int,p: Vector3) -> void:
	for z in zone.values():
		remove_child(z)
		z.queue_free()
	zone.clear()
	seme=s
	origine=i
	_aggiorna(p)

func _aggiorna(p: Vector3):
	for k: int in zone.keys():
		if absi(k-origine)<=1: continue
		var zona: Zona=zone[k]
		zone.erase(k)
		remove_child(zona)
		zona.queue_free()
	for k in range(maxi(0,origine-1),origine+2):
		var offset := Vector3.DOWN*((k-origine)*H)
		if not zone.has(k):
			var z := Zona.new()
			z.position=offset
			add_child(z)
			z.avvia(Tratto.new(seme,k),p-offset)
			zone[k]=z
		var attiva: Zona=zone[k]
		attiva.position=offset
		attiva.focus=p-offset
	picco=maxi(picco,zone.size())

func segui(corpo: CharacterBody3D) -> void:
	var p := corpo.position
	var delta := 0
	# Isteresi di 5 m per non riassegnare le zone ad ogni passo sul bordo.
	if p.y< -H-5.: delta=1
	elif p.y>5. and origine>0: delta=-1
	if delta!=0:
		origine+=delta
		p.y+=delta*H
		corpo.position=p
		corpo.reset_physics_interpolation()
		cambi+=1
	_aggiorna(p)

func pronto(p: Vector3) -> bool:
	for o: Vector3 in [Vector3.ZERO,Vector3.DOWN*3.,Vector3.UP*2.,Vector3.RIGHT*1.8,Vector3.LEFT*1.8,Vector3.BACK*1.8,Vector3.FORWARD*1.8]:
		var q := p+o
		var k := maxi(0,origine+floori(-q.y/H))
		if not zone.has(k): return false
		var z: Zona=zone[k]
		var loc := q-z.position
		var cella := CaveGen.cell(loc)
		# Y=0 appartiene al pezzo superiore, salvo il primo bivacco.
		if cella.y==0 and k>0:
			if not zone.has(k-1): return false
			z=zone[k-1]
			cella=CaveGen.cell(q-z.position)
		if not z.gen.has_cell(cella) or not z.chunks.has(cella): return false
	return true

func quota(p: Vector3) -> int:
	return maxi(0,origine*H-roundi(p.y))

func protetto(p: Vector3) -> bool:
	for z in zone.values():
		if z.gen.sicuro(p-z.position): return true
	return false

func ammesso(a: Vector3,b: Vector3,raggio:=.5) -> bool:
	for z in zone.values():
		if not z.gen.ammesso(a-z.position,b-z.position,raggio): return false
	return true

func vicino(p: Vector3,tipologia: String,d: float) -> Dictionary:
	for z in zone.values():
		for q in z.gen.get(tipologia):
			if p.distance_to(q.pos+z.position)<d: return q
	return {}
