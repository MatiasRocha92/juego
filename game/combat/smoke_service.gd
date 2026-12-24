class_name SmokeService
extends Node

## JUG-061 (D245): humo de las granadas de humo. Una nube es un hecho de simulación: tapa la vista
## (PerceptionService) a quien mira a través de más de OPAQUE_LENGTH de humo espeso. Dentro de una
## habitación llena la habitación (su caja); fuera, una caja de OUTDOOR_SIZE alrededor del punto. Se
## espesa en GROW_SECONDS, dura LAST_SECONDS y se aclara en FADE_SECONDS. No tapa las balas ni
## hace daño. Llamar desde el hilo principal en la física.
## JUG-218: afuera y con viento (`drift`), la granada de mano es una pluma como la del dibujo
## (dibujos/humo.png): el bote suelta humo durante LAST_SECONDS; cada bocanada viaja con el viento que
## sopla en cada momento (SmokeWind: cambia de dirección despacio), así la pluma se curva cuando el viento
## gira. Por los metros que lleva recorridos cada bocanada se sabe cuán ancha, alta y espesa es: densa
## hasta 10 m, se aclara de 10 a 20 m, media de 20 a 30 m, tenue de 30 a 40 m y después se deshace.
## Se arma con tramos de caja entre bocanadas (`Cloud.segments`), rehechos en cada paso de física.
## Las nubes de caja (vehículos: `plume` false) se corren enteras con el mismo viento.

## Granadas de humo que lleva cada soldado (`Soldier.smoke_grenades`).
const CARRIED: int = 1
const GROW_SECONDS: float = 2.0
## JUG-218: lo que humea el bote (M18: 50–90 s, 60 s de media; antes 30 s).
const LAST_SECONDS: float = 60.0
const FADE_SECONDS: float = 5.0
## Metros de humo espeso a través de los que ya no se ve: dentro de una habitación se ve a quien está
## cerca (combate a corta distancia), no de una punta a otra ni desde fuera por la ventana.
const OPAQUE_LENGTH: float = 3.0
## JUG-222: un vehículo que cruza humo espeso a más de WAKE_MIN_SPEED m/s deja detrás, por WAKE_SECONDS, un
## hueco de WAKE_RADIUS_M donde el humo tapa hasta WAKE_CUT menos (lo aparta y lo arrastra). Se anota cada
## WAKE_STEP_TICKS. Los soldados no abren huecos (desplazan muy poco humo). JUG-223: el hueco viaja con el
## viento igual que las nubes (corrido por el desplazamiento de SmokeWind desde que se abrió × PLUME_SPEED).
const WAKE_MIN_SPEED: float = 2.0
const WAKE_RADIUS_M: float = 2.5
const WAKE_SECONDS: float = 3.0
const WAKE_CUT: float = 0.5
const WAKE_STEP_TICKS: int = 15
## JUG-139 (D333): del tamaño del núcleo espeso del humo de granada volumétrico (antes 5 × 2,5 × 5 m).
## JUG-140 (D334): humo denso y bajo: más ancho y menos alto. Sin viento (sin humo volumétrico), la caja.
const OUTDOOR_SIZE: Vector3 = Vector3(8.0, 3.0, 6.0)
## JUG-218: pluma. Metros que el chorro del bote tira el humo antes de que lo lleve el viento; metros
## recorridos desde los que ya no queda nada; separación de los tramos (por metros recorridos).
const PLUME_JET_M: float = 2.5
const PLUME_GONE_M: float = 44.0
const PLUME_NODE_M: float = 3.0
## Parte del viento corrido que recorre la pluma (medido en el humo volumétrico: el humo junto al suelo va
## algo más lento que el viento; con 1 la zona que tapa se adelantaba ~8 m a la que se ve).
const PLUME_SPEED: float = 0.85
## Historia del viento corrido: una muestra cada tanto (ticks) y hasta cuánto atrás (s).
const HISTORY_TICKS: int = 30
const HISTORY_SECONDS: float = 240.0
## Paso para integrar el viento cuando el reloj salta (ticks).
const WIND_STEP_TICKS: int = 15
const COLOR: Color = Color(0.82, 0.82, 0.8)
const MAX_ALPHA: float = 0.75

