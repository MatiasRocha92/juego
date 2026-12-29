class_name BodyMeshData
extends RefCounted

## JUG-318 (D632): lo que hace falta de la malla de un cuerpo para arrancarle un miembro o abrirle la cara o el tronco:
## los datos de la malla (leerlos de la placa la frena), los triángulos de cada miembro, su radio en el corte y el hueso
## que manda en cada vértice. Se lee una vez por modelo, al armar el primer soldado, y se calcula en otro hilo: antes se
## hacía en el momento, por cada miembro de cada soldado (8 a 15 ms cada uno). Todos los del modelo lo comparten y nadie
## lo cambia. Solo presentación.

## Vértice de cada superficie: arreglos, formato, tipo, material y nombre.
var surfaces: Array[Array] = []
var formats: PackedInt64Array = []
var primitives: PackedInt32Array = []
var materials: Array[Material] = []
var surface_names: PackedStringArray = []
## Por hueso de la piel: nombre, pose de unión e id en el esqueleto.
var bind_names: PackedStringArray = []
var bind_poses: Array[Transform3D] = []
var bind_bones: PackedInt32Array = []
## Calculado: posición de reposo y hueso dominante de cada vértice (DevastationVisual).
var positions := PackedVector3Array()
var dominant := PackedInt32Array()
## Hueso → triángulos del miembro (AmputationVisual; vacío si no tiene).
var pieces: Dictionary = {}
## Hueso → radio por sector donde empieza el miembro (0: sin vértices ahí).
var cut_radii: Dictionary = {}

var _limbs: Dictionary = {}
var _task: int = -1

static var _by_model: Dictionary = {}
static var _by_mesh: Dictionary = {}
static var _cache_connected: bool = false


## Prepara las mallas con piel de `skeleton`, del modelo `model` (ruta de su escena).
static func prepare(skeleton: Skeleton3D, model: String) -> void:
	if not GoreSettings.is_enabled() or not skeleton.is_inside_tree():
		return
	for part in parts_of(skeleton):
		of(part, skeleton, "%s|%s" % [model, part.name])


## Los datos de la malla de `part`. Si nadie la preparó, se leen ahora. `model` vacío: solo para esta malla.
static func of(part: MeshInstance3D, skeleton: Skeleton3D, model: String = "") -> BodyMeshData:
	var id := part.mesh.get_instance_id()
	if _by_mesh.has(id):
		return _by_mesh[id]
	var data: BodyMeshData = _by_model.get(model) if not model.is_empty() else null
	if data == null:
		if not _cache_connected and skeleton.is_inside_tree():
			skeleton.get_tree().root.tree_exiting.connect(_clear, CONNECT_ONE_SHOT)
			_cache_connected = true
		data = BodyMeshData.new()
		data._read(part, skeleton)
		data._task = WorkerThreadPool.add_task(data._compute, false, "malla de cuerpo")
		if not model.is_empty():
			_by_model[model] = data
	_by_mesh[id] = data
	return data


## `mesh` es una copia recortada de la malla de `data`: se sigue usando la entera.
static func share(mesh: ArrayMesh, data: BodyMeshData) -> void:
	_by_mesh[mesh.get_instance_id()] = data


static func parts_of(skeleton: Skeleton3D) -> Array[MeshInstance3D]:
	var parts: Array[MeshInstance3D] = []
	for child in skeleton.get_children():
		var part := child as MeshInstance3D
		if part != null and part.skin != null and part.mesh is ArrayMesh and part.visible:
			parts.append(part)
	return parts


## Espera lo calculado en el otro hilo (solo si se pide apenas cargado). Llamar en el hilo principal.
func wait() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## Índice en la piel del hueso `bone_name`, o -1.
func bind_of(bone_name: String) -> int:
	return bind_names.find(bone_name)


func _read(part: MeshInstance3D, skeleton: Skeleton3D) -> void:
	var skin := part.skin
	for b in skin.get_bind_count():
		var bone := skin.get_bind_bone(b)
		if bone < 0:
			bone = skeleton.find_bone(skin.get_bind_name(b))
		var called := String(skin.get_bind_name(b))
		bind_names.append(called if not called.is_empty() or bone < 0 else skeleton.get_bone_name(bone))
		bind_bones.append(bone)
		bind_poses.append(skin.get_bind_pose(b))
	var mesh := part.mesh as ArrayMesh
	for surface in mesh.get_surface_count():
		surfaces.append(mesh.surface_get_arrays(surface))
		formats.append(mesh.surface_get_format(surface))
		primitives.append(mesh.surface_get_primitive_type(surface))
		materials.append(part.get_active_material(surface))
		surface_names.append(mesh.surface_get_name(surface))
	for zone: String in AmputationVisual.ZONES:
		var bone := skeleton.find_bone(AmputationVisual.ZONES[zone]["bone"])
		if bone < 0:
			continue
		var subtree := {}
		var pending: Array[int] = [bone]
		while not pending.is_empty():
			var b: int = pending.pop_back()
			subtree[skeleton.get_bone_name(b)] = true
			pending.append_array(skeleton.get_bone_children(b))
		_limbs[skeleton.get_bone_name(bone)] = subtree


## En otro hilo: solo lee lo copiado en _read y escribe en este objeto, que nadie mira hasta wait().
func _compute() -> void:
	for arrays in surfaces:
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		positions.append_array(vertices)
		if arrays[Mesh.ARRAY_BONES] == null:
			for v in vertices.size():
				dominant.append(-1)
			continue
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		@warning_ignore("integer_division")
		var per := bones.size() / maxi(vertices.size(), 1)
		for v in vertices.size():
			var best := -1
			var weight := 0.0
			for k in per:
				if weights[v * per + k] > weight:
					weight = weights[v * per + k]
					best = bones[v * per + k]
			dominant.append(best if best < bind_names.size() else -1)
	for bone_name: String in _limbs:
		pieces[bone_name] = AmputationVisual.extract(self, _limbs[bone_name])
		cut_radii[bone_name] = BandageVisual.radii(self, bind_of(bone_name), AmputationVisual.CUT_FROM, AmputationVisual.CUT_TO)


static func _clear() -> void:
	for data: BodyMeshData in _by_mesh.values() + _by_model.values():
		data.wait()
	_by_mesh.clear()
	_by_model.clear()
	_cache_connected = false
