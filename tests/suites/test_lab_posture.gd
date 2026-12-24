extends TestSuite

## RTS-006: eje de postura (etapa 1: M3-42 y M3-43, con la IA apagada y las posturas pedidas
## a mano) y postura autónoma (etapa 2: M3-44 y M3-45, con fuego autónomo y PostureController).
## A-SOL-01 está tras la pared de 1,3 m, A-SOL-02 tras la de 1,0 m, la pared alta de 2,5 m
## está libre y B-SOL-01 al descubierto a 30 m.

## Cobertura continua (D125): radio en que se generan los sitios de cobertura para elegir uno.
const NEAR_RADIUS: float = 30.0
const LAB_POSTURE_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
## Ticks de una transición de postura.
const TRANSITION_TICKS: int = roundi(Posture.TRANSITION_SECONDS * SimulationClock.TICKS_PER_SECOND)
const ATTACK_FRAMES: int = 60 * 3
const ARRIVE_TIMEOUT_FRAMES: int = 60 * 10
const SETTLE_FRAMES: int = 60 * 2
const ENGAGE_TIMEOUT_FRAMES: int = 60 * 15
const PINNED_FRAMES: int = 60 * 6
const ALERT_FRAMES: int = 60 * 20

var _h: LabHarness
var _lab: Lab
var _behind_mid: Soldier
var _behind_low: Soldier
var _enemy: Soldier


func run() -> void:
	_h = LabHarness.new(tree, LAB_POSTURE_SCENE)
	await _open()
	await _check_heights_and_sight()
	await _h.close_lab()

	await _open()
	await _check_transition_and_fire()
	await _h.close_lab()

	await _open()
	await _check_move_stands_up()
	await _h.close_lab()

	await _open(true)
	await _check_pop_up_behind_mid_wall()
	await _h.close_lab()

	await _open(true)
	await _check_pinned_stays_down()
	await _h.close_lab()

	await _open(true)
	await _check_fire_crouched_behind_low_wall()
	await _h.close_lab()

	await _open(true)
	await _check_alert_observes_sooner()
	await _h.close_lab()

	await _open(true)
	await _check_alert_observes_sooner(true)
	await _h.close_lab()

	await _open(true)
	await _check_observe_peek_behind_high_wall()
	await _h.close_lab()

	await _open(true)
	await _check_low_wall_screened()
	await _h.close_lab()
	await _h.dispose()


## `ai`: fuego autónomo y postura autónoma (etapa 2). La IA de cobertura y el asomo, siempre
## apagados: cada azul se queda en el puesto que se le da.
func _open(ai: bool = false) -> void:
	_lab = await _h.open()
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_fire.enabled = ai
	_lab.postures.enabled = ai
	_lab.autonomous_cover.enabled = false
	_lab.peek.enabled = false
	_behind_mid = _lab.registry.get_entity("A-SOL-01") as Soldier
	_behind_low = _lab.registry.get_entity("A-SOL-02") as Soldier
	_enemy = _lab.registry.get_entity("B-SOL-01") as Soldier


func _crouch(units: Array[Soldier]) -> void:
	for unit in units:
		unit.posture.request(Posture.Stance.CROUCHED)
	await _h.wait_physics(TRANSITION_TICKS + 2)


# --- M3-42: alturas, vista y línea de tiro según la postura -----------------------------------

