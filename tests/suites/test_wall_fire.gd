extends TestSuite

## JUG-083 (D270): disparar a través de una pared fina al oír a alguien detrás (BlindFire). Casa
## generada: un rojo quieto a LISTENER_OFFSET de una pared; un azul (invulnerable, alto el fuego)
## anda junto a ella por el otro lado, a WALKER_OFFSET, por un tramo sin huecos.
## - WF-01: tabique y el azul andando: el rojo tira al menos una ráfaga a través de la pared.
## - WF-02: tabique y el azul con paso sigiloso: no lo oye y no dispara.
## - WF-03: fachada (pared gruesa, no penetrable) con el azul andando por fuera: lo oye y no dispara
##   (sin oírlo, la casa no cuenta).
## - WF-04: cada ráfaga apunta a una zona oída (con su error), nunca a la posición del azul.
## Sin pared fina en las casas de las semillas (tabique o fachada sin tramo libre), el caso no cuenta;
## hace falta al menos MIN_HOUSES casas que cuenten en cada caso.

const SCENE: PackedScene = preload("res://content/maps/labs/lab_procedural.tscn")
const SEEDS: Array[int] = [1, 23, 2026, 7, 31337]
const MIN_HOUSES: int = 2
const LISTENER_OFFSET: float = 1.2
const WALKER_OFFSET: float = 0.9
const PATH_HALF: float = 1.5
const HOLE_CLEARANCE: float = 0.6
const MIN_PATH: float = 2.0
const WALK_FRAMES: int = 420
const FAR_AWAY: Vector3 = Vector3(0, 0, 40)

var _h: LabHarness


func run() -> void:
	_h = LabHarness.new(tree, SCENE)
	var walk := []
	var sneak := []
	var facade := []
	var aims: Array[String] = []
	for house_seed in SEEDS:
		var a := await _case(house_seed, false, {}, aims)
		if a >= 0:
			walk.append(a)
		var b := await _case(house_seed, false, {Command.GAIT_PARAMETER: Command.GAIT_STEALTH}, aims)
		if b >= 0:
			sneak.append(b)
		var c := await _case(house_seed, true, {}, aims)
		if c >= 0:
			facade.append(c)
	await _h.dispose()
	LabProcedural.house_seed = -1
	check(walk.size() >= MIN_HOUSES and walk.all(func(n: int) -> bool: return n > 0),
		"WF-01: tras un tabique, andando, le disparan a través de la pared (ráfagas por casa %s)" % [walk])
	check(sneak.size() >= MIN_HOUSES and sneak.all(func(n: int) -> bool: return n == 0),
		"WF-02: tras un tabique, con paso sigiloso, no le disparan (ráfagas por casa %s)" % [sneak])
	check(facade.size() >= MIN_HOUSES and facade.all(func(n: int) -> bool: return n == 0),
		"WF-03: tras la fachada, andando, no le disparan (ráfagas por casa %s)" % [facade])
	var bad := aims.filter(func(text: String) -> bool: return text.begins_with("MAL"))
	check(not aims.is_empty() and bad.is_empty(),
		"WF-04: cada ráfaga apunta a una zona oída, no al azul (%d ráfagas; %s)" % [aims.size(), aims])


## Ráfagas a través de la pared en la casa `house_seed`; -1 si no hay pared del tipo pedido.
func _case(house_seed: int, exterior: bool, gait: Dictionary, aims: Array[String]) -> int:
	LabProcedural.house_seed = house_seed
	var lab := await _h.open() as LabProcedural
	lab.autonomous_fire.enabled = false
	lab.autonomous_cover.enabled = false
	lab.peek.enabled = false
	lab.defender_retreat.enabled = false
	for unit in lab.units.duplicate():
		unit.global_position = FAR_AWAY + Vector3(lab.units.find(unit) * 2.0, 0, 0)
		unit.fire_stance = Soldier.FireStance.HOLD_FIRE
		unit.health.invulnerable = true
	var spot := _wall_spot(lab, exterior)
	if spot.is_empty():
		print("  [WF] semilla %d: sin %s con tramo libre" % [house_seed, "fachada" if exterior else "tabique"])
		await _h.close_lab()
		return -1
	var listener := lab.spawn_soldier(LabField.HOSTILE_FACTION_ID, spot["listener"], spot["normal"])
	var walker := lab.spawn_soldier(Lab.FACTION_ID, spot["from"], spot["along"], true)
	if listener == null or walker == null:
		print("  [WF] semilla %d: no se pudo poner a los dos" % house_seed)
		await _h.close_lab()
		return -1
	walker.fire_stance = Soldier.FireStance.HOLD_FIRE
	listener.health.invulnerable = true
	await _h.wait_physics(20)
	var fired_before := lab.blind_fire.fired_count
	var command := lab.dispatcher.create_command(Command.Kind.MOVE, "test", Lab.FACTION_ID, [walker.entity_id] as Array[String], spot["to"])
	command.parameters = gait.duplicate()
	lab.dispatcher.submit(command)
	var was_through := false
	for frame in WALK_FRAMES:
		await tree.physics_frame
		var through := listener.fire_control.is_suppressing and listener.fire_control.through_walls
		if through and not was_through:
			aims.append(_aim_text(listener, walker))
		was_through = through
	var fired := lab.blind_fire.fired_count - fired_before
	var heard := lab.hearing.footsteps_heard
	print("  [WF] semilla %d, %s%s: %d ráfagas, pasos oídos %d" % [house_seed, "fachada" if exterior else "tabique",
		" sigiloso" if not gait.is_empty() else "", fired, lab.hearing.footsteps_heard])
	await _h.close_lab()
	# Tras la fachada, que no dispare solo cuenta si oyó los pasos.
	return -1 if exterior and heard == 0 else fired


