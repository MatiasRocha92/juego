extends TestSuite

## RTS-007, etapa 1: oído (SIG-01a a SIG-01e, D093). Laboratorio de posturas: el rojo dispara
## a A-SOL-02 (tras la pared baja) por orden de la prueba; el que escucha está tras la pared
## alta, sin verlo. Toda la IA apagada salvo en SIG-01e.

const LAB_POSTURE_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const LISTEN_FRAMES: int = 60 * 3
const SCAN_FRAMES: int = PerceptionService.SCAN_INTERVAL_TICKS * 3
const COVER_TIMEOUT_FRAMES: int = 60 * 12
## Fuera de la pared alta, al descubierto, a ~8 m de las paredes y de espaldas al rojo.
const OPEN_POSITION: Vector3 = Vector3(-12, 0, -18)

var _h: LabHarness
var _lab: Lab
var _listener: Soldier
var _target: Soldier
var _enemy: Soldier


func run() -> void:
	_h = LabHarness.new(tree, LAB_POSTURE_SCENE)
	await _open()
	await _check_heard_zone()
	await _h.close_lab()

	await _open()
	await _check_out_of_range()
	await _h.close_lab()

	await _open(true)
	await _check_takes_cover_from_heard_zone()
	await _h.close_lab()
	await _h.dispose()


func _open(cover_ai: bool = false) -> void:
	_lab = await _h.open()
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_fire.enabled = false
	_lab.postures.enabled = false
	_lab.peek.enabled = false
	_lab.autonomous_cover.enabled = cover_ai
	_lab.autonomous_cover.disabled_factions.append(LabField.HOSTILE_FACTION_ID)
	_listener = _lab.registry.get_entity("A-SOL-01") as Soldier
	_target = _lab.registry.get_entity("A-SOL-02") as Soldier
	_enemy = _lab.registry.get_entity("B-SOL-01") as Soldier


func _suppress(shooter: Soldier, point: Vector3) -> void:
	var ids: Array[String] = [shooter.entity_id]
	var command := _lab.dispatcher.create_command(Command.Kind.SUPPRESS, "test", shooter.faction_id, ids, point)
	command.parameters = {Command.SECONDS_PARAMETER: 20.0}
	var result := _lab.dispatcher.submit(command)
	check(result.accepted_actor_ids.size() == 1, "%s suprime %s %s" % [shooter.entity_id, point, result.reason_by_actor])


func _heard(unit: Soldier) -> Array[ThreatRecord]:
	var found: Array[ThreatRecord] = []
	for record in unit.memory.records():
		if record.source == "sound":
			found.append(record)
	return found


# --- SIG-01a a SIG-01d --------------------------------------------------------------------------

func _check_heard_zone() -> void:
	_listener.global_position = Vector3(LabPosture.HIGH_WALL_X, 0, LabPosture.POST_Z)
	_listener.face(_enemy.global_position - _listener.global_position)
	await _h.wait_physics(SCAN_FRAMES)
	check(not _lab.perception.can_see(_listener, _enemy) and _listener.memory.records().is_empty(),
		"SIG-01a: tras la pared alta no ve al rojo ni sabe nada de él")

	# Fuego de supresión a puntos junto a cada uno: ruido continuo sin bajas. Los disparos del
	# azul de la pared baja no los oye su compañero (mismo bando).
	_suppress(_enemy, _target.global_position + Vector3(4, 0, 0))
	_suppress(_target, _enemy.global_position + Vector3(4, 0, 0))
	await _h.wait_physics(LISTEN_FRAMES)
	var heard := _heard(_listener)
	check(heard.size() == 1, "SIG-01a/b/d: una sola zona oída tras %d s de disparos de los dos bandos (%d)" % [
		LISTEN_FRAMES / 60, heard.size()])
	check(_lab.hearing.heard_count > 1, "SIG-01b: la zona se refresca con cada ruido (%d escrituras)" % _lab.hearing.heard_count)
	if heard.is_empty():
		return
	var zone := heard[0]
	var distance := GroundMath.flat_distance(_listener.global_position, _enemy.global_position)
	var error := GroundMath.flat_distance(zone.last_position, _enemy.global_position)
	check(zone.entity_id.is_empty() and not zone.is_visible and zone.confidence < 1.0,
		"SIG-01a: la zona no identifica al tirador, no es visible y vale menos que lo visto (%.2f)" % zone.confidence)
	check(error > 0.01 and error <= zone.uncertainty and zone.uncertainty <= distance * HearingService.UNCERTAINTY_PER_METER + 0.01,
		"SIG-01a: a %.1f m del tirador, dentro de su radio de %.1f m y nunca en su posición" % [error, zone.uncertainty])
	check(Hud.describe(_listener, _lab.cover, null, null, null, _lab.postures).contains("zona oída"),
		"SIG-01a: la ficha dice «zona oída», sin el ID del rojo")

	# SIG-01c: sale de detrás de la pared alta y lo ve.
	_listener.global_position = Vector3(-12, 0, -5)
	_listener.face(_enemy.global_position - _listener.global_position)
	await _h.wait_physics(SCAN_FRAMES)
	var record := _listener.memory.get_record(_enemy.entity_id)
	check(record != null and record.is_visible and _heard(_listener).is_empty(),
		"SIG-01c: al verlo, queda su registro con ID y la zona oída desaparece")


func _check_out_of_range() -> void:
	_lab.hearing.hearing_range = 20.0
	_listener.global_position = Vector3(LabPosture.HIGH_WALL_X, 0, LabPosture.POST_Z)
	await _h.wait_physics(2)
	_enemy.attack(_target)
	await _h.wait_physics(LISTEN_FRAMES)
	check(_heard(_listener).is_empty() and _lab.hearing.heard_count == 0,
		"SIG-01d: a %.0f m, con alcance de 20 m, no oye nada" % GroundMath.flat_distance(_listener.global_position, _enemy.global_position))


# --- SIG-01e: oír sin ver lleva a cubrirse frente a la zona ---------------------------------------

func _check_takes_cover_from_heard_zone() -> void:
	var listener := _lab.spawn_soldier(Lab.FACTION_ID, OPEN_POSITION, Vector3.FORWARD)
	await _h.wait_physics(SCAN_FRAMES)
	check(listener != null and listener.memory.records().is_empty(), "SIG-01e: al descubierto y de espaldas, no ve al rojo")
	_enemy.attack(_target)
	var heard_only := false
	for frame in COVER_TIMEOUT_FRAMES:
		await tree.physics_frame
		if not heard_only and not listener.memory.records().is_empty():
			heard_only = listener.memory.visible_records().is_empty() and not _heard(listener).is_empty()
		if _lab.cover.is_in_cover(listener) and not listener.locomotion.is_moving:
			break
	check(heard_only, "SIG-01e: lo primero que sabe del rojo es una zona oída")
	var held := _lab.cover.held_by(listener.entity_id)
	check(held != null and _lab.cover.is_in_cover(listener), "SIG-01e: se pone a cubierto")
	if held == null:
		return
	var toward := GroundMath.flat(_enemy.global_position - held.position).normalized()
	check((-held.normal).dot(toward) > 0.5, "SIG-01e: la cobertura lo protege del lado del rojo")
	check(rad_to_deg(listener.get_facing().angle_to(toward)) < 60.0,
		"SIG-01e: mira hacia el rojo (%.0f°)" % rad_to_deg(listener.get_facing().angle_to(toward)))
