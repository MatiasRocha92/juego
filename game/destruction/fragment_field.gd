class_name FragmentField
extends MultiMeshInstance3D

## F8-2 (JUG-107): fragmentos pequeños de las explosiones contra edificios (cascotes).
## Solo presentación: vuelo balístico con gravedad y algo de rozamiento con el aire, giran, y se
## quedan como cascotes sueltos donde caen. Todos en un MultiMesh: como mucho MAX_FRAGMENTS; pasado eso
## se reutilizan los más viejos.
## JUG-108: chocan con el mundo y con los soldados (un rayo por tramo de vuelo): se posan sobre lo que
## mira hacia arriba (terreno, losas, escombros, tejados), rebotan en paredes, en los soldados y en los
## trozos que aún se mueven, y caen a su lado. Si se quita lo que los sostiene (wake_in), vuelven a caer.
## Con muchos en el aire, cada uno lanza su rayo cada pocos pasos (como mucho RAYS_PER_TICK por paso),
## desde el último punto comprobado. No hacen daño (la metralla ya la resuelve ExplosionService).
## JUG-109 (rendimiento): solo se recorren los que vuelan (lista aparte) y el MultiMesh se sube entero
## una vez por cuadro (un búfer), en vez de una llamada por fragmento.

const MAX_FRAGMENTS: int = 4000
const GRAVITY: float = 9.8
const AIR_DRAG: float = 0.12
const RAYS_PER_TICK: int = 160
## Como mucho tantos en el aire: pasado eso, los nuevos no salen (el polvo y los trozos ya lo cuentan).
const MAX_FLYING: int = 1600
## Capas con las que chocan: mundo (1), soldados (2) y escombro pequeño (StructureService).
const COLLISION_MASK: int = 1 | 2 | 32
const SOLDIER_LAYER: int = 2
## Se posa en superficies con la normal más vertical que esto; en el resto rebota.
const REST_NORMAL_Y: float = 0.55
const BOUNCE: float = 0.3
const MAX_BOUNCES: int = 5
## Pasos resbalando contra algo después de los que se da por encajado.
const WEDGED: int = 240
## F8-3 (JUG-114): un cascote que da a un soldado (quien lo escuche decide si le hace daño: masa por la
## densidad y el tamaño, `scale`).
signal soldier_hit(soldier: Node, point: Vector3, velocity: Vector3, scale: Vector3)
## Floats por instancia en el búfer del MultiMesh: transformación 3×4, color y material (DebrisLook).
const STRIDE: int = DebrisLook.STRIDE

## Lo que sigue cayendo por debajo del suelo calculado, si ahí no hay nada, antes de darlo por posado (m).
const MAX_BELOW_FLOOR_M: float = 3.4
## Si no se dice dónde está el suelo, en y = 0.
var ground_height: Callable = func(_point: Vector3) -> float: return 0.0

var _position := PackedVector3Array()
var _velocity := PackedVector3Array()
var _axis := PackedVector3Array()
var _angle := PackedFloat32Array()
var _spin := PackedFloat32Array()
var _scale := PackedVector3Array()
var _moving := PackedByteArray()
var _checked := PackedVector3Array()
## JUG-304: suelo bajo cada cascote la última vez que se miró. Preguntarlo en cada paso era caro: más arriba de NEAR_FLOOR_M
## alcanza con mirarlo cuando le toca su rayo, y subiendo no hace falta.
var _floor := PackedFloat32Array()
const NEAR_FLOOR_M: float = 1.5
var _bounces := PackedByteArray()
var _buffer := PackedFloat32Array()
## Índices de los que vuelan.
var _active := PackedInt32Array()
var _count: int = 0
var _next: int = 0
var _tick: int = 0
var _dirty: bool = false
## Contadores (pruebas): posados sobre algo que no es el terreno y rebotes en soldados.
var rested_on_world: int = 0
var soldier_bounces: int = 0
## Perfilado: coste del último paso (µs).
var last_usec: int = 0


