extends "res://scripts/bordi_forme.gd"
## Tutte le risorse sono condivise. Sui worker passano solo le AABB e le pose.
const FIRST:=40
const CORE:=40
const APPESI:=58
const FERRI:=64
var bounds:Dictionary={}
var carico:=1.
var campioni:={}
var prima:ShaderMaterial

static func texture_set(m:ShaderMaterial)->void:
	m.set_shader_parameter("colata_rgb",preload("res://assets/colata/tessuto.res"))
	m.set_shader_parameter("colata_nr",preload("res://assets/colata/rilievo.res"))

func _init()->void:
	super()
	var set0:=preload("res://scripts/colata_marcia.gd").pieces()
	set0.append_array(preload("res://scripts/colata_sacchi.gd").pieces())
	set0.append_array(preload("res://scripts/colata_plastica.gd").pieces())
	set0.append_array(preload("res://scripts/colata_appesi.gd").pieces())
	set0.append_array(preload("res://scripts/colata_ferri.gd").pieces())
	for i in set0.size():
		var id:=FIRST+i
		meshes[id]=set0[i]
		bounds[id]=set0[i].get_aabb()
		var ty:=0 if id<42 else (1 if id<=44 else (2 if id in [45,46,47,50,52,53,54,56,59,60] else (3 if id>=64 or id in [51,57] else 4)))
		if not campioni.has(ty):
			var m:=ShaderMaterial.new()
			m.shader=preload("res://shaders/colata.gdshader")
			texture_set(m)
			m.set_shader_parameter("deposito",[.96,.68,.05,.09,.19][ty])
			m.set_shader_parameter("plastica",1. if ty==2 else .0)
			m.set_shader_parameter("ferro",1. if ty==3 else .0)
			campioni[ty]=m
		materials[id]=campioni[ty]

func damp(base:ShaderMaterial,amount:float)->ShaderMaterial:
	prima=super.damp(base,amount)
	if carico<=0.:return prima
	var src:=prima.shader.code
	var old:="#include \"res://shaders/bordi_patina.gdshaderinc\""
	if not src.contains(old):
		if not src.contains("ALBEDO=base*dark*grain;"):return prima
		src=src.replace("void fragment()",old+"\nvoid fragment()")
	src=src.replace(old,old+"\n#include \"res://shaders/colata_roccia.gdshaderinc\"")
	src=src.insert(src.rfind("}"),"if(ground>.5 && dist<33.){crosta(ALBEDO,ROUGHNESS,NORMAL,wp,n,UV,UV2.x,1.-smoothstep(24.,33.,dist),wet,mat3(VIEW_MATRIX));}\n")
	var m:=ShaderMaterial.new()
	m.shader=Shader.new()
	m.shader.code=src
	for key in ["strata","relief","ground","dark"]:m.set_shader_parameter(key,base.get_shader_parameter(key))
	m.set_shader_parameter("bordi_umidi",amount)
	m.set_shader_parameter("carico",carico)
	texture_set(m)
	return m

func mount(root:Node3D,groups:Dictionary,ombre:=true)->Node3D:
	var original:={}
	for id:int in groups:
		if id<FIRST:original[id]=groups[id]
	var layer:=super.mount(root,original,ombre)
	if layer==null and not groups.is_empty():
		layer=Node3D.new()
		layer.name="Bordi"
		root.add_child(layer)
	for id:int in groups:
		if id<FIRST:continue
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_colors=true
		mm.mesh=meshes[id]
		mm.instance_count=groups[id].size()/16
		mm.buffer=groups[id]
		var item:=MultiMeshInstance3D.new()
		item.name="Scorie%d"%id
		item.multimesh=mm
		item.material_override=materials[id]
		item.visibility_range_end=32. if id<42 else (15. if id in [44,54,56] else 23.)
		item.visibility_range_end_margin=2.
		item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if ombre and (id<42 or id>=64) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		layer.add_child(item)
	return layer
