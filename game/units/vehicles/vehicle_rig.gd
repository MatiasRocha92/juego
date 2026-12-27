class_name VehicleRig
extends RefCounted

## Medidas del tren de rodaje, del casco y de la torreta de un vehículo con oruga (JUG-211, D449).
## Sale, en este orden: de `rig.json` (si la ficha lo nombra y existe), de los nodos nombrados del
## modelo (RoadWheel_*, Sprocket_*, Idler_*, ReturnRoller_*, Turret, Gun) o de las medidas
## provisionales de la ficha. Inmutable una vez armado; se comparte entre vehículos del mismo tipo.
## Sistema del vehículo: +X derecha, +Y arriba, −Z adelante. Lado: −1 izquierda, +1 derecha.
## El origen del cuerpo es el del modelo (o, en el provisional, el piso del casco): `ground_offset`
## dice a qué altura queda sobre el suelo en reposo.
##
## `rig.json` (posiciones en el sistema del modelo, ruedas de rodaje en reposo). Se aceptan dos
## formas de las mismas claves: la de JUG-210 (artista) y la corta de JUG-211.
##  - ruedas: "wheels": [{"node": "Hull/RoadWheel_L1", "type"|"kind": "road_wheel|road|sprocket|idler|
##    return_roller|return", "center": [x,y,z], "radius": r}] (obligatorio);
##  - frente: "forward": "-z" (por defecto) o "+z";
##  - torreta: "turret": {"node", "pivot"} o "turret_pivot"; cañón: "gun": {"node", "pivot" (mundo del
##    modelo), "length_pivot_to_muzzle"} o "gun_pivot" (respecto del aro) y "gun_length";
##  - oruga: "track": {"pitch", "width", "link_thickness"|"thickness", "clearance_wheel_to_inner_face",
##    "center_x": {"left", "right"}, "link_scene"};
##  - casco: "dimensions": {"hull_bounds_min", "hull_bounds_max"} o "hull_boxes": [{"center","size"}];
##  - "center_of_mass": [x,y,z] (si falta, a media altura entre el fondo del casco y el aro);
##  - JUG-225, rampa trasera: "ramp": {"node", "pivot", "closed_angle_deg", "open_angle_deg",
##    "max_open_angle_deg", "tip_points_local", "collision_box_local": {"center","size"}} (el sistema
##    local es el del nodo de la rampa, cuyo rotation.x es el ángulo); compartimento de tropas:
##    "troop_compartment": {"seats": [{"position","forward"}], "exit_point", "free_box_min",
##    "free_box_max"} y "nodes": {"interior", "interior_ceiling"}. Sin flip (+z): la rampa no se lee.
## Las cajas de choque del casco se arman siempre dejando libre el recorrido de la cinta (la oruga
## suelta no puede nacer adentro del casco).

enum Kind { ROAD, SPROCKET, IDLER, RETURN }

const KIND_NAMES: Dictionary = {
	"road": Kind.ROAD, "road_wheel": Kind.ROAD, "sprocket": Kind.SPROCKET, "idler": Kind.IDLER,
	"return": Kind.RETURN, "return_roller": Kind.RETURN,
}
## Prefijo del nombre de nodo del modelo → tipo de rueda.
const NODE_PREFIXES: Dictionary = {
	"RoadWheel": Kind.ROAD, "Sprocket": Kind.SPROCKET, "Idler": Kind.IDLER, "ReturnRoller": Kind.RETURN,
}
## Holgura entre la cinta y las cajas del casco (m).
const HULL_GAP: float = 0.05


class WheelSpec:
	extends RefCounted
	## Nombre (o ruta desde la raíz del modelo) del nodo que se dibuja.
	var node_name: String = ""
	var kind: int = Kind.ROAD
	var side: int = -1
	## Centro en el sistema del vehículo. En las de rodaje, con la suspensión en caída máxima.
	var center: Vector3 = Vector3.ZERO
	var radius: float = 0.3
	## JUG-291: vehículo de ruedas: eje (1 el de adelante) y si dobla.
	var axle: int = 0
	var steered: bool = false
	## JUG-293: radio de la llanta y nodo de la goma (vacío: sin goma aparte).
	var rim_radius: float = 0.15
	var tire_node: String = ""


## JUG-291: hoja de una puerta lateral: nodo, eje (sistema del nodo), ángulo abierta (rad) y parte del recorrido
## total (0–1) en que se mueve.
class DoorLeaf:
	extends RefCounted
	var node_name: String = ""
	var axis: Vector3 = Vector3.UP
	var open_angle: float = 0.0
	var start: float = 0.0
	var end: float = 1.0


