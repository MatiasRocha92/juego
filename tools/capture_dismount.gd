extends SceneTree

## JUG-257: capturas de subir y bajar del Bradley. Uso:
##   Godot --resolution 1920x1080 --path . --script res://tools/capture_dismount.gd -- <carpeta>
## Guarda bajando (a mitad del desembarco), abanico (todos en su puesto, de rodilla), escolta (andando, dos filas),
## escolta_parado (parado, de rodilla en sectores alternos), subiendo y bajo_fuego (tiro desde la izquierda: a la
## sombra del casco, a la derecha).

const LAB_SCENE: String = "res://content/maps/labs/lab_vehicle.tscn"
const RIFLE: ArmorPenetration = preload("res://content/definitions/vehicles/armor/ammo_rifle_ball.tres")

var _out: String
var _lab: VehicleLab


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out = args[0] if not args.is_empty() else OS.get_user_data_dir()
	DirAccess.make_dir_recursive_absolute(_out)
	_lab = (load(LAB_SCENE) as PackedScene).instantiate()
	_lab.manual_control = false
	_lab.with_sound = false
	_lab.crew_size = 11
	root.add_child(_lab)
	await process_frame
	var v := _lab.vehicle
	await _physics(60)
	_lab.camera_mode = 0
	_orbit(PI, 1.0, 26.0)
	v.crew.dismount()
	await _physics(60 * 7)
	await _shot("bajando.png")
	await _physics(60 * 10)
	await _shot("abanico.png")
	_orbit(PI, 0.35, 22.0)
	await _shot("abanico_bajo.png")
	_lab.drivers[v].move_to(v.global_position - v.global_transform.basis.z * 60.0)
	await _physics(60 * 25)
	_orbit(PI * 0.8, 0.6, 34.0)
	await _shot("escolta.png")
	var guard := 0
	while _lab.drivers[v].status == VehicleDriver.Status.MOVING and guard < 60 * 40:
		await physics_frame
		guard += 1
	await _physics(60 * 6)
	_orbit(PI, 1.05, 36.0)
	await _shot("escolta_parado.png")
	v.crew.embark()
	await _physics(60 * 6)
	_orbit(PI, 0.7, 26.0)
	await _shot("subiendo.png")
	# Bajo fuego: un tiro desde la izquierda y vuelven a bajar; se cubren a la derecha del casco.
	var guard2 := 0
	while v.crew.dismount_group.count() > 0 and guard2 < 60 * 30:
		await physics_frame
		guard2 += 1
	await _physics(60 * 3)
	var xf := v.global_transform
	v.damage_model.resolve_hit(xf * Vector3(-1.8, 1.0, 0.0), xf.basis * Vector3.RIGHT, xf.basis * Vector3.LEFT, RIFLE, 150.0, "ENEMIGO")
	v.crew.dismount()
	await _physics(60 * 15)
	_orbit(PI, 1.35, 24.0)
	await _shot("bajo_fuego.png")
	quit()


func _orbit(yaw: float, pitch: float, distance: float) -> void:
	_lab._orbit_yaw = yaw
	_lab._orbit_pitch = pitch
	_lab._orbit_distance = distance


func _physics(count: int) -> void:
	for i in count:
		await physics_frame


func _shot(file_name: String) -> void:
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := _out.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURA] %s -> %s" % [path, error_string(error)])