func _check_heights_and_sight() -> void:
	var perception := _lab.perception
	check(not _behind_mid.posture.is_crouched() and is_equal_approx(_behind_mid.get_eye_point().y - _behind_mid.global_position.y, 1.6),
		"M3-42: empiezan de pie, ojos a 1,6 m")
	check(perception.can_see(_enemy, _behind_mid) and perception.can_see(_behind_mid, _enemy),
		"M3-42: de pie tras 1,3 m, se ven (asoma la cabeza)")
	check(_enemy.fire_control.aim_point_for(_behind_mid) == _behind_mid.get_head_point(),
		"M3-42: de pie tras 1,3 m, se le apunta a la cabeza")

	await _crouch([_behind_mid, _behind_low] as Array[Soldier])
	check(_behind_mid.posture.is_crouched() and _behind_low.posture.is_crouched(), "M3-42: los dos agachados")
	check(is_equal_approx(_behind_mid.get_eye_point().y, 1.15) and is_equal_approx(_behind_mid.get_head_point().y, 1.2)
		and is_equal_approx(_behind_mid.get_aim_point().y, 0.8) and is_equal_approx(_behind_mid.get_muzzle_point().y, 1.1),
		"M3-42: agachado, ojos 1,15, cabeza 1,2, pecho 0,8 y boca 1,1 m")
	var capsule := (_behind_mid.get_node("CollisionShape3D") as CollisionShape3D).shape as CapsuleShape3D
	var other := (_behind_low.get_node("CollisionShape3D") as CollisionShape3D).shape as CapsuleShape3D
	check(is_equal_approx(capsule.height, 1.3) and capsule != other,
		"M3-42: la cápsula de cada soldado mide 1,3 m y es suya")

	check(not perception.can_see(_enemy, _behind_mid), "M3-42: agachado tras 1,3 m, el enemigo no lo ve")
	check(_enemy.fire_control.line_blocker(_behind_mid) == LineOfFire.Blocker.WORLD,
		"M3-42: agachado tras 1,3 m, sin línea de tiro hacia él")
	check(not perception.can_see(_behind_mid, _enemy), "M3-42: agachado tras 1,3 m, él tampoco ve al enemigo")
	check(_ray_hits(_enemy, _behind_mid.global_position + Vector3.UP * Soldier.HEAD_HEIGHT) != _behind_mid,
		"M3-42: una bala a la altura de su cabeza de pie le pasa por encima")

	check(perception.can_see(_enemy, _behind_low), "M3-42: agachado tras 1,0 m, el enemigo lo ve")
	check(_enemy.fire_control.aim_point_for(_behind_low) == _behind_low.get_head_point()
		and _enemy.fire_control.line_blocker(_behind_low) == LineOfFire.Blocker.NONE,
		"M3-42: agachado tras 1,0 m, solo la cabeza al alcance")
	check(_ray_hits(_enemy, _behind_low.get_head_point()) == _behind_low,
		"M3-42: una bala a su cabeza lo alcanza")
	check(perception.can_see(_behind_low, _enemy)
		and _behind_low.fire_control.line_blocker(_enemy) == LineOfFire.Blocker.NONE,
		"M3-42: agachado tras 1,0 m, ve al enemigo y tiene línea de tiro")

	_behind_mid.posture.request(Posture.Stance.STANDING)
	await _h.wait_physics(TRANSITION_TICKS + 2)
	check(not _behind_mid.posture.is_crouched() and is_equal_approx(capsule.height, 1.8),
		"M3-42: de pie otra vez, cápsula de 1,8 m")
	check(perception.can_see(_enemy, _behind_mid) and perception.can_see(_behind_mid, _enemy),
		"M3-42: de pie, vuelven a verse")


# --- M3-43: transición, fuego y movimiento ----------------------------------------------------

func _check_transition_and_fire() -> void:
	_behind_low.posture.request(Posture.Stance.CROUCHED)
	var start := _lab.clock.tick
	var applied_tick := -1
	for frame in TRANSITION_TICKS + 5:
		await tree.physics_frame
		if applied_tick < 0 and _behind_low.posture.is_crouched():
			applied_tick = _lab.clock.tick
	check(applied_tick - start >= TRANSITION_TICKS and applied_tick - start <= TRANSITION_TICKS + 1,
		"M3-43: agacharse tarda 0,4 s (%d ticks)" % (applied_tick - start))

	var shots: Array[int] = []
	_behind_low.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void: shots.append(_lab.clock.tick))
	_behind_low.attack(_enemy)
	# Tres impactos lo abaten: se cambia de postura tras el primer disparo.
	for frame in ATTACK_FRAMES:
		if not shots.is_empty():
			break
		await tree.physics_frame
	check(not shots.is_empty(), "M3-43: agachado tras 1,0 m dispara (%d disparos)" % shots.size())

	_behind_low.posture.request(Posture.Stance.STANDING)
	var change_start := _lab.clock.tick
	var shots_before := shots.size()
	await _h.wait_physics(TRANSITION_TICKS - 1)
	check(shots.size() == shots_before and _behind_low.posture.is_transitioning(),
		"M3-43: durante la transición no sale ningún disparo")
	check(_behind_low.fire_control.is_attacking, "M3-43: la transición no termina el ataque")
	for frame in ATTACK_FRAMES:
		if shots.size() > shots_before:
			break
		await tree.physics_frame
	check(shots.size() > shots_before and shots[shots_before] >= change_start + TRANSITION_TICKS,
		"M3-43: de pie vuelve a disparar al terminar la transición")


