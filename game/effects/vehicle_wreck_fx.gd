class_name VehicleWreckFx
extends RefCounted

## JUG-232: la torreta de un vehículo que explota (solo dibujo; VehicleDamageEffects la usa). La simulación no lee
## nada de esto: la torreta del modelo (TrackedVehicle.turret_node) solo se oculta y en su lugar vuela una copia de sus
## mallas (mismas mallas y materiales, con la capa de quemado), que no choca con nada ni tapa disparos; la colisión
## de la torreta (turret_body) y el daño siguen como estaban. clear() la vuelve a mostrar (reparar de laboratorio).
## Dos formas (referencia real, docs/tareas/JUG-232.md):
## - vuela («jack-in-the-box»): la sobrepresión de la munición la arranca del aro y la tira hacia arriba girando
##   y cae al costado del casco, a pocos metros (JUG-234: antes subía 6–15 m y caía a más de 10 m), a veces dada
##   vuelta; queda humeando y ardiendo;
## - salta: se levanta menos de un metro y cae torcida y corrida sobre el aro, apoyada en su borde (lo más común en
##   vehículos con menos munición en la torreta, como el Bradley).
## JUG-234: al caer se apoya de verdad: se alinea con la normal del suelo y baja hasta que su punto más bajo (de los
## vértices de la malla, no de la caja: con la caja, que incluye el cañón, quedaba flotando sobre una esquina vacía)
## toca el suelo medido con rayos debajo de los puntos más bajos.

## Vuelo: rapidez hacia arriba (m/s), distancia en planta del centro del casco a donde cae (m; el casco del Bradley
## mide 3,6 m de ancho: más de 3 m cae al costado) y giro (rad/s).
const TOSS_UP_SPEED: Vector2 = Vector2(6.0, 8.5)
const TOSS_LAND_M: Vector2 = Vector2(3.2, 4.6)
const TOSS_SPIN: Vector2 = Vector2(1.2, 3.0)
## Salto corto: rapidez hacia arriba (m/s), corrimiento al caer (m) e inclinación (grados).
const POP_UP_SPEED: Vector2 = Vector2(3.2, 4.4)
const POP_SHIFT_M: Vector2 = Vector2(0.15, 0.4)
const POP_TILT_DEG: Vector2 = Vector2(5.0, 11.0)
## Radio del aro (m): al saltar, la torreta cae apoyada en este borde (gira alrededor de él).
const POP_RING_M: float = 0.9
## Puntos de la malla que se guardan para apoyarla (como mucho).
const SUPPORT_POINTS: int = 600
## Al caer: rebote, cuántos rebotes como mucho y probabilidad de quedar dada vuelta.
const BOUNCE: float = 0.25
const MAX_BOUNCES: int = 2
const INVERT_CHANCE: float = 0.35
const SETTLE_SECONDS: float = 0.3
const GROUND_MASK: int = 1
## JUG-234: al apoyarse, rayos al suelo (como mucho) y cuánto se hunde (m: tierra blanda, que no se vea una línea de luz).
const REST_RAYS: int = 12
const REST_SINK_M: float = 0.04


class Flight:
	var vehicle: Node3D
	var turret: Node3D
	var copy: Node3D
	## Caja de la copia en su propio sistema (para apoyarla en el suelo).
	var box: AABB
	var tossed: bool = true
	var velocity: Vector3
	var spin: Vector3
	var age: float = 0.0
	var bounces: int = 0
	var resting: bool = false
	var landed: bool = false
	## Asentarse: de `from` a `to` en SETTLE_SECONDS (settle < 0: todavía en el aire).
	var settle: float = -1.0
	var from: Transform3D
	var to: Transform3D
	## Salto corto: pose de partida y de llegada, y cuánto dura el vuelo.
	var start: Transform3D
	## JUG-294: dónde estaba el casco: la que quedó apoyada encima baja con él cuando pierde las ruedas.
	var hull: Transform3D
	var pop_seconds: float = 0.8
	var pop_up: float = 4.0
	var fire_id: int = -1
	## JUG-234: vértices de la malla en el sistema de la copia (para apoyarla en el suelo) y la orientación final.
	var points: PackedVector3Array
	var to_rest: Basis


var flights: Array[Flight] = []
var _ray := PhysicsRayQueryParameters3D.new()


func _init() -> void:
	_ray.collision_mask = GROUND_MASK


## La torreta visible de `vehicle` (null si no tiene o ya está oculta).
static func turret_of(vehicle: Node3D) -> Node3D:
	var tracked := vehicle as TrackedVehicle
	if tracked == null or tracked.turret_node == null or not is_instance_valid(tracked.turret_node):
		return null
	return tracked.turret_node if tracked.turret_node.visible else null


