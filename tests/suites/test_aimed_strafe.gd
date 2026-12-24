extends TestSuite

## JUG-031 (F2-3): desplazarse apuntando. Prueba de aceptación del plan (§4.3): un soldado se
## desplaza de lado 5 m con el cañón sobre un blanco fijo, con un error de puntería medido bajo
## un umbral, mientras las piernas dan el paso lateral. Trotando apuntando (Mayús + clic) el
## fuego en marcha no tiene arco: de lado y hacia atrás, más despacio (FireControl.move_fire_pace).
## Laboratorio de posturas: el rojo B-SOL-01 al descubierto en (0, 0, 20), con vida de sobra y
## sin disparar; el resto, alto el fuego.

const LAB_POSTURE_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const TOUGH_HEALTH: float = 100000.0
## Paso lateral: de norte a sur por x = 14, con el blanco al oeste (90° de la marcha).
const SIDE_FROM: Vector3 = Vector3(14, 0, 22.5)
const SIDE_TO: Vector3 = Vector3(14, 0, 17.5)
## Hacia atrás: alejándose del blanco en línea recta (180° de la marcha).
const BACK_FROM: Vector3 = Vector3(6, 0, 10)
const BACK_TO: Vector3 = Vector3(8.572, 0, 5.713)
## Umbral del plan: el cañón (el fusil que se ve) a menos de esto de la línea al blanco.
const BARREL_ERROR_DEGREES: float = 5.0
## Cuadros tras empezar a disparar en marcha que no cuentan (giro del cuerpo y fundido del clip).
const SETTLE_FRAMES: int = 30
## Las piernas dan el paso del clip: StrideTwist apenas las gira.
const MAX_LEG_TWIST_DEGREES: float = 20.0
## Margen sobre el tope de paso (la evitación y el redondeo).
const SPEED_SLACK: float = 0.05

var _h: LabHarness
var _lab: Lab
var _enemy: Soldier


func run() -> void:
	_h = LabHarness.new(tree, LAB_POSTURE_SCENE)
	await _open()
	# El blanco, a 14 m al oeste del centro del recorrido: entre 80° y 100° de la marcha; el
	# paso, el de 80° como mucho.
	var nearest := 90.0 - rad_to_deg(atan2(2.5, 14.0))
	await _check_strafe("STRAFE-01: de lado", SIDE_FROM, SIDE_TO, SoldierVisual.WALK_AIM_SIDE_ANIMATIONS.values(),
		lerpf(FireControl.WALK_FIRE_SPEED, FireControl.WALK_FIRE_SIDE_SPEED,
			(nearest - FireControl.WALK_FIRE_FRONT_DEGREES) / (90.0 - FireControl.WALK_FIRE_FRONT_DEGREES)))
	await _h.close_lab()

	await _open()
	await _check_strafe("STRAFE-02: hacia atrás", BACK_FROM, BACK_TO, [SoldierVisual.WALK_AIM_BACK_ANIMATION],
		FireControl.WALK_FIRE_BACK_SPEED)
	await _h.close_lab()

	await _open()
	await _check_run_keeps_arc()
	await _h.close_lab()
	await _h.dispose()


func _open() -> void:
	_lab = await _h.open()
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_fire.enabled = true
	_lab.postures.enabled = false
	_lab.autonomous_cover.enabled = false
	_lab.peek.enabled = false
	_lab.contact_search.enabled = false
	_enemy = _lab.registry.get_entity("B-SOL-01") as Soldier
	_enemy.health.max_health = TOUGH_HEALTH
	_enemy.health.current = TOUGH_HEALTH
	_hold_fire(["A-SOL-01", "A-SOL-02"], Lab.FACTION_ID)
	_hold_fire([_enemy.entity_id], LabField.HOSTILE_FACTION_ID)


func _hold_fire(ids: Array[String], faction_id: String) -> void:
	var command := _h.command(Command.Kind.SET_FIRE_STANCE, ids, Vector3.ZERO, "", faction_id)
	command.parameters = {Command.STANCE_PARAMETER: Soldier.FireStance.HOLD_FIRE}
	_lab.dispatcher.submit(command)


func _move(walker: Soldier, to: Vector3, gait: String) -> CommandResult:
	var command := _h.command(Command.Kind.MOVE, [walker.entity_id] as Array[String], to)
	if gait != "":
		command.parameters[Command.GAIT_PARAMETER] = gait
	return _lab.dispatcher.submit(command)