func _ready() -> void:
	name = "Fragments"
	multimesh = DebrisLook.multimesh(false, MAX_FRAGMENTS)
	multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Los arreglos empaquetados se copian por valor: cada uno con su resize.
	_position.resize(MAX_FRAGMENTS)
	_velocity.resize(MAX_FRAGMENTS)
	_axis.resize(MAX_FRAGMENTS)
	_scale.resize(MAX_FRAGMENTS)
	_angle.resize(MAX_FRAGMENTS)
	_spin.resize(MAX_FRAGMENTS)
	_moving.resize(MAX_FRAGMENTS)
	_checked.resize(MAX_FRAGMENTS)
	_floor.resize(MAX_FRAGMENTS)
	_bounces.resize(MAX_FRAGMENTS)
	_buffer.resize(MAX_FRAGMENTS * STRIDE)


## Lanza un fragmento de unos `size` m desde `point` a `velocity` m/s. JUG-307: `look` le da el tamaño y el material de lo que
## se rompió (un ladrillo, un pedazo de tabla…); sin él, un terrón liso de `color`.
func spawn(point: Vector3, velocity: Vector3, size: float, color: Color, look: DebrisLook = null) -> void:
	if multimesh == null or _active.size() >= MAX_FLYING:
		return
	var k := _next
	_next = (_next + 1) % MAX_FRAGMENTS
	_count = mini(_count + 1, MAX_FRAGMENTS)
	if _moving[k] == 0:
		_active.append(k)
	_position[k] = point
	_velocity[k] = velocity
	_axis[k] = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
	_angle[k] = randf() * TAU
	_spin[k] = randf_range(4.0, 18.0)
	var made := look.fragment() if look != null else DebrisLook.plain(color)
	_scale[k] = made.piece(size)
	_moving[k] = 1
	_checked[k] = point
	_floor[k] = INF
	_bounces[k] = 0
	made.write(_buffer, k * STRIDE + 12, false, randf_range(0.0, 0.12))
	_write(k)


## Dónde está el cascote número `k` (pruebas).
func position_of(k: int) -> Vector3:
	return _position[k]


func flying_count() -> int:
	return _active.size()


func fragment_count() -> int:
	return _count


## Lo más lejos (en el plano) que cayó de `origin` un fragmento de los lanzados desde el número `first`
## (pruebas; sin dar la vuelta al presupuesto).
func farthest_from(origin: Vector3, first: int = 0) -> float:
	var best := 0.0
	for k in range(first, _count):
		if _moving[k] == 0:
			best = maxf(best, Vector2(_position[k].x - origin.x, _position[k].z - origin.z).length())
	return best


## Lo más alto que está ahora un fragmento de los lanzados desde el número `first` (pruebas).
func highest_since(first: int = 0) -> float:
	var best := -INF
	for k in range(first, _count):
		best = maxf(best, _position[k].y)
	return best


## JUG-112: los cascotes posados (posición, tamaño, eje, giro y color: 13 números cada uno), para guardarlos.
func capture_resting() -> PackedFloat32Array:
	var data := PackedFloat32Array()
	for k in _count:
		if _moving[k] == 1:
			continue
		var base := k * STRIDE
		data.append_array([_position[k].x, _position[k].y, _position[k].z, _scale[k].x, _scale[k].y, _scale[k].z,
			_axis[k].x, _axis[k].y, _axis[k].z, _angle[k], _buffer[base + 12], _buffer[base + 13], _buffer[base + 14]])
	return data


## JUG-307: el material de esos mismos cascotes (clase y color de dentro: 4 números cada uno), en el mismo orden.
func capture_looks() -> PackedFloat32Array:
	var data := PackedFloat32Array()
	for k in _count:
		if _moving[k] == 0:
			data.append_array(_buffer.slice(k * STRIDE + 16, k * STRIDE + 20))
	return data


