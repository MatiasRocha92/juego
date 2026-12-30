class_name EjectaClods
extends MultiMeshInstance3D

## JUG-132 (D326): terrones y piedras grandes que lanza una explosión (solo presentación). Vuelan con
## gravedad girando, chocan con el terreno y las casas (SolidField), y al primer golpe levantan una
## bocanada de polvo (`impact_sink`, el humo volumétrico); rebotan una vez, se paran, quedan un rato y se
## hunden en el suelo (ya son parte de la tierra removida).

const MAX_CLODS: int = 96
const GRAVITY: float = 9.8
const REST_SECONDS: float = 6.0
const SINK_SECONDS: float = 2.0
## Si en este tiempo no se paró (cayó fuera de lo sólido cargado), se quita.
const MAX_FLIGHT_SECONDS: float = 6.0

var solids: SolidField
## Bocanada al caer: (punto, tamaño del terrón en m). Vacío: sin bocanada (sin GPU).
var impact_sink: Callable
## JUG-273: pedazos de barro: (punto, velocidad, tamaño, color) -> bool; se pegan donde caen (MudSplats) y desaparecen de acá.
var mud_sink: Callable
## JUG-319: terrón que se paró: (punto, tamaño, color) -> bool; true: otro se queda con él (TrenchLitter, si cayó en una trinchera).
var rest_sink: Callable
var _position := PackedVector3Array()
var _velocity := PackedVector3Array()
var _spin := PackedVector3Array()
var _basis: Array[Basis] = []
var _size := PackedFloat32Array()
var _color := PackedColorArray()
## 0: vuela; 1: ya golpeó una vez (rebota); 2: parado.
var _state := PackedByteArray()
var _rest_age := PackedFloat32Array()
## JUG-330: el mismo cálculo en C++ (native/src/debris_sims.cpp); null: el de este guion.
var _sim: RefCounted = NativeCode.make(&"ClodSim")


func _init() -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 0.8
	mesh.radial_segments = 6
	mesh.rings = 3
	var material := StandardMaterial3D.new()
	material.roughness = 1.0
	material.vertex_color_use_as_albedo = true
	mesh.material = material
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = MAX_CLODS
	mm.visible_instance_count = 0
	multimesh = mm
	if _sim != null:
		_sim.call(&"setup", mm)


func add(at: Vector3, velocity: Vector3, size: float, color: Color, rng: RandomNumberGenerator) -> void:
	if count() >= MAX_CLODS:
		return
	var spin := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized() * rng.randf_range(4.0, 12.0)
	# Forma irregular: escala distinta en cada eje.
	var shape := Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, 0.0)).scaled(
		Vector3(rng.randf_range(0.7, 1.3), rng.randf_range(0.6, 1.0), rng.randf_range(0.7, 1.3)))
	if _sim != null:
		_sim.call(&"add", at, velocity, spin, shape, size, color)
		return
	_position.append(at)
	_velocity.append(velocity)
	_spin.append(spin)
	_basis.append(shape)
	_size.append(size)
	_color.append(color)
	_state.append(0)
	_rest_age.append(0.0)


## JUG-273: pedazos de barro mojado (malla abollada y con brillo) en vez de terrones secos.
func make_muddy() -> void:
	multimesh.mesh = MudSplats.lump_mesh()


func count() -> int:
	if _sim != null:
		return _sim.call(&"count")
	return _position.size()


func _process(delta: float) -> void:
	global_transform = Transform3D.IDENTITY
	if _sim != null:
		_sim.call(&"step", delta, NativeCode.space_of(solids), solids.collision_mask if solids != null else 0, impact_sink, mud_sink, rest_sink)
		return
	var i := 0
	while i < _position.size():
		var step := delta
		if _state[i] == 2:
			_rest_age[i] += step
			if _rest_age[i] > REST_SECONDS + SINK_SECONDS:
				_remove(i)
				continue
			i += 1
			continue
		_rest_age[i] += step
		if _rest_age[i] > MAX_FLIGHT_SECONDS:
			_remove(i)
			continue
		var v := _velocity[i]
		v.y -= GRAVITY * step
		var move := v * step
		var target := _position[i] + move
		if solids != null:
			target = solids.fly(_position[i], move)
			var normal := solids.hit_normal
			if normal != Vector3.ZERO:
				if mud_sink.is_valid() and mud_sink.call(target, v, _size[i], _color[i]) and normal.y > 0.5:
					_remove(i)
					continue
				if _state[i] == 0 and impact_sink.is_valid():
					impact_sink.call(target, _size[i] * clampf(v.length() / 12.0, 0.4, 1.5))
				v = v.bounce(normal) * 0.3
				_state[i] = 1
				if v.length() < 1.5 and normal.y > 0.5 and rest_sink.is_valid() and rest_sink.call(target, _size[i], _color[i]):
					_remove(i)
					continue
				if v.length() < 1.5:
					_state[i] = 2
					_rest_age[i] = 0.0
					v = Vector3.ZERO
		if _state[i] != 2:
			var spin := _spin[i]
			_basis[i] = Basis(spin.normalized(), spin.length() * step) * _basis[i]
		_position[i] = target
		_velocity[i] = v
		i += 1
	_upload()


func _remove(i: int) -> void:
	var last := _position.size() - 1
	_position[i] = _position[last]
	_velocity[i] = _velocity[last]
	_spin[i] = _spin[last]
	_basis[i] = _basis[last]
	_size[i] = _size[last]
	_color[i] = _color[last]
	_state[i] = _state[last]
	_rest_age[i] = _rest_age[last]
	_position.resize(last)
	_velocity.resize(last)
	_spin.resize(last)
	_basis.resize(last)
	_size.resize(last)
	_color.resize(last)
	_state.resize(last)
	_rest_age.resize(last)


func _upload() -> void:
	var n := _position.size()
	multimesh.visible_instance_count = n
	for i in n:
		var sink := 0.0
		if _state[i] == 2:
			sink = clampf((_rest_age[i] - REST_SECONDS) / SINK_SECONDS, 0.0, 1.0) * _size[i] * 0.7
		multimesh.set_instance_transform(i, Transform3D(_basis[i].scaled(Vector3.ONE * _size[i]),
			_position[i] + Vector3.UP * (_size[i] * 0.3 - sink)))
		multimesh.set_instance_color(i, _color[i])
