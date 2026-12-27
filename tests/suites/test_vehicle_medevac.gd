extends TestSuite

## JUG-298: evacuación médica con el Bradley. Con heridos cerca, los camilleros los arrastran a la rampa y los suben;
## al crítico se lo reanima antes; el vehículo queda quieto con la rampa abajo y después se libera; a bordo se los
## trata con el botiquín del vehículo y al bajar se levantan con su fusil. Sin infantería afuera bajan los pasajeros
## y vuelven a subir. La segunda pulsación, otra orden o abandonar el vehículo la cortan sin dejar nada reservado.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const BRADLEY: VehicleDefinition = preload("res://content/definitions/vehicles/bradley_m3a3.tres")

var _h: LabHarness
var _lab: MapLab
var _force: VehicleForce


func run() -> void:
	check(BRADLEY.medical_evacuation and BRADLEY.medical_kits > 0
		and not (load("res://content/definitions/vehicles/btr_82a.tres") as VehicleDefinition).medical_evacuation, "sirve el Bradley; el BTR, no")
	await _test_collect()
	await _test_passengers()
	await _test_cancel()


func _open(soldiers: int) -> TrackedVehicle:
	var map := MapData.create(128, "jug298_evacuacion")
	map.add_spawn("A", Vector3(0, 0, 0), 0.0, maxi(soldiers, 1))
	map.add_spawn("B", Vector3(55, 0, -58), 180.0, 1)
	MapLab.pending_map = map
	_h = LabHarness.new(tree, PLAY_SCENE)
	_lab = await _h.open() as MapLab
	_lab.perception.set_physics_process(false)
	_force = _lab.vehicle_force
	var v := _force.vehicles[0]
	await _h.wait_physics(60)
	return v


func _close() -> void:
	await _h.close_lab()
	await _h.dispose()


## Espera a que `done` se cumpla; devuelve los segundos, o -1 si no llegó.
func _until(done: Callable, seconds: float) -> float:
	for i in int(seconds * 60.0):
		if done.call():
			return i / 60.0
		await tree.physics_frame
	return -1.0


func _select(v: TrackedVehicle) -> void:
	_lab.selection._apply([] as Array[Soldier], [v] as Array[TrackedVehicle])


func _test_collect() -> void:
	var v := await _open(6)
	var medevac := v.crew.medevac
	var units := _lab.player_units
	check(medevac != null and not medevac.blocker().is_empty() and _force.order_medevac([v]) == 0, "sin heridos no empieza (%s)" % medevac.blocker())
	var downed := units[0]
	var critical := units[1]
	# Uno al costado del casco: la camilla lo rodea. (Al que sangra lejos lo tratan en el sitio: no llegaría vivo.)
	downed.global_position = v.to_global(Vector3(3.0, 0.0, -3.0))
	critical.global_position = v.to_global(Vector3(-6.0, 0.0, 6.0))
	await _h.wait_physics(4)
	_lab.care.enabled = false
	_lab.wound_soldier(downed, Lab.Casualty.DOWNED)
	_lab.wound_soldier(critical, Lab.Casualty.CRITICAL)
	await _h.wait_physics(2)
	check(downed.health.state == HealthComponent.State.DOWNED and critical.health.state == HealthComponent.State.CRITICAL, "un abatido y un crítico")
	_select(v)
	_h.key(KEY_X)
	await _h.wait_physics(3)
	check(medevac.is_loading() and v.crew.is_transferring() and v.damage_model.vehicle.drive_locked, "X empieza: el vehículo queda quieto (%s)" % medevac.status_text())
	_lab.care.enabled = true
	var hull_clear := [true]
	var both := func() -> bool:
		var at := v.to_local(downed.global_position)
		if not downed.is_aboard() and absf(at.x) < v.definition.hull_width * 0.5 - 0.3 and absf(at.z) < v.definition.hull_length * 0.5 - 0.3:
			hull_clear[0] = false
		return downed.is_aboard() and critical.is_aboard()
	var seconds := await _until(both, 90.0)
	check(seconds >= 0.0, "los dos a bordo en %.0f s (%s, %s; %s)" % [seconds, downed.health.describe(), critical.health.describe(), medevac.status_text()])
	check(hull_clear[0], "la camilla rodea el casco, no lo atraviesa")
	check(critical.health.state != HealthComponent.State.CRITICAL and not critical.is_dead(), "al crítico se lo reanimó antes de cargarlo")
	check(not downed.visible and downed.collision_layer == 0, "adentro no se ven ni chocan")
	seconds = await _until(func() -> bool: return not medevac.is_loading(), 60.0)
	check(seconds >= 0.0 and v.crew.count() >= 5, "termina de cargar (%s, %d a bordo)" % [medevac.status_text(), v.crew.count()])
	seconds = await _until(func() -> bool: return not medevac.is_active(), 60.0)
	check(seconds >= 0.0 and downed.is_capable() and critical.is_capable() and medevac.treated_count >= 2, "a bordo se recuperan los dos (%s)" % medevac.last_outcome)
	check(medevac.kits == BRADLEY.medical_kits - 2, "gastan el botiquín del vehículo (%d)" % medevac.kits)
	check(downed.is_aboard() and not downed.visible and downed.collision_layer == 0, "curado adentro, sigue adentro")
	seconds = await _until(func() -> bool: return v.ramp.is_closed(), 15.0)
	check(seconds >= 0.0 and not v.damage_model.vehicle.drive_locked, "sube la rampa y queda libre para irse")
	var before := v.global_position
	_force.order_move([v], v.to_global(Vector3(0, 0, -20)))
	await _h.wait_physics(60 * 6)
	check(v.global_position.distance_to(before) > 5.0, "se los lleva (%.0f m)" % v.global_position.distance_to(before))
	_force.order_stop([v])
	await _h.wait_physics(60 * 3)
	_force.order_dismount([v])
	seconds = await _until(func() -> bool: return not v.crew.is_dismounting() and not downed.is_aboard() and not critical.is_aboard(), 40.0)
	check(seconds >= 0.0 and downed.visible and downed.is_capable(), "Desembarcar los baja")
	await _h.wait_physics(60 * 4)
	var visual := downed.get_node("SoldierVisual") as SoldierVisual
	check(not visual.is_lying() and visual.weapon_prop().global_position.distance_to(downed.global_position) < 2.0, "se levanta y tiene su fusil con él (%.1f m)" % visual.weapon_prop().global_position.distance_to(downed.global_position))
	var from := downed.global_position
	_lab.dispatcher.submit(_h.command(Command.Kind.MOVE, [downed.entity_id] as Array[String], from + Vector3(6, 0, 0)))
	await _h.wait_physics(60 * 5)
	check(downed.global_position.distance_to(from) > 3.0, "y vuelve a recibir órdenes")
	_check_nothing_reserved()
	await _close()


