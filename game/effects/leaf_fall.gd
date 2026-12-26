class_name LeafFall
extends MultiMeshInstance3D

## JUG-276 (D538): hojas que la onda arranca de los árboles: salen despedidas, caen planeando y quedan un rato en el
## suelo. Solo dibujo. Una sola malla con MAX_LEAVES lugares que se reusan (las más viejas primero); el vuelo lo hace
## leaf_fall.gdshader, así que una hoja en el aire no cuesta nada por cuadro en el procesador.

const MAX_LEAVES: int = 9000
const SHADER: Shader = preload("res://game/effects/leaf_fall.gdshader")
const DRAG: float = 2.2
const SINK: float = 1.3
const REST_SECONDS: float = 120.0

## Alto del suelo en un punto: func(Vector3) -> float.
var ground: Callable = Callable()
var dropped: int = 0
var _next: int = 0
var _now: float = 0.0
var _last_birth: float = -INF
var _material := ShaderMaterial.new()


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
	_material.shader = SHADER
	_material.set_shader_parameter("drag", DRAG)
	_material.set_shader_parameter("sink", SINK)
	_material.set_shader_parameter("rest_seconds", REST_SECONDS)
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Las matrices llevan datos, no lugares: la caja se da a mano.
	custom_aabb = AABB(Vector3(-2048, -200, -2048), Vector3(4096, 500, 4096))
	visible = false


func _process(delta: float) -> void:
	_now += delta
	if not visible:
		return
	_material.set_shader_parameter("now", _now)
	if _now - _last_birth > REST_SECONDS + 10.0:
		visible = false
		multimesh.visible_instance_count = 0
		_next = 0


## Alto (m) sobre el punto de salida a los `t` s: igual que en leaf_fall.gdshader.
static func rise_at(t: float, up_speed: float) -> float:
	var glide := (1.0 - exp(-DRAG * t)) / DRAG
	return up_speed * glide - SINK * maxf(t - glide, 0.0)


## Segundos hasta caer `height` m saliendo a `up_speed` m/s hacia arriba.
static func fall_seconds(height: float, up_speed: float) -> float:
	var low := 0.0
	var high := maxf((height + maxf(up_speed, 0.0) / DRAG + 1.0) / SINK, 0.2) + 1.0
	for i in 14:
		var t := (low + high) * 0.5
		if height + rise_at(t, up_speed) > 0.0:
			low = t
		else:
			high = t
	return high


## Una hoja que sale de `from` a `speed` m/s dentro de `delay` s. kind: 0 ancha, 1 compuesta, 2 agujas.
func drop(from: Vector3, speed: Vector3, delay: float, size: float, kind: int, color: Color, random: float) -> void:
	var landing := from + speed / DRAG
	var floor_y: float = (ground.call(landing) if ground.is_valid() else 0.0) + 0.02
	var high := fall_seconds(from.y - floor_y, speed.y)
	var birth := _now + delay
	multimesh.set_instance_transform(_next, Transform3D(Basis(speed, Vector3(birth, high, floor_y), Vector3(size, random, kind)), from))
	multimesh.set_instance_color(_next, color)
	_next = (_next + 1) % MAX_LEAVES
	dropped += 1
	multimesh.visible_instance_count = mini(maxi(multimesh.visible_instance_count, dropped if dropped < MAX_LEAVES else MAX_LEAVES), MAX_LEAVES)
	_last_birth = maxf(_last_birth, birth)
	visible = true
