class_name DragRelation
extends RefCounted

## Arrastre de un herido por el asa del chaleco (D103; doc 09 §«Arrastre desde el chaleco») o,
## JUG-052 (D236), por las piernas: según hacia dónde tiene la cabeza y hacia dónde hay que ir
## (`choose_anchor`), para no doblarle el cuerpo por encima de las piernas.
## Relación temporal entre IDs, no un contenedor: el herido sigue en el mundo con su ID, su
## salud y su posición real. Mientras dura, esto es lo único que escribe su posición y su
## orientación (su Locomotion está parada desde que cayó). El herido sigue el rastro del
## rescatista DRAG_DISTANCE m por detrás, con la cabeza hacia él. Cada paso se barre contra
## el mundo con una esfera: solo avanza la fracción segura, así que nunca atraviesa una
## pared. Si se queda más de MAX_SLACK atrás, «el herido no pasa». La colisión con soldados
## del herido ya está apagada (D100); la del mundo la da el barrido y no se toca ninguna
## máscara.

const GRIP_ANCHOR_ID: String = "chaleco"
## JUG-052: agarrado de los tobillos, con los pies por delante.
const LEGS_ANCHOR_ID: String = "piernas"
## Del rescatista al centro del herido, siguiendo el rastro (cerca del contacto de 1,2 m).
const DRAG_DISTANCE: float = 1.0
## JUG-052: lo mismo por las piernas: los tobillos quedan a LEGS_HANDLE_OFFSET de la cadera.
const LEGS_DRAG_DISTANCE: float = 1.4
## Más atrás que esto (en línea recta, más allá de DRAG_DISTANCE), el agarre se pierde. Por las
## piernas, el límite es el mismo (DRAG_DISTANCE + MAX_SLACK): la holgura es menor.
const MAX_SLACK: float = 0.6
## JUG-052: por el chaleco si hay que ir hacia la cabeza o de costado (el coseno entre la cabeza y
## el camino, al menos esto); si el camino va hacia los pies, por las piernas: tirando del chaleco
## hacia atrás, el tronco pasaba por encima de las piernas.
const VEST_MIN_DOT: float = -0.3
const SWEEP_RADIUS: float = 0.3
const SWEEP_HEIGHT: float = 0.35
## Del centro del herido al asa, hacia el rescatista, y su altura (presentación).
const HANDLE_OFFSET: float = 0.45
const HANDLE_HEIGHT: float = 0.3
## JUG-052: de la cadera a los tobillos, hacia el rescatista, y su altura (presentación).
const LEGS_HANDLE_OFFSET: float = 0.9
const LEGS_HANDLE_HEIGHT: float = 0.15
const TRAIL_MIN_STEP: float = 0.05
const WORLD_MASK: int = 1
const BLOCKED: String = "el herido no pasa"

var rescuer_id: String = ""
var casualty_id: String = ""
var grip_anchor_id: String = GRIP_ANCHOR_ID
## Del rescatista al centro del herido por el rastro: DRAG_DISTANCE o LEGS_DRAG_DISTANCE.
var distance: float = DRAG_DISTANCE
var last_valid_position: Vector3 = Vector3.ZERO
## Metros que ha recorrido el herido (pruebas y medidas).
var moved_distance: float = 0.0
var _trail: PackedVector3Array = PackedVector3Array()
var _shape := SphereShape3D.new()


func start(rescuer: Soldier, victim: Soldier, anchor: String = GRIP_ANCHOR_ID) -> void:
	rescuer_id = rescuer.entity_id
	casualty_id = victim.entity_id
	grip_anchor_id = anchor
	distance = distance_for(anchor)
	last_valid_position = victim.global_position
	_trail = PackedVector3Array([victim.global_position, rescuer.global_position])
	_shape.radius = SWEEP_RADIUS
	_face(victim, rescuer.global_position - victim.global_position)


