extends RefCounted
## Piccolo vivaio. Le mesh vengono preparate una volta, condivise tra i blocchi.
const Scarti = preload("res://scripts/bordi_scarti.gd")
var meshes:={}
var materials:={}
var rng:=RandomNumberGenerator.new()
var st:SurfaceTool

## Variante locale del solo materiale roccia. L'originale resta intatto.
func damp(base:ShaderMaterial,amount:float) -> ShaderMaterial:
	if amount<=0.:return base
	var src:=base.shader.code
	var idx:=src.rfind("}")
	if not src.contains("void fragment()") or not src.contains("ALBEDO=base*dark*grain;") or idx<0:
		push_warning("Variante di rock non riconosciuta. Patina esclusa.")
		return base
	src=src.insert(idx,"if(ground>.5 && dist<29.){patina(ALBEDO,ROUGHNESS,wp,n,wet,grain,UV.x);}\n")
	src=src.replace("void fragment()", "#include \"res://shaders/bordi_patina.gdshaderinc\"\nvoid fragment()")
	var shader:=Shader.new()
	shader.code=src
	var mat:=ShaderMaterial.new()
	mat.shader=shader
	for name_ in ["strata","relief","ground","dark"]:mat.set_shader_parameter(name_,base.get_shader_parameter(name_))
	mat.set_shader_parameter("bordi_umidi",amount)
	return mat

func _init() -> void:
	for i in 4:
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://shaders/bordi.gdshader")
		mat.set_shader_parameter("rock",preload("res://assets/strati/pietra.res"))
		mat.set_shader_parameter("relief",preload("res://assets/strati/rilievo.res"))
		mat.set_shader_parameter("family",i)
		materials[i]=mat
	for i in 4:
		meshes[i]=CaveWorld._chisel(139+i,i!=0)
	for i in 2:
		meshes[4+i]=_plant(i)
	meshes[6]=_plant(2)
	meshes[7]=_moss()
	meshes[8]=_shrub()
	var items:=Scarti.pieces()
	for i in items.size():
		meshes[10+i]=items[i]

func _tri(a:Vector3,b:Vector3,c:Vector3,low:Color,high:Color) -> void:
	st.set_color(low)
	st.add_vertex(a)
	st.add_vertex(b)
	st.set_color(high)
	st.add_vertex(c)

func _ribbon(a:Vector3,b:Vector3,w:Vector3,w2:Vector3,col:Color,top:Color) -> void:
	_tri(a-w,a+w,b+w2,col,top)
	if w2.length_squared()>.0000001:_tri(b+w2,b-w2,a-w,top,col)

func _plant(kind:int) -> ArrayMesh:
	# La felce ha un rachide ricurvo e piccole foglie sfalsate. Le due erbe
	# hanno invece lame piegate con diverse lunghezze e punte più secche.
	rng.seed=820+kind
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var fern:=kind==0
	var count:=12 if fern else (34 if kind==1 else 19)
	for j in count:
		var angle:=j*2.39996+rng.randf_range(-.23,.23)
		var d:=Vector3(cos(angle),0,sin(angle))
		var side:=Vector3(-d.z,0,d.x)
		var vigor:=rng.randf_range(.62,1.15)
		var length:=vigor*(.51 if fern else (.34 if kind==1 else .27))
		var arch:=rng.randf_range(.16,.88)
		var start:=d*rng.randf_range(.008,.074)-Vector3.UP*.024
		var col:=Color(.124,.164,.057).lerp(Color(.061,.108,.056),rng.randf())
		if kind==2 or rng.randf()<.11:col=Color(.193,.157,.068)
		col=col.lightened(.028*rng.randf())
		var prev:=start
		var twist:=rng.randf_range(-.42,.42)
		var parts:=11 if fern else 4
		var width:=.0039 if fern else rng.randf_range(.003,.012)
		for step in range(1,parts+1):
			var t:=float(step)/parts
			var h:=length*(t*(1.15-.31*arch)-t*t*arch*.88)
			var pos:=start+d*length*(.23*t+t*t*arch*.86)+Vector3.UP*h+side*t*t*twist*.18
			var shade:=col.darkened(.78*(1.-t))
			_ribbon(prev,pos,side*width*(1.1-t*.58),side*width*(1.-t*t),shade,col.lightened(.035*t))
			if fern and step>=3:
				for sign_:float in [-1.,1.]:
					var mid:=prev.lerp(pos,.3 if sign_==1. else .66)
					var span:=length*(.034+.16*sin(pow(t,1.5)*PI))*rng.randf_range(.77,1.12)
					var tip:=mid+(side*sign_+d*.39+Vector3.UP*rng.randf_range(-.16,.27))*span
					var vein:=mid.lerp(tip,.42)+Vector3.UP*.008
					var delta:=(d+Vector3.UP*(.9-t))*span*.132
					_tri(vein-delta,mid,tip,shade,col.lightened(.025))
					_tri(vein+delta,mid,tip,shade.lightened(.018),col)
			prev=pos
	st.generate_normals()
	return st.commit()