var cloud_count: int = 0
## JUG-138 (D332): dibujo de la nube con el humo volumétrico (SmokeVolumes.add_smoke_grenade: punto del
## suelo, segundos que sale humo). Asignado, no se dibuja la caja; sin él (sin GPU), la caja de siempre.
var visual_sink: Callable
## JUG-139 (D333): velocidad media (m/s, horizontal) a la que el viento corre el humo de granada de afuera
## (SmokeFluid.wind × SmokeFluid.WHITE_DRIFT). JUG-218: SmokeWind la gira y la escala con el tiempo.
## Cero: quieta (sin humo volumétrico): la caja de siempre.
var drift: Vector3 = Vector3.ZERO
var buildings: Array[Building] = []
var _clock: SimulationClock
var _effects_parent: Node3D
var _clouds: Array[Cloud] = []
## JUG-222: vehículos que abren huecos al cruzar el humo, y huecos vivos (x, y, z, tick de fin y, JUG-223,
## desplazamiento del viento al abrirse x, y, z).
var _vehicles: Array[TrackedVehicle] = []
var _wakes: Array[PackedFloat32Array] = []
## JUG-218: viento corrido desde el arranque (m, integral del viento) y metros recorridos (integral de
## su rapidez), al tick `_wind_tick`; y su historia cada HISTORY_TICKS.
var _wind_tick: int = -1
var _offset: Vector3 = Vector3.ZERO
var _path: float = 0.0
var _hist_tick := PackedInt32Array()
var _hist_offset := PackedVector3Array()
var _hist_path := PackedFloat32Array()


class Cloud:
	extends RefCounted
	## De la caja al mundo (el centro de la caja en el origen).
	var transform: Transform3D
	var size: Vector3
	## JUG-139: nube de afuera y su punto del suelo.
	var outdoor: bool = true
	var ground: Vector3
	## JUG-218: pluma de un bote (granada de mano) o caja que se corre entera (vehículos).
	var plume: bool = true
	## Viento corrido y metros recorridos al nacer (para correr las cajas).
	var start_offset: Vector3
	var start_tick: int
	var end_tick: int
	## JUG-216: medidas y tiempos propios (cortina de un vehículo); por defecto los de la granada de mano.
	var base_size: Vector3 = OUTDOOR_SIZE
	var grow_seconds: float = GROW_SECONDS
	var last_seconds: float = LAST_SECONDS
	var fade_seconds: float = FADE_SECONDS
	## JUG-218: tramos de la pluma (caja al mundo, medidas y espesor relativo 0–1) y una esfera que los
	## contiene (para descartar rápido las líneas de vista lejanas). Vacíos: la nube es su caja.
	var segments: Array[Transform3D] = []
	var segment_sizes := PackedVector3Array()
	var segment_density := PackedFloat32Array()
	var bound_center: Vector3
	var bound_radius: float = 0.0
	var mesh: MeshInstance3D
	var material: StandardMaterial3D


func setup(clock: SimulationClock, effects_parent: Node3D = null) -> void:
	_clock = clock
	_effects_parent = effects_parent
	SmokeWind.clock = clock


## Una nube en el punto del suelo `ground`: la habitación en la que cae, o una caja fuera.
## JUG-216 (opcionales, para la cortina de un vehículo): caja de afuera `size` girada `yaw` (rad, alrededor
## de la vertical), segundos espesa `seconds`, crecida `grow` y aclarado `fade`; `draw` false: no la
## dibuja `visual_sink` (la dibuja quien la pide). Sin ellos, la granada de mano de siempre.
## JUG-218: `plume` false: caja que el viento corre entera (no una pluma desde un bote).
func add_cloud(ground: Vector3, seconds: float = LAST_SECONDS, size: Vector3 = OUTDOOR_SIZE, yaw: float = 0.0,
		grow: float = GROW_SECONDS, fade: float = FADE_SECONDS, draw: bool = true, plume: bool = true) -> void:
	_advance_wind()
	var cloud := Cloud.new()
	cloud.base_size = size
	cloud.grow_seconds = maxf(grow, 0.01)
	cloud.last_seconds = seconds
	cloud.fade_seconds = maxf(fade, 0.01)
	cloud.size = size
	cloud.transform = Transform3D(Basis(Vector3.UP, yaw), ground + Vector3.UP * size.y * 0.5)
	cloud.ground = ground
	cloud.plume = plume
	cloud.start_offset = _offset
	for building in buildings:
		var room_id := building.room_at(ground)
		if room_id == Building.OUTSIDE:
			continue
		var bounds := building.room(room_id).bounds
		cloud.size = bounds.size
		cloud.transform = building.global_transform * Transform3D(Basis.IDENTITY, bounds.get_center())
		cloud.outdoor = false
		break
	cloud.start_tick = _clock.tick
	var seconds_total := cloud.last_seconds + cloud.fade_seconds
	if _is_plume(cloud):
		# Después de apagarse el bote, la última bocanada todavía tiene que recorrer la pluma.
		seconds_total = cloud.last_seconds + PLUME_GONE_M / maxf(Vector3(drift.x, 0.0, drift.z).length() * PLUME_SPEED * (1.0 - SmokeWind.GUST), 0.05)
	cloud.end_tick = _clock.tick + roundi(seconds_total * SimulationClock.TICKS_PER_SECOND)
	if visual_sink.is_valid():
		if draw:
			visual_sink.call(ground, cloud.last_seconds)
	elif _effects_parent != null:
		cloud.mesh = MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = cloud.size * 0.98
		cloud.material = StandardMaterial3D.new()
		cloud.material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cloud.material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cloud.material.albedo_color = Color(COLOR, 0.0)
		box.material = cloud.material
		cloud.mesh.mesh = box
		cloud.mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_effects_parent.add_child(cloud.mesh)
		cloud.mesh.global_transform = cloud.transform
	_shape(cloud)
	_clouds.append(cloud)
	cloud_count += 1


