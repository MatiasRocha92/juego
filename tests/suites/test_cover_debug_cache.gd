extends TestSuite

const LAB: PackedScene = preload("res://content/maps/labs/lab_field.tscn")


func run() -> void:
	var harness := LabHarness.new(tree, LAB)
	var lab := await harness.open()
	lab.process_mode = Node.PROCESS_MODE_DISABLED
	var view := lab.cover_debug
	view.visible = true
	view.call("_process", 0.0)
	var writes := view.mesh_update_count
	check(view.mesh.get_surface_count() == 1, "OPT-V01: cobertura visible genera una malla de líneas")
	for repeat in 20:
		view.call("_process", 0.0)
	check(view.mesh_update_count == writes, "OPT-V02: veinte cuadros idénticos conservan la malla")
	# Diccionarios mutables: la vista debe copiar valores, no retener la referencia.
	var face := lab.cover.surfaces()[0]
	face["center"] += Vector3(0.000001, 0, 0)
	view.call("_process", 0.0)
	check(view.mesh_update_count == writes + 1, "OPT-V03: cambio geométrico de un micrómetro se refleja")
	writes = view.mesh_update_count
	face["depths"][0] += 0.1
	view.call("_process", 0.0)
	check(view.mesh_update_count == writes + 1, "OPT-V04: cambia la profundidad de la fila en el mismo diccionario")
	# Añadir un puesto por la API real, sin activar IA ni generar lugares aleatorios.
	var author := Node3D.new()
	lab.add_child(author)
	var point := CoverPoint.new()
	author.add_child(point)
	point.position = Vector3(50, 0, -40)
	lab.cover.collect(author)
	var candidate := lab.cover.candidates().back() as CoverCandidate
	writes = view.mesh_update_count
	view.call("_process", 0.0)
	check(view.mesh_update_count == writes + 1, "OPT-V05: puesto añadido aparece sin recrear la vista")
	var unit := lab.player_units[0] as Soldier
	lab.cover.release_all(unit.entity_id)
	view.call("_process", 0.0)
	var reserved := view.reserved_count
	writes = view.mesh_update_count
	check(lab.cover.reserve(candidate.candidate_id, unit.entity_id), "OPT-V06: reserva real aceptada")
	view.call("_process", 0.0)
	check(view.reserved_count == reserved + 1 and view.mesh_update_count == writes + 1,
		"OPT-V07: reservar cambia color y contador")
	unit.set_selected(true)
	view.call("_process", 0.0)
	writes = view.mesh_update_count
	unit.position += Vector3(0.01, 0, 0)
	view.call("_process", 0.0)
	check(view.mesh_update_count == writes + 1, "OPT-V08: ruta del seleccionado sigue cada movimiento")
	writes = view.mesh_update_count
	unit.set_selected(false)
	view.call("_process", 0.0)
	check(view.mesh_update_count == writes + 1, "OPT-V09: quitar selección elimina la ruta")
	writes = view.mesh_update_count
	lab.cover.bump_revision(candidate.candidate_id)
	view.call("_process", 0.0)
	check(view.reserved_count == reserved and view.mesh_update_count == writes + 1,
		"OPT-V10: revisión invalida color de reserva en el cuadro siguiente")
	writes = view.mesh_update_count
	candidate.position += Vector3(0.01, 0, 0)
	candidate.normal = Vector3.RIGHT
	view.call("_process", 0.0)
	check(view.mesh_update_count == writes + 1, "OPT-V11: posición y normal actuales actualizan cruz y flecha")
	lab.cover.reserve(candidate.candidate_id, unit.entity_id)
	view.call("_process", 0.0)
	writes = view.mesh_update_count
	lab.clock.tick += int(CoverService.RESERVATION_EXPIRY_SECONDS * SimulationClock.TICKS_PER_SECOND) + 1
	view.call("_process", 0.0)
	check(view.reserved_count == 0 and view.mesh_update_count == writes + 1,
		"OPT-V16: caducidad por reloj cambia colores aunque no haya señal de liberación")
	writes = view.mesh_update_count
	lab.cover.remove(candidate.candidate_id)
	view.call("_process", 0.0)
	check(view.mesh_update_count == writes + 1, "OPT-V12: puesto destruido desaparece")
	view.visible = false
	view.call("_process", 0.0)
	writes = view.mesh_update_count
	check(view.mesh.get_surface_count() == 0 and view.reserved_count == 0, "OPT-V13: ocultar limpia malla y contador")
	view.call("_process", 0.0)
	check(view.mesh_update_count == writes, "OPT-V14: oculta no reenvía limpieza repetida")
	view.visible = true
	view.call("_process", 0.0)
	check(view.mesh.get_surface_count() == 1 and view.mesh_update_count == writes + 1, "OPT-V15: volver a mostrar restaura líneas")
	var empty := CoverService.new()
	lab.add_child(empty)
	empty.setup(lab.clock, lab.registry)
	view.setup(empty, lab.registry, [])
	view.call("_process", 0.0)
	check(view.mesh.get_surface_count() == 0 and view.reserved_count == 0, "OPT-V17: cambiar a servicio vacío elimina geometría anterior")
	await harness.close_lab()
	await harness.dispose()
