extends TestSuite

## JUG-032 (F2-4): recargar andando. Un azul que trota (clic) con el cargador casi vacío recarga
## sin pararse: baja al paso (`reload_carry_speed`), las piernas siguen su paso encarado y la capa
## de torso lleva `reload` al punto en que va la recarga de WeaponComponent; la cabeza no va a la
## culata. Al terminar vuelve al trote. Esprintando no recarga: espera a aflojar.
## Laboratorio de posturas, por el carril este (x = 14), sin enemigos que disparen ni a la vista.

const LAB_POSTURE_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const FROM: Vector3 = Vector3(14, 0, -22)
const TO: Vector3 = Vector3(14, 0, 8)
## Tiempo para frenar del trote al paso al empezar la recarga (inercia, D171).
const SETTLE_SECONDS: float = 0.6
## Cuadros del fundido de la capa que no cuentan.
const FADE_FRAMES: int = 15
const SPEED_SLACK: float = 0.05

var _h: LabHarness
var _lab: Lab


func run() -> void:
	_h = LabHarness.new(tree, LAB_POSTURE_SCENE)
	# La cámara del laboratorio está lejos: sin esto AimPose no actúa por tamaño en pantalla y
	# la comprobación de la cabeza no probaría nada.
	var lod := SoldierVisual.animation_lod_enabled
	SoldierVisual.animation_lod_enabled = false
	await _open()
	await _check_reload_walking("", Locomotion.MOVE_SPEED, "trote")
	await _h.close_lab()

	await _open()
	await _check_reload_walking(Command.GAIT_TACTICAL, Locomotion.TACTICAL_SPEED, "trote apuntando")
	await _h.close_lab()
	SoldierVisual.animation_lod_enabled = lod

	await _open()
	await _check_sprint_waits()
	await _h.close_lab()
	await _h.dispose()


func _open() -> void:
	_lab = await _h.open()
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_fire.enabled = false
	_lab.postures.enabled = false
	_lab.autonomous_cover.enabled = false
	_lab.peek.enabled = false
	_lab.contact_search.enabled = false


## AimPose con peso en algún cuadro de `frames` cuadros (control: trotando apuntando, sí).
func _face_weight(walker: Soldier, frames: int) -> float:
	var top := 0.0
	for i in frames:
		await tree.process_frame
		top = maxf(top, walker.visual().aim_pose().weight())
	return top


func _walker(parameters: Dictionary) -> Soldier:
	var walker := _lab.spawn_soldier(Lab.FACTION_ID, FROM, Vector3.BACK)
	await _h.wait_physics(30)
	var command := _h.command(Command.Kind.MOVE, [walker.entity_id] as Array[String], TO)
	command.parameters.merge(parameters)
	_lab.dispatcher.submit(command)
	# Ya en marcha, a su velocidad.
	await _h.wait_physics(TICKS + TICKS / 2)
	walker.weapon.rounds_in_magazine = 3
	return walker


