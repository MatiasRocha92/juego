class_name SplinterField
extends MultiMeshInstance3D

## JUG-168 (D365): astillas y pedazos de las vallas y portones que rompe una explosión (solo
## presentación, como los terrones de EjectaClods). Cada pedazo es una caja con su tamaño (un trozo de
## tabla, de poste, de travesaño, de chapa o un ladrillo): vuela con gravedad girando, choca con lo
## sólido (SolidField; sin él, con `ground_height`), rebota hasta MAX_BOUNCES veces, se para, queda
## REST_SECONDS en el suelo y se achica hundiéndose en SINK_SECONDS. No tiene colisión ni hace daño (la
## metralla ya la resuelve ExplosionService) y no cambia la navegación. Todo en un MultiMesh (un búfer
## por cuadro); pasado MAX_SPLINTERS, los nuevos no salen.

const MAX_SPLINTERS: int = 2400
const GRAVITY: float = 9.8
const AIR_DRAG: float = 0.25
const REST_SECONDS: float = 5.0
const SINK_SECONDS: float = 1.5
const MAX_FLIGHT_SECONDS: float = 8.0
const MAX_BOUNCES: int = 3
const BOUNCE: float = 0.35
## Por debajo de esta velocidad (m/s) tras un golpe se queda quieto.
const REST_SPEED: float = 1.2
## Floats por instancia en el búfer: transformación 3×4 y color.
const STRIDE: int = 16

var solids: SolidField
## Sin `solids`: el suelo en y = ground_height(punto).
var ground_height: Callable = func(_point: Vector3) -> float: return 0.0
var _position := PackedVector3Array()
var _velocity := PackedVector3Array()
var _spin := PackedVector3Array()
var _basis: Array[Basis] = []
var _size := PackedVector3Array()
var _color := PackedColorArray()
var _bounces := PackedByteArray()
## 0: vuela; 1: parado.
var _resting := PackedByteArray()
var _age := PackedFloat32Array()
var _buffer := PackedFloat32Array()
## Total lanzado (pruebas).
var spawned_total: int = 0
## JUG-330: el mismo cálculo en C++ (native/src/debris_sims.cpp), solo con `solids`; null: el de este guion.
var _sim: RefCounted


func _init() -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE
	var material := StandardMaterial3D.new()
	material.roughness = 0.95
	material.vertex_color_use_as_albedo = true
	# Los colores vienen de los materiales (sRGB), como se ven en la valla entera.
	material.vertex_color_is_srgb = true
	mesh.material = material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = MAX_SPLINTERS
	mm.visible_instance_count = 0
	multimesh = mm


## Un pedazo de `size` (m) en `transform` (mundo), lanzado a `velocity`.
func add(transform: Transform3D, size: Vector3, velocity: Vector3, color: Color) -> bool:
	if count() >= MAX_SPLINTERS:
		return false
	var spin := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized() * randf_range(3.0, 14.0)
	if _sim == null and solids != null and _position.is_empty():
		_sim = NativeCode.make(&"SplinterSim")
		if _sim != null:
			_sim.call(&"setup", multimesh)
	if _sim != null:
		_sim.call(&"add", transform, size, velocity, spin, color)
		spawned_total += 1
		return true
	_position.append(transform.origin)
	_velocity.append(velocity)
	_spin.append(spin)
	_basis.append(transform.basis.orthonormalized())
	_size.append(size)
	_color.append(color)
	_bounces.append(0)
	_resting.append(0)
	_age.append(0.0)
	spawned_total += 1
	return true


## Rompe en pedazos cada malla de caja bajo `node` (postes, tablas, travesaños, chapas, un muro): cada
## una se corta a lo largo de su lado mayor en trozos de `piece_length` m como mucho (y en ladrillos si
## es gruesa). Los pedazos salen alejándose de `point` a `speed` m/s (con dispersión). Como mucho
## `max_pieces` (los trozos se alargan para no pasarse). Devuelve cuántos salieron.
func shatter_meshes(node: Node3D, point: Vector3, speed: float, piece_length: float = 0.35, max_pieces: int = 90) -> int:
	var boxes: Array[Dictionary] = []
	var volume := 0.0
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := child as MeshInstance3D
		if not mesh_node.is_visible_in_tree() or not (mesh_node.mesh is BoxMesh):
			continue
		var size := (mesh_node.mesh as BoxMesh).size
		boxes.append({"transform": mesh_node.global_transform, "size": size, "color": _color_of(mesh_node)})
		volume += size.x * size.y * size.z
	if boxes.is_empty():
		return 0
	var length := piece_length
	while _count_pieces(boxes, length) > max_pieces:
		length *= 1.15
	var made := 0
	for box in boxes:
		var t: Transform3D = box["transform"]
		var size: Vector3 = box["size"]
		var counts := _split(size, length)
		var piece := size / Vector3(counts)
		for x in counts.x:
			for y in counts.y:
				for z in counts.z:
					var local := -size * 0.5 + Vector3((x + 0.5) * piece.x, (y + 0.5) * piece.y, (z + 0.5) * piece.z)
					var center := t * local
					var away := center - point
					away = away.normalized() if away.length() > 0.01 else Vector3.UP
					var velocity := (away + Vector3.UP * randf_range(0.2, 0.9) + Vector3(randf_range(-1, 1), randf_range(-0.3, 0.6), randf_range(-1, 1)) * 0.45).normalized() \
						* speed * randf_range(0.5, 1.15)
					# Trozo algo irregular: no todos del mismo largo.
					var jitter := Vector3(randf_range(0.75, 1.0), randf_range(0.75, 1.0), randf_range(0.75, 1.0))
					if add(Transform3D(t.basis, center), piece * jitter * t.basis.get_scale(), velocity, (box["color"] as Color).darkened(randf_range(0.0, 0.25))):
						made += 1
	return made


