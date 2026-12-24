extends TestSuite

## JUG-065 (D249): saltar obstáculos bajos. En LabVault:
## - VT-01: los obstáculos bajos y finos tienen enlaces de salto en los dos sentidos y la ruta del
##   navmesh los usa; la pared alta y el bloque grueso no tienen y la ruta los rodea.
## - VT-02: un soldado mandado al otro lado del muro bajo salta (no rodea): un salto, de
##   Locomotion.VAULT_SECONDS, con el clip `vault` puesto, y llega antes que rodeando.
## - VT-03: mientras salta los sacos, el muro, el tronco y la valla, ningún hueso de cadera y
##   piernas ni el fusil queda dentro del obstáculo (CLEAR_TOLERANCE).
## - VT-04: con una orden de atacar a mitad del salto (que para la marcha), termina el salto al
##   otro lado, fuera del obstáculo; durante el salto no dispara y después sí.
## - VT-05: a la pared alta la rodea (sin saltar).
## - VT-06: un escuadrón de cuatro cruza el muro bajo y llegan todos; nadie queda dentro.
## - VT-07: abatido a mitad del salto, el cuerpo termina el salto y cae después, al otro lado.
## - VT-08: junto a la punta del muro bajo, rodearla es casi igual de corto: no se desvía hacia un
##   enlace para saltar (el A* de Godot lo hacía con polígonos grandes; Locomotion.VAULT_MIN_SAVING).

