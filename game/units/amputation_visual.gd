class_name AmputationVisual
extends SkeletonModifier3D

## JUG-066 (D250): el miembro arrancado que se ve. Solo presentación: lee
## `HealthComponent.amputated` (vía SoldierVisual) y no escribe nada de la simulación.
## - El hueso del miembro (y con él sus hijos) se encoge a casi nada en cada cuadro después de
##   la animación y del ragdoll (este modificador va el último): la malla unida del cuerpo
##   (D194/D196) pierde ese trozo sin tocar la malla ni el material, que comparten todos.
## - El muñón: una tapa (carne y hueso) colgada del hueso padre, donde empieza el miembro.
## - El trozo: los triángulos del miembro (peso ≥ PIECE_MIN_WEIGHT en el hueso o sus hijos), con
##   la pose de ese momento, como RigidBody3D en la capa del ragdoll (no lo notan balas, vista ni
##   soldados) lanzado desde la explosión. Como mucho MAX_PIECES en el mundo (se quitan los más
##   viejos).
## - El ragdoll pierde los cuerpos del miembro (`ragdoll_bones`).

## Zona (ExplosionService.AMPUTATION_ZONES) → hueso que se pierde y cuerpos del ragdoll que sobran.
const ZONES: Dictionary = {
	"foot_left": {"bone": "Foot.L", "ragdoll": ["Foot.L"]},
	"foot_right": {"bone": "Foot.R", "ragdoll": ["Foot.R"]},
	"shin_left": {"bone": "LegLower.L", "ragdoll": ["LegLower.L", "Foot.L"]},
	"shin_right": {"bone": "LegLower.R", "ragdoll": ["LegLower.R", "Foot.R"]},
	"hand_left": {"bone": "Hand.L", "ragdoll": []},
	"hand_right": {"bone": "Hand.R", "ragdoll": []},
	"forearm_left": {"bone": "ArmLower.L", "ragdoll": ["ArmLower.L"]},
	"forearm_right": {"bone": "ArmLower.R", "ragdoll": ["ArmLower.R"]},
	# JUG-068 (D252): destrozo y gran calibre: desde el muslo (encima de la rodilla) y el brazo
	# entero desde el hombro.
	"thigh_left": {"bone": "LegUpper.L", "ragdoll": ["LegUpper.L", "LegLower.L", "Foot.L"]},
	"thigh_right": {"bone": "LegUpper.R", "ragdoll": ["LegUpper.R", "LegLower.R", "Foot.R"]},
	"upper_arm_left": {"bone": "ArmUpper.L", "ragdoll": ["ArmUpper.L", "ArmLower.L"]},
	"upper_arm_right": {"bone": "ArmUpper.R", "ragdoll": ["ArmUpper.R", "ArmLower.R"]},
}
const COLLAPSED_SCALE: float = 0.001
const PIECE_MIN_WEIGHT: float = 0.5
const MAX_PIECES: int = 32
## El trozo sale a esto (m/s) desde la explosión, algo hacia arriba, y girando (rad/s).
const PIECE_SPEED: float = 5.0
const PIECE_UP_SPEED: float = 2.5
const PIECE_SPIN: float = 8.0
const PIECE_MASS: float = 3.0
const RAGDOLL_LAYER: int = 4
const WORLD_LAYER: int = 1
## La tapa del muñón: grosor relativo al radio, y radio del hueso relativo al del miembro.
const CAP_DEPTH: float = 0.45
const BONE_RADIUS: float = 0.22
const CAP_RADIUS_FALLBACK: float = 0.06
## La tapa, algo más estrecha que la ropa medida (el corte queda dentro del pantalón o la manga).
const CAP_RADIUS_SHARE: float = 0.85
const ARM_CAP_RADIUS_MAX: float = 0.045
const FLESH_COLOR: Color = Color(0.32, 0.03, 0.03)
const BONE_COLOR: Color = Color(0.86, 0.82, 0.72)

static var _flesh: StandardMaterial3D
static var _bone: StandardMaterial3D
## Trozos de todos los soldados, del más viejo al más nuevo.
## Sin tipo: puede tener trozos ya liberados (se cerró el laboratorio) y un Array[RigidBody3D] no
## los admite.
static var _pieces: Array = []
## Tramo del hueso (m) donde se mide el radio del corte.
const CUT_FROM: float = 0.0
const CUT_TO: float = 0.06
## JUG-318: trozos que entran al mundo por cuadro, entre todos los soldados (una explosión arranca decenas a la vez).
const PIECES_PER_FRAME: int = 3
static var _added_frame: int = -1
static var _added: int = 0
## Trozos cuya pose se está calculando en otro hilo.
var _posing: Array[PieceJob] = []


