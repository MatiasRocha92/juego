extends TestSuite

## JUG-080: asalto a una escalera defendida, en casas generadas de dos o tres plantas.
## En cada casa, un rojo arriba de la primera escalera vigila su salida (a unos metros, con línea a
## lo alto de los peldaños y sin línea al pie de la escalera ni a la planta de abajo); cuatro azules vulnerables entran desde fuera con la entrada del menú
## de la casa hacia la planta más alta.
## - SA-01 (táctica) y SA-02 (agresiva): el rojo cae; como mucho MAX_BLUES_DOWN azules abatidos
##   en total por modo; la orden termina; ningún azul alcanzado por otro azul.
## - SA-03 (agresiva): antes de subir, una granada arriba, junto a la salida de la escalera.
## Se registra por casa: tiempo, quién cae y cómo.

const SCENE: PackedScene = preload("res://content/maps/labs/lab_procedural.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const SEEDS: Array[int] = [1, 23, 2026, 7, 31337]
const MAX_SECONDS: float = 300.0
## Distancias (m) desde lo alto de la escalera, siguiendo el tramo, y a lo ancho, donde se busca
## el sitio del rojo.
## Negativas: junto al hueco de la escalera, mirando hacia abajo por los peldaños.
const GUARD_DEPTHS: Array[float] = [3.0, 2.5, 3.5, 2.0, 4.0, -1.0, -2.0, -3.0]
const GUARD_LATERALS: Array[float] = [0.0, 1.0, -1.0, 1.5, -1.5, 2.0, -2.0, 2.5, -2.5]
## Límite de azules abatidos en las cinco casas, por modo. Medido (JUG-080): antes, 15 (táctica) y 16
## (agresiva), con el rojo en pie en 5 y 4 casas; después, 5 y 2, con el rojo abatido en todas.
const MAX_BLUES_DOWN: int = 6
## Desde el pie de la escalera hacia atrás (m): puntos de la planta de abajo que el sitio del rojo no
## debe ver (vigila la salida; el que domina la planta de abajo por el hueco es otro caso, ver
## JUG-080 «limitaciones»).
const BELOW_DISTANCES: Array[float] = [0.0, 1.0, 2.0, 3.0]
## Segundos que se sigue tras terminar la orden (los que quedan no deben seguir cayendo a la vista).
const AFTER_SECONDS: float = 6.0

var _h: LabHarness
var _lab: LabProcedural


func run() -> void:
	_h = LabHarness.new(tree, SCENE)
	for mode: String in [Command.CLEAR_TACTICAL, Command.CLEAR_AGGRESSIVE]:
		var blues_down := 0
		var reds_down := 0
		var finished := 0
		var friendly := 0
		var stairs_grenades := 0
		var houses := 0
		for house_seed in SEEDS:
			await _open(house_seed)
			var report := await _assault(mode)
			await _h.close_lab()
			if report.is_empty():
				continue
			houses += 1
			blues_down += int(report["blues_down"])
			reds_down += int(report["red_down"])
			finished += 1 if report["done"] else 0
			friendly += int(report["friendly"])
			stairs_grenades += 1 if report["stairs_grenade"] else 0
		var label := "SA-01" if mode == Command.CLEAR_TACTICAL else "SA-02"
		check(houses > 0 and reds_down == houses and blues_down <= MAX_BLUES_DOWN and finished == houses and friendly == 0,
			"%s: %s contra un rojo en lo alto de la escalera, %d casas: rojo abatido en %d, %d azules abatidos (máx. %d), orden terminada en %d, %d tiros de azul a azul" % [
				label, mode, houses, reds_down, blues_down, MAX_BLUES_DOWN, finished, friendly])
		if mode == Command.CLEAR_AGGRESSIVE:
			check(stairs_grenades == houses, "SA-03: agresiva: granada arriba de la escalera antes de subir en %d de %d casas" % [stairs_grenades, houses])
	await _h.dispose()
	LabProcedural.house_seed = -1


func _open(house_seed: int) -> void:
	LabProcedural.house_seed = house_seed
	_lab = await _h.open() as LabProcedural
	_h.overview_camera()


## La primera escalera (desde la planta baja).
func _stairs() -> Building.Portal:
	var building := _lab.building
	for portal_id in building.portal_ids():
		var portal := building.portal(portal_id)
		if portal.kind == Building.PortalKind.STAIRS and absf(portal.center.y) < 0.5:
			return portal
	return null


## Sitio del rojo (global): en la habitación de arriba de la escalera, a GUARD_DEPTHS más allá de lo
## alto siguiendo el tramo y GUARD_LATERALS a lo ancho, de pie, fuera de la salida, con línea a lo
## alto de los peldaños.
func _guard_spot(portal: Building.Portal) -> Vector3:
	var building := _lab.building
	var space := building.get_world_3d().direct_space_state
	var map := building.get_world_3d().navigation_map
	var top := building.to_global(portal.top)
	# A donde mira: lo alto de la escalera, a la altura de la cabeza de quien sube (por ahí asoma).
	var climber := building.to_global(portal.center.lerp(portal.top, 0.85)) + Vector3.UP * Soldier.AIM_HEIGHT
	var why := {}
	for depth in GUARD_DEPTHS:
		for lateral in GUARD_LATERALS:
			var local := portal.top + portal.normal * depth + portal.along() * lateral
			var point := NavigationServer3D.map_get_closest_point(map, building.to_global(local))
			var reason := ""
			if GroundMath.flat_distance(point, building.to_global(local)) > 0.25:
				reason = "fuera de la malla"
			elif building.room_at(point) != portal.sides[1]:
				reason = "otra habitación"
			elif RoomClearing._on_stairs(building, point) or RoomClearing.blocks_stairs_exit(building, point, true):
				reason = "escalera"
			if not reason.is_empty():
				why[reason] = int(why.get(reason, 0)) + 1
				continue
			var eye := point + Vector3.UP * Soldier.AIM_HEIGHT
			var line := PhysicsRayQueryParameters3D.create(eye, climber, GrenadeService.WORLD_LAYER_MASK)
			if not space.intersect_ray(line).is_empty():
				why["sin línea"] = int(why.get("sin línea", 0)) + 1
				continue
			# Vigila la salida, no la planta de abajo: sin línea al pie de la escalera ni más allá.
			var below := false
			for point_below: Vector3 in _below_points(portal):
				below = below or space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, point_below,
					GrenadeService.WORLD_LAYER_MASK)).is_empty()
			if below:
				why["ve abajo"] = int(why.get("ve abajo", 0)) + 1
				continue
			print("  [SA] semilla %d: rojo a %.1f m de lo alto siguiendo el tramo y %.1f m a lo ancho, en %s" % [
				LabProcedural.house_seed, depth, lateral, building.to_local(point).snappedf(0.01)])
			return point
	print("  [SA] semilla %d: sin sitio para el rojo (%s; escalera de %s a %s, normal %s, %s)" % [LabProcedural.house_seed, why,
		portal.center, portal.top, portal.normal, portal.sides])
	return Vector3.INF