## JUG-291: puerta lateral: lado (−1 izquierda, +1 derecha), punto de salida al pie, umbral y hojas.
class SideDoor:
	extends RefCounted
	var side: int = -1
	var region: String = ""
	var exit_point: Vector3 = Vector3.ZERO
	var sill: Vector3 = Vector3.ZERO
	## JUG-295: hacia dónde da (sistema del vehículo).
	var out: Vector3 = Vector3.LEFT
	var leaves: Array[DoorLeaf] = []


## JUG-216: tubo de un lanzagranadas de humo: boca respecto del aro de la torreta (torreta a 0°), dirección
## de salida en el sistema de la torreta y lado (−1 izquierda, +1 derecha).
class SmokeTube:
	extends RefCounted
	var origin: Vector3 = Vector3.ZERO
	var direction: Vector3 = Vector3.FORWARD
	var side: int = -1


## JUG-225: asiento del compartimento: cadera del soldado sentado (sistema del casco) y hacia dónde mira.
class SeatSpec:
	extends RefCounted
	var position: Vector3 = Vector3.ZERO
	var forward: Vector3 = Vector3.FORWARD


var source: String = "provisional"
var wheels: Array[WheelSpec] = []
var hull_boxes: Array[AABB] = []
var turret_pivot: Vector3 = Vector3.ZERO
## Muñón del cañón respecto del aro de la torreta.
var gun_pivot: Vector3 = Vector3.ZERO
var gun_length: float = 2.6
var turret_size: Vector3 = Vector3.ONE
var center_of_mass: Vector3 = Vector3.ZERO
var track_pitch: float = 0.152
var track_width: float = 0.53
var track_thickness: float = 0.06
## Luz entre la rueda y la cara interna de la cinta (m).
var track_clearance: float = 0.0
## Radio de apoyo de las ruedas de rodaje: del centro de la rueda al suelo (m).
var contact_radius: float = 0.365
## Altura del origen del cuerpo sobre el suelo, en reposo (m).
var ground_offset: float = 0.0
## X del centro de la cinta por lado [izquierda, derecha]; NAN: promedio de las ruedas de rodaje.
var track_center_x: PackedFloat32Array = PackedFloat32Array([NAN, NAN])
## Escena del eslabón que nombra el rig ("" si no nombra).
var link_scene: String = ""
## Nodos de la torreta y del cañón en el modelo.
var turret_node: String = "Turret"
var gun_node: String = "Gun"
## El modelo mira a +Z: se gira 180° para que el frente quede en −Z.
var model_faces_plus_z: bool = false
## Depresión máxima según el giro de la torreta (para que el caño no atraviese el casco): giros en
## grados (0…360, + a la izquierda, ordenados) y elevación mínima en cada uno. Vacío: sin tabla.
var depression_yaw_deg: PackedFloat32Array = PackedFloat32Array()
var depression_min_deg: PackedFloat32Array = PackedFloat32Array()
## Expulsión de vainas en el sistema del cañón en reposo (−Z adelante), si el rig la trae.
var has_case_eject: bool = false
var case_eject_offset: Vector3 = Vector3.ZERO
var case_eject_direction: Vector3 = Vector3.FORWARD
## Escena de la vaina que nombra el rig ("" si no nombra).
var case_scene: String = ""
## Nodo del caño que retrocede solo (GunBarrel); "" o ausente: retrocede el nodo Gun.
var barrel_node: String = "GunBarrel"
## JUG-216: tubos de humo (vacío: los arma el lanzador en abanico) y salida del escape (sistema del vehículo).
var smoke_tubes: Array[SmokeTube] = []
var has_exhaust: bool = false
var exhaust_point: Vector3 = Vector3.ZERO
var exhaust_direction: Vector3 = Vector3.UP
## JUG-286: caja de misiles del rig («tow_launcher»: node, pivot, raised_rotation_z_deg y tubes); vacío: no tiene.
var missile_launcher: Dictionary = {}
## JUG-225: rampa trasera (has_ramp false: el vehículo no tiene). Ángulos en rad (rotation.x del nodo de la
## rampa respecto del casco); puntas y caja de choque en el sistema local del nodo de la rampa.
var has_ramp: bool = false
var ramp_node: String = ""
var ramp_pivot: Vector3 = Vector3.ZERO
var ramp_closed_angle: float = 0.0
var ramp_open_angle: float = 0.0
var ramp_max_open_angle: float = 0.0
var ramp_tips: PackedVector3Array = PackedVector3Array()
var ramp_box: AABB = AABB()
## JUG-291: vehículo de ruedas (sin oruga) y ancho del neumático (m); puertas laterales (vacío: no tiene) y boca de la
## coaxial en el sistema del cañón (INF: no tiene).
var wheeled: bool = false
var tire_width: float = 0.3
var side_doors: Array[SideDoor] = []
var coax_muzzle: Vector3 = Vector3.INF
## JUG-295: lanzagranadas de la torreta («grenade_launcher»: node, pivot y muzzle_local): nodo, muñón respecto del aro (INF:
## no tiene) y boca en su sistema.
var grenade_node: String = ""
var grenade_pivot: Vector3 = Vector3.INF
var grenade_muzzle: Vector3 = Vector3.ZERO
## JUG-225: compartimento de tropas: asientos (sistema del casco), punto de salida al pie de la rampa,
## caja que la colisión del casco deja libre (tamaño cero: ninguna) y nodos del interior.
var seats: Array[SeatSpec] = []
var exit_point: Vector3 = Vector3.ZERO
var compartment_free_box: AABB = AABB()
var interior_node: String = ""
var interior_ceiling_node: String = ""
## Avisos al leer (rig.json mal formado, nodos que faltan).
var warnings: PackedStringArray = []


