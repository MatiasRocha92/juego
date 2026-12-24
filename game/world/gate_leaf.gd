class_name GateLeaf
extends Node3D

## JUG-165 (D362): hoja de portón. El nodo está en la bisagra; la hoja (un AnimatableBody3D con colisión y
## dibujo de valla) sale hacia +x y gira alrededor del eje vertical de la bisagra (`swing`).
## - En el creador solo se dibuja, con el giro guardado (params «open»).
## - En la partida, si está cerrada, una zona a los dos lados mira quién llega: el primer cuerpo que se mueve
##   (soldado, vehículo, cuerpo que cae) la abre OPEN_DEGREES hacia el lado contrario, en SWING_SECONDS
##   de física, y queda abierta. La colisión gira con la hoja: nunca se pasa a través de ella.
## La navegación no la ve (cuelga fuera de la región, como las puertas de las casas): el camino pasa por
## el hueco y quien llega la abre.

signal opened(by: Node3D)

const OPEN_DEGREES: float = 90.0
const SWING_SECONDS: float = 0.7
## Hasta dónde mira a cada lado de la hoja cerrada (m) y cuánto se pasa de sus puntas.
const SENSE_DEPTH: float = 1.4
const SENSE_MARGIN: float = 0.3
const SENSE_HEIGHT: float = 2.0

var length: float = 1.5
var swing: Node3D
var body: AnimatableBody3D
var is_open: bool = false
var _sense: Area3D


func setup(definition: MapObjectCatalog.Definition, open_degrees: float, gameplay: bool) -> void:
	length = definition.size.x
	swing = Node3D.new()
	swing.name = "Swing"
	add_child(swing)
	body = AnimatableBody3D.new()
	body.name = "Leaf"
	# Sin sincronía: la hoja sigue al giro del padre (Swing) en el mismo paso.
	body.sync_to_physics = false
	body.position = Vector3(length * 0.5, 0, 0)
	swing.add_child(body)
	MapObjectBuilder._build_fence(body, definition)
	swing.rotation_degrees.y = open_degrees
	is_open = not is_zero_approx(open_degrees)
	if gameplay and not is_open:
		_sense = Area3D.new()
		_sense.name = "Sense"
		_sense.monitorable = false
		_sense.collision_layer = 0
		_sense.collision_mask = 0xFFFFFFFF
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(length + 2.0 * SENSE_MARGIN, SENSE_HEIGHT, 2.0 * SENSE_DEPTH)
		shape.shape = box
		shape.position = Vector3(length * 0.5, SENSE_HEIGHT * 0.5, 0)
		_sense.add_child(shape)
		add_child(_sense)
		_sense.body_entered.connect(_on_body_entered)


## Giro actual de la hoja (grados; 0: cerrada).
func angle() -> float:
	return swing.rotation_degrees.y


## Abre la hoja hacia el lado contrario a `from` (global). Una vez.
func open_from(from: Vector3, by: Node3D = null) -> void:
	if is_open or body == null or not is_instance_valid(body):
		return
	is_open = true
	if _sense != null:
		_sense.set_deferred("monitoring", false)
	# La hoja cerrada va por +x; girar −90° la lleva hacia +z local.
	var target := -OPEN_DEGREES if to_local(from).z < 0.0 else OPEN_DEGREES
	var tween := create_tween()
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(swing, "rotation_degrees:y", target, SWING_SECONDS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	opened.emit(by)


## JUG-167: la hoja se rompió o salió despedida (FieldProps): deja de mirar quién llega.
func break_off() -> void:
	is_open = true
	body = null
	if _sense != null and is_instance_valid(_sense):
		_sense.set_deferred("monitoring", false)


func _on_body_entered(other: Node3D) -> void:
	if other is CharacterBody3D or other is RigidBody3D or other is PhysicalBone3D:
		open_from(other.global_position, other)
