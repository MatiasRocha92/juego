extends TestSuite

## RTS-005: cobertura de superficie y campo de pruebas (criterios M3-36 a M3-39; M3-40 es
## el resto de la suite y M3-41 la prueba de 10 minutos). A aparece en z = −19, por delante
## de su línea principal (z = −25), y B en el giro de 180°.

const LAB_FIELD_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
## Pared de media altura de 10 × 0,6 m, caja de 1,2 m y muro alto de 6 m del lado de A.
const LONG_WALL: String = "SouthMainWallEast"
const CRATE: String = "SouthCrateCenter"
const TALL_WALL: String = "SouthMainTallWall"
const TALL_WALL_HALF_WIDTH: float = 3.0
## Punto de la orden de línea: detrás de la pared larga del este.
const LINE_POINT: Vector3 = Vector3(14, 0, -26.5)
## Suelo libre para añadir soldados, y un punto dentro del muro alto.
const OPEN_POINT: Vector3 = Vector3(0, 0, -15)
const INSIDE_WALL: Vector3 = Vector3(0, 0, -25)
const BODY_CLEARANCE: float = 0.3
## D125: dos sitios reservados están a BODY_CLEARANCE o más.
const MIN_SPACING: float = CoverService.BODY_CLEARANCE - 0.01
const MEMORY_TIMEOUT_FRAMES: int = 60 * 5
const ARRIVE_TIMEOUT_FRAMES: int = 60 * 20
## D119: 45 s (antes 30): con la subida del fusil antes del primer disparo, la pelea con
## esta semilla tarda más en llevar a dos soldados a la misma cara.
const FIGHT_FRAMES: int = 60 * 45
## El campo sortea su semilla al abrirse (D086); las pruebas fijan la de siempre.
const TEST_SEED: int = Lab.DEFAULT_BATTLE_SEED

var _h: LabHarness
var _lab: Lab


func run() -> void:
	_h = LabHarness.new(tree, LAB_FIELD_SCENE)
	await _open()
	_check_slots()
	await _h.close_lab()

	await _open()
	await _check_line_along_wall()
	await _h.close_lab()

	await _open()
	await _check_free_fight()
	await _h.close_lab()

	await _open()
	await _check_spawn_tools()
	await _h.close_lab()
	await _h.dispose()


func _open() -> void:
	_lab = await _h.open()
	_lab.reseed(TEST_SEED)


# --- M3-36 / D125: superficies y sitios generados ---------------------------------------------

