class_name DamageService
extends Node

## Entrada única del daño de una batalla. Numera los eventos y rechaza los repetidos,
## de modo que ningún impacto se aplica dos veces.

signal damage_applied(event: DamageEvent)

var _registry: EntityRegistry
var _applied_ids: Dictionary = {}
var _last_number: int = 0


func setup(registry: EntityRegistry) -> void:
	_registry = registry


func new_event(source_id: String, target_id: String, impact_position: Vector3,
		damage_type: String, amount: float, tick: int) -> DamageEvent:
	_last_number += 1
	var event := DamageEvent.new()
	event.event_id = "DMG-%06d" % _last_number
	event.source_id = source_id
	event.target_id = target_id
	event.impact_position = impact_position
	event.damage_type = damage_type
	event.amount = amount
	event.tick = tick
	return event


## Devuelve si el evento se aplicó. Un evento repetido o sin objetivo válido no hace nada.
func apply(event: DamageEvent) -> bool:
	if _applied_ids.has(event.event_id):
		return false
	_applied_ids[event.event_id] = true
	var target := _registry.get_entity(event.target_id) as Soldier
	if target == null:
		return false
	event.effective_amount = target.health.apply_damage(event)
	damage_applied.emit(event)
	return true
