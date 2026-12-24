extends TestSuite

## F6-3 (D275): rutas de flanqueo. Laboratorio de cobertura sin enemigos vivos ni IA autónoma. A-SOL-01
## recuerda a un enemigo pegado a la cara norte de la pared alta (THREAT, a 1,6 m de altura: la pared
## de 2,5 m le tapa todo el lado sur) y tiene que cruzar de oeste a este por el norte de la pared,
## donde ese enemigo lo vería todo el camino.
## - FL-01: con «flanquear», el plan rodea la pared por el sur: la longitud expuesta baja al menos un
##   25 % (la salida y la llegada están a la vista de esa amenaza: no se pueden esconder), el
##   camino no pasa de MAX_DETOUR_RATIO veces el directo, y de verdad pasa al sur de la pared y llega.
## - FL-02: la misma orden sin «flanquear» va por la ruta directa (sin plan).
## - FL-03: con «flanquear» pero sin nada en la memoria, ruta directa (no rodea lo que no sabe).
## - FL-04: la marcha sigilosa también rodea lo batido.

const LAB_COVER_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_cover.tscn")
const THREAT: Vector3 = Vector3(0, 0, -14.9)
const START: Vector3 = Vector3(-10, 0, -13)
const GOAL: Vector3 = Vector3(10, 0, -13)
## Más al sur que esto, ha pasado por detrás de la pared alta (cara sur en z = -16,3).
const BEHIND_WALL_Z: float = -16.5
const MOVE_FRAMES: int = 60 * 40

var _h: LabHarness


func run() -> void:
	_h = LabHarness.new(tree, LAB_COVER_SCENE)
	var a := await _case(true, true, "")
	var exposed_ok: bool = a["plan"] != null and a["plan"].is_detour() and a["plan"].exposed <= a["plan"].direct_exposed * 0.75 \
		and a["plan"].length <= a["plan"].direct_length * FlankRouter.MAX_DETOUR_RATIO
	check(exposed_ok and a["min_z"] < BEHIND_WALL_Z and a["arrived"],
		"FL-01: flanqueando rodea la pared (%s; pasa por z = %.1f < %.1f; llega %s)" % [a["plan"].describe() if a["plan"] != null else "sin plan",
			a["min_z"], BEHIND_WALL_Z, a["arrived"]])
	var b := await _case(true, false, "")
	check(b["plan"] == null and b["min_z"] > BEHIND_WALL_Z,
		"FL-02: sin flanquear, ruta directa (plan %s; z mínima %.1f)" % [b["plan"], b["min_z"]])
	var c := await _case(false, true, "")
	check(c["plan"] != null and not c["plan"].is_detour(), "FL-03: sin nada recordado no rodea (%s)" % [c["plan"].describe() if c["plan"] != null else "sin plan"])
	var d := await _case(true, false, Command.GAIT_STEALTH)
	check(d["plan"] != null and d["plan"].is_detour(), "FL-04: con sigilo también rodea (%s)" % [d["plan"].describe() if d["plan"] != null else "sin plan"])
	await _h.dispose()


func _case(knows: bool, flank: bool, gait: String) -> Dictionary:
	var lab := await _h.open()
	lab.autonomous_fire.enabled = false
	lab.autonomous_cover.enabled = false
	lab.postures.enabled = false
	for unit in lab.hostile_units:
		lab.damage.apply(lab.damage.new_event("test", unit.entity_id, unit.get_center(), "test_fatal", unit.health.max_health, lab.clock.tick))
	var unit := lab.player_units[0]
	unit.global_position = START
	unit.velocity = Vector3.ZERO
	await _h.wait_physics(5)
	for record in unit.memory.records():
		unit.memory.forget(record.entity_id)
	if knows:
		unit.memory.observe("X-SOL-99", THREAT, lab.clock.tick)
	var command := lab.dispatcher.create_command(Command.Kind.MOVE, CommandInput.ISSUER_ID, Lab.FACTION_ID,
		[unit.entity_id] as Array[String], GOAL)
	if flank:
		command.parameters[Command.FLANK_PARAMETER] = true
	if not gait.is_empty():
		command.parameters[Command.GAIT_PARAMETER] = gait
	lab.dispatcher.submit(command)
	var plan: FlankRouter.Plan = lab.dispatcher.flank_plans.get(unit.entity_id)
	var min_z := unit.global_position.z
	var arrived := false
	for frame in MOVE_FRAMES:
		await tree.physics_frame
		min_z = minf(min_z, unit.global_position.z)
		if frame > 10 and not unit.locomotion.is_moving:
			arrived = GroundMath.flat_distance(unit.global_position, GOAL) < 1.5
			break
	await _h.close_lab()
	return {"plan": plan, "min_z": min_z, "arrived": arrived}