const LAB_VAULT_SCENE: PackedScene = preload("res://content/maps/labs/lab_vault.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const VAULTABLE: Array[String] = ["Sandbags", "LowWall", "Log", "Fence"]
const NOT_VAULTABLE: Array[String] = ["HighWall", "ThickBlock"]
## Huesos que pasan por encima y lo que su malla baja bajo la articulación (m), menos la tolerancia.
const CLEAR_BONES: Dictionary = {"Hips": 0.12, "LegLower.L": 0.06, "LegLower.R": 0.06, "Foot.L": 0.05, "Foot.R": 0.05}
const CLEAR_TOLERANCE: float = 0.03
const OUT_OF_THE_WAY: Vector3 = Vector3(17, 0, -20)

var _h: LabHarness
var _lab: LabVault


func run() -> void:
	_h = LabHarness.new(tree, LAB_VAULT_SCENE)
	_lab = await _h.open() as LabVault
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_cover.enabled = false
	_lab.contact_search.enabled = false
	for unit in _lab.player_units:
		unit.health.invulnerable = true
	await _h.wait_physics(5)
	_check_links()
	await _check_vault_and_clearance()
	await _check_attack_mid_vault()
	await _check_high_wall()
	await _check_squad()
	await _check_down_mid_vault()
	await _check_no_detour_to_vault()
	await _h.dispose()


func _units() -> Array[Soldier]:
	return _lab.player_units


func _park(units: Array[Soldier]) -> void:
	for i in units.size():
		units[i].locomotion.stop()
		units[i].global_position = OUT_OF_THE_WAY + Vector3(i * 1.5, 0, 0)


func _box(obstacle_name: String) -> Dictionary:
	var body := _lab.obstacle(obstacle_name)
	for child in body.get_children():
		if child is CollisionShape3D:
			var size: Vector3 = ((child as CollisionShape3D).shape as BoxShape3D).size
			return {"center": (child as CollisionShape3D).global_position, "half": size * 0.5, "top": size.y}
	return {}


## Ruta como la pide un soldado que puede saltar (con la capa de los enlaces de salto).
func _path_types(from: Vector3, to: Vector3) -> Dictionary:
	var query := NavigationPathQueryParameters3D.new()
	query.map = _lab.navigation_region.get_navigation_map()
	query.navigation_layers = 1 | VaultLink.NAV_LAYER
	query.start_position = from
	query.target_position = to
	var result := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(query, result)
	var links := 0
	for type in result.path_types:
		if type == NavigationPathQueryResult3D.PATH_SEGMENT_TYPE_LINK:
			links += 1
	return {"links": links, "length": result.path_length}


func _check_links() -> void:
	var counts: Array[String] = []
	var ok := true
	for obstacle_name in VAULTABLE:
		var volume := _lab.obstacle(obstacle_name).get_node_or_null("VaultVolume") as VaultVolume
		var links := volume.links() if volume != null else ([] as Array[VaultLink])
		var both := links.all(func(link: VaultLink) -> bool: return link.bidirectional)
		counts.append("%s %d" % [obstacle_name, links.size()])
		ok = ok and links.size() >= 3 and both
	for obstacle_name in NOT_VAULTABLE:
		var volume := _lab.obstacle(obstacle_name).get_node_or_null("VaultVolume")
		counts.append("%s %s" % [obstacle_name, "con enlaces" if volume != null else "sin enlaces"])
		ok = ok and volume == null
	var over := _path_types(Vector3(0, 0, -3), Vector3(0, 0, 3))
	var around := _path_types(Vector3(-11, 0, 5), Vector3(-11, 0, 11))
	check(ok and over["links"] == 1 and around["links"] == 0,
		"VT-01: enlaces %s; ruta por el muro bajo con %d enlace (%.1f m); por la pared alta con %d (%.1f m)" % [
			counts, over["links"], over["length"], around["links"], around["length"]])


## Lo que más baja (m) un hueso o el fusil bajo la parte de arriba de un obstáculo mientras está
## sobre su planta (negativo: siempre por encima). Con la etiqueta del peor.
func _sink(unit: Soldier, box: Dictionary) -> Array:
	var visual := unit.visual()
	var worst := -9.0
	var label := ""
	var points := {}
	for bone: String in CLEAR_BONES:
		points[bone] = [visual.bone_world(bone), CLEAR_BONES[bone]]
	var prop := visual.weapon_prop()
	if prop != null and prop.is_held():
		points["fusil (boca)"] = [prop.muzzle_point(), 0.0]
		points["fusil (hueso)"] = [visual.bone_world("Weapon"), 0.02]
	var center: Vector3 = box["center"]
	var half: Vector3 = box["half"]
	for key: String in points:
		var point: Vector3 = points[key][0]
		var local := point - center
		if absf(local.x) > half.x or absf(local.z) > half.z:
			continue
		var sink: float = box["top"] + float(points[key][1]) - point.y
		if sink > worst:
			worst = sink
			label = key
	return [worst, label]


func _check_vault_and_clearance() -> void:
	var units := _units()
	_park(units)
	# Uno por obstáculo saltable, a 4 m de él, mandado 4 m al otro lado.
	var lanes := {"Sandbags": Vector3(-11, 0, 0), "LowWall": Vector3(0, 0, 0), "Log": Vector3(11, 0, 0),
		"Fence": Vector3(0, 0, 8)}
	var crossers := {}
	for i in VAULTABLE.size():
		var lane: Vector3 = lanes[VAULTABLE[i]]
		units[i].global_position = lane + Vector3(0.4, 0, -4)
		units[i].face(Vector3.BACK)
		crossers[VAULTABLE[i]] = units[i]
	await _h.wait_physics(3)
	var animation_ok := true
	for obstacle_name: String in crossers:
		var unit: Soldier = crossers[obstacle_name]
		var lane: Vector3 = lanes[obstacle_name]
		unit.move_to(lane + Vector3(-0.3, 0, 4))
	var stats := {}
	for obstacle_name: String in crossers:
		stats[obstacle_name] = {"vault_ticks": 0, "sink": -9.0, "worst": "", "arrive": -1, "max_x": 0.0, "shown": 0}
	for frame in 8 * TICKS:
		await tree.physics_frame
		await tree.process_frame
		for obstacle_name: String in crossers:
			var unit: Soldier = crossers[obstacle_name]
			var lane: Vector3 = lanes[obstacle_name]
			var entry: Dictionary = stats[obstacle_name]
			entry["max_x"] = maxf(entry["max_x"], absf(unit.global_position.x - lane.x))
			if unit.locomotion.is_vaulting():
				entry["vault_ticks"] += 1
				if unit.visual().is_vault_shown():
					entry["shown"] += 1
				var sink := _sink(unit, _box(obstacle_name))
				if sink[0] > entry["sink"]:
					entry["sink"] = sink[0]
					entry["worst"] = "%s a %.2f" % [sink[1], unit.locomotion.vault_progress()]
			if entry["arrive"] < 0 and not unit.locomotion.is_moving and not unit.locomotion.is_vaulting() \
					and unit.global_position.z > lane.z + 3.0:
				entry["arrive"] = frame
	var wall: Dictionary = stats["LowWall"]
	var wall_unit: Soldier = crossers["LowWall"]
	var length := wall_unit.visual().clip_length(SoldierVisual.VAULT_ANIMATION)
	animation_ok = wall_unit.visual().is_vault_shown() == false and wall["shown"] >= wall["vault_ticks"] - 2 \
		and absf(length - (Locomotion.VAULT_SECONDS + 1.0 / 24.0)) < 0.01
	var expected := roundi(Locomotion.VAULT_SECONDS * TICKS)
	# Rodeando: el muro mide 8 m; ir por un extremo son al menos 2 × √(4² + 4²) ≈ 11,3 m a 3,5 m/s.
	var around_seconds := 2.0 * sqrt(4.0 * 4.0 + 4.0 * 4.0) / Locomotion.MOVE_SPEED
	check(wall_unit.locomotion.vaults_done == 1 and absi(wall["vault_ticks"] - expected) <= 2 and wall["max_x"] < 2.0
			and wall["arrive"] > 0 and wall["arrive"] < around_seconds * TICKS and animation_ok,
		"VT-02: muro bajo: %d salto(s) de %d ticks (esperados %d), se apartó %.2f m de su carril, llegó en %.2f s (rodeando ≥ %.2f s); clip `vault` de %.3f s puesto %d de %d ticks" % [
			wall_unit.locomotion.vaults_done, wall["vault_ticks"], expected, wall["max_x"], wall["arrive"] / float(TICKS),
			around_seconds, length, wall["shown"], wall["vault_ticks"]])
	var lines: Array[String] = []
	var clear := true
	for obstacle_name: String in crossers:
		var entry: Dictionary = stats[obstacle_name]
		var unit: Soldier = crossers[obstacle_name]
		lines.append("%s: %d salto(s), lo más bajo %.3f m (%s)" % [obstacle_name, unit.locomotion.vaults_done, entry["sink"], entry["worst"]])
		clear = clear and unit.locomotion.vaults_done == 1 and entry["sink"] <= CLEAR_TOLERANCE
	check(clear, "VT-03: %s" % [lines])


func _check_attack_mid_vault() -> void:
	var units := _units()
	_park(units)
	var unit := units[0]
	unit.global_position = Vector3(0.4, 0, -4)
	unit.face(Vector3.BACK)
	var red := _lab.spawn_soldier(LabField.HOSTILE_FACTION_ID, Vector3(4, 0, 14), Vector3.FORWARD)
	red.health.invulnerable = true
	await _h.wait_physics(3)
	var shots := {"vaulting": 0, "after": 0}
	unit.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void:
		shots["vaulting" if unit.locomotion.is_vaulting() else "after"] += 1)
	unit.move_to(Vector3(0, 0, 4))
	var ordered := false
	var box := _box("LowWall")
	var landed := Vector3.INF
	for frame in 6 * TICKS:
		await tree.physics_frame
		if not ordered and unit.locomotion.is_vaulting() and unit.locomotion.vault_progress() >= 0.4:
			ordered = true
			unit.attack(red)
		if ordered and landed == Vector3.INF and not unit.locomotion.is_vaulting():
			landed = unit.global_position
	var beyond := landed.is_finite() and landed.z - (box["center"] as Vector3).z > (box["half"] as Vector3).z + 0.35
	check(ordered and beyond and not unit.locomotion.is_moving and shots["vaulting"] == 0 and shots["after"] > 0,
		"VT-04: orden de atacar a mitad del salto: %s; terminó en %s (fuera del muro: %s), %d disparos saltando y %d después" % [
			ordered, landed, beyond, shots["vaulting"], shots["after"]])
	# Que no dispare más: abatido (el lab no quita soldados).
	red.health.invulnerable = false
	_lab.wound_soldier(red, Lab.Casualty.DOWNED)
	unit.fire_control.cancel(OrderOutcome.Kind.CANCELLED)
	await _h.wait_physics(2)


