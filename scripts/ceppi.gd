extends RefCounted
## Solo varianti estetiche. 0 = disattivate. 100 = tutti.
const FREQUENZA := 33
const IRIS=["b28457","b4a379","a89877","a34e32","b78a54","a1764b","b3ad94","ac946a","a29d89","a75039","aa4d32","b3a477"]
static var _forme:Dictionary={}
static var _materiali:Dictionary={}
static func applica(n:MeshInstance3D, k:int, identificatore:int, seme:int, quota:int=FREQUENZA)->bool:
	if k<0 or k>11 or quota<=0:return false
	if posmod(hash([seme,k,identificatore,"ceppo_v1"]),100)>=quota:return false
	if not _forme.has(k):
		var path:="res://assets/varianti/%d.res"%k
		if not ResourceLoader.exists(path):return false
		var m:=load(path) as ArrayMesh
		if m==null:return false
		_forme[k]=m
	if k>=1 and k<=8:
		var originale:=n.material_override as ShaderMaterial
		if originale==null:return false
		if not _materiali.has(k):
			var mt:=ShaderMaterial.new()
			mt.shader=preload("res://shaders/ceppi_forme.gdshader")
			for par in [&"species",&"pigment",&"skin"]:
				if par==&"skin" and k==8:continue
				mt.set_shader_parameter(par,originale.get_shader_parameter(par))
			mt.set_shader_parameter("iris",Color(IRIS[k]))
			mt.set_shader_parameter("grain_map",preload("res://assets/strati/grana.res"))
			mt.set_shader_parameter("material_map",preload("res://assets/strati/materia.res"))
			_materiali[k]=mt
		n.material_override=_materiali[k]
	else:
		if not _materiali.has(k):
			var mt:=ShaderMaterial.new()
			mt.shader=preload("res://shaders/ceppi_armatura.gdshader")
			mt.set_shader_parameter("iride",Color(IRIS[k]))
			mt.set_shader_parameter("ceppo",k)
			mt.set_shader_parameter("grain_map",preload("res://assets/strati/grana.res"))
			mt.set_shader_parameter("material_map",preload("res://assets/strati/materia.res"))
			_materiali[k]=mt
		n.material_override=_materiali[k]
	n.mesh=_forme[k]
	return true
