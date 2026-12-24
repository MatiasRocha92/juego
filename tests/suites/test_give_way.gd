extends TestSuite

## JUG-084 (D271): los soldados sin orden dejan pasar a los que tienen una (GiveWayService). Casa
## generada de la semilla 7 (escalera de una plaza, 1,05 m): un azul quieto, sin orden, en el tramo;
## otro con una orden de moverse que tiene que pasar por la escalera.
## - GW-01: bajando, el de la orden llega en MAX_SECONDS y el quieto se retiró (yielded_count).
## - GW-02: subiendo, igual.
## - GW-03: el que se retira conserva el puesto que vigilaba (`watch_point`).
## - GW-05: luego, el que se apartó vuelve a su sitio (a menos de RETURN_DISTANCE en RETURN_SECONDS).
## - GW-04: sin el servicio, el de la orden no pasa (la prueba mide el caso que arregla).

const SCENE: PackedScene = preload("res://content/maps/labs/lab_procedural.tscn")
const HOUSE_SEED: int = 7
## En coordenadas de la casa 7: en mitad del tramo, en el pasillo de arriba y en el de abajo.
const ON_STAIRS: Vector3 = Vector3(-0.1, 1.5, -0.85)
const UPSTAIRS: Vector3 = Vector3(1.3, 3.0, -4.3)
const DOWNSTAIRS: Vector3 = Vector3(1.3, 0.0, 3.6)
const MAX_SECONDS: float = 20.0
const FAR_AWAY: Vector3 = Vector3(0, 0, 40)
const RETURN_SECONDS: float = 15.0
const RETURN_DISTANCE: float = 0.5

var _h: LabHarness


func run() -> void:
	_h = LabHarness.new(tree, SCENE)
	LabProcedural.house_seed = HOUSE_SEED
	var down := await _case(UPSTAIRS, DOWNSTAIRS, true)
	check(down["arrived"] and down["yielded"] >= 1,
		"GW-01: bajando, el de la orden llega (%s en %.1f s) y el quieto se aparta (%d veces; acaba en %s)" % [down["arrived"],
		down["seconds"], down["yielded"], down["idle_at"]])
	var up := await _case(DOWNSTAIRS, UPSTAIRS, true)
	check(up["arrived"] and up["yielded"] >= 1,
		"GW-02: subiendo, el de la orden llega (%s en %.1f s) y el quieto se aparta (%d veces; acaba en %s; el otro en %s)" % [up["arrived"],
		up["seconds"], up["yielded"], up["idle_at"], up["mover_at"]])
	check(down["kept_watch"] and up["kept_watch"],
		"GW-03: el que se aparta conserva su puesto de vigía (%s, %s)" % [down["kept_watch"], up["kept_watch"]])
	check(down["returned"] >= 0.0 and up["returned"] >= 0.0,
		"GW-05: el que se apartó vuelve a su sitio (a los %.1f y %.1f s de pasar el otro; -1: no vuelve)" % [down["returned"], up["returned"]])
	var off := await _case(UPSTAIRS, DOWNSTAIRS, false)
	check(not off["arrived"],
		"GW-04: sin el servicio, el de la orden no pasa (llega %s; el quieto acaba en %s)" % [off["arrived"], off["idle_at"]])
	await _h.dispose()
	LabProcedural.house_seed = -1


func _case(from: Vector3, to: Vector3, service: bool) -> Dictionary:
	var lab := await _h.open() as LabProcedural
	lab.autonomous_fire.enabled = false
	lab.autonomous_cover.enabled = false
	lab.peek.enabled = false
	lab.give_way.enabled = service
	var building := lab.building
	for unit in lab.units.duplicate():
		unit.global_position = FAR_AWAY + Vector3(lab.units.find(unit) * 2.0, 0, 0)
	var idle := lab.spawn_soldier(Lab.FACTION_ID, building.to_global(ON_STAIRS), Vector3.FORWARD, true)
	var mover := lab.spawn_soldier(Lab.FACTION_ID, building.to_global(from), Vector3.FORWARD, true)
	var watch := building.to_global(ON_STAIRS + Vector3(0, 0, 2))
	idle.watch_point = watch
	await _h.wait_physics(20)
	var before := lab.give_way.yielded_count
	var command := lab.dispatcher.create_command(Command.Kind.MOVE, "test", Lab.FACTION_ID, [mover.entity_id] as Array[String],
		building.to_global(to))
	lab.dispatcher.submit(command)
	var arrived := false
	var frames := 0
	while frames < roundi(MAX_SECONDS * SimulationClock.TICKS_PER_SECOND):
		await tree.physics_frame
		frames += 1
		if not lab.dispatcher.has_player_order(mover.entity_id):
			# Un MOVE a otra habitación se despeja y agrupa dentro (D221): basta con llegar a ella.
			# La escalera es del pasillo: además, fuera de ella.
			arrived = building.room_at(mover.global_position) == building.room_at(building.to_global(to)) \
				and not RoomClearing._on_stairs(building, mover.global_position)
			break
	var start := building.to_global(ON_STAIRS)
	var returned := -1.0
	if arrived and service:
		for frame in roundi(RETURN_SECONDS * SimulationClock.TICKS_PER_SECOND):
			await tree.physics_frame
			if GroundMath.flat_distance(idle.global_position, start) < RETURN_DISTANCE and not idle.has_active_order():
				returned = float(frame) / SimulationClock.TICKS_PER_SECOND
				break
	var result := {"returned": returned, "arrived": arrived, "seconds": float(frames) / SimulationClock.TICKS_PER_SECOND,
		"yielded": lab.give_way.yielded_count - before, "idle_at": building.to_local(idle.global_position),
		"mover_at": building.to_local(mover.global_position), "kept_watch": idle.watch_point.is_finite() and idle.watch_point.distance_to(watch) < 0.01}
	await _h.close_lab()
	return result
