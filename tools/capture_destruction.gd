extends SceneTree

## F8-1 (D296): capturas y medidas del laboratorio de destrucción. Abre el laboratorio como el menú,
## dispara artillería de 152 mm contra la planta baja de la casa del medio y fotografía antes, durante
## y después del derrumbe, y la vista de cargas (K). Imprime el coste del solucionador y los escombros.
## Uso (con ventana): Godot --resolution 1600x900 --path . --script res://tools/capture_destruction.gd -- <carpeta>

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
	var lab_houses := service.structures.filter(func(item: DestructibleStructure) -> bool: return item.building == null)
	var house: DestructibleStructure = lab_houses[1]
	var camera := Camera3D.new()
	camera.fov = 55.0
	lab.add_child(camera)
	camera.make_current()
	var focus := house.global_position + Vector3(0, 3, 0)
	camera.look_at_from_position(focus + Vector3(-6, 9, 24), focus)
	await _save("destruction_before.png")
	# JUG-107: una granada al pie de la fachada: marca de quemado en la pared y el suelo, sin daño.
	var south := _facade_point(house, 1.2)
	var alive_before := house.graph.alive_count()
	lab.explosions.detonate(GRENADE, lab.map.on_ground(south + Vector3(3.0, 0, 0.3)))
	await _wait(lab, 60)
	camera.look_at_from_position(south + Vector3(3.5, 1.5, 4.0), south + Vector3(3.0, 0.6, 0))
	await _save("destruction_grenade.png")
	print("[DESTR] granada: piezas rotas %d, celdas arrancadas %d, marcas %d" % [alive_before - house.graph.alive_count(),
		house.graph.last_removed.size(), lab.craters.surface_mark_count()])
	camera.look_at_from_position(focus + Vector3(-6, 9, 24), focus)
	# Mortero de 82 mm contra la fachada sur: un agujero, sin derrumbe.
	lab.explosions.detonate(MORTAR_82, south + Vector3(-3.0, 0, 0))
	await _wait(lab, 180)
	await _save("destruction_mortar.png")
	camera.look_at_from_position(south + Vector3(-3.0, 1.5, 4.5), south + Vector3(-3.0, 0.8, -0.4))
	await _save("destruction_mortar_close.png")
	camera.look_at_from_position(focus + Vector3(-6, 9, 24), focus)
	print("[DESTR] tras un mortero de 82 mm: en pie %d/%d, caídos y destruidos %d" % [house.graph.alive_count(),
		house.graph.element_count(), house.graph.element_count() - house.graph.alive_count()])
	# Tres de artillería a lo largo de la planta baja de la fachada sur.
	for k in 3:
		lab.explosions.detonate(ARTILLERY, south + Vector3(-2.5 + k * 3.0, 0, 0.2))
	camera.look_at_from_position(focus + Vector3(-10, 10, 34), focus + Vector3(0, 1, 6))
	await _wait(lab, 12)
	await _save("destruction_fragments.png")
	camera.look_at_from_position(focus + Vector3(-6, 9, 24), focus)
	await _wait(lab, 8)
	await _save("destruction_collapsing.png")
	var frames := 0
	var worst_ms := 0.0
	while frames < 1200 and not service.is_settled():
		var t0 := Time.get_ticks_usec()
		await physics_frame
		worst_ms = maxf(worst_ms, (Time.get_ticks_usec() - t0) / 1000.0)
		frames += 1
	await _save("destruction_after.png")
	camera.look_at_from_position(focus + Vector3(14, 6, 14), focus + Vector3(0, -1, 0))
	await _save("destruction_after_side.png")
	camera.look_at_from_position(focus + Vector3(-4, 14, 30), focus + Vector3(0, -2, 10))
	await _save("destruction_scatter.png")
	print("[DESTR] fragmentos %d (en el aire %d); el más lejano a %.1f m de la casa" % [service.fragments.fragment_count(),
		service.fragments.flying_count(), service.fragments.farthest_from(house.global_position)])
	print("[DESTR] tras 3 de artillería: en pie %d/%d; asentado en %d pasos (peor paso %.1f ms con dibujo); escombros %d, pulverizados %d; solucionador %.2f ms/pasada en %d pasadas" % [
		house.graph.alive_count(), house.graph.element_count(), frames, worst_ms, service.rubble_count(), service.pulverized,
		service.solver_usec / 1000.0 / maxf(service.solver_passes, 1), service.solver_passes])
	for structure in service.structures:
		structure.set_stress_view(true)
	var other: DestructibleStructure = lab_houses[0]
	camera.look_at_from_position(other.global_position + Vector3(4, 9, 20), other.global_position + Vector3(0, 2.5, 0))
	await _save("destruction_stress.png")
	quit()


## Punto en el suelo delante de la fachada sur (z positivo local) de `structure`, a `height` m.
func _facade_point(structure: DestructibleStructure, height: float) -> Vector3:
	var box := AABB()
	for i in structure.graph.element_count():
		box = structure.graph.world_box(i) if i == 0 else box.merge(structure.graph.world_box(i))
	return structure.global_transform * Vector3(box.get_center().x, height, box.end.z + 0.4)


func _wait(_lab: MapLab, frames: int) -> void:
	for i in frames:
		await physics_frame


func _save(file_name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURE] %s -> %s" % [path, error_string(error)])
