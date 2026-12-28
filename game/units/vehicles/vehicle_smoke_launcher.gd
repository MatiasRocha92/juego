class_name VehicleSmokeLauncher
extends Node3D

## JUG-216: lanzagranadas de humo y humo de motor de un vehículo (hijo de TrackedVehicle). Dueño de su
## estado: tubos cargados, reserva, recarga, granadas en vuelo y humo de motor. Avanza en el paso de física
## del vehículo (`physics_step`).
## - Salva (`fire`): cada tubo cargado lanza una granada con trayectoria balística desde su boca (rig.json,
##   gira con la torreta) y espoleta de tiempo; estalla en el aire (o al tocar algo antes) y deja una nube
##   en SmokeService (hecho de simulación: tapa la vista) girada a lo largo de la cortina, y su dibujo en el
##   humo volumétrico (SmokeVolumes.add_smoke_burst). Las granadas salen en ondas del centro hacia afuera.
## - Recarga: con algún tubo vacío y granadas de reserva, la tripulación los vuelve a cargar en
##   `reload_seconds` (no hace falta que estén todos vacíos).
## - Humo de motor (`set_engine_smoke`): mientras está prendido suelta una nube por el escape cada
##   `engine_smoke_interval` s, con tope de `engine_smoke_max_seconds` de uso (no hay modelo de combustible).
## Sin SmokeService asignado las granadas vuelan y estallan igual (señal `grenade_burst`), pero no tapan nada.
## - JUG-219, fósforo blanco (`definition.white_phosphorus`): cada estallido reparte `wp_pieces` pedazos
##   encendidos (vuelo balístico simple con frenado, un rayo por paso, un rebote como mucho). Al quedar en el
##   suelo arden `wp_burn_*` s: el primero que cae en un lugar abre un foco (una nube de SmokeService con la
##   pluma de la granada de mano, que sigue al viento) y los que caen a menos de `wp_cluster_m` se suman a
##   él (arden como mucho lo que le queda). Es estado de simulación (determinista: semilla del estallido);
##   el dibujo (WhitePhosphorusVisual) lo lee y no al revés. El fósforo todavía no hiere a nadie.

signal salvo_fired(count: int)
signal grenade_burst(point: Vector3, ground: Vector3)
signal engine_smoke_changed(on: bool)
signal reloaded(loaded: int)

## Lo que toca la granada en vuelo: mundo (1), obstáculos (7) y vehículos (8).
const HIT_MASK: int = 1 | (1 << 6) | (1 << 7)
## Dónde queda el pie de la nube: mundo y obstáculos.
const GROUND_MASK: int = 1 | (1 << 6)
const GRAVITY: float = 9.81
## Granada sin estallar más que esto (s): se descarta (no debería pasar con la espoleta).
const MAX_FLIGHT_SECONDS: float = 8.0
## Sin suelo debajo del estallido (en el aire, borde del mapa): la nube se apoya esto más abajo (m).
const NO_GROUND_DROP: float = 5.0
const GRENADE_COLOR: Color = Color(0.22, 0.24, 0.18)
## JUG-219: un pedazo de fósforo que vuela más que esto (s) se apoya donde esté debajo.
const WP_MAX_FLIGHT_SECONDS: float = 6.0
## Rebota si llega más rápido que esto (m/s) y todavía no rebotó; lo que le queda de rapidez al rebotar.
const WP_BOUNCE_SPEED: float = 4.0
const WP_BOUNCE_KEEP: float = 0.3

var definition: VehicleSmokeLauncherDefinition
var vehicle: TrackedVehicle
## Servicios del mapa (los asigna quien arma el mapa; TrackedVehicle.set_smoke_services).
var smoke: SmokeService
var smoke_volumes: SmokeVolumes

