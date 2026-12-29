class_name DevastationVisual
extends Node

## JUG-070 (D255): cara y tronco destrozados con la malla abierta. Solo presentación: lo pide
## SoldierVisual al recibir `HealthComponent.amputated` con `LimbLoss.FACE` o `LimbLoss.TORSO`
## (con el contenido gráfico encendido) y no escribe nada de la simulación.
## - La malla del cuerpo es compartida por todos los soldados del modelo (D194). Al destrozado se
##   le da una copia propia sin los triángulos del agujero (los vértices se quedan, sólo cambian
##   los índices). La malla compartida no se toca.
## - El agujero: en la cara, por delante (y hacia la explosión), de la barbilla a los ojos, a
##   veces media cara; en el tronco, en el lado del pecho o el vientre que mira a la explosión.
##   Borde irregular (radio que varía con el ángulo).
## - Debajo, una cavidad de carne (cuenco irregular) y hueso (costillas o dientes) colgada del
##   hueso, en la capa del cuerpo: sólo asoma por el agujero.

const FACE_BONES: Array[String] = ["Head"]
## Sin la clavícula: en estos modelos también mueve la manga y el hombro.
const TORSO_BONES: Array[String] = ["Chest", "Spine"]
## Lo que se corta en el tronco: también la cadera (en el modelo rojo el chaleco va con ella).
const TORSO_CUT_BONES: Array[String] = ["Chest", "Spine", "Hips"]
## Hueso que lleva la cavidad de cada zona.
const FACE_ANCHOR: String = "Head"
const TORSO_ANCHOR: String = "Chest"
## Radio del agujero (m): cara y tronco (mínimo, máximo).
const FACE_RADIUS: Vector2 = Vector2(0.065, 0.08)
const TORSO_RADIUS: Vector2 = Vector2(0.10, 0.14)
## Media cara: el centro se corre a un lado esta parte de las veces y esta distancia (m).
const HALF_FACE_CHANCE: float = 0.5
const HALF_FACE_SHIFT: float = 0.035
## Altura del centro de la cara dentro de la cabeza (0 barbilla, 1 lo alto del casco).
const FACE_HEIGHT: float = 0.38
## Banda de alturas (m) donde se busca la superficie hacia la explosión.
const SURFACE_BAND: float = 0.03
## Tronco: la cara hacia la explosión pesa esto frente a «por delante» (la onda llega de lado).
const TORSO_FRONT_BIAS: float = 1.2
## Cara: «por delante» pesa esto frente a la explosión.
const FACE_FRONT_BIAS: float = 1.5
## Irregularidad del borde (parte del radio).
const EDGE_JITTER: float = 0.28
## La cavidad: semiejes (lateral, hacia dentro) en partes del radio. Su borde de arriba queda
## a la altura del borde del agujero (lo más hundido de la malla que queda alrededor) menos
## CAVITY_MARGIN (m): no sale por la superficie aunque la cara o el pecho sean curvos.
const CAVITY_LATERAL: float = 0.85
const CAVITY_INWARD: float = 0.8
const CAVITY_MARGIN: float = 0.006
## Lo que el tronco, como mucho, se va hacia el lado (componente z mínima de la dirección).
const TORSO_MIN_FRONT: float = 0.75
## El agujero del tronco se corre al azar hasta esto (m) hacia un lado.
const TORSO_SHIFT: float = 0.06
const FLESH_COLOR: Color = Color(0.30, 0.03, 0.03)
const DARK_FLESH_COLOR: Color = Color(0.14, 0.01, 0.01)
const BONE_COLOR: Color = Color(0.86, 0.82, 0.72)

static var _flesh: StandardMaterial3D
static var _bone: StandardMaterial3D

## Cuadro (de proceso) en que algún soldado rehízo su malla: como mucho uno por cuadro.
static var _rebuilt_frame: int = -1

var _skeleton: Skeleton3D
var _rng := RandomNumberGenerator.new()
## Agujeros hechos: {"zone", "center" (malla), "normal", "radius", "recess", "removed"
## (triángulos; 0 hasta rehacer la malla)}.
var _holes: Array[Dictionary] = []
## JUG-318: agujeros pedidos que faltan ubicar y el cálculo en marcha (en otro hilo).
var _asked: Array[Dictionary] = []
var _job: CarveJob


