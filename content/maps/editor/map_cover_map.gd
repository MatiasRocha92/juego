class_name MapCoverMap
extends Node3D
## JUG-166 (C-10, D363): mapa de cobertura del creador. Para cada casilla alrededor de un centro dice
## cuánto protege el lugar a un soldado (con la postura elegida) del fuego que llega desde DIRECTIONS
## direcciones: por cada una, la línea del pecho del soldado al pecho de un tirador parado a
## THREAT_DISTANCE m (sobre el terreno de allá); se mira solo su primer tramo, hasta REACH m, con la máscara
## de la vista y del tiro del juego (WORLD). Así el fuego llega casi horizontal: el borde de un pozo, de una
## trinchera o una loma cubren; una ladera pareja no.
## - Lo macizo (terreno, casas, muros, sacos, troncos) protege: el rayo se corta.
## - Lo que una bala atraviesa (vallas, paredes finas: LineOfFire.PENETRABLE_META) solo tapa: se mira lo que
##   hay detrás (hasta MAX_PIERCE piezas).
## - El pasto alto no cuenta: en el juego no tapa (PerceptionService).
## Clases: cubierto (COVERED_MIN o más direcciones protegidas: trinchera, cráter, interior), protegido de
## algún lado, solo tapado y campo abierto. Las casillas dentro de algo macizo no se pintan. No se guarda
## en el mapa. Hilo principal (consultas de física).

signal changed

const DIRECTIONS: int = 8
const REACH: float = 4.0
const THREAT_DISTANCE: float = 30.0
const COVERED_MIN: int = 5
const MAX_PIERCE: int = 3
const MAX_CELLS_PER_SIDE: int = 150
const MIN_STEP: float = 1.0
const MIN_RANGE: float = 10.0
const MAX_RANGE: float = 150.0
const OVERLAY_LIFT: float = 0.12
## Clase de una casilla.
const OUTSIDE: int = 0
const OPEN: int = 1
const CONCEALED: int = 2
const SIDE: int = 3
const COVERED: int = 4
const CLASS_COLORS: Dictionary = {OPEN: Color(0.92, 0.18, 0.12, 0.42), CONCEALED: Color(0.98, 0.82, 0.15, 0.42),
	SIDE: Color(0.55, 0.85, 0.3, 0.42), COVERED: Color(0.1, 0.55, 0.25, 0.5)}
const CLASS_NAMES: Dictionary = {OPEN: "Campo abierto", CONCEALED: "Solo tapado (las balas pasan)",
	SIDE: "Protegido de algún lado", COVERED: "Cubierto (de casi todos lados)"}
const MARKER_COLOR: Color = Color(0.3, 0.75, 1.0)

var map: MapData
## Centro del cálculo (sobre el terreno); INF: ninguno.
var center: Vector3 = Vector3.INF
var stance: int = Posture.Stance.CROUCHED
var range_m: float = 40.0
var step: float = MIN_STEP
var cells_per_side: int = 0
## Centro (x, z) de la casilla (0, 0).
var origin := Vector2.ZERO
## Por casilla: clase, direcciones protegidas y direcciones solo tapadas.
var classes := PackedByteArray()
var protected_dirs := PackedByteArray()
var concealed_dirs := PackedByteArray()
## Casillas de cada clase.
var counts: Dictionary = {}
var _query: PhysicsRayQueryParameters3D
var _point_query: PhysicsPointQueryParameters3D
var _overlay: MeshInstance3D
var _marker: MeshInstance3D


func _ready() -> void:
	_overlay = MeshInstance3D.new()
	_overlay.name = "Overlay"
	_overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.render_priority = 1
	_overlay.material_override = material
	add_child(_overlay)
	_marker = MeshInstance3D.new()
	_marker.name = "Marker"
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.25
	cylinder.bottom_radius = 0.25
	cylinder.height = 2.0
	_marker.mesh = cylinder
	var marker_material := StandardMaterial3D.new()
	marker_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker_material.albedo_color = MARKER_COLOR
	_marker.material_override = marker_material
	_marker.visible = false
	add_child(_marker)
	_clear_counts()