## Tubos (del rig o provisionales) y si están cargados.
var tubes: Array[VehicleRig.SmokeTube] = []
var loaded: Array[bool] = []
var reserve: int = 0
## JUG-226: lanzadores rotos por lado [izquierdo, derecho]: sus tubos no disparan ni se recargan.
var side_broken: Array[bool] = [false, false]
## Segundos que faltan para terminar de recargar (0: no está recargando).
var reload_left: float = 0.0
var engine_smoke_on: bool = false
## Segundos de humo de motor ya usados (tope: definition.engine_smoke_max_seconds).
var engine_smoke_used: float = 0.0
## Contadores y último estallido (pruebas y HUD).
var salvos_fired: int = 0
var grenades_fired: int = 0
var bursts: int = 0
var engine_clouds: int = 0
var burst_points := PackedVector3Array()
var last_physics_usec: int = 0
## JUG-219: pedazos de fósforo en vuelo (punto, velocidad, edad, si ya rebotó), en el suelo ardiendo (punto,
## segundos que le quedan) y focos (punto, segundos que le quedan; uno por nube de SmokeService).
var wp_positions := PackedVector3Array()
var wp_velocities := PackedVector3Array()
var wp_ages := PackedFloat32Array()
var wp_bounced := PackedByteArray()
## Número de cada pedazo en vuelo (no cambia mientras vuela; el dibujo lo usa para su estela).
var wp_ids := PackedInt32Array()
var fire_positions := PackedVector3Array()
var fire_left := PackedFloat32Array()
var focus_positions := PackedVector3Array()
var focus_left := PackedFloat32Array()
## Contadores (pruebas): pedazos lanzados, pedazos que llegaron al suelo y focos abiertos.
var wp_pieces_thrown: int = 0
var wp_pieces_landed: int = 0
var wp_focuses: int = 0

## Lanzamientos de la salva que esperan su onda: índice de tubo y segundos que faltan.
var _pending_tubes := PackedInt32Array()
var _pending_delay := PackedFloat32Array()
var _positions := PackedVector3Array()
var _velocities := PackedVector3Array()
var _ages := PackedFloat32Array()
var _engine_timer: float = 0.0
var _engine_draw_timer: float = 0.0
var _ray := PhysicsRayQueryParameters3D.new()
var _visual: MultiMeshInstance3D


func setup(launcher_definition: VehicleSmokeLauncherDefinition, owner_vehicle: TrackedVehicle) -> void:
	definition = launcher_definition
	vehicle = owner_vehicle
	tubes = vehicle.rig.smoke_tubes.duplicate()
	if tubes.is_empty():
		tubes = _provisional_tubes()
	loaded.resize(tubes.size())
	loaded.fill(true)
	reserve = definition.reserve_grenades
	_ray.collide_with_areas = false
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.033
	mesh.height = 0.19
	mesh.radial_segments = 8
	mesh.rings = 2
	var material := StandardMaterial3D.new()
	material.albedo_color = GRENADE_COLOR
	material.roughness = 0.8
	mesh.material = material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = maxi(tubes.size(), 1) * 2
	mm.visible_instance_count = 0
	_visual = MultiMeshInstance3D.new()
	_visual.name = "SmokeGrenades"
	_visual.multimesh = mm
	_visual.top_level = true
	_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_visual)
	# JUG-219: el dibujo del fósforo (pedazos brillantes, estelas, fuegos y luces); solo lee este estado.
	if definition.white_phosphorus:
		var wp := WhitePhosphorusVisual.new()
		wp.name = "WhitePhosphorus"
		wp.launcher = self
		add_child(wp)


## JUG-315: lo que arde del fósforo, para la cámara nocturna: (x, y, z, fuerza). Los pedazos en vuelo, juntos en su centro;
## en el suelo, los focos.
func hot_spots() -> Array[Vector4]:
	var list: Array[Vector4] = []
	if not wp_positions.is_empty():
		var center := Vector3.ZERO
		var youngest := INF
		for i in wp_positions.size():
			center += wp_positions[i]
			youngest = minf(youngest, wp_ages[i])
		center /= wp_positions.size()
		list.append(Vector4(center.x, center.y, center.z, 2.2 * exp(-youngest * 0.8)))
	for i in focus_positions.size():
		var at := focus_positions[i]
		list.append(Vector4(at.x, at.y + 0.4, at.z, 0.2 * clampf(focus_left[i] / 4.0, 0.0, 1.0)))
	return list


# --- Comandos -------------------------------------------------------------------------------

