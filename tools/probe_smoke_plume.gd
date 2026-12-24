extends SceneTree

## JUG-218: sonda de la pluma de una granada de humo (con ventana: necesita GPU). Cada segundo imprime el
## viento del volumen y del servicio, el humo total, dónde está su centro (viento abajo y de través, alto) y
## el largo donde se ve. Uso:
##   Godot --resolution 640x360 --fixed-fps 60 --path . --script res://tools/probe_smoke_plume.gd -- [semilla] [segundos]

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	SmokeWind.seed = int(args[0]) if not args.is_empty() else 1
	var seconds := float(args[1]) if args.size() > 1 else 40.0
	MapLab.pending_map = MapLab.explosion_lab_map()
	change_scene_to_packed(PLAY_SCENE)
	var lab: MapLab = null
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			lab = current_scene
			break
	var point := lab.map.on_ground(Vector3(-36, 0, 6))
	var flat := Vector3(SmokeFluid.DEFAULT_WIND.x, 0.0, SmokeFluid.DEFAULT_WIND.z).normalized()
	var side := flat.cross(Vector3.UP).normalized()
	lab.smoke.add_cloud(point)
	var age := 0.0
	var next := 1.0
	while age < seconds:
		await process_frame
		age += root.get_process_delta_time()
		if age < next:
			continue
		next += 2.0
		var volume: SmokeFluid = null
		for v in lab.smoke_volumes.volumes:
			if v.active and v.contains(point, 0.0):
				volume = v
		if volume == null:
			print("[SONDA] %.0f s: sin volumen" % age)
			continue
		var data := volume.read_scalars()
		var vel := volume.read_velocity()
		var bin_v: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
		var bin_w: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
		var dims := SmokeFluid.DIMS
		var total := 0.0
		var centroid := Vector3.ZERO
		var length := 0.0
		for z in dims.z:
			for y in dims.y:
				for x in dims.x:
					var r := data.decode_half(((z * dims.y + y) * dims.x + x) * 8)
					if r < 0.004:
						continue
					var at := volume.cell_center(Vector3i(x, y, z)) - point
					total += r
					var ci := ((z * dims.y + y) * dims.x + x) * 8
					# Tramos: detrás del bote, 0-5, 5-10, 10-20, 20-30, 30+.
					var ahead := at.dot(flat)
					var b := 0 if ahead < 0.0 else (1 if ahead < 5.0 else (2 if ahead < 10.0 else clampi(floori(ahead / 10.0) + 2, 3, 5)))
					bin_v[b] += Vector3(vel.decode_half(ci), vel.decode_half(ci + 2), vel.decode_half(ci + 4)) * r
					bin_w[b] += r
					centroid += Vector3(at.dot(flat), at.y, at.dot(side)) * r
					if r >= 0.02:
						length = maxf(length, Vector2(at.x, at.z).length())
		centroid /= maxf(total, 0.001)
		var speeds: Array[String] = []
		var names: Array[String] = ["detrás", "0-5", "5-10", "10-20", "20-30", "30+"]
		for b in 6:
			var mv := bin_v[b] / maxf(bin_w[b], 0.001)
			speeds.append("%s: %.0f, %.2f/%.2f/%.2f" % [names[b], bin_w[b], mv.dot(flat), mv.dot(side), mv.y])
		print("[SONDA]      humo y velocidad media (abajo/través/sube) por tramo: " + " | ".join(speeds))
		var w := volume.wind
		var s := lab.smoke.wind_now()
		print("[SONDA] %2.0f s: viento volumen (%.2f, %.2f) %.2f m/s %.0f°; servicio %.2f m/s %.0f°; humo %.0f; centro abajo %.1f m, través %.1f m, alto %.1f m; largo visible %.1f m; volumen %s" % [
			age, w.x, w.z, Vector2(w.x, w.z).length(), rad_to_deg(Vector2(w.x, w.z).angle_to(Vector2(flat.x, flat.z))),
			s.length(), rad_to_deg(Vector2(s.x, s.z).angle_to(Vector2(flat.x, flat.z))), total,
			centroid.x, centroid.z, centroid.y, length, volume.corner])
	quit()