## Oculta la torreta de `vehicle` y lanza su copia (`tossed`: vuela; si no, salta). null si no hay torreta.
func launch(vehicle: Node3D, tossed: bool, rng: RandomNumberGenerator, overlay: Material) -> Flight:
	var turret := turret_of(vehicle)
	if turret == null:
		return null
	var f := Flight.new()
	f.vehicle = vehicle
	f.turret = turret
	f.tossed = tossed
	f.copy = _copy(vehicle, turret, overlay)
	if f.copy == null:
		return null
	f.box = f.copy.get_meta("box", AABB(Vector3(-1.0, 0.0, -1.3), Vector3(2.0, 0.8, 2.6)))
	f.points = f.copy.get_meta("points", PackedVector3Array())
	if f.points.is_empty():
		for k in 8:
			f.points.append(f.box.get_endpoint(k))
	turret.visible = false
	f.start = f.copy.global_transform
	f.hull = vehicle.global_transform
	var up := vehicle.global_transform.basis.y.normalized()
	if tossed:
		# JUG-234: hacia un costado del casco (±35°), a TOSS_LAND_M del centro del casco: la rapidez de lado sale del
		# tiempo de vuelo hasta el suelo (la torreta parte unos 2 m más arriba que el origen del casco).
		var right := vehicle.global_transform.basis.x
		right = Vector3(right.x, 0.0, right.z).normalized() * (1.0 if rng.randf() < 0.5 else -1.0)
		var side := right.rotated(Vector3.UP, rng.randf_range(-0.6, 0.6))
		var hull := vehicle.global_position
		var land := hull + side * rng.randf_range(TOSS_LAND_M.x, TOSS_LAND_M.y)
		var from := f.copy.global_transform * f.box.get_center()
		var vu := rng.randf_range(TOSS_UP_SPEED.x, TOSS_UP_SPEED.y)
		var drop := maxf(from.y - hull.y, 0.5)
		var flight := (vu + sqrt(vu * vu + 2.0 * 9.8 * drop)) / 9.8
		var flat := Vector3(land.x - from.x, 0.0, land.z - from.z)
		f.velocity = up * vu + flat / flight
		# Gira sobre todo de costado (se da vuelta en el aire), algo sobre la vertical.
		f.spin = (side.cross(Vector3.UP) * rng.randf_range(TOSS_SPIN.x, TOSS_SPIN.y) + Vector3.UP * rng.randf_range(-1.0, 1.0)) \
			* (1.0 if rng.randf() < 0.5 else -1.0)
	else:
		f.pop_up = rng.randf_range(POP_UP_SPEED.x, POP_UP_SPEED.y)
		f.pop_seconds = 2.0 * f.pop_up / 9.8
		var yaw := rng.randf_range(0.0, TAU)
		var dir := Vector3(cos(yaw), 0.0, sin(yaw))
		var shift := dir * rng.randf_range(POP_SHIFT_M.x, POP_SHIFT_M.y)
		var twist := Basis(Vector3.UP, deg_to_rad(rng.randf_range(-20.0, 20.0)))
		# JUG-234: cae corrida hacia `dir` y se inclina hacia ese lado girando alrededor del borde del aro de ese lado
		# (ese borde queda a la altura del techo y lo demás se levanta): apoyada, no flotando ni hundida.
		var tilt := Basis(Vector3.UP.cross(dir).normalized(), deg_to_rad(rng.randf_range(POP_TILT_DEG.x, POP_TILT_DEG.y)))
		var pivot := f.start.origin + dir * POP_RING_M
		var turned := tilt * twist
		f.to = Transform3D(turned * f.start.basis, pivot + turned * (f.start.origin - pivot) + shift)
	flights.append(f)
	return f