## Dispara la salva con los tubos cargados de `side` (0 ambos, −1 izquierda, +1 derecha). false si no hay
## ninguno cargado de ese lado.
func fire(side: int = 0) -> bool:
	var chosen: Array[int] = []
	for i in tubes.size():
		if loaded[i] and (side == 0 or tubes[i].side == side) and not _tube_broken(i):
			chosen.append(i)
	if chosen.is_empty():
		return false
	# Del centro hacia afuera: el ángulo del tubo respecto del frente de la torreta.
	chosen.sort_custom(func(a: int, b: int) -> bool: return _spread(a) < _spread(b))
	for k in chosen.size():
		var i := chosen[k]
		loaded[i] = false
		_pending_tubes.append(i)
		# De a dos (un tubo de cada lado por onda).
		_pending_delay.append(definition.ripple_seconds * (k / 2))
	salvos_fired += 1
	# El dibujo de toda la cortina en un mismo volumen de humo, centrado donde va a quedar.
	if smoke_volumes != null:
		smoke_volumes.prepare_area(_predicted_center(chosen))
	_start_reload()
	salvo_fired.emit(chosen.size())
	return true


## Prende o apaga el humo de motor. false si el vehículo no lo tiene o ya agotó el tope de uso.
func set_engine_smoke(on: bool) -> bool:
	if on and (not definition.engine_smoke or engine_smoke_used >= definition.engine_smoke_max_seconds):
		return false
	if on != engine_smoke_on:
		engine_smoke_on = on
		_engine_timer = 0.0
		_engine_draw_timer = 0.0
		engine_smoke_changed.emit(on)
	return true


# --- Consultas ------------------------------------------------------------------------------

func ready_count() -> int:
	var n := 0
	for i in loaded.size():
		if loaded[i] and not _tube_broken(i):
			n += 1
	return n


## JUG-226: rompe (o arregla, DEV) el lanzador de `side` (−1 izquierda, +1 derecha): sus granadas se pierden.
func set_side_broken(side: int, broken: bool) -> void:
	side_broken[0 if side < 0 else 1] = broken
	if broken:
		for i in tubes.size():
			if tubes[i].side == side:
				loaded[i] = false
	else:
		_start_reload()


func _tube_broken(i: int) -> bool:
	return side_broken[0 if tubes[i].side < 0 else 1]


func is_reloading() -> bool:
	return reload_left > 0.0


func in_flight() -> int:
	return _positions.size()


## Segundos de humo de motor que quedan.
func engine_smoke_left() -> float:
	return maxf(0.0, definition.engine_smoke_max_seconds - engine_smoke_used) if definition.engine_smoke else 0.0


## Boca del tubo `i` (mundo) y dirección de salida, con el giro actual de la torreta.
func tube_transform(i: int) -> Transform3D:
	var ring := vehicle.global_transform * Transform3D(Basis(Vector3.UP, vehicle.state.turret_yaw), vehicle.rig.turret_pivot)
	var direction := (ring.basis * tubes[i].direction).normalized()
	var up := ring.basis.y.normalized()
	var side := direction.cross(up).normalized()
	return Transform3D(Basis(side, side.cross(direction), -direction).orthonormalized(), ring * tubes[i].origin)


# --- Simulación ----------------------------------------------------------------------------

