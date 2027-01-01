extends Node
## Seleziona un pozzo naturale di CaveGen e verifica i due sensi, senza scorciatoie.
var main
var dev
var failed:=0
func check(cond:bool,msg:String)->void:
	if not cond:failed+=1
	print("OK " if cond else "FAIL ",msg)
func _ready():
	var walk:=Raiders.new()
	var n:=0
	var usable:=0
	var best:=0.0
	var valid:=true
	var seed_id:=1031
	walk.gen=CaveGen.new(seed_id,1,.25)
	for l in walk.gen.links:
		if l.kind!="buco": continue
		var pts:PackedVector3Array=l.pts
		for i in range(1,pts.size()):
			var lip:=pts[i-1]
			var low:=pts[i]
			if lip.y-low.y<12.0 or Vector2(lip.x-low.x,lip.z-low.z).length()>.5: continue
			n+=1
			var pair:=Raiders.Brain.shaft(walk,lip,low,lip+Vector3.RIGHT*5)
			if pair.is_empty():continue
			usable+=1
			best=maxf(best,pair.high.y-pair.low.y)
			var m:={"id":10003,"pos":pair.high,"side":1.0,"yaw":0.0,"wpn":"staff","g":{"men":[]}}
			for dest:Vector3 in [pair.low,pair.high]:
				var plan:=Raiders.Pitons.prepare(walk,m.pos,dest,true)
				if not Raiders.Pitons.mount(walk,m,plan):
					valid=false
					break
				for tick in 160:
					var was:Vector3=m.pos
					if not Raiders.Pitons.advance(walk,m,.1):break
					valid=valid and was.distance_to(m.pos)<=.681 and Raiders.Pitons.body_clear(walk,m.pos)
				valid=valid and m.pos.distance_to(dest)<.01 and not m.has("rope_path")
			if usable==1:
				var crew:={"men":[],"path":pts,"index":i-1,"dir":1,"travel":true,"stall":0.}
				m.pos=pair.high
				m.slot=0
				crew.men.append(m)
				for k in range(1,13):crew.men.append({"pos":m.pos+Vector3.RIGHT*k,"id":10100+k,"slot":k})
				Raiders.Brain.route(walk,m,crew,.1)
				check(crew.has("line") or m.has("rope_path"),"il caposquadra pianifica la verticale")
				# Ogni inseguitore si presenta al punto di partenza e sale/scende
				# solo quando il precedente ha guadagnato il distacco.
				var queue:=[]
				var origin:Vector3=pair.high
				var cohort:={"men":queue}
				for j in 20:
					queue.append({"id":10000+j,"slot":j,"pos":origin,"side":1.0,"flank":1,"yaw":0.0})
				var started:=1
				var together:=0
				var max_lines:=0
				valid=valid and Raiders.Pitons.mount(walk,queue[0],Raiders.Pitons.prepare(walk,origin,pair.low,true))
				for turn in 500:
					var active:=0
					for j in started:
						var peer:Dictionary=queue[j]
						if peer.has("rope_path"):
							active+=1
							Raiders.Pitons.advance(walk,peer,.1)
							valid=valid and Raiders.Pitons.body_clear(walk,peer.pos)
					max_lines=maxi(max_lines,active)
					if started<20:
						Raiders.Brain.follow(walk,queue[started],cohort)
						if queue[started].has("rope_path"):started+=1
					if started==20 and active==0 and not queue[-1].has("rope_path"): break
				for peer in queue:
					if peer.pos.distance_to(pair.low)<.01: together+=1
				check(together==20 and max_lines>1,"20 discese scaglionate, imbocco e arrivo controllati")
				print("in fondo=",together," massimo in fune=",max_lines)
				crew.men.clear()
			if usable>=4:break
		if usable>=4:break
	check(usable>0 and valid,"discesa e risalita sulla geometria generata")
	print("seme=",seed_id," esaminati=",n," percorsi=",usable," salto massimo=",snappedf(best,.01)," FALLITI ",failed)
	walk.free()
	get_tree().quit(int(failed>0))
