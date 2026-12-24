class_name MovingFire
extends Node

## Fuego en marcha (D116, RTS-017). Uno por batalla. Tras cada barrido de percepción, a quien
## avanza con una orden de moverse (MOVE u OCCUPY_COVER_LINE, o TAKE_COVER del jugador) al
## paso, con fuego a discreción, le da el enemigo visible más cercano al que puede disparar
## y que está en el arco de delante de su marcha (FireControl.in_move_arc). FireControl le
## dispara caminando y lo deja al perderlo; entonces vuelve a trotar. No emite órdenes ni
## cambia la de moverse: la orden sigue y llega igual, más tarde.
## No dispara en marcha: quien esprinta (los saltos de un avance, D077: lo cubren los que
## quedan quietos), quien corre a cubrirse por su cuenta (AutonomousCover: parar a tirar lo
## deja más tiempo al descubierto), quien atiende o arrastra a un herido, se recupera o
## lleva el fusil a la espalda, ni quien está inmovilizado por la supresión.
## Solo usa su propia memoria (`is_visible`), como AutonomousFire. Es parte del fuego a
## discreción: si AutonomousFire está apagado, también esto.

const ALLOWED_KINDS: Array[String] = ["MOVE", "OCCUPY_COVER_LINE"]
const PLAYER_ONLY_KINDS: Array[String] = ["TAKE_COVER"]

## Apagado en las pruebas que necesitan que nadie dispare por su cuenta.
var enabled: bool = true
## Veces que alguien empezó a disparar en marcha (pruebas y medidas).
var engage_count: int = 0
var _dispatcher: CommandDispatcher
var _registry: EntityRegistry
var _autonomous_fire: AutonomousFire


func setup(dispatcher: CommandDispatcher, registry: EntityRegistry, perception: PerceptionService,
		autonomous_fire: AutonomousFire = null) -> void:
	_dispatcher = dispatcher
	_registry = registry
	_autonomous_fire = autonomous_fire
	perception.scanned.connect(_on_scanned)


## Si la marcha en curso de `soldier` admite disparar caminando (sin contar a quién).
func may_fire_on_move(soldier: Soldier) -> bool:
	if not AutonomousFire.may_fire_on_own(soldier) or not soldier.locomotion.is_moving \
			or soldier.locomotion.is_sprinting() or soldier.locomotion.face_backward \
			or soldier.fire_control.is_busy() or soldier.suppression.is_pinned() \
			or soldier.is_tending() or soldier.is_recovering() \
			or soldier.weapon_slung or soldier.is_readying_weapon():
		return false
	var kind := _dispatcher.order_kind(soldier.entity_id)
	if kind in ALLOWED_KINDS:
		return true
	return kind in PLAYER_ONLY_KINDS and _dispatcher.order_issuer(soldier.entity_id) == CommandInput.ISSUER_ID


func _on_scanned(observer: Soldier) -> void:
	var fire := observer.fire_control
	var active := enabled and (_autonomous_fire == null or _autonomous_fire.enabled)
	if not active or not may_fire_on_move(observer):
		if fire.is_firing_on_move():
			fire.stop_fire_on_move()
		return
	if fire.is_firing_on_move() and fire.move_target.is_capable():
		var current := observer.memory.get_record(fire.move_target.entity_id)
		if current != null and current.is_visible:
			return
	var best: Soldier = null
	var best_distance := INF
	for record in observer.memory.visible_records():
		var target := _registry.get_entity(record.entity_id) as Soldier
		if target == null or not target.is_capable() or not fire.in_move_arc(target):
			continue
		var distance := observer.global_position.distance_to(target.global_position)
		if distance >= best_distance or not fire.attack_blocker(target).is_empty():
			continue
		best = target
		best_distance = distance
	if best == null:
		if fire.is_firing_on_move():
			fire.stop_fire_on_move()
		return
	if fire.move_target != best:
		engage_count += 1
		_dispatcher.notify("[FUEGO] %s dispara en marcha a %s (%.0f m)" % [observer.entity_id, best.entity_id, best_distance])
	fire.fire_on_move(best)
