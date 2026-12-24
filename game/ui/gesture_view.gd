class_name GestureView
extends Node3D

## Gesto provisional de señalar (D094): mientras dura una señal, un brazo (caja fina) sale
## del hombro del emisor hacia la posición que señala. Solo lee SignalService y el registro;
## no crea ni cambia información. Geometría provisional hasta tener animaciones.

const ARM_SIZE: Vector3 = Vector3(0.14, 0.14, 0.9)
const ARM_COLOR: Color = Color(1.0, 0.85, 0.2)
## Bajo la cabeza del emisor, a la altura del hombro.
const SHOULDER_DROP: float = 0.25

var _signals: SignalService
var _registry: EntityRegistry
## entity_id → MeshInstance3D del brazo.
var _arms: Dictionary = {}


func setup(signals: SignalService, registry: EntityRegistry) -> void:
	_signals = signals
	_registry = registry


func _process(_delta: float) -> void:
	if _signals == null:
		return
	for entity_id: String in _signals.last_by_emitter:
		var emitter := _registry.get_entity(entity_id) as Soldier
		var active := emitter != null and emitter.is_capable() and _signals.is_gesturing(entity_id)
		var arm: MeshInstance3D = _arms.get(entity_id)
		if not active:
			if arm != null:
				arm.visible = false
			continue
		if arm == null:
			arm = _new_arm()
			_arms[entity_id] = arm
		var tactical_signal: TacticalSignal = _signals.last_by_emitter[entity_id]
		var shoulder := emitter.get_head_point() + Vector3.DOWN * SHOULDER_DROP
		var direction := GroundMath.flat(tactical_signal.position - shoulder).normalized()
		if direction.is_zero_approx():
			arm.visible = false
			continue
		arm.visible = true
		arm.global_position = shoulder + direction * ARM_SIZE.z * 0.5
		arm.look_at(arm.global_position + direction, Vector3.UP)


func _new_arm() -> MeshInstance3D:
	var arm := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = ARM_SIZE
	arm.mesh = box
	var material := StandardMaterial3D.new()
	material.albedo_color = ARM_COLOR
	arm.material_override = material
	add_child(arm)
	return arm