## Espesor de la nube (0 a 1): crece, se mantiene y se aclara. JUG-218: la pluma no se aclara entera: se
## aclara por tramos según lo que recorrió cada bocanada.
func density(cloud: Cloud) -> float:
	var seconds := (_clock.tick - cloud.start_tick) / float(SimulationClock.TICKS_PER_SECOND)
	var grow := clampf(seconds / cloud.grow_seconds, 0.0, 1.0)
	if _is_plume(cloud):
		return grow
	var fade := clampf((cloud.last_seconds + cloud.fade_seconds - seconds) / cloud.fade_seconds, 0.0, 1.0)
	return minf(grow, fade)


## JUG-218: ancho, alto y espesor relativo de la pluma a `s` m recorridos por el humo (dibujos/humo.png):
## nace angosta y baja en el bote y se abre en abanico y en cuña viento abajo.
## Medidas tomadas del humo volumétrico (tools/capture_smoke_plume.gd): núcleo de ~5 m de ancho a 10 m y
## ~8 m a 30 m; alto de ~5 m a 10 m y ~8 m a 30–40 m.
static func plume_width(s: float) -> float:
	return 3.5 + 0.15 * maxf(s, 0.0)


static func plume_height(s: float) -> float:
	return 2.0 + 6.5 * (1.0 - exp(-maxf(s, 0.0) / 12.0))


## Densa hasta 10 m; de 10 a 20 m se aclara hasta 0,65; de 20 a 30 m hasta 0,3; de 30 a 40 m hasta 0,05;
## a PLUME_GONE_M ya no queda nada.
static func plume_density(s: float) -> float:
	if s <= 10.0:
		return 1.0
	if s <= 20.0:
		return lerpf(1.0, 0.65, (s - 10.0) / 10.0)
	if s <= 30.0:
		return lerpf(0.65, 0.3, (s - 20.0) / 10.0)
	if s <= 40.0:
		return lerpf(0.3, 0.05, (s - 30.0) / 10.0)
	return lerpf(0.05, 0.0, clampf((s - 40.0) / (PLUME_GONE_M - 40.0), 0.0, 1.0))


## El viento (m/s, horizontal) que corre el humo ahora.
func wind_now() -> Vector3:
	return SmokeWind.apply(Vector3(drift.x, 0.0, drift.z), _clock.tick / float(SimulationClock.TICKS_PER_SECOND))


func _is_plume(cloud: Cloud) -> bool:
	return cloud.plume and cloud.outdoor and Vector3(drift.x, 0.0, drift.z).length() >= 0.01


## JUG-218: corre el viento hasta el tick actual (por pasos: el reloj puede saltar en las pruebas).
func _advance_wind() -> void:
	if _clock == null:
		return
	if _wind_tick < 0:
		_wind_tick = _clock.tick
		_push_history()
		return
	var flat := Vector3(drift.x, 0.0, drift.z)
	while _wind_tick < _clock.tick:
		var step := mini(WIND_STEP_TICKS, _clock.tick - _wind_tick)
		var dt := step / float(SimulationClock.TICKS_PER_SECOND)
		var mid := (_wind_tick + step * 0.5) / float(SimulationClock.TICKS_PER_SECOND)
		var w := SmokeWind.apply(flat, mid)
		_offset += w * dt
		_path += w.length() * dt
		_wind_tick += step
		if _wind_tick - _hist_tick[_hist_tick.size() - 1] >= HISTORY_TICKS:
			_push_history()


