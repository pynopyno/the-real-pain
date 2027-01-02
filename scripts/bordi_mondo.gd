extends CaveWorld
## Adattatore opzionale a CaveWorld 0.63. Impostare i valori prima di start().
## Tutti i dati dei worker sono separati dai nodi e dalle risorse del renderer.
const Beds=preload("res://scripts/bordi.gd")
const Library3D=preload("res://scripts/bordi_forme.gd")
const Wells=preload("res://scripts/bordi_pozzi.gd")
const Inside=preload("res://scripts/bordi_interni_v3.gd")
const Creeks=preload("res://scripts/bordi_insenature.gd")
const Accumulo=preload("res://scripts/colata.gd")
const Oggetti=preload("res://scripts/colata_forme.gd")
@export_range(0.,1.5,.05) var accumulo:=.65
@export_range(0.,1.5,.05) var ferraglia:=.7
@export_range(0.,1.5,.05) var densita:=1.15
@export_range(0.,1.5,.05) var vegetazione:=1.28
@export_range(0.,1.5,.05) var rottami:=.65
@export_range(0.,1.5,.05) var discariche:=.55
@export_range(0.,1.5,.05) var interni:=1.0
@export_range(0.,1.5,.05) var usura:=1.0
@export_range(0.,1.,.05) var detriti_interni:=1.0
@export_range(0.,1.5,.05) var pendenti:=1.30
@export var minuta:=true
var _banks:={}
var _local:={}
var _field:Beds
var _bank:Library3D
var _patina:ShaderMaterial
var _plans:={}
var _live:={}
var _next:=0.
var murales:={}                 # piano di Murales per questa caverna, quando e' pronto
var _dipinti:={}                # blocco -> true, se ha gia' i suoi disegni
var _carico:={}                 # immagini in arrivo

func start(g:CaveGen,at:Vector3) -> void:
	var misura:=densita*(.5 if quality==0 else 1.)      # grafica bassa: meta' roba e niente ombre
	var field:Beds
	if misura>0. and accumulo>0.:
		if not (_bank is Oggetti):_bank=Oggetti.new()
		var banca:=_bank as Oggetti
		banca.carico=accumulo
		var deposito:=Accumulo.new(g,misura,vegetazione,rottami,discariche)
		deposito.carico=accumulo
		deposito.ferro=ferraglia
		deposito.ingombri=banca.bounds
		deposito.budget=[75,156,Accumulo.BUDGET][clampi(quality,0,2)]
		field=deposito
	elif misura>0.:
		if _bank is Oggetti:_bank=null
		field=Beds.new(g,misura,vegetazione,rottami,discariche)
	if field:field.hanging=minf(1.5,pendenti*minf(1.,misura))
	_mx.lock()
	_field=field
	_mx.unlock()
	if field!=null:
		if _bank==null:_bank=Library3D.new()
		_patina=_bank.damp(rock_mat,minf(1.08,field.verde*field.densita))
	else:
		_patina=rock_mat
	murales={}
	_dipinti={}
	_carico={}
	var si:=Murales.ci_sono()
	if si:
		if _patina==rock_mat:_patina=rock_mat.duplicate()
		si=Murales.innesta(_patina)
	super.start(g,at)
	if si:_tasks.append(WorkerThreadPool.add_task(func():_dipingi.call_deferred(Murales.piano(g),g)))      # dopo: start svuota la coda

func _dipingi(p:Dictionary,g:CaveGen) -> void:
	if g==gen:murales=p

## Un blocco per volta, quando le sue immagini sono arrivate da un altro filo.
func _pitture() -> void:
	if murales.is_empty():return
	for k:Vector3i in _dipinti.keys():
		if not chunks.get(k):_dipinti.erase(k)
	for k:Vector3i in chunks:
		if _dipinti.has(k) or not chunks[k] or not murales.blocchi.has(k):continue
		var opere:Array=murales.blocchi[k].map(func(i):return murales.opere[i])
		var pronte:=true
		for o in opere:
			var f:=Murales.percorso(o)
			if _carico.get(f) is Texture2D or not _carico.has(f) and ResourceLoader.has_cached(f):continue
			if not _carico.has(f):
				ResourceLoader.load_threaded_request(f)
				_carico[f]=true
			if ResourceLoader.load_threaded_get_status(f)==ResourceLoader.THREAD_LOAD_LOADED:_carico[f]=ResourceLoader.load_threaded_get(f)
			else:pronte=false
		if not pronte:continue
		var root:Node3D=chunks[k]
		var surface:=root.get_child(0) as MeshInstance3D
		if surface:surface.material_override=Murales.materiale(_patina,opere)
		for o in opere:_carico.erase(Murales.percorso(o))
		_dipinti[k]=true
		return

func clear() -> void:
	_banks.clear()
	_local.clear()
	_plans.clear()
	_live.clear()
	super.clear()

