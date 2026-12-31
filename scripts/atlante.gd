extends CanvasLayer
## Atlante locale in un mondo separato. Non tocca la partita o il profilo.
const F=preload("res://scripts/fauna.gd")
const View=preload("res://scripts/fauna_view.gd")
const ORDER=[3,0,1,2,4,6,8,5,7]
const NOTE=[
	"Morde da vicino. Segue la preda sulle pareti e sul soffitto.",
	"Sputa saliva da lontano e scappa se ti avvicini. Spostati quando i suoi occhi si accendono.",
	"Ti trascina da 26 metri, poi scappa. Taglia i tre fili con V per liberarti.",
	"Corre sul terreno e ignora la torcia. Cerca una parete per seminarlo.",
	"Vola e attacca da vicino. Se lo tieni nel mirino per due secondi, scarta.",
	"Si arrampica, morde e lancia brace, frane e maledizioni. Servono almeno cinque colpi.",
	"Si muove a pelo d’acqua. Dopo lo scontro raccogli carne e icore.",
	"Rompi la corazza prima di ferirla. La sua pozza contiene icore per le pozioni.",
	"È cieco. Segue il rumore dei passi e ti abbraccia per otto secondi. Cerca solo un amico."]
const TRAIT=["Morso","Saliva","Trascinamento","Inseguimento","Volo evasivo","Magia","Agguato","Corazza","Presa"]
const CREDIT=["","DennisH2010   /   Blend Swap 26798   /   CC BY 3.0","","CerFriBar   /   Blend Swap 67734   /   CC0","Atmostatic   /   OpenDungeons   /   Blend Swap 81332   /   CC BY-SA 3.0","amogh   /   Blend Swap 55715   /   CC BY 3.0","","",""]
const BONE=Color("f0e2c7")
const SILT=Color("a7b6ac")
var vp:SubViewport
var cam:Camera3D
var ui:Control
var n:MeshInstance3D
var v:Dictionary
var idx:=0
var k:=0
var t:=0.
var yaw:=0.
var labels:=[]
var auto:=false
var acted:=false
var gait
var dots:=[]
var fx:=[]
var snd:AudioStreamPlayer

func label_at(x,y,w,fs,col,font="body") -> Label:
	var a:=Label.new()
	a.position=Vector2(x,y)
	a.size.x=w
	a.add_theme_font_override("font",load("res://assets/fonts/"+font+".woff2"))
	a.add_theme_font_size_override("font_size",fs)
	a.add_theme_color_override("font_color",col)
	ui.add_child(a)
	return a

func bar(x,y,w,h,col):
	var a:=ColorRect.new()
	a.position=Vector2(x,y)
	a.size=Vector2(w,h)
	a.color=col
	a.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ui.add_child(a)
	return a

