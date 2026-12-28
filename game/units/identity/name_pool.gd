class_name NamePool
extends Resource

## JUG-301 (D585): nombres y apellidos reales para armar soldados. Cada entrada es «como se lee|como se escribe allá»
## («Oleksandr|Олександр»); sin la segunda parte, se usa la primera. `avoid`: personas conocidas que no deben salir.

@export var first_names: PackedStringArray = PackedStringArray()
@export var last_names: PackedStringArray = PackedStringArray()
@export var avoid: PackedStringArray = PackedStringArray()


static func readable(entry: String) -> String:
	return entry.get_slice("|", 0)


static func native(entry: String) -> String:
	return entry.get_slice("|", 1) if entry.contains("|") else entry