func _check_slots() -> void:
	var cover := _lab.cover
	var long_faces := _faces_of(LONG_WALL)
	check(long_faces.size() == 2, "la pared de media altura de 10 m da sus dos caras largas y no sus cantos (%d)" % long_faces.size())
	var wall_center := Vector3(14, 0, -25)
	var long_wall := _of_owner(cover.candidates_near(wall_center, 6.0), LONG_WALL)
	var faces := _by_surface(long_wall)
	var full := faces.values().filter(func(list: Array) -> bool: return list.size() == 11)
	check(faces.size() == 2 and full.size() == 2,
		"pedidos desde el centro, cada cara larga da 11 sitios en su tramo útil de 9,2 m (%s)" % str(faces.values().map(func(l: Array) -> int: return l.size())))
	var spaced := true
	for list: Array in faces.values():
		var xs: Array = list.map(func(c: CoverCandidate) -> float: return c.position.x)
		xs.sort()
		for i in range(1, xs.size()):
			spaced = spaced and absf(xs[i] - xs[i - 1] - 0.8) < 0.01
	check(spaced, "los sitios ofrecidos a la vez están a 0,8 m uno de otro")
	check(long_wall.all(func(c: CoverCandidate) -> bool: return c.peek_positions.is_empty()),
		"por encima de la pared de media altura se dispara: sin asomos")
	# Continua: el reparto empieza donde se apunta, en cualquier tramo.
	var point := Vector3(16.62, 0, -26.0)
	var near_point := _of_owner(cover.candidates_near(point, 1.5, point), LONG_WALL)
	var at_point := near_point.filter(func(c: CoverCandidate) -> bool:
		return absf(c.position.x - 16.6) < 0.01 and c.position.z < -25.0)
	check(at_point.size() == 1, "apuntando a x = 16,62 hay un sitio justo ahí (x = 16,6, rejilla de 0,2 m), no en un puesto fijo")
	# Un sitio reservado ocupa el sitio de un cuerpo.
	var held: CoverCandidate = at_point[0] if not at_point.is_empty() else null
	var holder := _lab.player_units[0]
	var reserved := held != null and cover.reserve(held.candidate_id, holder.entity_id)
	var shifted := Vector3(16.95, 0, -26.0)
	var crowded := _of_owner(cover.candidates_near(shifted, 1.5, shifted), LONG_WALL).filter(func(c: CoverCandidate) -> bool:
		return c != held and GroundMath.flat_distance(c.position, held.position) < CoverService.BODY_CLEARANCE)
	check(reserved and crowded.is_empty(), "reservado un sitio, no se ofrece otro a menos de %.2f m de él" % CoverService.BODY_CLEARANCE)
	var other := _lab.player_units[1]
	var overlapping := _of_owner(cover.candidates_near(shifted, 3.0, shifted), LONG_WALL)
	var blocked_spot: CoverCandidate = null
	for candidate in cover.candidates():
		if candidate != held and candidate.surface_id == (held.surface_id if held != null else "") \
				and GroundMath.flat_distance(candidate.position, held.position) < CoverService.BODY_CLEARANCE:
			blocked_spot = candidate
	check(blocked_spot != null and not cover.is_available(blocked_spot, other.entity_id) and not overlapping.has(blocked_spot),
		"un sitio generado antes junto al reservado no se puede reservar")
	if held != null:
		cover.release(held.candidate_id, holder.entity_id)
	var crate := _of_owner(cover.candidates_near(Vector3(-5, 0, -18), 3.0), CRATE)
	check(_faces_of(CRATE).size() == 4 and _by_surface(crate).size() == 4 and crate.size() == 4,
		"la caja de 1,2 m da un sitio por cara (%d)" % crate.size())
	var tall := _of_owner(cover.candidates_near(Vector3(0, 0, -25), 5.0), TALL_WALL)
	var with_peek := tall.filter(func(c: CoverCandidate) -> bool: return not c.peek_positions.is_empty())
	var tall_center := Vector3(0, 0, -25)
	var peeks_outside := true
	var peeks_at_ends := true
	for candidate: CoverCandidate in tall:
		var along := absf(candidate.position.x - tall_center.x)
		var near_end := TALL_WALL_HALF_WIDTH - along <= CoverVolume.PEEK_REACH + 0.01
		peeks_at_ends = peeks_at_ends and candidate.peek_positions.is_empty() != near_end
		for peek in candidate.peek_positions:
			peeks_outside = peeks_outside and absf(peek.x - tall_center.x) > TALL_WALL_HALF_WIDTH
	check(tall.size() == 14 and with_peek.size() == 8 and peeks_at_ends,
		"el muro alto de 6 m: 14 sitios desde el centro, con asomo solo los 8 a ≤ 2 m de un extremo (%d, %d)" % [tall.size(), with_peek.size()])
	check(peeks_outside, "todos sus asomos quedan más allá del extremo del muro")
	var space := _lab.get_world_3d().direct_space_state
	var map := _lab.navigation_region.get_navigation_map()
	var sphere := SphereShape3D.new()
	sphere.radius = BODY_CLEARANCE
	# Genera un reparto de cada cara de todo el campo.
	_lab.cover.candidates_near(Vector3.ZERO, 200.0)
	var clear := 0
	var on_navmesh := 0
	for candidate in _lab.cover.candidates():
		var query := PhysicsShapeQueryParameters3D.new()
		query.shape = sphere
		query.collision_mask = 1
		query.transform = Transform3D(Basis(), candidate.position + Vector3.UP * 0.8)
		clear += 1 if space.intersect_shape(query, 1).is_empty() else 0
		var closest := NavigationServer3D.map_get_closest_point(map, candidate.position)
		on_navmesh += 1 if GroundMath.flat_distance(closest, candidate.position) <= CoverService.NAVMESH_TOLERANCE else 0
	var total := _lab.cover.candidates().size()
	check(clear == total and on_navmesh == total,
		"ningún sitio generado dentro de una cobertura ni fuera del navmesh (%d libres y %d en el navmesh de %d)" % [clear, on_navmesh, total])


