class_name TrenchLitter
extends MultiMeshInstance3D

## JUG-319 (D633): lo suelto que cae adentro de las trincheras y se queda ahí. Terrones de tierra que ruedan desde el borde
## cuando una explosión cercana lo sacude, cuando la pared cede o cuando un vehículo la pisa, y los que una explosión tiró al
## aire y cayeron en el hueco. Caen de a poco, chocan con las paredes, ruedan por lo inclinado hasta el fondo y quedan
## (`capture`/`restore`: van en el campo guardado). Si la tierra bajo ellos cambia, vuelven a caer o quedan tapados.
## Solo presentación: no chocan con nadie. Los escombros, ramas, armas y cuerpos caen con la física de siempre, sobre el
## cuerpo de la trinchera (TrenchService).

const MAX_PIECES: int = 1600
const MAX_FLYING: int = 180
const GRAVITY: float = 9.8
## Pendiente (alto / largo) desde la que una pieza sigue rodando.
const ROLL_SLOPE: float = 0.55
const MAX_SECONDS: float = 6.0
const MAX_STEP_SECONDS: float = 0.05
## Fuera del derrumbe, una explosión sacude el borde hasta esta cantidad de veces su alcance.
const SHAKE_REACH: float = 2.4
const STRIDE: int = 16

## func(point: Vector3) -> float: el suelo, con el fondo de las trincheras (TrenchService.ground_height).
var ground: Callable
## JUG-330: el suelo para el C++: func() -> GroundSampler listo (TrenchService.sampler). Sin él, todo se calcula acá.
var native_ground: Callable
var _sim: RefCounted
## Cuántas piezas entraron rodando desde el borde.
var fallen: int = 0

var _position := PackedVector3Array()
var _velocity := PackedVector3Array()
var _size := PackedFloat32Array()
var _color := PackedColorArray()
var _turn := PackedVector3Array()
## Segundos que lleva cayendo (negativo: todavía no se soltó); INF: quieta.
var _age := PackedFloat32Array()
var _flying := PackedInt32Array()
var _next: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	name = "TrenchLitter"
	top_level = true
	custom_aabb = AABB(Vector3(-600, -80, -600), Vector3(1200, 200, 1200))
	material_override = TrenchDressing.material()
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = TrenchDressing.mesh_of(TrenchDressing.Item.CLOD)
	multimesh.instance_count = MAX_PIECES
	multimesh.visible_instance_count = 0


## Las piezas viven en C++ o acá, según cómo empezó la primera.
func _use_native() -> bool:
	if _sim == null and _position.is_empty() and native_ground.is_valid():
		var under: RefCounted = native_ground.call()
		if under != null:
			under.call(&"end")
			_sim = NativeCode.make(&"LitterSim")
			_sim.call(&"setup", multimesh, MAX_PIECES)
	return _sim != null


## Tamaño de la pieza `k` (0: quedó tapada).
func size_of(k: int) -> float:
	return _sim.call(&"size_of", k) if _sim != null else _size[k]


func count() -> int:
	if _sim != null:
		return _sim.call(&"count")
	return _position.size()


func flying_count() -> int:
	if _sim != null:
		return _sim.call(&"flying_count")
	return _flying.size()


func position_of(k: int) -> Vector3:
	if _sim != null:
		return _sim.call(&"position_of", k)
	return _position[k]


## Pieza nueva en `at` con `velocity`; se suelta a los `wait` segundos. Con todo lleno, reemplaza la más vieja.
func add(at: Vector3, velocity: Vector3, size: float, color: Color, wait: float = 0.0) -> void:
	if flying_count() >= MAX_FLYING:
		return
	if _use_native():
		_sim.call(&"add", at, velocity, size, color, Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU), wait, false)
		return
	var k := _position.size()
	if k < MAX_PIECES:
		_position.append(at)
		_velocity.append(velocity)
		_size.append(size)
		_color.append(color)
		_turn.append(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU))
		_age.append(-wait)
	else:
		# La más vieja que esté quieta.
		k = _next
		while _age[k] != INF:
			k = (k + 1) % MAX_PIECES
		_next = (k + 1) % MAX_PIECES
		_position[k] = at
		_velocity[k] = velocity
		_size[k] = size
		_color[k] = color
		_age[k] = -wait
	_flying.append(k)
	_write(k)


