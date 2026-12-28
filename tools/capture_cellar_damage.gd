extends SceneTree

## JUG-309: la bodega antes y después de las explosiones de 152 mm, y si se llega al fondo del pozo.
## Uso (con ventana): Godot --resolution 1600x900 --path . --script res://tools/capture_cellar_damage.gd -- <carpeta> <semilla> [entrada|dentro]
const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const HEAVY: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_152.tres")

var _dir: String
var _seed: int
var _lab: MapLab
var _vault: CellarVault
var _camera: Camera3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_dir = args[0]
	_seed = int(args[1])
	var map := MapData.new()
	map.map_id = "captura_bodega_rota"
	map.size_m = 128
	map.heights = PackedFloat32Array()
	map.heights.resize(map.side() * map.side())
	var item := map.add_object("cellar", Vector3.ZERO, 0.0, {"seed": _seed})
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
		_vault = structure.vault if structure.vault != null else _vault
	_camera = Camera3D.new()
	_camera.fov = 45.0
	_lab.add_child(_camera)
	_camera.make_current()
	for i in 40:
		await process_frame
	# Sin humo ni llamas: se mira lo que queda.
	_lab.explosions.smoke = null
	_lab.explosions._effects_parent = null
	_lab.structures.dust_sink = func(_at: Vector3, _color: Color, _cells: int) -> void: pass
	var spec := _vault.earth.spec
	await _shots("0")
	# JUG-310: el cuello y la escalera rotos, por fuera, por dentro y con las plantas de arriba ocultas.
	# JUG-312: derrumbada y con cráteres alrededor.
	if args.size() > 2 and args[2] == "pozo":
		await _shell(spec.neck.get_center().x, spec.neck.position.y + 0.5)
		_vault.damage = CellarVault.roof_strength() - 1.0
		await _shell(spec.half.x - 1.1, 0.6)
		await _settle()
		await _pit("a")
		for k in 10:
			var angle := TAU * k / 10.0 + 0.3
			await _shell(cos(angle) * (spec.half.x + (0.9 if k % 2 == 0 else 0.1)), sin(angle) * (spec.half.y + (0.9 if k % 2 == 0 else 0.1)))
			if k == 4:
				await _settle()
				await _pit("b")
		await _settle()
		await _settle()
		await _pit("c")
		quit()
		return
	# JUG-311: la escalera rota, con el techo del cuello caído.
	if args.size() > 2 and args[2] == "escalera":
		await _stairs("entera")
		await _shell(spec.neck.get_center().x, spec.neck.position.y + 0.5)
		await _shell(spec.neck.get_center().x, spec.neck.position.y + 1.6)
		await _settle()
		await _stairs("cuello")
		await _shell(spec.neck.get_center().x, spec.neck.position.y + 1.2)
		await _settle()
		await _stairs("rota")
		print("[ESCALERA] peldaños rotos %d, pasamanos %s" % [_vault.stair.broken_count(), _vault.stair.banister_gone])
		quit()
		return
	if args.size() > 2 and args[2] == "dentro":
		await _shell(spec.neck.get_center().x, spec.neck.position.y + 0.5)
		await _shell(spec.neck.end.x + 0.6, spec.neck.get_center().y)
		await _settle()
		await _shots("roto")
		await _stairs("escalera")
		_lab.set_physics_process(false)
		_vault.building.set_view_level(0)
		_lab._update_cutaways()
		await _shots("sotano")
		_vault.building.set_view_level(1)
		_lab._update_cutaways()
		_vault.collapse()
		await _settle()
		await _shots("caido")
		await _stairs("caida")
		quit()
		return
	if args.size() > 2:
		await _shell(spec.neck.get_center().x, spec.neck.position.y + 0.5)
		await _settle()
		await _shots("entrada")
		quit()
		return
	await _shell(spec.half.x - 1.1, 0.6)
	await _settle()
	await _shots("1")
	for k in 6:
		await _shell(spec.half.x - 1.1 + (k % 3 - 1) * 0.5, 0.6 + (k / 3) * 0.6)
	await _settle()
	await _shots("7")
	print("[BODEGA] daño %.1f de %.1f; hilo principal %.1f + %.1f ms, otro hilo %.1f" % [_vault.damage, CellarVault.roof_strength(), _vault.earth.last_start_usec / 1000.0,
		_vault.earth.last_apply_usec / 1000.0, _vault.earth.last_compute_usec / 1000.0])
	await _shell(spec.half.x - 1.1, 0.6)
	await _settle()
	await _shots("8")
	for z: float in [-1.0, 0.8]:
		await _shell(spec.half.x - 0.6, z)
	await _settle()
	_camera.look_at_from_position(_vault.building.to_global(Vector3(-2.5, 7.0, 2.0)), _vault.building.to_global(Vector3(2.0, 1.6, 0.0)))
	await _save("paredes")
	var nav := _lab.navigation_region.get_navigation_map()
	for z: float in [4.6, 3.8, 3.0, 2.2, 1.4, 0.6, -0.4]:
		var goal := _vault.building.to_global(Vector3(0.9, 3.0 + _vault.earth.height_at(0.9, z), z))
		var near := NavigationServer3D.map_get_closest_point(nav, goal)
		var path := NavigationServer3D.map_get_path(nav, Vector3(0, 0, -20), near, true)
		print("[BODEGA] z %.1f: suelo %.2f, navegación a %.2f m (alto %.2f), el camino acaba a %.2f m" % [z, goal.y, near.distance_to(goal), near.y,
			path[-1].distance_to(near) if not path.is_empty() else -1.0])
	quit()


func _shell(x: float, z: float) -> void:
	var above := _vault.building.to_global(Vector3(x, 12.0, z))
	var hit := _lab.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(above, above + Vector3.DOWN * 20.0, 1))
	_lab.explosions.detonate(HEAVY, hit["position"])
	for i in 20:
		await physics_frame


## Hasta que se va el humo.
func _settle() -> void:
	for i in 240:
		await physics_frame


func _shots(label: String) -> void:
	var c := _vault.building.global_position + Vector3(0, 3, 0)
	_camera.look_at_from_position(c + Vector3(6.5, 5.0, -8.5), c + Vector3(0, 0, 0))
	await _save("%s_frente" % label)
	_camera.look_at_from_position(c + Vector3(5.0, 9.0, 5.5), c + Vector3(0, -0.8, 0))
	await _save("%s_arriba" % label)


func _pit(label: String) -> void:
	var c := _vault.building.global_position + Vector3(0, 2.0, 0)
	_camera.look_at_from_position(c + Vector3(5.5, 7.5, -3.5), c)
	await _save("%s_1" % label)
	_camera.look_at_from_position(c + Vector3(-6.0, 6.5, 3.0), c)
	await _save("%s_2" % label)


func _stairs(label: String) -> void:
	var spec := _vault.earth.spec
	var x := spec.neck.get_center().x
	_camera.look_at_from_position(_vault.building.to_global(Vector3(x, 6.6, spec.neck.position.y - 1.6)), _vault.building.to_global(Vector3(x + 0.3, 1.6, 0.6)))
	await _save("%s_puerta" % label)
	_camera.look_at_from_position(_vault.building.to_global(Vector3(spec.half.x - 0.4, 2.2, spec.half.y - 0.5)), _vault.building.to_global(Vector3(x, 1.6, -1.0)))
	await _save("%s_fondo" % label)


func _save(label: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dir.path_join("s%d_%s.png" % [_seed, label]))
