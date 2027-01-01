extends RefCounted
## Pianificazione una tantum, solo host. I gruppi condividono la sala, non il comando.
const Rules := preload("res://scripts/squad_rules.gd")
const Pitons := preload("res://scripts/pitons_ai.gd")
const MIN_HALL := 11.0
const SPACING := 8.5

static func size_for(rng:RandomNumberGenerator,level:int) -> int:
	if level >= 6 and rng.randf() < minf(.065,.025+.005*(level-6)):
		return rng.randi_range(8,20)
	return rng.randi_range(2,5) if rng.randf()<.80 else rng.randi_range(6,7)

static func _mix(a:Array, rng:RandomNumberGenerator) -> void:
	for i in range(a.size()-1,0,-1):
		var j:=rng.randi_range(0,i)
		var prev=a[j]
		a[j]=a[i]
		a[i]=prev

static func _remember(index:Dictionary,p:Vector3) -> void:
	var cell:=Vector3i((p/Bal.RAIDER_APART).floor())
	if not index.has(cell): index[cell]=[]
	index[cell].append(p)

static func _safe(r,p:Vector3,hall:int,others:Dictionary) -> bool:
	if not p.is_finite() or p.distance_to(r.gen.start_pos)<Bal.ZED_SAFE+20: return false
	if hall>=0:
		var h:Dictionary=r.gen.halls[hall]
		if Vector2(p.x-h.pos.x,p.z-h.pos.z).length() > h.r*.94 or absf(p.y-h.floor)>maxf(4.0,h.r*.42): return false
	if r.enemies.lair>=0:
		var boss:Dictionary=r.gen.halls[r.enemies.lair]
		if p.distance_to(boss.pos)<boss.r+8: return false
	if r.gen.near_opening(p) or r.gen.boulder_near(p,.48) or r.gen.boulder_near(p+Vector3.UP,.42): return false
	return not r._crowded(others,p,3.8) and Pitons.spawn_ok(r,p)

static func _try(r,q:Vector3,hall:int,count:int,spacing:float,state:Dictionary,source:String) -> bool:
	var budget:int=state.left
	if budget<2 or r._crowded(state.centers,q,spacing): return false
	if q.distance_to(r.gen.start_pos)<Bal.ZED_SAFE+20 or r.gen.sheltered(q) or r.gen.sdf(q)>-.8: return false
	var p:Vector3=r.ground(r.gen.drop(q,40.)+Vector3.UP*.30)
	if not p.is_finite() or r._crowded(state.centers,p,spacing) or not _safe(r,p,hall,state.occupied): return false
	if source in ["pozzo","imbocco"] and q.y-p.y>6.0: return false
	var n:=mini(budget,count)
	if budget==3: n=3
	elif budget-n==1: n-=1
	var positions: Array[Vector3]=[p]
	var yaw:float=r.roll.randf()*TAU
	for i in range(n*4):
		if positions.size()>=n: break
		var a:=yaw+i*2.39996
		var sample:Vector3=r.ground(p+Vector3(cos(a),0,sin(a))*(1.38+floorf(i/6.)*.87))
		if not sample.is_finite() or absf(sample.y-p.y)>.96: continue
		if positions.any(func(b):return b.distance_squared_to(sample)<1.15): continue
		if not r.sees(p+Vector3.UP,sample+Vector3.UP) or not _safe(r,sample,hall,state.occupied): continue
		positions.append(sample)
	if budget-positions.size()==1: positions.pop_back()
	if positions.size()<2 or (source in ["pozzo","imbocco"] and positions.size()<8): return false
	var patrol:={"men":[],"mood":0,"quiet":0.0,"awake":false,"lost":0.0,
		"gid":r.groups.size(),"original":positions.size(),"rival":-1,"hall_id":hall,"site":source,
		"social":"trade" if r.roll.randf()<Rules.TRADE_CHANCE else "hostile",
		"nest":{"pos":p+Vector3.UP,"n":Vector3.UP,"sp":[],"max":0,"grow":0.0,"mad":0.0,"f":r.gen.danger(p.y),"hall":hall,"alert":0.0,"patrol":true}}
	var jobs:=Rules.roster(r.roll,positions.size())
	for i in positions.size():
		r._man_at(patrol,positions[i],yaw,Rules.weapon(jobs[i],r.roll),jobs[i])
		_remember(state.occupied,positions[i])
	r.groups.append(patrol)
	_remember(state.centers,p)
	state.left-=positions.size()
	return true