func physics_step(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	var k := 0
	while k < _pending_tubes.size():
		_pending_delay[k] -= delta
		if _pending_delay[k] <= 0.0:
			_launch(_pending_tubes[k])
			_pending_tubes.remove_at(k)
			_pending_delay.remove_at(k)
			continue
		k += 1
	if not _positions.is_empty():
		_step_grenades(delta)
	if not wp_positions.is_empty():
		_step_wp_pieces(delta)
	if not fire_left.is_empty() or not focus_left.is_empty():
		_step_fires(delta)
	if reload_left > 0.0:
		reload_left -= delta
		if reload_left <= 0.0:
			reload_left = 0.0
			_finish_reload()
	if engine_smoke_on:
		_step_engine_smoke(delta)
	_draw()
	last_physics_usec = Time.get_ticks_usec() - t0


func _launch(i: int) -> void:
	var xf := tube_transform(i)
	var direction := -xf.basis.z
	var com := vehicle.global_transform * vehicle.rig.center_of_mass
	var carrier := vehicle.linear_velocity + vehicle.angular_velocity.cross(xf.origin - com)
	_positions.append(xf.origin)
	_velocities.append(carrier + direction * definition.launch_speed)
	_ages.append(0.0)
	grenades_fired += 1


func _step_grenades(delta: float) -> void:
	var space := vehicle.get_world_3d().direct_space_state
	var exclude: Array[RID] = [vehicle.get_rid()]
	if vehicle.turret_body != null:
		exclude.append(vehicle.turret_body.get_rid())
	_ray.exclude = exclude
	_ray.collision_mask = HIT_MASK
	var i := 0
	while i < _positions.size():
		var from := _positions[i]
		var velocity := _velocities[i]
		velocity.y -= GRAVITY * delta
		var to := from + velocity * delta
		_ages[i] += delta
		_ray.from = from
		_ray.to = to
		var hit := space.intersect_ray(_ray)
		if not hit.is_empty():
			_burst((hit["position"] as Vector3) - velocity.normalized() * 0.3)
		elif _ages[i] >= definition.fuse_seconds:
			_burst(to)
		elif _ages[i] < MAX_FLIGHT_SECONDS:
			_positions[i] = to
			_velocities[i] = velocity
			i += 1
			continue
		_positions.remove_at(i)
		_velocities.remove_at(i)
		_ages.remove_at(i)


## La granada estalla en `point`: nube espesa (SmokeService) girada a lo largo de la cortina y su dibujo.
func _burst(point: Vector3) -> void:
	var ground := _ground_below(point)
	var radial := point - vehicle.global_position
	radial.y = 0.0
	var yaw := atan2(-radial.x, -radial.z) if radial.length() > 0.5 else vehicle.global_rotation.y
	if smoke != null:
		# JUG-218: la bocanada del estallido es una caja que el viento corre entera (no una pluma).
		smoke.add_cloud(ground, definition.cloud_seconds, definition.cloud_size, yaw, definition.cloud_grow_seconds,
			definition.cloud_fade_seconds, smoke_volumes == null, false)
	if smoke_volumes != null:
		var along := Vector3(radial.z, 0.0, -radial.x).normalized() if radial.length() > 0.5 else Vector3.ZERO
		# JUG-219: con fósforo blanco el humo del suelo lo echan los pedazos que caen (focos), no un bote.
		smoke_volumes.add_smoke_burst(point, ground, definition.cloud_seconds, definition.burst_radius_m, along,
			not definition.white_phosphorus)
	if definition.white_phosphorus:
		_throw_wp_pieces(point, radial)
	bursts += 1
	burst_points.append(point)
	grenade_burst.emit(point, ground)


## JUG-219: los pedazos de fósforo de un estallido en `point` (`radial`: del vehículo al estallido, plano).
## Salen hacia todos lados pero poco hacia el vehículo, sobre todo hacia arriba y afuera.
func _throw_wp_pieces(point: Vector3, radial: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(roundi(point.x * 10.0), roundi(point.y * 10.0), roundi(point.z * 10.0))) + bursts * 7919
	var away := radial.normalized() if radial.length() > 0.5 else Vector3.ZERO
	var count := maxi(definition.wp_pieces, 0)
	for k in count:
		var yaw := TAU * (k + rng.randf_range(-0.4, 0.4)) / maxf(count, 1)
		var out := Vector3(cos(yaw), rng.randf_range(-0.25, 0.9), sin(yaw)).normalized()
		if away != Vector3.ZERO and out.dot(away) < -0.3:
			out = (out + away * 0.8).normalized()
		wp_positions.append(point)
		wp_velocities.append(out * rng.randf_range(definition.wp_speed_min, definition.wp_speed_max))
		wp_ages.append(0.0)
		wp_bounced.append(0)
		wp_ids.append(wp_pieces_thrown)
		wp_pieces_thrown += 1


func _step_wp_pieces(delta: float) -> void:
	var space := vehicle.get_world_3d().direct_space_state
	_ray.collision_mask = HIT_MASK
	var i := 0
	while i < wp_positions.size():
		var from := wp_positions[i]
		var velocity := wp_velocities[i] * exp(-definition.wp_drag * delta)
		velocity.y -= GRAVITY * delta
		var to := from + velocity * delta
		wp_ages[i] += delta
		_ray.from = from
		_ray.to = to
		var hit := space.intersect_ray(_ray)
		var rest := Vector3.INF
		if not hit.is_empty():
			var normal: Vector3 = hit["normal"]
			var at: Vector3 = hit["position"]
			if wp_bounced[i] == 0 and velocity.length() > WP_BOUNCE_SPEED:
				wp_bounced[i] = 1
				wp_positions[i] = at + normal * 0.05
				wp_velocities[i] = velocity.bounce(normal) * WP_BOUNCE_KEEP
				i += 1
				continue
			# En una pared o techo empinado cae al suelo de debajo.
			rest = at if normal.y > 0.5 else _ground_below(at + normal * 0.2)
		elif wp_ages[i] >= WP_MAX_FLIGHT_SECONDS:
			rest = _ground_below(to)
		if rest == Vector3.INF:
			wp_positions[i] = to
			wp_velocities[i] = velocity
			i += 1
			continue
		_land_wp_piece(rest)
		wp_positions.remove_at(i)
		wp_velocities.remove_at(i)
		wp_ages.remove_at(i)
		wp_bounced.remove_at(i)
		wp_ids.remove_at(i)


## Un pedazo queda en el suelo en `at`: arde; abre un foco nuevo o se suma al más cercano.
func _land_wp_piece(at: Vector3) -> void:
	wp_pieces_landed += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(roundi(at.x * 10.0), roundi(at.y * 10.0), roundi(at.z * 10.0))) + wp_pieces_landed
	var burn := rng.randf_range(definition.wp_burn_min_seconds, definition.wp_burn_max_seconds)
	var near := -1
	for f in focus_positions.size():
		if focus_left[f] > 2.0 and focus_positions[f].distance_to(at) < definition.wp_cluster_m:
			near = f
			break
	if near >= 0:
		burn = minf(burn, focus_left[near])
	else:
		focus_positions.append(at)
		focus_left.append(burn)
		wp_focuses += 1
		if smoke != null:
			smoke.add_cloud(at, burn, definition.wp_cloud_size, 0.0, 2.0, 6.0, false, true)
		if smoke_volumes != null:
			smoke_volumes.add_burning_piece(at, burn)
	fire_positions.append(at)
	fire_left.append(burn)


