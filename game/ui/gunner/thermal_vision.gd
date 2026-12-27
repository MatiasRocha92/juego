class_name ThermalVision
extends Node

## JUG-299 (D580): cámara térmica. Mientras está prendida, las mallas de los soldados y de los vehículos usan un
## material de calor (thermal_heat.gdshader) y la pantalla del artillero lo pasa a gris. Al apagarla vuelve cada una a su
## material. Solo dibujo: nada de esto llega a la simulación. Usa pocos materiales, uno por nivel de calor.

const HEAT: Shader = preload("res://game/ui/gunner/thermal_heat.gdshader")
const LEVELS: int = 16
const EXPOSURE: float = 0.5
const SCAN_SECONDS: float = 0.5
## Cuerpos que se revisan por cuadro (recorrer las mallas de todos juntos daría un tirón).
const BODIES_PER_FRAME: int = 2
const SOLDIER_HEAT: float = 0.94
const BODY_COLD: float = 0.42
## Un muerto se enfría en este tiempo (s de juego; en la vida real son horas).
const BODY_COOLING: float = 90.0
const HULL_HEAT: float = 0.80
const RUNNING_GEAR_HEAT: float = 0.68
## JUG-300: el motor se nota desde el escape: radio (m) y cuánto suma parado y a toda marcha.
const ENGINE_RADIUS: float = 2.1
const ENGINE_IDLE: float = 0.16
const ENGINE_FULL: float = 0.32
const ENGINE_OFF_HEAT: float = 0.45
const WRECK_COOLING: float = 180.0
## El caño tarda en enfriarse después de tirar (s).
const BARREL_COOLING: float = 25.0

## () -> Array[Soldier] y () -> Array[TrackedVehicle].
var soldiers: Callable
var vehicles: Callable
var active: bool = false
var _materials: Array[ShaderMaterial] = []
## Malla → [material propio, capa propia, nivel puesto].
var _saved: Dictionary[GeometryInstance3D, Array] = {}
var _cold_since: Dictionary[Node3D, float] = {}
var _clock: float = 0.0
var _next_scan: float = 0.0
var _queue: Array[Node3D] = []


func _init() -> void:
	name = "ThermalVision"
	for i in LEVELS:
		var material := ShaderMaterial.new()
		material.shader = HEAT
		material.set_shader_parameter("heat", float(i + 1) / LEVELS)
		material.set_shader_parameter("gain", 1.0 / EXPOSURE)
		_materials.append(material)


func set_active(on: bool) -> void:
	if active == on:
		return
	active = on
	set_process(on)
	if on:
		_next_scan = 0.0
		_fill_queue()
		_scan(_queue.size())
	else:
		_restore()


func _exit_tree() -> void:
	set_active(false)


func sample_material() -> ShaderMaterial:
	return _materials[-1]


func painted_count() -> int:
	return _saved.size()


func _process(delta: float) -> void:
	if not active:
		return
	_clock += delta
	_next_scan -= delta
	if _queue.is_empty() and _next_scan <= 0.0:
		_next_scan = SCAN_SECONDS
		_fill_queue()
	_scan(BODIES_PER_FRAME)


func _fill_queue() -> void:
	_queue.clear()
	_queue.append_array(vehicles.call())
	_queue.append_array(soldiers.call())


func _scan(count: int) -> void:
	for i in mini(count, _queue.size()):
		var body: Variant = _queue.pop_back()
		if not is_instance_valid(body):
			continue
		if body is Soldier:
			var soldier := body as Soldier
			if soldier.is_visible_in_tree():
				_paint(soldier, _soldier_meshes, func(_g: GeometryInstance3D) -> float: return soldier_heat(soldier))
		else:
			var v := body as TrackedVehicle
			_warm_engine(v, _paint(v, _vehicle_meshes, func(g: GeometryInstance3D) -> float: return vehicle_heat(v, g)))


