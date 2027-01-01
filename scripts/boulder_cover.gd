extends RefCounted
## Due posizioni relative a un masso reale. Riparo e punto di tiro dal fianco o in piedi.
const Pitons=preload("res://scripts/pitons_ai.gd")
const NONE:=Vector3.INF

static func choose(r,m:Dictionary,q:Vector3) -> Dictionary:
	var ids:={}
	var near:=[]
	var pos:Vector3=m.pos
	var lo:=CaveGen.cell(pos-Vector3(10,4,10))
	var hi:=CaveGen.cell(pos+Vector3(10,4,10))
	for i in range(lo.x,hi.x+1):
		for j in range(lo.y,hi.y+1):
			for k in range(lo.z,hi.z+1):
				for index in r.gen._bi.get(Vector3i(i,j,k),[]):
					if ids.has(index): continue
					ids[index]=true
					var rock:Dictionary=r.gen.boulders[index]
					var d:=pos.distance_squared_to(rock.pos)
					if d<100.0 and absf(rock.pos.y-pos.y)<2.5: near.append([d,index])
	near.sort_custom(func(a,b):return a[0]<b[0])
	var best:={}
	var cost:=10.0
	for entry in near.slice(0,5):
		var b:Dictionary=r.gen.boulders[entry[1]]
		var away:Vector3=b.pos-q
		away.y=0
		if away.length_squared()<1.: continue
		away=away.normalized()
		for angle:float in [0.,.42,-.42]:
			var rear:=away.rotated(Vector3.UP,angle)
			var hide:Vector3=r.ground(b.pos+rear*(b.r+.43)+Vector3.UP*.15)
			if not Pitons.safe(r,hide) or Pitons.reserved(m,hide) or absf(hide.y-pos.y)>1.4 or r.gen.boulder_near(hide+Vector3.UP,.36): continue
			var distance:=pos.distance_to(hide)
			if distance>cost or not r.sees(pos+Vector3.UP,hide+Vector3.UP): continue
			var low:bool=not b.tall
			var eye:Vector3=hide+Vector3.UP*(.83 if low else 1.5)
			if r.sees(eye,q): continue
			# La roccia prescelta deve essere sulla linea tra tiratore e avversario.
			var ray:=eye.direction_to(q)
			var blocked:=false
			for i in 12:
				if Massi.dist(b,eye+ray*(.32*i))<-.05:
					blocked=true
					break
			if not blocked: continue
			var side:=rear.cross(Vector3.UP)
			for shift:float in [0.,1.05,-1.05,1.75,-1.75,2.4,-2.4]:
				if shift==0 and not low:continue
				var peek:Vector3=hide if shift==0 else r.ground(hide+side*shift)
				if not Pitons.safe(r,peek) or Pitons.reserved(m,peek) or absf(peek.y-hide.y)>.48: continue
				if not r.sees(peek+Vector3.UP*1.5,q) or not Pitons.clear_path(r,hide,peek):continue
				var score:=distance+.4*absf(shift)
				if score<cost:
					cost=score
					best={"hide":hide,"peek":peek,"low":low}
				break
	return best
