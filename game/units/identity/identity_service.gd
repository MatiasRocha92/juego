class_name IdentityService
extends RefCounted

## JUG-301 (D585): da nombre y jerarquía a cada soldado al aparecer, y jerarquía a los vehículos. Con la misma semilla
## de batalla salen los mismos nombres. Tiene su propio azar: no cambia el de la simulación.

const FACTIONS: Array[FactionIdentity] = [
	preload("res://content/definitions/identity/faction_a.tres"),
	preload("res://content/definitions/identity/faction_b.tres"),
]
const TRIES: int = 40

var _by_faction: Dictionary[String, FactionIdentity] = {}
## Apellidos ya usados (por bando) y nombres completos (entre todos: ni un enemigo repite el de un soldado propio).
var _used: Dictionary[String, bool] = {}


func _init() -> void:
	for faction in FACTIONS:
		add_faction(faction)


func add_faction(faction: FactionIdentity) -> void:
	_by_faction[faction.faction_id] = faction


## Le pone identidad a `soldier` (sin datos de su bando, la deja en null).
func identify(soldier: Soldier, battle_seed: int) -> void:
	var faction: FactionIdentity = _by_faction.get(soldier.faction_id)
	if faction == null or faction.names == null or faction.ladder == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("nombre:%s:%d" % [soldier.entity_id, battle_seed])
	var names := faction.names
	var first := ""
	var last := ""
	# Primero sin repetir apellido; con el bando muy numeroso, alcanza con no repetir el nombre completo.
	for i in TRIES:
		first = names.first_names[rng.randi() % names.first_names.size()]
		last = names.last_names[rng.randi() % names.last_names.size()]
		@warning_ignore("integer_division")
		if not _taken(faction, first, last) and (i >= TRIES / 2 or not _used.has(faction.faction_id + last)):
			break
	# JUG-305: nunca dos iguales. Si el azar no dio uno libre, se recorren todas las combinaciones desde ahí.
	if _taken(faction, first, last):
		var total := names.first_names.size() * names.last_names.size()
		var from := rng.randi() % total
		for i in total:
			var at := (from + i) % total
			@warning_ignore("integer_division")
			first = names.first_names[at / names.last_names.size()]
			last = names.last_names[at % names.last_names.size()]
			if not _taken(faction, first, last):
				break
	_used[faction.faction_id + last] = true
	_used[_full(first, last)] = true
	var identity := SoldierIdentity.new()
	identity.first_name = NamePool.readable(first)
	identity.last_name = NamePool.readable(last)
	identity.native_name = "%s %s" % [NamePool.native(first), NamePool.native(last)]
	identity.veterancy = Veterancy.starting(faction.ladder)
	soldier.identity = identity


func _taken(faction: FactionIdentity, first: String, last: String) -> bool:
	var full := _full(first, last)
	return _used.has(full) or faction.names.avoid.has(full)


func _full(first: String, last: String) -> String:
	return "%s %s" % [NamePool.readable(first), NamePool.readable(last)]


func vehicle_veterancy(faction_id: String) -> Veterancy:
	var faction: FactionIdentity = _by_faction.get(faction_id)
	return Veterancy.starting(faction.ladder) if faction != null and faction.ladder != null else null