## JUG-112: vuelve a poner los cascotes guardados (posados). `looks`: capture_looks (vacío en los mapas de antes: lisos).
func restore_resting(data: PackedFloat32Array, looks: PackedFloat32Array = PackedFloat32Array()) -> void:
	if multimesh == null:
		return
	for n in range(0, data.size() - 12, 13):
		var k := _next
		if _moving[k] == 1:
			var at := _active.find(k)
			if at >= 0:
				_active.remove_at(at)
		_next = (_next + 1) % MAX_FRAGMENTS
		_count = mini(_count + 1, MAX_FRAGMENTS)
		_position[k] = Vector3(data[n], data[n + 1], data[n + 2])
		_scale[k] = Vector3(data[n + 3], data[n + 4], data[n + 5])
		_axis[k] = Vector3(data[n + 6], data[n + 7], data[n + 8]).normalized()
		_angle[k] = data[n + 9]
		_velocity[k] = Vector3.ZERO
		_moving[k] = 0
		_checked[k] = _position[k]
		_floor[k] = INF
		var base := k * STRIDE
		_buffer[base + 12] = data[n + 10]
		_buffer[base + 13] = data[n + 11]
		_buffer[base + 14] = data[n + 12]
		_buffer[base + 15] = randf()
		var at := n / 13 * 4
		var known := at + 3 < looks.size()
		_buffer[base + 16] = looks[at] if known else 0.0
		for c in 3:
			_buffer[base + 17 + c] = looks[at + 1 + c] if known else data[n + 10 + c]
		_write(k)


## Vuelven a caer los cascotes posados dentro de `box` (en el mundo): lo que los sostenía se rompió.
func wake_in(box: AABB) -> int:
	var woken := 0
	for k in _count:
		if _moving[k] == 0 and box.has_point(_position[k]):
			_moving[k] = 1
			_velocity[k] = Vector3.ZERO
			_checked[k] = _position[k]
			_floor[k] = INF
			_bounces[k] = 0
			_active.append(k)
			woken += 1
	return woken


func _physics_process(delta: float) -> void:
	last_usec = 0
	if _active.is_empty():
		return
	var start := Time.get_ticks_usec()
	_fly(delta)
	last_usec = Time.get_ticks_usec() - start


func _process(_delta: float) -> void:
	if _dirty and multimesh != null:
		multimesh.visible_instance_count = _count
		RenderingServer.multimesh_set_buffer(multimesh.get_rid(), _buffer)
		_dirty = false