## Arma el rig de `definition` con la mejor fuente disponible.
static func build(definition: VehicleDefinition, model: Node3D = null) -> VehicleRig:
	var rig := from_definition(definition)
	if not definition.rig_path.is_empty() and FileAccess.file_exists(definition.rig_path):
		var text := FileAccess.get_file_as_string(definition.rig_path)
		var parsed := from_definition(definition)
		if parsed.apply_json(text, definition):
			parsed.source = definition.rig_path
			return parsed
		rig.warnings.append_array(parsed.warnings)
	if model != null and rig.apply_model_nodes(model, definition):
		rig.source = "nodos del modelo"
	return rig


## Medidas provisionales de la ficha.
static func from_definition(definition: VehicleDefinition) -> VehicleRig:
	var rig := VehicleRig.new()
	rig.track_pitch = definition.track_pitch
	rig.track_width = definition.track_width
	rig.track_thickness = definition.track_thickness
	rig.center_of_mass = definition.center_of_mass
	rig.contact_radius = definition.contact_radius()
	rig.ground_offset = definition.ground_clearance
	var x := definition.track_center_x()
	var floor_y := -definition.ground_clearance
	# Rueda de rodaje en caída máxima: la de reposo menos la compresión estática.
	var droop_y := floor_y + definition.contact_radius() - definition.static_compression
	for side: int in [-1, 1]:
		var letter := "L" if side < 0 else "R"
		for i in definition.road_wheel_count:
			rig._add_wheel("RoadWheel_%s%d" % [letter, i + 1], Kind.ROAD, side,
				Vector3(x * side, droop_y, definition.road_wheel_first_z + definition.road_wheel_spacing * i),
				definition.road_wheel_radius)
		rig._add_wheel("Sprocket_%s" % letter, Kind.SPROCKET, side,
			Vector3(x * side, definition.sprocket_center.y, definition.sprocket_center.x), definition.sprocket_radius)
		rig._add_wheel("Idler_%s" % letter, Kind.IDLER, side,
			Vector3(x * side, definition.idler_center.y, definition.idler_center.x), definition.idler_radius)
		for i in definition.return_roller_z.size():
			rig._add_wheel("ReturnRoller_%s%d" % [letter, i + 1], Kind.RETURN, side,
				Vector3(x * side, definition.return_roller_y, definition.return_roller_z[i]), definition.return_roller_radius)
	rig.turret_pivot = Vector3(0.0, definition.hull_height, definition.turret_offset_z)
	rig.turret_size = definition.turret_size
	rig.gun_pivot = definition.gun_pivot
	rig.gun_length = definition.gun_length
	rig.derive_hull_boxes(0.0, definition.hull_height, definition.hull_width * 0.5, definition.hull_length - 0.15)
	return rig


