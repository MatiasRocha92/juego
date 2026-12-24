extends TestSuite

## JUG-021 (F2-3): disparando en marcha el cuerpo mira al blanco y no hacia donde camina; las
## piernas se giran hacia la marcha (StrideTwist) y el torso lo deshace.
## - ST-01: la suela apoyada patina mucho menos que sin el giro.
## - ST-02: el fusil sigue apuntando igual que sin el giro.
## - ST-03: caminando de frente no gira nada.
## Laboratorio de posturas, como test_moving_fire: el rojo B-SOL-01 en (0, 0, 20), con alto el
## fuego; un azul nuevo avanza por x = 14 y le dispara caminando.

const LAB_POSTURE_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const TOUGH_HEALTH: float = 100000.0
const SOUTH: Vector3 = Vector3(14, 0, -8)
const NORTH: Vector3 = Vector3(14, 0, 8)
## Suela apoyada: talón o punta a menos de esto de la altura más baja que alcanzan. Como se midió
## la velocidad de paso de los clips de captura (D207, `tools/probe_slip.gd`). En el tobillo no: al
## rodar del talón a la punta sube y avanza aunque la suela no patine (andando recto, ≈ 0,27 m/s).
const CONTACT_HEIGHT: float = 0.005
## Solo cuentan los cuadros con el blanco al menos así de desviado de la marcha.
const MIN_OFF_DEGREES: float = 20.0
const FRAMES: int = 150

var _h: LabHarness
var _lab: Lab


func _init() -> void:
	# Se miden los pies cuadro a cuadro (D194: a 30 Hz el cuerpo avanza sin la pose).
	full_rate_animation = true


func run() -> void:
	_h = LabHarness.new(tree, LAB_POSTURE_SCENE)
	var twisted := await _walk_and_fire(true)
	var plain := await _walk_and_fire(false)
	StrideTwist.enabled = true
	check(twisted["frames"] >= 40 and plain["frames"] >= 40,
		"ST-01: dispara en marcha con el blanco desviado (%d y %d cuadros, ángulo medio %.0f°)" % [
			twisted["frames"], plain["frames"], twisted["off"]])
	check(twisted["yaw"] >= MIN_OFF_DEGREES - 3.0 and absf(twisted["yaw"] - twisted["off"]) <= 6.0 and plain["yaw"] == 0.0,
		"ST-01: las piernas se giran hacia la marcha lo que se desvía el cuerpo (giro medio %.1f°, desvío %.1f°)" % [
			twisted["yaw"], twisted["off"]])
	check(twisted["slip"] <= 0.25 and twisted["slip"] <= plain["slip"] * 0.5,
		"ST-01: la suela apoyada se desliza %.2f m/s (sin el giro, %.2f m/s)" % [twisted["slip"], plain["slip"]])
	check(absf(twisted["aim"] - plain["aim"]) <= 3.0 and twisted["aim"] <= 12.0,
		"ST-02: el fusil apunta al blanco igual que sin el giro (desvío medio %.1f°; sin el giro, %.1f°)" % [
			twisted["aim"], plain["aim"]])
	await _check_straight()
	await _h.dispose()


func _open() -> void:
	_lab = await _h.open()
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_fire.enabled = true
	_lab.postures.enabled = false
	_lab.autonomous_cover.enabled = false
	_lab.peek.enabled = false
	_lab.contact_search.enabled = false
	var enemy := _lab.registry.get_entity("B-SOL-01") as Soldier
	enemy.health.max_health = TOUGH_HEALTH
	enemy.health.current = TOUGH_HEALTH
	_hold_fire(["A-SOL-01", "A-SOL-02"], Lab.FACTION_ID)
	_hold_fire([enemy.entity_id], LabField.HOSTILE_FACTION_ID)


func _hold_fire(ids: Array[String], faction_id: String) -> void:
	var command := _h.command(Command.Kind.SET_FIRE_STANCE, ids, Vector3.ZERO, "", faction_id)
	command.parameters = {Command.STANCE_PARAMETER: Soldier.FireStance.HOLD_FIRE}
	_lab.dispatcher.submit(command)


