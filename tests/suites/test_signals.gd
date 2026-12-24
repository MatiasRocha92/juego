extends TestSuite

## RTS-007, etapa 2: señal visual de «enemigo ahí» (SIG-02a a SIG-02d, D094). Laboratorio de
## posturas con la IA apagada: nadie se mueve, gira ni dispara por su cuenta. El emisor es
## A-SOL-02, en su puesto tras la pared baja y viendo al rojo; la supresión la pone la prueba.
## Receptores:
## - A-SOL-01, tras la pared alta, mirándolo: no ve al rojo; el único válido;
## - uno de espaldas al sureste;
## - uno al norte de la pared media, con la pared alta entre los dos;
## - uno en la esquina suroeste, a más de 30 m.

## Cobertura continua (D125): radio en que se generan los sitios de cobertura para elegir uno.
const NEAR_RADIUS: float = 30.0
const LAB_POSTURE_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const SCAN_FRAMES: int = PerceptionService.SCAN_INTERVAL_TICKS * 3
const ARRIVE_TIMEOUT_FRAMES: int = 60 * 10
const PRESSURE: float = 0.5
const BACKWARDS_POSITION: Vector3 = Vector3(12, 0, -16)
const BLOCKED_POSITION: Vector3 = Vector3(-6, 0, -9.0)
const FAR_POSITION: Vector3 = Vector3(-19, 0, -29)

var _h: LabHarness
var _lab: Lab
var _emitter: Soldier
var _receiver: Soldier
var _enemy: Soldier
## Señales emitidas: [{signal, receivers, rejections}].
var _emitted: Array[Dictionary] = []


func run() -> void:
	_h = LabHarness.new(tree, LAB_POSTURE_SCENE)
	await _open()
	await _check_signal_and_receivers()
	await _h.close_lab()

	await _open()
	await _check_no_signal_without_conditions()
	await _h.close_lab()
	await _h.dispose()


func _open() -> void:
	_lab = await _h.open()
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_fire.enabled = false
	_lab.autonomous_cover.enabled = false
	_lab.postures.enabled = false
	_lab.peek.enabled = false
	_lab.hearing.enabled = false
	_emitter = _lab.registry.get_entity("A-SOL-02") as Soldier
	_receiver = _lab.registry.get_entity("A-SOL-01") as Soldier
	_enemy = _lab.registry.get_entity("B-SOL-01") as Soldier
	_emitted.clear()
	_lab.signals.signal_emitted.connect(func(tactical_signal: TacticalSignal, receivers: Array[String], rejections: Dictionary) -> void:
		_emitted.append({"signal": tactical_signal, "receivers": receivers, "rejections": rejections}))


## Lleva a `unit` al puesto más cercano (TAKE_COVER) y espera a que llegue.
func _take_nearest_post(unit: Soldier) -> void:
	var post: CoverCandidate = null
	for candidate in _lab.cover.candidates_near(unit.global_position, NEAR_RADIUS, unit.global_position):
		if post == null or candidate.position.distance_to(unit.global_position) < post.position.distance_to(unit.global_position):
			post = candidate
	var ids: Array[String] = [unit.entity_id]
	_lab.dispatcher.submit(_h.command(Command.Kind.TAKE_COVER, ids, Vector3.ZERO, post.candidate_id))
	for frame in ARRIVE_TIMEOUT_FRAMES:
		if not unit.locomotion.is_moving and frame > 2:
			break
		await tree.physics_frame


func _spawn_facing(position: Vector3, look_at: Vector3) -> Soldier:
	var unit := _lab.spawn_soldier(Lab.FACTION_ID, position, look_at - position)
	check(unit != null, "se añade un azul en %s" % position)
	return unit


func _zones(unit: Soldier, source: String) -> Array[ThreatRecord]:
	var found: Array[ThreatRecord] = []
	for record in unit.memory.records():
		if record.source == source:
			found.append(record)
	return found


## Mantiene la supresión de `unit` durante `frames` (por encima del umbral, sin inmovilizar).
func _keep_suppressed(unit: Soldier, frames: int) -> void:
	for frame in frames:
		if unit.suppression.value < PRESSURE:
			_lab.suppression.add_pressure(unit, PRESSURE - unit.suppression.value)
		await tree.physics_frame


# --- SIG-02a a SIG-02c ------------------------------------------------------------------------

