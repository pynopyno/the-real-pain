extends Node
## Caverna generata, posizionamento controllato. Il comando arriva da _man e da plan.
var main
var dev
var failed:=0
func check(cond:bool,msg:String)->void:
	if not cond:failed+=1
	print("OK " if cond else "FAIL ",msg)
func _ready():
	var walk:=Raiders.new()
	walk.gen=CaveGen.new(1031,1,.25)
	walk.enemies=Enemies.new()
	walk.roll.seed=1007
	for i in Body.NAMES.size():walk._race_ids.append(Raiders.BASE+i)
	var pair:={}
	var before:=Vector3.INF
	var threat:=Vector3.INF
	for l in walk.gen.links:
		if l.kind!="buco":continue
		var pts:PackedVector3Array=l.pts
		for i in range(1,pts.size()):
			var lip:=pts[i-1]
			var low:=pts[i]
			if lip.y-low.y<12.0 or Vector2(lip.x-low.x,lip.z-low.z).length()>.5: continue
			var trial:=Raiders.Brain.shaft(walk,lip,low,lip+Vector3.RIGHT*5)
			if trial.is_empty():continue
			var away:Vector3=trial.high-trial.low
			away.y=0
			away=away.normalized()
			for angle:float in [0.,.75,-.75,1.3,-1.3]:
				var dir:=away.rotated(Vector3.UP,angle)
				before=walk.ground(trial.high+dir*1.35)
				if not before.is_finite() or not Raiders.Brain.reachable(walk,before,trial.high):continue
				threat=trial.high+dir*5.+Vector3.UP*1.3
				if not walk.sees(before+Vector3.UP,threat) or walk.gen.sdf(threat)>-.3:continue
				var line:=Raiders.Brain.escape_line(walk,{"men":[]},before,threat)
				if line.is_empty() or line.high.y-line.low.y<10:continue
				pair=line
				break
			if not pair.is_empty():break
		if not pair.is_empty():break
	check(not pair.is_empty(),"trovata via verticale praticabile dalla rincorsa")
	if not pair.is_empty():
		var g:={"men":[],"mood":Raiders.RUN,"social":"flee","lost":0.0,"original":3,"awake":true}
		walk._man_at(g,before,0.0,"pistol")
		var m:Dictionary=g.men[0]
		m.prey=[1,threat,true,false,Vector3.ZERO]
		m.last=threat
		var hp:float=m.hp
		var hit_count:=0
		var mounted:=-1
		var elapsed:=0.
		var speed:=0.
		var airborne:=false
		var valid:=true
		var height:=0.
		var start:=0.
		var traveled:=0.
		for tick in 130:
			Net._elapsed+=.1
			var prev:Vector3=m.pos
			if tick%3==0:
				walk.hurt(m.id,1.,1,threat)
				hit_count+=1
			walk._man(m,g,.1,[])
			if m.has("rope_path") and not airborne:
				airborne=true
				mounted=tick
				speed=m.rope_speed
				start=Net.elapsed()
				height=m.rope_base.y-m.crossing.to.y
				traveled=before.distance_to(m.rope_base)
			valid=valid and Raiders.Pitons.body_clear(walk,m.pos) and prev.distance_to(m.pos)<1.02 and m.mag==Bal.RAIDER_MAG.pistol and g.mood==Raiders.RUN
			if airborne and not m.has("rope_path"):
				elapsed=Net.elapsed()-start
				break
		print("corsa=",snappedf(traveled,.01)," m aggancio al tick=",mounted," dislivello=",snappedf(height,.01)," m tempo in fune=",snappedf(elapsed,.01)," s velocità=",speed," m/s colpi=",hit_count)
		check(airborne and mounted<15 and traveled>.45,"raggiunge il bordo anche se colpito")
		check(speed>Raiders.Pitons.DOWN_SPEED and speed>Bal.ROPE_DOWN_FAST and elapsed>0 and elapsed<height/Bal.ROPE_DOWN_FAST+.45,"discesa rapida più veloce di Shift")
		check(valid and hit_count>=4 and is_equal_approx(hp-m.hp,float(hit_count)) and g.social=="flee","resta vulnerabile e non spara in fuga")
		check(airborne and not m.has("rope_path") and m.pos.distance_to(m.crossing.to)<.01 and Raiders.Pitons.safe(walk,m.pos),"arrivo a terra in zona valida")
		check(Raiders.Brain.escape_line(walk,{"men":[]},before,pair.low+Vector3.UP).is_empty(),"non scende addosso alla minaccia")
		g.men.clear()
		g={"men":[],"mood":Raiders.FIGHT,"social":"hostile","lost":0.0,"original":3,"awake":true}
		walk._man_at(g,before,0.0,"pistol")
		var runner:Dictionary=g.men[0]
		runner.hp=25.
		runner.gun=0.
		runner.aim=1.
		runner.prey=[1,threat,true,false,Vector3.ZERO]
		walk._man(runner,g,.1,[])
		check(runner.mag==Bal.RAIDER_MAG.pistol-1 and before.distance_to(runner.pos)>.2,"in ritirata un ostile armato copre la corsa con un colpo")
		for i in 12:
			Net._elapsed+=.1
			walk._man(runner,g,.1,[])
		check(runner.has("rope_path") and runner.mag==Bal.RAIDER_MAG.pistol-1,"niente spari sulla corda")
		g.men.clear()
		# La seconda prova usa un tiratore e un ferito, entrambi all'imbocco.
		g={"men":[],"mood":Raiders.FIGHT,"social":"hostile","lost":0.0,"original":7,"awake":true}
		walk._man_at(g,pair.high,0.,"axe","guerriero")
		walk._man_at(g,before,0.,"pistol")
		for x in g.men:
			x.prey=[1,threat,true,false,Vector3.ZERO]
			x.gun=0.
		g.men[0].hp=30.
		Raiders.Brain.plan(walk,g,.1)
		var rear:Dictionary=g.men[1]
		var first:Dictionary=g.men[0]
		check(g.plan=="withdraw" and g.has("exit_line") and rear.order=="watch" and first.order=="withdraw","il tiratore copre il ferito al pozzo")
		check(not Raiders.Brain.rappel(walk,rear,threat,.1),"la retroguardia non parte per prima")
		var delay:=-1
		for k in 50:
			Net._elapsed+=.1
			if not walk.falling(first,.1):Raiders.Brain.rappel(walk,first,threat,.1)
			Raiders.Brain.rappel(walk,rear,threat,.1)
			if rear.has("rope_path"):
				delay=k
				break
		check(delay>0 and first.has("rope_path") and first.pos.y<rear.pos.y-2.0,"la retroguardia segue a distanza")
		g.men.clear()
	print("FUGA FALLITI ",failed)
	walk.enemies.free()
	walk.free()
	get_tree().quit(int(failed>0))
