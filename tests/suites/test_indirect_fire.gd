extends TestSuite

## JUG-195 (D416): fuego indirecto con tiempo de vuelo. El mortero, la artillería y el Grad explotan
## cuando el reloj de simulación llega a su hora (ticks, no tiempo real), de forma determinista, se
## cancelan al cerrar el laboratorio, y la opción `instant` de las pruebas detona en el acto.

const LAB_FIELD_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const MORTAR_82: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mortar_82.tres")
const GRAD: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_grad_122.tres")
const GRENADE: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_frag_grenade.tres")
## Campo abierto del sur (el mismo de test_explosions), lejos de los soldados.
const OPEN_POINT: Vector3 = Vector3(-12, 0, -50)
const SEED: int = 195

var _h: LabHarness
var _lab: Lab
var _exploded: Array[ExplosionService.ExplosionReport] = []
var _exploded_ticks: Array[int] = []


func run() -> void:
	_h = LabHarness.new(tree, LAB_FIELD_SCENE)
	_lab = await _h.open()
	_lab.reseed(SEED)
	_lab.explosions.exploded.connect(func(report: ExplosionService.ExplosionReport) -> void:
		_exploded.append(report)
		_exploded_ticks.append(_lab.clock.tick))
	await _check_flight_time()
	await _check_salvo()
	_check_determinism()
	await _check_instant_and_grenade()
	await _check_test_fire()
	await _check_cancel()
	await _h.close_lab()
	await _h.dispose()


func _ground(point: Vector3) -> Vector3:
	var space := _lab.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(point + Vector3.UP * 50.0, point + Vector3.DOWN * 50.0, 1))
	return hit["position"] if not hit.is_empty() else point


## IND-01: el mortero de 82 mm explota justo 14 s de simulación (840 ticks) después del disparo.
func _check_flight_time() -> void:
	_exploded.clear()
	_exploded_ticks.clear()
	var launched: Array[int] = []
	var on_launch := func(_shell: IndirectFireService.Shell) -> void: launched.append(_lab.clock.tick)
	_lab.indirect_fire.launched.connect(on_launch)
	var fired_at := _lab.clock.tick
	var shells := _lab.indirect_fire.fire(MORTAR_82, _ground(OPEN_POINT), Vector3.FORWARD)
	var expected := fired_at + roundi(MORTAR_82.flight_time_s * SimulationClock.TICKS_PER_SECOND)
	await _h.wait_physics(expected - fired_at - 2)
	var early := _exploded.size()
	await _h.wait_physics(5)
	_lab.indirect_fire.launched.disconnect(on_launch)
	var launch_point := shells[0].launch_point if shells.size() == 1 else Vector3.ZERO
	check(shells.size() == 1 and launched.size() == 1 and launched[0] == fired_at and early == 0
			and _exploded.size() == 1 and _exploded_ticks[0] == expected
			and is_equal_approx(GroundMath.flat_distance(launch_point, OPEN_POINT), MORTAR_82.battery_distance_m),
		"IND-01: mortero de 82 mm: sale en el tick %d, no explota antes y explota en el tick %d (esperado %d, %.0f s de simulación); pieza a %.0f m"
			% [launched[0] if launched.size() == 1 else -1, _exploded_ticks[0] if _exploded_ticks.size() == 1 else -1, expected,
				MORTAR_82.flight_time_s, GroundMath.flat_distance(launch_point, OPEN_POINT)])


## IND-02: andanada de Grad: 12 cohetes, uno cada 0,5 s, todos dentro de 60 m del blanco y apoyados en
## el suelo.
func _check_salvo() -> void:
	_exploded.clear()
	_exploded_ticks.clear()
	var target := _ground(OPEN_POINT)
	_lab.indirect_fire.fire(GRAD, target, Vector3.FORWARD)
	var span := roundi((GRAD.flight_time_s + GRAD.salvo_interval_s * (GRAD.salvo_count - 1)) * SimulationClock.TICKS_PER_SECOND)
	await _h.wait_physics(span + 5)
	var inside := true
	var on_ground := true
	for report in _exploded:
		inside = inside and GroundMath.flat_distance(report.origin, target) <= GRAD.salvo_spread_m + 0.01
		on_ground = on_ground and absf(report.origin.y - _ground(report.origin).y) < 0.6
	var spacing := _exploded_ticks.size() >= 2 and _exploded_ticks[1] - _exploded_ticks[0] == 30
	check(_exploded.size() == GRAD.salvo_count and inside and on_ground and spacing and _lab.indirect_fire.pending_count() == 0,
		"IND-02: andanada de Grad: %d explosiones (esperadas %d), cada 30 ticks (%s), dentro de %.0f m (%s) y en el suelo (%s)"
			% [_exploded.size(), GRAD.salvo_count, spacing, GRAD.salvo_spread_m, inside, on_ground])