## Avanza el vuelo (paso de física). Devuelve las que tocaron el suelo (o el casco) en este paso.
func step(delta: float, space: PhysicsDirectSpaceState3D, rng: RandomNumberGenerator) -> Array[Flight]:
	var landed: Array[Flight] = []
	var i := 0
	while i < flights.size():
		var f := flights[i]
		if f.copy == null or not is_instance_valid(f.copy):
			flights.remove_at(i)
			continue
		f.age += delta
		if not f.tossed and is_instance_valid(f.vehicle):
			_carry(f)
		if f.resting:
			i += 1
			continue
		if not f.tossed:
			var t := minf(f.age / f.pop_seconds, 1.0)
			var lift := f.pop_up * f.age - 4.9 * f.age * f.age
			var origin := f.start.origin.lerp(f.to.origin, t) + Vector3.UP * maxf(lift, 0.0)
			var q := f.start.basis.get_rotation_quaternion().slerp(f.to.basis.get_rotation_quaternion(), smoothstep(0.0, 1.0, t))
			f.copy.global_transform = Transform3D(Basis(q).scaled(f.start.basis.get_scale()), origin)
			if t >= 1.0:
				f.copy.global_transform = f.to
				f.resting = true
				f.landed = true
				landed.append(f)
			i += 1
			continue
		if f.settle >= 0.0:
			f.settle += delta
			var s := smoothstep(0.0, 1.0, minf(f.settle / SETTLE_SECONDS, 1.0))
			var q := f.from.basis.get_rotation_quaternion().slerp(f.to.basis.get_rotation_quaternion(), s)
			f.copy.global_transform = Transform3D(Basis(q).scaled(f.from.basis.get_scale()), f.from.origin.lerp(f.to.origin, s))
			if s >= 1.0:
				f.resting = true
			i += 1
			continue
		f.velocity += Vector3.DOWN * 9.8 * delta
		var xf := f.copy.global_transform
		var center := xf * f.box.get_center()
		var radius := minf(minf(f.box.size.x, f.box.size.z), f.box.size.y * 2.0) * 0.5
		var next := center + f.velocity * delta
		var hit := {}
		if space != null and f.velocity.y < 0.0:
			_ray.from = center
			_ray.to = next + Vector3.DOWN * radius
			hit = space.intersect_ray(_ray)
		if hit.is_empty():
			# Gira alrededor del centro de su caja mientras el centro sigue la parábola.
			var basis := xf.basis
			if f.spin.length_squared() > 0.0001:
				basis = Basis(f.spin.normalized(), f.spin.length() * delta) * basis
			f.copy.global_transform = Transform3D(basis, next - basis * f.box.get_center())
			i += 1
			continue
		var ground: Vector3 = hit["position"]
		var normal: Vector3 = hit.get("normal", Vector3.UP)
		f.bounces += 1
		if not f.landed:
			f.landed = true
			landed.append(f)
		if f.bounces < MAX_BOUNCES and absf(f.velocity.y) > 4.0:
			f.velocity = Vector3(f.velocity.x * 0.45, -f.velocity.y * BOUNCE, f.velocity.z * 0.45)
			f.spin *= 0.4
			i += 1
			continue
		# Se asienta: derecha algo inclinada o dada vuelta, alineada con el suelo y apoyada (ver rest_on_ground).
		var yaw := atan2(xf.basis.z.x, xf.basis.z.z)
		var tilt_axis := Vector3(cos(yaw + 1.0), 0.0, sin(yaw + 1.0))
		var target := Basis(Vector3.UP, yaw)
		if rng.randf() < INVERT_CHANCE:
			target = Basis(tilt_axis, PI + deg_to_rad(rng.randf_range(-6.0, 6.0))) * target
		else:
			target = Basis(tilt_axis, deg_to_rad(rng.randf_range(3.0, 9.0))) * target
		var origin := rest_on_ground(f, target, ground, normal, space)
		target = f.to_rest
		f.from = xf
		f.to = Transform3D(target, origin)
		f.settle = 0.0
		f.velocity = Vector3.ZERO
		i += 1
	return landed


## JUG-294: lleva con el casco lo que ya cayó encima de él.
func _carry(f: Flight) -> void:
	var now := f.vehicle.global_transform
	if now.is_equal_approx(f.hull):
		return
	var moved := now * f.hull.affine_inverse()
	f.hull = now
	f.start = moved * f.start
	f.to = moved * f.to
	if f.resting:
		f.copy.global_transform = f.to


## JUG-234: dónde va el origen de la copia para que, con la orientación `target` (sin escala) alineada a la normal
## `normal` del suelo, quede apoyada: su punto más bajo (de los vértices) sobre el plano del suelo por `ground`, y
## después, con rayos debajo de los puntos más bajos, sin meterse en el suelo real y tocándolo (terreno irregular).
## Guarda la orientación final (con escala) en f.to_rest.
func rest_on_ground(f: Flight, target: Basis, ground: Vector3, normal: Vector3, space: PhysicsDirectSpaceState3D) -> Vector3:
	var n := normal.normalized() if normal.length_squared() > 0.01 and normal.y > 0.3 else Vector3.UP
	var align := Basis(Quaternion(Vector3.UP, n))
	var scale := f.copy.global_transform.basis.get_scale() if f.copy != null else Vector3.ONE
	var basis := Basis((align * target).get_rotation_quaternion()).scaled(scale)
	f.to_rest = basis
	var low := INF
	for p in f.points:
		low = minf(low, (basis * p).dot(n))
	var mid := basis * f.box.get_center()
	var origin := Vector3(ground.x - mid.x, 0.0, ground.z - mid.z)
	origin.y = (ground.dot(n) - low - Vector3(origin.x, 0.0, origin.z).dot(n)) / n.y
	if space == null:
		return origin + Vector3.DOWN * REST_SINK_M
	# Con el plano, el punto más bajo ya toca el suelo. En terreno irregular, el suelo real debajo de los REST_RAYS
	# puntos más bajos: si alguno queda metido, se levanta lo justo (solo se levanta: bajar por una muestra dejaba
	# metidos los puntos que no se muestrearon).
	var order: Array[Vector3] = []
	for p in f.points:
		order.append(basis * p)
	order.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.dot(n) < b.dot(n))
	var lift := 0.0
	var ray := PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, GROUND_MASK)
	for k in mini(REST_RAYS, order.size()):
		var w := origin + order[k]
		ray.from = w + Vector3.UP * 3.0
		ray.to = w + Vector3.DOWN * 3.0
		var hit := space.intersect_ray(ray)
		if not hit.is_empty():
			lift = maxf(lift, (hit["position"] as Vector3).y - w.y)
	origin.y += lift
	return origin + Vector3.DOWN * REST_SINK_M