## Tierra que se suelta del borde de la tira `n` de `trench` hacia adentro. `left` y `right`: cuánta de cada lado (m de tierra).
func crumble(trench: Trench, n: int, left: float, right: float) -> void:
	var s := trench.section_distance(n)
	var middle := trench.point_at(s)
	var along := trench.direction_at(s)
	var to_left := Vector3.UP.cross(along)
	for side: float in [1.0, -1.0]:
		var amount := left if side > 0.0 else right
		if amount <= 0.0:
			continue
		# Hasta 4 por tira y lado; con poca tierra, a veces ninguno.
		var pieces := mini(floori(amount * 11.0 + _rng.randf()), 4)
		for i in pieces:
			var u := trench.half_top() + _rng.randf_range(-0.04, 0.32)
			var at := middle + to_left * side * u + along * _rng.randf_range(-0.5, 0.5) * Trench.SECTION
			at.y = float(ground.call(at)) + 0.12
			var push := -to_left * side * _rng.randf_range(0.7, 2.0) + along * _rng.randf_range(-0.4, 0.4) + Vector3.UP * _rng.randf_range(0.1, 0.7)
			var tone := _rng.randf()
			var color := TrenchDressing.TOPSOIL.lerp(TrenchDressing.SUBSOIL, smoothstep(0.4, 0.95, tone)).darkened(_rng.randf() * 0.25)
			add(at, push, 0.05 + 0.17 * pow(_rng.randf(), 2.2), color, _rng.randf() * 0.9)
			fallen += 1


## Lo que tiró una explosión y se paró en `at`: si cayó dentro de una trinchera, se queda (devuelve true).
func keep(at: Vector3, size: float, color: Color, open_ground: float) -> bool:
	if at.y > open_ground - 0.35:
		return false
	add(at, Vector3.ZERO, size, color)
	return true


## La tierra cambió en `box`: lo que quedó en el aire vuelve a caer; lo que quedó hundido sube si asoma o desaparece tapado.
func ground_changed(box: AABB) -> void:
	if _sim != null:
		var under: RefCounted = native_ground.call()
		_sim.call(&"ground_changed", box, under)
		under.call(&"end")
		return
	for k in _position.size():
		if _age[k] != INF or _size[k] <= 0.0 or not box.has_point(_position[k]):
			continue
		var at := _position[k]
		var gap := at.y - _rest_height(k, float(ground.call(at)))
		if gap > 0.05:
			_age[k] = 0.0
			_velocity[k] = Vector3.ZERO
			_flying.append(k)
		elif gap < -_size[k] * 0.6:
			if gap < -0.45 - _size[k]:
				_size[k] = 0.0
			else:
				_position[k].y -= gap
			_write(k)


## JUG-328: por cuadro dibujado y no por paso de física: con cuadros lentos se repetía hasta ocho veces sin que se viera.
func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	var step := minf(delta, MAX_STEP_SECONDS)
	if _sim != null:
		if flying_count() > 0:
			var under: RefCounted = native_ground.call()
			_sim.call(&"step", step, under)
			under.call(&"end")
		return
	var n := 0
	while n < _flying.size():
		if _step(_flying[n], step):
			n += 1
		else:
			_flying[n] = _flying[-1]
			_flying.resize(_flying.size() - 1)


