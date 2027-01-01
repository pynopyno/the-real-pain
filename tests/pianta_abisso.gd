extends SceneTree
const Tratto = preload("res://scripts/abisso/tratto.gd")
func punti(pts: PackedVector3Array,k: int) -> Array:
	var dati := []
	for p in pts: dati.append([snappedf(p.x,.01),snappedf(k*128-p.y,.01),snappedf(p.z,.01)])
	return dati

func _initialize():
	var tutto := []
	for seme in [704,2027,1031]:
		var data := {"seme":seme,"vie":[],"traverse":[],"rami":[],"sale":[],"rifugi":[],"mercanti":[],"varchi":[],"bivi":[]}
		for k in range(5,11):
			var t := Tratto.new(seme,k)
			for i in 2: data.vie.append([i,punti(t.vie[i],k)])
			for via in t.traverse: data.traverse.append(punti(via,k))
			for via in t.varchi: data.varchi.append(punti(via,k))
			if not t.varchi.is_empty():
				for i in 2: data.bivi.append(punti(t.traverse[i],k))
			for ramo in t.ends: data.rami.append([ramo.has("rifugio"),punti(ramo.pts,k)])
			for s in t.halls: data.sale.append([punti([s.pos],k)[0],s.r])
			for r in t.rifugi: data.rifugi.append([r.id,punti([r.pos],k)[0],r.lato,r.bottega])
			for m in t.mercanti: data.mercanti.append([m.id,punti([m.pos],k)[0]])
		tutto.append(data)
	var f := FileAccess.open("user://pianta_abisso.json",FileAccess.WRITE)
	if not f: quit(1);return
	f.store_string(JSON.stringify(tutto))
	f.close()
	print("PIANTA ",ProjectSettings.globalize_path("user://pianta_abisso.json"))
	quit()