## Aplica `rig.json`. Devuelve false (y deja un aviso) si está mal formado o no trae ruedas.
func apply_json(text: String, definition: VehicleDefinition) -> bool:
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		warnings.append("rig.json mal formado: no es un objeto JSON")
		return false
	var data: Dictionary = json.data
	var raw_wheels: Variant = data.get("wheels")
	if not raw_wheels is Array or (raw_wheels as Array).is_empty():
		warnings.append("rig.json sin «wheels»")
		return false
	var flip := String(data.get("forward", "-z")).to_lower() == "+z"
	var parsed_wheels: Array[WheelSpec] = []
	for entry: Variant in raw_wheels:
		if not entry is Dictionary:
			warnings.append("rig.json: rueda que no es un objeto")
			return false
		var wheel_data: Dictionary = entry
		var center: Variant = _vector(wheel_data.get("center"), flip)
		var kind_name := String(wheel_data.get("type", wheel_data.get("kind", "")))
		if center == null or not KIND_NAMES.has(kind_name):
			warnings.append("rig.json: rueda sin «center» o de tipo desconocido (%s)" % wheel_data.get("node", "?"))
			return false
		var spec := WheelSpec.new()
		spec.node_name = String(wheel_data.get("node", ""))
		spec.kind = KIND_NAMES[kind_name]
		spec.center = center
		spec.side = -1 if spec.center.x < 0.0 else 1
		spec.radius = float(wheel_data.get("radius", definition.road_wheel_radius))
		# JUG-293: llanta y nodo de la goma (dentro del de la rueda).
		spec.rim_radius = float(wheel_data.get("rim_radius", spec.radius * 0.55))
		spec.tire_node = String(wheel_data.get("tire", ""))
		parsed_wheels.append(spec)
	var wheeled_data: Variant = data.get("wheeled")
	wheeled = wheeled_data is Dictionary
	if wheeled:
		var steer_axles: Array = (wheeled_data as Dictionary).get("steer_axles", [1])
		tire_width = float((wheeled_data as Dictionary).get("tire_width", tire_width))
		for k in parsed_wheels.size():
			parsed_wheels[k].axle = int((raw_wheels as Array)[k].get("axle", 0))
			parsed_wheels[k].steered = steer_axles.any(func(a: Variant) -> bool: return int(a) == parsed_wheels[k].axle)
	elif not _has_full_running_gear(parsed_wheels):
		warnings.append("rig.json: a algún lado le falta piñón, tensora o ruedas de rodaje")
		return false
	model_faces_plus_z = flip
	var track: Dictionary = data.get("track", {}) if data.get("track") is Dictionary else {}
	track_pitch = float(track.get("pitch", track_pitch))
	track_width = float(track.get("width", track_width))
	track_thickness = float(track.get("link_thickness", track.get("thickness", track_thickness)))
	track_clearance = float(track.get("clearance_wheel_to_inner_face", 0.0))
	link_scene = String(track.get("link_scene", ""))
	if wheeled:
		track_width = tire_width
		track_thickness = 0.0
		track_clearance = 0.0
	var center_x: Variant = track.get("center_x")
	if center_x is Dictionary:
		var sign_flip := -1.0 if flip else 1.0
		var left := float((center_x as Dictionary).get("left", NAN)) * sign_flip
		var right := float((center_x as Dictionary).get("right", NAN)) * sign_flip
		track_center_x = PackedFloat32Array([left, right] if not flip else [right, left])
	# Reposo → caída máxima, y a qué altura queda el origen sobre el suelo.
	contact_radius = 0.0
	var road_count := 0
	var rest_y := 0.0
	for spec in parsed_wheels:
		if spec.kind == Kind.ROAD:
			contact_radius += spec.radius + track_clearance + track_thickness
			rest_y += spec.center.y
			road_count += 1
			spec.center.y -= definition.static_compression
	contact_radius /= road_count
	rest_y /= road_count
	ground_offset = contact_radius - rest_y
	wheels = parsed_wheels
	# Torreta y cañón.
	var turret: Variant = data.get("turret")
	if turret is Dictionary:
		var pivot: Variant = _vector((turret as Dictionary).get("pivot"), flip)
		if pivot != null:
			turret_pivot = pivot
		turret_node = String((turret as Dictionary).get("node", turret_node))
	else:
		var pivot: Variant = _vector(data.get("turret_pivot"), flip)
		if pivot != null:
			turret_pivot = pivot
	var gun: Variant = data.get("gun")
	if gun is Dictionary:
		var gun_data: Dictionary = gun
		var pivot: Variant = _vector(gun_data.get("pivot"), flip)
		if pivot != null:
			gun_pivot = (pivot as Vector3) - turret_pivot
		gun_length = float(gun_data.get("length_pivot_to_muzzle", gun_data.get("length", gun_length)))
		gun_node = String(gun_data.get("node", gun_node))
		_read_depression(gun_data.get("depression_vs_hull"), flip)
		barrel_node = String(gun_data.get("barrel_node", barrel_node))
		var barrel_data: Variant = gun_data.get("barrel")
		if barrel_data is Dictionary:
			barrel_node = String((barrel_data as Dictionary).get("node", barrel_node))
		var coax: Variant = _vector(gun_data.get("coax_muzzle_local"), flip)
		if coax != null:
			coax_muzzle = coax
		case_scene = String(gun_data.get("case_scene", data.get("case_scene", "")))
		var eject: Variant = _vector(gun_data.get("case_ejection_point"), flip)
		var eject_dir: Variant = _vector(gun_data.get("case_ejection_dir"), flip)
		# "case_ejection_space": "local" (del nodo Gun, por defecto) o "model" (absoluto del modelo).
		var eject_local := not String(gun_data.get("case_ejection_space", "local")).begins_with("model")
		if eject != null and eject_dir != null and (eject_local or pivot != null):
			has_case_eject = true
			case_eject_offset = (eject as Vector3) if eject_local else (eject as Vector3) - (pivot as Vector3)
			case_eject_direction = (eject_dir as Vector3).normalized()
	else:
		var pivot: Variant = _vector(data.get("gun_pivot"), flip)
		if pivot != null:
			gun_pivot = pivot
		gun_length = float(data.get("gun_length", gun_length))
	# Casco.
	var hull_min := Vector3(-definition.hull_width * 0.5, rest_y - contact_radius + definition.ground_clearance, -definition.hull_length * 0.5)
	var hull_max := Vector3(definition.hull_width * 0.5, turret_pivot.y, definition.hull_length * 0.5)
	var dimensions: Variant = data.get("dimensions")
	if dimensions is Dictionary:
		var low: Variant = _vector((dimensions as Dictionary).get("hull_bounds_min"), false)
		var high: Variant = _vector((dimensions as Dictionary).get("hull_bounds_max"), false)
		if low != null and high != null:
			hull_min = (low as Vector3).min(high as Vector3)
			hull_max = (low as Vector3).max(high as Vector3)
	var deck := minf(hull_max.y, turret_pivot.y)
	derive_hull_boxes(hull_min.y, deck, maxf(absf(hull_min.x), absf(hull_max.x)), hull_max.z - hull_min.z - 0.15)
	var boxes: Variant = data.get("hull_boxes")
	if boxes is Array and not (boxes as Array).is_empty():
		hull_boxes.clear()
		for box: Variant in boxes:
			if box is Dictionary:
				var c: Variant = _vector((box as Dictionary).get("center"), flip)
				var s: Variant = _vector((box as Dictionary).get("size"), false)
				if c != null and s != null:
					var size := (s as Vector3).abs()
					hull_boxes.append(AABB((c as Vector3) - size * 0.5, size))
	_read_smoke(data, flip)
	if data.get("tow_launcher") is Dictionary and not flip:
		missile_launcher = data["tow_launcher"]
	if not flip:
		_read_ramp(data)
		_read_side_doors(data)
	var grenades: Variant = data.get("grenade_launcher")
	if grenades is Dictionary:
		var at: Variant = _vector((grenades as Dictionary).get("pivot"), flip)
		var mouth: Variant = _vector((grenades as Dictionary).get("muzzle_local"), flip)
		if at != null and mouth != null:
			grenade_node = String((grenades as Dictionary).get("node", ""))
			grenade_pivot = (at as Vector3) - turret_pivot
			grenade_muzzle = mouth
	var com: Variant = _vector(data.get("center_of_mass"), flip)
	center_of_mass = com if com != null else Vector3(0.0, (hull_min.y + deck) * 0.5, road_wheel_mid_z())
	return true