## IND-03: con la misma semilla la andanada cae en los mismos puntos.
func _check_determinism() -> void:
	var runs: Array[String] = []
	for i in 2:
		_lab.indirect_fire.reseed(SEED)
		var shells := _lab.indirect_fire.fire(GRAD, OPEN_POINT, Vector3.FORWARD)
		var text := PackedStringArray()
		for shell in shells:
			text.append("%.4f,%.4f" % [shell.target.x, shell.target.z])
		runs.append(";".join(text))
		_lab.indirect_fire.cancel_all()
	check(runs[0] == runs[1], "IND-03: con la misma semilla la andanada de Grad cae en los mismos 12 puntos")


## IND-04: la opción de pruebas `instant` detona en el mismo tick; la granada (sin tiempo de vuelo)
## también, como antes de JUG-195.
func _check_instant_and_grenade() -> void:
	_exploded.clear()
	_exploded_ticks.clear()
	var tick := _lab.clock.tick
	_lab.indirect_fire.instant = true
	_lab.indirect_fire.fire(MORTAR_82, _ground(OPEN_POINT), Vector3.FORWARD)
	_lab.indirect_fire.instant = false
	_lab.indirect_fire.fire(GRENADE, _ground(OPEN_POINT + Vector3(8, 0, 0)), Vector3.FORWARD)
	check(_exploded.size() == 2 and _exploded_ticks[0] == tick and _exploded_ticks[1] == tick
			and _lab.indirect_fire.pending_count() == 0,
		"IND-04: con `instant` el mortero explota en el mismo tick; la granada (sin tiempo de vuelo) también")
	await _h.wait_physics(2)


## IND-05: el disparo de prueba del laboratorio (FieldTools y F7) usa el tiempo de vuelo.
func _check_test_fire() -> void:
	_exploded.clear()
	var point := _ground(OPEN_POINT)
	_lab.tactical_camera.center_on(point)
	await _h.wait_physics(3)
	_lab.test_fire(MORTAR_82, _lab.tactical_camera.camera.unproject_position(point))
	var pending := _lab.indirect_fire.pending_count()
	var at_once := _exploded.size()
	await _h.wait_physics(roundi(MORTAR_82.flight_time_s * SimulationClock.TICKS_PER_SECOND) + 3)
	check(pending == 1 and at_once == 0 and _exploded.size() == 1,
		"IND-05: el mortero de prueba del laboratorio queda en vuelo (%d) y explota a los %.0f s (%d explosiones)"
			% [pending, MORTAR_82.flight_time_s, _exploded.size()])


## IND-06: cancelar (y cerrar el laboratorio) borra lo que está en vuelo: no explota después.
func _check_cancel() -> void:
	_exploded.clear()
	_lab.indirect_fire.fire(MORTAR_82, _ground(OPEN_POINT), Vector3.FORWARD)
	await _h.wait_physics(30)
	_lab.indirect_fire.cancel_all()
	await _h.wait_physics(roundi(MORTAR_82.flight_time_s * SimulationClock.TICKS_PER_SECOND))
	var after_cancel := _exploded.size()
	_lab.indirect_fire.fire(MORTAR_82, _ground(OPEN_POINT), Vector3.FORWARD)
	var service := _lab.indirect_fire
	var service_ref: WeakRef = weakref(service)
	await _h.close_lab()
	await _h.wait_physics(5)
	check(after_cancel == 0 and service_ref.get_ref() == null,
		"IND-06: cancelado no explota (%d explosiones) y al cerrar el laboratorio el servicio se libera con su proyectil en vuelo"
			% after_cancel)
	_lab = await _h.open()
