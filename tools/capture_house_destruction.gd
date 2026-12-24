extends SceneTree

## JUG-108 (D298): capturas de las casas comunes del juego rompiéndose, en el laboratorio de destrucción.
## Mortero de 82 mm contra la fachada de la casa de dos plantas (agujero), artillería contra la planta
## baja (derrumbe parcial), artillería contra el tejado de la casa con veranda y contra la dañada.
## Uso (con ventana): Godot --resolution 1600x900 --path . --script res://tools/capture_house_destruction.gd -- <carpeta>

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const ARTILLERY: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_152.tres")
const MORTAR_82: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mortar_82.tres")
const GRENADE: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_m67.tres")

var _out_dir: String = ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else ProjectSettings.globalize_path("user://")
	MapLab.pending_map = MapLab.destruction_lab_map()
	MapLab.pending_structures = MapLab.destruction_lab_houses()
	change_scene_to_packed(PLAY_SCENE)
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			break
	var lab := current_scene as MapLab
	var service := lab.structures
	var houses: Array[DestructibleStructure] = []
	for structure in service.structures:
		if structure.building != null:
			houses.append(structure)
	print("[HOUSE] casas del juego destructibles: %d" % houses.size())
	for house in houses:
		print("[HOUSE] %s: %d piezas dormidas en %d cuerpos de la casa" % [house.structure_id, house.dormant_count(), house.host_count()])
	var camera := Camera3D.new()
	camera.fov = 55.0
	lab.add_child(camera)
	camera.make_current()
	var two := houses[0]
	var focus := two.global_position + Vector3(0, 3, 0)
	camera.look_at_from_position(focus + Vector3(-5, 7, 20), focus)
	await _save("house_before.png")
	var front := _front(two, 1.4)
	# Granada: solo hollín.
	lab.explosions.detonate(GRENADE, lab.map.on_ground(front + Vector3(2.5, 0, 0.3)))
	await _wait(40)
	# Mortero de 82 mm dos veces en el mismo sitio de la planta alta: un agujero.
	var upper := front + Vector3(-2.0, 2.9, 0.0)
	lab.explosions.detonate(MORTAR_82, upper)
	lab.explosions.detonate(MORTAR_82, upper)
	await _wait(150)
	await _save("house_mortar.png")
	print("[HOUSE] tras la granada y dos de 82 mm: dormidas %d, cuerpos de la casa %d, en pie %d/%d" % [two.dormant_count(),
		two.host_count(), two.graph.alive_count(), two.graph.element_count()])
	# Artillería contra la planta baja: derrumbe parcial.
	for k in 2:
		lab.explosions.detonate(ARTILLERY, front + Vector3(-1.5 + k * 3.0, -0.6, 0.1))
	await _wait(14)
	await _save("house_collapsing.png")
	var frames := 0
	var worst_ms := 0.0
	while frames < 1200 and not service.is_settled():
		var t0 := Time.get_ticks_usec()
		await physics_frame
		worst_ms = maxf(worst_ms, (Time.get_ticks_usec() - t0) / 1000.0)
		frames += 1
	await _save("house_after.png")
	camera.look_at_from_position(focus + Vector3(12, 5, 12), focus + Vector3(0, -1, 0))
	await _save("house_after_side.png")
	print("[HOUSE] tras 2 de artillería: en pie %d/%d; asentado en %d pasos (peor paso %.1f ms con dibujo); escombros %d" % [
		two.graph.alive_count(), two.graph.element_count(), frames, worst_ms, service.rubble_count()])
	# Casa con veranda: artillería contra el tejado.
	var veranda := houses[1]
	var vfocus := veranda.global_position + Vector3(0, 2, 0)
	camera.look_at_from_position(vfocus + Vector3(-6, 8, 18), vfocus)
	await _save("veranda_before.png")
	lab.explosions.detonate(ARTILLERY, veranda.global_position + Vector3(1.0, veranda.building.top_level() * 3.0 + 3.6, 0))
	await _settle(service)
	await _save("veranda_roof_hit.png")
	print("[HOUSE] veranda tras artillería en el tejado: en pie %d/%d, techo entero %s" % [veranda.graph.alive_count(),
		veranda.graph.element_count(), veranda.building.roof_body() != null])
	# Casa dañada: artillería contra la fachada.
	var damaged := houses[2]
	var dfocus := damaged.global_position + Vector3(0, 2, 0)
	camera.look_at_from_position(dfocus + Vector3(-6, 7, 18), dfocus)
	await _save("damaged_before.png")
	lab.explosions.detonate(ARTILLERY, _front(damaged, 0.8))
	await _settle(service)
	await _save("damaged_after.png")
	camera.look_at_from_position(dfocus + Vector3(0, 22, 10), dfocus)
	await _save("houses_top.png")
	print("[HOUSE] dañada tras artillería: en pie %d/%d; fragmentos %d; solucionador %.2f ms/pasada" % [damaged.graph.alive_count(),
		damaged.graph.element_count(), service.fragments.fragment_count(), service.solver_usec / 1000.0 / maxf(service.solver_passes, 1)])
	quit()


## Punto delante de la fachada de z positivo (local) de la casa, a `height` m sobre su suelo.
func _front(structure: DestructibleStructure, height: float) -> Vector3:
	var box := AABB()
	for i in structure.graph.element_count():
		box = structure.graph.world_box(i) if i == 0 else box.merge(structure.graph.world_box(i))
	return structure.global_transform * Vector3(box.get_center().x, height, box.end.z + 0.4)


func _settle(service: StructureService) -> void:
	for i in 1200:
		await physics_frame
		if service.is_settled() and i > 60:
			return


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _save(file_name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])