## Toma las ruedas de los nodos nombrados del modelo (posición respecto de la raíz; radio por la
## caja de la malla). Devuelve false si falta el tren de rodaje completo.
func apply_model_nodes(model: Node3D, definition: VehicleDefinition) -> bool:
	var found: Array[WheelSpec] = []
	for node in model.find_children("*", "Node3D", true, false):
		var kind := kind_of_node(node.name)
		if kind < 0:
			continue
		var node_3d := node as Node3D
		var spec := WheelSpec.new()
		spec.node_name = String(model.get_path_to(node_3d))
		spec.kind = kind
		spec.center = _relative_transform(model, node_3d).origin
		var box := _mesh_box(node_3d)
		spec.radius = box.size.y * 0.5 if box.size.y > 0.01 else definition.road_wheel_radius
		found.append(spec)
	# El piñón va adelante: si en el modelo queda en +Z, el modelo mira a +Z y se gira.
	var sprocket_z := 0.0
	var idler_z := 0.0
	for spec in found:
		if spec.kind == Kind.SPROCKET:
			sprocket_z += spec.center.z
		elif spec.kind == Kind.IDLER:
			idler_z += spec.center.z
	var faces_plus_z := sprocket_z > idler_z
	for spec in found:
		if faces_plus_z:
			spec.center = Vector3(-spec.center.x, spec.center.y, -spec.center.z)
		spec.side = -1 if spec.center.x < 0.0 else 1
	if not _has_full_running_gear(found):
		warnings.append("el modelo no trae el tren de rodaje completo con nombres: se usa el provisional")
		return false
	var road_count := 0
	var rest_y := 0.0
	contact_radius = 0.0
	for spec in found:
		if spec.kind == Kind.ROAD:
			contact_radius += spec.radius + track_thickness
			rest_y += spec.center.y
			road_count += 1
			spec.center.y -= definition.static_compression
	contact_radius /= road_count
	rest_y /= road_count
	ground_offset = contact_radius - rest_y
	wheels = found
	model_faces_plus_z = faces_plus_z
	derive_hull_boxes(rest_y - contact_radius + definition.ground_clearance, turret_pivot.y,
		definition.hull_width * 0.5, definition.hull_length - 0.15)
	return true


