class_name EntityRegistry
extends Node

## Registro de las entidades de una batalla. Asigna IDs únicos que no se reutilizan
## durante la sesión y olvida cada entidad cuando sale del árbol.

var _entities: Dictionary = {}
var _last_number_by_prefix: Dictionary = {}


func register(entity: Node, prefix: String) -> String:
	var number: int = _last_number_by_prefix.get(prefix, 0) + 1
	_last_number_by_prefix[prefix] = number
	var entity_id := "%s-%02d" % [prefix, number]
	_entities[entity_id] = entity
	entity.tree_exited.connect(_on_entity_exited.bind(entity_id), CONNECT_ONE_SHOT)
	return entity_id


func get_entity(entity_id: String) -> Node:
	return _entities.get(entity_id)


## JUG-038: los soldados registrados, por ID.
func soldiers() -> Array[Soldier]:
	var result: Array[Soldier] = []
	var ids := _entities.keys()
	ids.sort()
	for entity_id in ids:
		var entity: Node = _entities[entity_id]
		if entity is Soldier:
			result.append(entity)
	return result


func count() -> int:
	return _entities.size()


func _on_entity_exited(entity_id: String) -> void:
	_entities.erase(entity_id)