## Vuelve a mostrar la torreta de `vehicle` y borra su copia (reparar de laboratorio). Devuelve los fuegos que tenía.
func clear(vehicle: Node3D) -> Array[int]:
	var fires: Array[int] = []
	var i := 0
	while i < flights.size():
		var f := flights[i]
		if f.vehicle != vehicle:
			i += 1
			continue
		if f.turret != null and is_instance_valid(f.turret):
			f.turret.visible = true
		if f.copy != null and is_instance_valid(f.copy):
			f.copy.queue_free()
		if f.fire_id >= 0:
			fires.append(f.fire_id)
		flights.remove_at(i)
	return fires


func flight_of(vehicle: Node3D) -> Flight:
	for f in flights:
		if f.vehicle == vehicle:
			return f
	return null


## Copia de las mallas visibles de la torreta (con el cañón), en un nodo propio colgado del mundo (no del vehículo
## ni de VehicleDamageEffects), en el mismo lugar.
static func _copy(vehicle: Node3D, turret: Node3D, overlay: Material) -> Node3D:
	var parent: Node = null
	var tracked := vehicle as TrackedVehicle
	if tracked != null and tracked.debris_parent != null and is_instance_valid(tracked.debris_parent):
		parent = tracked.debris_parent
	if parent == null:
		parent = vehicle.get_parent()
	if parent == null:
		return null
	var root := Node3D.new()
	root.name = "%s_TurretWreck" % vehicle.name
	var to_local := turret.global_transform.affine_inverse()
	var meshes: Array[Node] = turret.find_children("*", "MeshInstance3D", true, false)
	if turret is MeshInstance3D:
		meshes.append(turret)
	var box := AABB()
	var any := false
	var points := PackedVector3Array()
	for node in meshes:
		var source := node as MeshInstance3D
		if source.mesh == null or not source.is_visible_in_tree():
			continue
		var m := MeshInstance3D.new()
		m.mesh = source.mesh
		m.skeleton = NodePath()
		m.material_override = source.material_override
		for s in source.get_surface_override_material_count():
			m.set_surface_override_material(s, source.get_surface_override_material(s))
		m.cast_shadow = source.cast_shadow
		m.transform = to_local * source.global_transform
		if overlay != null and (source.material_overlay == null or source.material_overlay == overlay):
			m.material_overlay = overlay
			m.set_instance_shader_parameter("burnt", 1.0)
			# JUG-273: el barro que llevaba.
			for key: StringName in [&"mud", &"mud_tint", &"mud_up", &"mud_back"]:
				var value: Variant = source.get_instance_shader_parameter(key)
				if value != null:
					m.set_instance_shader_parameter(key, value)
		root.add_child(m)
		_add_points(points, m.mesh, m.transform)
		var b := m.transform * source.get_aabb()
		box = b if not any else box.merge(b)
		any = true
	if not any:
		root.free()
		return null
	root.set_meta("box", box)
	if points.size() > SUPPORT_POINTS:
		var thin := PackedVector3Array()
		var step := float(points.size()) / SUPPORT_POINTS
		for k in SUPPORT_POINTS:
			thin.append(points[int(k * step)])
		points = thin
	root.set_meta("points", points)
	parent.add_child(root)
	root.global_transform = turret.global_transform
	return root


## JUG-234: vértices de `mesh` (todas sus superficies) llevados por `xf` (como mucho unos 400 por superficie).
static func _add_points(points: PackedVector3Array, mesh: Mesh, xf: Transform3D) -> void:
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
			continue
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var stride := maxi(1, verts.size() / 400)
		for k in range(0, verts.size(), stride):
			points.append(xf * verts[k])
