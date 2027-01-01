extends Node3D
## F6 per la sala prove. Frecce per le viste, spazio per la pausa, trascina per ruotare.
const CAPTIONS := ["Umano", "Goblin", "Troll", "Uomo Talpa"]
const TINT := [Color("993827"),Color("A8452D"),Color("B07F39"),Color("933624")]
const VIEWS := ["Proporzioni", "Volti", "Equipaggiamento", "In cammino", "In parete", "Mani in prima persona"]
const FILES := ["confronto","volti","zaini","passo","parete","mani"]
const BOLD = preload("res://assets/fonts/bold.woff2")
const REG = preload("res://assets/fonts/body.woff2")
var cam := Camera3D.new()
var bodies: Array[Body] = []
var hands: Array[MeshInstance3D] = []
var ids: Array[Label] = []
var title: Label
var hint: Label
var base := MeshInstance3D.new()
var angle := 0.0
var paused := false
var sel := 0
var ticks := 0
var still := false
var film := false
var running := 0.0

func light(rot:Vector3, tint:Color, energy:float, shadows:=false) -> void:
	var l := DirectionalLight3D.new()
	l.rotation_degrees = rot
	l.light_color = tint
	l.light_energy = energy
	l.shadow_enabled = shadows
	l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	l.directional_shadow_max_distance = 8.0
	l.shadow_bias = .042
	l.shadow_normal_bias = 1.15
	l.light_angular_distance = .55
	add_child(l)

func caption(ui:CanvasLayer, n:int, font:Font, col:Color) -> Label:
	var c := Label.new()
	c.add_theme_font_override("font",font)
	c.add_theme_font_size_override("font_size",n)
	c.add_theme_color_override("font_color",col)
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(c)
	return c

