extends SceneTree

## JUG-313: impactos HE de 30 mm (HeBurstFx) sobre pasto, hormigón, barro, pared y chapa, a varios tiempos. Con ventana:
##   Godot --resolution 960x540 --fixed-fps 60 --path . --script res://tools/capture_he_burst.gd -- <carpeta> [modo]
## Modos: `sitios` (una fila por superficie), `formas` (12 impactos seguidos en el pasto y la chapa, a 0,13 s),
## `rafaga` (10 tiros a 600/min con la cámara de la partida).
## Deja una hoja por modo: hoja_<modo>.png.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const SHELL: VehicleWeaponDefinition = preload("res://content/definitions/vehicles/2a42_30mm_he.tres")
const MOMENTS: Array[float] = [0.0, 0.034, 0.067, 0.134, 0.25, 0.45, 0.8]

var _lab: MapLab
var _camera: Camera3D
var _cells: Array[Image] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if not args.is_empty() else ProjectSettings.globalize_path("user://")
	var mode := args[1] if args.size() > 1 else "sitios"
	DirAccess.make_dir_recursive_absolute(out)
	MapLab.pending_map = MapLab.explosion_lab_map()
	change_scene_to_packed(PLAY_SCENE)
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			_lab = current_scene
			break
	for node in _lab.find_children("*", "CanvasLayer", true, false):
		(node as CanvasLayer).visible = false
	_camera = Camera3D.new()
	_camera.fov = 45.0
	root.add_child(_camera)
	var target := _lab.vehicle_force.spawn(MapLab.ENEMY_VEHICLE, _lab.map.on_ground(Vector3(30, 0, 0)), 0.0, "B-VEH-1", "B")
	target.place_on_ground(_lab.map.on_ground(Vector3(30, 0, 0)), 0.0)
	for i in 60:
		await physics_frame
	var columns := MOMENTS.size()
	match mode:
		"sitios":
			for site in [[Vector3(14, 0, 8), Vector3(0, 10, -30)], [Vector3(6, 0, 25), Vector3(0, 10, -30)], [Vector3(-30, 0, 4), Vector3(0, 10, -30)],
					[_wall(), Vector3(6, 0.5, 30)], [Vector3(30, 1.3, 0), Vector3(-30, 1, 8)]]:
				await _shoot(site[0], site[1])
				for k in MOMENTS.size():
					await _wait(MOMENTS[k] - (MOMENTS[k - 1] if k > 0 else 0.0))
					await _grab()
				await _clear()
		"formas":
			columns = 4
			for k in 12:
				var at: Vector3 = Vector3(14, 0, 8) if k < 8 else Vector3(30, 1.3, 0)
				await _shoot(at, Vector3(0, 10, -30) if k < 8 else Vector3(-30, 1, 8))
				await _wait(0.134)
				await _grab()
				var burst := _burst()
				print("[HE] %d: forma %s sobre %s" % [k, HeBurstFx.Pattern.keys()[burst.last_pattern], HeBurstFx.Surface.keys()[burst.last_surface]])
				await _clear()
		"rafaga":
			columns = 4
			var at := _lab.map.on_ground(Vector3(14, 0, 8))
			_camera.look_at_from_position(at + Vector3(0, 22, 26), at)
			_camera.make_current()
			_camera.reset_physics_interpolation()
			for k in 10:
				_fire(at + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3)), Vector3(-20, 12, 30))
				await _wait(0.1)
				if k > 5:
					await _grab()
	var sheet := Image.create(_cells[0].get_width() * columns, _cells[0].get_height() * ceili(float(_cells.size()) / columns), false, _cells[0].get_format())
	for k in _cells.size():
		sheet.blit_rect(_cells[k], Rect2i(Vector2i.ZERO, _cells[k].get_size()), Vector2i(k % columns * _cells[0].get_width(), k / columns * _cells[0].get_height()))
	sheet.save_png(out.path_join("hoja_%s.png" % mode))
	print("[HE] listo ", mode)
	quit()


## Un punto de la pared de la casa que mira al sur.
func _wall() -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(Vector3(1.5, 1.6, 10), Vector3(1.5, 1.6, -30), 1)
	var hit := _lab.get_world_3d().direct_space_state.intersect_ray(query)
	return hit["position"] if not hit.is_empty() else Vector3.ZERO


func _burst() -> HeBurstFx:
	var ground := _lab.vehicle_force.projectiles.impact_effect.burst
	var armor := _lab.vehicle_force.damage_effects.he_burst
	return armor if armor._now - armor._born[(armor._next + HeBurstFx.MAX_BURSTS - 1) % HeBurstFx.MAX_BURSTS] < 0.5 else ground


func _shoot(at: Vector3, from: Vector3) -> void:
	var point := _lab.map.on_ground(at) if at.y == 0.0 else at
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_camera.look_at_from_position(point + Vector3(5, 2.6, 13), point + Vector3(0, 1.8, 0))
	_camera.make_current()
	_camera.reset_physics_interpolation()
	await _wait(0.1)
	_fire(point, from)
	var before := _lab.vehicle_force.projectiles.impact_count
	for i in 60:
		await physics_frame
		if _lab.vehicle_force.projectiles.impact_count > before:
			break
	await process_frame


func _fire(point: Vector3, from: Vector3) -> void:
	_lab.vehicle_force.projectiles.fire(SHELL, point + from.normalized() * 14.0, -from.normalized() * SHELL.muzzle_velocity, "PRUEBA", RID(), false)


func _wait(seconds: float) -> void:
	var left := seconds
	while left > 0.001:
		await process_frame
		left -= root.get_process_delta_time()


func _grab() -> void:
	var speed := Engine.time_scale
	Engine.time_scale = 0.0
	await process_frame
	await RenderingServer.frame_post_draw
	_cells.append(root.get_texture().get_image())
	Engine.time_scale = speed


func _clear() -> void:
	_lab.smoke_volumes.clear()
	await _wait(1.8)