## Ubica los agujeros pedidos y recorta los triángulos de todos. `run` va en otro hilo: solo lee BodyMeshData y lo suyo.
class CarveJob extends RefCounted:
	var task: int = -1
	var body: Array[BodyMeshData] = []
	var asked: Array[Dictionary] = []
	var holes: Array[Dictionary] = []
	## Los nuevos, para colgarles la cavidad.
	var placed: Array[Dictionary] = []
	## Por pieza y superficie: los índices que quedan.
	var kept: Array = []

	func run() -> void:
		for ask in asked:
			var hole := DevastationVisual._place(body[0], ask)
			if hole.is_empty():
				continue
			hole.merge(ask)
			hole["removed"] = 0
			hole["recess"] = DevastationVisual._rim_recess(body[0], ask["cut_bones"], hole["center"], hole["normal"], ask["radius"])
			holes.append(hole)
			placed.append(hole)
		if not holes.is_empty():
			for data in body:
				kept.append(DevastationVisual._cut(data, holes))


func configure(skeleton: Skeleton3D, seed_value: int) -> void:
	_skeleton = skeleton
	_rng.seed = seed_value


func holes() -> Array[Dictionary]:
	return _holes


## Los agujeros se calculan en otro hilo (todos los pedidos a la vez) y la malla propia se cambia en un cuadro
## posterior, un soldado por cuadro: una explosión que destroza a varios no se nota de golpe.
func _process(_delta: float) -> void:
	if _job != null:
		if not WorkerThreadPool.is_task_completed(_job.task) or Engine.get_process_frames() == _rebuilt_frame:
			return
		_rebuilt_frame = Engine.get_process_frames()
		_finish()
	if _asked.is_empty():
		set_process(false)
	else:
		_start()


func _start() -> void:
	_job = _new_job()
	_job.task = WorkerThreadPool.add_task(_job.run, true, "cuerpo destrozado")


func _new_job() -> CarveJob:
	var job := CarveJob.new()
	for part in BodyMeshData.parts_of(_skeleton):
		var data := BodyMeshData.of(part, _skeleton)
		data.wait()
		job.body.append(data)
	job.asked = _asked.duplicate()
	_asked.clear()
	job.holes.assign(_holes.map(func(hole: Dictionary) -> Dictionary: return hole.duplicate()))
	return job


func _finish() -> void:
	var job := _job
	_job = null
	if job.task >= 0:
		WorkerThreadPool.wait_for_task_completion(job.task)
	_apply(job)


func _apply(job: CarveJob) -> void:
	_holes = job.holes
	for hole in job.placed:
		_add_cavity(hole["anchor"], hole["center"] + hole["normal"] * (hole["recess"] - CAVITY_MARGIN), hole["normal"],
			hole["radius"], hole["zone"] == LimbLoss.FACE)
	var parts := BodyMeshData.parts_of(_skeleton)
	for k in mini(job.kept.size(), parts.size()):
		parts[k].mesh = _carved_mesh(job.body[k], job.kept[k])


func _exit_tree() -> void:
	if _job != null and _job.task >= 0:
		WorkerThreadPool.wait_for_task_completion(_job.task)
		_job = null


## Abre la cara o el tronco (zona de LimbLoss) desde una explosión en `origin` (mundo).
func carve(zone: String, origin: Vector3) -> void:
	var same := func(hole: Dictionary) -> bool: return hole["zone"] == zone
	if _skeleton == null or _holes.any(same) or _asked.any(same) or (_job != null and _job.asked.any(same)):
		return
	var face := zone == LimbLoss.FACE
	if not face and zone != LimbLoss.TORSO:
		return
	var bones: Array[String] = FACE_BONES if face else TORSO_BONES
	var anchor := _skeleton.find_bone(FACE_ANCHOR if face else TORSO_ANCHOR)
	if anchor < 0:
		return
	var limits := FACE_RADIUS if face else TORSO_RADIUS
	var radius := _rng.randf_range(limits.x, limits.y)
	var phases := Vector2(_rng.randf() * TAU, _rng.randf() * TAU)
	var shift := 0.0
	if face and _rng.randf() < HALF_FACE_CHANCE:
		shift = HALF_FACE_SHIFT * (1.0 if _rng.randf() < 0.5 else -1.0)
	elif not face:
		shift = _rng.randf_range(-TORSO_SHIFT, TORSO_SHIFT)
	var parts := BodyMeshData.parts_of(_skeleton)
	if parts.is_empty():
		return
	# La explosión, en el espacio de reposo de la malla (por el hueso que lleva la cavidad), con la pose de ahora.
	var bind := _bind_pose(parts[0], _skeleton.get_bone_name(anchor))
	var to_rest := (_skeleton.global_transform * _skeleton.get_bone_global_pose(anchor) * bind).affine_inverse()
	var cut_bones: Array[String] = bones if face else TORSO_CUT_BONES
	_asked.append({"zone": zone, "bones": bones, "cut_bones": cut_bones, "anchor": anchor, "from": to_rest * origin,
		"height": FACE_HEIGHT if face else _rng.randf_range(0.35, 0.75), "shift": shift, "radius": radius, "phases": phases})
	set_process(true)