func _check_move_stands_up() -> void:
	await _crouch([_behind_mid] as Array[Soldier])
	var destination := Vector3(-6, 0, -16)
	var actor_ids: Array[String] = [_behind_mid.entity_id]
	var result := _lab.dispatcher.submit(_h.command(Command.Kind.MOVE, actor_ids, destination))
	check(result.accepted_actor_ids.size() == 1, "M3-43: MOVE aceptado a un agachado")
	await tree.physics_frame
	await tree.physics_frame
	# D120: primero se levanta (0,4 s) sin desplazarse; luego anda.
	var start_position := _behind_mid.global_position
	check(_behind_mid.posture.is_rising_to_move(), "M3-43: al moverse empieza a levantarse")
	_behind_mid.posture.request(Posture.Stance.CROUCHED)
	await tree.physics_frame
	check(_behind_mid.posture.target_stance == Posture.Stance.STANDING, "M3-43: en marcha no acepta agacharse")
	var rise_frames := 0
	while _behind_mid.posture.is_crouched() and rise_frames < 60:
		await tree.physics_frame
		rise_frames += 1
	check(not _behind_mid.posture.is_crouched() and GroundMath.flat_distance(_behind_mid.global_position, start_position) < 0.01,
		"M3-43: se pone de pie en el sitio (%d ticks)" % rise_frames)
	for frame in ARRIVE_TIMEOUT_FRAMES:
		if not _behind_mid.locomotion.is_moving:
			break
		await tree.physics_frame
	check(GroundMath.flat_distance(_behind_mid.global_position, destination) < 0.5,
		"M3-43: llega a su destino")
	check(absf(_behind_mid.global_position.y) < 0.1, "M3-43: los pies siguen en el suelo (y = %.2f)" % _behind_mid.global_position.y)

	await _crouch([_behind_mid] as Array[Soldier])
	check(absf(_behind_mid.global_position.y) < 0.1, "M3-43: agachado no se hunde ni flota (y = %.2f)" % _behind_mid.global_position.y)
	_lab.damage.apply(_lab.damage.new_event("test", _behind_mid.entity_id, _behind_mid.get_center(),
		"bullet", 1000.0, _lab.clock.tick))
	await tree.physics_frame
	check(not _behind_mid.is_capable() and _behind_mid.body_mesh.scale == Vector3.ONE,
		"M3-43: abatido agachado, el cuerpo queda tumbado a tamaño normal")


# --- M3-44 y M3-45: postura autónoma ----------------------------------------------------------

## Pone a `unit` en el puesto más cercano a donde está (reservado con TAKE_COVER) y a los
## demás azules en alto el fuego. El rojo, en alto el fuego: es un blanco quieto. Al llegar
## mira al rojo: quien lo haría (AutonomousCover, D069) está apagado.
func _hold_post(unit: Soldier) -> CoverCandidate:
	var post: CoverCandidate = null
	for candidate in _lab.cover.candidates_near(unit.global_position, NEAR_RADIUS, unit.global_position):
		if post == null or candidate.position.distance_to(unit.global_position) < post.position.distance_to(unit.global_position):
			post = candidate
	var actor_ids: Array[String] = [unit.entity_id]
	_lab.dispatcher.submit(_h.command(Command.Kind.TAKE_COVER, actor_ids, Vector3.ZERO, post.candidate_id))
	for other: Soldier in [_behind_mid, _behind_low, _enemy]:
		if other != unit:
			var ids: Array[String] = [other.entity_id]
			var command := _lab.dispatcher.create_command(Command.Kind.SET_FIRE_STANCE, "test", other.faction_id, ids)
			command.parameters = {Command.STANCE_PARAMETER: Soldier.FireStance.HOLD_FIRE}
			_lab.dispatcher.submit(command)
	for frame in ARRIVE_TIMEOUT_FRAMES:
		if not unit.locomotion.is_moving:
			break
		await tree.physics_frame
	unit.face(_enemy.global_position - unit.global_position)
	return post


