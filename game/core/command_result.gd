class_name CommandResult
extends RefCounted

## Resultado de un comando: qué unidades lo aceptaron, por qué se rechazó cada una y,
## para un movimiento, el destino asignado a cada unidad aceptada.

var command_id: String = ""
var kind: String = ""
var issuer_id: String = ""
var target_entity_id: String = ""
## Motivo general cuando el comando no llega a evaluarse por unidad (p. ej., sin selección).
var reason: String = ""
var accepted_actor_ids: Array[String] = []
var rejected_actor_ids: Array[String] = []
var reason_by_actor: Dictionary = {}
var destination_by_actor: Dictionary = {}


func reject(actor_id: String, why: String) -> void:
	rejected_actor_ids.append(actor_id)
	reason_by_actor[actor_id] = why


func summary() -> String:
	var head := "[CMD] %s %s: %d aceptada(s), %d rechazada(s)" % [
		command_id, kind, accepted_actor_ids.size(), rejected_actor_ids.size(),
	]
	if reason != "":
		head += " — %s" % reason
	var lines := PackedStringArray([head])
	var ids_by_reason: Dictionary = {}
	for actor_id in rejected_actor_ids:
		var why: String = reason_by_actor[actor_id]
		if not ids_by_reason.has(why):
			ids_by_reason[why] = PackedStringArray()
		ids_by_reason[why].append(actor_id)
	for why: String in ids_by_reason:
		lines.append("  ✗ %s: %s" % [why, ", ".join(ids_by_reason[why])])
	return "\n".join(lines)
