class_name Building
extends Node3D

## JUG-036 (F4-1, doc 04 «Edificios accesibles»): edificio accesible con su grafo de habitaciones
## y portales. Las habitaciones son cajas en el espacio del edificio que llegan hasta la línea
## media de sus paredes; cada portal (puerta o hueco) une las dos habitaciones de sus lados, o
## una habitación con el exterior (OUTSIDE).
## - Las paredes y su colisión las pone quien construye el edificio, bajo la región de
##   navegación; el grafo solo razona sobre ocupación y acceso. El navmesh y la colisión
##   resuelven el desplazamiento: un portal no autoriza un trayecto bloqueado.
## - `rebuild_graph()` vuelve a deducir qué une cada portal a partir de la geometría declarada y
##   sube `revision`. La destrucción (F8) lo invalidará así, sin rehacer el edificio.
## - El techo (`set_roof`) es colisión del mundo; ocultarlo (`set_roof_hidden`) solo afecta al
##   dibujado. Va fuera de la región de navegación: no se hornea navmesh encima.
## - JUG-037 (F4-2, D220): casi todos los portales son huecos. Una puerta (`add_door`) está
##   cerrada: su hoja es colisión del mundo (para paso, balas y vista) fuera de la región de
##   navegación, así que el navmesh pasa por el marco y quien la cruza la tumba de una patada
##   (`DoorBreaching` llama a `break_door`). Tumbada no se vuelve a cerrar.
## - JUG-059 (F4-3, D243): ventanas (`add_window`). Van aparte de los portales: por un portal se
##   pasa, y las rutas por habitaciones y el despeje razonan sobre ellos; por una ventana solo se
##   ve y se dispara. El alféizar y el dintel los pone quien construye el edificio (el alféizar,
##   bajo la región de navegación, corta el navmesh).
## - JUG-072 (F4-4, D257): plantas. Cada habitación es de una planta (`Room.level`, 0 la baja).
##   La escalera es un portal STAIRS: `center` al pie del primer peldaño, `normal` hacia donde sube
##   y `top` al borde del último, en la planta de arriba. Las piezas de cada planta (paredes,
##   forjado, muebles) se registran con `add_level_body`; `set_view_level` oculta, sólo en
##   pantalla, las plantas de encima de la que se quiere ver (y el techo), y sus cuerpos dejan de
##   recibir los rayos de la interfaz (`hidden_roof_rids`). La simulación sigue chocando con ellos.

signal graph_changed(revision: int)

enum PortalKind { DOOR, OPENING, STAIRS }
## Puerta de un portal: sin hoja (hueco o puerta tumbada se pasan igual), cerrada o tumbada.
enum DoorState { NONE, CLOSED, BROKEN }

## El exterior del edificio en el grafo.
const OUTSIDE: String = ""
## A qué distancia de cada lado del portal (m) se mira qué habitación hay.
const PORTAL_PROBE: float = 0.5
## Hoja de la puerta (m): grosor y holgura con el marco a cada lado y arriba.
const DOOR_LEAF_THICKNESS: float = 0.05
const DOOR_LEAF_GAP: float = 0.02
## Lo que tarda en caer la hoja tumbada (solo en pantalla: la colisión se quita al momento).
const DOOR_FALL_SECONDS: float = 0.35
## JUG-039: por encima de la habitación (m) aún cuenta como ella: un clic sobre el techo visible.
const ROOF_REACH: float = 0.6


## JUG-059: hueco de ventana en una pared, en el espacio del edificio: centro al pie de la pared
## (en el suelo), normal horizontal, ancho, y alturas del alféizar y del dintel.
class WindowHole:
	extends RefCounted
	var window_id: String
	var center: Vector3
	var normal: Vector3
	var width: float
	var sill_height: float
	var top_height: float
	## Las habitaciones de sus dos lados (`rebuild_graph`), como en Portal.
	var sides: Array[String] = [OUTSIDE, OUTSIDE]

	func along() -> Vector3:
		return Vector3.UP.cross(normal)

	## Hacia fuera de `room_id` (en el espacio del edificio).
	func outward_from(room_id: String) -> Vector3:
		return normal if sides[0] == room_id else -normal