## Postura de `unit` en cada disparo que haga.
func _shot_stances(unit: Soldier) -> Array[Posture.Stance]:
	var stances: Array[Posture.Stance] = []
	unit.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void: stances.append(unit.posture.stance))
	return stances


func _check_pop_up_behind_mid_wall() -> void:
	var post := await _hold_post(_behind_mid)
	check(_lab.postures.cover_height(post, _behind_mid.get_world_3d().direct_space_state) == PostureController.CoverHeight.MID,
		"M3-44: la pared de 1,3 m cuenta como de media altura")
	var stances := _shot_stances(_behind_mid)
	# Llega de pie, ve al rojo y le dispara así: agachado no tendría línea.
	await _until_down(_enemy)
	check(not stances.is_empty() and not _enemy.is_capable(),
		"M3-44: de pie, dispara al rojo hasta abatirlo (%d disparos)" % stances.size())
	# F6-4 (D276): se mira una ventana de una observación entera y un segundo, no un instante: el primer
	# disparo con prisa cambia cuándo cae el rojo, y con él la fase del ciclo de incorporarse a observar
	# (D092, OBSERVE_SECONDS).
	var crouched_in_post := false
	for frame in roundi((PostureController.OBSERVE_SECONDS + 1.0) * SimulationClock.TICKS_PER_SECOND):
		await tree.physics_frame
		crouched_in_post = crouched_in_post or (_lab.cover.is_in_cover(_behind_mid) and _behind_mid.posture.is_crouched())
	check(crouched_in_post,
		"M3-44: sin blanco, se agacha en su puesto (al final: a cubierto %s, agachado %s; %s)" % [_lab.cover.is_in_cover(_behind_mid),
			_behind_mid.posture.is_crouched(), Hud.activity(_behind_mid, _lab.cover)])
	for frame in ENGAGE_TIMEOUT_FRAMES:
		if _lab.postures.observe_count > 0:
			break
		await tree.physics_frame
	check(_lab.postures.observe_count > 0, "M3-44: agachado, se incorpora a observar")
	await _h.wait_physics(roundi(PostureController.OBSERVE_SECONDS * 60) + TRANSITION_TICKS + 15)
	check(_behind_mid.posture.is_crouched() or _behind_mid.posture.is_transitioning(),
		"M3-44: tras observar sin ver a nadie, vuelve a agacharse")

	# Un rojo nuevo, que agachado no puede ver: solo lo encuentra al incorporarse.
	var second := _lab.spawn_soldier(LabField.HOSTILE_FACTION_ID, LabPosture.HOSTILE_POSITION, Vector3.FORWARD)
	var ids: Array[String] = [second.entity_id]
	var hold := _lab.dispatcher.create_command(Command.Kind.SET_FIRE_STANCE, "test", second.faction_id, ids)
	hold.parameters = {Command.STANCE_PARAMETER: Soldier.FireStance.HOLD_FIRE}
	_lab.dispatcher.submit(hold)
	var before := stances.size()
	var observed := _lab.postures.observe_count
	# Puede pillarle ya en una observación empezada (la fase del ciclo depende de cuándo cayó el primero,
	# F6-4): también lo encuentra al incorporarse.
	var observing_at_spawn := _lab.postures.is_observing(_behind_mid)
	await _until_down(second)
	check(not second.is_capable() and stances.size() > before and (_lab.postures.observe_count > observed or observing_at_spawn),
		"M3-44: al incorporarse ve al rojo nuevo y lo abate (%d disparos)" % (stances.size() - before))
	check(stances.all(func(stance: Posture.Stance) -> bool: return stance == Posture.Stance.STANDING),
		"M3-44: todos los disparos, de pie")


func _until_down(unit: Soldier) -> void:
	for frame in ENGAGE_TIMEOUT_FRAMES:
		if not unit.is_capable():
			return
		await tree.physics_frame


