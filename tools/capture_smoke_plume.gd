extends SceneTree

## JUG-218: capturas de la pluma de una granada de humo de mano, comparables con dibujos/humo.png y las
## fotos (humo-de-frente.jpg, humo-desplegado.webp). En el laboratorio de explosiones, campo abierto, con una
## regla en el suelo (postes cada 10 m viento abajo, hasta 40 m). Tres vistas a cada momento: de costado
## (como el dibujo), de frente baja (como la foto) y aérea (la curva de la pluma).
## También mide la pluma en el fluido (largo y alto donde se ve) y lo que tapa la vista SmokeService.
## Uso (con ventana, GPU):
##   Godot --resolution 1600x900 --fixed-fps 60 --path . --script res://tools/capture_smoke_plume.gd -- <carpeta> [prefijo] [semilla]

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
## Segundos desde que se enciende.
const MOMENTS: Array[float] = [5.0, 15.0, 30.0, 60.0]
## Densidad desde la que se considera que el humo se ve (canal r del fluido).
const VISIBLE: float = 0.02

var _out_dir: String = ""
var _prefix: String = ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else ProjectSettings.globalize_path("user://")
	_prefix = args[1] if args.size() > 1 else "plume"
	var wind_seed := int(args[2]) if args.size() > 2 else 1
	DirAccess.make_dir_recursive_absolute(_out_dir)
	_apply_seed(wind_seed)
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
	_ruler(lab, point, flat)
	lab.tactical_camera.center_on(point + flat * 20.0)
	# De costado desde +side: la derecha de la pantalla queda viento abajo (como el dibujo).
	var along := _camera(lab, point + flat * 20.0 + side * 46.0 + Vector3.UP * 4.0, point + flat * 20.0 + Vector3.UP * 4.0, Vector3.UP)
	# Baja, desde atrás del bote y a un lado (como humo-de-frente.jpg: la pluma se aleja).
	var front := _camera(lab, point - flat * 9.0 + side * 8.0 + Vector3.UP * 1.7, point + flat * 10.0 + Vector3.UP * 2.0, Vector3.UP)
	# Cerca de la boca del bote, de lado y viento arriba (chispas y coliflor junto al bote).
	var mouth := _camera(lab, point - flat * 2.6 + side * 2.2 + Vector3.UP * 0.9, point + flat * 1.5 + Vector3.UP * 0.6, Vector3.UP)
	var above := _camera(lab, point + flat * 20.0 + Vector3.UP * 75.0, point + flat * 20.0, flat)
	_hide_clutter(lab)
	for i in 20:
		await process_frame
	lab.smoke.add_cloud(point)
	var age := 0.0
	for moment in MOMENTS:
		while age < moment:
			await process_frame
			age += root.get_process_delta_time()
		var views: Array = [["costado", along], ["frente", front], ["aerea", above]]
		if moment <= 15.0:
			views.append(["boca", mouth])
		for pair: Array in views:
			(pair[1] as Camera3D).make_current()
			await process_frame
			await RenderingServer.frame_post_draw
			var path := _out_dir.path_join("%s_%s_%02ds.png" % [_prefix, pair[0], roundi(moment)])
			root.get_texture().get_image().save_png(path)
			print("[CAPTURE] %s (%.2f s)" % [path, age])
			age += root.get_process_delta_time()
		# Aérea con lo que tapa la vista (SmokeService) encima: cajas rojas, más opacas cuanto más espesas.
		above.make_current()
		var boxes := _service_boxes(lab)
		await process_frame
		await RenderingServer.frame_post_draw
		var tapa := _out_dir.path_join("%s_tapa_%02ds.png" % [_prefix, roundi(moment)])
		root.get_texture().get_image().save_png(tapa)
		print("[CAPTURE] %s" % tapa)
		boxes.queue_free()
		age += root.get_process_delta_time()
		_measure(lab, point, flat, side, moment)
	quit()


## Semilla del viento que cambia (si existe SmokeWind).
func _apply_seed(wind_seed: int) -> void:
	if not ResourceLoader.exists("res://game/combat/smoke_wind.gd"):
		return
	var wind_script := load("res://game/combat/smoke_wind.gd") as GDScript
	if wind_script != null:
		wind_script.set("seed", wind_seed)
		print("[CAPTURE] semilla del viento %d" % wind_seed)