class Room:
	extends RefCounted
	var room_id: String
	var display_name: String
	## JUG-072: planta (0, la baja).
	var level: int = 0
	## En el espacio del edificio, del suelo al techo.
	var bounds: AABB
	var portal_ids: Array[String] = []


class Portal:
	extends RefCounted
	var portal_id: String
	var kind: PortalKind
	## Centro del hueco en el suelo y normal horizontal, en el espacio del edificio.
	var center: Vector3
	var normal: Vector3
	var width: float
	var height: float
	## Se puede pasar (F4-2: puertas cerradas).
	var passable: bool = true
	## Las habitaciones de sus dos lados (`rebuild_graph`): detrás y delante de la normal.
	var sides: Array[String] = [OUTSIDE, OUTSIDE]
	var door: DoorState = DoorState.NONE
	## Bisagra de la hoja (al pie del marco) y su cuerpo.
	var leaf_pivot: Node3D
	var leaf_body: StaticBody3D
	## JUG-072: escalera (STAIRS): borde del último peldaño, en el espacio del edificio.
	var top: Vector3 = Vector3.ZERO

	## Dirección a lo largo del marco (horizontal), en el espacio del edificio.
	func along() -> Vector3:
		return Vector3.UP.cross(normal)


## Alto de la parte oculta (m): pasa de cualquier tejado.
const HIDDEN_HEIGHT: float = 20.0

@export var building_id: String = ""
## JUG-320: cuántos soldados caben (0: los que entren). CommandDispatcher no manda a más.
var capacity: int = 0
## JUG-320: bando que lo construyó durante la batalla: entra sin despejarlo (RoomClearing), salvo que se le pida.
var home_faction: String = ""
## JUG-320: sitios donde se paran los que se agrupan en una habitación (en el marco del edificio), en el orden en que se llenan;
## sin ellos, GatherPlanner los busca en una rejilla.
var room_spots: Dictionary = {} # room_id -> PackedVector3Array
var revision: int = 0
var _rooms: Dictionary = {} # room_id -> Room
var _room_order: Array[String] = []
var _portals: Dictionary = {} # portal_id -> Portal
var _portal_order: Array[String] = []
var _windows: Dictionary = {} # window_id -> WindowHole
var _window_order: Array[String] = []
var _roof_meshes: Array[MeshInstance3D] = []
var _roof: StaticBody3D
var _roof_hidden: bool = false
## JUG-108: trozos del techo que sustituyen al techo entero cuando una explosión lo rompe (se ocultan
## con él).
var _roof_parts: Array = []
## JUG-072: piezas de cada planta (planta -> cuerpos), la planta más alta que se ve y cuántas hay.
var _level_bodies: Dictionary = {}
var _view_level: int = 0
var _top_level: int = 0
## JUG-306: [planta o -1, nodo] de los adornos que se ocultan con su planta o con el techo.
var _view_decor: Array[Array] = []


func add_room(room_id: String, display_name: String, bounds: AABB, level: int = 0) -> void:
	assert(room_id != OUTSIDE and not _rooms.has(room_id), "habitación repetida o sin ID: %s" % room_id)
	var room := Room.new()
	room.room_id = room_id
	room.display_name = display_name
	room.bounds = bounds
	room.level = level
	_top_level = maxi(_top_level, level)
	_view_level = _top_level
	_rooms[room_id] = room
	_room_order.append(room_id)


func add_portal(portal_id: String, kind: PortalKind, center: Vector3, normal: Vector3, width: float,
		height: float) -> void:
	assert(not _portals.has(portal_id), "portal repetido: %s" % portal_id)
	var portal := Portal.new()
	portal.portal_id = portal_id
	portal.kind = kind
	portal.center = center
	portal.normal = Vector3(normal.x, 0.0, normal.z).normalized()
	portal.width = width
	portal.height = height
	_portals[portal_id] = portal
	_portal_order.append(portal_id)


