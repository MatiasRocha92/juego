class_name RubbleField
extends MultiMeshInstance3D

## JUG-109 (rendimiento): dibujo de todos los escombros quietos en un solo MultiMesh de cajas (antes,
## una malla y una llamada de dibujo por escombro). La colisión sigue en cada StaticBody3D de escombro
## (StructureService); aquí solo el aspecto: una caja por rectángulo, con su color.
## Como mucho MAX_BOXES. JUG-110: no se pisa una caja en uso (quedaría una colisión sin dibujo, una
## «pared invisible»): StructureService retira los escombros más viejos antes de que falten huecos.

const MAX_BOXES: int = 8000
const STRIDE: int = 16

var _buffer := PackedFloat32Array()
## Dueño de cada caja (para no ocultar una caja ya reutilizada por otro escombro).
var _owner := PackedInt32Array()
var _next: int = 0
var _count: int = 0
var _dirty: bool = false
var _live: int = 0


func _ready() -> void:
	name = "RubbleField"
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 1.0
	box.material = material
	multimesh.mesh = box
	multimesh.instance_count = MAX_BOXES
	multimesh.visible_instance_count = 0
	layers |= CraterService.SCORCH_LAYER
	_buffer.resize(MAX_BOXES * STRIDE)
	_owner.resize(MAX_BOXES)
	_owner.fill(-1)


## Caja de `size` en `transform` (mundo) del escombro `owner_id`. Devuelve su índice.
func add_box(transform: Transform3D, size: Vector3, color: Color, owner_id: int) -> int:
	var k := _next
	for step in MAX_BOXES:
		if _owner[k] == -1:
			break
		k = (k + 1) % MAX_BOXES
	if _owner[k] != -1:
		return -1
	_next = (k + 1) % MAX_BOXES
	_count = maxi(_count, k + 1)
	_live += 1
	_owner[k] = owner_id
	var basis := transform.basis * Basis.from_scale(size)
	var origin := transform.origin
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
	_buffer[base + 12] = color.r
	_buffer[base + 13] = color.g
	_buffer[base + 14] = color.b
	_buffer[base + 15] = 1.0
	_dirty = true
	return k


## Oculta las cajas `indices` si siguen siendo del escombro `owner_id`.
func remove_boxes(indices: PackedInt32Array, owner_id: int) -> void:
	for k in indices:
		if k < 0 or _owner[k] != owner_id:
			continue
		_owner[k] = -1
		_live -= 1
		for f in 12:
			_buffer[k * STRIDE + f] = 0.0
		_dirty = true


func box_count() -> int:
	return _live


func free_slots() -> int:
	return MAX_BOXES - _live


func _process(_delta: float) -> void:
	if _dirty and multimesh != null:
		multimesh.visible_instance_count = _count
		RenderingServer.multimesh_set_buffer(multimesh.get_rid(), _buffer)
		_dirty = false
