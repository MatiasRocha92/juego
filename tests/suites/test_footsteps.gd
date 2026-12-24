extends TestSuite

## JUG-082 (D269): oír pasos (HearingService), sin ver. Laboratorio de posturas: un rojo que escucha,
## de espaldas, y un azul que anda por detrás a distintas marchas; la IA apagada y los soldados del
## laboratorio lejos. Se mira la memoria del rojo (zonas «sound») y `footsteps_heard`.
## Dentro de AWARENESS_RADIUS (6 m) con línea limpia se percibe a cualquiera (vista): en abierto se
## prueba más lejos; de cerca, tras la pared alta (2,5 m), que tapa la vista.
## - FS-01: en abierto, a STEP_DISTANCE: andando (3,5 m/s, 10 m) lo oye; con paso sigiloso (1,2 m/s),
##   no.
## - FS-02: en abierto, al trote táctico (2,5 m/s, 6 m) a STEP_DISTANCE: no lo oye.
## - FS-03: tras la pared alta, a NEAR_WALL: andando lo oye (amortiguado: radio de la zona de
##   MUFFLED_UNCERTAINTY_PER_METER); con paso sigiloso, no; andando a FAR_WALL (el doble por la pared
##   pasa de 10 m), no.
## - FS-04: en abierto, esprintando a SPRINT_DISTANCE: lo oye.
## - FS-05: cada zona oída: sin identidad, no visible, a la altura de su suelo, dentro de su radio y
##   nunca en la posición del azul.
## - FS-06 (casa generada): un disparo de la planta de arriba se oye a la altura de esa planta.
## - FS-07 (JUG-197): la cuenta de paredes del oído es la función compartida `WallCount` (la misma que
##   usa el sonido del jugador) y da lo mismo que la cuenta original: 0 en abierto, 1 tras la pared alta,
##   tope MAX_WALLS + 1; el oído y el sonido no comparten la consulta.

const SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const PROCEDURAL_SCENE: PackedScene = preload("res://content/maps/labs/lab_procedural.tscn")
const HEIGHT_SEED: int = 1
const OPEN_X: float = 14.0
const STEP_DISTANCE: float = 8.0
const NEAR_WALL: float = 2.2
const FAR_WALL: float = 6.0
const SPRINT_DISTANCE: float = 15.0
const PATH_HALF: float = 3.0
const WALK_TIMEOUT_FRAMES: int = 60 * 8
const FAR_AWAY: Vector3 = Vector3(-18, 0, 28)

var _h: LabHarness
var _lab: Lab


func run() -> void:
	_h = LabHarness.new(tree, SCENE)
	var zones: Array[String] = []
	var walk := await _case(OPEN_X, STEP_DISTANCE, {}, zones)
	var sneak := await _case(OPEN_X, STEP_DISTANCE, {Command.GAIT_PARAMETER: Command.GAIT_STEALTH}, zones)
	check(walk >= 1 and sneak == 0, "FS-01: en abierto a %.0f m: andando lo oye (%d zonas), con paso sigiloso no (%d)" % [
		STEP_DISTANCE, walk, sneak])
	var trot := await _case(OPEN_X, STEP_DISTANCE, {Command.GAIT_PARAMETER: Command.GAIT_TACTICAL}, zones)
	check(trot == 0, "FS-02: en abierto a %.0f m, al trote táctico no lo oye (%d zonas)" % [STEP_DISTANCE, trot])
	var near := await _case(LabPosture.HIGH_WALL_X, NEAR_WALL, {}, zones, true)
	var near_sneak := await _case(LabPosture.HIGH_WALL_X, NEAR_WALL, {Command.GAIT_PARAMETER: Command.GAIT_STEALTH}, zones)
	var far := await _case(LabPosture.HIGH_WALL_X, FAR_WALL, {}, zones)
	check(near >= 1 and near_sneak == 0 and far == 0,
		"FS-03: tras la pared alta: andando a %.1f m lo oye amortiguado (%d), con paso sigiloso no (%d), andando a %.0f m no (%d)" % [
			NEAR_WALL, near, near_sneak, FAR_WALL, far])
	var sprint := await _case(OPEN_X, SPRINT_DISTANCE, {Command.SPRINT_PARAMETER: true}, zones)
	check(sprint >= 1, "FS-04: en abierto a %.0f m, esprintando lo oye (%d zonas)" % [SPRINT_DISTANCE, sprint])
	check(not zones.is_empty() and zones.filter(func(z: String) -> bool: return not z.begins_with("bien")).is_empty(),
		"FS-05: zonas sin identidad, no visibles, a la altura del suelo, dentro de su radio y nunca en su posición (%s)" % "; ".join(zones))
	await _h.dispose()
	await _check_height()
	await _check_shared_walls()


