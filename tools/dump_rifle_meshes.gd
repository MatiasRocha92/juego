extends SceneTree

## JUG-019: lo que Godot importa de los fusiles, para comparar antes/después de
## `tools/optimize_rifle_meshes.py`. Uso:
##   Godot --headless --path . --script res://tools/dump_rifle_meshes.gd -- <salida.json>
## Por pieza (MeshInstance3D): nombre, ruta, transformación, caja, superficies, vértices,
## triángulos y dos huellas independientes del orden de superficies y vértices: triángulos
## con sus posiciones (redondeo 1e-5 m) y con posición + normal (1e-3). Por superficie, el
## material importado (colores, metal, rugosidad, especular, texturas, cara doble).

const SCENES: Array[String] = ["res://assets/characters/rifle_red.glb", "res://assets/characters/rifle_blue.glb"]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out_path := args[0] if not args.is_empty() else "user://rifle_meshes.json"
	var report := {}
	for path in SCENES:
		var model := (load(path) as PackedScene).instantiate() as Node3D
		var pieces := {}
		for node in model.find_children("*", "MeshInstance3D", true, false):
			var instance := node as MeshInstance3D
			pieces[str(model.get_path_to(instance))] = _piece(instance)
		report[path] = pieces
		model.free()
	var file := FileAccess.open(out_path, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "  ", true))
	file.close()
	print("DUMP_RIFLE_MESHES ", out_path)
	quit(0)


func _piece(instance: MeshInstance3D) -> Dictionary:
	var mesh := instance.mesh
	var vertices := 0
	var triangles: Array[String] = []
	var shaded: Array[String] = []
	var surfaces: Array = []
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		vertices += positions.size()
		for t in range(0, indices.size(), 3):
			var corners: Array[String] = []
			var shaded_corners: Array[String] = []
			for k in 3:
				var i := indices[t + k]
				corners.append(_v(positions[i], 100000.0))
				shaded_corners.append(_v(positions[i], 100000.0) + "/" + _v(normals[i], 1000.0))
			# El triángulo empieza por su menor esquina sin cambiar el sentido de giro.
			triangles.append(_rotated(corners))
			shaded.append(_rotated(shaded_corners))
		surfaces.append({"vertices": positions.size(), "triangles": indices.size() / 3,
			"material": _material(mesh.surface_get_material(s))})
	triangles.sort()
	shaded.sort()
	return {"transform": var_to_str(instance.transform), "aabb": var_to_str(mesh.get_aabb()),
		"surfaces": surfaces.size(), "vertices": vertices, "triangles": triangles.size(),
		"triangle_hash": "\n".join(triangles).sha256_text(), "shaded_hash": "\n".join(shaded).sha256_text(),
		"surface_detail": surfaces}


func _material(material: Material) -> Dictionary:
	if not material is BaseMaterial3D:
		return {"class": material.get_class() if material != null else "null"}
	var m := material as BaseMaterial3D
	return {"name": m.resource_name, "albedo": var_to_str(m.albedo_color), "albedo_texture": _texture(m.albedo_texture),
		"metallic": m.metallic, "metallic_specular": m.metallic_specular, "roughness": m.roughness,
		"metallic_texture": _texture(m.metallic_texture), "roughness_texture": _texture(m.roughness_texture),
		"normal": m.normal_enabled, "normal_texture": _texture(m.normal_texture), "cull_mode": m.cull_mode,
		"transparency": m.transparency, "vertex_color_albedo": m.vertex_color_use_as_albedo}


func _texture(texture: Texture2D) -> String:
	if texture == null:
		return ""
	return "%s %dx%d" % [texture.resource_path.get_file(), texture.get_width(), texture.get_height()]


static func _v(v: Vector3, scale: float) -> String:
	return "%d,%d,%d" % [roundi(v.x * scale), roundi(v.y * scale), roundi(v.z * scale)]


static func _rotated(corners: Array[String]) -> String:
	var first := 0
	for k in 3:
		if corners[k] < corners[first]:
			first = k
	return "%s;%s;%s" % [corners[first], corners[(first + 1) % 3], corners[(first + 2) % 3]]
