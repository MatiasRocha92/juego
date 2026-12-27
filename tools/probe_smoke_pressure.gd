extends SceneTree

## JUG-288: compara la presión del fluido con distintas vueltas: una explosión de 155 mm en campo abierto; cada 0,5 s lee
## la velocidad y dice cuánto aire queda sin equilibrar (divergencia media, 1/s, donde hay humo), el humo total y su altura media.
##   Godot --fixed-fps 60 --path . --script res://tools/probe_smoke_pressure.gd -- <vueltas> [relajación]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	SmokeFluid.pressure_sweeps = maxi(int(args[0]), 1)
	if args.size() > 1:
		SmokeFluid.pressure_relax = float(args[1])
	SmokeFluid.profile_gpu = true
	var volumes := SmokeVolumes.new()
	root.add_child(volumes)
	volumes.setup(null)
	var camera := Camera3D.new()
	root.add_child(camera)
	await process_frame
	seed(1)
	var none: Array[Vector3] = []
	volumes.add_blast(Vector3(0, 1, 0), 10.8, none)
	var fluid: SmokeFluid = null
	for v in volumes.volumes:
		if v.active:
			fluid = v
	var gpu := 0.0
	var n := 0
	for k in 6:
		for f in 30:
			await process_frame
			var rd := RenderingServer.get_rendering_device()
			var from := 0
			for i in rd.get_captured_timestamps_count():
				if rd.get_captured_timestamp_name(i) == "smoke_sim_begin":
					from = rd.get_captured_timestamp_gpu_time(i)
				elif rd.get_captured_timestamp_name(i) == "smoke_sim_end":
					gpu += (rd.get_captured_timestamp_gpu_time(i) - from) / 1000000.0
					n += 1
		_measure(fluid, k)
	print("[presión] %s: %.2f ms de placa por paso" % [args, gpu / maxi(n, 1)])
	quit()


func _measure(fluid: SmokeFluid, k: int) -> void:
	var vel := fluid.read_velocity()
	var sca := fluid.read_scalars()
	var d := SmokeFluid.DIMS
	var sum := 0.0
	var count := 0
	var mass := 0.0
	var high := 0.0
	for z in range(1, d.z - 1, 2):
		for y in range(1, d.y - 1, 2):
			for x in range(1, d.x - 1, 2):
				var i := ((z * d.y + y) * d.x + x) * 8
				var smoke := sca.decode_half(i) + sca.decode_half(i + 4) + sca.decode_half(i + 6)
				if smoke < 0.01:
					continue
				mass += smoke
				high += smoke * y
				var div := vel.decode_half(i + 8) - vel.decode_half(i - 8) + vel.decode_half(i + d.x * 8 + 2) - vel.decode_half(i - d.x * 8 + 2) \
					+ vel.decode_half(i + d.x * d.y * 8 + 4) - vel.decode_half(i - d.x * d.y * 8 + 4)
				sum += absf(div / (2.0 * SmokeFluid.CELL_M))
				count += 1
	print("[presión] %.1f s: sin equilibrar %.4f 1/s · humo %.1f · alto medio %.2f m" % [(k + 1) * 0.5, sum / maxi(count, 1), mass, high / maxf(mass, 0.001) * SmokeFluid.CELL_M])
