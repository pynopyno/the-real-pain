extends SceneTree
## Statue di EmacEArt (Low Poly Cemetery Statues) -> assets/statue/*.res, nel formato della roccia: facce piane,
## colore per faccia, base nell'origine, altezza 1. L'originale non va nella repo e nemmeno il risultato (vedi LICENSE del pacchetto).
## godot --headless --path . -s res://strumenti/cuoci_statue.gd -- "C:/.../CemeteryStatuesPack"
const LIST := {"angelo": "Characters_Statue_%s_1a", "lapide": "Characters_Statue_%s_1b", "croce": "Characters_Statue_%s_1c", "velata": "Characters_Statue_%s_1d",
	"busto": "Characters_Statue_%s_1e", "santa": "Characters_Statue_%s_1f", "incappucciato": "Characters_Statue_Hooded_%s_1a", "teschio": "Characters_Statue_SkullBearer_%s_1a",
	"scheletri": "Characters_TreSkeleton_%s_01a", "monaci": "Characters_TwoMonks_%s_01a", "becchino": "Characters_GraveDigger_%s_01a", "gargolla": "Characters_Gargoyle_%s_01a",
	"aquila": "Characters_Eagle_%s_01a", "corvi": "Props_Gravestone_Crows_%s_01a", "colonna": "Bld_Column_01a", "rotta": "Bld_Column_01b"}
const SLICES := 12
func _init():
	var src: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/statue"))
	var table := {}
	var img := Image.load_from_file(src + "/Textures/T_colorPalette2048_CGT.png")      # tavolozza unica del pacchetto
	for k in LIST:
		for look in (["Clean", "Dirt", "Moss"] if "%s" in LIST[k] else [""]):
			var file: String = src + "/Meshes/EA_" + (LIST[k] % look if look != "" else LIST[k]) + ".gltf"
			if not FileAccess.file_exists(file): print("manca ", file); continue
			var doc := GLTFDocument.new(); var st := GLTFState.new()
			doc.append_from_file(file, st)
			var root := doc.generate_scene(st)
			var v := PackedVector3Array(); var c := PackedColorArray()
			for m in root.find_children("*", "MeshInstance3D", true, false) + ([root] if root is MeshInstance3D else []):
				var t := Transform3D(); var up: Node = m
				while up is Node3D: t = up.transform * t; up = up.get_parent()
				for s in m.mesh.get_surface_count():
					var a: Array = m.mesh.surface_get_arrays(s)
					var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
					for j in range(0, ix.size(), 3):
						var uv := Vector2.ZERO
						for q in 3: v.append(t * a[Mesh.ARRAY_VERTEX][ix[j + q]]); uv += a[Mesh.ARRAY_TEX_UV][ix[j + q]] / 3.0
						var col := img.get_pixel(int(fposmod(uv.x, 1.0) * img.get_width()), int(fposmod(uv.y, 1.0) * img.get_height())).srgb_to_linear()
						for q in 3: c.append(Color(col, 0.25))
			root.free()
			var lo := v[0]; var hi := v[0]
			for p in v: lo = lo.min(p); hi = hi.max(p)
			var h := hi.y - lo.y; var o := Vector3((lo.x + hi.x) * 0.5, lo.y, (lo.z + hi.z) * 0.5)
			for i in v.size(): v[i] = (v[i] - o) / h
			var n := PackedVector3Array(); var mid := PackedFloat32Array()
			for j in range(0, v.size(), 3):
				var nn := (v[j + 2] - v[j]).cross(v[j + 1] - v[j]).normalized(); var ce := (v[j] + v[j + 1] + v[j + 2]) / 3.0
				for q in 3: n.append(nn); mid.append_array([ce.x, ce.y, ce.z])
			var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_COLOR] = c; arr[Mesh.ARRAY_CUSTOM0] = mid
			var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
			ResourceSaver.save(mesh, "res://assets/statue/%s%s.res" % [k, "_" + look.to_lower() if look != "" else ""], ResourceSaver.FLAG_COMPRESS)
			if table.has(k): continue
			# ingombro a fette, per la distanza che usano i nemici: [cx, cz, raggio]
			var box := []
			for s in SLICES: box.append([1e9, -1e9, 1e9, -1e9])
			for j in range(0, v.size(), 3):
				for a in 7:
					for b in 7 - a:
						var p: Vector3 = v[j] + (v[j + 1] - v[j]) * a / 6.0 + (v[j + 2] - v[j]) * b / 6.0
						var B: Array = box[clampi(int(p.y * SLICES), 0, SLICES - 1)]
						B[0] = minf(B[0], p.x); B[1] = maxf(B[1], p.x); B[2] = minf(B[2], p.z); B[3] = maxf(B[3], p.z)
			var row := []
			for B in box: row.append(Vector3(snappedf((B[0] + B[1]) * 0.5, 0.001), snappedf((B[2] + B[3]) * 0.5, 0.001), snappedf(maxf(B[1] - B[0], B[3] - B[2]) * 0.5, 0.001)) if B[0] < 1e8 else Vector3(0, 0, 0.02))
			table[k] = row
			print('	"%s": [%s],' % [k, ", ".join(row.map(func(x): return "Vector3(%s, %s, %s)" % [String.num(x.x, 3), String.num(x.y, 3), String.num(x.z, 3)]))])
	quit()
