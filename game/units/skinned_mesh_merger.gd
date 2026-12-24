class_name SkinnedMeshMerger
extends RefCounted

## JUG-019 (D194): las piezas del cuerpo de un modelo importado (varias MeshInstance3D con la
## misma piel) se dibujan y deforman por separado. Esto las une en una sola malla con piel y
## junta las superficies del mismo material. Solo presentación: mismas texturas, materiales,
## piel y huesos. La malla unida es inmutable y se comparte entre los soldados del mismo modelo.

## Malla unida por clave de modelo (WeakRef: la retienen sus MeshInstance3D, no este índice).
## Apagado (comparación A/B, `--no-merge` en el medidor), las piezas se quedan como vienen.
static var enabled: bool = true
## Diagnóstico del medidor (`--one-surface`): todo el cuerpo en una superficie con el primer
## material, para estimar qué ganaría un atlas de texturas. Se ve mal; nunca en el juego.
static var one_surface_diagnostic: bool = false
static var _merged: Dictionary = {}
static var _cache_connected: bool = false


## Une las piezas hijas de `skeleton` que se pueden unir. Devuelve la MeshInstance3D nueva o
## null si no había al menos dos piezas compatibles.
static func merge(skeleton: Skeleton3D, cache_key: String) -> MeshInstance3D:
	if not enabled:
		return null
	var parts := _mergeable_parts(skeleton)
	if parts.size() < 2:
		return null
	if not _cache_connected:
		skeleton.get_tree().root.tree_exiting.connect(_clear, CONNECT_ONE_SHOT)
		_cache_connected = true
	var mesh: ArrayMesh = null
	if _merged.has(cache_key):
		mesh = (_merged[cache_key] as WeakRef).get_ref() as ArrayMesh
	if mesh == null:
		mesh = _build(parts)
		_merged[cache_key] = weakref(mesh)
	var merged := MeshInstance3D.new()
	merged.name = "MergedBody"
	merged.mesh = mesh
	merged.skin = parts[0].skin
	merged.cast_shadow = parts[0].cast_shadow
	merged.layers = parts[0].layers
	skeleton.add_child(merged)
	merged.skeleton = merged.get_path_to(skeleton)
	for part in parts:
		skeleton.remove_child(part)
		part.queue_free()
	return merged


static func _mergeable_parts(skeleton: Skeleton3D) -> Array[MeshInstance3D]:
	var parts: Array[MeshInstance3D] = []
	var skin: Skin = null
	for child in skeleton.get_children():
		var part := child as MeshInstance3D
		if part == null or not (part.mesh is ArrayMesh) or part.skin == null or part.material_override != null:
			continue
		if not part.transform.is_equal_approx(Transform3D.IDENTITY) or part.mesh.get_blend_shape_count() > 0:
			continue
		if part.get_surface_override_material_count() > 0 and range(part.get_surface_override_material_count()).any(
				func(i: int) -> bool: return part.get_surface_override_material(i) != null):
			continue
		if skin == null:
			skin = part.skin
		if part.skin != skin or not parts.is_empty() and part.cast_shadow != parts[0].cast_shadow:
			continue
		parts.append(part)
	return parts


## Agrupa las superficies por material y formato y concatena cada grupo (índices desplazados).
static func _build(parts: Array[MeshInstance3D]) -> ArrayMesh:
	# [material, formato, arrays acumulados]
	var groups: Array = []
	for part in parts:
		var source := part.mesh as ArrayMesh
		for surface in source.get_surface_count():
			if source.surface_get_primitive_type(surface) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var material := source.surface_get_material(surface)
			var format := source.surface_get_format(surface) & ~Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
			var arrays := source.surface_get_arrays(surface)
			if arrays[Mesh.ARRAY_INDEX] == null:
				var count := (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
				var indices := PackedInt32Array()
				indices.resize(count)
				for i in count:
					indices[i] = i
				arrays[Mesh.ARRAY_INDEX] = indices
			var group: Array = []
			for candidate: Array in groups:
				if (candidate[0] == material or one_surface_diagnostic) and candidate[1] == format:
					group = candidate
					break
			if group.is_empty():
				groups.append([material, format, arrays])
			else:
				_append(group[2], arrays)
	var mesh := ArrayMesh.new()
	for group: Array in groups:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, group[2], [], {}, group[1] & _kept_flags())
		mesh.surface_set_material(mesh.get_surface_count() - 1, group[0])
	return mesh


## Del formato de la superficie original, lo que add_surface_from_arrays necesita saber: el
## formato de cada canal personalizado y los 8 huesos por vértice.
static func _kept_flags() -> int:
	var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	for channel in 4:
		flags |= Mesh.ARRAY_FORMAT_CUSTOM_MASK << (Mesh.ARRAY_FORMAT_CUSTOM_BASE + channel * Mesh.ARRAY_FORMAT_CUSTOM_BITS)
	return flags


static func _append(into: Array, arrays: Array) -> void:
	var offset := (into[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for kind in Mesh.ARRAY_MAX:
		if kind == Mesh.ARRAY_INDEX or into[kind] == null or arrays[kind] == null:
			continue
		# Los arrays empaquetados se copian al leerlos de un Array: hay que volver a guardarlos.
		var joined = into[kind]
		joined.append_array(arrays[kind])
		into[kind] = joined
	var indices := into[Mesh.ARRAY_INDEX] as PackedInt32Array
	for index: int in arrays[Mesh.ARRAY_INDEX]:
		indices.append(index + offset)
	into[Mesh.ARRAY_INDEX] = indices


static func _clear() -> void:
	_merged.clear()
	_cache_connected = false