## JUG-318: la pose de un trozo en el momento en que se arranca. `run` va en otro hilo: solo toca lo suyo.
class PieceJob extends RefCounted:
	var task: int = -1
	var source: Dictionary
	var material: Material
	var matrices: Array[Transform3D] = []
	var to_world: Transform3D
	var joint: Vector3
	var radius: float
	var origin: Vector3
	var world: Node
	var posed := PackedVector3Array()
	var normals := PackedVector3Array()
	var center := Vector3.ZERO
	var bounds := AABB()

	func run() -> void:
		var vertices: PackedVector3Array = source["vertices"]
		var rest_normals: PackedVector3Array = source["normals"]
		var binds: PackedInt32Array = source["bones"]
		var weights: PackedFloat32Array = source["weights"]
		var per: int = source["per"]
		posed.resize(vertices.size())
		normals.resize(vertices.size())
		for v in vertices.size():
			var p := Vector3.ZERO
			var n := Vector3.ZERO
			for k in per:
				var w := weights[v * per + k]
				if w <= 0.0:
					continue
				var m := matrices[binds[v * per + k]]
				p += m * vertices[v] * w
				n += m.basis * rest_normals[v] * w
			p = to_world * p
			posed[v] = p
			normals[v] = (to_world.basis * n).normalized()
			center += p
		center /= maxf(vertices.size(), 1)
		bounds = AABB(posed[0] - center, Vector3.ZERO)
		for v in posed.size():
			posed[v] -= center
			bounds = bounds.expand(posed[v])

var _skeleton: Skeleton3D
## Huesos encogidos (ids).
var _collapsed: Array[int] = []
var _zones: Array[String] = []


func configure(skeleton: Skeleton3D) -> void:
	_skeleton = skeleton
	set_process(false)


## Le falta `zone` desde una explosión en `origin`; el trozo va a `world` (null: sin trozo).
func amputate(zone: String, origin: Vector3, world: Node) -> void:
	if not ZONES.has(zone) or _zones.has(zone) or _skeleton == null:
		return
	var bone := _skeleton.find_bone(ZONES[zone]["bone"])
	if bone < 0:
		return
	_zones.append(zone)
	# El trozo, con la pose de ahora (antes de encogerlo).
	if world != null and world.is_inside_tree():
		_spawn_piece(bone, origin, world)
	_collapsed.append(bone)
	_add_stump(bone)
	active = true


func zones() -> Array[String]:
	return _zones


## Cuerpos del ragdoll que ya no tienen miembro.
func ragdoll_bones() -> Array[String]:
	var bones: Array[String] = []
	for zone in _zones:
		for bone: String in ZONES[zone]["ragdoll"]:
			bones.append(bone)
	return bones


func _process_modification_with_delta(_delta: float) -> void:
	for bone in _collapsed:
		_skeleton.set_bone_pose_scale(bone, Vector3.ONE * COLLAPSED_SCALE)


## La tapa del muñón, en el hueso padre a la altura donde empieza el miembro.
func _add_stump(bone: int) -> void:
	var parent := _skeleton.get_bone_parent(bone)
	if parent < 0:
		return
	var attachment := BoneAttachment3D.new()
	attachment.name = "Stump_%s" % _skeleton.get_bone_name(bone)
	_skeleton.add_child(attachment)
	attachment.bone_idx = parent
	# Donde empieza el miembro, en el espacio del padre, mirando por el eje del miembro.
	var local := _skeleton.get_bone_global_rest(parent).affine_inverse() * _skeleton.get_bone_global_rest(bone)
	var radius := _limb_radius(bone)
	var cap := MeshInstance3D.new()
	var flesh := SphereMesh.new()
	flesh.radius = radius
	flesh.height = radius * 2.0 * CAP_DEPTH
	flesh.radial_segments = 12
	flesh.rings = 6
	flesh.material = _flesh_material()
	cap.mesh = flesh
	cap.position = local.origin
	cap.basis = local.basis.orthonormalized()
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	attachment.add_child(cap)
	var stick := MeshInstance3D.new()
	var shaft := CylinderMesh.new()
	shaft.top_radius = radius * BONE_RADIUS
	shaft.bottom_radius = radius * BONE_RADIUS
	shaft.height = radius * 0.9
	shaft.radial_segments = 8
	shaft.material = _bone_material()
	stick.mesh = shaft
	stick.position = Vector3(0, radius * 0.2, 0)
	stick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cap.add_child(stick)


