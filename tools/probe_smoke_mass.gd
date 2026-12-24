extends SceneTree

## JUG-223: ¿los cuerpos borran humo? En el laboratorio de vehículos tira una granada de humo, espera 15 s,
## pone el Bradley dentro de la pluma y lo hace dar vueltas 60 s. Cada 5 s suma el humo de toda la rejilla
## (lectura de la GPU) y el que queda dentro de la cápsula, y saca capturas desde arriba al empezar y al
## terminar. `quieto`: el vehículo se queda parado adentro. `sin`: el vehículo no toca el humo (referencia).
## `sin_apartar`: es obstáculo pero borra el humo de las celdas que ocupa (como JUG-222). Con ventana (GPU):
##   Godot --resolution 1600x900 --fixed-fps 60 --path . --script res://tools/probe_smoke_mass.gd -- <carpeta>
##     [quieto] [sin|sin_apartar]

const VEHICLE_LAB: String = "res://content/maps/labs/lab_vehicle.tscn"

var _camera: Camera3D
var _out_dir: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	if args.has("sin"):
		SmokeVolumes.push_bodies = false
	if args.has("sin_apartar"):
		SmokeFluid.push_smoke_aside = false
	DirAccess.make_dir_recursive_absolute(_out_dir)
	var lab: VehicleLab = (load(VEHICLE_LAB) as PackedScene).instantiate()
	lab.manual_control = false
	lab.with_sound = false
	root.add_child(lab)
	await _physics(2)
	for node in lab.find_children("*", "CanvasLayer", true, false):
		(node as CanvasLayer).visible = false
	lab.camera_locked = true
	_camera = lab.camera
	var v := lab.vehicle
	var wind := Vector3(SmokeFluid.DEFAULT_WIND.x, 0.0, SmokeFluid.DEFAULT_WIND.z).normalized()
	var bote := v.global_position + Vector3(0.0, 0.0, -35.0)
	bote.y = VehicleLab.ground_height(bote.x, bote.z)
	lab.smoke.add_cloud(bote)
	await _physics(60 * 15)
	# Viento abajo del bote, sin pasarle por encima (el bote echa humo donde esté el vehículo).
	var spot := bote + wind * 15.0
	var fluid: SmokeFluid = null
	for f in lab.smoke_volumes.volumes:
		if f.active and f.contains(bote, 0.0):
			fluid = f
	# El salto: cuánto humo hay justo antes y justo después de poner el vehículo en lo espeso (la cápsula
	# ocupa de golpe ~250 celdas con humo).
	var before := _mass(fluid)
	v.place_on_ground(Vector3(spot.x, VehicleLab.ground_height(spot.x, spot.z), spot.z), 0.0)
	await _physics(3)
	print("[SALTO] antes %.1f, 3 cuadros después %.1f (%+.2f %%)" % [before, _mass(fluid),
		100.0 * (_mass(fluid) / maxf(before, 1e-6) - 1.0)])
	await _physics(27)
	var above := spot + Vector3.UP * 32.0
	await _shot("masa_inicio", above, spot)
	var first := _mass(fluid)
	print("[MASA] 0 s: %.1f" % first)
	# Vueltas cerradas (dirección a fondo, ~12 m de radio: el giro de las orugas no da para menos) durante
	# 60 s, unas tres vueltas.
	for k in 12:
		for f in 60 * 5:
			if not args.has("quieto"):
				v.set_drive(0.4, 1.0)
			await physics_frame
		_peak(fluid, v.global_position)
		print("[ADENTRO] humo dentro de la cápsula del vehículo: %.2f (máx. por celda %.3f)" % [_inside(fluid, v).x,
			_inside(fluid, v).y])
		print("[MASA] %d s: %.1f (%.1f %% del inicio), vehículo a %.1f m del centro, %.1f m/s, %.0f° girados" % [(k + 1) * 5,
			_mass(fluid), 100.0 * _mass(fluid) / maxf(first, 1e-6), v.global_position.distance_to(spot),
			v.linear_velocity.length(), rad_to_deg(v.rotation.y)])
	await _shot("masa_30s", above, spot)
	_peak(fluid, v.global_position)
	quit()


## Suma del humo claro y el hollín de toda la rejilla.
func _mass(fluid: SmokeFluid) -> float:
	var data := fluid.read_scalars()
	var total := 0.0
	for i in range(0, data.size(), 8):
		total += data.decode_half(i) + data.decode_half(i + 6)
	return total


## JUG-223: humo dentro de la cápsula del vehículo (la misma que usa SmokeVolumes): suma y máximo por celda.
func _inside(fluid: SmokeFluid, v: TrackedVehicle) -> Vector2:
	var data := fluid.read_scalars()
	var xf := v.global_transform
	var axis := xf.basis.z.normalized() * SmokeVolumes.VEHICLE_HALF_LENGTH_M
	var mid := xf * Vector3(0.0, SmokeVolumes.VEHICLE_AXIS_HEIGHT_M, 0.0)
	var a := mid - axis
	var seg := axis * 2.0
	# Media celda hacia adentro: lo que queda pegado al borde de la cápsula no cuenta.
	var radius := SmokeVolumes.VEHICLE_RADIUS_M - SmokeFluid.CELL_M * 0.5
	var d := SmokeFluid.DIMS
	var total := 0.0
	var top := 0.0
	for z in d.z:
		for y in d.y:
			for x in d.x:
				var c := fluid.cell_center(Vector3i(x, y, z))
				var t := clampf((c - a).dot(seg) / seg.length_squared(), 0.0, 1.0)
				if c.distance_to(a + seg * t) > radius:
					continue
				var i := (((z * d.y) + y) * d.x + x) * 8
				var value := data.decode_half(i) + data.decode_half(i + 6)
				total += value
				top = maxf(top, value)
	return Vector2(total, top)


## Diagnóstico: la celda con más humo y dónde está respecto del vehículo.
func _peak(fluid: SmokeFluid, at: Vector3) -> void:
	var data := fluid.read_scalars()
	var best := 0.0
	var best_i := 0
	for i in range(0, data.size(), 8):
		var r := data.decode_half(i)
		if r > best:
			best = r
			best_i = i / 8
	var d := SmokeFluid.DIMS
	var cell := Vector3i(best_i % d.x, (best_i / d.x) % d.y, best_i / (d.x * d.y))
	print("[MASA] pico %.2f en %s, a %s del vehículo" % [best, fluid.cell_center(cell), fluid.cell_center(cell) - at])


func _physics(count: int) -> void:
	for i in count:
		await physics_frame


func _shot(file_name: String, from: Vector3, at: Vector3) -> void:
	_camera.look_at_from_position(from, at, Vector3.FORWARD)
	paused = true
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_out_dir.path_join(file_name + ".png"))
	paused = false
