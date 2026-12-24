extends SceneTree

## JUG-222: costo de los cuerpos que empujan el humo (con ventana: necesita GPU). En el laboratorio de
## vehículos tira una granada de humo, espera 15 s y mide la simulación del fluido en la GPU (marcas
## smoke_sim_*), el cuadro de GPU y el de CPU con 0, 1, 8 y 32 cuerpos que se mueven dentro del volumen
## (la mitad cápsulas de vehículo, la mitad de soldado; los pone un nodo antes del volumen en cada cuadro).
## JUG-223: con `quietos`, los mismos cuerpos parados (velocidad 0: siguen siendo obstáculos).
## Uso: Godot --resolution 1600x900 --path . --script res://tools/profile_smoke_bodies.gd [-- quietos]

const VEHICLE_LAB: String = "res://content/maps/labs/lab_vehicle.tscn"


class BodyFeeder:
	extends Node
	var fluid: SmokeFluid
	var center: Vector3
	var count: int = 0
	var still: bool = false
	var _t: float = 0.0

	func _process(delta: float) -> void:
		if not still:
			_t += delta
		for k in count:
			var angle := TAU * float(k) / maxf(count, 1) + _t * 0.4
			var at := center + Vector3(cos(angle), 0.0, sin(angle)) * (4.0 + float(k % 4) * 2.5)
			var heading := Vector3(-sin(angle), 0.0, cos(angle))
			var velocity := Vector3.ZERO if still else heading * 6.0
			if k % 2 == 0:
				var axis := heading * 1.7
				at.y += 1.4
				fluid.add_body(at - axis, at + axis, 1.6, velocity)
			else:
				fluid.add_body(at + Vector3.UP * 0.45, at + Vector3.UP * 1.35, 0.45, velocity)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SmokeFluid.profile_gpu = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var lab: VehicleLab = (load(VEHICLE_LAB) as PackedScene).instantiate()
	lab.manual_control = false
	lab.with_sound = false
	root.add_child(lab)
	await _frames(2)
	for node in lab.find_children("*", "CanvasLayer", true, false):
		(node as CanvasLayer).visible = false
	lab.camera_locked = true
	var v := lab.vehicle
	var bote := v.global_position + Vector3(0.0, 0.0, -30.0)
	bote.y = VehicleLab.ground_height(bote.x, bote.z)
	lab.smoke.add_cloud(bote)
	await _frames(60 * 15)
	var fluid: SmokeFluid = null
	for f in lab.smoke_volumes.volumes:
		if f.active and f.contains(bote, 0.0):
			fluid = f
	if fluid == null:
		print("[PROF] sin volumen activo")
		quit(1)
		return
	var feeder := BodyFeeder.new()
	feeder.fluid = fluid
	feeder.still = OS.get_cmdline_user_args().has("quietos")
	var wind := Vector3(SmokeFluid.DEFAULT_WIND.x, 0.0, SmokeFluid.DEFAULT_WIND.z).normalized()
	feeder.center = bote + wind * 8.0
	lab.smoke_volumes.add_child(feeder)
	lab.smoke_volumes.move_child(feeder, 0)
	lab.camera.look_at_from_position(feeder.center + Vector3(0.0, 12.0, 20.0), feeder.center)
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var rd := RenderingServer.get_rendering_device()
	for round in 2:
		for n in [0, 1, 8, 32]:
			feeder.count = n
			await _frames(30)
			var gpu := 0.0
			var cpu := 0.0
			var sim := 0.0
			var batches := 0
			var steps0 := fluid.steps
			var frames := 240
			for f in frames:
				var t0 := Time.get_ticks_usec()
				await process_frame
				cpu += (Time.get_ticks_usec() - t0) / 1000.0
				gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
				var begin := -1.0
				for i in rd.get_captured_timestamps_count():
					var name := rd.get_captured_timestamp_name(i)
					if name == "smoke_sim_begin":
						begin = rd.get_captured_timestamp_gpu_time(i)
					elif name == "smoke_sim_end" and begin >= 0.0:
						sim += (rd.get_captured_timestamp_gpu_time(i) - begin) / 1000000.0
						batches += 1
						begin = -1.0
			var steps := maxi(fluid.steps - steps0, 1)
			print("[PROF]   por paso de simulación: %.3f ms de GPU (%d pasos, %d tandas medidas)" % [
				sim / maxf(batches, 1) * float(batches) / float(steps), steps, batches])
			print("[PROF] vuelta %d, %2d cuerpos (%d en el volumen): simulación GPU %.3f ms, GPU del cuadro %.2f ms, CPU del cuadro %.2f ms" % [
				round + 1, n, fluid.body_count(), sim / frames, gpu / frames, cpu / frames])
	quit()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