func _check_high_wall() -> void:
	var units := _units()
	_park(units)
	var unit := units[0]
	unit.global_position = Vector3(-11, 0, 5)
	unit.face(Vector3.BACK)
	await _h.wait_physics(3)
	var before := unit.locomotion.vaults_done
	unit.move_to(Vector3(-11, 0, 11))
	var max_x := 0.0
	var arrived := false
	for frame in 12 * TICKS:
		await tree.physics_frame
		max_x = maxf(max_x, absf(unit.global_position.x + 11.0))
		if not unit.locomotion.is_moving and unit.global_position.z > 10.0:
			arrived = true
			break
	check(arrived and unit.locomotion.vaults_done == before and max_x > 3.0,
		"VT-05: pared alta: llegó %s, %d saltos, se apartó %.1f m para rodearla" % [arrived, unit.locomotion.vaults_done - before, max_x])


func _check_no_detour_to_vault() -> void:
	var units := _units()
	_park(units)
	var unit := units[0]
	# El muro bajo va de x = −4 a 4; por x = 5,2 se pasa rozando su punta.
	unit.global_position = Vector3(5.2, 0, -4)
	unit.face(Vector3.BACK)
	await _h.wait_physics(3)
	var before := unit.locomotion.vaults_done
	unit.move_to(Vector3(5.2, 0, 4))
	var vault_layer := unit.agent.navigation_layers & VaultLink.NAV_LAYER != 0
	var min_x := INF
	var arrived := false
	for frame in 8 * TICKS:
		await tree.physics_frame
		min_x = minf(min_x, unit.global_position.x)
		if not unit.locomotion.is_moving and unit.global_position.z > 3.0:
			arrived = true
			break
	check(arrived and unit.locomotion.vaults_done == before and not vault_layer and min_x > 4.0,
		"VT-08: junto a la punta del muro: llegó %s, %d saltos, ruta con capa de salto %s, x mínima %.2f" % [
			arrived, unit.locomotion.vaults_done - before, vault_layer, min_x])


