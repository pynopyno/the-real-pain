extends Node3D
const World=preload("res://scripts/bordi_mondo.gd")
const Current=preload("res://scripts/bordi_interni_v3.gd")
var w:=World.new()
var cam:=Camera3D.new()
var seed_test:=1031

func visit(center:Vector3) -> bool:
	cam.position=center
	w.focus=center
	var deadline:=Time.get_ticks_msec()+15000
	var tick:=0
	while Time.get_ticks_msec()<deadline:
		tick+=1
		await get_tree().process_frame
		if tick>24 and w.area_loaded(center) and w._live.size()>=4:
			print("Visit ",center," tick ",tick," count ",w._live.size())
			return true
	print("Timeout ",center," active ",w._live.size()," ready ",w.area_loaded(center)," plan ",w._plans.size()," chunks ",w.chunks.size()," workers ",w._tasks.size()," pending ",w._pending.size()," queue ",w._done.size())
	return false

func validate() -> bool:
	for k in w._live:
		var layer:Node3D=w._live[k]
		if not is_instance_valid(layer) or not w.chunks.get(k) or layer.get_parent()!=w.chunks[k]:
			print("Bad parent ",k)
			return false
		for child in layer.get_children():
			if not child is MultiMeshInstance3D:return false
	return true

func fail(reason:String) -> void:
	push_error(reason)
	get_tree().quit(1)

func _ready() -> void:
	add_child(cam)
	add_child(w)
	var g:=CaveGen.new(seed_test,1,.25)
	var spots:=[]
	for link in g.links:
		if link.pts.size()<4 or not link.safe:continue
		var a:Vector3=link.pts[link.pts.size()/2]
		if not spots.is_empty() and a.distance_to(spots[0])<210.:continue
		spots.append(a)
		if spots.size()==2:break
	if spots.size()<2:
		fail("Servono due gallerie lontane.")
		return
	w.start(g,spots[0])
	if not await visit(spots[0]) or not validate():
		fail("Primo caricamento")
		return
	var before:={}
	var refs:=[]
	for k in w._live:
		refs.append(weakref(w._live[k]))
		before[k]=hash(w._plans[k])
	if not await visit(spots[1]) or not validate():
		fail("Trasferimento")
		return
	for ref in refs:
		if ref.get_ref()!=null:
			fail("Dettaglio non scaricato")
			return
	var far_count:=w._live.size()
	if not await visit(spots[0]) or not validate():
		fail("Rientro")
		return
	var matched:=0
	for k in before:
		if w._plans.has(k):
			if hash(w._plans[k])!=before[k]:
				fail("Posizioni non ripetibili")
				return
			matched+=1
	if matched<1:
		fail("Nessuna zona in comune")
		return
	print("STREAM seed=",seed_test," A=",before.size()," B=",far_count," distanza=",spots[0].distance_to(spots[1])," ritorno=",matched)
	w.quality=2
	var ci:=-1
	for i in g.coves.size():
		if not g.coves[i].crack and g.coves[i].pts.size()>6:
			ci=i
			break
	if ci<0:
		fail("Nessuna insenatura aperta nel seed di prova")
		return
	cam.position=g.coves[ci].pts[4]+Vector3.UP*.38
	w.focus=cam.position
	var until:=Time.get_ticks_msec()+15000
	var ok:=false
	while Time.get_ticks_msec()<until:
		await get_tree().process_frame
		for k:Vector3i in w._local:
			if k.x==ci and k.z==1 and w._local[k] and w._local[k].get_parent()==w.coves.get(ci):ok=true
		if ok:break
	if not ok:
		fail("Dettaglio fine assente nella cavità")
		return
	w.quality=1
	for tick in 14:await get_tree().process_frame
	for k:Vector3i in w._local:
		if k.z==1:
			fail("Dettagli minuti rimasti a qualità media")
			return
	if w._local.is_empty():
		fail("Strato di base assente a qualità media")
		return
	w.quality=2
	cam.position=spots[1]
	w.focus=cam.position
	for tick in 20:await get_tree().process_frame
	for k:Vector3i in w._local:
		if k.x==ci:
			fail("Dettagli non rimossi con la distanza")
			return
	print("COVE OK, LOD e scaricamento OK")
	var village:=-1
	for i in g.homes.size():
		if g.homes[i].get("stanze",{}).values().has("casa"):
			village=i
			break
	if village<0:
		for i in g.homes.size():
			if not g.homes[i].get("stanze",{}).is_empty():
				village=i
				break
	if village<0:
		fail("Nessuna ala")
		return
	var h:Dictionary=g.homes[village]
	w.focus=h.pos
	cam.position=h.pos
	var stop_at:=Time.get_ticks_msec()+15000
	var attached:MeshInstance3D
	while Time.get_ticks_msec()<stop_at:
		await get_tree().process_frame
		if not w.homes.get(village):continue
		attached=w.homes[village].get_node_or_null("BordiInterni")
		if attached:break
	if not attached or not attached.mesh or attached.mesh.get_surface_count()!=1:
		fail("Caricamento asincrono interni non riuscito")
		return
	var collisioni:=0
	for obj in w.homes[village].get_children():
		if obj is CollisionShape3D:collisioni+=1
	var expected:int=h.boxes.filter(func(x):return not x[3]).size()+h.doors.size()
	if collisioni!=expected:
		fail("Collisori modificati")
		return
	var test_geom:=Current.build(g.seed_v,h,1.)
	if test_geom.is_empty() or hash(test_geom[0][0])!=hash(attached.mesh.surface_get_arrays(0)[0]):
		fail("Shader o maglia diversi dal risultato atteso")
		return
	print("WING OK index ",village," colliders ",collisioni," vertices ",test_geom[0][0].size())
	var single:=0
	for house:Dictionary in g.homes:
		if house.has("stanze") or house.has("style") or not house.has("up"):continue
		var details:=Current.build(g.seed_v,house,1.)
		if details.is_empty():continue
		if hash(details)!=hash(Current.build(g.seed_v,house,1.)):
			fail("Dettagli della casa non ripetibili")
			return
		single+=1
		if single>=4:break
	print("Case isolate verificate ",single)
	var old_ref:WeakRef=weakref(attached)
	w.densita=0.
	w.start(g,spots[0])
	var deadline:=Time.get_ticks_msec()+15000
	while Time.get_ticks_msec()<deadline and not w.area_loaded(spots[0]):
		await get_tree().process_frame
	for i in 30:await get_tree().process_frame
	if old_ref.get_ref()!=null or not w.area_loaded(spots[0]) or not w._plans.is_empty() or not w._live.is_empty() or not w._local.is_empty() or not w._banks.is_empty() or w._patina!=w.rock_mat:
		fail("Disattivazione")
		return
	print("ZERO OK")
	get_tree().quit()