## Cajas de choque del casco que dejan libre la cinta: una baja entre las orugas y una alta encima
## de ellas. `floor_y`: fondo del casco; `deck_y`: techo (aro de la torreta).
func derive_hull_boxes(floor_y: float, deck_y: float, half_width: float, length: float) -> void:
	hull_boxes.clear()
	var inner := track_free_inner_x()
	var track_top := track_free_top_y()
	var low_top := maxf(track_top, floor_y + 0.2)
	hull_boxes.append(AABB(Vector3(-inner, floor_y, -length * 0.5), Vector3(inner * 2.0, low_top - floor_y, length)))
	if deck_y > low_top + 0.05:
		hull_boxes.append(AABB(Vector3(-half_width, low_top, -length * 0.5), Vector3(half_width * 2.0, deck_y - low_top, length)))


## JUG-216: mitad del ancho libre entre las dos cintas (el casco bajo cabe en |x| menor que esto).
func track_free_inner_x() -> float:
	var inner := INF
	for side: int in [-1, 1]:
		inner = minf(inner, absf(track_x(side)) - track_width * 0.5 - HULL_GAP)
	return inner


## JUG-216: altura sobre la que el casco puede pasar por encima de las cintas (con el recorrido de la
## suspensión): debajo, a los lados, queda libre para la oruga suelta.
func track_free_top_y() -> float:
	var track_top := -INF
	for wheel in wheels:
		var top := wheel.center.y + wheel.radius + track_clearance + track_thickness
		if wheel.kind == Kind.ROAD:
			top += 0.3
		track_top = maxf(track_top, top)
	return track_top + HULL_GAP


## Elevación mínima (grados) con la torreta girada `yaw_degrees` (+ a la izquierda), interpolada en
## la tabla; `fallback` si no hay tabla.
func min_elevation_at(yaw_degrees: float, fallback: float) -> float:
	var n := depression_yaw_deg.size()
	if n == 0:
		return fallback
	var yaw := fposmod(yaw_degrees, 360.0)
	for i in n:
		var a := depression_yaw_deg[i]
		var b := depression_yaw_deg[(i + 1) % n] + (360.0 if i == n - 1 else 0.0)
		var y := yaw if yaw >= a else yaw + 360.0
		if y >= a and y <= b:
			var t := (y - a) / maxf(b - a, 0.001)
			return maxf(fallback, lerpf(depression_min_deg[i], depression_min_deg[(i + 1) % n], t))
	return maxf(fallback, depression_min_deg[0])


## JUG-216: "smoke_launchers": {"tubes": [{"origin": [x,y,z] (modelo, torreta a 0°), "azimuth_deg" (+ a la
## izquierda del frente de la torreta), "elevation_deg", "side"}]} y "exhaust": {"point", "direction"}.
func _read_smoke(data: Dictionary, flip: bool) -> void:
	var launchers: Variant = data.get("smoke_launchers")
	if launchers is Dictionary and (launchers as Dictionary).get("tubes") is Array:
		for entry: Variant in (launchers as Dictionary)["tubes"]:
			if not entry is Dictionary:
				continue
			var origin: Variant = _vector((entry as Dictionary).get("origin"), flip)
			if origin == null:
				warnings.append("rig.json: tubo de humo sin «origin»")
				continue
			var tube := SmokeTube.new()
			tube.origin = (origin as Vector3) - turret_pivot
			var azimuth := deg_to_rad(float((entry as Dictionary).get("azimuth_deg", 0.0)))
			var elevation := deg_to_rad(float((entry as Dictionary).get("elevation_deg", 25.0)))
			tube.direction = Basis(Vector3.UP, azimuth) * Vector3(0.0, sin(elevation), -cos(elevation))
			var side_name := String((entry as Dictionary).get("side", ""))
			tube.side = -1 if side_name == "left" or (side_name.is_empty() and azimuth >= 0.0) else 1
			smoke_tubes.append(tube)
	var exhaust: Variant = data.get("exhaust")
	if exhaust is Dictionary:
		var point: Variant = _vector((exhaust as Dictionary).get("point"), flip)
		var direction: Variant = _vector((exhaust as Dictionary).get("direction"), flip)
		if point != null:
			has_exhaust = true
			exhaust_point = point
			exhaust_direction = (direction as Vector3).normalized() if direction != null else Vector3.UP