func _check_pinned_stays_down() -> void:
	var stances := _shot_stances(_behind_mid)
	# Presión desde el principio: inmovilizado al llegar a su puesto.
	_lab.suppression.add_pressure(_behind_mid, 1.0)
	await _hold_post(_behind_mid)
	var stood := false
	var shots_after := 0
	for frame in PINNED_FRAMES:
		_lab.suppression.add_pressure(_behind_mid, 1.0)
		await tree.physics_frame
		if frame == TRANSITION_TICKS + PerceptionService.SCAN_INTERVAL_TICKS * 2:
			shots_after = stances.size()
		if frame > TRANSITION_TICKS + PerceptionService.SCAN_INTERVAL_TICKS * 2:
			stood = stood or not _behind_mid.posture.is_crouched()
	check(_behind_mid.suppression.is_pinned(), "M3-44: inmovilizado en su puesto")
	check(not stood and stances.size() == shots_after,
		"M3-44: inmovilizado, se agacha y no se incorpora ni dispara en %d s" % (PINNED_FRAMES / 60))
	check(Hud.describe(_behind_mid, _lab.cover, null, null, null, _lab.postures).contains("agachado"),
		"M3-44: la ficha dice «agachado»")


func _check_fire_crouched_behind_low_wall() -> void:
	var post := await _hold_post(_behind_low)
	check(_lab.postures.cover_height(post, _behind_low.get_world_3d().direct_space_state) == PostureController.CoverHeight.LOW,
		"M3-45: la pared de 1,0 m cuenta como baja")
	var stances := _shot_stances(_behind_low)
	for frame in ENGAGE_TIMEOUT_FRAMES:
		if not _enemy.is_capable():
			break
		await tree.physics_frame
	check(not stances.is_empty() and not _enemy.is_capable(),
		"M3-45: tras 1,0 m abate al rojo (%d disparos)" % stances.size())
	var crouched := stances.filter(func(stance: Posture.Stance) -> bool: return stance == Posture.Stance.CROUCHED).size()
	check(crouched == stances.size(), "M3-45: dispara agachado (%d de %d disparos)" % [crouched, stances.size()])
	check(_lab.postures.observe_count == 0, "M3-45: no se incorpora a observar tras una pared baja")


# --- M3-48 y M3-49: ajuste de la etapa 3 (D091) ----------------------------------------------

func _hold_fire(unit: Soldier) -> void:
	var ids: Array[String] = [unit.entity_id]
	var command := _lab.dispatcher.create_command(Command.Kind.SET_FIRE_STANCE, "test", unit.faction_id, ids)
	command.parameters = {Command.STANCE_PARAMETER: Soldier.FireStance.HOLD_FIRE}
	_lab.dispatcher.submit(command)


## En alto el fuego tras la pared media: ve al rojo, lo recuerda y, mientras lo recuerda,
## vuelve a incorporarse cada 1–2 s en vez de cada 3–6 s. `suppressed` (M3-49b): con
## supresión moderada, cada 2–4 s; antes de corregir el límite del ritmo de alerta (D095),
## cada barrido volvía a aplazar la observación.
func _check_alert_observes_sooner(suppressed: bool = false) -> void:
	_hold_fire(_behind_mid)
	await _hold_post(_behind_mid)
	var starts: Array[int] = []
	var last_count := _lab.postures.observe_count
	var factor := PostureController.SUPPRESSED_INTERVAL_FACTOR if suppressed else 1.0
	var id := "M3-49b" if suppressed else "M3-49"
	for frame in ALERT_FRAMES:
		if suppressed and _behind_mid.suppression.value < 0.5:
			_lab.suppression.add_pressure(_behind_mid, 0.5 - _behind_mid.suppression.value)
		await tree.physics_frame
		if _lab.postures.observe_count > last_count:
			last_count = _lab.postures.observe_count
			if not _behind_mid.memory.records().is_empty():
				starts.append(_lab.clock.tick)
	check(not _behind_mid.memory.records().is_empty(), "%s: recuerda al rojo que vio al incorporarse" % id)
	if suppressed:
		check(_behind_mid.suppression.is_suppressed() and not _behind_mid.suppression.is_pinned(),
			"M3-49b: suprimido sin inmovilizar")
	var max_gap := 0
	for i in range(1, starts.size()):
		max_gap = maxi(max_gap, starts[i] - starts[i - 1])
	# Observar (2 s) + intervalo de alerta (≤ 2 s, × 2 suprimido) + un barrido y la transición de margen.
	var limit := roundi((PostureController.OBSERVE_SECONDS + PostureController.ALERT_INTERVAL_MAX_SECONDS * factor) * 60) \
		+ PerceptionService.SCAN_INTERVAL_TICKS + TRANSITION_TICKS
	check(starts.size() >= 3 and max_gap <= limit,
		"%s: con el rojo en la memoria observa a menudo (%d veces en %d s, hueco máximo %.1f s, límite %.1f s)" % [
			id, starts.size(), ALERT_FRAMES / 60, max_gap / 60.0, limit / 60.0])


