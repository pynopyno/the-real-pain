extends Node3D
const Flusso = preload("res://scripts/abisso/flusso.gd")
const Corpo = preload("res://scripts/abisso/esploratore.gd")
var f := Flusso.new()
var p := Corpo.new()
var falliti := 0

func _ready():
	add_child(f)
	add_child(p)
	p.flusso=f
	await get_tree().process_frame
	var prima: int=Flusso.Tratto.piano(1031,1)[0].indice
	for campione in [[prima-1,0],[prima-1,1],[prima,0],[prima,1],[10000000,1]]:
		var i: int=campione[0]
		var lato: int=campione[1]
		var bordo := Flusso.Tratto.bordo(1031,i+1,lato)
		var d: Vector3=bordo.t
		var a: Vector3=bordo.p+Vector3.DOWN*128.-d*.65
		f.inizia(1031,i,a)
		p.position=a
		p.velocity=Vector3.ZERO
		for verso in [1,-1]:
			var bersaglio: Vector3=bordo.p+d*(.77 if verso>0 else -1.02)
			var n:=0
			var fermo:=0
			var passato:=false
			var t=Time.get_ticks_msec()
			while n<1150 and Time.get_ticks_msec()-t<45000:
				await get_tree().physics_frame
				var loc: Vector3=p.position+Vector3.DOWN*((f.origine-i-1)*128)
				var dir := bersaglio-loc
				dir.y=0
				if dir.length()<.8 and p.is_on_floor():
					passato=f.origine==i+(1 if verso>0 else 0)
					break
				p.passo(1./60.,dir.normalized(),true,n%96==85)
				if p.bloccato:
					fermo+=1
					if fermo%10==0: await get_tree().create_timer(.08).timeout
					continue
				n+=1
			print("BORDO ",i+1," lato ",lato," verso ",verso," origine ",f.origine," quota ",f.quota(p.position)," passi ",n," attesa ",fermo," ok ",passato," pos ",p.position)
			if not passato: falliti+=1
			if not passato: break
	print("PICCO ",f.picco," CAMBI ",f.cambi," FALLITI ",falliti)
	get_tree().quit(0 if falliti==0 and f.picco<=3 else 1)
