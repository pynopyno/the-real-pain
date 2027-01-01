extends SceneTree
const Tratto = preload("res://scripts/abisso/tratto.gd")
var err := 0
func atteso(ok: bool, info: String):
	if not ok:
		err+=1
		if err<12: printerr("FAIL ",info)

func _initialize():
	var t := Time.get_ticks_msec()
	var tot := 0
	var lunghezza := 0.
	var peggio := 0.
	var pendenza := 0.
	var minimo := 99.
	var semi := [704,1001,1031,2027]
	var numero := int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() else 24
	for radice in semi:
		var elenco := range(numero)
		elenco.append_array([63,64,1000,10000000,4294967301])
		for i in elenco:
			var a := Tratto.new(radice,i)
			var b := Tratto.new(radice,i+1)
			var replica := Tratto.new(radice,i)
			atteso(a.firma()==replica.firma(),"ricostruzione %d"%i)
			atteso(a.firma()!=b.firma(),"duplicato")
			for lato in 2:
				var misure := verifica_via(a,b,lato,radice,i)
				peggio=maxf(peggio,misure.x)
				minimo=minf(minimo,misure.y)
				pendenza=maxf(pendenza,misure.z)
				lunghezza+=a.length_of(a.vie[lato])
			tot+=1
	print("TRATTI ",tot,"  metri lungo i due percorsi ",roundi(lunghezza),"  errore SDF ",peggio,"  pendenza max ",pendenza,"  luce min ",minimo,"  ms ",Time.get_ticks_msec()-t,"  FALLITI ",err)
	quit(1 if err else 0)

func verifica_via(a: Tratto,b: Tratto,lato: int,radice: int,i: int) -> Vector3:
	var peggio := 0.
	var minimo := 99.
	var pendenza := 0.
	var punto := a.vie[lato][-1]
	atteso(punto+Vector3.UP*Tratto.H==b.vie[lato][0],"centro")
	for x in range(-10,11,2):
		for z in range(-10,11,2):
			for y in [-1.,0.]:
				var p := punto+Vector3(x,y,z)
				var q := p+Vector3.UP*Tratto.H
				var d := a.sdf(p)
				var e := b.sdf(q)
				if minf(d,e)<1.:
					peggio=maxf(peggio,absf(d-e))
					atteso(absf(d-e)<.002,"giunto %d %d %s %f %f"%[radice,i,p,d,e])
	for j in range(1,a.vie[lato].size()):
		var v := a.vie[lato][j]-a.vie[lato][j-1]
		pendenza=maxf(pendenza,absf(v.y)/Vector2(v.x,v.z).length())
		for k in ceili(v.length()):
			var p := a.vie[lato][j-1]+v.normalized()*k
			minimo=minf(minimo,-a.sdf(p))
			atteso(a.sdf(p)<-.38,"sezione %d %d %d %s"%[radice,i,j,p])
	return Vector3(peggio,minimo,pendenza)
