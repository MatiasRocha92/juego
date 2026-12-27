class_name VehicleTrackMarker
extends Node

## JUG-266 (D526): huellas de los vehículos en GroundMarks. Por cada oruga con ruedas apoyadas, el rectángulo que
## pisa (de la primera a la última rueda que apoya, más el radio de contacto, y el ancho de la oruga) se marca cada
## vez que se movió STEP_M o giró STEP_RAD: andando deja dos bandas con tacos; girando en el lugar, un círculo raspado.
## Con la oruga cortada las ruedas pisan solas (huella angosta, sin tacos). Solo lee el vehículo; no lo cambia.

const STEP_M: float = 0.2
const STEP_RAD: float = 0.07
## Las ruedas sueltas sin oruga: ancho de la huella (fracción del de la oruga).
const BARE_WHEEL_WIDTH: float = 0.6
## JUG-291: vehículo de ruedas: huella de un neumático (fracción del radio, a lo largo) y cada cuánto marca (m).
const TIRE_PATCH: float = 1.1
const TIRE_STEP_M: float = 0.35
## En un camino (set_on_road) la oruga pisa el pavimento: casi no marca.
const ROAD_FACTOR: float = 0.1
## JUG-272: ancho de la tierra corrida a cada lado en el barro (m); en lo demás, GroundMarks.BERM_M.
const MUD_BERM_M: float = 0.42

var marks: GroundMarks
## JUG-268: surcos (puede faltar).
var ruts: TerrainRuts
## JUG-272: relieve de la huella en el barro (puede faltar).
var patches: RutPatches
## JUG-271: la oruga borra las pisadas que aplasta (puede faltar).
var footprints: Footprints
## JUG-273: barro en el vehículo y pedazos que la oruga aplasta (pueden faltar).
var mud: VehicleMud
var splats: MudSplats
## JUG-269: bordes de trinchera que se desmoronan al pisarlos (puede faltar).
var trenches: TrenchService
var vehicles: Array[TrackedVehicle] = []
## Por vehículo: [centro xz de la oruga izquierda, de la derecha, rumbo de cada una] de su última pisada.
var _last: Dictionary = {}


func register(vehicle: TrackedVehicle) -> void:
	if not vehicles.has(vehicle):
		vehicles.append(vehicle)
	if vehicle.tires != null:
		# JUG-293: la llanta sola se clava en lo blando y raspa en lo duro.
		vehicle.tires.softness_at = func(point: Vector3) -> float: return marks.softness_at(point) if marks != null else 0.5


func _physics_process(_delta: float) -> void:
	if marks == null:
		return
	for i in range(vehicles.size() - 1, -1, -1):
		var v := vehicles[i]
		if not is_instance_valid(v) or not v.is_inside_tree():
			_last.erase(v)
			vehicles.remove_at(i)
			continue
		mark(v)


## Marca las orugas de `v` si se movió o giró lo suficiente desde la última vez. Devuelve cuántas marcó.
func mark(v: TrackedVehicle, force: bool = false) -> int:
	if v.rig == null or v.state.wheel_ground.size() != v.road_wheels.size():
		return 0
	var forward3 := -v.global_transform.basis.z
	var forward := Vector2(forward3.x, forward3.z)
	if forward.length_squared() < 1e-4:
		return 0
	forward = forward.normalized()
	var heading := atan2(forward.y, forward.x)
	var placed := 0
	if v.rig.wheeled:
		return _mark_tires(v, forward, heading, force)
	var last: Array = _last.get(v, [Vector2.INF, Vector2.INF, 0.0, 0.0])
	for track in 2:
		var first := INF
		var front := -INF
		var middle := Vector3.ZERO
		var count := 0
		for w in v.road_wheels.size():
			if v.road_track[w] != track or not v.state.wheel_contact[w]:
				continue
			var p: Vector3 = v.state.wheel_ground[w]
			var along := Vector2(p.x, p.z).dot(forward)
			first = minf(first, along)
			front = maxf(front, along)
			middle += p
			count += 1
		if count == 0:
			continue
		middle /= count
		var center := Vector2(middle.x, middle.z)
		var along_mid := center.dot(forward)
		center += forward * ((first + front) * 0.5 - along_mid)
		var before: Vector2 = last[track]
		if not force and before != Vector2.INF and before.distance_to(center) < STEP_M \
				and absf(angle_difference(float(last[2 + track]), heading)) < STEP_RAD:
			continue
		var turned := absf(angle_difference(float(last[2 + track]), heading))
		last[track] = center
		last[2 + track] = heading
		var broken := v.is_track_broken(track)
		var length := front - first + v.rig.contact_radius * 2.0
		var width := v.rig.track_width * (BARE_WHEEL_WIDTH if broken else 1.0)
		_press(v, middle, center, forward, length, width, before, turned)
		placed += 1
	_last[v] = last
	return placed