## La ráfaga apunta a una zona oída de su memoria (bien) y no a la posición del azul.
func _aim_text(listener: Soldier, walker: Soldier) -> String:
	var aim := listener.fire_control.suppress_point
	var zone_error := INF
	for record in listener.memory.records():
		if record.source == "sound":
			zone_error = minf(zone_error, GroundMath.flat_distance(record.last_position, aim))
	var walker_error := GroundMath.flat_distance(walker.global_position, aim)
	var ok := zone_error < 0.05 and walker_error > 0.01
	return "%s: a %.2f m de una zona oída, a %.2f m del azul" % ["bien" if ok else "MAL", zone_error, walker_error]


## Un tramo de pared de la planta baja (tabique o fachada) sin huecos de al menos MIN_PATH: el rojo a
## un lado (dentro), el azul anda por el otro. Vacío si no hay.
func _wall_spot(lab: LabProcedural, exterior: bool) -> Dictionary:
	var building := lab.building
	var map := building.get_world_3d().navigation_map
	for wall in lab.layout.walls:
		if wall.level != 0 or LabProcedural.EXTERIOR_WALLS.has(wall.key) != exterior:
			continue
		for span in _free_spans(wall):
			if span.y - span.x < MIN_PATH:
				continue
			var mid := (span.x + span.y) * 0.5
			var half := minf(PATH_HALF, (span.y - span.x) * 0.5 - 0.2)
			for side in [1.0, -1.0]:
				var spot := _spot_on(building, map, wall, mid, half, side, exterior)
				if not spot.is_empty():
					return spot
	return {}


func _spot_on(building: Building, map: RID, wall: HouseGenerator.Wall, mid: float, half: float, side: float, exterior: bool) -> Dictionary:
	var normal_local := (Vector3(0, 0, 1) if wall.along_x else Vector3(1, 0, 0)) * side
	var along_local := Vector3(1, 0, 0) if wall.along_x else Vector3(0, 0, 1)
	var on_wall := Vector3(mid, 0, wall.line) if wall.along_x else Vector3(wall.line, 0, mid)
	var listener := building.to_global(on_wall - normal_local * LISTENER_OFFSET)
	var from := building.to_global(on_wall + normal_local * WALKER_OFFSET - along_local * half)
	var to := building.to_global(on_wall + normal_local * WALKER_OFFSET + along_local * half)
	var listener_room := building.room_at(listener)
	var walker_room := building.room_at(from)
	# El rojo dentro; el azul en otra habitación (tabique) o fuera (fachada).
	if listener_room == Building.OUTSIDE or listener_room == walker_room or building.room_at(to) != walker_room:
		return {}
	if exterior != (walker_room == Building.OUTSIDE):
		return {}
	for point in [listener, from, to]:
		if GroundMath.flat_distance(NavigationServer3D.map_get_closest_point(map, point), point) > 0.15:
			return {}
	var normal := GroundMath.flat(building.to_global(normal_local) - building.to_global(Vector3.ZERO)).normalized()
	return {"listener": listener, "from": from, "to": to, "normal": normal,
		"along": GroundMath.flat(to - from).normalized()}


## Tramos [x, y] de la pared sin huecos (con HOLE_CLEARANCE a cada lado de cada hueco).
func _free_spans(wall: HouseGenerator.Wall) -> Array[Vector2]:
	var spans: Array[Vector2] = []
	var start := wall.from + HOLE_CLEARANCE
	for hole in wall.holes:
		spans.append(Vector2(start, hole.at - hole.width * 0.5 - HOLE_CLEARANCE))
		start = hole.at + hole.width * 0.5 + HOLE_CLEARANCE
	spans.append(Vector2(start, wall.to - HOLE_CLEARANCE))
	return spans
