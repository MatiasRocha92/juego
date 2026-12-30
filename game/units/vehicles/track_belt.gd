class_name TrackBelt
extends MultiMeshInstance3D

## Cinta de una oruga sana (JUG-211): eslabones en un MultiMesh (una llamada de dibujo) que recorren
## piñón → ruedas de rodaje → tensora → rodillos de retorno siguiendo la altura real de cada rueda de
## rodaje (su suspensión), con caída entre los rodillos de retorno y avance según la velocidad de la
## cinta. Hijo del vehículo: las posiciones son del sistema del casco. Solo dibujo: el estado (fase,
## velocidad, si está cortada) lo lleva VehicleState.

var side: int = -1
## Cantidad de eslabones y largo fijo de la cinta (m).
var link_count: int = 0
var track_length: float = 0.0
var pitch: float = 0.152
## Posición lateral de la cinta (X del casco).
var track_x: float = 0.0
## Último recorrido y posiciones de los eslabones (sistema del casco), para pruebas y la rotura.
var path: TrackPath
var link_positions: PackedVector3Array = PackedVector3Array()
var link_tangents: PackedVector3Array = PackedVector3Array()
## Coste de la última actualización (µs).
var last_update_usec: int = 0

var _circle_centers: PackedVector2Array = PackedVector2Array()
var _circle_radii: PackedFloat32Array = PackedFloat32Array()
var _hanging: PackedByteArray = PackedByteArray()
## Para cada círculo del recorrido: índice de rueda de rodaje en el vehículo (−1 si es fija).
var _road_index: PackedInt32Array = PackedInt32Array()
var _sag_ratio: float = 0.035
var _positions_2d: PackedVector2Array = PackedVector2Array()
var _tangents_2d: PackedVector2Array = PackedVector2Array()
var _buffer: PackedFloat32Array = PackedFloat32Array()
var _sim: RefCounted = NativeCode.make(&"BeltSim")