func _push_history() -> void:
	_hist_tick.append(_wind_tick)
	_hist_offset.append(_offset)
	_hist_path.append(_path)
	var keep := roundi(HISTORY_SECONDS * SimulationClock.TICKS_PER_SECOND / HISTORY_TICKS)
	if _hist_tick.size() > keep + 8:
		var cut := _hist_tick.size() - keep
		_hist_tick = _hist_tick.slice(cut)
		_hist_offset = _hist_offset.slice(cut)
		_hist_path = _hist_path.slice(cut)


## Índice de la muestra de historia más reciente con tick ≤ `tick` (−1 si no hay).
func _history_index(tick: int) -> int:
	var lo := 0
	var hi := _hist_tick.size() - 1
	if hi < 0 or tick < _hist_tick[0]:
		return -1
	while lo < hi:
		var mid := (lo + hi + 1) / 2
		if _hist_tick[mid] <= tick:
			lo = mid
		else:
			hi = mid - 1
	return lo


## Viento corrido y metros recorridos al tick `tick` (interpolado en la historia).
func _wind_at(tick: int) -> Array:
	if tick >= _wind_tick:
		return [_offset, _path]
	var i := _history_index(tick)
	if i < 0:
		return [_hist_offset[0], _hist_path[0]]
	var next_tick := _hist_tick[i + 1] if i + 1 < _hist_tick.size() else _wind_tick
	var next_offset := _hist_offset[i + 1] if i + 1 < _hist_tick.size() else _offset
	var next_path := _hist_path[i + 1] if i + 1 < _hist_tick.size() else _path
	var f := clampf(float(tick - _hist_tick[i]) / maxf(next_tick - _hist_tick[i], 1), 0.0, 1.0)
	return [_hist_offset[i].lerp(next_offset, f), lerpf(_hist_path[i], next_path, f)]


## JUG-218: rehace la forma de la nube: la pluma por tramos, o la caja corrida por el viento.
func _shape(cloud: Cloud) -> void:
	if not cloud.outdoor:
		return
	if not _is_plume(cloud):
		if Vector3(drift.x, 0.0, drift.z).length() >= 0.01:
			var moved := (_offset - cloud.start_offset) * PLUME_SPEED
			cloud.transform.origin = cloud.ground + moved + Vector3.UP * cloud.base_size.y * 0.5
		return
	cloud.segments.clear()
	cloud.segment_sizes.clear()
	cloud.segment_density.clear()
	var emit_end := cloud.start_tick + roundi(cloud.last_seconds * SimulationClock.TICKS_PER_SECOND)
	var newest := mini(_clock.tick, emit_end)
	# Bocanadas desde la más nueva (junto al bote) a la más vieja: ticks de nacimiento.
	var births := PackedInt32Array([newest])
	var i := _history_index(newest)
	if i >= 0 and _hist_tick[i] == newest:
		i -= 1
	var last_path: float = _wind_at(newest)[1]
	while i >= 0 and _hist_tick[i] > cloud.start_tick:
		if last_path - _hist_path[i] >= PLUME_NODE_M:
			births.append(_hist_tick[i])
			last_path = _hist_path[i]
		i -= 1
	if births[births.size() - 1] != cloud.start_tick:
		births.append(cloud.start_tick)
	var jet := wind_now()
	jet = jet.normalized() * PLUME_JET_M if jet.length() > 0.01 else Vector3.ZERO
	var points := PackedVector3Array()
	var travelled := PackedFloat32Array()
	for birth in births:
		var at: Array = _wind_at(birth)
		var s: float = (_path - float(at[1])) * PLUME_SPEED + PLUME_JET_M
		points.append(cloud.ground + (_offset - (at[0] as Vector3)) * PLUME_SPEED + jet)
		travelled.append(s)
	# Tramo del bote a la primera bocanada (el chorro).
	if newest == _clock.tick:
		points.insert(0, cloud.ground)
		travelled.insert(0, 0.0)
	var low := Vector3(INF, INF, INF)
	var high := -low
	for k in points.size() - 1:
		var a := points[k]
		var b := points[k + 1]
		var sa := travelled[k]
		var sb := travelled[k + 1]
		if sa >= PLUME_GONE_M:
			break
		if sb > PLUME_GONE_M:
			# Se corta donde ya no queda nada.
			var f := (PLUME_GONE_M - sa) / maxf(sb - sa, 0.001)
			b = a.lerp(b, f)
			sb = PLUME_GONE_M
		var s_mid := (sa + sb) * 0.5
		var flat := Vector3(b.x - a.x, 0.0, b.z - a.z)
		var length := flat.length()
		var along := flat / length if length > 0.01 else Vector3.FORWARD
		# Medio metro de solape para que no queden huecos en las curvas (donde se solapan, cuenta doble).
		var size := Vector3(plume_width(s_mid), plume_height(s_mid), length + 0.5)
		var basis := Basis(along.cross(Vector3.UP).normalized(), Vector3.UP, along)
		var center := (a + b) * 0.5
		center.y = cloud.ground.y + size.y * 0.5
		cloud.segments.append(Transform3D(basis, center))
		cloud.segment_sizes.append(size)
		cloud.segment_density.append(plume_density(s_mid))
		var reach := Vector3(size.x, size.y, size.z) * 0.5
		low = low.min(center - Vector3.ONE * reach.length())
		high = high.max(center + Vector3.ONE * reach.length())
	if cloud.segments.is_empty():
		cloud.bound_radius = 0.0
		return
	cloud.bound_center = (low + high) * 0.5
	cloud.bound_radius = (high - low).length() * 0.5
	# La caja de la nube: la del primer tramo (la que se dibuja sin humo volumétrico).
	cloud.transform = cloud.segments[0]
	cloud.size = cloud.segment_sizes[0]