static func place(r) -> void:
	var budget:=mini(r.enemies.npc_target(),Mates.BASE-r.BASE)
	if budget<2:return
	var state:={"left":budget,"centers":{},"occupied":{}}
	var rng:RandomNumberGenerator=r.roll
	var halls:=[]
	var spots:=[]
	var portals:=[]
	var shafts:=[]
	for i in range(1,r.gen.halls.size()):
		if i==r.enemies.lair:continue
		var h:Dictionary=r.gen.halls[i]
		if h.r>=MIN_HALL: halls.append(i)
		for k in 3:
			spots.append([h.pos+Vector3(rng.randf_range(-.55,.55),0,rng.randf_range(-.55,.55))*h.r,i])
	for h in r.gen.rooms:
		for k in 3: spots.append([h.pos+Vector3(rng.randf_range(-.55,.55),0,rng.randf_range(-.55,.55))*h.r,-1])
	for l in r.gen.links:
		for q:Vector3 in l.pts:spots.append([q,-1])
		if r.gen.level>=6 and l.pts.size()>2:
			for i in [1,l.pts.size()-2]:
				var side:=Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)
				portals.append([l.pts[i]+side*rng.randf_range(1.0,4.0),"imbocco"])
			# Avvicinamento al ciglio, sul lato alto di un tratto verticale vero.
			for i in range(1,l.pts.size()):
				var a:Vector3=l.pts[i-1]
				var b:Vector3=l.pts[i]
				if absf(a.y-b.y)<7.0 or absf(a.y-b.y)<.8*a.distance_to(b): continue
				var lip:=a if a.y>b.y else b
				var k:=i-2 if a.y>b.y else i+1
				if k<0 or k>=l.pts.size():continue
				var before:Vector3=l.pts[k]
				if absf(before.y-lip.y)>4.:continue
				var approach:=Vector3(before.x-lip.x,0,before.z-lip.z)
				if approach.length()<.5:continue
				shafts.append([lip+approach.normalized()*rng.randf_range(4.0,9.0),"pozzo"])
	# Imbocchi e pozzi profondi: terreno stabile a lato, mai la verticale di atterraggio.
	_mix(portals,rng)
	_mix(shafts,rng)
	var limit:=floori(budget*.05)
	if budget>=20 and limit<8 and rng.randf()<.18:limit=mini(12,budget-2)
	for portal in shafts+portals:
		if limit<8:break
		if rng.randf()>(.55 if portal[1]=="pozzo" else .12):continue
		var before:int=state.left
		if _try(r,portal[0],-1,rng.randi_range(8,mini(20,limit)),Bal.RAIDER_APART,state,portal[1]):
			limit-=before-state.left
	# Prenota parte della popolazione per 2-4 squadre autonome di 2-5 persone.
	_mix(halls,rng)
	for id:int in halls:
		if state.left<4 or budget-state.left>=budget*.35: break
		var h:Dictionary=r.gen.halls[id]
		var count:=0
		var target:=rng.randi_range(2,4 if h.r>=17 else 3)
		var yaw:=rng.randf()*TAU
		for i in range(20):
			if count>=target or state.left<2: break
			var a:=yaw+i*2.39996
			var point:Vector3=h.pos+Vector3(cos(a),0,sin(a))*h.r*rng.randf_range(.36,.76)
			if _try(r,point,id,rng.randi_range(2,5),SPACING,state,"sala"): count+=1
	_mix(spots,rng)
	for far:float in [Bal.RAIDER_APART,Bal.RAIDER_APART*.55,9.0]:
		for s in spots:
			if state.left<2:return
			_try(r,s[0],s[1],size_for(rng,r.gen.level),far,state,"via")
