class_name LeafFall
extends MultiMeshInstance3D

## JUG-276 (D538): hojas que la onda arranca de los árboles: salen despedidas, caen planeando y quedan un rato en el
## suelo. Solo dibujo. Una sola malla con MAX_LEAVES lugares que se reusan (las más viejas primero); el vuelo lo hace
## leaf_fall.gdshader, así que una hoja en el aire no cuesta nada por cuadro en el procesador.

const MAX_LEAVES: int = 9000
const SHADER: Shader = preload("res://game/effects/leaf_fall.gdshader")
const DRAG: float = 2.2
const SINK: float = 1.3
## JUG-331: en el suelo (antes 120 s desde que salían). La misma en native/src/leaf_sim.cpp.
const REST_SECONDS: float = 12.0
const FADE_SECONDS: float = 4.0
## Lo más que tarda en caer una hoja, con su demora en salir: antes no se vacía la lista.
const LONGEST_FALL: float = 40.0
## JUG-284 (D546): si el suelo bajo una hoja cambia más de esto (m), vuelve a caer; se revisa cada SETTLE_EVERY s.
const SETTLE_MIN: float = 0.04
const SETTLE_EVERY: float = 0.25

## Alto del suelo en un punto: func(Vector3) -> float.
var ground: Callable = Callable()
## JUG-330: el suelo para el C++: func() -> GroundSampler listo (TrenchService.sampler). Sin él, todo se calcula acá.
var native_ground: Callable = Callable()
var _sim: RefCounted
## Con C++ se revisan más hojas por cuadro cuando cambia el suelo.
const NATIVE_SETTLE: int = 3000
var dropped: int = 0
var _next: int = 0
var _now: float = 0.0
var _last_birth: float = -INF
var _material := ShaderMaterial.new()
## Lo de cada hoja, para saber dónde quedó: de dónde salió, velocidad, momento en que sale, segundos de vuelo y suelo.
var _from := PackedVector3Array()
var _speed := PackedVector3Array()
var _birth := PackedFloat32Array()
var _high := PackedFloat32Array()
var _floor := PackedFloat32Array()
var _look := PackedVector3Array()
var _changed: Array[AABB] = []
## JUG-288: dónde queda cada hoja (sin volver a calcularlo) y revisión en marcha: cajas y por qué hoja va.
var _rest := PackedVector3Array()
var _settling: Array[AABB] = []
var _settle_at: int = 0
const SETTLE_PER_FRAME: int = 400
var _settle_in: float = 0.0


func _init() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.orientation = PlaneMesh.FACE_Y
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = quad
	multimesh.instance_count = MAX_LEAVES
	multimesh.visible_instance_count = 0
	_from.resize(MAX_LEAVES)
	_speed.resize(MAX_LEAVES)
	_birth.resize(MAX_LEAVES)
	_high.resize(MAX_LEAVES)
	_floor.resize(MAX_LEAVES)
	_look.resize(MAX_LEAVES)
	_rest.resize(MAX_LEAVES)
	_material.shader = SHADER
	_material.set_shader_parameter("drag", DRAG)
	_material.set_shader_parameter("sink", SINK)
	_material.set_shader_parameter("rest_seconds", REST_SECONDS)
	_material.set_shader_parameter("fade_seconds", FADE_SECONDS)
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Las matrices llevan datos, no lugares: la caja se da a mano.
	custom_aabb = AABB(Vector3(-2048, -200, -2048), Vector3(4096, 500, 4096))
	visible = false


func _process(delta: float) -> void:
	_now += delta
	if not visible:
		_changed.clear()
		_settling.clear()
		return
	if not _settling.is_empty():
		_settle(int(SETTLE_PER_FRAME * SolidField.effort()))
	elif not _changed.is_empty():
		_settle_in -= delta
		if _settle_in <= 0.0:
			_settling = _changed
			_changed = []
			_settle_at = 0
			_settle(SETTLE_PER_FRAME)
	_material.set_shader_parameter("now", _now)
	if _now - _last_birth > LONGEST_FALL + REST_SECONDS + FADE_SECONDS:
		visible = false
		multimesh.visible_instance_count = 0
		_next = 0
		if _sim != null:
			_sim.call(&"clear")
			dropped = 0


## El suelo para el C++, o null si esta tanda se calcula en el guion.
func _sampler() -> RefCounted:
	if not native_ground.is_valid() or (_sim == null and dropped > 0):
		return null
	var out: RefCounted = native_ground.call()
	if out != null and _sim == null:
		_sim = NativeCode.make(&"LeafSim")
		_sim.call(&"setup", multimesh, MAX_LEAVES, randi())
	return out


## JUG-330: `count` hojas de la copa de un árbol (lo de VegetationBlast._drop). `crown`: abajo de la copa, alto y radio.
## false: sin C++; que las suelte quien llama.
func drop_crown(tree: Transform3D, origin: Vector3, reach: float, count: int, picks: int, crown: Vector3, kind: int, color: Color) -> bool:
	var under := _sampler()
	if under == null:
		return false
	_sim.call(&"drop_crown", tree, origin, reach, count, picks, crown, kind, color, _now, under)
	under.call(&"end")
	_after_drop()
	return true