## El humo tapa la vista de `from` a `to`.
func blocks(from: Vector3, to: Vector3) -> bool:
	var thickness := 0.0
	for cloud in _clouds:
		if cloud.segments.is_empty():
			if _is_plume(cloud):
				continue
			thickness += _chord(cloud, from, to) * density(cloud)
			continue
		if _segment_distance(cloud.bound_center, from, to) > cloud.bound_radius:
			continue
		var inside := 0.0
		for k in cloud.segments.size():
			var chord := _box_chord(cloud.segments[k], cloud.segment_sizes[k], from, to)
			if chord > 0.0:
				inside += chord * cloud.segment_density[k]
		thickness += inside * density(cloud)
		if thickness > OPAQUE_LENGTH and _wakes.is_empty():
			return true
	if not _wakes.is_empty() and thickness > 0.0:
		# Los huecos se solapan a lo largo del camino: se suman sus tramos, pero una línea pierde como mucho
		# WAKE_CUT de su espesor (el humo apartado no desaparece, queda más fino).
		var cut := 0.0
		for wake in _wakes:
			cut += WAKE_CUT * _sphere_chord(wake_center(wake), WAKE_RADIUS_M, from, to)
		thickness -= minf(cut, WAKE_CUT * thickness)
	return thickness > OPAQUE_LENGTH


## JUG-222: el vehículo abre un hueco breve al cruzar humo espeso (lo llama TrackedVehicle.set_smoke_services).
func register_vehicle(vehicle: TrackedVehicle) -> void:
	if not _vehicles.has(vehicle):
		_vehicles.append(vehicle)


## Huecos vivos (pruebas).
func wake_count() -> int:
	return _wakes.size()


## JUG-223: dónde está ahora el hueco `k` (pruebas).
func wake_position(k: int) -> Vector3:
	return wake_center(_wakes[k])


## Centro del hueco, corrido por el viento desde que se abrió (como las cajas de humo).
func wake_center(wake: PackedFloat32Array) -> Vector3:
	var at := Vector3(wake[0], wake[1], wake[2])
	if Vector3(drift.x, 0.0, drift.z).length() < 0.01:
		return at
	return at + (_offset - Vector3(wake[4], wake[5], wake[6])) * PLUME_SPEED


## Largo del tramo `from`–`to` dentro de la esfera.
static func _sphere_chord(center: Vector3, radius: float, from: Vector3, to: Vector3) -> float:
	var d := to - from
	var length := d.length()
	if length < 0.001:
		return 0.0
	var dir := d / length
	var t := (center - from).dot(dir)
	var miss := (from + dir * t).distance_squared_to(center)
	if miss >= radius * radius:
		return 0.0
	var half := sqrt(radius * radius - miss)
	return maxf(minf(t + half, length) - maxf(t - half, 0.0), 0.0)


