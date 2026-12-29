extends SceneTree

## JUG-320 (D634): capturas del refuerzo de tablas y troncos y de los refugios: por fuera, por dentro con soldados, la cortina
## antes y durante una explosión, y después de una de 155 mm encima. Sin interfaz.
## Uso (con ventana): Godot --resolution 1280x720 --path . --script res://tools/capture_shelters.gd -- <carpeta> [solo] [precario]

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const LINES: Array = [
	[Vector2(-16, 6), Vector2(-5, 3), Vector2(5, 3), Vector2(16, 7)],
	[Vector2(-16, 24), Vector2(-5, 21), Vector2(5, 21), Vector2(16, 25)],
]

var _lab: MapLab
var _dir: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_dir = args[0]
	var map := MapData.create(96, "refugios")
	map.add_spawn("A", Vector3(0, 0, 12), 0.0, 8)
	for z in map.side():
		for x in map.side():
			map.heights[map.index_of(x, z)] = 0.2 * sin(x * 0.13) * cos(z * 0.11)
	for n in 2:
		var points := PackedVector2Array()
		for p: Vector2 in LINES[n]:
			points.append(p)
		var road := map.add_road(MapData.Road.KIND_TRENCH, TrenchStyle.default_width(n) + 2.0 * Trench.BATTER, points)
		road.trench_style = n
		road.trench_braced = true
	MapLab.pending_map = map
	change_scene_to_packed(PLAY_SCENE)
	for i in 1500:
		await process_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			break
	_lab = current_scene as MapLab
	var stubs: Array[Trench] = []
	for n in 2:
		var main: Trench = _lab.author_trenches[n]
		var plan := _lab.shelters.plan_at(main.point_at(main.length * 0.5) + Vector3(0, 0, -2.5), "dugout" if args.has("precario") else "logs")
		print("plan ", n, " ", plan["ok"], " ", plan["reason"])
		stubs.append(_lab.shelters.place_built(plan))
		if stubs[n] != null:
			_lab.shelters.shelter_of(stubs[n]).home_faction = _lab.registry.soldiers()[0].faction_id
	if args.has("interfaz"):
		await _interface(stubs)
		quit()
		return
	for layer in root.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	await create_timer(5.0).timeout
	var ids: Array[String] = []
	for soldier in _lab.registry.soldiers():
		ids.append(soldier.entity_id)
	var shelter := _lab.shelters.shelter_of(stubs[0])
	var spots: PackedVector3Array = shelter.room_spots[TrenchShelter.ROOM]
	var order := _lab.dispatcher.create_command(Command.Kind.MOVE, "p", _lab.registry.soldiers()[0].faction_id, ids, shelter.to_global(spots[2]))
	var result := _lab.dispatcher.submit(order)
	print("aceptados ", result.accepted_actor_ids.size(), " rechazados ", result.rejected_actor_ids.size(), " ", result.reason_by_actor.values())
	var camera := Camera3D.new()
	camera.fov = 50.0
	_lab.add_child(camera)
	camera.make_current()
	for n in 2:
		var tag: String = ["mano", "maquina"][n]
		var s := _lab.shelters.shelter_of(stubs[n])
		var main: Trench = _lab.author_trenches[n]
		_look(camera, s, Vector3(3.2, 3.1, -3.6), Vector3(0, 1.1, 0.4))
		await _save("%s_frente.png" % tag)
		_look(camera, s, Vector3(-7.5, 8.5, -6.5), Vector3(0, 1.0, 1.5))
		await _save("%s_juego.png" % tag)
		var k := main.length * 0.25
		var at := _lab.map.on_ground(main.point_at(k))
		var dir := main.direction_at(k)
		camera.look_at_from_position(at - dir * 2.0 + Vector3.UP * 0.5, at + dir * 2.5 + Vector3.DOWN * 0.8)
		await _save("%s_pared.png" % tag)
	await create_timer(13.0).timeout
	for soldier in _lab.registry.soldiers():
		print(soldier.entity_id, " adentro=", shelter.is_inside(soldier.global_position), " ", shelter.to_local(soldier.global_position))
	_look(camera, shelter, Vector3(-0.95, 1.75, 0.35), Vector3(0.35, 0.75, 3.2))
	camera.fov = 80.0
	await _save("dentro.png")
	camera.fov = 50.0
	_look(camera, shelter, Vector3(1.4, 1.75, -1.75), Vector3(0, 0.95, 0.1))
	await _save("cortina_antes.png")
	_lab.explosions.detonate(load("res://content/definitions/weapons/explosive_artillery_155.tres"), shelter.to_global(Vector3(-7.0, 1.3, -9.0)))
	for n in 4:
		await create_timer(0.12 if n < 2 else 0.25).timeout
		root.get_texture().get_image().save_png(_dir.path_join("cortina_%d.png" % n))
	print("cortina ", shelter.curtain.state, " resistencia ", TrenchShelters.integrity_of(stubs[0]))
	if args.has("solo"):
		quit()
		return
	var second := _lab.shelters.shelter_of(stubs[1])
	var frame := second.global_transform
	_lab.explosions.detonate(load("res://content/definitions/weapons/explosive_artillery_155.tres"), frame * Vector3(0.2, 2.5, 1.8))
	await create_timer(16.0).timeout
	print("hundido ", stubs[1].ruined, " refugios ", _lab.shelters.shelters.size())
	camera.look_at_from_position(frame * Vector3(-5.5, 7.5, -5.0), frame * Vector3(0, 0.5, 1.5))
	await _save("hundido.png")
	quit()


## El menú de T, la vista previa (verde y roja) y el interior con los techos quitados (R).
func _interface(stubs: Array[Trench]) -> void:
	await create_timer(4.0).timeout
	var shelter := _lab.shelters.shelter_of(stubs[1])
	_lab.tactical_camera.center_on(shelter.global_position + Vector3(-2, 0, 1.0))
	_lab.tactical_camera.zoom(-6)
	await create_timer(1.0).timeout
	_lab.trench_menu.open_at(_lab.author_trenches[1], true, false, Vector2(700, 300))
	await _save("menu.png")
	_lab.trench_menu.hide()
	_lab.shelter_planner.begin("dugout" if OS.get_cmdline_user_args().has("precario") else "logs")
	_lab.shelter_planner.set_physics_process(false)
	for n in 2:
		var at := shelter.global_position + Vector3(-7.0 if n == 0 else 1.0, 1.2, 1.5)
		_lab.shelter_planner.hover(_lab.shelter_planner.camera.unproject_position(at))
		await _save("vista_previa_%d.png" % n)
	_lab.shelter_planner.cancel()
	_lab.set_roofs_hidden(true)
	await _save("techos_quitados.png")


func _look(camera: Camera3D, shelter: TrenchShelter, from: Vector3, to: Vector3) -> void:
	camera.look_at_from_position(shelter.to_global(from), shelter.to_global(to))


func _save(name: String) -> void:
	for i in 8:
		await process_frame
	root.get_texture().get_image().save_png(_dir.path_join(name))