## Radio del miembro donde empieza (de la malla), o CAP_RADIUS_FALLBACK.
func _limb_radius(bone: int) -> float:
	var found: Array[PackedFloat32Array] = []
	for part in BodyMeshData.parts_of(_skeleton):
		var data := BodyMeshData.of(part, _skeleton)
		data.wait()
		if data.cut_radii.has(_skeleton.get_bone_name(bone)):
			found.append(data.cut_radii[_skeleton.get_bone_name(bone)])
	var profile := BandageVisual._filled(found)
	var total := 0.0
	for r in profile:
		total += r
	var radius := total / maxf(profile.size(), 1) * CAP_RADIUS_SHARE
	# La manga se hincha en el codo (el contorno se mide en reposo): los brazos, más finos.
	var limit := ARM_CAP_RADIUS_MAX if _skeleton.get_bone_name(bone).begins_with("Arm") \
		or _skeleton.get_bone_name(bone).begins_with("Hand") else 0.1
	return clampf(radius, 0.025, limit) if radius > 0.0 else CAP_RADIUS_FALLBACK


## El trozo arrancado: guarda la pose de ahora y la aplica a la malla en otro hilo; entra al mundo uno o dos cuadros
## después (`_process`).
func _spawn_piece(bone: int, origin: Vector3, world: Node) -> void:
	for part in BodyMeshData.parts_of(_skeleton):
		var data := BodyMeshData.of(part, _skeleton)
		data.wait()
		var source: Dictionary = data.pieces.get(_skeleton.get_bone_name(bone), {})
		if source.is_empty():
			continue
		var job := PieceJob.new()
		job.source = source
		job.material = data.materials[source["surface"]]
		# Matriz de cada hueso de la piel: pose actual × pose de unión (de la malla al hueso).
		for b in data.bind_poses.size():
			var id := data.bind_bones[b]
			job.matrices.append(_skeleton.get_bone_global_pose(id) * data.bind_poses[b] if id >= 0 else Transform3D.IDENTITY)
		job.to_world = _skeleton.global_transform
		job.joint = job.to_world * _skeleton.get_bone_global_pose(bone).origin
		job.radius = _limb_radius(bone)
		job.origin = origin
		job.world = world
		job.task = WorkerThreadPool.add_task(job.run, true, "miembro arrancado")
		_posing.append(job)
		set_process(true)
		return


func _process(_delta: float) -> void:
	var frame := Engine.get_process_frames()
	if frame != _added_frame:
		_added_frame = frame
		_added = 0
	while not _posing.is_empty() and _added < PIECES_PER_FRAME:
		var job := _posing[0]
		if job.task >= 0:
			if not WorkerThreadPool.is_task_completed(job.task):
				return
			WorkerThreadPool.wait_for_task_completion(job.task)
		_posing.pop_front()
		if is_instance_valid(job.world) and job.world.is_inside_tree():
			_added += 1
			_add_piece(job)
	if _posing.is_empty():
		set_process(false)


func _exit_tree() -> void:
	for job in _posing:
		if job.task >= 0:
			WorkerThreadPool.wait_for_task_completion(job.task)
			job.task = -1