## JUG-291: neumáticos: marcan el primer eje y el último de cada lado (los del medio pisan su rastro).
func _mark_tires(v: TrackedVehicle, forward: Vector2, heading: float, force: bool) -> int:
	var last: Array = _last.get(v, [])
	if last.is_empty():
		for k in 4:
			last.append(Vector2.INF)
	var placed := 0
	for track in 2:
		for end in 2:
			var wheel := -1
			for w in v.road_wheels.size():
				if v.road_track[w] == track and v.state.wheel_contact[w] and (wheel < 0 \
						or (v.road_wheels[w].center.z < v.road_wheels[wheel].center.z) == (end == 0)):
					wheel = w
			if wheel < 0:
				continue
			var middle: Vector3 = v.state.wheel_ground[wheel]
			var center := Vector2(middle.x, middle.z)
			var k := track * 2 + end
			var before: Vector2 = last[k]
			if not force and before != Vector2.INF and before.distance_to(center) < TIRE_STEP_M:
				continue
			last[k] = center
			var angle := v.wheeled_gear.wheel_angles[wheel] if v.wheeled_gear != null else 0.0
			_press(v, middle, center, forward.rotated(angle), v.road_wheels[wheel].radius * TIRE_PATCH, v.tires.contact_width(wheel) if v.tires != null else v.rig.tire_width, before, 0.0)
			placed += 1
	_last[v] = last
	return placed


## Una pisada: marca, relieve, surco, barro que se pega y borde de trinchera que cede.
func _press(v: TrackedVehicle, middle: Vector3, center: Vector2, forward: Vector2, length: float, width: float, before: Vector2,
		turned: float) -> void:
	var strength := marks.softness_at(middle) * (ROAD_FACTOR if v.state.on_road else 1.0)
	var berm := GroundMarks.BERM_M
	if patches != null and not v.state.on_road:
		berm = lerpf(berm, MUD_BERM_M, patches.mud_at(middle))
		patches.cover(Vector3(center.x, middle.y, center.y), forward, length, width, berm)
	marks.stamp(Vector3(center.x, middle.y, center.y), forward, length, width, strength, berm)
	if footprints != null:
		footprints.erase_rect(Vector3(center.x, middle.y, center.y), forward, length, width)
	if splats != null:
		splats.crush(Vector3(center.x, middle.y, center.y), forward, length, width)
	if mud != null and before != Vector2.INF:
		var here := patches.mud_at(middle) if patches != null and not v.state.on_road else 0.0
		mud.travelled(v, maxf(before.distance_to(center), turned * length * 0.25), here, v.linear_velocity.length(), middle)
	# JUG-268: hunde según lo que avanzó la oruga (o lo que raspó girando: un cuarto del largo por radián) desde la
	# pisada anterior; la primera (recién puesto) no cava.
	if ruts != null and before != Vector2.INF and not v.state.on_road:
		var travel := maxf(before.distance_to(center), turned * length * 0.25)
		ruts.sink(Vector3(center.x, middle.y, center.y), forward, length, width, clampf(travel / length, 0.0, 1.0))
	if trenches != null and before != Vector2.INF:
		var moved := maxf(before.distance_to(center), turned * length * 0.25)
		trenches.crumble_edge(Vector3(center.x, middle.y, center.y), forward, length, width, clampf(moved / length, 0.0, 1.0))