func _check_squad() -> void:
	var units := _units()
	_park(units)
	for i in units.size():
		units[i].global_position = Vector3(-1.5 + i, 0, -6 - (i % 2) * 0.5)
		units[i].face(Vector3.BACK)
	await _h.wait_physics(3)
	var before := {}
	for unit in units:
		before[unit.entity_id] = unit.locomotion.vaults_done
	var command := _h.command(Command.Kind.MOVE, _h.ids_of(units), Vector3(0, 0, 4))
	command.parameters = {Command.GATHER_PARAMETER: true}
	_lab.dispatcher.submit(command)
	var box := _box("LowWall")
	var inside := 0
	var done_frame := -1
	for frame in 15 * TICKS:
		await tree.physics_frame
		var all_there := true
		for unit in units:
			var local := unit.global_position - (box["center"] as Vector3)
			if absf(local.x) <= (box["half"] as Vector3).x and absf(local.z) <= (box["half"] as Vector3).z \
					and not unit.locomotion.is_vaulting():
				inside += 1
			# Al otro lado del muro (dónde se agrupan exactamente depende de lo que recuerdan del rojo de
			# VT-04, F6-4: antes se pedía z ≥ 1, un umbral fijo).
			if unit.locomotion.is_moving or unit.locomotion.is_vaulting() \
					or unit.global_position.z < (box["center"] as Vector3).z + (box["half"] as Vector3).z + 0.3:
				all_there = false
		if all_there:
			done_frame = frame
			break
	var vaulted := 0
	for unit in units:
		if unit.locomotion.vaults_done > before[unit.entity_id]:
			vaulted += 1
	check(done_frame > 0 and inside == 0 and vaulted == units.size(),
		"VT-06: escuadrón de %d: llegaron en %.1f s, %d saltaron, %d ticks dentro del muro sin saltar (al final: %s)" % [
			units.size(), done_frame / float(TICKS), vaulted, inside, _where(units, box)])


## Para el mensaje: z de cada uno respecto al lado lejano del muro y si sigue andando.
func _where(units: Array[Soldier], box: Dictionary) -> Array[String]:
	var far: float = (box["center"] as Vector3).z + (box["half"] as Vector3).z
	var parts: Array[String] = []
	for unit in units:
		parts.append("%s %+.2f%s" % [unit.entity_id, unit.global_position.z - far, (" andando hacia %s (a %.2f m, %s)" % [unit.locomotion.target,
			GroundMath.flat_distance(unit.global_position, unit.locomotion.target), unit.global_position]) if unit.locomotion.is_moving else ""])
	return parts


func _check_down_mid_vault() -> void:
	var units := _units()
	_park(units)
	var unit := units[1]
	unit.global_position = Vector3(0.4, 0, -4)
	unit.face(Vector3.BACK)
	unit.health.invulnerable = false
	await _h.wait_physics(3)
	unit.move_to(Vector3(0, 0, 4))
	var wounded := false
	var lying_while_vaulting := false
	var landed := Vector3.INF
	for frame in 6 * TICKS:
		await tree.physics_frame
		await tree.process_frame
		if not wounded and unit.locomotion.is_vaulting() and unit.locomotion.vault_progress() >= 0.4:
			wounded = _lab.wound_soldier(unit, Lab.Casualty.DOWNED)
		if wounded and unit.locomotion.is_vaulting() and unit.visual().is_lying():
			lying_while_vaulting = true
		if wounded and landed == Vector3.INF and not unit.locomotion.is_vaulting():
			landed = unit.global_position
	var box := _box("LowWall")
	var beyond := landed.is_finite() and landed.z - (box["center"] as Vector3).z > (box["half"] as Vector3).z + 0.35
	check(wounded and not unit.is_capable() and beyond and not lying_while_vaulting and unit.visual().is_lying(),
		"VT-07: abatido a mitad del salto: %s; terminó en %s (fuera del muro: %s); cayó saltando: %s; tendido al final: %s" % [
			wounded, landed, beyond, lying_while_vaulting, unit.visual().is_lying()])
