extends TestSuite

## JUG-301: nombres y jerarquías. Con la misma semilla salen los mismos nombres; en una batalla no se repiten
## apellidos; todos empiezan en el rango más bajo de su bando y las escalas están completas y en orden; los nombres
## tienen su forma en cirílico y no hay repetidos en las listas.

const UKRAINE: FactionIdentity = preload("res://content/definitions/identity/faction_a.tres")
const RUSSIA: FactionIdentity = preload("res://content/definitions/identity/faction_b.tres")
const SOLDIERS: int = 60


func run() -> void:
	_check_ladders()
	_check_pools()
	_check_names()
	await tree.process_frame


func _check_ladders() -> void:
	for faction: FactionIdentity in [UKRAINE, RUSSIA]:
		var ladder := faction.ladder
		var ids: Dictionary = {}
		for rank in ladder.ranks:
			ids[rank.rank_id] = true
		check(ladder.ranks.size() >= 20 and ids.size() == ladder.ranks.size(), "%s: %d jerarquías distintas" % [faction.faction_id, ids.size()])
		check(ladder.ranks.all(func(r: RankDefinition) -> bool: return not r.title.is_empty() and not r.native_title.is_empty()), "todas con nombre en español y en su idioma")
	var private_a := Veterancy.starting(UKRAINE.ladder)
	var private_b := Veterancy.starting(RUSSIA.ladder)
	check(private_a.rank().native_title == "Солдат" and private_b.rank().native_title == "Рядовой", "empiezan de soldado (%s / %s)" % [private_a.rank().title, private_b.rank().title])
	var changes: Array[int] = [0]
	private_a.changed.connect(func() -> void: changes[0] += 1)
	private_a.set_rank(private_a.index + 1)
	private_a.set_rank(private_a.index)
	check(changes[0] == 1 and private_a.rank().native_title != "Солдат", "subir una jerarquía avisa una vez (%s)" % private_a.rank().title)
	private_a.set_rank(999)
	check(private_a.index == UKRAINE.ladder.ranks.size() - 1, "no pasa de la última")


func _check_pools() -> void:
	for faction: FactionIdentity in [UKRAINE, RUSSIA]:
		var names := faction.names
		for pool: PackedStringArray in [names.first_names, names.last_names]:
			var seen: Dictionary = {}
			var cyrillic := true
			for entry in pool:
				seen[entry] = true
				var native := NamePool.native(entry)
				cyrillic = cyrillic and native.unicode_at(0) >= 0x400 and native.unicode_at(0) < 0x530
			check(seen.size() == pool.size() and pool.size() >= 40 and cyrillic, "%s: %d nombres sin repetir, con su forma en cirílico" % [faction.faction_id, pool.size()])


func _check_names() -> void:
	var first := _roll(77)
	check(first == _roll(77), "misma semilla: los mismos nombres")
	check(first != _roll(78), "otra semilla: otros")
	var last_names: Dictionary = {}
	for full in first:
		last_names[full.get_slice(" ", 1)] = true
	check(last_names.size() >= SOLDIERS / 2 - 2, "30 soldados de un bando casi no repiten apellido (%d distintos)" % last_names.size())
	var names := UKRAINE.names
	var total := names.first_names.size() * names.last_names.size() - names.avoid.size()
	var service := IdentityService.new()
	var seen: Dictionary = {}
	for i in mini(total, 2000):
		var soldier := Soldier.new()
		soldier.faction_id = "A"
		soldier.entity_id = "A-SOL-%d" % i
		service.identify(soldier, 5)
		seen[soldier.identity.full_name()] = true
		soldier.free()
	check(seen.size() == mini(total, 2000), "%d soldados de un bando: %d nombres completos distintos" % [mini(total, 2000), seen.size()])
	check(IdentityService.new().vehicle_veterancy("A") != null and IdentityService.new().vehicle_veterancy("Z") == null, "vehículos con jerarquía; un bando sin datos, sin ella")


func _roll(battle_seed: int) -> PackedStringArray:
	var service := IdentityService.new()
	var out := PackedStringArray()
	for i in SOLDIERS:
		var soldier := Soldier.new()
		soldier.faction_id = "A" if i % 2 == 0 else "B"
		soldier.entity_id = "%s-SOL-%d" % [soldier.faction_id, i]
		service.identify(soldier, battle_seed)
		if i % 2 == 0:
			out.append(soldier.identity.full_name())
		soldier.free()
	return out