## JUG-072: escalera de `bottom` (pie del primer peldaño) a `top` (borde del último), en el espacio
## del edificio; sube hacia `top` en planta. Hace falta `rebuild_graph` después.
func add_stairs(portal_id: String, bottom: Vector3, top: Vector3, width: float) -> void:
	var run := Vector3(top.x - bottom.x, 0.0, top.z - bottom.z)
	add_portal(portal_id, PortalKind.STAIRS, bottom, run, width, top.y - bottom.y)
	(_portals[portal_id] as Portal).top = top


## JUG-059: añade una ventana (ver WindowHole). Hace falta `rebuild_graph` después.
func add_window(window_id: String, center: Vector3, normal: Vector3, width: float, sill_height: float,
		top_height: float) -> void:
	assert(not _windows.has(window_id) and not _portals.has(window_id), "ventana repetida: %s" % window_id)
	var window := WindowHole.new()
	window.window_id = window_id
	window.center = center
	window.normal = Vector3(normal.x, 0.0, normal.z).normalized()
	window.width = width
	window.sill_height = sill_height
	window.top_height = top_height
	_windows[window_id] = window
	_window_order.append(window_id)


func window_ids() -> Array[String]:
	return _window_order.duplicate()


func window(window_id: String) -> WindowHole:
	return _windows.get(window_id)


## JUG-059: ventanas de una habitación.
func windows_of(room_id: String) -> Array[String]:
	var ids: Array[String] = []
	for window_id in _window_order:
		if (_windows[window_id] as WindowHole).sides.has(room_id):
			ids.append(window_id)
	return ids


## Deduce qué habitaciones une cada portal (y a qué dan las ventanas) y sube la revisión.
func rebuild_graph() -> void:
	for room_id in _room_order:
		(_rooms[room_id] as Room).portal_ids.clear()
	for portal_id in _portal_order:
		var portal: Portal = _portals[portal_id]
		# La escalera une la habitación de su pie con la de su último peldaño.
		var ahead := portal.top if portal.kind == PortalKind.STAIRS else portal.center
		portal.sides = [_room_at_local(portal.center - portal.normal * PORTAL_PROBE + Vector3.UP * 0.1),
			_room_at_local(ahead + portal.normal * PORTAL_PROBE + Vector3.UP * 0.1)]
		for side in portal.sides:
			if side != OUTSIDE and not (_rooms[side] as Room).portal_ids.has(portal_id):
				(_rooms[side] as Room).portal_ids.append(portal_id)
	for window_id in _window_order:
		var window: WindowHole = _windows[window_id]
		window.sides = [_room_at_local(window.center - window.normal * PORTAL_PROBE + Vector3.UP * 0.1),
			_room_at_local(window.center + window.normal * PORTAL_PROBE + Vector3.UP * 0.1)]
	_bump()


## F4-2: abrir o cerrar un portal cambia el grafo (sube la revisión), no la geometría.
func set_portal_passable(portal_id: String, passable: bool) -> void:
	var portal: Portal = _portals[portal_id]
	if portal.passable == passable:
		return
	portal.passable = passable
	_bump()


func room_ids() -> Array[String]:
	return _room_order.duplicate()


func portal_ids() -> Array[String]:
	return _portal_order.duplicate()


func room(room_id: String) -> Room:
	return _rooms.get(room_id)


func portal(portal_id: String) -> Portal:
	return _portals.get(portal_id)


func display_name_of(room_id: String) -> String:
	return "fuera" if room_id == OUTSIDE else (_rooms[room_id] as Room).display_name


## JUG-037: pone una puerta cerrada en el portal: una hoja de colisión en el marco, del color
## dado, fuera de la región de navegación.
func add_door(portal_id: String, color: Color) -> void:
	var portal: Portal = _portals[portal_id]
	assert(portal.door == DoorState.NONE, "el portal %s ya tiene puerta" % portal_id)
	var size := Vector3(portal.width - 2.0 * DOOR_LEAF_GAP, portal.height - DOOR_LEAF_GAP, DOOR_LEAF_THICKNESS)
	var pivot := Node3D.new()
	pivot.name = "Door_" + portal_id
	pivot.position = portal.center
	# Eje local x a lo largo del marco y z a lo largo de la normal.
	pivot.basis = Basis(portal.along(), Vector3.UP, portal.normal)
	add_child(pivot)
	var body := StaticBody3D.new()
	body.name = "Leaf"
	body.position = Vector3(0, size.y * 0.5, 0)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	# JUG-189: malla y material compartidos (SharedMeshes: las hojas iguales se dibujan juntas).
	mesh.mesh = SharedMeshes.box(size)
	mesh.material_override = SharedMeshes.color_material(color)
	body.add_child(mesh)
	pivot.add_child(body)
	portal.leaf_pivot = pivot
	portal.leaf_body = body
	portal.door = DoorState.CLOSED
	_bump()