func _check_signal_and_receivers() -> void:
	await _take_nearest_post(_emitter)
	_emitter.face(_enemy.global_position - _emitter.global_position)
	_receiver.global_position = Vector3(LabPosture.HIGH_WALL_X, 0, LabPosture.POST_Z)
	_receiver.face(_emitter.global_position - _receiver.global_position)
	# Desde su puesto inicial (pared media) vio al rojo: se borra para empezar sin saber nada.
	# Si lo recordara, la zona señalada no se añadiría, porque ya sabe de él.
	_receiver.memory.forget(_enemy.entity_id)
	var backwards := _spawn_facing(BACKWARDS_POSITION, BACKWARDS_POSITION + Vector3.RIGHT)
	var blocked := _spawn_facing(BLOCKED_POSITION, _emitter.global_position)
	var far := _spawn_facing(FAR_POSITION, _emitter.global_position)
	await _h.wait_physics(SCAN_FRAMES)
	check(_lab.cover.is_in_cover(_emitter) and _emitter.memory.get_record(_enemy.entity_id) != null
		and _emitter.memory.get_record(_enemy.entity_id).is_visible, "SIG-02a: el emisor, en su puesto, ve al rojo")
	check(_receiver.memory.records().is_empty() and _emitted.is_empty(),
		"SIG-02a: el receptor no sabe nada del rojo y, sin supresión, nadie señala")

	await _keep_suppressed(_emitter, SCAN_FRAMES)
	check(_emitted.size() == 1, "SIG-02a: suprimido a cubierto, señala una vez (%d)" % _emitted.size())
	if _emitted.is_empty():
		return
	var first: Dictionary = _emitted[0]
	var tactical_signal: TacticalSignal = first["signal"]
	check(tactical_signal.emitter_id == _emitter.entity_id and tactical_signal.kind == TacticalSignal.Kind.POINT_ENEMY,
		"SIG-02a: la señal es de A-SOL-02 y de «señalar enemigo» (%s)" % tactical_signal.signal_id)
	check(Hud.describe(_emitter, _lab.cover, null, null, null, null, _lab.signals).contains("señalando"),
		"SIG-02a: la ficha del emisor dice «señalando»")
	var receivers: Array[String] = first["receivers"]
	check(receivers.size() == 1 and receivers[0] == _receiver.entity_id, "SIG-02a: recibe solo A-SOL-01 (%s)" % [receivers])
	var zones := _zones(_receiver, "signal")
	check(zones.size() == 1, "SIG-02a: el receptor anota una zona señalada")
	if not zones.is_empty():
		var zone := zones[0]
		var error := GroundMath.flat_distance(zone.last_position, _enemy.global_position)
		check(zone.entity_id.is_empty() and not zone.is_visible and error > 0.01 and error <= zone.uncertainty,
			"SIG-02a: sin entidad ni visible, a %.1f m del rojo, dentro de su radio de %.1f m" % [error, zone.uncertainty])
	var rejections: Dictionary = first["rejections"]
	check(rejections.get(backwards.entity_id, "") == SignalService.REJECT_BACK,
		"SIG-02b: el de espaldas no lo ve («%s»)" % rejections.get(backwards.entity_id, ""))
	check(rejections.get(blocked.entity_id, "") == SignalService.REJECT_BLOCKED,
		"SIG-02b: el de detrás de la pared alta no lo ve («%s»)" % rejections.get(blocked.entity_id, ""))
	check(rejections.get(far.entity_id, "") == SignalService.REJECT_RANGE,
		"SIG-02b: el de la esquina está fuera de alcance («%s», %.0f m)" % [rejections.get(far.entity_id, ""),
			GroundMath.flat_distance(far.global_position, _emitter.global_position)])
	check(_zones(backwards, "signal").is_empty() and _zones(blocked, "signal").is_empty() and _zones(far, "signal").is_empty(),
		"SIG-02b: ninguno de los tres anota una zona señalada")

	# SIG-02c: sigue suprimido y viendo al rojo: una señal por enfriamiento como mucho.
	var cooldown_frames := roundi(SignalService.COOLDOWN_SECONDS * 60)
	await _keep_suppressed(_emitter, cooldown_frames + SCAN_FRAMES)
	check(_emitted.size() == 2, "SIG-02c: en %.1f s más, una segunda señal y no más (%d)" % [
		(cooldown_frames + SCAN_FRAMES) / 60.0, _emitted.size()])
	# Deja de verlo (mira al sur): la misma observación no se vuelve a señalar.
	_emitter.face(Vector3.FORWARD)
	await _keep_suppressed(_emitter, cooldown_frames + SCAN_FRAMES)
	check(_emitted.size() <= 3, "SIG-02c: sin verlo, como mucho la última observación pendiente (%d)" % _emitted.size())
	var count := _emitted.size()
	await _keep_suppressed(_emitter, cooldown_frames + SCAN_FRAMES)
	check(_emitted.size() == count, "SIG-02c: sin observación nueva, no vuelve a señalar (%d)" % _emitted.size())


# --- SIG-02d ----------------------------------------------------------------------------------

func _check_no_signal_without_conditions() -> void:
	await _take_nearest_post(_emitter)
	_emitter.face(_enemy.global_position - _emitter.global_position)
	await _h.wait_physics(SCAN_FRAMES * 3)
	check(_emitted.is_empty() and not _emitter.memory.records().is_empty(),
		"SIG-02d: viendo al rojo pero sin supresión, no señala")
	var open := _spawn_facing(Vector3(12, 0, -2), _enemy.global_position)
	await _h.wait_physics(SCAN_FRAMES)
	_emitted.clear()
	var before := _lab.signals.emitted_count
	# Solo el del descubierto suprimido: el del puesto, sin presión.
	for frame in SCAN_FRAMES * 3:
		_lab.suppression.add_pressure(open, maxf(0.0, PRESSURE - open.suppression.value))
		await tree.physics_frame
	check(open.suppression.is_suppressed() and not _lab.cover.is_in_cover(open) and not open.memory.records().is_empty(),
		"SIG-02d: un azul suprimido al descubierto que ve al rojo")
	check(_lab.signals.emitted_count == before, "SIG-02d: fuera de un puesto, no señala")
