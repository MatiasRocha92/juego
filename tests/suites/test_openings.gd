extends TestSuite

## JUG-039 (D222): tomar posiciones dentro de una casa (Ctrl + clic derecho): junto a los marcos
## de las aberturas, mirando hacia fuera, asomándose de lado (sin amenazas, solo la cabeza; con
## ellas, el asomo completo, D223) y nunca de cuerpo entero en el hueco. En la habitación oeste de LabHouse, junto a la
## entrada delantera (hueco al sur).
## - OP-01: dos azules, uno a cada lado del marco, dentro, fuera del hueco. Desde JUG-060 (D244) no
##   son puestos fijos: la IA elige entre toda la cobertura de la habitación, y a cada lado del marco
##   es lo mejor (no se le ve desde fuera y se asoma por el hueco).
## - OP-02: tras la pared alta cada uno elige su postura (JUG-046, D230, P-4): los dos del marco,
##   una distinta (uno de rodillas y otro de pie), y se asoman en la que eligieron; sin amenazas
##   se asoman a mirar solo con la cabeza, y sin quedarse nunca en el hueco.
## - OP-03: con un rojo fuera, asomando solo la cabeza no dispara; con el asomo completo, sí.
## - OP-04: un tercero también toma cobertura dentro, fuera del hueco y lo menos a la vista posible.
##   Antes (D222) no cabía en el marco y se agrupaba sin puesto; desde JUG-060 (D244) vale cualquier
##   sitio de cobertura de la habitación, así que ahora se le pide que tenga uno.

const LAB_HOUSE_SCENE: PackedScene = preload("res://content/maps/labs/lab_house.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
## Punto del clic: en el suelo de la habitación oeste que la cámara ve por encima de la pared
## delantera (más cerca de ella, el muro tapa el suelo y el clic cae en su cara de fuera).
const WEST_ROOM: Vector3 = Vector3(-2.5, 0, 1.5)
## Un rojo fuera, frente a la entrada (a 12 m), sin poder morir.
const RED_POSITION: Vector3 = Vector3(-2.5, 0, -15)
const WATCH_SECONDS: float = 25.0

var _h: LabHarness
var _lab: LabHouse
var _pair: Array[Soldier] = []


func run() -> void:
	_h = LabHarness.new(tree, LAB_HOUSE_SCENE)
	_lab = await _h.open() as LabHouse
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_cover.enabled = false
	_lab.contact_search.enabled = false
	# JUG-040: aquí se prueba otra mecánica; entrar despejando, en test_clearing.
	_lab.clearing.enabled = false
	_lab.autonomous_fire.enabled = false
	_h.overview_camera()
	_pair = [_lab.player_units[0], _lab.player_units[1]]
	for unit in _pair:
		unit.health.invulnerable = true
	await _check_posts()
	await _check_watching()
	await _check_head_does_not_fire()
	await _check_third_gathers()
	await _h.dispose()


func _select(units: Array[Soldier]) -> void:
	_lab.selection.clear_selection()
	for unit in units:
		_lab.selection.select_at(_h.screen_of(unit.global_position + Vector3.UP), true)


func _ctrl_right_click(point: Vector3) -> void:
	var screen := _h.screen_of(point)
	var camera := _lab.tactical_camera.camera
	var from := camera.project_ray_origin(screen)
	var hit := _lab.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
		from, from + camera.project_ray_normal(screen) * 500.0, 1, Building.hidden_roof_rids([_lab.building] as Array[Building])))
	check(not hit.is_empty() and _lab.building.room_at(hit["position"]) == "west",
		"OP-00: el clic cae en el suelo de la habitación oeste (%s)" % [hit.get("position")])
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_RIGHT
		event.pressed = pressed
		event.ctrl_pressed = true
		event.position = screen
		event.global_position = screen
		_h.viewport.push_input(event)
	await _h.wait_physics(2)


func _settle(units: Array[Soldier]) -> void:
	for frame in 15 * TICKS:
		await tree.physics_frame
		var still := true
		for unit in units:
			still = still and not unit.locomotion.is_moving and not unit.locomotion.is_braking()
		if still:
			return


## Desplazamiento a lo largo del marco de la entrada desde su centro (m).
func _along(position: Vector3) -> float:
	var portal := _lab.building.portal("front")
	return (_lab.building.to_local(position) - portal.center).dot(portal.along())


func _in_gap(position: Vector3) -> bool:
	var portal := _lab.building.portal("front")
	var local := _lab.building.to_local(position) - portal.center
	return absf(local.dot(portal.along())) < portal.width * 0.5 and absf(local.dot(portal.normal)) < 0.6


