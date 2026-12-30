extends "res://tests/foto_varieta.gd"
## Tour solo per lo sviluppo. Su una copia e con un profilo separato.
var cursor := -1
var busy := true
var punti := []
var luce
var titolo
var imbocco := -1
func _ready():
	await get_tree().process_frame
	var peer=ENetMultiplayerPeer.new()
	peer.set_bind_ip("127.0.0.1")
	if peer.create_server(0,1)!=OK:
		get_tree().quit(2)
		return
	multiplayer.multiplayer_peer=peer
	Net.players={1:Net._new_player("Visita",Net.my_color,Net.my_body)}
	Net.borghi=Vector4i(100,100,20,100)
	Net.limite_borghi=-1
	Net.cloud=Bal.CLOUD_OFF
	Net.mob=0
	Net.start_expedition(int(dev.a.get("seed","1001")),0.2)
	g=main.game
	while g.loading(): await get_tree().process_frame
	p=g.player
	still()
	p.torch_on=true
	g.hud._intro=0
	luce=OmniLight3D.new()
	luce.omni_range=29
	luce.light_energy=3.1
	g.add_child(luce)
	var layer=CanvasLayer.new()
	layer.layer=9
	g.add_child(layer)
	titolo=Label.new()
	titolo.position=Vector2(45,105)
	titolo.add_theme_font_size_override("font_size",22)
	titolo.add_theme_color_override("font_color",Color(0.94,0.83,0.63))
	titolo.add_theme_constant_override("outline_size",6)
	layer.add_child(titolo)
	punti=g.gen.borghi
	if punti.is_empty():
		titolo.text="Nessun sito. Prova un altro seed."
		return
	var primo=clampi(int(dev.a.get("sito","1")),1,punti.size())
	await visita(primo)
	if dev.a.has("percorso"): await visita(0,"percorso")
	if dev.a.has("pendio") and punti[cursor].fossa:
		var sito=punti[cursor]
		var direzione=sito.base.z
		p.global_position=sito.centro+sito.base*(sito.pendio+Vector3(0,0.12,-2.62))
		p.velocity=Vector3.ZERO
		p.yaw=atan2(-direzione.x,-direzione.z)
		p.pitch=-0.42
		luce.global_position=sito.centro+sito.base*(sito.pendio+Vector3(0,2.4,-1.0))
		print("DISCESA ",cursor+1," ",sito.piazza," letti ",sito.letti)
	if dev.a.has("verifica"):
		await w(0.65)
		print("VISTA ",cursor+1," ",punti[cursor].forma," a terra ",p.is_on_floor())
		for via in punti[cursor].vie:
			await visita(0,"esterno")
			await w(0.6)
			print("INGRESSO ",imbocco+1," a terra ",p.is_on_floor())
		await visita(1)
		await w(0.45)
		await visita(-1)
		await w(0.5)
		print("TOUR OK ",cursor," ",p.global_position," a terra ",p.is_on_floor())
		get_tree().quit()

func _input(e):
	if busy or not is_instance_valid(p) or not is_instance_valid(g) or not p.alive: return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_F4: visita(0,"percorso")
			KEY_F5: visita(0,"esterno")
			KEY_F6: visita(-1)
			KEY_F7: visita(1)
			KEY_F8: luce.visible=not luce.visible
			KEY_F9: visita(0)
			KEY_F10: titolo.visible=not titolo.visible

func visita(delta,modo:="centro"):
	busy=true
	cursor=posmod(cursor+delta,punti.size())
	var v=punti[cursor]
	if delta!=0: imbocco=-1
	p.untie()
	p.sitting=false
	p.mode=0
	p.frozen=true
	p.velocity=Vector3.ZERO
	var b=v.base
	var pos=v.centro+b.z*(v.raggio-0.8)+Vector3.UP*0.35
	var direzione=-b.z
	var dettaglio=""
	if not v.vie.is_empty():
		if modo=="percorso":
			if v.forma=="loggia":
				pos=v.centro+b.z*(v.raggio-3.1)+Vector3.UP*0.25
				direzione=b.z
				dettaglio="  /  Verso la loggia"
			else:
				var via=v.vie.back()
				pos=via.a+Vector3.UP*0.25
				direzione=via.b.z
				dettaglio="  /  Verso la grotta"
		if modo=="esterno":
			imbocco=(imbocco+1)%v.vie.size()
			var via=v.vie[imbocco]
			pos=via.z+Vector3.UP*0.26
			direzione=-via.b.z
			dettaglio="  /  Accesso %d di %d" % [imbocco+1,v.vie.size()]
	p.global_position=pos
	p.yaw=atan2(-direzione.x,-direzione.z)
	p.pitch=0
	g.world.focus=pos
	luce.global_position=v.centro+Vector3.UP*(3.7 if v.posti else 2.5)
	titolo.text="Caricamento…"
	var t=0
	while (not g.world.area_loaded(pos) or not v.ali.all(func(i):return g.world.homes.get(i)!=null)) and t<3000:
		await get_tree().process_frame
		t+=1
	if t>=3000:
		titolo.text="Caricamento non concluso. F9 per riprovare."
		busy=false
		return
	await get_tree().physics_frame
	p.frozen=false
	p.hp=100
	p.torch_fuel=p.torch_max
	var tipo={"loggia":"Loggia a +%.1f m" % v.quota, "attraversamento":"Passaggio", "nicchia":"Nicchia"}[v.forma]
	titolo.text="%d / %d    %s    ·    %s    ·    %d letti%s" % [cursor+1,punti.size(),v.tipo.to_upper(),tipo,v.letti,dettaglio]
	if not v.vie.is_empty(): titolo.text+="\nF4   Stanze di passaggio       F5   Accessi esterni"
	titolo.text+="\nF6 / F7   Cambia sito       F8   Luce       F9   Centro       F10   Testo"
	busy=false
