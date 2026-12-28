extends SceneTree

## JUG-306: capturas del aspecto de las casas, sin interfaz: una hilera con los tipos de casa y sus materiales.
## Uso: Godot --resolution 1600x900 --path . --script res://tools/capture_house_models.gd -- <carpeta> [vista …]
## Vistas: row, close, window, back, brick, khata, two, roof, inside, shed (todas si no se dice ninguna).

const HOUSES: Array = [["khata", 1, 1], ["veranda", 9, 1], ["square", 7, 1], ["l_shape", 4, 1], ["two_storey", 11, 2], ["front_veranda", 8, 1]]
const STEP: float = 20.0
const VIEWS: Dictionary = {
	"row": [Vector3(-14, 11, -26), Vector3(38, 0, 6)], "close": [Vector3(13, 3.2, -11), Vector3(20, 1.5, 0)],
	"window": [Vector3(18.5, 1.9, -7.0), Vector3(20.8, 1.5, -2)], "back": [Vector3(27, 5, 13), Vector3(20, 1.4, 0)],
	"brick": [Vector3(33, 3.0, -11.5), Vector3(40.5, 1.8, 0)], "khata": [Vector3(-8, 3.4, -10), Vector3(0, 1.6, 0)],
	"two": [Vector3(70, 5.5, -15), Vector3(80, 3.0, 0)], "roof": [Vector3(47, 10, -12), Vector3(41, 3.5, 0)],
	"damaged": [Vector3(131, 6.5, -12), Vector3(140, 2.0, 0)], "inside": [Vector3(23.6, 1.75, 1.8), Vector3(19, 1.2, -2.2)],
	"shed": [Vector3(112, 3.0, -9), Vector3(121, 1.0, 0)], "wing": [Vector3(52, 3.5, -13), Vector3(60, 1.8, 0)],
}


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var wanted := args.slice(1) if args.size() > 1 else PackedStringArray(VIEWS.keys())
	var world := Node3D.new()
	root.add_child(world)
	await process_frame
	_light(world)
	var map := MapData.new()
	var serial := 0
	for entry: Array in HOUSES + [["shed", 3, 0], ["summer_kitchen", 5, 0], ["square", 5, 1, "damaged"]]:
		var builder := HouseBuilder.new()
		var kind: String = entry[0]
		builder.layout = OutbuildingGenerator.create(entry[1], kind) if int(entry[2]) == 0 else UkrainianHouseGenerator.create(entry[1], entry[2], kind)
		if entry.size() > 3:
			builder.layout = HouseDamage.apply(builder.layout, entry[3])
		var region := Node3D.new()
		world.add_child(region)
		region.position = Vector3(serial * STEP if serial < 6 else 120.0 + (serial - 6) * 10.0, builder.layout.floor_raise, 0)
		builder.region = region
		builder.prefix = "H%d_" % serial
		builder.gameplay = false
		builder.foundation_depth = builder.layout.floor_raise + 0.3
		builder.build(world, "H%d" % serial, region.global_transform)
		print("[CASA] %s %s pared %s, tejado %s %s" % [kind, entry[1], builder.layout.wall_surface, builder.layout.roof_kind, builder.layout.roof_surface])
		serial += 1
	var camera := Camera3D.new()
	camera.fov = 50.0
	world.add_child(camera)
	camera.make_current()
	for view: String in wanted:
		camera.look_at_from_position(VIEWS[view][0], VIEWS[view][1])
		for i in 14:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[0].path_join(view + ".png"))
		print("[CAPTURE] ", view)
	quit()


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
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(300, 120)
	ground.mesh = plane
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.3, 0.34, 0.2)
	ground.material_override = material
	world.add_child(ground)