## Parte de los puntos del borde que quedan más hundidos que la cavidad (el resto la tapa).
const RIM_PERCENTILE: float = 0.2


## Cuánto se hunde (m, ≤ 0, a lo largo de la normal) la malla alrededor del borde del agujero:
## el percentil RIM_PERCENTILE de los puntos del borde, del más hundido al menos.
static func _rim_recess(data: BodyMeshData, bones: Array[String], center: Vector3, normal: Vector3, radius: float) -> float:
	var positions := data.positions
	var inside := _mask(data, bones)
	var depths: Array[float] = []
	for v in positions.size():
		if inside[v] == 0:
			continue
		var away := positions[v] - center
		var depth := away.dot(normal)
		var lateral := (away - normal * depth).length()
		if lateral > radius * 0.8 and lateral < radius * 1.3 and depth > -radius * 1.5:
			depths.append(depth)
	if depths.is_empty():
		return 0.0
	depths.sort()
	return minf(depths[int(depths.size() * RIM_PERCENTILE)], 0.0)


## Centro (en la malla de reposo) y normal del agujero; {} si la malla no tiene esos huesos.
static func _place(data: BodyMeshData, ask: Dictionary) -> Dictionary:
	var face: bool = ask["zone"] == LimbLoss.FACE
	var positions := data.positions
	var inside := _mask(data, ask["bones"])
	var low := INF
	var high := -INF
	var axis := Vector3.ZERO
	var count := 0
	for v in positions.size():
		if inside[v] == 0:
			continue
		low = minf(low, positions[v].y)
		high = maxf(high, positions[v].y)
		axis += positions[v]
		count += 1
	if count == 0:
		return {}
	axis /= count
	var toward: Vector3 = ask["from"] - axis
	toward.y = 0.0
	toward = toward.normalized() if toward.length() > 0.01 else Vector3.BACK
	var front := Vector3.BACK
	var direction := (toward + front * (FACE_FRONT_BIAS if face else TORSO_FRONT_BIAS)).normalized()
	# La cara es por delante (como mucho, de tres cuartos); el tronco, el pecho o el vientre (de
	# lado lo tapa el brazo).
	direction.z = maxf(direction.z, 0.55 if face else TORSO_MIN_FRONT)
	direction = Vector3(direction.x, 0.0, direction.z).normalized()
	var height := low + (high - low) * float(ask["height"])
	var best := -INF
	var center := Vector3.ZERO
	for v in positions.size():
		if inside[v] == 0 or absf(positions[v].y - height) > SURFACE_BAND:
			continue
		var flat := positions[v] - axis
		flat.y = 0.0
		# Lo más saliente en esa dirección, cerca de la línea que sale del eje (no un bolsillo de lado).
		var along := flat.dot(direction)
		var reach := along - 2.0 * (flat - direction * along).length()
		if reach > best:
			best = reach
			center = positions[v]
	if best == -INF:
		return {}
	center.y = height
	var side := Vector3.UP.cross(direction).normalized()
	center += side * float(ask["shift"])
	return {"center": center, "normal": direction}