func _check_posts() -> void:
	# Primero entran (el techo se oculta) y después, dentro, Ctrl + clic derecho.
	for unit in _pair:
		_lab.dispatcher.submit(_h.command(Command.Kind.MOVE, [unit.entity_id] as Array[String], WEST_ROOM + Vector3(0, 0, -1.0)))
	await _settle(_pair)
	await _h.wait_physics(5)
	_select(_pair)
	await _ctrl_right_click(WEST_ROOM)
	await _settle(_pair)
	var posts: Array[Vector3] = []
	for unit in _pair:
		var held := _lab.cover.held_by(unit.entity_id)
		if held != null:
			posts.append(held.position)
	var inside := posts.size() == 2
	var sides := 0.0
	for post in posts:
		inside = inside and _lab.building.room_at(post) == "west" and not _in_gap(post)
		sides += signf(_along(post))
	check(inside and posts.size() == 2 and is_zero_approx(sides),
		"OP-01: un puesto a cada lado del marco de la entrada, dentro y fuera del hueco (%s, a lo largo: %s)" % [
			posts, posts.map(func(p: Vector3) -> String: return "%.2f" % _along(p))])
	# D222: desde fuera, de frente y en oblicuo (hasta 40°), no se les ve en el puesto.
	var space := _lab.get_world_3d().direct_space_state
	var fan := GatherPlanner.portal_fan(_lab.building, "front", "west")
	var seen := 0
	for unit in _pair:
		seen += GatherPlanner.exposure(space, fan, unit.global_position, GatherPlanner.SHOULDER_HALF_WIDTH)
	check(posts.size() == 2 and seen == 0, "OP-01: en el puesto no se les ve desde fuera hasta 40° (%d vistas)" % seen)


func _check_watching() -> void:
	var differ := 0
	var pair_frames := 0
	var kneeling_peeks := 0
	var frames := 0
	var head_peeks := 0
	var full_peeks := 0
	var in_gap := 0
	var was_head: Dictionary = {}
	var was_full: Dictionary = {}
	for frame in roundi(WATCH_SECONDS * TICKS):
		await tree.physics_frame
		pair_frames += 1
		differ += 1 if _pair[0].posture.stance != _pair[1].posture.stance else 0
		for unit in _pair:
			frames += 1
			in_gap += 1 if _in_gap(unit.global_position) else 0
			var head := unit.lean.is_head_only() and unit.lean.is_leaned()
			var full := unit.lean.is_leaned() and not unit.lean.is_head_only()
			if head and not was_head.get(unit.entity_id, false):
				head_peeks += 1
				kneeling_peeks += 1 if unit.posture.stance == Posture.Stance.CROUCHED else 0
			if full and not was_full.get(unit.entity_id, false):
				full_peeks += 1
			was_head[unit.entity_id] = head
			was_full[unit.entity_id] = full
	check(differ >= pair_frames * 0.6 and kneeling_peeks > 0,
		"OP-02: los dos del marco, en posturas distintas (%d de %d cuadros), y el de rodillas se asoma de rodillas (%d veces)"
			% [differ, pair_frames, kneeling_peeks])
	check(head_peeks > 0 and full_peeks == 0,
		"OP-02: sin amenazas se asoman a mirar solo con la cabeza: %d veces la cabeza y %d el asomo completo en %.0f s" % [
			head_peeks, full_peeks, WATCH_SECONDS])
	check(in_gap == 0, "OP-02: nunca de cuerpo entero en el hueco (%d cuadros)" % in_gap)


func _check_head_does_not_fire() -> void:
	var red := _lab.spawn_soldier(LabField.HOSTILE_FACTION_ID, RED_POSITION, Vector3.FORWARD)
	red.health.invulnerable = true
	_lab.autonomous_fire.enabled = true
	# Un diccionario: la lambda captura los enteros locales por valor.
	var shots := {"head": 0, "full": 0}
	for unit in _pair:
		unit.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void:
			if unit.lean.is_head_only():
				shots["head"] += 1
			elif unit.lean.is_active():
				shots["full"] += 1)
	await _h.wait_physics(roundi(WATCH_SECONDS * TICKS))
	_lab.autonomous_fire.enabled = false
	check(shots["head"] == 0 and shots["full"] > 0,
		"OP-03: asomando solo la cabeza no dispara (%d); con el asomo completo, sí (%d)" % [shots["head"], shots["full"]])


func _check_third_gathers() -> void:
	var third := _lab.spawn_soldier(Lab.FACTION_ID, Vector3(-2.5, 0, -8), Vector3.BACK)
	await _h.wait_physics(20)
	_select([third])
	await _ctrl_right_click(WEST_ROOM)
	await _settle([third])
	# Las únicas zonas ocultas de esta habitación (las esquinas delanteras) son de los dos del marco:
	# el resto se ve por la entrada desde algún punto de fuera. El tercero queda dentro, con un sitio
	# de cobertura (D244), fuera del hueco y como mucho a la vista de uno de los tres puntos.
	var space := _lab.get_world_3d().direct_space_state
	var viewpoints := GatherPlanner._viewpoints(_lab.building, "west")
	var seen := GatherPlanner.exposure(space, viewpoints, third.global_position, GatherPlanner.SHOULDER_HALF_WIDTH)
	check(_lab.cover.held_by(third.entity_id) != null and _lab.building.room_at(third.global_position) == "west" \
			and seen <= 1 and not _in_gap(third.global_position),
		"OP-04: el tercero también toma cobertura dentro, fuera del hueco y lo menos a la vista (%s, %d de %d vistas)" % [
			third.global_position, seen, viewpoints.size()])
