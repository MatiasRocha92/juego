extends SceneTree

## JUG-319 (D633): capturas de los dos tipos de trinchera, enteras y después de una bomba, desde cerca, desde adentro y desde
## la altura de juego. Sin interfaz.
## Uso (con ventana): Godot --resolution 1600x900 --path . --script res://tools/capture_trench_styles.gd -- <carpeta> [solo]

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const ARTILLERY_155: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_155.tres")
const LINES: Array = [
	[Vector2(-16, 6), Vector2(-9, 2), Vector2(-3, 7), Vector2(4, 3), Vector2(11, 6)],
	[Vector2(-16, 22), Vector2(-9, 17), Vector2(-3, 23), Vector2(4, 17), Vector2(12, 21)],
]

var _lab: MapLab
var _dir: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_dir = args[0]
	var map := MapData.create(96, "trincheras_estilos")
	map.add_spawn("A", Vector3(0, 0, 34), 0.0, 1)
	for z in map.side():
		for x in map.side():
			map.heights[map.index_of(x, z)] = 0.35 * sin(x * 0.13) * cos(z * 0.11)
	for n in 2:
		var points := PackedVector2Array()
		for p: Vector2 in LINES[n]:
			points.append(p)
		var road := map.add_road(MapData.Road.KIND_TRENCH, TrenchStyle.default_width(n) + 2.0 * Trench.BATTER, points)
		road.trench_style = n
	MapLab.pending_map = map
	change_scene_to_packed(PLAY_SCENE)
	for i in 1500:
		await process_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			break
	_lab = current_scene as MapLab
	await create_timer(3.5).timeout
	if args.has("puntos"):
		var file := FileAccess.open(_dir.path_join("puntos.txt"), FileAccess.WRITE)
		file.store_string(var_to_str(_lab.author_trenches[1].to_dict()))
		file.close()
		quit()
		return
	for layer in root.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	var camera := Camera3D.new()
	camera.fov = 50.0
	_lab.add_child(camera)
	camera.make_current()
	for n in 2:
		var label: String = ["mano", "maquina"][n]
		var trench: Trench = _lab.author_trenches[n]
		await _views(camera, trench, label)
	if args.has("solo"):
		quit()
		return
	for n in 2:
		var trench: Trench = _lab.author_trenches[n]
		var s := trench.length * 0.5
		_lab.explosions.detonate(ARTILLERY_155, _lab.map.on_ground(trench.point_at(s) + Vector3.UP.cross(trench.direction_at(s)) * 2.0))
	await create_timer(22.0).timeout
	for n in 2:
		await _views(camera, _lab.author_trenches[n], ["mano", "maquina"][n] + "_bomba", true)
	quit()


func _views(camera: Camera3D, trench: Trench, label: String, short: bool = false) -> void:
	var s := trench.length * 0.42
	var at := _lab.map.on_ground(trench.point_at(s))
	var dir := trench.direction_at(s)
	var left := Vector3.UP.cross(dir)
	camera.look_at_from_position(at - dir * 4.2 + left * 1.6 + Vector3.UP * 2.3, at + dir * 1.5 + Vector3.DOWN * 0.7)
	await _save("%s_cerca.png" % label)
	camera.look_at_from_position(at - left * 7.0 + Vector3.UP * 9.0 - dir * 3.0, at)
	await _save("%s_juego.png" % label)
	if short:
		return
	var inside := _lab.map.on_ground(trench.point_at(s - 2.0)) + Vector3.UP * 0.35
	camera.look_at_from_position(inside, _lab.map.on_ground(trench.point_at(s + 2.5)) + Vector3.DOWN * 0.75)
	await _save("%s_dentro.png" % label)
	camera.look_at_from_position(at + Vector3.UP * 26.0 + Vector3.BACK * 14.0, at)
	await _save("%s_lejos.png" % label)


func _save(name: String) -> void:
	for i in 8:
		await process_frame
	root.get_texture().get_image().save_png(_dir.path_join(name))