## Índices de cada superficie de `data` sin los triángulos de los agujeros (los vértices se quedan).
static func _cut(data: BodyMeshData, holes: Array[Dictionary]) -> Array[PackedInt32Array]:
	var positions := data.positions
	var cuts: Array[Dictionary] = []
	for hole in holes:
		var normal: Vector3 = hole["normal"]
		var side := Vector3.UP.cross(normal).normalized()
		cuts.append({"hole": hole, "mask": _mask(data, hole["cut_bones"]), "side": side, "up": normal.cross(side).normalized()})
		hole["removed"] = 0
	var out: Array[PackedInt32Array] = []
	var offset := 0
	for arrays in data.surfaces:
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for t in range(0, indices.size(), 3):
			var a := offset + indices[t]
			var b := offset + indices[t + 1]
			var c := offset + indices[t + 2]
			var mid := (positions[a] + positions[b] + positions[c]) / 3.0
			var cut := false
			for entry in cuts:
				var hole: Dictionary = entry["hole"]
				var radius: float = hole["radius"]
				var away: Vector3 = mid - (hole["center"] as Vector3)
				# Rápido: lejos del todo (el borde irregular llega a radio × (1 + EDGE_JITTER)).
				if away.length_squared() > radius * radius * (1.0 + EDGE_JITTER) * (1.0 + EDGE_JITTER):
					continue
				var mask: PackedByteArray = entry["mask"]
				if mask[a] + mask[b] + mask[c] < 2:
					continue
				var phases: Vector2 = hole["phases"]
				var angle := Vector2(away.dot(entry["side"]), away.dot(entry["up"])).angle()
				var edge := radius * (1.0 + EDGE_JITTER * (0.6 * sin(3.0 * angle + phases.x)
					+ 0.4 * sin(5.0 * angle + phases.y)))
				# Sólo la capa de delante (no lo que hay al otro lado de la cabeza o del pecho).
				if away.length() < edge and away.dot(hole["normal"]) > -radius * 0.9:
					hole["removed"] = int(hole["removed"]) + 1
					cut = true
					break
			if cut:
				continue
			kept.append(indices[t])
			kept.append(indices[t + 1])
			kept.append(indices[t + 2])
		offset += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		out.append(kept)
	return out