# --- M3-37: orden de línea a lo largo de una pared ------------------------------------------

func _check_line_along_wall() -> void:
	_lab.autonomous_fire.enabled = false
	_lab.autonomous_cover.enabled = false
	# Los cuatro delante de la pared: los dos del este y dos añadidos junto a ellos (los del
	# oeste, a 25 m, prefieren con razón coberturas de su lado).
	var squad: Array[Soldier] = [_lab.player_units[2], _lab.player_units[3]]
	for x in [13.0, 17.0]:
		squad.append(_lab.spawn_soldier(Lab.FACTION_ID, Vector3(x, 0, -19), Vector3.BACK))
	await _wait_until(func() -> bool: return squad.all(
		func(unit: Soldier) -> bool: return not unit.memory.records().is_empty()), MEMORY_TIMEOUT_FRAMES)
	var ids := _h.ids_of(squad)
	var result := _lab.dispatcher.submit(_h.command(Command.Kind.OCCUPY_COVER_LINE, ids, LINE_POINT))
	check(result.accepted_actor_ids.size() == 4, "los 4 aceptan ocupar la línea junto a la pared larga %s" % [result.reason_by_actor])
	var posts: Array[CoverCandidate] = []
	for actor_id in ids:
		var held := _lab.cover.held_by(actor_id)
		if held != null:
			posts.append(held)
	var on_wall := posts.all(func(c: CoverCandidate) -> bool: return c.owner_id == LONG_WALL and c.normal.z < 0.0)
	check(posts.size() == 4 and on_wall, "los 4 puestos son de la pared larga, en la cara que da la espalda a B (%s)" % [_describe(posts)])
	var min_gap := INF
	for i in posts.size():
		for j in range(i + 1, posts.size()):
			min_gap = minf(min_gap, GroundMath.flat_distance(posts[i].position, posts[j].position))
	check(min_gap >= MIN_SPACING, "sitios distintos y separados al menos lo que ocupa un cuerpo (mínimo %.2f m)" % min_gap)
	await _wait_until(func() -> bool: return squad.all(
		func(unit: Soldier) -> bool: return _lab.cover.is_in_cover(unit)), ARRIVE_TIMEOUT_FRAMES)
	var arrived := squad.filter(func(unit: Soldier) -> bool: return _lab.cover.is_in_cover(unit))
	var min_body_gap := INF
	for i in squad.size():
		for j in range(i + 1, squad.size()):
			min_body_gap = minf(min_body_gap, GroundMath.flat_distance(squad[i].global_position,
				squad[j].global_position))
	check(arrived.size() == 4 and min_body_gap >= MIN_SPACING - 0.1,
		"los 4 llegan y quedan a cubierto a lo largo de la pared (separación mínima %.2f m)" % min_body_gap)


# --- M3-38: combate libre ---------------------------------------------------------------------

func _check_free_fight() -> void:
	var surfaces: Dictionary = {}
	var shared_wall := false
	var violations := 0
	_lab.autonomous_cover.peak_rays_per_decision = 0
	for frame in FIGHT_FRAMES:
		await tree.physics_frame
		var holders: Dictionary = {}
		var by_surface: Dictionary = {}
		for candidate in _lab.cover.candidates():
			var holder := _lab.cover.holder_of(candidate.candidate_id)
			if holder.is_empty():
				continue
			if holders.has(holder):
				violations += 1
			holders[holder] = candidate.candidate_id
			var unit := _lab.registry.get_entity(holder) as Soldier
			if unit == null or not unit.is_capable():
				violations += 1
			if not candidate.surface_id.is_empty():
				surfaces[candidate.surface_id] = true
				var list: Array = by_surface.get_or_add(candidate.surface_id, [])
				list.append(candidate.candidate_id)
				shared_wall = shared_wall or list.size() >= 2
	check(violations == 0, "nadie reserva dos puestos ni hay reservas de abatidos (%d violaciones)" % violations)
	check(surfaces.size() >= 4, "los dos bandos se cubren en %d superficies distintas" % surfaces.size())
	check(shared_wall, "dos soldados en la misma cara ocupan puestos distintos de ella")
	print("    pico de rayos por decisión: %d" % _lab.autonomous_cover.peak_rays_per_decision)


# --- M3-39: añadir soldados y cambiar de bando ----------------------------------------------