static func _split(size: Vector3, length: float) -> Vector3i:
	return Vector3i(maxi(1, ceili(size.x / length - 0.05)), maxi(1, ceili(size.y / length - 0.05)), maxi(1, ceili(size.z / length - 0.05)))


static func _count_pieces(boxes: Array[Dictionary], length: float) -> int:
	var total := 0
	for box in boxes:
		var counts := _split(box["size"], length)
		total += counts.x * counts.y * counts.z
	return total


static func _color_of(mesh_node: MeshInstance3D) -> Color:
	var material := mesh_node.material_override
	if material == null and mesh_node.mesh != null:
		material = mesh_node.mesh.surface_get_material(0)
	return HouseSurfaces.color_of(material, Color(0.45, 0.35, 0.25))


func count() -> int:
	if _sim != null:
		return _sim.call(&"count")
	return _position.size()


func flying_count() -> int:
	if _sim != null:
		return _sim.call(&"flying_count")
	var flying := 0
	for r in _resting:
		flying += 1 - r
	return flying


func _process(delta: float) -> void:
	global_transform = Transform3D.IDENTITY
	if _sim != null:
		_sim.call(&"step", delta, NativeCode.space_of(solids), solids.collision_mask if solids != null else 0)
		return
	if _position.is_empty():
		multimesh.visible_instance_count = 0
		return
	var i := 0
	while i < _position.size():
		_age[i] += delta
		if _resting[i] == 1:
			if _age[i] > REST_SECONDS + SINK_SECONDS:
				_remove(i)
				continue
			i += 1
			continue
		if _age[i] > MAX_FLIGHT_SECONDS:
			_remove(i)
			continue
		var v := _velocity[i]
		v.y -= GRAVITY * delta
		v *= 1.0 - AIR_DRAG * delta
		var move := v * delta
		var target := _position[i] + move
		var normal := Vector3.ZERO
		if solids != null:
			target = solids.fly(_position[i], move)
			normal = solids.hit_normal
		else:
			var floor_y := float(ground_height.call(target))
			if target.y <= floor_y:
				target.y = floor_y
				normal = Vector3.UP
		if normal != Vector3.ZERO:
			v = v.bounce(normal) * BOUNCE
			_bounces[i] += 1
			if v.length() < REST_SPEED or _bounces[i] >= MAX_BOUNCES:
				_resting[i] = 1
				_age[i] = 0.0
				v = Vector3.ZERO
				# Queda acostado: el lado más largo, horizontal.
				_basis[i] = _lie_flat(_basis[i], _size[i])
		if _resting[i] == 0:
			var spin := _spin[i]
			_basis[i] = Basis(spin.normalized(), spin.length() * delta) * _basis[i]
		_position[i] = target
		_velocity[i] = v
		i += 1
	_upload()


## Gira el pedazo para que quede acostado (su lado más corto, vertical), conservando hacia dónde apunta.
static func _lie_flat(basis: Basis, size: Vector3) -> Basis:
	var axes := [basis.x, basis.y, basis.z]
	var shortest := 0
	for k in 3:
		if size[k] < size[shortest]:
			shortest = k
	var up: Vector3 = axes[shortest]
	if up.y < 0.0:
		up = -up
	var rotation := Quaternion(up.normalized(), Vector3.UP)
	return Basis(rotation) * basis


func _remove(i: int) -> void:
	var last := _position.size() - 1
	_position[i] = _position[last]
	_velocity[i] = _velocity[last]
	_spin[i] = _spin[last]
	_basis[i] = _basis[last]
	_size[i] = _size[last]
	_color[i] = _color[last]
	_bounces[i] = _bounces[last]
	_resting[i] = _resting[last]
	_age[i] = _age[last]
	_position.resize(last)
	_velocity.resize(last)
	_spin.resize(last)
	_basis.resize(last)
	_size.resize(last)
	_color.resize(last)
	_bounces.resize(last)
	_resting.resize(last)
	_age.resize(last)


func _upload() -> void:
	var n := _position.size()
	if _buffer.size() != MAX_SPLINTERS * STRIDE:
		_buffer.resize(MAX_SPLINTERS * STRIDE)
	for i in n:
		var scale := 1.0
		var lift := 0.0
		if _resting[i] == 1:
			var sink := clampf((_age[i] - REST_SECONDS) / SINK_SECONDS, 0.0, 1.0)
			scale = 1.0 - sink * 0.85
			lift = -sink * 0.05
		var size := _size[i] * scale
		var b := _basis[i] * Basis.from_scale(size)
		var o := _position[i] + Vector3.UP * (minf(minf(size.x, size.y), size.z) * 0.5 * float(_resting[i]) + lift)
		var k := i * STRIDE
		_buffer[k] = b.x.x
		_buffer[k + 1] = b.y.x
		_buffer[k + 2] = b.z.x
		_buffer[k + 3] = o.x
		_buffer[k + 4] = b.x.y
		_buffer[k + 5] = b.y.y
		_buffer[k + 6] = b.z.y
		_buffer[k + 7] = o.y
		_buffer[k + 8] = b.x.z
		_buffer[k + 9] = b.y.z
		_buffer[k + 10] = b.z.z
		_buffer[k + 11] = o.z
		var c := _color[i]
		_buffer[k + 12] = c.r
		_buffer[k + 13] = c.g
		_buffer[k + 14] = c.b
		_buffer[k + 15] = c.a
	multimesh.buffer = _buffer
	multimesh.visible_instance_count = n
