extends SceneTree

## JUG-145: captura de la herramienta «Camino» del creador: un camino terminado con sus puntos de control
## marcados y otro a medio trazar (vista previa con el ratón).
## JUG-147: el terreno es una ladera; el asfalto la aplana (banquina) y el de tierra se traza sin aplanar.
## También captura el aplanado de cerca, de costado.
## Uso: Godot --resolution 1600x900 --path . --script res://tools/capture_road_editor.gd -- <carpeta>

const EDITOR_SCENE: PackedScene = preload("res://content/maps/editor/map_editor.tscn")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "logs/jug145"
	for a in OS.get_cmdline_user_args():
		out = a
	DirAccess.make_dir_recursive_absolute(out)
	var editor: MapEditor = EDITOR_SCENE.instantiate()
	root.add_child(editor)
	for f in 5:
		await process_frame
	editor.new_map(128, "captura_caminos")
	var map := editor.map
	for iz in map.side():
		for ix in map.side():
			var v := map.vertex_position(ix, iz)
			map.heights[map.index_of(ix, iz)] = v.z * 0.18 + sin(v.x * 0.11) * 0.8
	editor.terrain.refresh(Rect2i(0, 0, map.side(), map.side()))
	editor.select_tool(MapEditor.Tool.ROAD_LINE)
	for p: Vector3 in [Vector3(-40, 0, -20), Vector3(-15, 0, -10), Vector3(0, 0, 10), Vector3(25, 0, 15)]:
		editor.add_road_point(editor.map.on_ground(p))
	editor.finish_road()
	editor.set_road_kind(MapData.Road.KIND_DIRT)
	for p: Vector3 in [Vector3(-30, 0, 25), Vector3(-10, 0, 20)]:
		editor.add_road_point(editor.map.on_ground(p))
	editor._update_road_preview(editor.map.on_ground(Vector3(5, 0, 35)))
	editor.camera.center_on(Vector3(-5, 0, 5))
	for f in 20:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out.path_join("editor_tool.png"))
	# El aplanado, de costado y de cerca (cámara propia).
	editor.cancel_road()
	var cam := Camera3D.new()
	editor.add_child(cam)
	cam.make_current()
	var at := map.on_ground(Vector3(-24, 0, -13))
	cam.look_at_from_position(at + Vector3(-9, 4, 12), at, Vector3.UP)
	for f in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(out.path_join("flatten_side.png"))
	quit()