func _check_spawn_tools() -> void:
	var tools := _lab.get_node("FieldToolsLayer/FieldTools") as FieldTools
	var before := _lab.units.size()
	_h.key(KEY_1)
	check(tools.placing_faction == Lab.FACTION_ID, "1 empieza a colocar azules")
	_h.click(_h.screen_of(OPEN_POINT))
	await _h.wait_physics(2)
	check(_lab.units.size() == before + 1, "un clic en el suelo añade un soldado (%d → %d)" % [before, _lab.units.size()])
	var added := _lab.units[_lab.units.size() - 1]
	check(added.faction_id == Lab.FACTION_ID and GroundMath.flat_distance(added.global_position, OPEN_POINT) < 0.5,
		"%s es azul y aparece donde se hizo clic" % added.entity_id)
	_h.click(_h.screen_of(INSIDE_WALL + Vector3.UP * 2.5))
	await _h.wait_physics(2)
	check(_lab.units.size() == before + 1 and _lab.hud.info_label.text.contains("no es transitable"),
		"un clic sobre el muro alto no añade a nadie y lo dice en el registro")
	_h.key(KEY_ESCAPE)
	check(tools.placing_faction.is_empty(), "Esc termina de colocar")
	_h.click(_h.screen_of(added.get_center()))
	check(_lab.selection.selected_ids() == ([added.entity_id] as Array[String]), "el añadido se puede seleccionar")
	await _wait_until(func() -> bool: return not added.memory.records().is_empty(), MEMORY_TIMEOUT_FRAMES)
	check(not added.memory.records().is_empty(), "el añadido percibe a los rojos")

	_h.key(KEY_2)
	# D121/D122: abajo en la pantalla están el panel de escuadrones y el minimapa, que se quedan
	# los clics; se centra la cámara en el punto, como haría el jugador.
	_lab.tactical_camera.center_on(-OPEN_POINT)
	await tree.process_frame
	_h.click(_h.screen_of(-OPEN_POINT))
	await _h.wait_physics(2)
	var red := _lab.units[_lab.units.size() - 1]
	check(red.faction_id == LabField.HOSTILE_FACTION_ID and _lab.hostile_units.has(red), "2 y un clic añaden un rojo (%s)" % red.entity_id)
	_h.mouse_button(Vector2(10, 10), false, false, MOUSE_BUTTON_RIGHT)
	check(tools.placing_faction.is_empty(), "el clic derecho termina de colocar")

	_h.key(KEY_TAB)
	check(_lab.controlled_faction_id == LabField.HOSTILE_FACTION_ID, "Tab pasa a mandar a los rojos")
	_h.click(_h.screen_of(red.get_center()))
	check(_lab.selection.selected_ids() == ([red.entity_id] as Array[String]), "se selecciona al rojo")
	_h.click(_h.screen_of(Vector3(-4, 0, 16)), false, MOUSE_BUTTON_RIGHT)
	await _h.wait_physics(2)
	check(red.locomotion.is_moving, "y obedece un clic derecho (MOVE)")
	_h.click(_h.screen_of(added.get_center()))
	check(_lab.selection.selected_ids().is_empty(), "mandando a los rojos, un azul no se puede seleccionar")


func _of_owner(candidates: Array[CoverCandidate], owner_name: String) -> Array[CoverCandidate]:
	return candidates.filter(func(c: CoverCandidate) -> bool: return c.owner_id == owner_name)


func _faces_of(owner_name: String) -> Array[Dictionary]:
	return _lab.cover.surfaces().filter(func(f: Dictionary) -> bool: return f["owner_id"] == owner_name)


## surface_id -> [CoverCandidate] en el orden de generación.
func _by_surface(candidates: Array[CoverCandidate]) -> Dictionary:
	var faces: Dictionary = {}
	for candidate in candidates:
		var list: Array = faces.get_or_add(candidate.surface_id, [])
		list.append(candidate)
	return faces


func _describe(posts: Array[CoverCandidate]) -> String:
	var parts := PackedStringArray()
	for post in posts:
		parts.append("%s@%s" % [post.candidate_id, post.surface_id])
	return ", ".join(parts)


func _wait_until(condition: Callable, max_frames: int) -> void:
	for frame in max_frames:
		if condition.call():
			return
		await tree.physics_frame