func _after_drop() -> void:
	_next = _sim.call(&"get_next")
	dropped = _sim.call(&"get_dropped")
	_last_birth = _sim.call(&"get_last_birth")
	visible = true


## Alto (m) sobre el punto de salida a los `t` s: igual que en leaf_fall.gdshader.
static func rise_at(t: float, up_speed: float) -> float:
	var glide := (1.0 - exp(-DRAG * t)) / DRAG
	return up_speed * glide - SINK * maxf(t - glide, 0.0)


## Segundos hasta caer `height` m saliendo a `up_speed` m/s hacia arriba.
static func fall_seconds(height: float, up_speed: float) -> float:
	# JUG-288: por Newton desde lo que tardaría a velocidad final (antes, 14 mitades: era casi todo lo que costaba una hoja).
	var t := maxf((height + up_speed / DRAG) / SINK + 1.0 / DRAG, 0.05)
	for i in 5:
		var left := exp(-DRAG * t)
		var glide := (1.0 - left) / DRAG
		var step := (height + up_speed * glide - SINK * (t - glide)) / minf(up_speed * left - SINK * (1.0 - left), -0.05)
		t = maxf(t - step, 0.0)
		if absf(step) < 0.002:
			break
	return t


## Una hoja que sale de `from` a `speed` m/s dentro de `delay` s. kind: 0 ancha, 1 compuesta, 2 agujas.
func drop(from: Vector3, speed: Vector3, delay: float, size: float, kind: int, color: Color, random: float) -> void:
	var birth := _now + delay
	var under := _sampler()
	if under != null:
		_sim.call(&"drop", from, speed, birth, size, kind, color, random, under)
		under.call(&"end")
		_after_drop()
		return
	_look[_next] = Vector3(size, random, kind)
	_launch(_next, from, speed, birth)
	multimesh.set_instance_color(_next, color)
	_next = (_next + 1) % MAX_LEAVES
	dropped += 1
	multimesh.visible_instance_count = mini(maxi(multimesh.visible_instance_count, dropped if dropped < MAX_LEAVES else MAX_LEAVES), MAX_LEAVES)
	_last_birth = maxf(_last_birth, birth)
	visible = true


## Cambió el suelo en `box` (trinchera, cráter, huella): las hojas de ahí vuelven a caer hasta el suelo nuevo.
func ground_changed(box: AABB) -> void:
	if not visible:
		return
	if _changed.is_empty():
		_settle_in = SETTLE_EVERY
	_changed.append(box)


## Dónde está (o estará) apoyada la hoja `i`.
func rest_point(i: int) -> Vector3:
	if _sim != null:
		return _sim.call(&"rest_point", i)
	return _rest[i]


static func _glide(t: float) -> float:
	return (1.0 - exp(-DRAG * t)) / DRAG


func _launch(i: int, from: Vector3, speed: Vector3, birth: float) -> void:
	# El lugar donde cae depende de lo que tarda, y eso del alto del suelo ahí: dos vueltas alcanzan.
	var landing := from + speed / DRAG
	var floor_y := 0.0
	var high := 0.0
	for turn in 2:
		var under := _floor_at(landing)
		# JUG-328: en suelo parejo la segunda vuelta da lo mismo.
		if turn == 1 and absf(under - floor_y) < 0.02:
			break
		floor_y = under
		high = fall_seconds(from.y - floor_y, speed.y)
		landing = from + speed * _glide(high)
	_from[i] = from
	_speed[i] = speed
	_birth[i] = birth
	_high[i] = high
	_floor[i] = floor_y
	_rest[i] = Vector3(landing.x, floor_y, landing.z)
	multimesh.set_instance_transform(i, Transform3D(Basis(speed, Vector3(birth, high, floor_y), _look[i]), from))


func _floor_at(point: Vector3) -> float:
	return (float(ground.call(point)) if ground.is_valid() else 0.0) + 0.02


## Revisa hasta `most` hojas de la vuelta en marcha.
func _settle(most: int) -> void:
	if _sim != null:
		var under := _sampler()
		if under == null:
			return
		var at: int = _sim.call(&"settle", _settling, _settle_at, NATIVE_SETTLE, _now, under)
		under.call(&"end")
		_settle_at = maxi(at, 0)
		if at < 0:
			_settling = []
		return
	var boxes := _settling
	var first := _settle_at
	var last := mini(first + most, multimesh.visible_instance_count)
	_settle_at = last
	if last >= multimesh.visible_instance_count:
		_settling = []
	for i in range(first, last):
		var age := _now - _birth[i]
		if age > _high[i] + REST_SECONDS:
			continue
		var at := rest_point(i)
		var inside := false
		for box in boxes:
			if at.x >= box.position.x and at.x <= box.end.x and at.z >= box.position.z and at.z <= box.end.z:
				inside = true
				break
		if not inside or absf(_floor_at(at) - _floor[i]) < SETTLE_MIN:
			continue
		if age < _high[i]:
			_launch(i, _from[i], _speed[i], _birth[i])
		else:
			_launch(i, at, Vector3.ZERO, _now)