func _step_fires(delta: float) -> void:
	var i := 0
	while i < fire_left.size():
		fire_left[i] -= delta
		if fire_left[i] <= 0.0:
			fire_left.remove_at(i)
			fire_positions.remove_at(i)
			continue
		i += 1
	i = 0
	while i < focus_left.size():
		focus_left[i] -= delta
		if focus_left[i] <= 0.0:
			focus_left.remove_at(i)
			focus_positions.remove_at(i)
			continue
		i += 1


func _ground_below(point: Vector3) -> Vector3:
	var space := vehicle.get_world_3d().direct_space_state
	_ray.collision_mask = GROUND_MASK
	_ray.from = point + Vector3.UP * 0.5
	_ray.to = point - Vector3.UP * 60.0
	var hit := space.intersect_ray(_ray)
	_ray.collision_mask = HIT_MASK
	return hit["position"] if not hit.is_empty() else point - Vector3.UP * NO_GROUND_DROP


func _start_reload() -> void:
	if reload_left > 0.0 or reserve <= 0 or ready_count() == _working_tubes():
		return
	reload_left = maxf(definition.reload_seconds, 0.01)


func _working_tubes() -> int:
	var n := 0
	for i in tubes.size():
		if not _tube_broken(i):
			n += 1
	return n


func _finish_reload() -> void:
	var count := 0
	for i in tubes.size():
		if not loaded[i] and reserve > 0 and not _tube_broken(i):
			loaded[i] = true
			reserve -= 1
			count += 1
	reloaded.emit(count)
	_start_reload()


