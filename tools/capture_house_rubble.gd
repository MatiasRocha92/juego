extends SceneTree

## JUG-307: capturas de los cascotes de las casas: una explosión contra la fachada de cada tipo de pared, en vuelo y ya
## quieto todo, de lejos y de cerca.
## Uso: Godot --resolution 1600x900 --path . --script res://tools/capture_house_rubble.gd -- <carpeta>

const HOUSES: Array = [["brick", "l_shape", 4], ["white", "square", 7], ["khata", "khata", 1], ["plaster", "square", 11], ["boards", "veranda", 9]]
const STEP: float = 30.0
const CHARGE_KG: float = 7.0


func _initialize() -> void:
	_run()


func _run() -> void:
	seed(306)
	var out: String = OS.get_cmdline_user_args()[0]
	var world := Node3D.new()
	root.add_child(world)
	await process_frame
	_light(world)
	var service := StructureService.new()
	world.add_child(service)
	service.setup(null, world)
	var fronts: Array[Vector3] = []
	for k in HOUSES.size():
		var builder := HouseBuilder.new()
		builder.layout = UkrainianHouseGenerator.create(HOUSES[k][2], 1, HOUSES[k][1])
		var region := Node3D.new()
		world.add_child(region)
		region.position = Vector3(k * STEP, builder.layout.floor_raise, 0)
		builder.region = region
		builder.prefix = "H%d_" % k
		builder.gameplay = false
		builder.foundation_depth = builder.layout.floor_raise + 0.3
		builder.build(world, "H%d" % k, region.global_transform)
		service.add_built_house(builder)
		var rect := builder.layout.main_rect
		if builder.layout.wing_rect.has_area() and builder.layout.wing_rect.position.y < rect.position.y:
			rect = builder.layout.wing_rect
		fronts.append(region.position + Vector3(rect.position.x + minf(rect.size.x * 0.35, 3.0), 1.3, rect.position.y - 0.5))
		print("[CASCOTES] %s: pared %s" % [HOUSES[k][0], builder.layout.wall_surface])
	var camera := Camera3D.new()
	camera.fov = 50.0
	world.add_child(camera)
	camera.make_current()
	for k in HOUSES.size():
		var at := fronts[k]
		camera.look_at_from_position(at + Vector3(3.0, 2.6, -9.0), at)
		for i in 6:
			await physics_frame
		var started := Time.get_ticks_usec()
		service.queue_blast(at, CHARGE_KG)
		for i in 16:
			await physics_frame
		await _save(out, "%s_vuelo" % HOUSES[k][0])
		for i in 700:
			await physics_frame
			if i > 60 and service.is_settled() and service.fragments.flying_count() == 0:
				break
		await _save(out, "%s_quieto" % HOUSES[k][0])
		camera.look_at_from_position(Vector3(at.x + 1.2, 1.5, at.z - 4.2), Vector3(at.x, 0.1, at.z - 0.6))
		await _save(out, "%s_cerca" % HOUSES[k][0])
		print("[CASCOTES] %s: %d cascotes, %d escombros, %d cajas; %.1f s" % [HOUSES[k][0], service.fragments.fragment_count(),
			service.rubble_count(), service.rubble_field.box_count(), (Time.get_ticks_usec() - started) / 1e6])
	quit()


func _save(folder: String, shot: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(shot + ".png"))


func _light(world: Node3D) -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -148, 0)
	sun.light_energy = 1.25
	sun.light_color = Color(1.0, 0.95, 0.87)
	sun.shadow_enabled = true
	world.add_child(sun)
	var holder := WorldEnvironment.new()
	var environment := Environment.new()
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	environment.sky = sky
	environment.background_mode = Environment.BG_SKY
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.8
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.ssao_enabled = true
	holder.environment = environment
	world.add_child(holder)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 160)
	mesh.mesh = plane
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.3, 0.34, 0.2)
	mesh.material_override = material
	ground.add_child(mesh)
	world.add_child(ground)
