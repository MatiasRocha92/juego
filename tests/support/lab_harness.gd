class_name LabHarness
extends RefCounted

## Monta un laboratorio (por defecto el de movimiento) en un SubViewport de 1152 × 648
## (D027: en headless la ventana raíz mide 64 × 64 px) y envía entrada por el viewport,
## el mismo camino que el ratón y el teclado.

const LAB_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_movement.tscn")
const VIEWPORT_SIZE: Vector2i = Vector2i(1152, 648)
## Alto ortográfico de la vista de conjunto (DEFAULT_SIZE de la cámara antes de D195).
const OVERVIEW_SIZE: float = 54.0

var tree: SceneTree
var viewport: SubViewport
var lab: Lab
var _scene: PackedScene


func _init(scene_tree: SceneTree, scene: PackedScene = LAB_SCENE) -> void:
	tree = scene_tree
	_scene = scene


func open() -> Lab:
	if viewport == null:
		viewport = SubViewport.new()
		viewport.size = VIEWPORT_SIZE
		tree.root.add_child(viewport)
	lab = _scene.instantiate()
	viewport.add_child(lab)
	if not lab.is_ready_for_commands:
		await lab.ready_for_commands
	return lab


func close_lab() -> void:
	lab.queue_free()
	await tree.process_frame


func dispose() -> void:
	viewport.queue_free()
	await tree.process_frame


func wait_physics(frames: int) -> void:
	for i in frames:
		await tree.physics_frame


## JUG-078 (D265): tras una entrada del menú de la casa, la defienden. Espera como mucho `seconds` a
## que todos estén quietos a menos de 0,6 m de su puesto reservado dentro de `building`, y devuelve
## cuántos lo están.
func wait_defending(units: Array[Soldier], building: Building, seconds: float = 40.0) -> int:
	var inside := 0
	for frame in roundi(seconds * SimulationClock.TICKS_PER_SECOND):
		inside = 0
		for unit in units:
			var held := lab.cover.held_by(unit.entity_id)
			inside += 1 if held != null and building.room_at(held.position) != Building.OUTSIDE and not unit.locomotion.is_moving \
				and GroundMath.reach_distance(unit.global_position, held.position) <= 0.6 else 0
		if inside == units.size():
			return inside
		await tree.physics_frame
	return inside


## D195: vista de conjunto como la cámara ortográfica anterior (todo el laboratorio en pantalla),
## para pruebas de órdenes y selección que hacen clic en puntos repartidos por el mapa.
func overview_camera() -> void:
	lab.tactical_camera.use_orthographic(OVERVIEW_SIZE)


func screen_of(world_point: Vector3) -> Vector2:
	return lab.tactical_camera.camera.unproject_position(world_point)


func ids_of(units: Array[Soldier]) -> Array[String]:
	var ids: Array[String] = []
	for unit in units:
		ids.append(unit.entity_id)
	return ids


## Comando del jugador del Bando A, para enviar directamente al dispatcher.
func command(kind: Command.Kind, actor_ids: Array[String], target: Vector3 = Vector3.ZERO,
		target_entity_id: String = "", faction_id: String = Lab.FACTION_ID) -> Command:
	return lab.dispatcher.create_command(kind, CommandInput.ISSUER_ID, faction_id, actor_ids, target, target_entity_id)


func click(position: Vector2, shift: bool = false, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	mouse_button(position, true, shift, button)
	mouse_button(position, false, shift, button)


func drag(from: Vector2, to: Vector2, shift: bool = false) -> void:
	mouse_button(from, true, shift)
	var motion := InputEventMouseMotion.new()
	motion.position = to
	motion.global_position = to
	viewport.push_input(motion)
	mouse_button(to, false, shift)


func mouse_button(position: Vector2, pressed: bool, shift: bool = false,
		button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	event.shift_pressed = shift
	event.position = position
	event.global_position = position
	viewport.push_input(event)


func key(keycode: Key, shift: bool = false) -> void:
	var event := InputEventKey.new()
	event.shift_pressed = shift
	event.keycode = keycode
	event.pressed = true
	viewport.push_input(event)