func door_state(portal_id: String) -> DoorState:
	return (_portals[portal_id] as Portal).door


## JUG-037: tumba la puerta cerrada hacia donde empuja `push` (global): la colisión se quita al
## momento y la hoja cae al suelo en DOOR_FALL_SECONDS (solo en pantalla). Sube la revisión.
func break_door(portal_id: String, push: Vector3) -> void:
	var portal: Portal = _portals[portal_id]
	if portal.door != DoorState.CLOSED:
		return
	portal.door = DoorState.BROKEN
	for child in portal.leaf_body.get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).disabled = true
	# Cae alrededor del pie del marco, hacia el lado del empujón.
	var toward := 1.0 if (global_basis * portal.normal).dot(push) >= 0.0 else -1.0
	portal.leaf_pivot.position = portal.center + portal.normal * toward * DOOR_LEAF_THICKNESS * 0.5
	# Girar +90° alrededor del marco lleva lo alto de la hoja hacia +normal.
	var fallen := portal.leaf_pivot.basis.rotated(portal.along(), toward * PI * 0.5)
	var tween := create_tween()
	tween.tween_property(portal.leaf_pivot, "quaternion", fallen.get_rotation_quaternion(), DOOR_FALL_SECONDS) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_bump()


## JUG-109: portales con hoja de puerta (cerrada o tumbada).
func door_portals() -> PackedStringArray:
	var result := PackedStringArray()
	for portal_id in _portal_order:
		var portal: Portal = _portals[portal_id]
		if portal.leaf_body != null and is_instance_valid(portal.leaf_body):
			result.append(portal_id)
	return result


## JUG-109: una explosión o la pared rota arrancan la hoja de la puerta: el portal queda roto (abierto
## para la IA) y la hoja sale del edificio. Devuelve el cuerpo de la hoja, ya fuera del árbol, con su
## transformación global en `transform` (lo pone en el mundo quien lo pide), o null si no había hoja.
func tear_door(portal_id: String) -> StaticBody3D:
	var portal: Portal = _portals.get(portal_id)
	if portal == null or portal.leaf_body == null or not is_instance_valid(portal.leaf_body):
		return null
	var body := portal.leaf_body
	var transform := body.global_transform
	for child in body.get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).disabled = false
	body.get_parent().remove_child(body)
	body.transform = transform
	portal.leaf_body = null
	if portal.leaf_pivot != null and is_instance_valid(portal.leaf_pivot):
		portal.leaf_pivot.queue_free()
	portal.leaf_pivot = null
	portal.door = DoorState.BROKEN
	_bump()
	return body


## JUG-037: la puerta cerrada que corta el tramo de `from` a `to` (globales, en planta) y a qué
## fracción del tramo la corta, o {} si ninguna.
func closed_door_on(from: Vector3, to: Vector3) -> Dictionary:
	var a := to_local(from)
	var b := to_local(to)
	var best := {}
	for portal_id in _portal_order:
		var portal: Portal = _portals[portal_id]
		if portal.door != DoorState.CLOSED:
			continue
		var half := portal.along() * (portal.width * 0.5)
		var hit: Variant = Geometry2D.segment_intersects_segment(Vector2(a.x, a.z), Vector2(b.x, b.z),
			Vector2(portal.center.x - half.x, portal.center.z - half.z), Vector2(portal.center.x + half.x, portal.center.z + half.z))
		if hit == null:
			continue
		var length := Vector2(b.x - a.x, b.z - a.z).length()
		var fraction := 0.0 if is_zero_approx(length) else ((hit as Vector2) - Vector2(a.x, a.z)).length() / length
		# JUG-073 (D258): solo las de la planta del tramo (desde el pasillo de abajo se pateaba la
		# puerta de encima).
		var height := lerpf(a.y, b.y, fraction) - portal.center.y
		if height < -GroundMath.SAME_FLOOR_HEIGHT * 0.5 or height > portal.height:
			continue
		if best.is_empty() or fraction < best["fraction"]:
			best = {"portal_id": portal_id, "fraction": fraction}
	return best


