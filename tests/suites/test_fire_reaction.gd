extends TestSuite

## JUG-082 (D269): girarse hacia los disparos recibidos (FireReaction). Laboratorio de posturas, en
## abierto: un rojo de espaldas; un azul a SHOOTER_DISTANCE detrás suprime un punto junto a él (las
## balas le pasan cerca). Sin fuego ni cobertura autónomos (el rojo no dispara ni se mueve).
## - FR-01: en REACT_SECONDS se gira hacia el azul (a menos de FACING_DEGREES) y lo ve (registro
##   visible con su ID). Se gira hacia la zona oída (con su error), no hacia el azul: lo ve porque
##   entra en su campo de visión.
## - FR-02: con FireReaction apagado, en el mismo tiempo no lo ve ni se gira.

const SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const LISTENER_POSITION: Vector3 = Vector3(14, 0, -14)
const SHOOTER_DISTANCE: float = 15.0
const MISS_OFFSET: Vector3 = Vector3(1.2, 0, 0)
const REACT_SECONDS: float = 3.0
const FACING_DEGREES: float = 60.0
const FAR_AWAY: Vector3 = Vector3(-18, 0, 28)

var _h: LabHarness
var _lab: Lab


func run() -> void:
	_h = LabHarness.new(tree, SCENE)
	var on: Dictionary = await _case(true)
	check(on["seen"] and on["angle"] <= FACING_DEGREES,
		"FR-01: con balas cerca, se gira hacia los disparos (%.0f° del azul) y lo ve (%s), %d giros" % [on["angle"], on["seen"], on["reacted"]])
	var off: Dictionary = await _case(false)
	check(not off["seen"] and off["angle"] > 120.0,
		"FR-02: sin FireReaction no se gira (%.0f° del azul) ni lo ve (%s)" % [off["angle"], off["seen"]])
	await _h.dispose()


func _case(reaction: bool) -> Dictionary:
	_lab = await _h.open()
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_fire.enabled = false
	_lab.autonomous_cover.enabled = false
	_lab.postures.enabled = false
	_lab.peek.enabled = false
	_lab.fire_reaction.enabled = reaction
	for unit in _lab.units.duplicate():
		unit.global_position = FAR_AWAY + Vector3(_lab.units.find(unit) * 2.0, 0, 0)
	var listener := _lab.spawn_soldier(LabField.HOSTILE_FACTION_ID, LISTENER_POSITION, Vector3.FORWARD)
	var shooter := _lab.spawn_soldier(Lab.FACTION_ID, LISTENER_POSITION + Vector3.BACK * SHOOTER_DISTANCE, Vector3.FORWARD)
	listener.health.invulnerable = true
	await _h.wait_physics(20)
	listener.face(Vector3.FORWARD)
	await _h.wait_physics(PerceptionService.SCAN_INTERVAL_TICKS * 2)
	var command := _lab.dispatcher.create_command(Command.Kind.SUPPRESS, "test", Lab.FACTION_ID, [shooter.entity_id] as Array[String],
		listener.global_position + MISS_OFFSET)
	command.parameters = {Command.SECONDS_PARAMETER: REACT_SECONDS + 1.0}
	_lab.dispatcher.submit(command)
	var seen := false
	for frame in roundi(REACT_SECONDS * SimulationClock.TICKS_PER_SECOND):
		await tree.physics_frame
		var record := listener.memory.get_record(shooter.entity_id)
		seen = seen or (record != null and record.is_visible)
	var angle := rad_to_deg(listener.get_facing().angle_to(GroundMath.flat(shooter.global_position - listener.global_position)))
	var reacted := _lab.fire_reaction.reacted_count
	await _h.close_lab()
	return {"seen": seen, "angle": angle, "reacted": reacted}