## Largo y alto de la pluma en el fluido y lo que tapa SmokeService, en tramos de 10 m viento abajo.
func _measure(lab: MapLab, point: Vector3, flat: Vector3, side: Vector3, moment: float) -> void:
	var volume: SmokeFluid = null
	for v in lab.smoke_volumes.volumes:
		if v.active and v.contains(point, 0.0):
			volume = v
	var line := "[MEDIDA] %s %02d s:" % [_prefix, roundi(moment)]
	if volume != null:
		var data := volume.read_scalars()
		var dims := SmokeFluid.DIMS
		var length := 0.0
		var height := 0.0
		var lateral_min := 0.0
		var lateral_max := 0.0
		# Humo por tramo de 10 m (suma de la densidad × volumen de celda) y alto máximo por tramo.
		var bins: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
		var tops: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
		var cell_volume := pow(SmokeFluid.CELL_M, 3.0)
		for z in dims.z:
			for y in dims.y:
				for x in dims.x:
					var index := ((z * dims.y + y) * dims.x + x) * 8
					var r := data.decode_half(index)
					if r < 0.004:
						continue
					var at := volume.cell_center(Vector3i(x, y, z)) - point
					var ahead := at.dot(flat)
					var bin := clampi(floori(ahead / 10.0), 0, 4)
					if ahead >= 0.0:
						bins[bin] += r * cell_volume
					if r < VISIBLE:
						continue
					length = maxf(length, Vector2(at.x, at.z).length())
					height = maxf(height, at.y)
					tops[bin] = maxf(tops[bin], at.y)
					lateral_min = minf(lateral_min, at.dot(side))
					lateral_max = maxf(lateral_max, at.dot(side))
		line += " fluido: largo %.1f m, alto %.1f m, desvío lateral %.1f/%.1f m; humo por tramo 0-10/10-20/20-30/30-40/40+ = %.1f/%.1f/%.1f/%.1f/%.1f; alto por tramo %.1f/%.1f/%.1f/%.1f/%.1f m." % [
			length, height, lateral_min, lateral_max, bins[0], bins[1], bins[2], bins[3], bins[4],
			tops[0], tops[1], tops[2], tops[3], tops[4]]
	var blocked: Array[String] = []
	for d in [5.0, 15.0, 25.0, 35.0, 45.0]:
		var c: Vector3 = point + flat * d + Vector3.UP * 1.2
		blocked.append("%d m %s" % [d, "sí" if lab.smoke.blocks(c - side * 30.0, c + side * 30.0) else "no"])
	line += " SmokeService tapa (línea de 60 m de través a 1,2 m): " + ", ".join(blocked)
	print(line)


## Las cajas de lo que tapa la vista (tramos de la pluma de SmokeService), para la captura «tapa».
func _service_boxes(lab: MapLab) -> Node3D:
	var holder := Node3D.new()
	lab.add_child(holder)
	for cloud: SmokeService.Cloud in lab.smoke._clouds:
		var shapes: Array[Transform3D] = cloud.segments.duplicate()
		var sizes := cloud.segment_sizes.duplicate()
		var thick := cloud.segment_density.duplicate()
		if shapes.is_empty():
			shapes = [cloud.transform]
			sizes = PackedVector3Array([cloud.size])
			thick = PackedFloat32Array([1.0])
		for k in shapes.size():
			var mesh := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = sizes[k]
			var material := StandardMaterial3D.new()
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.no_depth_test = true
			material.albedo_color = Color(1.0, 0.1, 0.05, 0.12 + 0.3 * thick[k])
			box.material = material
			mesh.mesh = box
			holder.add_child(mesh)
			mesh.global_transform = shapes[k]
	return holder


## Postes de 1 m cada 10 m viento abajo (rojo y blanco) y una línea fina en el suelo hasta 40 m.
func _ruler(lab: MapLab, point: Vector3, flat: Vector3) -> void:
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.8, 0.1, 0.08)
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.92, 0.92, 0.9)
	for k in 5:
		var at := point + flat * 10.0 * k
		at.y = lab.map.height_at(at)
		var post := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.18, 1.2, 0.18)
		box.material = red if k % 2 == 0 else white
		post.mesh = box
		lab.add_child(post)
		post.global_position = at + Vector3.UP * 0.6
	for k in 40:
		var at := point + flat * (k + 0.5)
		at.y = lab.map.height_at(at) + 0.03
		var piece := MeshInstance3D.new()
		var strip := BoxMesh.new()
		strip.size = Vector3(0.12, 0.04, 1.0)
		strip.material = red if (k / 10) % 2 == 0 else white
		piece.mesh = strip
		lab.add_child(piece)
		piece.global_transform = Transform3D(Basis.looking_at(flat), at)


## Sin HUD, vehículos ni soldados (tapan la pluma; solo presentación de la herramienta).
func _hide_clutter(lab: MapLab) -> void:
	for node in lab.find_children("*", "CanvasLayer", true, false):
		(node as CanvasLayer).visible = false
	for node in lab.find_children("*", "Node3D", true, false):
		if node is TrackedVehicle or node is Soldier:
			(node as Node3D).visible = false


func _camera(lab: MapLab, from: Vector3, at: Vector3, up: Vector3) -> Camera3D:
	var camera := Camera3D.new()
	camera.fov = 50.0
	camera.far = 600.0
	lab.add_child(camera)
	camera.look_at_from_position(from, at, up)
	return camera