## FS-06: en una casa generada de dos plantas, un azul arriba dispara (suprime un punto de su
## habitación) y un rojo abajo, que no lo ve, lo oye: la zona queda a la altura de la planta de arriba.
func _check_height() -> void:
	var h := LabHarness.new(tree, PROCEDURAL_SCENE)
	LabProcedural.house_seed = HEIGHT_SEED
	var lab := await h.open() as LabProcedural
	lab.autonomous_fire.enabled = false
	lab.autonomous_cover.enabled = false
	lab.peek.enabled = false
	var building := lab.building
	var upper := ""
	var lower := ""
	for room_id in building.room_ids():
		if building.room(room_id).level == 1 and upper.is_empty() and not room_id.ends_with("_hall"):
			upper = room_id
		if building.room(room_id).level == 0 and lower.is_empty() and not room_id.ends_with("_hall"):
			lower = room_id
	var map := building.get_world_3d().navigation_map
	var up_spot := NavigationServer3D.map_get_closest_point(map, building.to_global(building.room(upper).bounds.get_center()))
	var down_spot := NavigationServer3D.map_get_closest_point(map, building.to_global(building.room(lower).bounds.get_center()))
	var shooter := lab.spawn_soldier(Lab.FACTION_ID, up_spot)
	var listener := lab.spawn_soldier(LabField.HOSTILE_FACTION_ID, down_spot)
	await h.wait_physics(20)
	var command := lab.dispatcher.create_command(Command.Kind.SUPPRESS, "test", Lab.FACTION_ID, [shooter.entity_id] as Array[String],
		shooter.global_position + shooter.get_facing() * 2.0)
	command.parameters = {Command.SECONDS_PARAMETER: 2.0}
	lab.dispatcher.submit(command)
	await h.wait_physics(150)
	var heights: Array[float] = []
	for record in listener.memory.records():
		if record.source == "sound":
			heights.append(record.last_position.y)
	var ok := not heights.is_empty() and listener.memory.get_record(shooter.entity_id) == null
	for y in heights:
		ok = ok and absf(y - shooter.global_position.y) < 0.05
	check(ok, "FS-06: un disparo de la planta de arriba se oye a esa altura (%s; tirador a %.2f, oyente a %.2f)" % [
		heights, shooter.global_position.y, listener.global_position.y])
	await h.close_lab()
	await h.dispose()
	LabProcedural.house_seed = -1