func is_active() -> bool:
	return center.is_finite()


## Pone el centro en `point`. No calcula: falta `compute`.
func set_center(point: Vector3) -> void:
	if map == null or not point.is_finite() or not map.contains(point):
		return
	center = Vector3(point.x, map.height_at(point), point.z)
	_refresh_marker()


func clear() -> void:
	center = Vector3.INF
	classes = PackedByteArray()
	protected_dirs = PackedByteArray()
	concealed_dirs = PackedByteArray()
	cells_per_side = 0
	_clear_counts()
	if _overlay != null:
		_overlay.mesh = null
	_refresh_marker()
	changed.emit()


func _clear_counts() -> void:
	counts = {OPEN: 0, CONCEALED: 0, SIDE: 0, COVERED: 0}


## Pecho del soldado parado en `ground` (pie sobre el terreno) con la postura elegida.
func chest_at(ground: Vector3) -> Vector3:
	return Vector3(ground.x, map.height_at(ground) + float(Posture.AIM_HEIGHTS[stance]), ground.z)


## Lo que hay en una casilla: {class, protected, concealed} (class OUTSIDE si está dentro de algo macizo).
func evaluate(space: PhysicsDirectSpaceState3D, ground: Vector3) -> Dictionary:
	var from := chest_at(ground)
	if _inside_solid(space, from):
		return {"class": OUTSIDE, "protected": 0, "concealed": 0}
	var protected := 0
	var concealed := 0
	for k in DIRECTIONS:
		var angle := TAU * k / DIRECTIONS
		var far := Vector3(ground.x + cos(angle) * THREAT_DISTANCE, 0, ground.z + sin(angle) * THREAT_DISTANCE)
		var shooter := Vector3(far.x, map.height_at(far) + float(Posture.AIM_HEIGHTS[Posture.Stance.STANDING]), far.z)
		var to := from + (shooter - from) * (REACH / THREAT_DISTANCE)
		match _ray(space, from, to):
			SIDE:
				protected += 1
			CONCEALED:
				concealed += 1
	var kind := OPEN
	if protected >= COVERED_MIN:
		kind = COVERED
	elif protected > 0:
		kind = SIDE
	elif concealed > 0:
		kind = CONCEALED
	return {"class": kind, "protected": protected, "concealed": concealed}


## SIDE si algo macizo corta el rayo, CONCEALED si solo lo cortan cosas que las balas atraviesan, OPEN si
## nada.
func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> int:
	if _query == null:
		_query = PhysicsRayQueryParameters3D.create(from, to, PerceptionService.VISION_MASK)
	_query.from = from
	_query.to = to
	_query.exclude = []
	var pierced: Array[RID] = []
	for attempt in MAX_PIERCE + 1:
		var hit := space.intersect_ray(_query)
		if hit.is_empty():
			return CONCEALED if not pierced.is_empty() else OPEN
		if not LineOfFire.is_penetrable(hit["collider"]):
			return SIDE
		pierced.append(hit["rid"])
		_query.exclude = pierced
	return CONCEALED


## ¿El pecho cae dentro de algo macizo (un muro, una casa)? El terreno no cuenta.
func _inside_solid(space: PhysicsDirectSpaceState3D, point: Vector3) -> bool:
	if _point_query == null:
		_point_query = PhysicsPointQueryParameters3D.new()
		_point_query.collision_mask = PerceptionService.VISION_MASK
	_point_query.position = point
	for hit in space.intersect_point(_point_query, 4):
		var collider: Object = hit["collider"]
		if collider is MapTerrain or (collider is Node and (collider as Node).get_parent() is MapTerrain):
			continue
		if not LineOfFire.is_penetrable(collider):
			return true
	return false