func _ready():
	layer=61
	auto=OS.get_cmdline_user_args().has("reel")
	ui=Control.new()
	add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var host:=SubViewportContainer.new()
	ui.add_child(host)
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.stretch=true
	vp=SubViewport.new()
	vp.own_world_3d=true
	host.add_child(vp)
	vp.msaa_3d=Viewport.MSAA_4X
	cam=Camera3D.new()
	vp.add_child(cam)
	cam.fov=36.
	cam.position=Vector3(0,.82,3.8)
	cam.look_at(Vector3(0,-.08,0.))
	cam.h_offset=-.85
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("0d161a")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("b1cdc4")
	env.ambient_light_energy=.42
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.glow_enabled=true
	env.glow_intensity=.32
	cam.environment=env
	for v0 in [[Vector3(-3,4,3),"ffdda4",2.3],[Vector3(2,2,-3),"83e3ed",3.1],[Vector3(2,0,2),"c4e1ff",.7]]:
		var light:=DirectionalLight3D.new()
		vp.add_child(light)
		light.position=v0[0];light.look_at(Vector3.ZERO)
		light.light_color=Color(v0[1]);light.light_energy=v0[2]
		light.shadow_enabled=v0[2]==2.3
	var ground:=MeshInstance3D.new()
	ground.mesh=PlaneMesh.new()
	ground.scale=Vector3.ONE*6.
	ground.position.y=-.82
	vp.add_child(ground)
	var mat:=StandardMaterial3D.new()
	mat.albedo_texture=preload("res://assets/strati/d2.res")
	mat.normal_enabled=true
	mat.normal_texture=preload("res://assets/strati/n2.res")
	mat.albedo_color=Color(.13,.16,.17)
	mat.uv1_scale=Vector3.ONE*4.
	mat.roughness=.89
	ground.material_override=mat
	for j in 145:
		var mote:=MeshInstance3D.new()
		mote.mesh=SphereMesh.new()
		mote.mesh.radial_segments=5
		mote.mesh.rings=2
		mote.scale=Vector3.ONE*randf_range(.002,.009)
		mote.position=Vector3(randf_range(-4.,4.),randf_range(-1.,1.8),randf_range(-3.,.0))
		vp.add_child(mote)
		dots.append(mote)
	var fade:=TextureRect.new()
	var ramp:=GradientTexture2D.new()
	ramp.gradient=Gradient.new()
	ramp.gradient.offsets=PackedFloat32Array([0.,.26,.62,1.])
	ramp.gradient.colors=PackedColorArray([Color("081013"),Color("081013f6"),Color("08101300"),Color("08101315")])
	ramp.fill_to=Vector2(1,0)
	fade.texture=ramp;fade.size=Vector2(1600,900)
	ui.add_child(fade)
	label_at(76,53,620,24,BONE,"bold").text="THE REAL PAIN     /     BESTIARIO"
	bar(76,105,1448,1,Color("586360"))
	labels=[label_at(77,205,565,24,SILT,"bold"),label_at(72,249,718,83,BONE,"title"),label_at(79,403,535,32,BONE,"bold"),label_at(79,471,485,28,SILT),label_at(79,651,580,22,SILT,"bold"),label_at(79,751,1200,18,SILT)]
	labels[3].autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	bar(79,627,474,1,Color("586360"))
	for i in 9:labels.append(bar(1215+i*35,70,26,5,SILT))
	if not auto:
		for b in [["‹   Indietro",-1,78],["Avanti   ›",1,275],["Attacco",0,464],["Esci    Esc",2,1350]]:
			var bt:=Button.new()
			bt.position=Vector2(b[2],808)
			bt.size=Vector2(170,53)
			bt.add_theme_font_override("font",preload("res://assets/fonts/bold.woff2"))
			bt.add_theme_font_size_override("font_size",23)
			bt.text=b[0]
			bt.flat=true
			bt.focus_mode=Control.FOCUS_NONE
			bt.pressed.connect(command.bind(b[1]))
			ui.add_child(bt)
		label_at(799,820,550,21,SILT).text="Trascina per ruotare il modello"
	snd=AudioStreamPlayer.new()
	add_child(snd)
	show_one()

func command(step:int):
	if step==2:
		if has_meta("menu"):queue_free()
		else:get_tree().quit()
	elif step==0:
		t=1.1;acted=false
	else:
		idx=posmod(idx+step,9);show_one()

func show_one():
	k=ORDER[idx]
	t=0.;yaw=0.;acted=false
	if n:n.queue_free()
	for part in fx:part.queue_free()
	fx.clear()
	if k in [1,2,5]:
		for i in 3:
			var part:=MeshInstance3D.new()
			if k==2:
				var thread:=CylinderMesh.new()
				thread.height=1.;thread.top_radius=.005;thread.bottom_radius=.005
				part.mesh=thread
			else:
				part.mesh=SphereMesh.new()
			var color:=Color("e4f6ff") if k==2 else (Color("fe8830") if k==5 else Color("beff57"))
			part.material_override=Magic.glow(color,1.3)
			part.visible=false
			vp.add_child(part)
			fx.append(part)
	n=MeshInstance3D.new()
	vp.add_child(n)
	v={"n":n,"size":1,"hit":0.,"tell":0.,"species":k}
	if k>0:
		View.bind(v,k)
		v.phase=0.;v.voice=999.
	else:
		gait=preload("res://scripts/spider_gait.gd").new(0.)
		n.mesh=Enemies._spider_mesh()
		var m:=ShaderMaterial.new()
		m.shader=preload("res://shaders/creature.gdshader")
		Patina.bank(m)
		n.material_override=m
		n.set_instance_shader_parameter("eyes",Bal.SPIDER_EYES[1])
	var accent:=Color(View.IRIS[k]).lerp(BONE,.36)
	labels[0].text="SPECIE    %02d   /   09"%[idx+1]
	labels[0].add_theme_color_override("font_color",accent)
	labels[1].text=F.NAMES[k]
	labels[2].text=TRAIT[k]
	labels[2].add_theme_color_override("font_color",accent)
	labels[3].text=NOTE[k]
	labels[4].text="%d%%   DEGLI INCONTRI     /     "%F.WEIGHTS[k]+("50 – 200 PV" if k<3 else "%d PV"%F.HEALTH[k])+("  +  200 ARMATURA" if k==7 else "")
	labels[5].text=CREDIT[k]+("    ·    Adattamento 3D" if CREDIT[k]!="" else "")
	for i in 9:labels[6+i].color=accent if i==idx else Color("4a5b59")
	snd.stream=Sfx._ab_pick(Sfx.AB_FAMILY[k]+"_attack") if Sfx.has_voice(Sfx.AB_FAMILY[k]+"_attack") else load("res://assets/sfx/fauna%d.wav"%k)
	snd.volume_db=-5.

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_LEFT:command(-1)
			KEY_RIGHT:command(1)
			KEY_ESCAPE:command(2)
			KEY_SPACE:command(0)
	if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:yaw+=event.relative.x*.009

