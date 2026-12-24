extends TestSuite

## JUG-003 (D169): inercia del cuerpo en Locomotion. En un carril libre del campo (x = −36):
## - INR-01: arranca sin pasar de ACCELERATION y tarda lo que dice en llegar al esprint;
## - INR-02: frena a tiempo antes del destino sin pasar de DECELERATION y llega a su sitio;
## - INR-03: esprintando y con el destino detrás, no gira más que turn_rate y frena antes de
##   dar la vuelta;
## - INR-04: con la llegada exacta (cobertura), acaba a menos de PRECISE_ARRIVE_DISTANCE.
const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const LANE_X: float = -36.0
const TICK: float = 1.0 / 60.0
## Margen por el redondeo de move_and_slide.
const SLACK: float = 1.05

var _lab: LabField


func run() -> void:
	var harness := LabHarness.new(tree, LAB_SCENE)
	_lab = await harness.open() as LabField
	for service: Node in [_lab.autonomous_fire, _lab.autonomous_cover, _lab.postures, _lab.peek, _lab.help_calls,
			_lab.contact_search]:
		service.set("enabled", false)
	var soldier := _lab.player_units[0] as Soldier
	var was_enabled := Locomotion.inertia_enabled
	Locomotion.inertia_enabled = true
	await _check_start_and_brake(soldier)
	await _check_turn(soldier)
	await _check_precise(soldier)
	Locomotion.inertia_enabled = was_enabled
	await harness.close_lab()
	await harness.dispose()


func _place(soldier: Soldier, at: Vector3) -> void:
	soldier.locomotion.stop()
	soldier.global_position = at
	soldier.velocity = Vector3.ZERO
	soldier.face(Vector3.BACK)
	for i in 10:
		await tree.physics_frame


func _check_start_and_brake(soldier: Soldier) -> void:
	await _place(soldier, Vector3(LANE_X, 0, -50))
	var destination := Vector3(LANE_X, 0, -25)
	soldier.locomotion.move_to(destination, Locomotion.ARRIVE_DISTANCE, Locomotion.SPRINT_SPEED)
	var previous := 0.0
	var worst_gain := 0.0
	var worst_loss := 0.0
	var top_speed := 0.0
	var reached_at := -1
	var tick := 0
	while soldier.locomotion.is_moving and tick < 600:
		await tree.physics_frame
		tick += 1
		if not soldier.locomotion.is_moving:
			break
		var speed := GroundMath.flat(soldier.velocity).length()
		worst_gain = maxf(worst_gain, (speed - previous) / TICK)
		worst_loss = maxf(worst_loss, (previous - speed) / TICK)
		top_speed = maxf(top_speed, speed)
		if reached_at < 0 and speed >= 0.95 * Locomotion.SPRINT_SPEED:
			reached_at = tick
		previous = speed
	var expected := 0.95 * Locomotion.SPRINT_SPEED / Locomotion.ACCELERATION
	check(worst_gain <= Locomotion.ACCELERATION * SLACK,
		"INR-01: no acelera más de %.1f m/s² (máx. %.2f)" % [Locomotion.ACCELERATION, worst_gain])
	check(reached_at > 0 and absf(reached_at * TICK - expected) < 0.25,
		"INR-01: llega al 95 %% del esprint en %.2f s (esperado %.2f s; velocidad máxima %.2f m/s)" % [
			reached_at * TICK, expected, top_speed])
	check(worst_loss <= Locomotion.DECELERATION * SLACK,
		"INR-02: no frena más de %.1f m/s² (máx. %.2f)" % [Locomotion.DECELERATION, worst_loss])
	check(previous <= Locomotion.ARRIVE_SPEED * 1.5,
		"INR-02: frena a tiempo: llega a %.2f m/s (tope %.2f)" % [previous, Locomotion.ARRIVE_SPEED * 1.5])
	var gap := GroundMath.flat_distance(soldier.global_position, destination)
	check(gap <= Locomotion.ARRIVE_DISTANCE + 0.05,
		"INR-02: llega a su destino sin pasarse (a %.2f m)" % gap)


func _check_turn(soldier: Soldier) -> void:
	await _place(soldier, Vector3(LANE_X, 0, -50))
	soldier.locomotion.move_to(Vector3(LANE_X, 0, 0), Locomotion.ARRIVE_DISTANCE, Locomotion.SPRINT_SPEED)
	for i in 120:
		await tree.physics_frame
	var fast := GroundMath.flat(soldier.velocity).length()
	soldier.locomotion.move_to(Vector3(LANE_X, 0, -50), Locomotion.ARRIVE_DISTANCE, Locomotion.SPRINT_SPEED)
	var yaw := soldier.rotation.y
	var worst_ratio := 0.0
	var crossing_speed := INF
	var start_facing := soldier.get_facing()
	for i in 180:
		await tree.physics_frame
		var speed := GroundMath.flat(soldier.velocity).length()
		var change := absf(angle_difference(yaw, soldier.rotation.y)) / TICK
		worst_ratio = maxf(worst_ratio, change / Locomotion.turn_rate(speed))
		yaw = soldier.rotation.y
		if crossing_speed == INF and soldier.get_facing().dot(start_facing) < 0.0:
			crossing_speed = speed
	check(fast > 5.0, "INR-03: esprintaba antes de la orden (%.2f m/s)" % fast)
	check(worst_ratio <= SLACK + 0.5,
		"INR-03: no gira más que lo que permite su velocidad (máx. %.2f veces turn_rate)" % worst_ratio)
	check(crossing_speed < 2.0,
		"INR-03: no da media vuelta esprintando: al cruzar de lado va a %.2f m/s" % crossing_speed)
	check(soldier.get_facing().dot(start_facing) < -0.9, "INR-03: acaba de cara al destino nuevo")


func _check_precise(soldier: Soldier) -> void:
	await _place(soldier, Vector3(LANE_X, 0, -50))
	var destination := Vector3(LANE_X, 0, -38)
	soldier.locomotion.move_to(destination, Locomotion.PRECISE_ARRIVE_DISTANCE, Locomotion.MOVE_SPEED)
	var tick := 0
	while soldier.locomotion.is_moving and tick < 600:
		await tree.physics_frame
		tick += 1
	var gap := GroundMath.flat_distance(soldier.global_position, destination)
	check(not soldier.locomotion.is_moving and gap <= Locomotion.PRECISE_ARRIVE_DISTANCE + 0.02,
		"INR-04: llegada exacta a %.3f m (tope %.2f) en %.1f s" % [gap, Locomotion.PRECISE_ARRIVE_DISTANCE, tick * TICK])