## Un azul anda por detrás del rojo de `x - PATH_HALF` a `x + PATH_HALF`, a `distance` m (al otro lado
## de la pared si `x` es la de la pared alta). Devuelve cuántas zonas de pasos escribió en el rojo y
## añade a `zones` lo comprobado de cada una. Con `muffled`, el radio debe ser el amortiguado.
func _case(x: float, distance: float, gait: Dictionary, zones: Array[String], muffled: bool = false) -> int:
	_lab = await _h.open()
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_fire.enabled = false
	_lab.autonomous_cover.enabled = false
	_lab.postures.enabled = false
	_lab.peek.enabled = false
	for unit in _lab.units.duplicate():
		unit.global_position = FAR_AWAY + Vector3(_lab.units.find(unit) * 2.0, 0, 0)
	var listener := _lab.spawn_soldier(LabField.HOSTILE_FACTION_ID, Vector3(x, 0, LabPosture.POST_Z), Vector3.FORWARD)
	var path_z := LabPosture.POST_Z + distance
	var walker := _lab.spawn_soldier(Lab.FACTION_ID, Vector3(x - PATH_HALF, 0, path_z), Vector3.RIGHT)
	await _h.wait_physics(20)
	listener.face(Vector3.FORWARD)
	var heard_before := _lab.hearing.footsteps_heard
	var command := _lab.dispatcher.create_command(Command.Kind.MOVE, "test", Lab.FACTION_ID, [walker.entity_id] as Array[String],
		Vector3(x + PATH_HALF, 0, path_z))
	command.parameters = gait.duplicate()
	_lab.dispatcher.submit(command)
	var seen := false
	var count := 0
	var written: Dictionary = {}
	for frame in WALK_TIMEOUT_FRAMES:
		await tree.physics_frame
		seen = seen or listener.memory.get_record(walker.entity_id) != null
		for record in listener.memory.records():
			# Cada zona, una vez por cada vez que se escribe (en el mismo paso: el azul apenas se movió).
			if record.source != "sound" or int(written.get(record.key, -1)) == record.observed_tick:
				continue
			written[record.key] = record.observed_tick
			var radius := GroundMath.flat_distance(listener.global_position, walker.global_position) \
				* (HearingService.MUFFLED_UNCERTAINTY_PER_METER if muffled else HearingService.UNCERTAINTY_PER_METER)
			var error := GroundMath.flat_distance(record.last_position, walker.global_position)
			var ok := record.entity_id.is_empty() and not record.is_visible and absf(record.last_position.y - walker.global_position.y) < 0.05 \
				and error > 0.01 and error <= record.uncertainty + 0.5 and record.uncertainty <= radius + 1.0
			zones.append("%s: error %.2f m, radio %.2f (máx. %.2f), altura %.2f" % ["bien" if ok else "MAL", error, record.uncertainty,
				radius, record.last_position.y])
		if not walker.locomotion.is_moving and frame > 30:
			break
	count = _lab.hearing.footsteps_heard - heard_before
	if seen:
		zones.append("MAL: el rojo vio al azul (x %.0f, a %.1f m)" % [x, distance])
	await _h.close_lab()
	return count


## FS-07 (JUG-197): HearingService cuenta las paredes con `WallCount`, igual que antes de extraerla: se
## compara con la cuenta original (copiada aquí) en abierto, tras la pared alta y con una pila de cinco
## paneles (tope MAX_WALLS + 1).
func _check_shared_walls() -> void:
	var h := LabHarness.new(tree, SCENE)
	var lab := await h.open()
	var panels: Array[StaticBody3D] = []
	for i in 5:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2, 3, 0.1)
		shape.shape = box
		body.add_child(shape)
		lab.add_child(body)
		body.global_position = Vector3(OPEN_X + 6.0, 1.5, 4.0 + i)
		panels.append(body)
	await h.wait_physics(3)
	var space := lab.get_world_3d().direct_space_state
	var ear := Vector3.UP * HearingService.EAR_HEIGHT
	var step := Vector3.UP * HearingService.STEP_SOURCE_HEIGHT
	var cases: Array = [
		[Vector3(OPEN_X, 0, LabPosture.POST_Z) + ear, Vector3(OPEN_X, 0, LabPosture.POST_Z + STEP_DISTANCE) + step],
		[Vector3(LabPosture.HIGH_WALL_X, 0, LabPosture.POST_Z) + ear, Vector3(LabPosture.HIGH_WALL_X, 0, LabPosture.POST_Z + NEAR_WALL) + step],
		[Vector3(OPEN_X + 6.0, 0, 2.0) + ear, Vector3(OPEN_X + 6.0, 0, 11.0) + step],
	]
	var shared: Array[int] = []
	var original: Array[int] = []
	var hearing_query := lab.hearing._walls_between(space, cases[0][0], cases[0][1])
	for pair: Array in cases:
		shared.append(lab.hearing._walls_between(space, pair[0], pair[1]))
		original.append(_original_walls(space, pair[0], pair[1]))
	var sound_query := WallCount.make_query()
	check(shared == original and shared == [0, 1, HearingService.MAX_WALLS + 1] and hearing_query == 0
			and lab.hearing._wall_query != sound_query,
		"FS-07: el oído cuenta las paredes con la función compartida y da lo mismo que antes: %s (original %s)" % [shared, original])
	await h.close_lab()
	await h.dispose()


## La cuenta de HearingService antes de JUG-197, copiada tal cual para la regresión.
func _original_walls(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> int:
	var query := PhysicsRayQueryParameters3D.create(from, to, PerceptionService.VISION_MASK)
	query.exclude = []
	var count := 0
	var excluded: Array[RID] = []
	while count <= HearingService.MAX_WALLS:
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			break
		count += 1
		excluded.append(hit["rid"])
		query.exclude = excluded
	return count