## Ángulo (grados) entre el cañón del fusil que se ve (su eje +Z: el origen del modelo es el
## centro de su caja, por debajo del ánima, y boca menos origen se desvía ≈ 9°) y la línea de su
## boca al blanco.
func _barrel_error(walker: Soldier) -> float:
	var prop := walker.visual().weapon_prop()
	var muzzle := prop.muzzle_point()
	return rad_to_deg(prop.global_basis.z.normalized().angle_to((_enemy.get_aim_point() - muzzle).normalized()))


func _check_strafe(label: String, from: Vector3, to: Vector3, clips: Array, pace: float) -> void:
	# Mira al blanco desde el principio, como quien ya lo cubre.
	var walker := _lab.spawn_soldier(Lab.FACTION_ID, from, GroundMath.flat(_enemy.global_position - from).normalized())
	await _h.wait_physics(30)
	var result := _move(walker, to, Command.GAIT_TACTICAL)
	check(result.accepted_actor_ids == [walker.entity_id], "%s: orden aceptada (%s)" % [label, result.reason_by_actor])
	var skeleton := walker.visual().find_child("Skeleton3D", true, false) as Skeleton3D
	# La pose con modificadores (AimPose, StrideTwist) solo se lee al emitir `skeleton_updated`.
	var state := {"firing": 0, "error": 0.0, "clip": 0, "twist": 0.0, "samples": 0}
	var on_pose := func() -> void:
		if not walker.fire_control.is_firing_on_move():
			return
		state["firing"] += 1
		if state["firing"] <= SETTLE_FRAMES:
			return
		state["samples"] += 1
		state["error"] = maxf(state["error"], _barrel_error(walker))
		state["clip"] += 1 if StringName(walker.visual().active_animation()) in clips else 0
		state["twist"] = maxf(state["twist"], absf(walker.visual().stride_twist().yaw_degrees()))
	skeleton.skeleton_updated.connect(on_pose)
	var shots := [0]
	walker.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void:
		if walker.locomotion.is_moving:
			shots[0] += 1)
	var arrived := [false]
	walker.order_finished.connect(func(_id: String, kind: OrderOutcome.Kind) -> void:
		arrived[0] = kind == OrderOutcome.Kind.ARRIVED)
	var max_speed := 0.0
	var travelled := 0.0
	var last := walker.global_position
	for i in 12 * TICKS:
		await tree.physics_frame
		if walker.fire_control.is_firing_on_move():
			max_speed = maxf(max_speed, GroundMath.flat(walker.velocity).length())
			travelled += GroundMath.flat_distance(walker.global_position, last)
		last = walker.global_position
		if arrived[0]:
			break
	skeleton.skeleton_updated.disconnect(on_pose)
	var samples: int = state["samples"]
	check(arrived[0] and travelled >= 4.5 and shots[0] >= 5,
		"%s: recorre %.1f m disparando en marcha (%d disparos) y llega" % [label, travelled, shots[0]])
	check(samples > 0 and float(state["error"]) <= BARREL_ERROR_DEGREES,
		"%s: el cañón sobre el blanco (error máximo %.1f°, umbral %.1f°, %d cuadros)" % [label, state["error"], BARREL_ERROR_DEGREES, samples])
	check(samples > 0 and state["clip"] >= samples * 9 / 10,
		"%s: las piernas dan su paso: %s en %d de %d cuadros" % [label, clips, state["clip"], samples])
	check(float(state["twist"]) <= MAX_LEG_TWIST_DEGREES,
		"%s: sin retorcer la cadera (giro de piernas máximo %.1f°)" % [label, state["twist"]])
	check(max_speed <= pace + SPEED_SLACK,
		"%s: más despacio que de frente (%.2f m/s como mucho, tope %.2f)" % [label, max_speed, pace])


## Al trote normal (clic) el arco de D116 sigue: al enemigo de detrás no se le dispara.
func _check_run_keeps_arc() -> void:
	var walker := _lab.spawn_soldier(Lab.FACTION_ID, BACK_FROM, Vector3.FORWARD)
	await _h.wait_physics(30)
	_move(walker, BACK_TO, "")
	var firing := false
	for i in 3 * TICKS:
		await tree.physics_frame
		firing = firing or walker.fire_control.is_firing_on_move()
	check(not firing and walker.locomotion.gait == Locomotion.Gait.RUN,
		"STRAFE-03: al trote normal, con el enemigo detrás, no dispara en marcha")