func _test_passengers() -> void:
	var v := await _open(1)
	var victim := _lab.player_units[0]
	var riders: Array[Soldier] = []
	for i in 4:
		var s := _lab._create_soldier("A", v.global_position, Vector3.FORWARD, false)
		_lab.squads.move_to_squad(s, null if riders.is_empty() else _lab.squads.squad_of(riders[0].entity_id))
		v.crew.mount(s, "passenger_%d" % i)
		riders.append(s)
	victim.global_position = v.to_global(Vector3(3.0, 0.0, 12.0))
	await _h.wait_physics(4)
	_lab.wound_soldier(victim, Lab.Casualty.DOWNED)
	await _h.wait_physics(2)
	var medevac := v.crew.medevac
	check(_force.order_medevac([v]) == 1 and medevac.phase == VehicleMedevac.Phase.DISMOUNT, "sin infantería afuera, bajan los pasajeros")
	var seconds := await _until(func() -> bool: return victim.is_aboard() or victim.is_capable() or victim.is_dead(), 60.0)
	check(seconds >= 0.0 and victim.is_aboard(), "lo cargan los pasajeros en %.0f s (%s)" % [seconds, victim.health.describe()])
	seconds = await _until(func() -> bool: return not medevac.is_active(), 90.0)
	var back := riders.filter(func(s: Soldier) -> bool: return s.is_aboard()).size()
	check(seconds >= 0.0 and back == riders.size() and victim.is_capable(), "vuelven a subir los %d y el herido se recupera (%s)" % [back, medevac.last_outcome])
	_check_nothing_reserved()
	await _close()


func _test_cancel() -> void:
	var v := await _open(4)
	var medevac := v.crew.medevac
	var victim := _lab.player_units[0]
	victim.global_position = v.to_global(Vector3(8.0, 0.0, 14.0))
	await _h.wait_physics(4)
	_lab.care.enabled = false
	_lab.wound_soldier(victim, Lab.Casualty.DOWNED)
	await _h.wait_physics(2)
	_force.order_medevac([v])
	_lab.care.enabled = true
	var seconds := await _until(func() -> bool: return _lab.care.drags().size() == 1, 30.0)
	check(seconds >= 0.0, "lo están arrastrando (%.0f s)" % seconds)
	_lab.care.enabled = false
	_force.order_medevac([v])
	await _h.wait_physics(3)
	check(not medevac.is_active() and _lab.care.drags().is_empty() and _lab.care.rescuer_of(victim.entity_id).is_empty(), "otra vez la corta: sueltan la camilla")
	seconds = await _until(func() -> bool: return v.ramp.is_closed(), 15.0)
	check(seconds >= 0.0 and not v.crew.is_transferring() and not v.damage_model.vehicle.drive_locked, "la rampa sube y el vehículo queda libre")
	if not victim.is_dead():
		_force.order_medevac([v])
		await _h.wait_physics(30)
		check(medevac.is_loading(), "se puede volver a pedir")
		_force.order_move([v], v.to_global(Vector3(0, 0, -15)))
		check(not medevac.is_active(), "una orden de marcha manda: la corta")
		_force.order_stop([v])
		await _h.wait_physics(60 * 2)
		_force.order_medevac([v])
		_force.order_evacuate([v])
		await _h.wait_physics(5)
		check(not medevac.is_active() and v.crew.is_evacuating(), "abandonar el vehículo también")
	_check_nothing_reserved()
	await _close()


func _check_nothing_reserved() -> void:
	var medevac := _force.vehicles[0].crew.medevac
	var evacuating := _lab.units.filter(func(s: Soldier) -> bool: return _lab.care.describe(s.entity_id).contains("rampa") or _lab.care.describe(s.entity_id).contains("subiendo"))
	check(medevac._offered.is_empty() and _lab.care._evacuations.is_empty() and evacuating.is_empty(), "no queda ninguna evacuación ofrecida ni camillero ocupado")
