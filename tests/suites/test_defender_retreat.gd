extends TestSuite

## JUG-081 (D268): repliegue de los defensores (DefenderRetreat) en casas generadas.
## En cada casa se busca una habitación R con un hueco P sin puerta cerrada que vigilar y otra
## habitación a la que se llega desde R sin pasar por el otro lado de P. Si no la hay, o el caso no se
## puede preparar en esa casa, no cuenta y se dice; tienen que contar al menos 3.
## Los azules (también los dos del laboratorio, fuera) no disparan, son invulnerables y no se mueven
## por su cuenta.
## - DR-01: dos rojos defienden R vigilando P; un azul al otro lado de P, que el que queda conoce (se
##   le apunta en su memoria como visto). Cae el otro rojo. En RETREAT_SECONDS el que queda se
##   repliega a otra habitación, nunca pisa la del azul y acaba quieto en un puesto de defensa allí,
##   vigilando la entrada por la que llegó.
## - DR-02: un rojo defiende R vigilando P; dos azules aparecen al otro lado de P, donde los ve desde
##   su puesto (rayo de sus ojos a su pecho). Se repliega igual (superado en número).
## - DR-03: un rojo defiende R; un azul aparece dentro de R, a su vista. En HOLD_SECONDS no se repliega.

const SCENE: PackedScene = preload("res://content/maps/labs/lab_procedural.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const SEEDS: Array[int] = [1, 23, 2026, 7, 31337]
const SETTLE_SECONDS: int = 30
const RETREAT_SECONDS: int = 25
const HOLD_SECONDS: int = 6
const FATAL_DAMAGE: float = 1000.0
## Al otro lado de la puerta, a estas distancias de su centro (m), donde aparecen los azules.
const BEYOND_DISTANCES: Array[float] = [1.6, 2.4, 1.2, 3.0]
const BEYOND_LATERALS: Array[float] = [0.0, 0.6, -0.6, 1.0, -1.0]
const BEYOND_SPACING: float = 0.8

var _h: LabHarness
var _lab: LabProcedural


func run() -> void:
	_h = LabHarness.new(tree, SCENE)
	for label: String in ["DR-01", "DR-02", "DR-03"]:
		var passed := 0
		var houses := 0
		var details: Array[String] = []
		for house_seed in SEEDS:
			LabProcedural.house_seed = house_seed
			_lab = await _h.open() as LabProcedural
			_h.overview_camera()
			_lab.autonomous_cover.disabled_factions.append(Lab.FACTION_ID)
			# Los dos azules del laboratorio (fuera de la casa) tampoco disparan.
			for unit in _lab.player_units:
				unit.health.invulnerable = true
				unit.fire_stance = Soldier.FireStance.HOLD_FIRE
			var layout := _layout()
			if layout.is_empty():
				print("  [DR] semilla %d: sin habitación con puerta y otra salida" % house_seed)
			else:
				var verdict: String = await _case(label, layout)
				details.append("semilla %d: %s" % [house_seed, verdict])
				# «sin …»: la casa no permite preparar el caso (no cuenta).
				if not verdict.begins_with("sin "):
					houses += 1
				if verdict.begins_with("bien"):
					passed += 1
			await _h.close_lab()
		var text := {"DR-01": "cae su compañero: se repliega a otra habitación sin pisar la del enemigo y la defiende",
			"DR-02": "dos enemigos a la vista al otro lado de su puerta: se repliega",
			"DR-03": "un enemigo dentro de su habitación: no se repliega"}
		check(houses >= 3 and passed == houses, "%s: %s, %d de %d casas (%s)" % [label, text[label], passed, houses, "; ".join(details)])
	await _h.dispose()
	LabProcedural.house_seed = -1


## {room, portal, beyond, keys}: una habitación (no el pasillo si hay otra) con una puerta interior
## que da a otra habitación y otra salida que no pasa por ella. {} si no hay.
func _layout() -> Dictionary:
	var building := _lab.building
	# Primero las habitaciones; el pasillo, si no hay otra.
	var rooms := building.room_ids()
	rooms.sort_custom(func(a: String, b: String) -> bool: return not a.ends_with("_hall") and b.ends_with("_hall"))
	for room_id in rooms:
		for portal_id in building.portals_of(room_id):
			var portal := building.portal(portal_id)
			var beyond := building.other_side(portal_id, room_id)
			# Un hueco sin puerta cerrada: por él se ve a quien está al otro lado.
			if portal.kind == Building.PortalKind.STAIRS or beyond == Building.OUTSIDE or not portal.passable \
					or building.door_state(portal_id) == Building.DoorState.CLOSED:
				continue
			var exits := 0
			for other_id in building.portals_of(room_id):
				var other_side := building.other_side(other_id, room_id)
				if other_id != portal_id and other_side != Building.OUTSIDE and other_side != beyond \
						and building.portal(other_id).passable:
					exits += 1
			if exits > 0:
				return {"room": room_id, "portal": portal_id, "beyond": beyond, "keys": ["portal:" + portal_id] as Array[String]}
	return {}


func _case(label: String, layout: Dictionary) -> String:
	var building := _lab.building
	var room: String = layout["room"]
	var count := 2 if label == "DR-01" else 1
	var reds: Array[Soldier] = []
	var center := building.to_global(building.room(room).bounds.get_center())
	for i in count:
		var spot := NavigationServer3D.map_get_closest_point(building.get_world_3d().navigation_map, center + Vector3.RIGHT * (i - 0.5))
		reds.append(_lab.spawn_soldier(LabField.HOSTILE_FACTION_ID, spot))
	await _h.wait_physics(10)
	var command := _lab.dispatcher.create_command(Command.Kind.OCCUPY_COVER_LINE, CommandInput.ISSUER_ID,
		LabField.HOSTILE_FACTION_ID, _h.ids_of(reds), center)
	command.parameters = {Command.DEFEND_PARAMETER: true, Command.DEFEND_ROOM_PARAMETER: room,
		Command.WATCH_KEYS_PARAMETER: layout["keys"]}
	var result := _lab.dispatcher.submit(command)
	if result.accepted_actor_ids.size() < count:
		return "sin puestos en %s (%s)" % [room, result.reason_by_actor]
	if not await _settled(reds):
		return "los rojos no llegaron a su puesto"
	var red := reds[0]
	var portal := building.portal(layout["portal"])
	var outward := portal.normal if portal.sides[0] == room else -portal.normal
	var start := _lab.defender_retreat.retreat_count
	var blues: Array[Soldier] = []
	if label == "DR-03":
		var inside := NavigationServer3D.map_get_closest_point(building.get_world_3d().navigation_map,
			red.global_position.lerp(building.to_global(portal.center), 0.5))
		blues.append(_blue(inside))
	else:
		var wanted := 1 if label == "DR-01" else 2
		var spots := _visible_beyond(red, portal, outward, layout["beyond"], wanted)
		if spots.size() < wanted:
			return "sin %d sitios al otro lado a la vista del rojo" % wanted
		for spot in spots:
			blues.append(_blue(spot))
	await _h.wait_physics(5)
	var enemy_room := building.room_at(blues[0].global_position)
	if label == "DR-01":
		red.memory.observe(blues[0].entity_id, blues[0].global_position, _lab.clock.tick)
		_lab.damage.apply(_lab.damage.new_event("test", reds[1].entity_id, reds[1].get_center(), "test_fatal",
			FATAL_DAMAGE, _lab.clock.tick))
	var trod := false
	var limit := (HOLD_SECONDS if label == "DR-03" else RETREAT_SECONDS) * TICKS
	var frames := 0
	while frames < limit:
		await tree.physics_frame
		frames += 1
		trod = trod or building.room_at(red.global_position) == enemy_room
		if label != "DR-03" and _lab.defender_retreat.retreat_count > start and frames > 2 * TICKS \
				and building.room_at(red.global_position) != room and not red.locomotion.is_moving \
				and not red.locomotion.is_braking() and _lab.cover.held_by(red.entity_id) != null:
			break
	var now := building.room_at(red.global_position)
	var retreats := _lab.defender_retreat.retreat_count - start
	if label == "DR-03":
		return ("bien" if retreats == 0 else "MAL") + ": %d repliegues, sigue en %s" % [retreats, now]
	var ok := retreats >= 1 and now != room and now != enemy_room and not trod and red.is_capable() \
		and red.watch_point.is_finite() and _lab.cover.held_by(red.entity_id) != null and not red.locomotion.is_moving
	return ("bien" if ok else "MAL") + ": %d repliegues, de %s a %s (enemigo en %s), pisó la del enemigo %s, vigila %s, puesto %s" % [
		retreats, room, now, enemy_room, trod, red.watch_point.is_finite(), _lab.cover.held_by(red.entity_id) != null]


## Hasta `count` sitios (global) en la habitación `beyond`, al otro lado del hueco, que `red` ve desde
## su puesto (rayo de sus ojos al pecho de quien estuviera ahí), separados BEYOND_SPACING.
func _visible_beyond(red: Soldier, portal: Building.Portal, outward: Vector3, beyond: String, count: int) -> Array[Vector3]:
	var building := _lab.building
	var space := building.get_world_3d().direct_space_state
	var map := building.get_world_3d().navigation_map
	var found: Array[Vector3] = []
	for distance in BEYOND_DISTANCES:
		for lateral in BEYOND_LATERALS:
			var wanted := building.to_global(portal.center + outward * distance + portal.along() * lateral)
			var point := NavigationServer3D.map_get_closest_point(map, wanted)
			if GroundMath.flat_distance(point, wanted) > 0.3 or building.room_at(point) != beyond:
				continue
			var near := false
			for other in found:
				near = near or GroundMath.flat_distance(point, other) < BEYOND_SPACING
			var line := PhysicsRayQueryParameters3D.create(red.get_eye_point(), point + Vector3.UP * Soldier.AIM_HEIGHT,
				PerceptionService.VISION_MASK)
			if near or not space.intersect_ray(line).is_empty():
				continue
			found.append(point)
			if found.size() >= count:
				return found
	return found


func _blue(at: Vector3) -> Soldier:
	var unit := _lab.spawn_soldier(Lab.FACTION_ID, at)
	unit.health.invulnerable = true
	unit.fire_stance = Soldier.FireStance.HOLD_FIRE
	return unit


## Hasta que todos están quietos en un puesto y sin orden (como mucho SETTLE_SECONDS).
func _settled(units: Array[Soldier]) -> bool:
	for frame in SETTLE_SECONDS * TICKS:
		await tree.physics_frame
		var still := frame > 2 * TICKS
		for unit in units:
			still = still and not unit.locomotion.is_moving and not unit.locomotion.is_braking() \
				and _lab.cover.held_by(unit.entity_id) != null and not _lab.dispatcher.has_player_order(unit.entity_id)
		if still:
			return true
	return false