## El trozo ya con su pose, como cuerpo rígido con el material del cuerpo.
func _add_piece(job: PieceJob) -> void:
	var source := job.source
	var world := job.world
	var center := job.center
	var bounds := job.bounds
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = job.posed
	arrays[Mesh.ARRAY_NORMAL] = job.normals
	arrays[Mesh.ARRAY_TEX_UV] = source["uvs"]
	arrays[Mesh.ARRAY_INDEX] = source["indices"]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, job.material)
	var piece := RigidBody3D.new()
	piece.name = "AmputatedPiece"
	piece.collision_layer = RAGDOLL_LAYER
	# Solo el escenario: al salir está metido en el ragdoll del soldado y se frenaría contra él.
	piece.collision_mask = WORLD_LAYER
	piece.mass = PIECE_MASS
	piece.angular_damp = 1.0
	var view := MeshInstance3D.new()
	view.mesh = mesh
	piece.add_child(view)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = bounds.size.max(Vector3.ONE * 0.04)
	shape.shape = box
	shape.position = bounds.get_center()
	piece.add_child(shape)
	# La tapa del corte, donde se unía (el principio del hueso).
	var cut := MeshInstance3D.new()
	var flesh := SphereMesh.new()
	flesh.radius = job.radius
	flesh.height = job.radius * 2.0 * CAP_DEPTH
	flesh.radial_segments = 10
	flesh.rings = 5
	flesh.material = _flesh_material()
	cut.mesh = flesh
	cut.position = job.joint - center
	piece.add_child(cut)
	world.add_child(piece)
	piece.global_position = center
	var away := center - job.origin
	away.y = 0.0
	away = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
	piece.linear_velocity = away * PIECE_SPEED + Vector3.UP * PIECE_UP_SPEED
	var spin := away.cross(Vector3.UP)
	piece.angular_velocity = (spin if spin.length() > 0.01 else Vector3.RIGHT) * -PIECE_SPIN
	var alive: Array = []
	for old: Variant in _pieces:
		if is_instance_valid(old):
			alive.append(old)
	alive.append(piece)
	while alive.size() > MAX_PIECES:
		(alive.pop_front() as Node).queue_free()
	_pieces = alive


## Triángulos del miembro (los huesos de `subtree`) en la malla de reposo `data`; {} si no los tiene. Lo llama
## BodyMeshData en otro hilo.
static func extract(data: BodyMeshData, subtree: Dictionary) -> Dictionary:
	var in_limb := {}
	for b in data.bind_names.size():
		if subtree.has(data.bind_names[b]):
			in_limb[b] = true
	if in_limb.is_empty():
		return {}
	for surface in data.surfaces.size():
		var arrays := data.surfaces[surface]
		if arrays[Mesh.ARRAY_BONES] == null or arrays[Mesh.ARRAY_INDEX] == null:
			continue
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		if vertices.is_empty() or bones.is_empty() or indices.is_empty():
			continue
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var per := bones.size() / vertices.size()
		var limb_weight := PackedFloat32Array()
		limb_weight.resize(vertices.size())
		for v in vertices.size():
			var w := 0.0
			for k in per:
				if in_limb.has(bones[v * per + k]):
					w += weights[v * per + k]
			limb_weight[v] = w
		var remap := {}
		var out_vertices := PackedVector3Array()
		var out_normals := PackedVector3Array()
		var out_uvs := PackedVector2Array()
		var out_bones := PackedInt32Array()
		var out_weights := PackedFloat32Array()
		var out_indices := PackedInt32Array()
		for t in range(0, indices.size(), 3):
			var a := indices[t]
			var b := indices[t + 1]
			var c := indices[t + 2]
			if limb_weight[a] < PIECE_MIN_WEIGHT or limb_weight[b] < PIECE_MIN_WEIGHT or limb_weight[c] < PIECE_MIN_WEIGHT:
				continue
			for v: int in [a, b, c]:
				if not remap.has(v):
					remap[v] = out_vertices.size()
					out_vertices.append(vertices[v])
					out_normals.append(normals[v] if not normals.is_empty() else Vector3.UP)
					out_uvs.append(uvs[v] if not uvs.is_empty() else Vector2.ZERO)
					for k in per:
						out_bones.append(bones[v * per + k])
						out_weights.append(weights[v * per + k])
				out_indices.append(remap[v])
		if out_indices.is_empty():
			continue
		return {"vertices": out_vertices, "normals": out_normals, "uvs": out_uvs, "bones": out_bones,
			"weights": out_weights, "indices": out_indices, "per": per,
			"surface": surface}
	return {}


## JUG-318: al cargar, los sombreadores de la carne y del hueso (ver DevastationVisual.warm_up).
static func warm_up() -> void:
	_flesh_material().get_rid()
	_bone_material().get_rid()


static func _flesh_material() -> StandardMaterial3D:
	if _flesh == null:
		_flesh = StandardMaterial3D.new()
		_flesh.albedo_color = FLESH_COLOR
		_flesh.roughness = 0.35
		_flesh.metallic_specular = 0.6
	return _flesh


static func _bone_material() -> StandardMaterial3D:
	if _bone == null:
		_bone = StandardMaterial3D.new()
		_bone.albedo_color = BONE_COLOR
		_bone.roughness = 0.7
	return _bone
