extends SceneTree

## JUG-189 (sonda temporal): ¿Godot 4.7 Forward+ junta en una llamada las mallas con la misma malla y material?

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(0, 60, 60)
	cam.look_at(Vector3.ZERO)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	for mode in ["unique", "shared", "shared_scaled"]:
		var holder := Node3D.new()
		root.add_child(holder)
		var shared_mesh := BoxMesh.new()
		var shared_mat := StandardMaterial3D.new()
		shared_mat.albedo_color = Color(0.6, 0.5, 0.4)
		for i in 1000:
			var m := MeshInstance3D.new()
			if mode == "unique":
				var b := BoxMesh.new()
				m.mesh = b
				var mat := StandardMaterial3D.new()
				mat.albedo_color = Color(0.6, 0.5, 0.4)
				m.material_override = mat
			else:
				m.mesh = shared_mesh
				m.material_override = shared_mat
			if mode == "shared_scaled":
				m.scale = Vector3(1.0 + (i % 7) * 0.1, 1.0, 1.0 + (i % 3) * 0.2)
			m.position = Vector3((i % 40) * 2.0 - 40.0, 0, (i / 40) * 2.0 - 25.0)
			holder.add_child(m)
		for f in 30:
			await process_frame
		var draws := 0.0
		var objs := 0.0
		for f in 60:
			await process_frame
			draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			objs += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		print("[PROBE] %s: llamadas %.0f, objetos %.0f" % [mode, draws / 60.0, objs / 60.0])
		holder.queue_free()
		await process_frame
	quit()