## JUG-225: rampa trasera y compartimento de tropas (ver el encabezado).
func _read_ramp(data: Dictionary) -> void:
	var nodes: Variant = data.get("nodes")
	if nodes is Dictionary:
		interior_node = String((nodes as Dictionary).get("interior", ""))
		interior_ceiling_node = String((nodes as Dictionary).get("interior_ceiling", ""))
	var ramp: Variant = data.get("ramp")
	if ramp is Dictionary:
		var r: Dictionary = ramp
		var pivot: Variant = _vector(r.get("pivot"), false)
		var box: Variant = r.get("collision_box_local")
		if pivot == null or not r.has("closed_angle_deg") or not r.has("open_angle_deg") or not box is Dictionary:
			warnings.append("rig.json: «ramp» incompleta (pivot, ángulos o caja de choque)")
		else:
			has_ramp = true
			ramp_node = String(r.get("node", "Ramp"))
			ramp_pivot = pivot
			ramp_closed_angle = deg_to_rad(float(r["closed_angle_deg"]))
			ramp_open_angle = deg_to_rad(float(r["open_angle_deg"]))
			ramp_max_open_angle = deg_to_rad(float(r.get("max_open_angle_deg", float(r["open_angle_deg"]) + 10.0)))
			var center: Variant = _vector((box as Dictionary).get("center"), false)
			var size: Variant = _vector((box as Dictionary).get("size"), false)
			if center != null and size != null:
				ramp_box = AABB((center as Vector3) - (size as Vector3).abs() * 0.5, (size as Vector3).abs())
			var tips: Variant = r.get("tip_points_local")
			if tips is Array:
				for tip: Variant in tips:
					var p: Variant = _vector(tip, false)
					if p != null:
						ramp_tips.append(p)
	var troop: Variant = data.get("troop_compartment")
	if troop is Dictionary:
		var t: Dictionary = troop
		if t.get("seats") is Array:
			for entry: Variant in t["seats"]:
				if not entry is Dictionary:
					continue
				var position: Variant = _vector((entry as Dictionary).get("position"), false)
				if position == null:
					continue
				var seat := SeatSpec.new()
				seat.position = position
				var forward: Variant = _vector((entry as Dictionary).get("forward"), false)
				seat.forward = (forward as Vector3).normalized() if forward != null else Vector3.FORWARD
				seats.append(seat)
		var exit: Variant = _vector(t.get("exit_point"), false)
		if exit != null:
			exit_point = exit
		var low: Variant = _vector(t.get("free_box_min"), false)
		var high: Variant = _vector(t.get("free_box_max"), false)
		if low != null and high != null:
			compartment_free_box = AABB((low as Vector3).min(high as Vector3), ((high as Vector3) - (low as Vector3)).abs())


## JUG-291: "side_doors": {"doors": [{"side", "region", "exit_point", "sill", "out" (hacia dónde da; por defecto, su costado), "leaves": [{"node", "axis_local",
## "open_angle_deg", "start", "end"}]}]}.
func _read_side_doors(data: Dictionary) -> void:
	var block: Variant = data.get("side_doors")
	if not block is Dictionary or not (block as Dictionary).get("doors") is Array:
		return
	for entry: Variant in (block as Dictionary)["doors"]:
		if not entry is Dictionary:
			continue
		var d: Dictionary = entry
		var exit: Variant = _vector(d.get("exit_point"), false)
		if exit == null or not d.get("leaves") is Array:
			warnings.append("rig.json: puerta lateral sin «exit_point» o sin «leaves»")
			continue
		var door := SideDoor.new()
		door.side = -1 if String(d.get("side", "left")) == "left" else 1
		door.region = String(d.get("region", ""))
		door.exit_point = exit
		var sill: Variant = _vector(d.get("sill"), false)
		door.sill = sill if sill != null else exit
		var out: Variant = _vector(d.get("out"), false)
		door.out = (out as Vector3).normalized() if out != null else Vector3(door.side, 0.0, 0.0)
		for raw: Variant in d["leaves"]:
			var axis: Variant = _vector((raw as Dictionary).get("axis_local"), false)
			var leaf := DoorLeaf.new()
			leaf.node_name = String((raw as Dictionary).get("node", ""))
			leaf.axis = (axis as Vector3).normalized() if axis != null else Vector3.UP
			leaf.open_angle = deg_to_rad(float((raw as Dictionary).get("open_angle_deg", 90.0)))
			leaf.start = float((raw as Dictionary).get("start", 0.0))
			leaf.end = float((raw as Dictionary).get("end", 1.0))
			door.leaves.append(leaf)
		side_doors.append(door)