## Habitación en la que está `position` (global), o OUTSIDE.
func room_at(position: Vector3) -> String:
	return _room_at_local(to_local(position))


func contains(position: Vector3) -> bool:
	return room_at(position) != OUTSIDE


## JUG-309: partes de afuera que llevan adentro (la entrada y la loma de una bodega): señalarlas es señalar la habitación.
## Cada una: [caja en el marco del edificio, habitación].
var _entrances: Array[Array] = []


func add_entrance(box: AABB, room_id: String) -> void:
	_entrances.append([box, room_id])


func clear_entrances() -> void:
	_entrances.clear()


## Habitación a la que lleva la entrada señalada en `position` (global), o OUTSIDE.
func entrance_at(position: Vector3) -> String:
	var local := to_local(position)
	for entry in _entrances:
		if (entry[0] as AABB).has_point(local):
			return entry[1]
	return OUTSIDE


## Centro del suelo de una habitación (global).
func room_floor(room_id: String) -> Vector3:
	var bounds := room(room_id).bounds
	return to_global(Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z))


## A dónde va una orden dada en `position`: ahí mismo, o adentro si señala una entrada de `buildings`.
static func order_point(buildings: Array[Building], position: Vector3) -> Vector3:
	for building in buildings:
		var room_id := building.entrance_at(position)
		if room_id != OUTSIDE:
			return building.room_floor(room_id)
	return position


## Portales de una habitación; los de OUTSIDE son las entradas del edificio.
func portals_of(room_id: String) -> Array[String]:
	if room_id != OUTSIDE:
		return (_rooms[room_id] as Room).portal_ids.duplicate()
	var entries: Array[String] = []
	for portal_id in _portal_order:
		if (_portals[portal_id] as Portal).sides.has(OUTSIDE):
			entries.append(portal_id)
	return entries


## Al otro lado de `portal_id` desde `room_id`.
func other_side(portal_id: String, room_id: String) -> String:
	var sides := (_portals[portal_id] as Portal).sides
	return sides[1] if sides[0] == room_id else sides[0]


func portal_center(portal_id: String) -> Vector3:
	return to_global((_portals[portal_id] as Portal).center)


## Portales que hay que cruzar, en orden, para ir de una habitación a otra por portales que
## se pueden pasar (el menor número). Vacío si es la misma o no se llega: ver `connects`.
func room_route(from_room: String, to_room: String) -> Array[String]:
	var route: Array[String] = []
	if from_room == to_room:
		return route
	var came_by := {from_room: ""}
	var frontier: Array[String] = [from_room]
	while not frontier.is_empty() and not came_by.has(to_room):
		var next: Array[String] = []
		for current in frontier:
			for portal_id in portals_of(current):
				var portal: Portal = _portals[portal_id]
				var beyond := other_side(portal_id, current)
				if portal.passable and beyond != current and not came_by.has(beyond):
					came_by[beyond] = portal_id
					next.append(beyond)
		frontier = next
	if not came_by.has(to_room):
		return route
	var at := to_room
	while at != from_room:
		var portal_id: String = came_by[at]
		route.push_front(portal_id)
		at = other_side(portal_id, at)
	return route


func connects(from_room: String, to_room: String) -> bool:
	return from_room == to_room or not room_route(from_room, to_room).is_empty()