## Puntos (global, a la altura del pecho) de la planta de abajo que el rojo no debe ver: el pie de la
## escalera y, siguiendo el tramo hacia atrás, hasta BELOW_REACH metros.
func _below_points(portal: Building.Portal) -> Array[Vector3]:
	var building := _lab.building
	var back := GroundMath.flat(portal.center - portal.top).normalized()
	var points: Array[Vector3] = []
	for distance: float in BELOW_DISTANCES:
		for lateral: float in [0.0, -0.6, 0.6]:
			points.append(building.to_global(portal.center + back * distance + portal.along() * lateral
				+ Vector3.UP * Soldier.AIM_HEIGHT))
	return points


func _assault(mode: String) -> Dictionary:
	var building := _lab.building
	var portal := _stairs()
	if portal == null:
		return {}
	var spot := _guard_spot(portal)
	if not spot.is_finite():
		return {}
	var top := building.to_global(portal.top)
	var red := _lab.spawn_soldier(LabField.HOSTILE_FACTION_ID, spot, GroundMath.flat(top - spot).normalized())
	await _h.wait_physics(10)
	red.watch_point = top
	red.face(GroundMath.flat(top - red.global_position))
	var blues: Array[Soldier] = [_lab.player_units[0], _lab.player_units[1]]
	for lateral: float in [-0.9, 0.9]:
		blues.append(_lab.spawn_soldier(Lab.FACTION_ID, _lab.outside_front(LabProcedural.SPAWN_DISTANCE + 1.6, lateral),
			building.global_basis * Vector3.BACK))
	await _h.wait_physics(10)
	var friendly := [0]
	var downs: Array[String] = []
	var frames := [0]
	for unit in blues:
		var hurt := unit
		unit.health.hit_taken.connect(func(event: DamageEvent) -> void:
			var source := _lab.registry.get_entity(event.source_id) as Soldier
			if source != null and source.faction_id == hurt.faction_id:
				friendly[0] += 1
			print("  [SA] %.1f s %s alcanzado por %s (%s, %.0f) en %s (%s), %s" % [float(frames[0]) / TICKS, hurt.entity_id, event.source_id,
				event.damage_type, event.amount, building.to_local(hurt.global_position).snappedf(0.01), building.room_at(hurt.global_position),
				_lab.clearing.describe(hurt.entity_id)]))
	red.health.hit_taken.connect(func(event: DamageEvent) -> void:
		print("  [SA] %.1f s rojo alcanzado por %s (%s, %.0f)" % [float(frames[0]) / TICKS, event.source_id, event.damage_type, event.amount]))
	# Granada arriba de la escalera antes de que suba nadie.
	var stairs_grenade := [false]
	var climbed := [false]
	_lab.explosions.exploded.connect(func(report: ExplosionService.ExplosionReport) -> void:
		var upper := building.room_at(report.origin) == portal.sides[1] and absf(report.origin.y - top.y) < 1.5
		if upper and not climbed[0]:
			stairs_grenade[0] = true
		print("  [SA] %.1f s explota en %s (%s), alcanza a %s" % [float(frames[0]) / TICKS, building.to_local(report.origin).snappedf(0.01),
			building.room_at(report.origin), report.fragment_hits]))
	var target_room := _upper_target(portal.sides[1])
	var room := building.room(target_room)
	var target_local := room.bounds.get_center() - Vector3(0, room.bounds.size.y * 0.5 - 0.2, 0)
	var command := _h.command(Command.Kind.MOVE, _h.ids_of(blues), CommandInput.entry_target(building, building.to_global(target_local)))
	command.parameters = {Command.GATHER_PARAMETER: true, Command.CLEAR_PARAMETER: mode}
	_lab.dispatcher.submit(command)
	var done := false
	var done_frame := 0
	while frames[0] < roundi(MAX_SECONDS * TICKS):
		await tree.physics_frame
		frames[0] += 1
		for unit in blues:
			if unit.is_capable() and building.room_at(unit.global_position) == portal.sides[1] and not climbed[0]:
				climbed[0] = true
				print("  [SA] %.1f s primer azul arriba: %s" % [float(frames[0]) / TICKS, unit.entity_id])
		var busy := false
		for unit in blues:
			busy = busy or (unit.is_capable() and _lab.dispatcher.has_player_order(unit.entity_id))
		if not busy and not done:
			done = true
			done_frame = frames[0]
		# Tras terminar la orden, un poco más: qué hacen los que quedan (si siguen a la vista).
		if done and frames[0] - done_frame >= roundi(AFTER_SECONDS * TICKS):
			break
	if not done:
		print("  [SA] sin terminar; rojo en %s (%s)" % [building.to_local(red.global_position).snappedf(0.01), building.room_at(red.global_position)])
		for unit in blues:
			print("  [SA]   %s en %s (%s) hacia %s, anda %s, %s, orden %s" % [unit.entity_id, building.to_local(unit.global_position).snappedf(0.01),
				building.room_at(unit.global_position), building.to_local(unit.locomotion.target).snappedf(0.01), unit.locomotion.is_moving,
				_lab.clearing.describe(unit.entity_id), _lab.dispatcher.order_issuer(unit.entity_id)])
	var blues_down := 0
	for unit in blues:
		if not unit.is_capable():
			blues_down += 1
			downs.append(unit.entity_id)
	print("  [SA] semilla %d, %s: %.1f s, rojo %s, azules abatidos %s, granada arriba antes de subir %s, terminada %s" % [
		LabProcedural.house_seed, mode, float(frames[0]) / TICKS, "abatido" if not red.is_capable() else "en pie", downs,
		stairs_grenade[0], done])
	return {"blues_down": blues_down, "red_down": 0 if red.is_capable() else 1, "done": done, "friendly": friendly[0],
		"stairs_grenade": stairs_grenade[0]}


## La habitación de la planta más alta más lejana de la escalera (no el pasillo, si hay otra).
func _upper_target(head_room: String) -> String:
	var building := _lab.building
	var head := building.room(head_room).bounds.get_center()
	var best := head_room
	var best_distance := -1.0
	for room_id in building.room_ids():
		var room := building.room(room_id)
		if room.level != building.top_level():
			continue
		var distance := GroundMath.flat_distance(room.bounds.get_center(), head) + (0.0 if room_id.ends_with("_hall") else 1000.0)
		if distance > best_distance:
			best_distance = distance
			best = room_id
	return best