## El capó del motor, más claro que el resto del casco.
func _warm_engine(v: TrackedVehicle, meshes: Array) -> void:
	if not v.rig.has_exhaust:
		return
	var gain := engine_gain(v)
	var at := v.global_transform * v.rig.exhaust_point
	for g: GeometryInstance3D in meshes:
		if not g is MultiMeshInstance3D and not (v.turret_node != null and (g == v.turret_node or v.turret_node.is_ancestor_of(g))):
			var local := g.global_transform.affine_inverse() * at
			g.set_instance_shader_parameter("hot_point", Vector4(local.x, local.y, local.z, ENGINE_RADIUS))
			g.set_instance_shader_parameter("hot_gain", gain)


static func engine_gain(v: TrackedVehicle) -> float:
	var running := v.crew == null or not v.crew.manned or v.crew.count() > 0
	if not running or v.damage_model != null and v.damage_model.is_destroyed():
		return 0.0
	return lerpf(ENGINE_IDLE, ENGINE_FULL, clampf(absf(v.forward_speed()) / 9.0, 0.0, 1.0))


func _paint(body: Node3D, find: Callable, heat_of: Callable) -> Array:
	var meshes: Array = find.call(body)
	for g: GeometryInstance3D in meshes:
		var level := clampi(roundi(float(heat_of.call(g)) * LEVELS) - 1, 0, LEVELS - 1)
		if not _saved.has(g):
			_saved[g] = [g.material_override, g.material_overlay, -1]
			g.material_overlay = null
		if int(_saved[g][2]) != level:
			_saved[g][2] = level
			g.material_override = _materials[level]
	return meshes


func soldier_heat(soldier: Soldier) -> float:
	if not soldier.is_dead():
		return SOLDIER_HEAT
	return lerpf(SOLDIER_HEAT, BODY_COLD, clampf(_cooling(soldier) / BODY_COOLING, 0.0, 1.0))


func vehicle_heat(v: TrackedVehicle, g: GeometryInstance3D) -> float:
	var damage := v.damage_model
	if damage != null and damage.is_burning():
		_cold_since.erase(v)
		return 1.0
	if damage != null and damage.is_destroyed():
		return lerpf(0.9, BODY_COLD, clampf(_cooling(v) / WRECK_COOLING, 0.0, 1.0))
	var running := v.crew == null or not v.crew.manned or v.crew.count() > 0
	var level := HULL_HEAT if running else ENGINE_OFF_HEAT
	if g is MultiMeshInstance3D or v.wheel_nodes().any(func(wheel: Node3D) -> bool: return wheel == g or wheel.is_ancestor_of(g)):
		level = level * RUNNING_GEAR_HEAT / HULL_HEAT + 0.3 * clampf(absf(v.forward_speed()) / 9.0, 0.0, 1.0)
	elif v.gun != null and v.gun_node != null and (v.gun_node == g or v.gun_node.is_ancestor_of(g)):
		level += 0.3 * clampf(1.0 - v.gun.seconds_since_shot / BARREL_COOLING, 0.0, 1.0)
	return level


func _cooling(body: Node3D) -> float:
	if not _cold_since.has(body):
		_cold_since[body] = _clock
	return _clock - _cold_since[body]


static func _soldier_meshes(soldier: Node3D) -> Array:
	return soldier.find_children("*", "MeshInstance3D", true, false).filter(func(node: Node) -> bool:
		return (node as MeshInstance3D).layers & WoundVisual.BODY_RENDER_LAYER != 0)


static func _vehicle_meshes(v: Node3D) -> Array:
	return v.find_children("*", "GeometryInstance3D", true, false).filter(func(node: Node) -> bool:
		return VehicleDamageEffects.is_body_part(node as GeometryInstance3D, v))


func _restore() -> void:
	for g: Variant in _saved:
		if is_instance_valid(g):
			g.material_override = _saved[g][0]
			# Si mientras tanto se quemó o se embarró, queda la capa nueva.
			if g.material_overlay == null:
				g.material_overlay = _saved[g][1]
	_saved.clear()
	_queue.clear()
