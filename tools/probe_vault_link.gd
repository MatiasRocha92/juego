extends SceneTree

## JUG-065: sonda de cómo marca Godot 4.7.2 un NavigationLink3D en la ruta (tipos de tramo).
## Uso: Godot --headless --path . --script res://tools/probe_vault_link.gd


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var world := Node3D.new()
	root.add_child(world)
	var region := NavigationRegion3D.new()
	world.add_child(region)
	var floor := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(20, 0.2, 20)
	floor_shape.shape = floor_box
	floor_shape.position = Vector3(0, -0.1, 0)
	floor.add_child(floor_shape)
	region.add_child(floor)
	var wall := StaticBody3D.new()
	var wall_shape := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(20, 0.9, 0.3)
	wall_shape.shape = wall_box
	wall_shape.position = Vector3(0, 0.45, 0)
	wall.add_child(wall_shape)
	region.add_child(wall)
	var nav_mesh := NavigationMesh.new()
	nav_mesh.agent_radius = 0.5
	nav_mesh.cell_size = 0.25
	nav_mesh.agent_height = 1.8
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	NavigationServer3D.map_set_cell_size(region.get_navigation_map(), 0.25)
	region.navigation_mesh = nav_mesh
	region.bake_navigation_mesh(false)
	var link := NavigationLink3D.new()
	link.start_position = Vector3(0, 0, -0.9)
	link.end_position = Vector3(0, 0, 0.9)
	world.add_child(link)
	for i in 30:
		await physics_frame
	var map := region.get_navigation_map()
	var query := NavigationPathQueryParameters3D.new()
	query.map = map
	query.start_position = Vector3(3, 0, -4)
	query.target_position = Vector3(-2, 0, 4)
	var result := NavigationPathQueryResult3D.new()
	NavigationServer3D.query_path(query, result)
	print("path ", result.path)
	print("types ", result.path_types)
	print("owners ", result.path_owner_ids, " link ", link.get_instance_id())
	quit()