## Tras la pared alta no ve ni de pie: sin recordar a nadie, se asoma a mirar, encuentra al
## rojo y lo abate.
func _check_observe_peek_behind_high_wall() -> void:
	_lab.peek.enabled = true
	_behind_mid.global_position = Vector3(LabPosture.HIGH_WALL_X, 0, LabPosture.POST_Z)
	var post := await _hold_post(_behind_mid)
	check(_lab.postures.cover_height(post, _behind_mid.get_world_3d().direct_space_state) == PostureController.CoverHeight.HIGH,
		"M3-48: la pared de 2,5 m cuenta como alta")
	check(_behind_mid.memory.records().is_empty(), "M3-48: desde el puesto no ve al rojo")
	for frame in ENGAGE_TIMEOUT_FRAMES:
		if _lab.peek.observe_count > 0:
			break
		await tree.physics_frame
	check(_lab.peek.observe_count > 0, "M3-48: se asoma a observar sin recordar a nadie")
	await _until_down(_enemy)
	check(not _enemy.is_capable(), "M3-48: asomado, ve al rojo y lo abate")
	for frame in ARRIVE_TIMEOUT_FRAMES:
		if not _lab.peek.is_peeking(_behind_mid.entity_id):
			break
		await tree.physics_frame
	check(not _lab.peek.is_peeking(_behind_mid.entity_id) and _lab.cover.is_in_cover(_behind_mid),
		"M3-48: vuelve a su puesto tras la pared alta")


## Una pantalla de 1,5 m a 9 m delante de la pared baja: agachado, ni ve al rojo ni el rojo
## le ve la cabeza (lo que pasaba en el campo, D092). Solo obstáculo de vista: no es cobertura
## ni se cruza, así que no hace falta rehacer puestos ni rutas.
func _check_low_wall_screened() -> void:
	_lab._add_box("Screen", Vector3(4, 0.75, -1.5), Vector3(8, 1.5, 0.6), 0.0, LabField.MID_COLOR, false)
	# La postura autónoma, en pausa mientras se comprueba la vista agachado.
	_lab.postures.enabled = false
	var post := await _hold_post(_behind_low)
	await _crouch([_behind_low] as Array[Soldier])
	check(_lab.postures.cover_height(post, _behind_low.get_world_3d().direct_space_state) == PostureController.CoverHeight.LOW,
		"M3-50: la pared de 1,0 m sigue contando como baja")
	check(not _lab.perception.can_see(_behind_low, _enemy) and not _lab.perception.can_see(_enemy, _behind_low),
		"M3-50: agachado tras la pared baja y la pantalla, ni ve ni lo ven")
	# JUG-053 (D237): de camino al puesto, de pie, ya había visto al rojo y seguía disparándole
	# (se levantaba para tirar, no para observar). La comprobación pasaba porque al vaciar el
	# cargador (30 disparos) recargaba y entonces observaba; con la bala en la cabeza mortal el rojo
	# cae antes. Para medir lo que dice el caso («sin nadie a la vista»), empieza sin recordarlo.
	_behind_low.fire_control.cancel(OrderOutcome.Kind.CANCELLED)
	_behind_low.memory.forget(_enemy.entity_id)
	_lab.postures.enabled = true
	var stances := _shot_stances(_behind_low)
	await _until_down(_enemy)
	check(_lab.postures.observe_count > 0, "M3-50: sin nadie a la vista, se incorpora a observar")
	check(not _enemy.is_capable() and not stances.is_empty(),
		"M3-50: de pie ve al rojo por encima de la pantalla y lo abate (%d disparos)" % stances.size())


## Primer soldado que cruza un rayo desde la boca del arma de `from` hasta `point`, o null.
func _ray_hits(from: Soldier, point: Vector3) -> Soldier:
	var exclude: Array[RID] = [from.get_rid()]
	var hit := LineOfFire.cast(from.get_world_3d().direct_space_state, from.get_muzzle_point(), point + (point - from.get_muzzle_point()).normalized() * 2.0, exclude)
	return null if hit.is_empty() else hit["collider"] as Soldier
