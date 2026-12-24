class_name DustPuffs
extends MultiMeshInstance3D

## JUG-120 (D314): bocanadas de polvo de una explosión (solo presentación). Cada una se mueve con su
## velocidad, la frena el aire, sube un poco (polvo caliente y fino) y choca con el terreno y las casas
## (SolidField): desliza por el suelo y las paredes y no las atraviesa. Crece y se aclara con la edad.
## Con `auto_free`, se borra sola cuando no queda ninguna.

const SHADER: Shader = preload("res://game/effects/smoke_puff.gdshader")
const MAX_PUFFS: int = 256

var solids: SolidField
var auto_free: bool = false
## Frenado del aire (1/s) y empuje hacia arriba (m/s²).
var drag: float = 2.2
var lift: float = 0.6
## JUG-122: gravedad (m/s²) de los terrones de los chorros (0: polvo que flota).
var gravity: float = 0.0
## JUG-122: densidad del núcleo en el dibujo (más alta: masa de tierra más opaca).
var core: float = 0.6
var _position := PackedVector3Array()
var _velocity := PackedVector3Array()
var _age := PackedFloat32Array()
var _life := PackedFloat32Array()
var _size := PackedVector2Array()
var _spin := PackedFloat32Array()
var _seed := PackedFloat32Array()
var _color := PackedColorArray()
var _alpha := PackedFloat32Array()
## Sitio libre a los lados (m), revisado por turnos (ROOM_EVERY cuadros cada bocanada).
var _room := PackedFloat32Array()
var _frame: int = 0
const ROOM_EVERY: int = 6
var _cam_right := Vector3.RIGHT
var _cam_up := Vector3.UP
var _buffer := PackedFloat32Array()


func _init() -> void:
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var material := ShaderMaterial.new()
	material.shader = SHADER
	quad.material = material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = MAX_PUFFS
	mm.visible_instance_count = 0
	multimesh = mm


## Una bocanada en `at` con `velocity`, que vive `life` s y pasa de `size.x` a `size.y` m de diámetro.
func add(at: Vector3, velocity: Vector3, life: float, size: Vector2, color: Color, alpha: float, rng: RandomNumberGenerator) -> void:
	if _position.size() >= MAX_PUFFS:
		return
	_position.append(at)
	_velocity.append(velocity)
	_age.append(0.0)
	_life.append(life)
	_size.append(size)
	_spin.append(rng.randf() * TAU)
	_seed.append(rng.randf())
	_color.append(color)
	_alpha.append(alpha)
	_room.append(INF)


func count() -> int:
	return _position.size()


func _process(delta: float) -> void:
	step(delta)
	if auto_free and _position.is_empty():
		queue_free()


func step(delta: float) -> void:
	_update_camera_axes()
	var i := 0
	while i < _position.size():
		_age[i] += delta
		if _age[i] >= _life[i]:
			_remove(i)
			continue
		var v := _velocity[i]
		v *= exp(-drag * delta)
		v.y += (lift - gravity) * delta
		var target := _position[i] + v * delta
		if solids != null:
			target = solids.sweep(_position[i], v * delta)
			if solids.hit_normal != Vector3.ZERO:
				# Desliza: se quita la parte que entra en lo sólido.
				v -= solids.hit_normal * minf(v.dot(solids.hit_normal), 0.0)
		_position[i] = target
		_velocity[i] = v
		if solids != null and ((i + _frame) % ROOM_EVERY == 0 or _room[i] == INF):
			# JUG-122: en el plano del cartel (ejes de la cámara), no solo en horizontal: con la cámara
			# inclinada, una bocanada pegada a un tejado por dentro asomaba por fuera.
			_room[i] = solids.plane_clearance(target, _cam_right, _cam_up, _size[i].y * 0.5)
		i += 1
	_frame += 1
	_upload()


func _remove(i: int) -> void:
	# Los arreglos empaquetados se copian al meterlos en un Array: uno por uno.
	var last := _position.size() - 1
	_position[i] = _position[last]
	_position.resize(last)
	_velocity[i] = _velocity[last]
	_velocity.resize(last)
	_age[i] = _age[last]
	_age.resize(last)
	_life[i] = _life[last]
	_life.resize(last)
	_size[i] = _size[last]
	_size.resize(last)
	_spin[i] = _spin[last]
	_spin.resize(last)
	_seed[i] = _seed[last]
	_seed.resize(last)
	_color[i] = _color[last]
	_color.resize(last)
	_alpha[i] = _alpha[last]
	_alpha.resize(last)
	_room[i] = _room[last]
	_room.resize(last)


func _upload() -> void:
	var n := _position.size()
	multimesh.visible_instance_count = n
	if n == 0:
		return
	# 12 de la transformación + 4 del color + 4 de los datos propios por bocanada.
	_buffer.resize(MAX_PUFFS * 20)
	for i in n:
		var t := _age[i] / _life[i]
		var grow := 1.0 - pow(1.0 - t, 2.5)
		# Junto a una pared, no más grande que el sitio libre (no asoma por el otro lado).
		var diameter := minf(lerpf(_size[i].x, _size[i].y, grow), 2.0 * (_room[i] + 0.25))
		# Aparece en el primer 6 % y se aclara poco a poco.
		var fade := minf(t / 0.06, 1.0) * pow(1.0 - t, 1.6)
		var p := _position[i]
		var k := i * 20
		_buffer[k] = diameter
		_buffer[k + 1] = 0.0
		_buffer[k + 2] = 0.0
		_buffer[k + 3] = p.x
		_buffer[k + 4] = 0.0
		_buffer[k + 5] = diameter
		_buffer[k + 6] = 0.0
		_buffer[k + 7] = p.y
		_buffer[k + 8] = 0.0
		_buffer[k + 9] = 0.0
		_buffer[k + 10] = diameter
		_buffer[k + 11] = p.z
		var color := _color[i]
		_buffer[k + 12] = color.r
		_buffer[k + 13] = color.g
		_buffer[k + 14] = color.b
		_buffer[k + 15] = 1.0
		_buffer[k + 16] = fade * _alpha[i]
		_buffer[k + 17] = _spin[i] + _age[i] * 0.15
		_buffer[k + 18] = _seed[i]
		_buffer[k + 19] = core
	multimesh.buffer = _buffer


## Ejes del cartel: los de la cámara que dibuja (sin cámara, como si mirara de lado).
func _update_camera_axes() -> void:
	var viewport := get_viewport() if is_inside_tree() else null
	var camera := viewport.get_camera_3d() if viewport != null else null
	if camera != null:
		_cam_right = camera.global_basis.x.normalized()
		_cam_up = camera.global_basis.y.normalized()