## Avanza al norte disparando en marcha; promedia, en los cuadros con el blanco desviado, el
## giro de las piernas, el desvío, cuánto patina el pie apoyado y cuánto se desvía el fusil.
func _walk_and_fire(twist: bool) -> Dictionary:
	StrideTwist.enabled = twist
	await _open()
	var enemy := _lab.registry.get_entity("B-SOL-01") as Soldier
	var walker := _lab.spawn_soldier(Lab.FACTION_ID, SOUTH, Vector3.BACK)
	await _h.wait_physics(30)
	var ids: Array[String] = [walker.entity_id]
	_lab.dispatcher.submit(_h.command(Command.Kind.MOVE, ids, NORTH))
	var probe := FeetProbe.new(walker)
	var samples: Array = []
	var yaw := 0.0
	var off := 0.0
	var aim := 0.0
	for i in FRAMES * 6:
		await tree.process_frame
		if samples.size() >= FRAMES:
			break
		var velocity := walker.visual().measured_velocity()
		var travel_off := rad_to_deg(absf(walker.get_facing().signed_angle_to(velocity.normalized(), Vector3.UP))) \
			if velocity.length() > 0.5 else 0.0
		if not walker.fire_control.is_firing_on_move() or walker.visual().active_animation() != "walk_aim" \
				or travel_off < MIN_OFF_DEGREES:
			samples.append(null)
			continue
		yaw += absf(walker.visual().stride_twist().yaw_degrees())
		off += travel_off
		aim += _aim_error(walker, enemy)
		samples.append(probe.feet.duplicate())
	var frames := samples.filter(func(s) -> bool: return s != null).size()
	var result := {"frames": frames, "yaw": yaw / maxf(frames, 1), "off": off / maxf(frames, 1),
		"aim": aim / maxf(frames, 1), "slip": _slip(samples)}
	await _h.close_lab()
	return result


## Ángulo (°, en planta) entre el cañón (de la culata a la boca) y la dirección al blanco.
func _aim_error(walker: Soldier, enemy: Soldier) -> float:
	var prop := walker.visual().weapon_prop()
	var muzzle := prop.muzzle_point()
	var barrel := GroundMath.flat(muzzle - prop.global_position)
	var toward := GroundMath.flat(enemy.get_aim_point() - muzzle)
	return rad_to_deg(barrel.angle_to(toward))


## Velocidad media (m/s) de los puntos de la suela apoyados entre cuadros seguidos medidos.
func _slip(samples: Array) -> float:
	var floor_y := INF
	for feet in samples:
		if feet != null:
			for point: Vector3 in feet:
				floor_y = minf(floor_y, point.y)
	var slip := 0.0
	var planted := 0
	for i in range(1, samples.size()):
		var before = samples[i - 1]
		var now = samples[i]
		if before == null or now == null:
			continue
		for foot in now.size():
			if before[foot].y < floor_y + CONTACT_HEIGHT and now[foot].y < floor_y + CONTACT_HEIGHT:
				slip += GroundMath.flat(now[foot] - before[foot]).length()
				planted += 1
	return slip / maxf(planted, 1) * 60.0


## Talones y puntas de las suelas (FootPlant.SOLES_DATA) en el mundo con la pose ya modificada:
## Godot solo la deja leer al emitir `skeleton_updated` (como la siguen los BoneAttachment3D).
class FeetProbe:
	var feet: Array[Vector3] = []
	var _skeleton: Skeleton3D
	var _bones: Array[int] = []
	var _points: Array[Vector3] = []

	func _init(unit: Soldier) -> void:
		_skeleton = unit.visual().find_child("Skeleton3D", true, false) as Skeleton3D
		var soles: Dictionary = FootPlant.SOLES_DATA[unit.faction_id]["soles"]
		for bone_name: String in ["Foot.L", "Foot.R"]:
			for point: Array in soles[bone_name]:
				_bones.append(_skeleton.find_bone(bone_name))
				_points.append(Vector3(point[0], point[1], point[2]))
				feet.append(Vector3.ZERO)
		_skeleton.skeleton_updated.connect(_read)

	func _read() -> void:
		for i in _bones.size():
			feet[i] = _skeleton.global_transform * (_skeleton.get_bone_global_pose(_bones[i]) * _points[i])


# --- ST-03: de frente no gira ---------------------------------------------------------------------

func _check_straight() -> void:
	await _open()
	var walker := _lab.spawn_soldier(Lab.FACTION_ID, Vector3(14, 0, -5), Vector3.BACK)
	await _h.wait_physics(30)
	# Hacia el sur: el rojo queda detrás y no dispara en marcha.
	walker.move_to(Vector3(14, 0, -25))
	await _h.wait_physics(TICKS)
	var worst := 0.0
	var moving := 0
	for i in 60:
		await tree.process_frame
		if walker.locomotion.is_moving and walker.visual().measured_speed() > 1.0:
			moving += 1
			worst = maxf(worst, absf(walker.visual().stride_twist().yaw_degrees()))
	check(moving >= 40 and worst <= 3.0, "ST-03: andando de frente las piernas no se giran (máx. %.1f°, %d cuadros)" % [worst, moving])
	await _h.close_lab()