func _work(g:CaveGen,k:Vector3i,id:int) -> void:
	# La coda e il controllo della generazione sono quelli di CaveWorld.
	_mx.lock()
	var field:=_field
	_mx.unlock()
	var r:=CaveWorld.build(g,k)
	r.id=id
	r.key=k
	if field!=null and not r.empty:
		r.dettagli=field.scatter(g,k,r)
		r.pozzi=Wells.scatter(g,k,r,field.hanging)
		# La coda di caricamento usa solo i riferimenti di questa generazione.
		# Un reset avvenuto nel frattempo rende il risultato obsoleto.
	_mx.lock()
	_done.append(r)
	_mx.unlock()

func _attach(r:Dictionary) -> void:
	super._attach(r)
	if r.empty or not r.has("dettagli"):return
	var root:Node3D=chunks[r.key]
	var surface:=root.get_child(0) as MeshInstance3D
	if surface and surface.material_override==rock_mat:surface.material_override=_patina
	if not r.pozzi.is_empty():Wells.mount(root,r.pozzi)
	if not r.dettagli.is_empty():_plans[r.key]=r.dettagli

func _housed(i:int,drawn:Array,me:int) -> void:
	super._housed(i,drawn,me)
	if me!=_gen_id or _field==null or gen==null or not homes.get(i):return
	if interni<=0. or gen.homes[i].has("style") or gen.homes[i].get("up",{}).is_empty():return
	var g:=gen
	var uid:int=homes[i].get_instance_id()
	var quanto:=interni*minf(1.,_field.densita)
	var detriti:=detriti_interni
	_tasks.append(WorkerThreadPool.add_task(func(): _arredata.call_deferred(i,Inside.prepara(g,i,quanto,detriti),me,uid)))

func _arredata(i:int,dati:Array,me:int,uid:int) -> void:
	if me!=_gen_id or dati.is_empty() or not homes.get(i):return
	if homes[i].get_instance_id()==uid:Inside.mount(homes[i],dati,usura)

func _coved(i:int,arr:Array,me:int) -> void:
	super._coved(i,arr,me)
	if me!=_gen_id or _field==null or gen==null or not coves.get(i):return
	var c:Dictionary=gen.coves[i]
	if c.crack:return
	for node in coves[i].get_children():
		if node is MeshInstance3D and node.material_override==rock_mat:node.material_override=_patina
	_banks[i]=Creeks.index_floor(c,arr)

func _nearby() -> void:
	var cam:=get_viewport().get_camera_3d()
	var eye:=cam.global_position if cam else focus
	var want:={}
	var todo:=[]
	for i:int in _banks:
		var c:Dictionary=gen.coves[i]
		if not c.box.grow(16.).has_point(eye):continue
		for j:int in _banks[i]:
			var start:=j*Creeks.BLOCK
			var end:=mini(start+Creeks.BLOCK,c.pts.size()-1)
			var center:=Geometry3D.get_closest_point_to_segment(eye,c.pts[start],c.pts[end])
			var d2:=eye.distance_squared_to(center)
			if d2>256.:continue
			for detail in 2:
				var k:=Vector3i(i,j,detail)
				var limit:=13.0 if detail==0 else 6.0
				if detail and (not minuta or quality<2):continue
				if d2>pow(limit+(1.6 if _local.has(k) else 0.),2.):continue
				want[k]=true
				if not _local.has(k):todo.append([d2+detail*2.,k])
	for k:Vector3i in _local.keys():
		if want.has(k):continue
		if is_instance_valid(_local[k]):_local[k].queue_free()
		_local.erase(k)
	if todo.is_empty():return
	todo.sort_custom(func(a,b):return a[0]<b[0])
	# Mai più di un nuovo lotto per aggiornamento, neanche dopo un teletrasporto.
	var key_:Vector3i=todo[0][1]
	var part:=Creeks.make_bin(gen.coves[key_.x],key_.y,_banks[key_.x][key_.y],_field.densita,_field.verde,key_.z!=0)
	if part:coves[key_.x].add_child(part)
	_local[key_]=part

func _scan() -> void:
	super._scan()
	for i in _banks.keys():
		if not coves.get(i):_banks.erase(i)
	# Il genitore rimuove i blocchi in _scan, anche durante un teletrasporto.
	# Elimina i riferimenti nello stesso fotogramma, senza attendere _next.
	for k in _plans.keys():
		if not chunks.get(k):
			_plans.erase(k)
			_live.erase(k)

func _process(delta:float) -> void:
	super._process(delta)
	if gen==null:return
	_next-=delta
	if _next>0.:return
	_next=.09
	_pitture()
	if _field==null:return
	_nearby()
	var queue:=[]
	for k:Vector3i in _plans.keys():
		var distance:=focus.distance_to(Vector3(k)*CaveGen.CELL+Vector3.ONE*8.)
		if _live.has(k):
			if distance>49.:
				if is_instance_valid(_live[k]):_live[k].queue_free()
				_live.erase(k)
		elif distance<44.:queue.append([distance,k])
	queue.sort_custom(func(a,b):return a[0]<b[0])
	for j in mini(3,queue.size()):
		var k:Vector3i=queue[j][1]
		_live[k]=_bank.mount(chunks[k],_plans[k],quality>0)