func _moss() -> ArrayMesh:
	rng.seed=388
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for j in 17:
		var a:=j*2.4
		var r:=.26*sqrt(j/17.)
		var p:=Vector3(cos(a),0,sin(a))*r
		var size:=rng.randf_range(.045,.123)*(1.-r*.89)
		var top:=p+Vector3.UP*size*.78
		var rim:=[]
		var foot:=[]
		var col:=Color(.088,.13,.033).lerp(Color(.146,.162,.055),rng.randf())
		for i in 7:
			var dir:=Vector3(cos(i*TAU/7.),0,sin(i*TAU/7.))
			rim.append(p+dir*size*.88+Vector3.UP*size*rng.randf_range(.15,.55))
			foot.append(p+dir*size-Vector3.UP*.04)
		for i in 7:
			_tri(rim[i],rim[i-1],top,col.darkened(.24),col)
			_tri(foot[i],foot[i-1],rim[i],col.darkened(.63),col)
			_tri(rim[i],rim[i-1],foot[i-1],col,col.darkened(.63))
	st.generate_normals()
	return st.commit()

func _shrub() -> ArrayMesh:
	# Cespuglio prostrato, foglia corta a due falde, nervatura chiara.
	rng.seed=5629
	st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var bark:=Color(.101,.078,.045)
	for stem in 13:
		var az:=2.399*stem
		var scale_:=rng.randf_range(.27,.53)
		var d:=Vector3(sin(az),0,cos(az))
		var right:=d.cross(Vector3.UP)
		var reach:=rng.randf_range(.22,1.)
		var start:=d*rng.randf_range(.012,.061)-Vector3.UP*.021
		var prev:=start
		var leaf:=Color(.082,.119,.052).lerp(Color(.183,.161,.071),rng.randf()*.78)
		for i in range(1,8):
			var t:=i/7.
			var pos:=start+(d*t*reach+Vector3.UP*(t*1.17-.66*t*t*reach)+right*sin(t*5.2)*.04)*scale_
			_ribbon(prev,pos,d*.0046,d*.0032,bark,bark)
			_ribbon(prev,pos,right*.0046,right*.0032,bark,bark)
			prev=pos
			if i==1:continue
			for sign_:float in [-1.,1.]:
				var r:=rng.randf_range(.056,.118)*(1.36-.61*t)
				var axis:=(d*.63+right*sign_*.88+Vector3.UP*rng.randf_range(.07,.87)).normalized()
				var along:=axis.cross(Vector3.UP)
				var mid:=pos+axis*r*.47
				var tip:=pos+axis*r-Vector3.UP*r*.14
				var cut:=mid+Vector3.UP*r*.075
				for s:float in [-1.,1.]:
					var edge:=mid+along*s*r*.248
					var green:=leaf.darkened(.56*(1.-t)+.08*s)
					_tri(pos,edge,cut,green,green.lightened(.025))
					_tri(cut,edge,tip,green,green.lightened(.055))
	st.generate_normals()
	return st.commit()

func mount(root:Node3D,groups:Dictionary,ombre:=true) -> Node3D:
	if groups.is_empty(): return null
	var layer:=Node3D.new()
	layer.name="Bordi"
	root.add_child(layer)
	for id:int in groups:
		var dati:PackedFloat32Array=groups[id]
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=meshes[id]
		mm.instance_count=dati.size()/16
		mm.buffer=dati
		var draw:=MultiMeshInstance3D.new()
		draw.multimesh=mm
		draw.material_override=materials[1 if id>=10 else (3 if id==7 else (2 if id>=4 else 0))]
		draw.visibility_range_end=32. if id in [0,4] or id>=16 else 22.
		draw.visibility_range_end_margin=2.
		if not ombre or id in [2,3,4,5,6,7]: draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else: draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		layer.add_child(draw)
	return layer
