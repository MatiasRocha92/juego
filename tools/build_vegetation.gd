extends SceneTree

## JUG-275: arma las mallas de vegetación del juego (assets/vegetation/game/*.res) con lo que deja
## tools/vegetation_bake.py (json + bin). Los niveles de detalle van dentro de la malla: el motor elige solo.
## Uso: --headless --script res://tools/build_vegetation.gd -- <carpeta con los .json>

const OUT: String = "res://assets/vegetation/game/"
## Paso de cada nivel: metros que ocupa un píxel a la distancia de cambio (1 px ≈ 0,0011 × distancia).
const TREE_STEPS: Array[float] = [0.05, 0.12]
const GRASS_STEP: float = 0.04


func _init() -> void:
	var from: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for file in DirAccess.get_files_at(from):
		if file.ends_with(".json") and not file.ends_with("_twigs.json"):
			_build(from.path_join(file.get_basename()), file.get_basename())
	quit()


func _build(path: String, id: String) -> void:
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path + ".json"))
	var blob := FileAccess.get_file_as_bytes(path + ".bin")
	var read := func(key: String) -> Variant:
		var item: Dictionary = info["arrays"][key]
		var part := blob.slice(int(item["at"]), int(item["at"]) + int(item["bytes"]))
		return part.to_float32_array() if item["kind"] == "f" else part.to_int32_array()
	var mesh := ArrayMesh.new()
	if info["kind"] == "tree":
		_surface(mesh, _v3(read.call("wood_pos")), _v3(read.call("wood_nor")), _v2(read.call("wood_uv")), _colors(read.call("wood_col")),
			[read.call("wood_lod0"), read.call("wood_lod1"), read.call("wood_lod2")], TREE_STEPS, true)
		_surface(mesh, _v3(read.call("leaf_pos")), _v3(read.call("leaf_nor")), _v2(read.call("leaf_uv")), _colors(read.call("leaf_col")),
			[read.call("leaf_lod0"), read.call("leaf_lod1"), read.call("leaf_lod2")], TREE_STEPS)
		var bones: Dictionary = info["skeleton"]
		mesh.set_meta("skeleton", {"parent": PackedInt32Array(bones["parent"]), "trunk": PackedInt32Array(bones["trunk"]),
			"leaves": PackedInt32Array(bones["leaves"]), "from": _v3(PackedFloat32Array(bones["from"])), "to": _v3(PackedFloat32Array(bones["to"])),
			"r0": PackedFloat32Array(bones["r0"]), "r1": PackedFloat32Array(bones["r1"])})
		mesh.set_meta("crown_low", float(info["crown_low"]))
		mesh.set_meta("crown_radius", float(info["crown_radius"]))
	else:
		# Color: a = altura relativa, para el viento y para lo que se tumba.
		var pos := PackedVector3Array()
		var uv := PackedVector2Array()
		var colors := PackedColorArray()
		var normals := PackedVector3Array()
		var levels := []
		for level in 2:
			var from := pos.size()
			pos.append_array(_v3(read.call("pos%d" % level)))
			uv.append_array(_v2(read.call("uv%d" % level)))
			for tall: float in read.call("tall%d" % level):
				colors.append(Color(1.0, 1.0, 1.0, tall))
				normals.append(Vector3.UP)
			var index: PackedInt32Array = read.call("index%d" % level)
			for i in index.size():
				index[i] += from
			levels.append(index)
		_surface(mesh, pos, normals, uv, colors, levels, [GRASS_STEP])
	mesh.set_meta("height", float(info["height"]))
	ResourceSaver.save(mesh, OUT + id + ".res", ResourceSaver.FLAG_COMPRESS)
	print("[VEGETACION] ", id, " alto ", info["height"], " caja ", mesh.get_aabb())


func _surface(mesh: ArrayMesh, pos: PackedVector3Array, normals: PackedVector3Array, uv: PackedVector2Array, colors: PackedColorArray,
		levels: Array, steps: Array[float], tangents: bool = false) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	if not colors.is_empty():
		arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = levels[0]
	if tangents:
		# Con los triángulos de todos los niveles, para que los vértices de cada uno tengan la suya.
		var all := arrays.duplicate()
		var index := PackedInt32Array()
		for level: PackedInt32Array in levels:
			index.append_array(level)
		all[Mesh.ARRAY_INDEX] = index
		var tool := SurfaceTool.new()
		tool.create_from_arrays(all)
		tool.generate_tangents()
		arrays[Mesh.ARRAY_TANGENT] = tool.commit_to_arrays()[Mesh.ARRAY_TANGENT]
	var lods := {}
	for i in range(1, levels.size()):
		lods[steps[i - 1]] = levels[i]
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)


func _colors(raw: PackedFloat32Array) -> PackedColorArray:
	return raw.to_byte_array().to_color_array()


func _v3(raw: PackedFloat32Array) -> PackedVector3Array:
	return raw.to_byte_array().to_vector3_array()


func _v2(raw: PackedFloat32Array) -> PackedVector2Array:
	return raw.to_byte_array().to_vector2_array()
