extends Node
# Godot --headless --path ... --scene res://tests/colata_verifica.tscn
const Beds=preload("res://scripts/bordi.gd")
const V4=preload("res://scripts/colata.gd")
const Bank=preload("res://scripts/colata_forme.gd")
var counts:={}
var bad:=0
var peak:=0
var tall:=0.
var piles:=0
var hang:=0
var blocks:=0
var time:=0
var all_points:=0

func check(ok:bool,reason:String)->void:
	if ok:return
	if bad<4:push_error(reason)
	bad+=1

func _ready()->void:
	var w:=CaveWorld.new()
	add_child(w)
	w.set_process(false)
	var lib:=Bank.new()
	check(lib.bounds.size()==27,"Numero prototipi")
	for seed_v in [1001,1031]:
		var g:=CaveGen.new(seed_v,1,.20,Vector4i(100,100,20,100),-1,Vector3i(1,0,0),0)
		w.gen=g
		var b:=Beds.new(g,1.15,1.28,.65,.55)
		var d:=V4.new(g,1.15,1.28,.65,.55)
		d.ingombri=lib.bounds
		var used:={}
		for i in [0,1,2,6]:
			var pts:PackedVector3Array=g.links[i].pts
			var k0:=CaveGen.cell(pts[pts.size()/2])
			for x in range(-1,2):
				for y in range(-1,2):
					for z in range(-1,2):
						var k:=k0+Vector3i(x,y,z)
						if used.has(k) or not g.has_cell(k):continue
						used[k]=true
						var r:=CaveWorld.build(g,k)
						if r.empty:continue
						var shape:ConcavePolygonShape3D=r.shape
						var hsh:=hash(shape.get_faces())
						var interaction:=hash(r.digs)
						var old:=b.scatter(g,k,r)
						d.carico=0.
						check(hash(d.scatter(g,k,r))==hash(old),"Zero non identico")
						d.carico=1.
						var begin:=Time.get_ticks_usec()
						var ex:=d.strato(g,k,r,old,true)
						time+=Time.get_ticks_usec()-begin
						blocks+=1
						if ex.is_empty():continue
						check(hash(ex)==hash(d.strato(g,k,r,old)),"Non ripetibile "+str(k))
						check(not ex.mucchi.size() or not old.is_empty(),"Mucchio senza sorgenti")
						check(ex.massimo<=2.2501,"Altezza")
						check(ex.n<=d.budget,"Budget")
						check(r.shape==shape and hash(shape.get_faces())==hsh,"Collisioni")
						check(hash(r.digs)==interaction,"Loot alterato")
						tall=maxf(tall,ex.massimo)
						peak=maxi(peak,ex.n)
						piles+=ex.mucchi.size()
						hang+=ex.appesi.size()
						var root_bin:=Node3D.new()
						var layer:=lib.mount(root_bin,ex.groups)
						if layer:
							for child in layer.get_children():
								check(child is MultiMeshInstance3D and child.get_child_count()==0,"Nodo estraneo")
						root_bin.free()
						for id in ex.groups:
							var buffer:PackedFloat32Array=ex.groups[id]
							counts[id]=counts.get(id,0)+buffer.size()/16
							for j in range(0,buffer.size(),16):
								all_points+=1
								var q:=Vector3(k)*16.+Vector3(buffer[j+3],buffer[j+7],buffer[j+11])
								check(q.is_finite(),"Coordinate")
								for pair in b.piste.get(k,[]):
									var axis:=Geometry3D.get_closest_point_to_segment(q,pair[0],pair[1])
									check(absf(q.y-axis.y)>=3. or Vector2(axis.x-q.x,axis.z-q.z).length()>=1.1,"Posa sulla pista "+str(id))
								for t in b.cose.get(k,[]):
									check(q.distance_to(t[0])>=t[1],"Posa su un punto di interesse "+str(id))
	check(piles>0 and hang>0 and all_points>0,"Nessun deposito")
	print("BLOCKS ",blocks," POSES ",all_points," PILES ",piles," HANG ",hang," MAX ",peak," TOP ",tall," MEAN_MS ",time*.001/maxi(1,blocks)," ERRORS ",bad)
	print("MODELS ",counts)
	w.free()
	get_tree().quit(1 if bad else 0)
