extends SceneTree

## JUG-265: cómo se ve el suelo (microrrelieve, terrones). Abre el laboratorio de explosiones y saca fotos sin la
## interfaz: táctica (25 m), media (8 m) y a la altura de un soldado. Uso (con ventana):
##   Godot --resolution 1280x720 --path . --script res://tools/capture_ground.gd -- <carpeta> [etiqueta]

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const VIEWS: Dictionary = {
	"tactica": [Vector3(-14, 22, 16), Vector3(0, 0, 0)],
	"media": [Vector3(-6, 6, 6), Vector3(0, 0, 0)],
	"soldado": [Vector3(-4, 1.7, 3), Vector3(2, 0.4, -2)],
	"camino": [Vector3(-3, 1.8, -8), Vector3(3, 0.2, -2)],
	"barro": [Vector3(-49, 2.2, -4), Vector3(-44, 0, -8)],
	"tierra": [Vector3(-41, 2.2, -20), Vector3(-36, 0, -24)],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if not args.is_empty() else ProjectSettings.globalize_path("user://")
	var label: String = args[1] if args.size() > 1 else "suelo"
	DirAccess.make_dir_recursive_absolute(out)
	MapLab.pending_map = MapLab.explosion_lab_map()
	change_scene_to_packed(PLAY_SCENE)
	var lab: MapLab = null
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			lab = current_scene
			break
	for node in lab.find_children("*", "CanvasLayer", true, false):
		(node as CanvasLayer).visible = false
	var center := lab.map.on_ground(Vector3(14, 0, 12))
	var camera := Camera3D.new()
	camera.fov = 55.0
	lab.add_child(camera)
	camera.make_current()
	for view: String in VIEWS:
		var spec: Array = VIEWS[view]
		var from: Vector3 = center + spec[0]
		var to: Vector3 = center + spec[1]
		from.y = lab.map.height_at(from) + (spec[0] as Vector3).y
		to.y = lab.map.height_at(to) + (spec[1] as Vector3).y
		camera.look_at_from_position(from, to)
		for i in 20:
			await process_frame
		await RenderingServer.frame_post_draw
		if args.has("perf"):
			await _measure(lab, view)
			continue
		var path := out.path_join("%s_%s.png" % [label, view])
		root.get_texture().get_image().save_png(path)
		print("[CAPTURE] ", path)
	quit()


## Con `perf`: ms de la placa con y sin microrrelieve (relief_scale 0) en esta vista. La placa cambia de frecuencia:
## alterna 8 veces cada estado (30 cuadros) y da el menor promedio de cada uno.
func _measure(lab: MapLab, view: String) -> void:
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var best := [1e9, 1e9]
	for round in 16:
		var on := round % 2
		for chunk in lab.terrain.find_children("Chunk_*", "MeshInstance3D", true, false):
			var m := (chunk as MeshInstance3D).material_override as ShaderMaterial
			if m != null:
				m.set_shader_parameter("relief_scale", float(on))
		for i in 10:
			await process_frame
		var total := 0.0
		for i in 30:
			await RenderingServer.frame_post_draw
			total += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		best[on] = minf(best[on], total / 30.0)
	print("[PERF] %s: sin relieve %.2f ms, con relieve %.2f ms" % [view, best[0], best[1]])
