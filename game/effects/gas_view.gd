class_name GasView
extends MultiMeshInstance3D

## JUG-121 (D314): dibuja el gas de GasService (solo presentación). Una bocanada por partícula, entre su
## posición del paso anterior y la actual, que crece al diluirse y se aclara con `amount`. Junto a una
## pared no pasa del sitio libre (SolidField), para que no asome por el otro lado.

const SHADER: Shader = preload("res://game/effects/smoke_puff.gdshader")
## Diámetro al nacer y al final de la vida (m).
const SIZE_START: float = 1.8
const SIZE_END: float = 4.8
const ALPHA: float = 0.62
const ROOM_EVERY: int = 6

var gas: GasService
var _room := {}
var _frame: int = 0
var _buffer := PackedFloat32Array()


func setup(gas_service: GasService) -> void:
	gas = gas_service
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true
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
	mm.instance_count = GasService.MAX_PARTICLES
	mm.visible_instance_count = 0
	multimesh = mm
	_buffer.resize(GasService.MAX_PARTICLES * 20)


func _process(_delta: float) -> void:
	if gas == null:
		return
	global_transform = Transform3D.IDENTITY
	var n := gas.count()
	multimesh.visible_instance_count = n
	if n == 0:
		_room.clear()
		return
	var f := gas.step_fraction()
	var solids := gas.solids
	var right := Vector3.RIGHT
	var up := Vector3.UP
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		right = camera.global_basis.x.normalized()
		up = camera.global_basis.y.normalized()
	for i in n:
		var id := gas.ids[i]
		var p := gas.previous[i].lerp(gas.positions[i], f)
		var t := gas.ages[i] / gas.lives[i]
		var diameter := lerpf(SIZE_START, SIZE_END, sqrt(t))
		if solids != null:
			if (id + _frame) % ROOM_EVERY == 0 or not _room.has(id):
				# JUG-122: en el plano del cartel (ejes de la cámara): con la cámara inclinada, una bocanada
				# pegada a un tejado por dentro asomaba por fuera.
				_room[id] = solids.plane_clearance(gas.positions[i], right, up, SIZE_END * 0.5)
			diameter = minf(diameter, 2.0 * (float(_room[id]) + 0.3))
		# JUG-122: recién nacido va cargado de tierra (más oscuro y opaco); luego se aclara.
		var young := exp(-gas.ages[i] / 3.0)
		var alpha := ALPHA * gas.amounts[i] * minf(gas.ages[i] / 0.25, 1.0) * (0.75 + 0.5 * young)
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
		var color := gas.colors[i].darkened(0.5 * young)
		_buffer[k + 12] = color.r
		_buffer[k + 13] = color.g
		_buffer[k + 14] = color.b
		_buffer[k + 15] = 1.0
		_buffer[k + 16] = alpha
		_buffer[k + 17] = float(id % 628) * 0.01 + gas.ages[i] * 0.05
		_buffer[k + 18] = fmod(float(id) * 0.6180339, 1.0)
		_buffer[k + 19] = 0.8
	multimesh.buffer = _buffer
	_frame += 1
	# Las bocanadas que ya no existen no guardan su sitio libre.
	if _frame % 120 == 0 and _room.size() > n * 2:
		var alive := {}
		for i in n:
			alive[gas.ids[i]] = true
		for id: int in _room.keys():
			if not alive.has(id):
				_room.erase(id)