func _read_depression(value: Variant, flip: bool) -> void:
	if not value is Array:
		return
	var pairs: Array = []
	for entry: Variant in value:
		if entry is Dictionary and (entry as Dictionary).has("turret_yaw_deg"):
			var yaw := float((entry as Dictionary)["turret_yaw_deg"]) + (180.0 if flip else 0.0)
			pairs.append([fposmod(yaw, 360.0), float((entry as Dictionary).get("min_elevation_deg_without_hull_contact", -90.0))])
	pairs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	depression_yaw_deg.clear()
	depression_min_deg.clear()
	for pair: Array in pairs:
		depression_yaw_deg.append(pair[0])
		depression_min_deg.append(pair[1])


## Z media de las ruedas de rodaje: el peso queda repartido por igual entre ellas.
func road_wheel_mid_z() -> float:
	var sum := 0.0
	var count := 0
	for wheel in wheels:
		if wheel.kind == Kind.ROAD:
			sum += wheel.center.z
			count += 1
	return sum / maxf(count, 1.0)


## Tipo de rueda por el nombre de un nodo (−1 si no es una rueda).
static func kind_of_node(node_name: String) -> int:
	for prefix: String in NODE_PREFIXES:
		if node_name.begins_with(prefix):
			return NODE_PREFIXES[prefix]
	return -1


func side_wheels(side: int, kind: int) -> Array[WheelSpec]:
	var result: Array[WheelSpec] = []
	for wheel in wheels:
		if wheel.side == side and wheel.kind == kind:
			result.append(wheel)
	return result


## Centro lateral de la oruga de `side`: el del rig o el promedio de sus ruedas de rodaje.
func track_x(side: int) -> float:
	var given := track_center_x[0 if side < 0 else 1]
	if not is_nan(given):
		return given
	var road := side_wheels(side, Kind.ROAD)
	var sum := 0.0
	for wheel in road:
		sum += wheel.center.x
	return sum / maxf(road.size(), 1.0)


## Radio del recorrido de la cinta (su línea de pernos) alrededor de una rueda de radio `wheel_radius`.
func belt_radius(wheel_radius: float) -> float:
	return wheel_radius + track_clearance + track_thickness * 0.5


func _add_wheel(node_name: String, kind: int, side: int, center: Vector3, radius: float) -> void:
	var spec := WheelSpec.new()
	spec.node_name = node_name
	spec.kind = kind
	spec.side = side
	spec.center = center
	spec.radius = radius
	wheels.append(spec)


func _has_full_running_gear(list: Array[WheelSpec]) -> bool:
	for side: int in [-1, 1]:
		var counts := {Kind.ROAD: 0, Kind.SPROCKET: 0, Kind.IDLER: 0}
		for wheel in list:
			if wheel.side == side and counts.has(wheel.kind):
				counts[wheel.kind] += 1
		if counts[Kind.ROAD] < 2 or counts[Kind.SPROCKET] < 1 or counts[Kind.IDLER] < 1:
			return false
	return true


static func _vector(value: Variant, flip: bool) -> Variant:
	if not value is Array or (value as Array).size() != 3:
		return null
	var array: Array = value
	var v := Vector3(float(array[0]), float(array[1]), float(array[2]))
	return Vector3(-v.x, v.y, -v.z) if flip else v


static func _relative_transform(root: Node3D, node: Node3D) -> Transform3D:
	var result := node.transform
	var parent := node.get_parent() as Node3D
	while parent != null and parent != root:
		result = parent.transform * result
		parent = parent.get_parent() as Node3D
	return result


static func _mesh_box(node: Node3D) -> AABB:
	var mesh_instance := node as MeshInstance3D
	if mesh_instance == null:
		for child in node.find_children("*", "MeshInstance3D", true, false):
			mesh_instance = child as MeshInstance3D
			break
	if mesh_instance == null or mesh_instance.mesh == null:
		return AABB()
	return mesh_instance.mesh.get_aabb()
