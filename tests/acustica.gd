extends Node
var main
var dev
var fails:=0
class Box:
	var span:Vector3
	func _init(v:Vector3): span=v
	func march(_o:Vector3,d:Vector3,lim:float)->float:
		var t:=minf(span.x/maxf(.001,absf(d.x)),span.z/maxf(.001,absf(d.z)))
		if d.y>.5: t=span.y
		return t if t<lim else -1.
func ok(v:bool,s:String):
	if not v:
		fails+=1
		print("FAIL ",s)
func _ready():
	await get_tree().process_frame
	var total:=0
	for k in Sfx.AB_SETS+Sfx.AB_FAMILY:
		var last:AudioStream
		for i in 10:
			var sample:=Sfx._ab_pick(k)
			ok(sample!=null and sample!=last and sample.get_length()>.05,k)
			last=sample
		total+=Sfx._ab_sets[k].size()
	for k in ["amb_low","amb_wind","breath"]:
		ok(Sfx._s[k].loop_end>32000 and Sfx._s[k].loop_mode==AudioStreamWAV.LOOP_FORWARD,k)
		total+=1
	print("WAV ",total)
	for k in ["pistol","shotgun"]:
		for pair in [[Vector3(10,8,11),"_hall"],[Vector3(2,9,38),"_chiuso"],[Vector3(3,3,4),"_chiuso"],[Vector3(2,50,2),"_chiuso"],[Vector3(15,2,16),"_chiuso"]]:
			var choice:=Sfx.ab_shot(Box.new(pair[0]),null,Vector3.ZERO,k)
			ok(choice==k+pair[1],choice)
			Sfx.play(choice,-60.)
	ok(Sfx.ab_step(.0,false,false,false)=="roccia","pietra")
	ok(Sfx.ab_step(.0,true,false,false)=="erba","erba")
	ok(Sfx.ab_step(.0,true,true,false)=="striscia_erba","striscia")
	ok(Sfx.ab_step(.0,false,true,false)=="striscia_roccia","striscia")
	ok(Sfx.ab_step(.12,true,true,false)=="pozza","pozza")
	ok(Sfx.ab_step(.6,true,false,false)=="guado","guado")
	ok(Sfx.ab_step(.0,false,false,true)=="bagnato","bagnato")
	ok(Sfx.ab_land(3.2,0.)=="lieve" and Sfx.ab_land(7.,0.)=="forte" and Sfx.ab_land(11.,0.)=="caduta_terra" and Sfx.ab_land(12.,.9)=="guado","cadute")
	var e:=Enemies.new()
	e.ab_gesture([1,Vector3.ZERO,1.,1,"pickaxe"])
	ok(e._ab_impact(["raider",1,Vector3.ONE])=="piccone","piccone")
	ok(e._ab_impact(["worm",1,Vector3.ONE])=="guscio","guscio")
	e.ab_gesture([1,Vector3.ZERO,1.,1,"blade"])
	ok(e._ab_impact(["zombie",1,Vector3.ONE])=="taglio","taglio")
	e.free()
	var g:=CaveGen.new(1000,1,.2)
	var halls:=0
	for h in g.halls:
		if Sfx.ab_shot(g,null,h.pos,"pistol")=="pistol_hall": halls+=1
	var small:=0
	for c in g.coves:
		var v:Vector3=c.pts[c.pts.size()/2]
		if Sfx.ab_shot(g,null,v,"shotgun")=="shotgun_chiuso":small+=1
	print("Hall aperte al centro ",halls,"/",g.halls.size()," ; insenature chiuse ",small,"/",g.coves.size())
	ok(halls>0 and small>0,"spazi reali")
	print("FALLITI ",fails)
	get_tree().quit(fails)