## Validador del doc 04: IDs, portales que unen dos sitios distintos y habitaciones a las que
## se llega desde fuera. Vacío si todo está bien.
func validate() -> Array[String]:
	var problems: Array[String] = []
	if building_id.is_empty():
		problems.append("edificio sin ID")
	for portal_id in _portal_order:
		var portal: Portal = _portals[portal_id]
		if portal.sides[0] == portal.sides[1]:
			problems.append("el portal %s no separa dos sitios (%s)" % [portal_id, display_name_of(portal.sides[0])])
	for room_id in _room_order:
		if (_rooms[room_id] as Room).portal_ids.is_empty():
			problems.append("la habitación %s no tiene portales" % room_id)
		elif not connects(OUTSIDE, room_id):
			problems.append("a la habitación %s no se llega desde fuera" % room_id)
	for window_id in _window_order:
		var window: WindowHole = _windows[window_id]
		if window.sides[0] == window.sides[1]:
			problems.append("la ventana %s no separa dos sitios (%s)" % [window_id, display_name_of(window.sides[0])])
		if window.sill_height <= 0.0 or window.top_height <= window.sill_height:
			problems.append("la ventana %s tiene alturas imposibles" % window_id)
	return problems


## Techo: cuerpo estático del mundo (colisión y visión) con sus mallas.
func set_roof(roof: StaticBody3D) -> void:
	add_child(roof)
	_roof = roof
	_roof_meshes.clear()
	for child in roof.get_children():
		if child is MeshInstance3D:
			_roof_meshes.append(child)
	set_roof_hidden(_roof_hidden)


## JUG-108: quita el techo entero (lo sustituyen trozos destructibles, `add_roof_part`). Devuelve el
## cuerpo quitado (ya fuera del árbol, pendiente de liberarse) o null si no había.
func remove_roof() -> StaticBody3D:
	var roof := _roof
	_roof = null
	_roof_meshes.clear()
	if roof != null and is_instance_valid(roof):
		roof.get_parent().remove_child(roof)
		roof.queue_free()
	return roof


## JUG-306: adornos (solo dibujo) de la planta `level`, o del tejado con -1: se ocultan con ella.
func add_view_decor(level: int, node: Node3D) -> void:
	_view_decor.append([level, node])
	node.visible = _decor_shown(level)


func _decor_shown(level: int) -> bool:
	return level <= _view_level if level >= 0 else not (_roof_hidden or _view_level < _top_level)


## Cuerpo de la hoja de una puerta (null si el portal no tiene).
func door_leaf(portal_id: String) -> StaticBody3D:
	return (_portals[portal_id] as Portal).leaf_body


func roof_body() -> StaticBody3D:
	return _roof


## JUG-108: trozo de techo (se oculta con el techo y no recibe los rayos de la interfaz si está oculto).
func add_roof_part(part: StaticBody3D) -> void:
	_roof_parts.append(part)
	# JUG-109: solo la pieza nueva (recorrerlas todas con cada una era cuadrático al despertar el techo).
	_set_meshes_visible(part, not (_roof_hidden or _view_level < _top_level))


## Solo dibujado: la colisión, los rayos y la visión no cambian.
func set_roof_hidden(hidden: bool) -> void:
	_roof_hidden = hidden
	_apply_view()


## JUG-072: `body` es una pieza de la planta `level` (sus mallas se ocultan con ella).
func add_level_body(level: int, body: StaticBody3D) -> void:
	if not _level_bodies.has(level):
		_level_bodies[level] = []
	(_level_bodies[level] as Array).append(body)
	if level > _top_level:
		_top_level = level
		_apply_view()
	else:
		_set_meshes_visible(body, level <= _view_level)


## JUG-072: se ven las plantas hasta `level` (sin las de encima ni el techo si queda por debajo
## de la más alta). Sólo dibujado y rayos de la interfaz.
func set_view_level(level: int) -> void:
	level = clampi(level, 0, _top_level)
	if level == _view_level:
		return
	_view_level = level
	_apply_view()


func view_level() -> int:
	return _view_level


func top_level() -> int:
	return _top_level


## JUG-072: planta de la habitación en la que está `position` (global), o -1 fuera.
func level_at(position: Vector3) -> int:
	var room_id := room_at(position)
	return -1 if room_id == OUTSIDE else (_rooms[room_id] as Room).level


## JUG-072: planta de un portal (la más baja de sus lados; la escalera, la de su pie).
func portal_level(portal_id: String) -> int:
	var level := _top_level
	for side in (_portals[portal_id] as Portal).sides:
		if side != OUTSIDE:
			level = mini(level, (_rooms[side] as Room).level)
	return level