func _step_engine_smoke(delta: float) -> void:
	engine_smoke_used += delta
	if engine_smoke_used >= definition.engine_smoke_max_seconds:
		engine_smoke_used = definition.engine_smoke_max_seconds
		set_engine_smoke(false)
		return
	var exhaust := vehicle.global_transform * _exhaust_local()
	# El dibujo: una fuente corta cada `engine_smoke_draw_interval` s, para que la estela salga seguida
	# aunque el vehículo ande (las fuentes del humo volumétrico son puntos quietos).
	_engine_draw_timer -= delta
	if smoke_volumes != null and _engine_draw_timer <= 0.0:
		_engine_draw_timer = definition.engine_smoke_draw_interval
		smoke_volumes.add_smoke_grenade(exhaust, definition.engine_smoke_draw_interval * 1.5)
	# La vista (SmokeService): una nube por intervalo.
	_engine_timer -= delta
	if _engine_timer > 0.0:
		return
	_engine_timer = definition.engine_smoke_interval
	var ground := _ground_below(exhaust)
	if smoke != null:
		smoke.add_cloud(ground, definition.engine_smoke_cloud_seconds, definition.engine_smoke_cloud_size,
			vehicle.global_rotation.y, 1.0, 6.0, smoke_volumes == null, false)
	engine_clouds += 1


## Salida del escape en el sistema del vehículo: la del rig o, si no trae, atrás arriba del casco.
func _exhaust_local() -> Vector3:
	if vehicle.rig.has_exhaust:
		return vehicle.rig.exhaust_point
	var top := vehicle.rig.turret_pivot.y
	var back := 0.0
	for box in vehicle.rig.hull_boxes:
		back = maxf(back, box.end.z)
	return Vector3(0.5, top, back - 0.3)


func _draw() -> void:
	var mm := _visual.multimesh
	var count := mini(_positions.size(), mm.instance_count)
	for i in count:
		var v := _velocities[i]
		var basis := Basis.IDENTITY
		if v.length_squared() > 0.01:
			var axis := v.normalized()
			var side := axis.cross(Vector3.UP)
			if side.length_squared() < 0.001:
				side = Vector3.RIGHT
			side = side.normalized()
			basis = Basis(side, axis, side.cross(axis))
		mm.set_instance_transform(i, Transform3D(basis, _positions[i]))
	mm.visible_instance_count = count


## Dónde va a quedar el medio de la cortina de los tubos `chosen` (suelo, sin obstáculos ni viento): el
## promedio de sus estallidos en el vacío.
func _predicted_center(chosen: Array[int]) -> Vector3:
	var sum := Vector3.ZERO
	var t := definition.fuse_seconds
	for i in chosen:
		var xf := tube_transform(i)
		var velocity := -xf.basis.z * definition.launch_speed + vehicle.linear_velocity
		sum += xf.origin + velocity * t + Vector3.DOWN * 0.5 * GRAVITY * t * t
	var center := sum / maxf(chosen.size(), 1)
	return _ground_below(center)


## Ángulo (rad) del tubo respecto del frente de la torreta, para el orden de la salva.
func _spread(i: int) -> float:
	var d := tubes[i].direction
	return absf(atan2(d.x, -d.z))


## Tubos en abanico a los lados del frente de la torreta (si el rig no los trae).
func _provisional_tubes() -> Array[VehicleRig.SmokeTube]:
	var list: Array[VehicleRig.SmokeTube] = []
	var n := maxi(1, definition.provisional_tubes_per_side)
	var front := -vehicle.rig.turret_size.z * 0.4
	var height := vehicle.rig.turret_size.y * 0.5
	var elevation := deg_to_rad(definition.launch_elevation_deg)
	for side: int in [-1, 1]:
		for k in n:
			var t := float(k) / maxf(n - 1, 1)
			var azimuth := deg_to_rad(lerpf(definition.provisional_inner_deg, definition.provisional_outer_deg, t)) * -side
			var tube := VehicleRig.SmokeTube.new()
			tube.side = side
			tube.origin = Vector3(side * vehicle.rig.turret_size.x * (0.3 + 0.04 * k), height, front + 0.04 * k)
			tube.direction = Basis(Vector3.UP, azimuth) * Vector3(0.0, sin(elevation), -cos(elevation))
			list.append(tube)
	return list
