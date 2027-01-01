class_name Patina
extends RefCounted
## Finiture condivise. Nessuna lettura da disco nel ciclo di disegno.
enum { OAK, IRON, HIDE, LINEN, SKIN, DECAY, SHELL, BONE, FUR, STONE }
const SCALE := [1.6, 2.4, 3.1, 4.2, 4.6, 2.8, 2.0, 3.6, 2.3, .65]
static var _pairs := {}
static var _rest := {}

static func bank(m: ShaderMaterial) -> void:
	m.set_shader_parameter("material_map",preload("res://assets/strati/materia.res"))
	m.set_shader_parameter("grain_map",preload("res://assets/strati/grana.res"))

static func surface(m: StandardMaterial3D, kind: int, scale_factor := 1.0) -> void:
	if not _pairs.has(kind):
		_pairs[kind]=[load("res://assets/strati/d%d.res"%kind),load("res://assets/strati/n%d.res"%kind)]
	m.albedo_texture=_pairs[kind][0]
	m.normal_texture=_pairs[kind][1]
	m.normal_enabled=true
	m.normal_scale=.64 if kind!=SKIN else .35
	m.uv1_triplanar=true
	m.uv1_triplanar_sharpness=4.
	m.uv1_scale=Vector3.ONE*float(SCALE[kind])*scale_factor
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

static func finish(m: StandardMaterial3D) -> void:
	var c:=m.albedo_color
	var kind:=LINEN
	if m.metallic>.15 or m.roughness<.48: kind=IRON
	elif c.r>.57 and c.b>.38 and c.g>.49: kind=BONE
	elif c.r>c.b*1.35 and c.r>c.g*1.20:
		kind=OAK if c.r>.30 and c.b<.15 and m.roughness<.92 else HIDE
	elif c.r>.12 and absf(c.b-c.r)<.035 and m.roughness>.74: kind=STONE
	surface(m,kind)

## I GLB hanno colori e pesi, ma non UV. Salva le coordinate della posa
## di riposo prima dello skinning. Array e pesi restano condivisi per razza.
static func bind_pose(src: Mesh) -> ArrayMesh:
	if _rest.has(src): return _rest[src]
	var dst:=ArrayMesh.new()
	for i in src.get_surface_count():
		var a:=src.surface_get_arrays(i)
		var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
		var first:=PackedVector2Array()
		var second:=PackedVector2Array()
		var shared:={}
		var colors:PackedColorArray=a[Mesh.ARRAY_COLOR]
		var original:=colors.duplicate()
		for j in v.size():
			first.append(Vector2(v[j].x,v[j].y))
			second.append(Vector2(v[j].z,0))
			var key:=v[j]
			if not shared.has(key): shared[key]=[]
			shared[key].append(j)
		for j in v.size():
			var n:=normals[j]
			var total:=n
			var avg:=original[j]
			var count:=1
			for k:int in shared[v[j]]:
				var other:Vector3=a[Mesh.ARRAY_NORMAL][k]
				if n.dot(other)<.32: continue
				total+=other
				var ratio:float=(original[k].get_luminance()+.006)/(original[j].get_luminance()+.006)
				if ratio>.52 and ratio<1.92:
					avg+=original[k]
					count+=1
			colors[j]=original[j].lerp(avg/float(count),.96)
			normals[j]=n.lerp(total.normalized(),.93).normalized()
			# Normale di riposo ottaedrica, 16 bit esatti in una componente UV.
			var xy:=normals[j].octahedron_encode()*255.
			second[j].y=roundf(xy.x)+256.*roundf(xy.y)
		a[Mesh.ARRAY_COLOR]=colors
		a[Mesh.ARRAY_TEX_UV]=first
		a[Mesh.ARRAY_TEX_UV2]=second
		a[Mesh.ARRAY_NORMAL]=normals
		dst.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		dst.surface_set_material(i,src.surface_get_material(i))
	_rest[src]=dst
	return dst

static func garment(tint:Color, infected:bool, _kin:int, cloth:bool) -> ShaderMaterial:
	var m:=ShaderMaterial.new()
	m.shader=preload("res://shaders/zombie.gdshader")
	bank(m)
	m.set_shader_parameter("pigment",tint)
	m.set_shader_parameter("infected",infected)
	m.set_shader_parameter("furry",false)
	m.set_shader_parameter("cloth",cloth)
	return m
