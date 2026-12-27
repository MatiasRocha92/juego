extends SceneTree

## JUG-286: capturas del TOW en el laboratorio de vehículos (con ventana).
##   Godot --path . --script res://tools/capture_tow.gd -- <carpeta> [arbol | final]
## `final` (JUG-289): los dos finales del vehículo alcanzado, estalla enseguida y munición encendida que después estalla.

const LAB_SCENE: String = "res://content/maps/labs/lab_vehicle.tscn"

var _dir: String
var _lab: VehicleLab
var _cam: Camera3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_dir = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_dir)
	root.size = Vector2i(1280, 720)
	_cam = Camera3D.new()
	_cam.far = 2000.0
	_cam.fov = 45.0
	root.add_child(_cam)
	if OS.get_cmdline_user_args().has("arbol"):
		await _tree()
		quit()
		return
	_lab = (load(LAB_SCENE) as PackedScene).instantiate()
	_lab.manual_control = false
	_lab.with_sound = false
	root.add_child(_lab)
	await _wait(3)
	for node in _lab.find_children("*", "CanvasLayer", true, false):
		(node as CanvasLayer).visible = false
	_lab.camera_locked = true
	var v := _lab.vehicle
	var t := v.missile_launcher
	v.place_on_ground(Vector3(60.0, VehicleLab.ground_height(60.0, 80.0), 80.0), 0.0)
	var goal := Vector3(60.0, VehicleLab.ground_height(60.0, -60.0), -60.0)
	var victim := _lab.spawn_vehicle(goal, PI * 0.5, "BLANCO")
	await _wait(60)
	if OS.get_cmdline_user_args().has("final"):
		await _endings(t, victim, goal)
		quit()
		return
	_look(v, Vector3(-6, 4.2, -5), Vector3(-0.7, 2.6, 0))
	await _shot("1_guardado")
	t.raise()
	await _wait(110)
	await _shot("2_subiendo")
	await _wait(130)
	await _shot("3_levantado")
	_look(v, Vector3(-4.5, 3.8, 4.5), Vector3(-0.9, 2.8, 0))
	await _shot("4_tubos_atras")
	print("tiro: ", t.engage(victim.global_position + Vector3.UP, victim), " ", t.last_refusal)
	for i in 900:
		await physics_frame
		if t.missile != null:
			break
	# De costado a la salida, después de atrás.
	var ages: Array = [[0.05, Vector3(-9, 4, -5), Vector3(-0.8, 2.8, -4)], [0.12, Vector3(-9, 4, -8), Vector3(-0.8, 2.8, -7)],
		[0.2, Vector3.ZERO, Vector3.ZERO], [0.3, Vector3.ZERO, Vector3.ZERO], [0.45, Vector3(-13, 6, 6), Vector3(0, 1.0, 1)],
		[0.6, Vector3(-4, 5.5, 9), Vector3(0, 2.0, -60)]]
	for each: Array in ages:
		while t.missile != null and t.missile.age < float(each[0]):
			await physics_frame
		if t.missile == null:
			break
		if each[1] == Vector3.ZERO:
			var m := t.missile
			_cam.global_position = m.position + Vector3(-3.0, 0.8, 3.0)
			_cam.look_at(m.position)
		else:
			_look(v, each[1], each[2])
		await _shot("5_vuelo_%.2f" % each[0])
	_cam.global_position = goal + Vector3(-13.0, 5.0, 15.0)
	_cam.look_at(goal + Vector3.UP * 2.0)
	while t.missile != null:
		await physics_frame
	await _burst("6_impacto")
	_look(v, Vector3(-4, 5.5, 9), Vector3(0, 2.0, -30))
	await _wait(5)
	await _shot("7_cables")
	print("resultado: ", t.projectiles.last_result)
	print("cuadro del impacto: %d us (daño %s, dibujo %d)" % [t.projectiles.last_physics_usec, t.projectiles.last_result.get("usec"), _lab.explosions.last_effect_usec])
	# Segundo tiro: lo mismo sin lo que se carga la primera vez.
	t.projectiles.last_result = {}
	t.engage(victim.global_position + Vector3.UP, victim)
	for i in 900:
		await physics_frame
		if not t.projectiles.last_result.is_empty():
			break
	print("segundo impacto: %d us (daño %s, dibujo %d)" % [t.projectiles.last_physics_usec, t.projectiles.last_result.get("usec"), _lab.explosions.last_effect_usec])
	quit()