func _step_wakes() -> void:
	var i := 0
	while i < _wakes.size():
		if _clock.tick >= int(_wakes[i][3]):
			_wakes.remove_at(i)
			continue
		i += 1
	if _clock.tick % WAKE_STEP_TICKS != 0:
		return
	i = 0
	while i < _vehicles.size():
		if not is_instance_valid(_vehicles[i]):
			_vehicles.remove_at(i)
			continue
		var vehicle := _vehicles[i]
		i += 1
		if vehicle.linear_velocity.length() < WAKE_MIN_SPEED:
			continue
		var at := vehicle.global_position + Vector3.UP * 1.5
		if not is_smoky(at):
			continue
		_wakes.append(PackedFloat32Array([at.x, at.y, at.z,
			float(_clock.tick + roundi(WAKE_SECONDS * SimulationClock.TICKS_PER_SECOND)), _offset.x, _offset.y, _offset.z]))


## Hay humo espeso (≥ la mitad) en `point`.
func is_smoky(point: Vector3) -> bool:
	for cloud in _clouds:
		var thick := density(cloud)
		if thick < 0.5:
			continue
		if cloud.segments.is_empty():
			if not _is_plume(cloud) and _inside(cloud.transform, cloud.size, point):
				return true
			continue
		if cloud.bound_center.distance_to(point) > cloud.bound_radius:
			continue
		for k in cloud.segments.size():
			if cloud.segment_density[k] * thick >= 0.5 and _inside(cloud.segments[k], cloud.segment_sizes[k], point):
				return true
	return false


static func _inside(box: Transform3D, size: Vector3, point: Vector3) -> bool:
	var local := box.affine_inverse() * point
	var half := size * 0.5
	return absf(local.x) <= half.x and absf(local.y) <= half.y and absf(local.z) <= half.z


## Distancia de `point` al segmento de `from` a `to`.
static func _segment_distance(point: Vector3, from: Vector3, to: Vector3) -> float:
	var d := to - from
	var t := clampf((point - from).dot(d) / maxf(d.length_squared(), 0.000001), 0.0, 1.0)
	return point.distance_to(from + d * t)


## Metros del segmento dentro de la caja de `cloud` (método de las franjas).
static func _chord(cloud: Cloud, from: Vector3, to: Vector3) -> float:
	return _box_chord(cloud.transform, cloud.size, from, to)


## Metros del segmento dentro de la caja `size` centrada en `box` (método de las franjas).
static func _box_chord(box: Transform3D, size: Vector3, from: Vector3, to: Vector3) -> float:
	var inverse := box.affine_inverse()
	var a := inverse * from
	var b := inverse * to
	var direction := b - a
	var half := size * 0.5
	var t_min := 0.0
	var t_max := 1.0
	for axis in 3:
		if absf(direction[axis]) < 0.000001:
			if absf(a[axis]) > half[axis]:
				return 0.0
			continue
		var t1 := (-half[axis] - a[axis]) / direction[axis]
		var t2 := (half[axis] - a[axis]) / direction[axis]
		t_min = maxf(t_min, minf(t1, t2))
		t_max = minf(t_max, maxf(t1, t2))
		if t_min > t_max:
			return 0.0
	return (t_max - t_min) * direction.length()


func _physics_process(_delta: float) -> void:
	if _clock == null:
		return
	_advance_wind()
	if not _vehicles.is_empty() or not _wakes.is_empty():
		_step_wakes()
	for cloud in _clouds.duplicate():
		if _clock.tick >= cloud.end_tick:
			_clouds.erase(cloud)
			if cloud.mesh != null:
				cloud.mesh.queue_free()
			continue
		_shape(cloud)
		if _is_plume(cloud) and cloud.segments.is_empty() and _clock.tick > cloud.start_tick + roundi(cloud.last_seconds * SimulationClock.TICKS_PER_SECOND):
			# Se apagó el bote y la última bocanada ya se deshizo.
			_clouds.erase(cloud)
			if cloud.mesh != null:
				cloud.mesh.queue_free()
			continue
		if cloud.mesh != null:
			cloud.mesh.global_transform = cloud.transform
		if cloud.material != null:
			cloud.material.albedo_color = Color(COLOR, MAX_ALPHA * density(cloud))
