extends SceneTree

## JUG-019: los dos fusiles solos y muy de cerca (sol, cielo y luz de relleno fijos), para
## comparar antes/después de `tools/optimize_rifle_meshes.py`. Uso:
##   Godot --path . --resolution 1280x720 --script res://tools/capture_rifle_closeup.gd -- <carpeta>
## Guarda rifle_<bando>_<vista>.png: izquierda, derecha, tres cuartos desde arriba, de abajo,
## boca y cargador (de cerca) y el cargador sacado 8 cm como en la recarga.

const RIFLES: Dictionary = {"red": "res://assets/characters/rifle_red.glb",
	"blue": "res://assets/characters/rifle_blue.glb"}
## Vista: [desde (respecto al centro del fusil, m), distancia al objetivo (m), objetivo
## (fracción de la caja: 0 culata, 1 boca, en z)].
const VIEWS: Dictionary = {
	"left": [Vector3(-1, 0.15, 0), 1.0, 0.5],
	"right": [Vector3(1, 0.15, 0), 1.0, 0.5],
	"top": [Vector3(-0.7, 0.8, -0.5), 1.1, 0.5],
	"below": [Vector3(-0.8, -0.5, 0.2), 1.0, 0.5],
	"muzzle": [Vector3(-0.6, 0.25, 0.5), 0.28, 0.95],
	"receiver": [Vector3(-1, 0.2, 0.1), 0.38, 0.45],
	"stock": [Vector3(-0.9, 0.3, -0.3), 0.38, 0.1],
}


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir := args[0] if not args.is_empty() else OS.get_user_data_dir()
	await process_frame
	var world := Node3D.new()
	root.add_child(world)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_SKY
	environment.environment.sky = Sky.new()
	environment.environment.sky.sky_material = ProceduralSkyMaterial.new()
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.shadow_enabled = true
	world.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 150, 0)
	fill.light_energy = 0.35
	world.add_child(fill)
	var camera := Camera3D.new()
	camera.fov = 40.0
	camera.near = 0.01
	world.add_child(camera)
	camera.make_current()
	for side: String in RIFLES:
		var model := (load(RIFLES[side]) as PackedScene).instantiate() as Node3D
		world.add_child(model)
		var box := WeaponProp._model_aabb(model)
		for view: String in VIEWS:
			var spec: Array = VIEWS[view]
			var target := box.get_center()
			target.z = box.position.z + box.size.z * float(spec[2])
			camera.global_position = target + (spec[0] as Vector3).normalized() * float(spec[1])
			camera.look_at(target)
			await _save(out_dir, "rifle_%s_%s.png" % [side, view])
		# El cargador fuera, como en la recarga (lo mueve WeaponProp en el juego).
		var magazine := model.find_child("Magazine", true, false) as Node3D
		magazine.position += Vector3(0, -0.08, 0.02)
		var spec: Array = VIEWS["receiver"]
		var target := box.get_center()
		target.z = box.position.z + box.size.z * 0.45
		camera.global_position = target + (spec[0] as Vector3).normalized() * 0.45
		camera.look_at(target)
		await _save(out_dir, "rifle_%s_magazine_out.png" % side)
		model.queue_free()
		await process_frame
	quit()


func _save(out_dir: String, file_name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var path := out_dir.path_join(file_name)
	print("[CAPTURE] %s -> %s" % [path, error_string(root.get_texture().get_image().save_png(path))])