## Malla propia: la compartida con los índices `kept`.
static func _carved_mesh(data: BodyMeshData, kept: Array[PackedInt32Array]) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for surface in data.surfaces.size():
		var arrays := data.surfaces[surface].duplicate()
		arrays[Mesh.ARRAY_INDEX] = kept[surface]
		mesh.add_surface_from_arrays(data.primitives[surface] as Mesh.PrimitiveType, arrays, [], {},
			data.formats[surface] & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
		mesh.surface_set_material(surface, data.materials[surface])
		mesh.surface_set_name(surface, data.surface_names[surface])
	BodyMeshData.share(mesh, data)
	return mesh


## La cavidad (carne y hueso) colgada de `anchor`; `top` es lo de más arriba del cuenco.
func _add_cavity(anchor: int, top: Vector3, normal: Vector3, radius: float, face: bool) -> void:
	var parts := BodyMeshData.parts_of(_skeleton)
	if parts.is_empty():
		return
	var bind := _bind_pose(parts[0], _skeleton.get_bone_name(anchor))
	var attachment := BoneAttachment3D.new()
	attachment.name = "Devastation_%s" % ("Face" if face else "Torso")
	_skeleton.add_child(attachment)
	attachment.bone_idx = anchor
	var layers := parts[0].layers
	var side := Vector3.UP.cross(normal).normalized()
	var up := normal.cross(side).normalized()
	var basis_rest := Basis(side, up, normal)
	var holder := Node3D.new()
	holder.name = "Cavity"
	holder.transform = bind * Transform3D(basis_rest, top)
	attachment.add_child(holder)
	var flesh := MeshInstance3D.new()
	flesh.name = "Flesh"
	flesh.mesh = _bowl(_rng)
	flesh.scale = Vector3(radius * CAVITY_LATERAL, radius * CAVITY_LATERAL, radius * CAVITY_INWARD)
	flesh.material_override = _flesh_material()
	flesh.layers = layers
	flesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(flesh)
	# Hueso: costillas rotas en el tronco; dientes y mandíbula en la cara.
	var rows := 3 if not face else 1
	for row in rows:
		var bar := MeshInstance3D.new()
		bar.name = "Bone"
		var box := BoxMesh.new()
		var length := radius * (_rng.randf_range(0.9, 1.6) if not face else 0.8)
		box.size = Vector3(length, radius * (0.1 if not face else 0.12), radius * 0.1)
		bar.mesh = box
		bar.material_override = _bone_material()
		bar.layers = layers
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var height := (float(row) - (rows - 1) * 0.5) * radius * 0.42 if not face else -radius * 0.35
		bar.position = Vector3(_rng.randf_range(-0.2, 0.2) * radius, height, -radius * CAVITY_INWARD * 0.3)
		bar.rotation = Vector3(0, 0, _rng.randf_range(-0.35, 0.35) if not face else 0.0)
		holder.add_child(bar)


## Cuenco de carne irregular: media esfera de radio 1 abierta hacia +z (hacia fuera del cuerpo),
## que se ve por dentro (hundida), con bultos, más oscura en el fondo. Una por agujero.
static func _bowl(rng: RandomNumberGenerator) -> ArrayMesh:
	const RINGS: int = 6
	const SEGMENTS: int = 16
	var lumps: Array[Vector3] = []
	for i in 6:
		lumps.append(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 0)).normalized())
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid: Array[PackedVector3Array] = []
	var shade: Array[PackedColorArray] = []
	for ring in RINGS + 1:
		# 0: el fondo; RINGS: el borde (z = 0).
		var polar := PI * 0.5 * float(ring) / RINGS
		var row := PackedVector3Array()
		var colors := PackedColorArray()
		for segment in SEGMENTS + 1:
			var around := TAU * float(segment % SEGMENTS) / SEGMENTS
			var dir := Vector3(sin(polar) * cos(around), sin(polar) * sin(around), -cos(polar))
			var bump := 0.0
			for lump in lumps:
				bump += maxf(dir.dot(lump), 0.0) ** 4.0
			# Los bultos hacia dentro del cuenco (hacia el centro), no hacia fuera del cuerpo.
			var lift := 0.22 * bump if ring < RINGS else 0.0
			row.append(dir * (1.0 - lift))
			var depth := 1.0 - float(ring) / RINGS
			colors.append(FLESH_COLOR.lerp(DARK_FLESH_COLOR, clampf(depth * 0.8 - bump * 0.4, 0.0, 1.0)))
		grid.append(row)
		shade.append(colors)
	for ring in RINGS:
		for segment in SEGMENTS:
			var quad: Array[Vector2i] = [Vector2i(ring, segment), Vector2i(ring + 1, segment),
				Vector2i(ring + 1, segment + 1), Vector2i(ring, segment), Vector2i(ring + 1, segment + 1),
				Vector2i(ring, segment + 1)]
			for corner in quad:
				tool.set_color(shade[corner.x][corner.y])
				tool.add_vertex(grid[corner.x][corner.y])
	tool.generate_normals()
	return tool.commit()


static func _bind_pose(part: MeshInstance3D, bone_name: String) -> Transform3D:
	var skin := part.skin
	for b in skin.get_bind_count():
		if String(skin.get_bind_name(b)) == bone_name:
			return skin.get_bind_pose(b)
	return Transform3D.IDENTITY


## 1 en los vértices cuyo hueso dominante está en `bones`.
static func _mask(data: BodyMeshData, bones: Array[String]) -> PackedByteArray:
	var names := data.bind_names
	var dominant := data.dominant
	var allowed := PackedByteArray()
	allowed.resize(names.size() + 1)
	for b in names.size():
		allowed[b] = 1 if bones.has(names[b]) else 0
	var mask := PackedByteArray()
	mask.resize(dominant.size())
	for v in dominant.size():
		var bone := dominant[v]
		mask[v] = allowed[bone] if bone >= 0 else 0
	return mask


## JUG-318: al cargar, los sombreadores de la carne y del hueso (compilarlos con la primera cavidad costaba 16 ms).
static func warm_up() -> void:
	_flesh_material().get_rid()
	_bone_material().get_rid()


static func _flesh_material() -> StandardMaterial3D:
	if _flesh == null:
		_flesh = StandardMaterial3D.new()
		_flesh.vertex_color_use_as_albedo = true
		_flesh.albedo_color = Color.WHITE
		_flesh.roughness = 0.55
		_flesh.metallic_specular = 0.45
		_flesh.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _flesh


static func _bone_material() -> StandardMaterial3D:
	if _bone == null:
		_bone = StandardMaterial3D.new()
		_bone.albedo_color = BONE_COLOR
		_bone.roughness = 0.7
	return _bone
