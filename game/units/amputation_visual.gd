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
## Triángulos de cada miembro en la malla de reposo ("malla|hueso" → Dictionary), compartidos.
static var _piece_cache: Dictionary = {}

var _skeleton: Skeleton3D
## Huesos encogidos (ids).
var _collapsed: Array[int] = []
var _zones: Array[String] = []


func configure(skeleton: Skeleton3D) -> void:
	_skeleton = skeleton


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
	var profile := BandageVisual._profile(_skeleton, bone, 0.0, 0.06)
	var total := 0.0
	for r in profile:
		total += r
	var radius := total / maxf(profile.size(), 1) * CAP_RADIUS_SHARE
	# La manga se hincha en el codo (el contorno se mide en reposo): los brazos, más finos.
	var limit := ARM_CAP_RADIUS_MAX if _skeleton.get_bone_name(bone).begins_with("Arm") \
		or _skeleton.get_bone_name(bone).begins_with("Hand") else 0.1
	return clampf(radius, 0.025, limit) if radius > 0.0 else CAP_RADIUS_FALLBACK


## El trozo arrancado como cuerpo rígido, con la pose actual y el material del cuerpo.
func _spawn_piece(bone: int, origin: Vector3, world: Node) -> void:
	var source := _piece_source(bone)
	if source.is_empty():
		return
	var part: MeshInstance3D = source["part"]
	var skin: Skin = part.skin
	var vertices: PackedVector3Array = source["vertices"]
	var normals: PackedVector3Array = source["normals"]
	var binds: PackedInt32Array = source["bones"]
	var weights: PackedFloat32Array = source["weights"]
	var per: int = source["per"]
	# Matriz de cada hueso de la piel: pose actual × pose de unión (de la malla al hueso).
	var matrices: Array[Transform3D] = []
	for b in skin.get_bind_count():
		var id := skin.get_bind_bone(b)
		if id < 0:
			id = _skeleton.find_bone(skin.get_bind_name(b))
		matrices.append(_skeleton.get_bone_global_pose(id) * skin.get_bind_pose(b) if id >= 0 else Transform3D.IDENTITY)
	var to_world := _skeleton.global_transform
	var posed := PackedVector3Array()
	var posed_normals := PackedVector3Array()
	posed.resize(vertices.size())
	posed_normals.resize(vertices.size())
	var center := Vector3.ZERO
	for v in vertices.size():
		var p := Vector3.ZERO
		var n := Vector3.ZERO
		for k in per:
			var w := weights[v * per + k]
			if w <= 0.0:
				continue
			var m := matrices[binds[v * per + k]]
			p += m * vertices[v] * w
			n += m.basis * normals[v] * w
		p = to_world * p
		posed[v] = p
		posed_normals[v] = (to_world.basis * n).normalized()
		center += p
	center /= maxf(vertices.size(), 1)
	var bounds := AABB(posed[0] - center, Vector3.ZERO)
	for v in posed.size():
		posed[v] -= center
		bounds = bounds.expand(posed[v])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = posed
	arrays[Mesh.ARRAY_NORMAL] = posed_normals
	arrays[Mesh.ARRAY_TEX_UV] = source["uvs"]
	arrays[Mesh.ARRAY_INDEX] = source["indices"]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, source["material"])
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
	var joint := to_world * _skeleton.get_bone_global_pose(bone).origin
	var cut := MeshInstance3D.new()
	var flesh := SphereMesh.new()
	var radius := _limb_radius(bone)
	flesh.radius = radius
	flesh.height = radius * 2.0 * CAP_DEPTH
	flesh.radial_segments = 10
	flesh.rings = 5
	flesh.material = _flesh_material()
	cut.mesh = flesh
	cut.position = joint - center
	piece.add_child(cut)
	world.add_child(piece)
	piece.global_position = center
	var away := center - origin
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


## Triángulos del miembro (`bone` y sus hijos) en la malla de reposo de la parte con piel que lo
## tiene; {} si no hay. Se guarda por malla y hueso.
func _piece_source(bone: int) -> Dictionary:
	var subtree := {}
	var pending: Array[int] = [bone]
	while not pending.is_empty():
		var b: int = pending.pop_back()
		subtree[_skeleton.get_bone_name(b)] = true
		for child in _skeleton.get_bone_children(b):
			pending.append(child)
	for child in _skeleton.get_children():
		var part := child as MeshInstance3D
		if part == null or part.skin == null or not (part.mesh is ArrayMesh) or not part.visible:
			continue
		var key := "%d|%s" % [part.mesh.get_instance_id(), _skeleton.get_bone_name(bone)]
		if _piece_cache.has(key):
			var cached: Dictionary = _piece_cache[key]
			if cached.is_empty():
				continue
			var hit := cached.duplicate()
			hit["part"] = part
			return hit
		var found := _extract(part, subtree)
		_piece_cache[key] = found
		if not found.is_empty():
			var hit := found.duplicate()
			hit["part"] = part
			return hit
	return {}


static func _extract(part: MeshInstance3D, subtree: Dictionary) -> Dictionary:
	var skin := part.skin
	var in_limb := {}
	for b in skin.get_bind_count():
		if subtree.has(String(skin.get_bind_name(b))):
			in_limb[b] = true
	if in_limb.is_empty():
		return {}
	var mesh := part.mesh as ArrayMesh
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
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
			"material": part.get_active_material(surface)}
	return {}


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