func _process(dt):
	t+=dt
	if not auto and t>4.5:t=0.;acted=false
	if auto and t>=3.3:
		if idx==8:get_tree().quit();return
		command(1)
	var angle:float=yaw-.40+.69*sin(t*1.41-.56)
	if k==6:
		angle=yaw+.14+.5*(1.-cos(PI*clampf((t-1.6)/1.30,0.,1.)))*.90
	n.rotation.y=angle
	var sc:float=[.78,1.84,1.82,1.94,1.50,2.16,1.79,1.83,1.58][k]
	n.scale=Vector3.ONE*sc
	cam.position.y=1.38 if k<=2 else .82
	cam.look_at(Vector3(0,-.39 if k<=2 else (-.22 if k in [3,5,6,7] else -.06),0.))
	n.position=Vector3(.17,-.81+(F.HEIGHT[k]/F.SPAN[k]*sc if k>0 else .30),0)
	if k==4:n.position.y=sin(t*4.)*.11-.10
	if k in [6,7]:n.position.y+=.055*sin(t*3.)
	if k==6:n.position.x+=.38*(clampf((t-1.6)/1.65,0.,1.)-.5)
	if t>=1.55 and not acted:
		acted=true
		snd.play()
		if k>0:v.lunge=.45
		else:gait.motion.bite(n.basis.z.normalized())
	if k==0:gait.tick(n,dt,true,1. if t>1.1 and t<1.6 else 0.)
	else:
		v.hug=k==8 and t>1.4 and t<3.
		v.tell=.3 if k in [1,2,5] and t>1. and t<1.55 else 0.
		v.hit=clampf(1.-(t-2.55)*4.,0.,1.) if t>=2.55 and k!=8 else 0.
		if k==7:v.shell=t<2.55
		if k==4 and t>1.55 and t<1.66:v.bank=1.
		View.tick(v,dt,1.9)
	if not fx.is_empty():
		var a:=n.global_transform*([Vector3.ZERO,Vector3(0,.01,.23),Vector3(0,-.045,.13),Vector3.ZERO,Vector3.ZERO,Vector3(0,.21,.37)][k] as Vector3)
		var d:=n.basis.z.normalized()
		for j in 3:
			var part:MeshInstance3D=fx[j]
			var f:float=(t-1.6)*1.6
			part.visible=f>0. and f<(1.28 if k==2 else 1.)
			if not part.visible:continue
			if k==2:
				var end:=a+d*minf(f*4.,1.77)+Vector3((j-1)*.142,absf(j-1)*.1-.18,0)
				var axis:=end-a
				var x:=Vector3.UP.cross(axis).normalized()
				part.transform=Transform3D(Basis(x,axis,x.cross(axis.normalized())),(a+end)*.5)
			else:
				part.position=a+d*maxf(0.,2.15*f-.16*j)+Vector3.UP*(.1-.20*f*f)
				part.scale=Vector3.ONE*(.146-.035*j)*(1.-f*f)
	for m in dots:m.position.y=wrapf(m.position.y+dt*.036,-1.,1.8)