## Avanza la pieza `k`; false cuando se queda quieta.
func _step(k: int, delta: float) -> bool:
	_age[k] += delta
	if _age[k] < 0.0:
		return true
	var at := _position[k]
	var v := _velocity[k]
	v.y -= GRAVITY * delta
	var to := at + v * delta
	var floor_y := float(ground.call(to))
	var rest := _rest_height(k, floor_y)
	if to.y < rest:
		if rest - at.y > 0.12 + _size[k] * 0.5:
			# Pared de frente: rebota hacia atrás y sigue cayendo donde estaba.
			v = Vector3(-v.x * 0.25, minf(v.y, 0.0), -v.z * 0.25)
			to = Vector3(at.x, at.y + v.y * delta, at.z)
			to.y = maxf(to.y, _rest_height(k, float(ground.call(to))))
		else:
			to.y = rest
			var slope := Vector2(float(ground.call(to + Vector3(0.14, 0, 0))) - float(ground.call(to - Vector3(0.14, 0, 0))),
				float(ground.call(to + Vector3(0, 0, 0.14))) - float(ground.call(to - Vector3(0, 0, 0.14)))) / 0.28
			if slope.length() > ROLL_SLOPE:
				var down := -slope.normalized() * minf(slope.length(), 2.0) * GRAVITY * 0.35 * delta
				v = Vector3(v.x * 0.97 + down.x, maxf(-v.y * 0.15, 0.0), v.z * 0.97 + down.y)
			else:
				var hit := -v.y
				v = Vector3(v.x * 0.6, hit * 0.22 if hit > 1.2 else 0.0, v.z * 0.6)
				if v.length() < 0.25 or _age[k] > MAX_SECONDS:
					_position[k] = to
					_age[k] = INF
					_write(k)
					return false
	elif _age[k] > MAX_SECONDS:
		_position[k] = Vector3(to.x, rest, to.z)
		_age[k] = INF
		_write(k)
		return false
	_turn[k] += Vector3(v.z, 0.0, -v.x) * delta / maxf(_size[k] * 0.5, 0.05) * 0.5
	_position[k] = to
	_velocity[k] = v
	_write(k)
	return true


func _rest_height(k: int, floor_y: float) -> float:
	return floor_y + _size[k] * 0.22


func _write(k: int) -> void:
	var squash := Vector3(0.8 + 0.4 * fposmod(k * 0.37, 1.0), 0.65 + 0.3 * fposmod(k * 0.61, 1.0), 0.8 + 0.4 * fposmod(k * 0.83, 1.0))
	multimesh.set_instance_transform(k, Transform3D(Basis.from_euler(_turn[k]).scaled_local(squash * maxf(_size[k], 0.0001)), _position[k]))
	multimesh.set_instance_color(k, _color[k])
	multimesh.visible_instance_count = _position.size()


## Lo quieto, para el campo guardado: x, y, z, tamaño, r, g, b, giro x, y, z por pieza.
func capture() -> Array:
	if _sim != null:
		return _sim.call(&"capture")
	var out: Array = []
	for k in _position.size():
		if _age[k] == INF and _size[k] > 0.0:
			var p := _position[k]
			var c := _color[k]
			var t := _turn[k]
			for value: float in [p.x, p.y, p.z, _size[k], c.r, c.g, c.b, fposmod(t.x, TAU), fposmod(t.y, TAU), fposmod(t.z, TAU)]:
				out.append(snappedf(value, 0.001))
	return out


func restore(data: Variant) -> void:
	if not data is Array:
		return
	var list: Array = data
	for i in range(0, mini(list.size(), MAX_PIECES * 10) - 9, 10):
		var at := Vector3(float(list[i]), float(list[i + 1]), float(list[i + 2]))
		var size := clampf(float(list[i + 3]), 0.0, 1.0)
		if not at.is_finite() or size <= 0.0 or count() >= MAX_PIECES:
			continue
		if _use_native():
			_sim.call(&"add", at, Vector3.ZERO, size, Color(float(list[i + 4]), float(list[i + 5]), float(list[i + 6])),
				Vector3(float(list[i + 7]), float(list[i + 8]), float(list[i + 9])), 0.0, true)
			continue
		_position.append(at)
		_velocity.append(Vector3.ZERO)
		_size.append(size)
		_color.append(Color(float(list[i + 4]), float(list[i + 5]), float(list[i + 6])))
		_turn.append(Vector3(float(list[i + 7]), float(list[i + 8]), float(list[i + 9])))
		_age.append(INF)
		_write(_position.size() - 1)