func _ready() -> void:
	still = "--foto" in OS.get_cmdline_user_args()
	film = "--film" in OS.get_cmdline_user_args()
	get_viewport().msaa_3d = Viewport.MSAA_4X
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	var sky := Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color("1D2426")
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("D3E5F0")
	sky.ambient_light_energy = .49
	sky.tonemap_mode = Environment.TONE_MAPPER_ACES
	sky.tonemap_exposure = .95
	sky.ssao_enabled = true
	sky.ssao_radius = .2
	sky.ssao_intensity = 2.45
	cam.environment = sky
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.near = .1
	cam.far = 12.
	add_child(cam)
	cam.current = true
	light(Vector3(-28, -35, 0),Color("FFE1C5"),1.69,true)
	light(Vector3(-12, 54, 0),Color("BBDFFF"),.62)
	light(Vector3(-32, 153, 0),Color("FFE2C1"),2.24)
	var p := PlaneMesh.new()
	p.size = Vector2(60,60)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("141a1d")
	mat.roughness = 1.
	p.material = mat
	base.mesh = p
	base.position.y = -.006
	base.position.z = 3.
	add_child(base)
	var bg := MeshInstance3D.new()
	bg.mesh = QuadMesh.new()
	(bg.mesh as QuadMesh).size = Vector2(14,7)
	bg.position = Vector3(0,1,-1.7)
	var haze := ShaderMaterial.new()
	haze.shader = Shader.new()
	haze.shader.code = """shader_type spatial;
render_mode unshaded, shadows_disabled;
void fragment() {
	vec2 p = (SCREEN_UV-vec2(.5,.53))*vec2(1.05,1.52);
	float f = 1.-smoothstep(.02,.93,length(p));
	float d = fract(sin(dot(floor(FRAGCOORD.xy),vec2(45.33,91.74)))*24577.);
	ALBEDO = mix(vec3(.009,.013,.014),vec3(.078,.095,.089),f) + .002*d;
}"""
	bg.material_override = haze
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bg)
	var ui := CanvasLayer.new()
	add_child(ui)
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	var fade := ShaderMaterial.new()
	fade.shader=Shader.new()
	fade.shader.code="""shader_type canvas_item;
	void fragment(){
		COLOR=vec4(.046,.060,.064,smoothstep(.864,.966,UV.y)*.96);
	}"""
	shade.material = fade
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(shade)
	title = caption(ui,20,BOLD,Color("E1C398"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hint = caption(ui,18,REG,Color("D4D3C9"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.text = "THE REAL PAIN" if still or film else "←  →   Viste      /      Spazio   Pausa      /      Trascina   Ruota"
	for i in 4:
		var b := Body.make(i,TINT[i])
		add_child(b)
		b.lamp(true)
		bodies.append(b)
		var lab := caption(ui,24,BOLD,Color("F5E9D1"))
		lab.add_theme_constant_override("shadow_offset_y",2)
		lab.add_theme_color_override("font_shadow_color",Color(0,0,0,.7))
		ids.append(lab)
		for j in 18: b.pose(1./60.,"walk",Vector3.ZERO,false,0.,0.,"")
		var hand := ViewModel.hand(i,"aperta")
		hand.visible = false
		hands.append(hand)
		add_child(hand)
	compose(0,0.)

func compose(v:int, x:float) -> void:
	var rect := get_viewport().get_visible_rect().size
	var detail := v == 1
	var first := v == 5
	var all_four := v == 0
	var num := 4 if all_four else 3
	var h := .43 if first else (.9 if detail else (2.53 if v==4 else 2.37))
	var target_y := 1.472 if detail else (1.01 if v==4 else .925)
	var ratio := rect.x/rect.y
	cam.size = h * maxf(1.,1.7778/ratio)
	cam.position = Vector3(0,target_y+.19,3.8)
	cam.rotation.x = -.05
	base.visible = v != 4 and not first
	title.position = Vector2(36,25)
	title.text = "%02d   /   %s" % [v+1,VIEWS[v].to_upper()]
	hint.size = Vector2(rect.x-72,30)
	hint.position = Vector2(36,25)
	var step := minf(1.94,ratio)*cam.size/num
	for i in 4:
		var b := bodies[i]
		var lab := ids[i]
		lab.visible = i > 0 or all_four
		b.visible = lab.visible and not first
		hands[i].visible = lab.visible and first
		if not lab.visible: continue
		var idx := i if all_four else i-1
		var off := float(idx) - (num - 1)*.5
		var center := off * step
		var turn := [.25,-.36,PI+.31,.88,PI-.98,0.][v] as float
		if film:
			if v == 0: turn = lerpf(.53,.07,x)
			if v == 1: turn = lerpf(-.62,.65,x)
			if v == 2: turn = lerpf(.65,TAU-.59,x)
			if v == 3: turn = lerpf(1.18,.55,x)
			if v == 4: turn = lerpf(PI-.80, PI-1.6,x)
		b.rotation.y = PI + turn + angle
		b.position = Vector3(center,0,0)
		if first:
			hands[i].position = Vector3(center,target_y+.022,0)
			hands[i].basis = Basis(Vector3.UP,angle) * Basis(Vector3.RIGHT,1.43) * Basis(Vector3.FORWARD,lerpf(-.67,.67,x))
		if detail:
			b.position += Vector3(0,target_y+.013,0) - b.basis*(b.head+Vector3(0,.086,-.043))
		lab.text = CAPTIONS[i] + ("    %d%%" % roundi(b.size*100) if all_four else "")
		lab.size = Vector2(330,40)
		lab.position = Vector2(rect.x*.5+center*rect.y/cam.size-165,rect.y-72)

func _process(dt:float) -> void:
	ticks += 1
	if film:
		var t := maxi(0,ticks-10)
		if t >= 615:
			get_tree().quit()
			return
		var cuts := [0,90,198,360,450,540,615]
		for j in VIEWS.size():
			if t >= cuts[j] and t < cuts[j+1]:
				sel = j
				running = float(t-cuts[j])/float(cuts[j+1]-cuts[j])
	if still:
		sel = mini(VIEWS.size()-1,(ticks-1)/22)
		if ticks > 22*VIEWS.size():
			get_tree().quit()
			return
	for b in bodies:
		if paused: continue
		var vel := Vector3.ZERO
		if sel == 3: vel = Vector3(0,0,-1.8)
		if sel == 4: vel = Vector3(0,.76,-1.28)
		b.pose(dt,"climb" if sel == 4 else "walk",vel,false,.26 if sel == 4 else 0.,0.,"")
	compose(sel,running)
	if still and ticks % 22 == 0:
		var path := ProjectSettings.globalize_path("res://../render/"+FILES[sel]+".png")
		await RenderingServer.frame_post_draw
		var status := get_viewport().get_texture().get_image().save_png(path)
		print(path," ",status)

func _unhandled_input(e:InputEvent) -> void:
	if film or still: return
	if e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		angle += e.relative.x*.008
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_SPACE: paused = not paused
			KEY_LEFT, KEY_RIGHT:
				sel = posmod(sel+(-1 if e.keycode == KEY_LEFT else 1),VIEWS.size())
				angle = 0.
			KEY_ESCAPE: get_tree().quit()