## Calcula todas las casillas dentro del alcance y rehace el dibujo.
func compute(space: PhysicsDirectSpaceState3D) -> void:
	if not is_active() or space == null:
		return
	range_m = clampf(range_m, MIN_RANGE, MAX_RANGE)
	step = maxf(MIN_STEP, 2.0 * range_m / MAX_CELLS_PER_SIDE)
	cells_per_side = int(ceil(2.0 * range_m / step)) + 1
	origin = Vector2(center.x, center.z) - Vector2.ONE * step * (cells_per_side - 1) * 0.5
	var total := cells_per_side * cells_per_side
	classes = PackedByteArray()
	classes.resize(total)
	protected_dirs = PackedByteArray()
	protected_dirs.resize(total)
	concealed_dirs = PackedByteArray()
	concealed_dirs.resize(total)
	_clear_counts()
	for row in cells_per_side:
		for column in cells_per_side:
			var at := origin + Vector2(column, row) * step
			var point := Vector3(at.x, 0, at.y)
			if at.distance_to(Vector2(center.x, center.z)) > range_m or not map.contains(point):
				continue
			var info := evaluate(space, point)
			var index := row * cells_per_side + column
			var kind := int(info["class"])
			classes[index] = kind
			protected_dirs[index] = int(info["protected"])
			concealed_dirs[index] = int(info["concealed"])
			if kind != OUTSIDE:
				counts[kind] = int(counts[kind]) + 1
	_rebuild_overlay()
	_refresh_marker()
	changed.emit()


func _index_at(point: Vector3) -> int:
	if cells_per_side == 0:
		return -1
	var column := roundi((point.x - origin.x) / step)
	var row := roundi((point.z - origin.y) / step)
	if column < 0 or row < 0 or column >= cells_per_side or row >= cells_per_side:
		return -1
	return row * cells_per_side + column


## Clase de la casilla bajo `point` (OUTSIDE si no hay cálculo o queda afuera).
func class_at(point: Vector3) -> int:
	var index := _index_at(point)
	return classes[index] if index >= 0 else OUTSIDE


## Texto de la casilla bajo `point` («» si no hay).
func describe_at(point: Vector3) -> String:
	var index := _index_at(point)
	if index < 0 or classes[index] == OUTSIDE:
		return ""
	return "%s: protegido de %d de %d lados, tapado de %d más" % [CLASS_NAMES[classes[index]], protected_dirs[index], DIRECTIONS, concealed_dirs[index]]


## Casillas pintadas.
func total_cells() -> int:
	var total := 0
	for kind: int in counts:
		total += int(counts[kind])
	return total


## Parte (0–1) de las casillas pintadas que son de la clase `kind`.
func fraction(kind: int) -> float:
	var total := total_cells()
	return float(counts.get(kind, 0)) / total if total > 0 else 0.0


func _rebuild_overlay() -> void:
	if _overlay == null:
		return
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var half := step * 0.5
	for row in cells_per_side:
		for column in cells_per_side:
			var kind := classes[row * cells_per_side + column]
			if kind == OUTSIDE:
				continue
			var at := origin + Vector2(column, row) * step
			var color: Color = CLASS_COLORS[kind]
			var corners: Array[Vector3] = []
			for offset: Vector2 in [Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)]:
				var p := Vector3(at.x + offset.x, 0, at.y + offset.y)
				p.y = map.height_at(p) + OVERLAY_LIFT
				corners.append(p)
			for index: int in [0, 1, 2, 0, 2, 3]:
				vertices.append(corners[index])
				colors.append(color)
	if vertices.is_empty():
		_overlay.mesh = null
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_overlay.mesh = mesh


func _refresh_marker() -> void:
	if _marker == null:
		return
	_marker.visible = is_active()
	if is_active():
		_marker.position = center + Vector3.UP * 1.0