## Contra un árbol, en la partida.
func _tree() -> void:
	var map := MapData.create(256, "tow_arbol")
	map.add_spawn("A", Vector3(0, 0, 90), 180.0, 4)
	for k in 3:
		map.add_object("tree_broad", Vector3(-1.0 + k * 5.0, 0, -30.0 - k * 7.0), 40.0 * k)
	MapLab.pending_map = map
	var play := (load("res://content/maps/play/map_play.tscn") as PackedScene).instantiate() as MapLab
	root.add_child(play)
	while play.vehicle_force == null or play.vehicle_force.vehicles.is_empty():
		await physics_frame
	await _wait(5)
	for node in play.find_children("*", "CanvasLayer", true, false):
		(node as CanvasLayer).visible = false
	var v := play.vehicle_force.vehicles[0]
	v.place_on_ground(play.map.on_ground(Vector3(0, 0, 50)), 0.0)
	await _wait(60)
	var trunk := play.map.on_ground(Vector3(-1, 0, -30)) + Vector3.UP * 1.6
	print("tiro al árbol: ", play.vehicle_force.order_missile([v] as Array[TrackedVehicle], trunk))
	_cam.global_position = trunk + Vector3(-19.0, 5.0, 3.0)
	_cam.look_at(trunk + Vector3(0, 1.0, -6.0))
	var flying := play.vehicle_force.missiles
	for i in 900:
		await physics_frame
		if not flying.last_result.is_empty():
			break
	print("árbol: ", flying.last_result.get("through"), " ", flying.last_result.get("detonation_point"))
	await _burst("8_arbol")


## Secuencia de una explosión: segundos después del impacto.
func _burst(name: String) -> void:
	var waited := 0
	for frame: int in [1, 4, 9, 20, 45, 110]:
		await _wait(frame - waited)
		waited = frame
		await _shot("%s_%03d" % [name, frame])


func _look(v: TrackedVehicle, from: Vector3, to: Vector3) -> void:
	_cam.global_position = v.global_transform * from
	_cam.look_at(v.global_transform * to)


func _endings(t: VehicleMissileLauncher, victim: TrackedVehicle, goal: Vector3) -> void:
	_cam.global_position = goal + Vector3(-22.0, 9.0, 24.0)
	_cam.look_at(goal + Vector3.UP * 4.0)
	var armor := t.definition.armor.duplicate() as ArmorPenetration
	t.definition = t.definition.duplicate() as MissileDefinition
	t.definition.armor = armor
	for kind: String in ["explota", "municion"]:
		armor.kill_explode_chance = 1.0 if kind == "explota" else 0.0
		armor.kill_cookoff_chance = 1.0 - armor.kill_explode_chance
		victim.damage_model.dev_restore()
		await _wait(30)
		t.projectiles.last_result = {}
		print(kind, ": ", t.engage(victim.global_position + Vector3.UP, victim), " ", t.last_refusal)
		while t.projectiles.last_result.is_empty():
			await physics_frame
		var at := 0
		for frame: int in ([2, 10, 25, 45, 90, 200] if kind == "explota" else [2, 30, 60, 150, 230, 320]):
			await _wait(frame - at)
			at = frame
			await _shot("%s_%03d" % [kind, frame])
		print(kind, ": estalló ", victim.damage_model.exploded, " · ", victim.damage_model.status_text().left(120))


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


## Congela la simulación un par de cuadros y guarda la imagen.
func _shot(name: String) -> void:
	_cam.make_current()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dir.path_join(name + ".png"))