func _fly(delta: float) -> void:
	_tick += 1
	var every := maxi(1, ceili(float(_active.size()) / RAYS_PER_TICK))
	var space := get_world_3d().direct_space_state if is_inside_tree() else null
	var drag := 1.0 - AIR_DRAG * delta
	var query := PhysicsRayQueryParameters3D.new()
	query.collision_mask = COLLISION_MASK
	# JUG-328: con cuadros lentos (varios pasos seguidos) cada cascote avanza un paso de cada dos, el doble de largo.
	var skip := SolidField.effort() < 1.0
	var turn := _tick
	if skip:
		@warning_ignore("integer_division")
		turn = _tick / 2
		delta *= 2.0
		drag = 1.0 - AIR_DRAG * delta
	var n := 0
	while n < _active.size():
		var k := _active[n]
		if skip and (k + _tick) % 2 == 0:
			n += 1
			continue
		var velocity := _velocity[k] * drag
		velocity.y -= GRAVITY * delta
		var point := _position[k] + velocity * delta
		var half := _scale[k].y * 0.5
		var landed := false
		if space != null and (k + turn) % every == 0:
			query.from = _checked[k]
			query.to = point + velocity.normalized() * half
			var hit := space.intersect_ray(query)
			if not hit.is_empty():
				var normal: Vector3 = hit["normal"]
				var collider := hit["collider"] as CollisionObject3D
				var soldier := collider != null and (collider.collision_layer & SOLDIER_LAYER) != 0
				var moving_body := collider is RigidBody3D
				# JUG-113: solo se posa en algo que mira hacia arriba (antes, tras MAX_BOUNCES se quedaba pegado
				# donde estuviera, también en la cara de una pared, en el aire).
				if not soldier and not moving_body and normal.y >= REST_NORMAL_Y:
					point = (hit["position"] as Vector3) + Vector3.UP * half
					rested_on_world += 1
					landed = true
				elif _bounces[k] >= MAX_BOUNCES and not soldier:
					# Ya no rebota: resbala por la superficie (pared, canto) hacia abajo, separado de ella.
					velocity = velocity.slide(normal)
					velocity.y = minf(velocity.y, 0.0)
					velocity = Vector3(velocity.x * 0.5, velocity.y, velocity.z * 0.5) + normal * 0.3
					point = (hit["position"] as Vector3) + normal * (half + 0.02)
					# JUG-312: metido en una rendija (entre un cabio y la chapa) resbalaba sin fin.
					_bounces[k] = mini(_bounces[k] + 1, 255)
					landed = _bounces[k] >= WEDGED
				else:
					# Rebote: refleja la velocidad en la superficie y pierde casi toda la energía.
					velocity = velocity.bounce(normal) * BOUNCE
					if soldier:
						# Resbala del soldado hacia un lado (si no, rebotaría sin fin sobre el casco).
						soldier_bounces += 1
						soldier_hit.emit(collider, hit["position"], _velocity[k], _scale[k])
						var aside := Vector3(point.x - collider.global_position.x, 0.0, point.z - collider.global_position.z)
						if aside.length() < 0.01:
							aside = Vector3(randf_range(-1, 1), 0.0, randf_range(-1, 1))
						velocity += aside.normalized() * 1.8
					point = (hit["position"] as Vector3) + normal * (half + 0.02)
					_bounces[k] = mini(_bounces[k] + 1, 255)
			_checked[k] = point
		if not landed and velocity.y < 0.0 and (point.y < _floor[k] + half + NEAR_FLOOR_M or (k + turn) % every == 0):
			var floor_y: float = ground_height.call(point)
			_floor[k] = floor_y
			if point.y <= floor_y + half:
				# JUG-310: el suelo calculado puede no ser el dibujado (una malla de tierra, un techo que ya no está): se posa en
				# lo que haya de verdad y, si no hay nada, sigue cayendo.
				var real := _real_floor(space, query, _checked[k], point, half)
				if not is_nan(real):
					point = Vector3(point.x, real + half, point.z)
					landed = true
				elif space == null or point.y < floor_y - MAX_BELOW_FLOOR_M:
					point = Vector3(point.x, floor_y + half, point.z)
					landed = true
				_checked[k] = point
		if landed:
			_moving[k] = 0
			_position[k] = point
			_velocity[k] = Vector3.ZERO
			# Queda tumbado: sin girar sobre el eje que lo levantaría.
			_axis[k] = Vector3.UP
			_write(k)
			_active[n] = _active[_active.size() - 1]
			_active.resize(_active.size() - 1)
			continue
		_velocity[k] = velocity
		_position[k] = point
		_angle[k] += _spin[k] * delta
		_write(k)
		n += 1


## Alto de lo que hay bajo un cascote que llegó al suelo calculado; NAN si no hay nada.
func _real_floor(space: PhysicsDirectSpaceState3D, query: PhysicsRayQueryParameters3D, from: Vector3, point: Vector3, half: float) -> float:
	if space == null:
		return NAN
	for start: Vector3 in [from, Vector3(point.x, point.y + 0.2, point.z)]:
		query.from = start
		query.to = Vector3(point.x, point.y - half - 0.05, point.z)
		var hit := space.intersect_ray(query)
		if not hit.is_empty() and (hit["normal"] as Vector3).y >= REST_NORMAL_Y and not hit["collider"] is RigidBody3D \
				and ((hit["collider"] as CollisionObject3D).collision_layer & SOLDIER_LAYER) == 0:
			return (hit["position"] as Vector3).y
	return NAN


func _write(k: int) -> void:
	var basis := Basis(_axis[k], _angle[k]) * Basis.from_scale(_scale[k])
	var origin := _position[k]
	var base := k * STRIDE
	_buffer[base] = basis.x.x
	_buffer[base + 1] = basis.y.x
	_buffer[base + 2] = basis.z.x
	_buffer[base + 3] = origin.x
	_buffer[base + 4] = basis.x.y
	_buffer[base + 5] = basis.y.y
	_buffer[base + 6] = basis.z.y
	_buffer[base + 7] = origin.y
	_buffer[base + 8] = basis.x.z
	_buffer[base + 9] = basis.y.z
	_buffer[base + 10] = basis.z.z
	_buffer[base + 11] = origin.z
	_dirty = true
