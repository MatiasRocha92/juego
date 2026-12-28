class_name SoldierIdentity
extends RefCounted

## JUG-301: cómo se llama un soldado y qué jerarquía tiene. El `entity_id` sigue siendo su identificador en el juego.

var first_name: String = ""
var last_name: String = ""
var native_name: String = ""
var veterancy: Veterancy


func full_name() -> String:
	return "%s %s" % [first_name, last_name]
