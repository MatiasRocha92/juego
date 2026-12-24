extends SceneTree

## JUG-123: sonda del humo volumétrico (con ventana: necesita GPU). Explota un 155 mm en la habitación
## más grande de la casa del laboratorio, espera y lee la rejilla: humo dentro de celdas sólidas del
## fluido, y por columna de la casa, cuánto humo hay por encima del tejado (rayo hacia arriba).
## Uso: Godot --resolution 800x450 --fixed-fps 60 --path . --script res://tools/probe_smoke_fluid.gd

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const A155: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_155.tres")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	MapLab.pending_map = MapLab.explosion_lab_map()
	change_scene_to_packed(PLAY_SCENE)
	var lab: MapLab = null
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			lab = current_scene
			break
	if lab.smoke_volumes.volumes.is_empty():
		print("[PROBE] sin GPU: nada que medir")
		quit(1)
		return
	var house: Building = lab.dispatcher.buildings[0]
	var best := ""
	var best_volume := 0.0
	for room_id in house.room_ids():
		var bounds := house.room(room_id).bounds
		if house.room(room_id).level == 0 and bounds.get_volume() > best_volume:
			best_volume = bounds.get_volume()
			best = room_id
	var inside := house.global_transform * house.room(best).bounds.get_center()
	var space := lab.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(inside + Vector3.UP, inside + Vector3.DOWN * 3.0, 1))
	if not hit.is_empty():
		inside = hit["position"]
	var closed := OS.get_cmdline_user_args().has("closed")
	if closed:
		# Solo humo dentro, sin romper nada: lo que se vea sobre el tejado sería un error de dibujo.
		lab.smoke_volumes.add_blast(inside + Vector3.UP * 0.5, 0.4, [] as Array[Vector3])
	else:
		lab.explosions.detonate(A155, inside)
	var vp := lab.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var gpu_max := 0.0
	var gpu_sum := 0.0
	for f in 60 * 3:
		await process_frame
		var g := RenderingServer.viewport_get_measured_render_time_gpu(vp)
		gpu_sum += g
		gpu_max = maxf(gpu_max, g)
	print("[PROBE] GPU por cuadro con humo (vista %s): media %.2f ms, peor %.2f ms" % [lab.get_viewport().get_visible_rect().size, gpu_sum / 180.0, gpu_max])
	if closed:
		var cam := Camera3D.new()
		lab.add_child(cam)
		cam.look_at_from_position(inside + Vector3(8, 14, 12), inside, Vector3.UP)
		cam.make_current()
		for f in 3:
			await process_frame
		var out := ProjectSettings.globalize_path("res://logs/jug123/closed_roof.png")
		lab.get_viewport().get_texture().get_image().save_png(out)
		print("[PROBE] captura: %s" % out)
	var fluid: SmokeFluid = null
	for v in lab.smoke_volumes.volumes:
		if v.active and v.contains(inside, 1.0) and fluid == null:
			fluid = v
	var sca := fluid.read_scalars()
	var solid := fluid.read_solid()
	var d := SmokeFluid.DIMS
	var total := 0.0
	var in_solid := 0.0
	var in_rooms := 0.0
	var above_roof := 0.0
	var outside_low := 0.0
	var roof_cache := {}
	for z in d.z:
		for x in d.x:
			for y in d.y:
				var idx := (z * d.y + y) * d.x + x
				var smoke := sca.decode_half(idx * 8) + sca.decode_half(idx * 8 + 4)
				if smoke < 0.01:
					continue
				total += smoke
				if solid.decode_float(idx * 4) > 0.5:
					in_solid += smoke
					continue
				var p := fluid.cell_center(Vector3i(x, y, z))
				if house.room_at(p) != Building.OUTSIDE:
					in_rooms += smoke
					continue
				# ¿Hay techo encima? Si un rayo hacia arriba choca con la casa, está bajo el tejado.
				var key := Vector2i(x, z)
				if not roof_cache.has(key):
					var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, 30.0, p.z), Vector3(p.x, -5.0, p.z), 1))
					roof_cache[key] = (top["position"] as Vector3).y if not top.is_empty() else -INF
				var surface: float = roof_cache[key]
				if p.y > surface and surface > inside.y + 2.0:
					above_roof += smoke
				elif p.y <= surface:
					outside_low += smoke
	print("[PROBE] humo total %.1f; en celdas sólidas %.2f; en habitaciones %.1f; sobre el tejado %.1f; bajo techo fuera de habitaciones (entretecho) %.1f" % [
		total, in_solid, in_rooms, above_roof, outside_low])
	print("[PROBE] volúmenes activos: %d; copiar lo sólido (CPU): peor cuadro %.1f ms; trozos pendientes %d" % [lab.smoke_volumes.active_count(), fluid.solid_upload_max_usec / 1000.0, fluid.chunks_pending()])
	print("[PROBE] celdas sólidas del fluido: %d de %d" % [_count_solid(solid), d.x * d.y * d.z])
	lab.smoke_volumes.clear()
	var base_sum := 0.0
	for f in 60:
		await process_frame
		base_sum += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	print("[PROBE] GPU por cuadro sin humo: media %.2f ms" % (base_sum / 60.0))
	quit()


func _count_solid(solid: PackedByteArray) -> int:
	var n := 0
	for i in solid.size() / 4:
		if solid.decode_float(i * 4) > 0.5:
			n += 1
	return n