func _apply_view() -> void:
	var roof_hidden := _roof_hidden or _view_level < _top_level
	for mesh in _roof_meshes:
		mesh.visible = not roof_hidden
	for part: Variant in _roof_parts:
		if is_instance_valid(part):
			_set_meshes_visible(part as Node, not roof_hidden)
	for entry in _view_decor:
		if is_instance_valid(entry[1]):
			(entry[1] as Node3D).visible = _decor_shown(entry[0])
	for level: int in _level_bodies:
		for body: Variant in _level_bodies[level]:  # JUG-108: puede haber cuerpos ya liberados
			if is_instance_valid(body):
				_set_meshes_visible(body as Node, level <= _view_level)
	for portal_id in _portal_order:
		var portal: Portal = _portals[portal_id]
		if portal.leaf_pivot != null:
			portal.leaf_pivot.visible = portal_level(portal_id) <= _view_level


static func _set_meshes_visible(node: Node, shown: bool) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			(child as MeshInstance3D).visible = shown


## JUG-310: planta en metros (x, z) de lo que se oculta con las plantas altas, si sale de las habitaciones (la loma de una bodega).
var hidden_outline := Rect2()


## Parte del edificio que no se dibuja ahora (en su marco): de arriba de la planta que se ve hasta el techo. Vacía si se ve todo.
func hidden_part() -> AABB:
	if not is_roof_hidden():
		return AABB()
	var ceiling := 0.0
	var outline := hidden_outline
	for room_id in _room_order:
		var room: Room = _rooms[room_id]
		var flat := Rect2(room.bounds.position.x, room.bounds.position.z, room.bounds.size.x, room.bounds.size.z).grow(0.5)
		outline = flat if outline.size == Vector2.ZERO else outline.merge(flat)
		if room.level == _view_level:
			ceiling = maxf(ceiling, room.bounds.end.y)
	return AABB(Vector3(outline.position.x, ceiling - 0.05, outline.position.y), Vector3(outline.size.x, HIDDEN_HEIGHT, outline.size.y))


func is_roof_hidden() -> bool:
	return _roof_hidden or _view_level < _top_level


## JUG-039: los cuerpos de los techos ocultos de `buildings`, para que los rayos de la interfaz
## (clic, vista previa) lleguen al suelo que se ve. La simulación sigue chocando con ellos.
## JUG-072: también las piezas (y las puertas) de las plantas ocultas.
static func hidden_roof_rids(buildings: Array[Building]) -> Array[RID]:
	var rids: Array[RID] = []
	for building in buildings:
		if building.is_roof_hidden() and building._roof != null:
			rids.append(building._roof.get_rid())
		if building.is_roof_hidden():
			for part: Variant in building._roof_parts:
				if is_instance_valid(part):
					rids.append((part as StaticBody3D).get_rid())
		for level: int in building._level_bodies:
			if level <= building._view_level:
				continue
			for body: Variant in building._level_bodies[level]:
				if is_instance_valid(body):
					rids.append((body as StaticBody3D).get_rid())
		for portal_id in building._portal_order:
			var portal: Portal = building._portals[portal_id]
			if portal.leaf_body != null and building.portal_level(portal_id) > building._view_level:
				rids.append(portal.leaf_body.get_rid())
	return rids


## JUG-072: con varias plantas, primero la habitación cuya altura contiene el punto (del suelo,
## 0,5 m por debajo, hasta su techo); si ninguna, la de debajo con ROOF_REACH (un clic en el techo).
func _room_at_local(local: Vector3) -> String:
	var reached := OUTSIDE
	for room_id in _room_order:
		var bounds := (_rooms[room_id] as Room).bounds
		if local.x < bounds.position.x or local.x > bounds.end.x or local.z < bounds.position.z \
				or local.z > bounds.end.z or local.y < bounds.position.y - 0.5 or local.y > bounds.end.y + ROOF_REACH:
			continue
		if local.y < bounds.end.y:
			return room_id
		if reached == OUTSIDE:
			reached = room_id
	return reached


func _bump() -> void:
	revision += 1
	graph_changed.emit(revision)
