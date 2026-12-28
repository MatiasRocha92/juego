extends SceneTree

## JUG-311: una casa después de cada tanda de explosiones, por fuera, desde arriba y con las plantas de arriba ocultas.
## Uso (con ventana): Godot --resolution 1280x720 --path . --script res://tools/capture_house_damage.gd -- <carpeta> <semilla> <plantas>
const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const HEAVY: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_152.tres")
const LIGHT: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mortar_82.tres")

var _dir: String
var _lab: MapLab
var _house: DestructibleStructure
var _camera: Camera3D
var _tag: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_dir = args[0]
	var house_seed := int(args[1])
	var floors := int(args[2])
	_tag = "c%d_%d" % [house_seed, floors]
	var map := MapData.create(128, "captura_casa")
	var item := map.add_object("house", Vector3.ZERO, 0.0, {"seed": house_seed, "floors": floors})
	item.y = MapObjectBuilder.auto_base_height(map, item)
	map.spawns = []
	MapLab.pending_map = map
	change_scene_to_packed(PLAY_SCENE)
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			break
	_lab = current_scene as MapLab
	for node in _lab.find_children("*", "CanvasLayer", true, false):
		(node as CanvasLayer).visible = false
	for structure in _lab.structures.structures:
		_house = structure if structure.building != null else _house
	_camera = Camera3D.new()
	_camera.fov = 45.0
	_lab.add_child(_camera)
	_camera.make_current()
	for i in 40:
		await process_frame
	_lab.explosions.smoke = null
	_lab.explosions._effects_parent = null
	_lab.structures.dust_sink = func(_at: Vector3, _color: Color, _cells: int) -> void: pass
	seed(house_seed + 77)
	var rng := RandomNumberGenerator.new()
	rng.seed = house_seed + 5
	for k in 7:
		var x := rng.randf_range(-4.0, 4.0)
		var z := rng.randf_range(-3.0, 3.0)
		var above := _house.to_global(Vector3(x, 14.0, z))
		var hit := _lab.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(above, above + Vector3.DOWN * 20.0, 1))
		_lab.explosions.detonate(HEAVY if k % 2 == 0 else LIGHT, hit["position"])
		await _settle()
		if k == 1 or k == 3 or k == 6:
			await _shots(str(k + 1))
	quit()


func _settle() -> void:
	for i in 60:
		await physics_frame
	for i in 900:
		if _lab.structures.active_debris() == 0 and _lab.structures.fragments.flying_count() == 0 and not _lab.structures.is_settling() and not _house.is_busy():
			break
		await physics_frame


func _shots(label: String) -> void:
	for view: Array in [["a", Vector3(11, 7, 11)], ["b", Vector3(-11, 6, -11)], ["c", Vector3(2, 15, 5)]]:
		_camera.look_at_from_position(_house.to_global(view[1]), _house.to_global(Vector3(0, 1.8, 0)))
		for i in 6:
			await process_frame
		_camera.get_viewport().get_texture().get_image().save_png("%s/%s_%s_%s.png" % [_dir, _tag, label, view[0]])