## JUG-052: por dónde agarrarlo para ir hacia `direction` (desde el herido): por el chaleco si va
## hacia la cabeza o de costado; por las piernas si va hacia los pies.
static func choose_anchor(victim: Soldier, direction: Vector3) -> String:
	var flat := GroundMath.flat(direction)
	if flat.length() < 0.01:
		return GRIP_ANCHOR_ID
	return GRIP_ANCHOR_ID if victim.lying_head.dot(flat.normalized()) >= VEST_MIN_DOT else LEGS_ANCHOR_ID


static func distance_for(anchor: String) -> float:
	return LEGS_DRAG_DISTANCE if anchor == LEGS_ANCHOR_ID else DRAG_DISTANCE


## «por el chaleco» o «por las piernas» (registro y ficha).
static func anchor_text(anchor: String) -> String:
	return "por las piernas" if anchor == LEGS_ANCHOR_ID else "por el chaleco"


func by_legs() -> bool:
	return grip_anchor_id == LEGS_ANCHOR_ID


## Un paso: mueve al herido por el rastro hasta donde el barrido lo deja. "" o el motivo
## por el que el arrastre no puede seguir.
func step(space: PhysicsDirectSpaceState3D, rescuer: Soldier, victim: Soldier) -> String:
	var here := rescuer.global_position
	if GroundMath.flat_distance(here, _trail[_trail.size() - 1]) >= TRAIL_MIN_STEP:
		_trail.append(here)
	var target := _trail_point(distance, here)
	target.y = victim.global_position.y
	var motion := target - victim.global_position
	if motion.length() > 0.001:
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = _shape
		query.transform = Transform3D(Basis.IDENTITY, victim.global_position + Vector3.UP * SWEEP_HEIGHT)
		query.motion = motion
		query.collision_mask = WORLD_MASK
		var fractions := space.cast_motion(query)
		var safe: float = fractions[0] if fractions.size() > 0 else 0.0
		var moved := motion * safe
		victim.global_position += moved
		moved_distance += moved.length()
		last_valid_position = victim.global_position
	var toward := rescuer.global_position - victim.global_position
	if GroundMath.flat(toward).length() > 0.05:
		_face(victim, toward)
	if GroundMath.flat_distance(victim.global_position, here) > DRAG_DISTANCE + MAX_SLACK:
		return BLOCKED
	return ""


## Punto del asa del chaleco, en la espalda del herido, hacia el rescatista; por las piernas, los
## tobillos.
func handle_point(rescuer: Soldier, victim: Soldier) -> Vector3:
	var toward := GroundMath.flat(rescuer.global_position - victim.global_position)
	var reach := LEGS_HANDLE_OFFSET if by_legs() else HANDLE_OFFSET
	var offset := toward.normalized() * reach if toward.length() > 0.01 else Vector3.ZERO
	return victim.global_position + offset + Vector3.UP * (LEGS_HANDLE_HEIGHT if by_legs() else HANDLE_HEIGHT)


## Lo orienta según el agarre: con la cabeza hacia el rescatista (chaleco) o los pies (piernas),
## y anota hacia dónde queda la cabeza (`Soldier.lying_head`).
func _face(victim: Soldier, toward: Vector3) -> void:
	var head := GroundMath.flat(toward).normalized() * (-1.0 if by_legs() else 1.0)
	victim.face(head)
	victim.lying_head = head


## Punto del rastro a `back` m de `head` (donde está el rescatista), medidos a lo largo del
## rastro; el primero si es más corto. Recorta lo que ya quedó atrás.
## JUG-051: se mide desde `head`, no desde el último punto guardado: guardado cada
## TRAIL_MIN_STEP, el herido avanzaba a saltos de 5 cm y quieto entre medio (161 de 213 pasos).
func _trail_point(back: float, head: Vector3) -> Vector3:
	var points := _trail.duplicate()
	points.append(head)
	var remaining := back
	for i in range(points.size() - 1, 0, -1):
		var segment := points[i] - points[i - 1]
		var length := segment.length()
		if length >= remaining and length > 0.0:
			var point := points[i] - segment * (remaining / length)
			if i > 1:
				_trail = _trail.slice(i - 1)
			return point
		remaining -= length
	return points[0]
