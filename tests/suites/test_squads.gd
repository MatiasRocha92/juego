extends TestSuite

## RTS-018 y RTS-019 (D121, D122): escuadrones de 6, selección por escuadrón, unir
## escuadrones, política de rescate (prudente / manual) y minimapa.

const LAB_FIELD_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const LAB_MEDICAL_SCENE: PackedScene = preload("res://content/maps/labs/lab_medical.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
## Daño que mata (perfil de pruebas «test_fatal»).
const FATAL_DAMAGE: float = 10000.0
## Una amenaza inventada a la vista del laboratorio de heridos (llano, sin paredes entre medio).
const THREAT_POSITION: Vector3 = Vector3(0, 0, 25)
## Un rincón del laboratorio de heridos para un enemigo del que nadie sabe.
const FAR_CORNER: Vector3 = Vector3(25, 0, -25)

var _h: LabHarness
var _lab: Lab


func run() -> void:
	await _field_squads()
	_h = LabHarness.new(tree, LAB_MEDICAL_SCENE)
	_lab = await _h.open()
	await _check_spawn_and_merge()
	await _h.close_lab()
	_lab = await _h.open()
	await _check_selection()
	await _h.close_lab()
	_lab = await _h.open()
	await _check_manual()
	await _h.close_lab()
	_lab = await _h.open()
	await _check_prudent_suppressed()
	await _h.close_lab()
	_lab = await _h.open()
	await _check_prudent_exposed()
	await _h.close_lab()
	_lab = await _h.open()
	await _check_other_squad()
	await _h.close_lab()
	_lab = await _h.open()
	await _check_minimap()
	await _h.close_lab()
	await _h.dispose()


# --- SQ-01: el campo de pruebas, 6 contra 6 ------------------------------------------------------

func _field_squads() -> void:
	var h := LabHarness.new(tree, LAB_FIELD_SCENE)
	var lab := await h.open()
	var blue := lab.squads.squads_of(Lab.FACTION_ID)
	var red := lab.squads.squads_of(LabField.HOSTILE_FACTION_ID)
	check(blue.size() == 1 and red.size() == 1 and blue[0].squad_id == "A-ESC-1" and red[0].squad_id == "B-ESC-1"
			and blue[0].member_ids.size() == 6 and red[0].member_ids.size() == 6,
		"SQ-01: el campo de pruebas tiene un escuadrón de 6 por bando (%s / %s)" % [
			_describe(blue), _describe(red)])
	var everyone_once := true
	for unit in lab.units:
		var squad := lab.squads.squad_of(unit.entity_id)
		everyone_once = everyone_once and squad != null and squad.faction_id == unit.faction_id
	check(everyone_once and lab.units.size() == 12, "SQ-01: cada soldado está en un escuadrón de su bando")
	check(blue[0].rescue_policy == Squad.RescuePolicy.PRUDENT, "SQ-01: el rescate empieza en automático (prudente)")
	await h.close_lab()
	await h.dispose()


# --- SQ-02 a SQ-04 y SP-01: aparecer, morir y unir -------------------------------------------------

func _check_spawn_and_merge() -> void:
	var first := _lab.squads.squads_of(Lab.FACTION_ID)
	check(first.size() == 1 and first[0].member_ids.size() == 6, "SQ-02: el laboratorio de heridos empieza con un escuadrón de 6")
	var added: Array[Soldier] = []
	for i in 7:
		var soldier := _lab.spawn_soldier(Lab.FACTION_ID, Vector3(-6 + 2 * i, 0, 10), Vector3.FORWARD)
		if soldier != null:
			added.append(soldier)
	var squads := _lab.squads.squads_of(Lab.FACTION_ID)
	check(added.size() == 7 and squads.size() == 3 and squads[1].squad_id == "A-ESC-2" and squads[1].member_ids.size() == 6
			and squads[2].squad_id == "A-ESC-3" and squads[2].member_ids.size() == 1,
		"SQ-02: 7 añadidos → A-ESC-2 con 6 y A-ESC-3 con 1 (%s)" % _describe(squads))

	var panel := _lab.squad_panel
	await tree.process_frame
	await tree.process_frame
	check(panel.row_ids() == (["A-ESC-1", "A-ESC-2", "A-ESC-3"] as Array[String]),
		"SP-01: el panel tiene un renglón por escuadrón (%s)" % [panel.row_ids()])
	var full := panel.request_merge("A-ESC-3", "A-ESC-1")
	check(not full.is_empty() and _lab.squads.squads_of(Lab.FACTION_ID).size() == 3,
		"SQ-03: unir sin bajas se rechaza («%s»)" % full)

	# Una baja en A-ESC-1: muere y sale; el siguiente que aparece entra ahí (el primero con sitio).
	var dead := _lab.units[0]
	var row_before := panel.find_child("A-ESC-1", true, false)
	_kill(dead)
	await _h.wait_physics(2)
	check(dead.is_dead() and _lab.squads.squad_of(dead.entity_id) == null and first[0].member_ids.size() == 5,
		"SQ-04: el muerto sale de su escuadrón (%s, quedan %d)" % [dead.health.describe(), first[0].member_ids.size()])
	# JUG-019: con los mismos escuadrones el panel no rehace los renglones; solo cambia el texto.
	# (`process_frame` llega antes de los `_process` del cuadro: dos para que el panel lo vea.)
	await tree.process_frame
	await tree.process_frame
	var row_after := panel.find_child("A-ESC-1", true, false)
	var select_text := (row_after.get_node("Select") as Button).text if row_after != null else ""
	check(row_after != null and row_after == row_before and select_text.contains("5/5"),
		"SP-02: tras la baja, el mismo renglón con el recuento al día («%s»)" % select_text)
	var late := _lab.spawn_soldier(Lab.FACTION_ID, Vector3(-6, 0, 13), Vector3.FORWARD)
	check(late != null and _lab.squads.squad_of(late.entity_id) == first[0],
		"SQ-02: tras la baja, el siguiente entra en A-ESC-1")
	_kill(late)
	_lab.wound_soldier(_lab.units[1], Lab.Casualty.DOWNED)
	await _h.wait_physics(2)
	# A-ESC-1: 5 vivos (uno abatido) → 4 capaces; A-ESC-3: 1 → 5 ≤ 6.
	var merged := panel.request_merge("A-ESC-3", "A-ESC-1")
	var after := _lab.squads.squads_of(Lab.FACTION_ID)
	check(merged.is_empty() and after.size() == 2 and _lab.squads.get_squad("A-ESC-3") == null
			and _lab.squads.squad_of(added[6].entity_id) == first[0] and first[0].member_ids.size() == 6
			and first[0].member_ids.has(_lab.units[1].entity_id),
		"SQ-03: con bajas se une: los miembros (también el abatido) pasan y A-ESC-3 desaparece («%s», %s)" % [
			merged, _describe(after)])
	await tree.process_frame
	await tree.process_frame
	check(panel.row_ids() == (["A-ESC-1", "A-ESC-2"] as Array[String]),
		"SP-02: al cambiar los escuadrones el panel rehace los renglones (%s)" % [panel.row_ids()])
	var red := _lab.spawn_soldier(LabField.HOSTILE_FACTION_ID, Vector3(20, 0, 20), Vector3.BACK)
	var red_squad := _lab.squads.squad_of(red.entity_id) if red != null else null
	check(red_squad != null and not _lab.squads.merge(red_squad.squad_id, "A-ESC-1").is_empty(),
		"SQ-03: no se une un escuadrón de otro bando")
	_kill(red)
	await _h.wait_physics(2)
	check(red_squad != null and _lab.squads.get_squad(red_squad.squad_id) == null,
		"SQ-04: un escuadrón sin miembros se disuelve")

	panel.toggle_policy("A-ESC-2")
	var manual := _lab.squads.get_squad("A-ESC-2").rescue_policy == Squad.RescuePolicy.MANUAL
	panel.toggle_policy("A-ESC-2")
	check(manual and _lab.squads.get_squad("A-ESC-2").rescue_policy == Squad.RescuePolicy.PRUDENT,
		"SP-01: el botón de rescate alterna automático (prudente) y manual")


# --- SQ-05: seleccionar el escuadrón o un soldado ---------------------------------------------------

func _check_selection() -> void:
	var squad := _lab.squads.squads_of(Lab.FACTION_ID)[0]
	_lab.wound_soldier(_lab.units[5], Lab.Casualty.DOWNED)
	await _h.wait_physics(2)
	var one := _lab.units[2]
	# Con la cámara en perspectiva (D195) el escuadrón no cabe entero lejos del centro: centrarla en él.
	_lab.tactical_camera.center_on(one.global_position)
	await tree.process_frame
	_h.click(_h.screen_of(one.get_center()))
	await tree.process_frame
	check(_lab.selection.selected_ids() == ([one.entity_id] as Array[String]), "SQ-05: un clic selecciona a un soldado")
	_double_click(_h.screen_of(one.get_center()))
	await tree.process_frame
	var expected: Array[String] = []
	for unit in _lab.squads.capable_members(squad):
		expected.append(unit.entity_id)
	expected.sort()
	check(_lab.selection.selected_ids() == expected and expected.size() == 5,
		"SQ-05: doble clic selecciona su escuadrón, sin el abatido (%s)" % [_lab.selection.selected_ids()])
	var other := _lab.units[3]
	_h.click(_h.screen_of(other.get_center()))
	await tree.process_frame
	check(_lab.selection.selected_ids() == ([other.entity_id] as Array[String]),
		"SQ-05: con el escuadrón seleccionado, un clic elige a un solo soldado")
	var destination := other.global_position + Vector3(0, 0, 6)
	_h.click(_h.screen_of(destination), false, MOUSE_BUTTON_RIGHT)
	await _h.wait_physics(3 * TICKS)
	check(other.global_position.distance_to(destination) < 1.0 and _lab.units[2].global_position.distance_to(one.global_position) < 0.01,
		"SQ-05: y se mueve solo él (a %.1f m del destino, pantalla %s)" % [other.global_position.distance_to(destination),
			_h.screen_of(destination)])
	_lab.selection.clear_selection()
	_lab.squad_panel.select_squad(squad.squad_id, false)
	check(_lab.selection.selected_ids() == expected, "SQ-05: el panel selecciona el escuadrón")


# --- RP-01: rescate manual --------------------------------------------------------------------------

func _check_manual() -> void:
	var squad := _lab.squads.squads_of(Lab.FACTION_ID)[0]
	_lab.squads.set_rescue_policy(squad.squad_id, Squad.RescuePolicy.MANUAL)
	var victim := _lab.units[5]
	var notices := _lab.care.manual_notice_count
	_lab.wound_soldier(victim, Lab.Casualty.DOWNED)
	var went := await _until(func() -> bool: return not _lab.care.rescuer_of(victim.entity_id).is_empty(), 5 * TICKS)
	check(not went and _lab.care.manual_notice_count == notices + 1,
		"RP-01: en manual nadie va solo en 5 s y se avisa una vez (%d avisos)" % (_lab.care.manual_notice_count - notices))
	var medic := _lab.units[4]
	var actor_ids: Array[String] = [medic.entity_id]
	var result := _lab.dispatcher.submit(_h.command(Command.Kind.TREAT, actor_ids, victim.global_position, victim.entity_id))
	# D138: primero lo arrastra a cubierto y después lo trata.
	var treated := await _until(func() -> bool: return victim.health.state == HealthComponent.State.WOUNDED_MOBILE, 30 * TICKS)
	check(result.accepted_actor_ids.size() == 1 and treated,
		"RP-01: la orden del jugador se acepta y lo trata («%s»)" % victim.health.describe())

	var second := _lab.units[3]
	_lab.wound_soldier(second, Lab.Casualty.DOWNED)
	await _h.wait_physics(TICKS)
	var still_alone := _lab.care.rescuer_of(second.entity_id).is_empty()
	_lab.squads.set_rescue_policy(squad.squad_id, Squad.RescuePolicy.PRUDENT)
	var rescuers: Dictionary = {}
	var went_after := await _until(func() -> bool:
		var holder := _lab.care.rescuer_of(second.entity_id)
		if not holder.is_empty():
			rescuers[holder] = true
		return not holder.is_empty(), 2 * TICKS)
	check(still_alone and went_after and rescuers.size() == 1,
		"RP-01: al pasar a prudente, va uno solo (%s)" % [rescuers.keys()])


# --- RP-02: prudente, el suprimido no va ------------------------------------------------------------

func _check_prudent_suppressed() -> void:
	var victim := _lab.units[5]
	var nearest := _lab.units[4]
	_lab.suppression.add_pressure(nearest, 0.5)
	_lab.wound_soldier(victim, Lab.Casualty.DOWNED)
	var holder := [""]
	await _until(func() -> bool:
		if not nearest.suppression.is_suppressed():
			_lab.suppression.add_pressure(nearest, 0.5)
		holder[0] = _lab.care.rescuer_of(victim.entity_id)
		return not holder[0].is_empty(), 2 * TICKS)
	check(not holder[0].is_empty() and holder[0] != nearest.entity_id and nearest.suppression.is_suppressed(),
		"RP-02: el más cercano está suprimido y va otro (%s)" % holder[0])


# --- RP-03: prudente, herido a la vista de una amenaza ----------------------------------------------

func _check_prudent_exposed() -> void:
	var victim := _lab.units[5]
	for unit in _lab.units:
		unit.fire_stance = Soldier.FireStance.HOLD_FIRE
	_lab.wound_soldier(victim, Lab.Casualty.DOWNED)
	var went := await _until(func() -> bool:
		_remember_threat()
		return not _lab.care.rescuer_of(victim.entity_id).is_empty(), 2 * TICKS)
	check(not went, "RP-03: herido a la vista de una amenaza y nadie puede cubrir: nadie va")
	var cover_fire := _lab.care.cover_fire_count
	for unit in _lab.units:
		unit.fire_stance = Soldier.FireStance.FIRE_AT_WILL
	var went_covered := await _until(func() -> bool:
		_remember_threat()
		return not _lab.care.rescuer_of(victim.entity_id).is_empty() and _lab.care.cover_fire_count > cover_fire, 3 * TICKS)
	check(went_covered, "RP-03: con alguien que puede cubrirlo, va y lo cubren con fuego (%d coberturas)" % (
		_lab.care.cover_fire_count - cover_fire))


# --- RP-04: prudente, primero los de su escuadrón ---------------------------------------------------

func _check_other_squad() -> void:
	# Un azul de otro escuadrón justo al lado del herido: va uno de A-ESC-1 aunque esté más lejos.
	var victim := _lab.units[5]
	var outsider := _lab.spawn_soldier(Lab.FACTION_ID, victim.global_position + Vector3(1, 0, 1), Vector3.FORWARD)
	await _h.wait_physics(2)
	_lab.wound_soldier(victim, Lab.Casualty.DOWNED)
	var holder := [""]
	await _until(func() -> bool:
		holder[0] = _lab.care.rescuer_of(victim.entity_id)
		return not holder[0].is_empty(), 2 * TICKS)
	var own := _lab.squads.squad_of(victim.entity_id)
	check(outsider != null and _lab.squads.squad_of(outsider.entity_id) != own and own.has_member(holder[0]),
		"RP-04: va uno de su escuadrón aunque el de otro esté más cerca (%s)" % holder[0])
	if outsider == null:
		return
	# El de otro escuadrón cae y en el suyo no queda nadie capaz: coopera A-ESC-1, salvo en manual.
	_lab.squads.set_rescue_policy(own.squad_id, Squad.RescuePolicy.MANUAL)
	_lab.wound_soldier(outsider, Lab.Casualty.DOWNED)
	var went := await _until(func() -> bool: return not _lab.care.rescuer_of(outsider.entity_id).is_empty(), 2 * TICKS)
	check(not went, "RP-04: un escuadrón en manual no presta a nadie")
	_lab.squads.set_rescue_policy(own.squad_id, Squad.RescuePolicy.PRUDENT)
	var helper := [""]
	await _until(func() -> bool:
		helper[0] = _lab.care.rescuer_of(outsider.entity_id)
		return not helper[0].is_empty(), 2 * TICKS)
	check(own.has_member(helper[0]),
		"RP-04: si en su escuadrón no queda nadie capaz, va uno de otro escuadrón cercano (%s)" % helper[0])


# --- RTS-019: minimapa ------------------------------------------------------------------------------

func _check_minimap() -> void:
	var minimap := _lab.minimap
	var rect := _lab.map_rect()
	var probe := Vector3(7.5, 0, -12.25)
	var back := minimap.map_to_world(minimap.world_to_map(probe))
	check(back.distance_to(probe) < 0.1 and minimap.world_to_map(Vector3(rect.position.x, 0, rect.position.y)).length() < 0.5
			and minimap.world_to_map(Vector3(rect.end.x, 0, rect.end.y)).distance_to(minimap.size) < 0.5,
		"MM-01: mundo ↔ minimapa ida y vuelta (%.3f m) y esquinas" % back.distance_to(probe))

	var selected_before := _lab.selection.selected_ids()
	var target := Vector3(10, 0, 15)
	var pixel := minimap.global_position + minimap.world_to_map(target)
	_h.click(pixel)
	await tree.process_frame
	var pivot := _lab.tactical_camera.position
	check(Vector2(pivot.x, pivot.z).distance_to(Vector2(target.x, target.z)) < 0.5 and _lab.selection.selected_ids() == selected_before,
		"MM-02: clic en el minimapa centra la cámara (%.1f, %.1f) sin tocar la selección" % [pivot.x, pivot.z])
	var target2 := Vector3(-12, 0, -5)
	_h.mouse_button(pixel, true)
	var motion := InputEventMouseMotion.new()
	motion.position = minimap.global_position + minimap.world_to_map(target2)
	motion.global_position = motion.position
	_h.viewport.push_input(motion)
	_h.mouse_button(motion.position, false)
	await tree.process_frame
	pivot = _lab.tactical_camera.position
	check(Vector2(pivot.x, pivot.z).distance_to(Vector2(target2.x, target2.z)) < 0.5,
		"MM-02: arrastrando, la cámara sigue al cursor (%.1f, %.1f)" % [pivot.x, pivot.z])

	var victim := _lab.units[5]
	_lab.wound_soldier(victim, Lab.Casualty.DOWNED)
	var dead := _lab.units[4]
	_kill(dead)
	await _h.wait_physics(2)
	var marks := _marks_by_id(minimap)
	check(marks.get(victim.entity_id, -1) == Minimap.Mark.CASUALTY and marks.get(_lab.units[0].entity_id, -1) == Minimap.Mark.ALLY
			and not marks.has(dead.entity_id),
		"MM-03: el abatido es naranja, el capaz azul y el muerto no sale")

	# Un enemigo que existe pero que nadie de los míos recuerda: no sale (doc 11).
	var hidden := _lab.spawn_soldier(LabField.HOSTILE_FACTION_ID, FAR_CORNER, Vector3.BACK)
	await _h.wait_physics(2)
	for unit in _lab.units:
		if hidden != null and unit.faction_id == Lab.FACTION_ID:
			unit.memory.forget(hidden.entity_id)
	marks = _marks_by_id(minimap)
	var hidden_unknown := hidden != null and not marks.has(hidden.entity_id)
	_lab.units[0].memory.observe("B-SEEN", Vector3(5, 0, 20), _lab.clock.tick)
	_lab.units[1].memory.observe("B-OLD", Vector3(-5, 0, 20), _lab.clock.tick - 5 * TICKS)
	_lab.units[1].memory.end_scan({}, _lab.clock.tick)
	var all := minimap.marks()
	var seen_mark := _mark_of(all, "B-SEEN")
	var old_mark := _mark_of(all, "B-OLD")
	check(hidden_unknown and seen_mark.get("mark", -1) == Minimap.Mark.ENEMY_SEEN
			and old_mark.get("mark", -1) == Minimap.Mark.ENEMY_REMEMBERED and absf(old_mark.get("alpha", 0.0) - 0.5) < 0.05,
		"MM-04: enemigo oculto sin marca; visto en rojo; recordado con su confianza (%.2f)" % old_mark.get("alpha", -1.0))
	_check_minimap_instances(minimap)


## JUG-019: lo que se dibuja (instancias de los MultiMesh) es lo que dice `marks()`, en su orden:
## por marca, el halo o borde blanco y luego el círculo; los recordados, como anillos.
func _check_minimap_instances(minimap: Minimap) -> void:
	minimap.update_marks()
	var expected_discs: Array = []
	var expected_rings: Array = []
	for mark in minimap.marks():
		var at := minimap.world_to_map(mark["position"])
		match mark["mark"]:
			Minimap.Mark.ALLY:
				expected_discs.append([at, Minimap.DOT_RADIUS_PX, Minimap.ALLY_COLOR])
			Minimap.Mark.ALLY_SELECTED:
				expected_discs.append([at, Minimap.DOT_RADIUS_PX + 1.5, Color.WHITE])
				expected_discs.append([at, Minimap.DOT_RADIUS_PX, Minimap.ALLY_COLOR])
			Minimap.Mark.CASUALTY:
				expected_discs.append([at, -1.0, Color(Minimap.CASUALTY_COLOR, 0.35)])
				expected_discs.append([at, Minimap.CASUALTY_RADIUS_PX, Minimap.CASUALTY_COLOR])
			Minimap.Mark.ENEMY_SEEN:
				expected_discs.append([at, Minimap.DOT_RADIUS_PX, Minimap.ENEMY_COLOR])
			Minimap.Mark.ENEMY_REMEMBERED:
				expected_rings.append([at, 1.0, Color(Minimap.ENEMY_COLOR, clampf(mark["alpha"], 0.15, 1.0))])
	var same := func(drawn: Array[Dictionary], expected: Array) -> bool:
		if drawn.size() != expected.size():
			return false
		for i in drawn.size():
			var want: Array = expected[i]
			# El halo late: radio entre 1 y 1,6 veces el del abatido.
			var radius_ok: bool = drawn[i]["radius"] >= Minimap.CASUALTY_RADIUS_PX - 0.01 \
				and drawn[i]["radius"] <= Minimap.CASUALTY_RADIUS_PX * (1.0 + Minimap.PULSE_SCALE) + 0.01 				if want[1] < 0.0 else is_equal_approx(drawn[i]["radius"], want[1])
			if not radius_ok or drawn[i]["position"].distance_to(want[0]) > 0.01 \
					or not drawn[i]["color"].is_equal_approx(want[2]):
				return false
		return true
	var discs := minimap.drawn_instances()
	var rings := minimap.drawn_instances(true)
	check(not discs.is_empty() and not rings.is_empty() and same.call(discs, expected_discs) and same.call(rings, expected_rings),
		"MM-05: círculos y anillos dibujados como dicen las marcas (%d círculos, %d anillos)" % [discs.size(), rings.size()])


# --- Utilidades ------------------------------------------------------------------------------------

func _remember_threat() -> void:
	for unit in _lab.units:
		if unit.is_capable():
			unit.memory.observe("B-FAKE", THREAT_POSITION, _lab.clock.tick)


func _kill(soldier: Soldier) -> void:
	if soldier == null or soldier.is_dead():
		return
	_lab.damage.apply(_lab.damage.new_event("test", soldier.entity_id, soldier.get_center(), "test_fatal", FATAL_DAMAGE, _lab.clock.tick))


func _double_click(position: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.double_click = true
	event.position = position
	event.global_position = position
	_h.viewport.push_input(event)
	_h.mouse_button(position, false)


func _marks_by_id(minimap: Minimap) -> Dictionary:
	var found: Dictionary = {}
	for mark in minimap.marks():
		found[mark["id"]] = mark["mark"]
	return found


func _mark_of(all: Array[Dictionary], entity_id: String) -> Dictionary:
	for mark in all:
		if mark["id"] == entity_id:
			return mark
	return {}


func _describe(squads: Array[Squad]) -> String:
	var parts := PackedStringArray()
	for squad in squads:
		parts.append("%s:%d" % [squad.squad_id, squad.member_ids.size()])
	return ", ".join(parts)


func _until(condition: Callable, max_frames: int) -> bool:
	for i in max_frames:
		if condition.call():
			return true
		await tree.physics_frame
	return condition.call()
