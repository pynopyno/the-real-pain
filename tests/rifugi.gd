extends SceneTree
const Tratto = preload("res://scripts/abisso/tratto.gd")
var err := 0
func prova(ok: bool, msg: String):
	if not ok:
		err+=1
		if err<=8: printerr("FAIL ",msg)
func _initialize():
	var conta := {}
	var visti := {}
	var r_tot := 0
	var m_tot := 0
	var minimo := 100
	var massimo := -100
	for seme in range(1,101):
		for km in range(1,101):
			var piano := Tratto.piano(seme,km)
			var n := piano.size()
			prova(n>=2 and n<=10,"conteggio")
			conta[n]=conta.get(n,0)+1
			for r in piano:
				var scarto: int=r.quota-km*1000
				minimo=mini(minimo,scarto)
				massimo=maxi(massimo,scarto)
				prova(absi(scarto)<=100,"quota")
				prova(r.indice*128<=r.quota and r.quota<(r.indice+1)*128,"indice")
	for seme in [704,1001,1031,2027,11,91,5,39]:
		for km in range(1,17):
			var piano := Tratto.piano(seme,km)
			var ids := {}
			for numero in range(floori((km*1000-100)/128.),floori((km*1000+100)/128.)+1):
				var t := Tratto.new(seme,numero)
				for m in t.mercanti:
					m_tot+=1
					prova(t.ammesso(m.pos,m.pos,1.5),"mercante nel rifugio")
				for r in t.rifugi:
					prova(not ids.has(r.id),"duplicato")
					ids[r.id]=true
					r_tot+=1
					prova(t.sicuro(r.pos) and not t.ammesso(r.pos,r.pos),"spawn")
					prova(not t.ammesso(r.pos-r.dir*17.,r.pos+r.dir*17.),"attacco attraversa")
					prova(t.sdf(r.pos)<-.45,"centro pieno")
					prova(absf(t.drop(r.pos,6.).y-r.pos.y)<4.8,"suolo")
					for o in t.rifugi:
						if r.id!=o.id: prova(r.pos.distance_to(o.pos)>22.,"rifugi sovrapposti")
					var via := t.varchi[t.rifugi.find(r)]
					prova(via.has(r.pos),"passaggio mancante")
					for j in range(1,via.size()):
						for k in 21:
							prova(t.sdf(via[j-1].lerp(via[j],float(k)/20))<-.4,"ingresso ostruito")
			prova(ids.size()==piano.size(),"mancante")
	print("FASCE 10000 distribuzione ",conta," scarto ",minimo," / ",massimo," RIFUGI 3D ",r_tot," MERCANTI ",m_tot," FALLITI ",err)
	for seme in [704,1001,1031,2027]:
		var quote := []
		for r in Tratto.piano(seme,1): quote.append(r.quota)
		print("PRIMO KM ",seme," ",quote)
	quit(1 if err else 0)