func _check_reload_walking(gait: String, march_speed: float, label: String) -> void:
	var walker: Soldier = await _walker({Command.GAIT_PARAMETER: gait} if gait != "" else {})
	var trot_speed := GroundMath.flat(walker.velocity).length()
	if gait == Command.GAIT_TACTICAL:
		var before: float = await _face_weight(walker, 20)
		check(before >= 0.5, "RLW-02 (%s): control: antes de recargar la cabeza va a la culata (AimPose %.2f)" % [label, before])
	var skeleton := walker.visual().find_child("Skeleton3D", true, false) as Skeleton3D
	var layer := walker.visual().upper_layer()
	var prop := walker.visual().weapon_prop()
	var rest_magazine := prop.magazine_position() - prop.global_position
	# La pose con la capa y los modificadores solo se lee al emitir `skeleton_updated`.
	var state := {"frames": 0, "layered": 0, "legs": 0, "face": 0.0, "magazine": 0.0}
	var on_pose := func() -> void:
		if not walker.weapon.is_reloading():
			return
		state["frames"] += 1
		if state["frames"] <= FADE_FRAMES:
			return
		var visual := walker.visual()
		state["layered"] += 1 if layer.upper_clip() == &"reload" and layer.weight() >= 0.99 else 0
		state["legs"] += 1 if StringName(visual.active_animation()) in SoldierVisual.TWISTED_STRIDES else 0
		state["face"] = maxf(state["face"], visual.aim_pose().weight())
		state["magazine"] = maxf(state["magazine"],
			(prop.magazine_position() - prop.global_position).distance_to(rest_magazine))
	skeleton.skeleton_updated.connect(on_pose)
	check(walker.weapon.start_reload() and walker.weapon.is_reloading(),
		"RLW-01 (%s): empieza a recargar en marcha (a %.2f m/s)" % [label, trot_speed])
	var started := _lab.clock.tick
	var min_speed := INF
	var max_speed := 0.0
	var ticks := 0
	while walker.weapon.is_reloading() and ticks < 4 * TICKS:
		await tree.physics_frame
		ticks += 1
		var speed := GroundMath.flat(walker.velocity).length()
		min_speed = minf(min_speed, speed)
		if ticks > roundi(SETTLE_SECONDS * TICKS):
			max_speed = maxf(max_speed, speed)
	skeleton.skeleton_updated.disconnect(on_pose)
	var seconds := float(_lab.clock.tick - started) / TICKS
	var cap := walker.weapon.definition.reload_carry_speed
	check(not walker.weapon.is_reloading() and walker.weapon.rounds_in_magazine == walker.weapon.definition.magazine_size,
		"RLW-01 (%s): termina la recarga en %.2f s (la de siempre, %.1f s) con el cargador lleno" % [label, seconds, walker.weapon.definition.reload_seconds])
	check(walker.locomotion.is_moving and min_speed >= 0.8 * cap,
		"RLW-01 (%s): sin pararse (velocidad mínima %.2f m/s)" % [label, min_speed])
	check(max_speed <= cap + SPEED_SLACK, "RLW-01 (%s): al paso mientras recarga (%.2f m/s como mucho, tope %.1f)" % [label, max_speed, cap])
	var frames: int = state["frames"] - FADE_FRAMES
	check(frames > 0 and state["layered"] >= frames * 9 / 10,
		"RLW-02 (%s): el torso lleva «reload» en la capa (%d de %d cuadros)" % [label, state["layered"], frames])
	check(frames > 0 and state["legs"] == frames,
		"RLW-02 (%s): las piernas, un ciclo de pasos (%d de %d cuadros)" % [label, state["legs"], frames])
	check(float(state["face"]) == 0.0, "RLW-02 (%s): la cabeza no va a la culata (AimPose %.2f)" % [label, state["face"]])
	check(float(state["magazine"]) >= 0.10,
		"RLW-02 (%s): el cargador sale del fusil (se aparta %.2f m)" % [label, state["magazine"]])
	var top := 0.0
	for i in 2 * TICKS:
		await tree.physics_frame
		top = maxf(top, GroundMath.flat(walker.velocity).length())
	check(top >= march_speed - 0.2 and not layer.is_shown(),
		"RLW-03 (%s): después vuelve a su marcha (%.2f m/s) y apaga la capa" % [label, top])


func _check_sprint_waits() -> void:
	var walker: Soldier = await _walker({Command.SPRINT_PARAMETER: true})
	walker.weapon.start_reload()
	var reloaded_sprinting := false
	for i in TICKS:
		await tree.physics_frame
		reloaded_sprinting = reloaded_sprinting or (walker.weapon.is_reloading() and walker.locomotion.is_sprinting())
	check(not reloaded_sprinting and walker.weapon.is_waiting_to_reload() and walker.locomotion.is_sprinting(),
		"RLW-04: esprintando no recarga: espera")
	for i in 8 * TICKS:
		await tree.physics_frame
		if not walker.locomotion.is_moving and not walker.weapon.is_reloading() and not walker.weapon.is_waiting_to_reload():
			break
	check(walker.weapon.rounds_in_magazine == walker.weapon.definition.magazine_size,
		"RLW-04: y recarga al llegar (%d balas)" % walker.weapon.rounds_in_magazine)
