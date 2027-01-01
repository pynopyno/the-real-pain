extends Node
var main
var dev
var failed:=0
func check(cond:bool,msg:String)->void:
	if not cond:failed+=1
	print("OK " if cond else "FAIL ",msg)

func _ready():
	var walk:=Raiders.new()
	walk.gen=CaveGen.new(1031,1,.25)
	var good:=[0,0]
	var ducks:=0
	var left_cover:=0
	var held:=0
	var invalid:=0
	for b in walk.gen.boulders:
		if good[int(b.tall)]>=8:continue
		for i in 8:
			var face:=Vector3.FORWARD.rotated(Vector3.UP,i*TAU/8)
			var mark:Vector3=b.pos+face*6.5+Vector3.UP*1.25
			if walk.gen.sdf(mark)>-.5:continue
			var start:Vector3=walk.ground(b.pos-face*(b.r+.7))
			if not Raiders.Pitons.safe(walk,start):continue
			var gr:={"men":[],"social":"hostile","mood":Raiders.FIGHT,"contact":mark,"lost":0.0}
			var m:={"id":10000,"g":gr,"pos":start,"wpn":"pistol","order":"guard","prey":[1,mark],"hp":90.,"max_hp":100.,"gun":.75,"patch":0.,"draw":0.0,"wind":0.0,"load":1.0,"think":0.,"bands":0,"side":1.,"speed":1.}
			gr.men.append(m)
			var spot:=walk.rock_for(m,mark)
			gr.men.clear()
			if spot.is_empty() or spot.low==b.tall: continue
			good[int(b.tall)]+=1
			var hide:Vector3=spot.hide
			if walk.sees(hide+Vector3.UP*(.83 if spot.low else 1.5),mark) or not walk.sees(spot.peek+Vector3.UP*1.5,mark):invalid+=1
			m.pos=hide
			m.cover=spot
			m.hide=hide
			m.peeking=false
			m.hold_for=.2
			m.slot_aim=mark
			m.seek_for=2.
			if Raiders.Brain.shelter(walk,m,.1):
				held+=1
				if m.duck:ducks+=1
			m.gun=0.
			m.load=0.
			Raiders.Brain.shelter(walk,m,.2)
			if m.get("peeking",false):
				m.pos=spot.peek
				if not Raiders.Brain.shelter(walk,m,.1) and not m.duck:left_cover+=1
			break
	check(good[0]>0 and good[1]>0,"ripari bassi e alti sulla geometria generata")
	check(invalid==0 and held==good[0]+good[1],"ricarica al coperto, bersaglio occluso")
	check(ducks==good[0] and left_cover==held,"accovacciati dietro i bassi, uscita verificata per tutti")
	print("massi=",walk.gen.boulders.size()," bassi=",good[0]," alti=",good[1]," uscite=",left_cover," FALLITI ",failed)
	walk.free()
	get_tree().quit(int(failed>0))