## `road_order`: índices (en el vehículo) de las ruedas de rodaje de este lado, en el orden del rig.
func setup(vehicle_side: int, rig: VehicleRig, definition: VehicleDefinition, link_mesh: Mesh,
		road_order: PackedInt32Array, static_compression: float) -> void:
	side = vehicle_side
	pitch = rig.track_pitch
	_sag_ratio = definition.track_sag_ratio
	track_x = rig.track_x(side)
	var road := rig.side_wheels(side, VehicleRig.Kind.ROAD)
	var sprocket := rig.side_wheels(side, VehicleRig.Kind.SPROCKET)[0]
	var idler := rig.side_wheels(side, VehicleRig.Kind.IDLER)[0]
	var rollers := rig.side_wheels(side, VehicleRig.Kind.RETURN)
	# Orden de recorrido: piñón (adelante), ruedas de rodaje de adelante hacia atrás, tensora,
	# rodillos de atrás hacia adelante. El piñón está adelante (−Z); si el rig lo pone atrás, igual
	# funciona porque se ordena por Z.
	var road_pairs: Array = []
	for i in road.size():
		road_pairs.append([road[i].center.z, i])
	road_pairs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var front_is_sprocket := sprocket.center.z <= idler.center.z
	var front := sprocket if front_is_sprocket else idler
	var rear := idler if front_is_sprocket else sprocket
	_add_circle(front.center, rig.belt_radius(front.radius), -1, false)
	for pair: Array in road_pairs:
		var i: int = pair[1]
		_add_circle(road[i].center + Vector3.UP * static_compression, rig.belt_radius(road[i].radius), road_order[i], false)
	_add_circle(rear.center, rig.belt_radius(rear.radius), -1, true)
	var roller_pairs: Array = []
	for roller in rollers:
		roller_pairs.append([roller.center.z, roller])
	roller_pairs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for pair: Array in roller_pairs:
		var roller: VehicleRig.WheelSpec = pair[1]
		_add_circle(roller.center, rig.belt_radius(roller.radius), -1, true)
	# Largo fijo: el del recorrido en reposo con la caída nominal.
	var nominal := TrackPath.build(_circle_centers, _circle_radii, _hanging, 0.0, _sag_ratio)
	link_count = maxi(8, roundi(nominal.length / pitch))
	track_length = nominal.length
	_positions_2d.resize(link_count)
	_tangents_2d.resize(link_count)
	link_positions.resize(link_count)
	link_tangents.resize(link_count)
	_buffer.resize(link_count * 12)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = link_mesh
	mm.instance_count = link_count
	multimesh = mm
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## Rehace el recorrido con la compresión actual de cada rueda de rodaje y coloca los eslabones.
func update_links(road_centers_y: PackedFloat32Array, phase: float) -> void:
	var t0 := Time.get_ticks_usec()
	for k in _road_index.size():
		var road_index := _road_index[k]
		if road_index >= 0:
			_circle_centers[k].y = road_centers_y[road_index]
	if _sim != null:
		# JUG-330: lo mismo en C++ (native/src/belt_sim.cpp).
		_sim.call(&"update", _circle_centers, _circle_radii, _hanging, track_length, _sag_ratio, phase, link_count, track_x)
		link_positions = _sim.call(&"get_positions")
		link_tangents = _sim.call(&"get_tangents")
		_buffer = _sim.call(&"get_buffer")
		if path == null:
			path = TrackPath.new()
		var sizes: PackedFloat32Array = _sim.call(&"get_measures")
		path.length = sizes[0]
		path.tight_length = sizes[1]
		path.max_sag = sizes[2]
		path.stretch = sizes[3]
		if visible:
			multimesh.buffer = _buffer
		last_update_usec = Time.get_ticks_usec() - t0
		return
	path = TrackPath.build(_circle_centers, _circle_radii, _hanging, track_length, _sag_ratio)
	path.place(phase, link_count, _positions_2d, _tangents_2d)
	for i in link_count:
		var p := _positions_2d[i]
		var t := _tangents_2d[i]
		var origin := Vector3(track_x, p.y, p.x)
		link_positions[i] = origin
		link_tangents[i] = Vector3(0.0, t.y, t.x)
		var b := i * 12
		# Base: X lateral, Z a lo largo de la cinta, Y hacia adentro (hacia las ruedas).
		_buffer[b] = 1.0
		_buffer[b + 1] = 0.0
		_buffer[b + 2] = 0.0
		_buffer[b + 3] = origin.x
		_buffer[b + 4] = 0.0
		_buffer[b + 5] = t.x
		_buffer[b + 6] = t.y
		_buffer[b + 7] = origin.y
		_buffer[b + 8] = 0.0
		_buffer[b + 9] = -t.y
		_buffer[b + 10] = t.x
		_buffer[b + 11] = origin.z
	if visible:
		multimesh.buffer = _buffer
	last_update_usec = Time.get_ticks_usec() - t0


## Transformación (sistema del casco) del eslabón `i` según la última actualización.
func link_transform(i: int) -> Transform3D:
	var z := link_tangents[i]
	var y := Vector3(0.0, z.z, -z.y)
	return Transform3D(Basis(Vector3.RIGHT, y, z), link_positions[i])


## Índice del eslabón más cercano a `local_point` (sistema del casco).
func nearest_link(local_point: Vector3) -> int:
	var best := 0
	var best_distance := INF
	for i in link_count:
		var d := link_positions[i].distance_squared_to(local_point)
		if d < best_distance:
			best_distance = d
			best = i
	return best


## Distancias entre eslabones consecutivos (mínima y máxima, m), para comprobar que no hay huecos.
func spacing_range() -> Vector2:
	var low := INF
	var high := 0.0
	for i in link_count:
		var d := link_positions[i].distance_to(link_positions[(i + 1) % link_count])
		low = minf(low, d)
		high = maxf(high, d)
	return Vector2(low, high)


func _add_circle(center: Vector3, radius: float, road_index: int, hanging_after: bool) -> void:
	_circle_centers.append(Vector2(center.z, center.y))
	_circle_radii.append(radius)
	_hanging.append(1 if hanging_after else 0)
	_road_index.append(road_index)
