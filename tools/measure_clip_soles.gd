extends SceneTree

## JUG-024: cuánto hunde (o despega) cada clip la suela en suelo llano. Toma de la malla los
## vértices que mueve sobre todo cada pie, se queda con el talón y la punta de la suela (en el
## espacio del hueso del pie) y recorre cada clip midiendo el punto más bajo de cada pie. Uso:
##   Godot --headless --path . --script res://tools/measure_clip_soles.gd -- [azul|rojo] [--write]
## Con --write mide los dos y escribe SOLES_PATH (talón y punta de cada pie y los clips que
## hunden la suela más de SINK_LIMIT), que lee FootPlant (JUG-025).

const SCENES: Dictionary = {"azul": "res://assets/characters/soldier_blue.glb", "rojo": "res://assets/characters/soldier_red.glb"}
## D207: 96, no 24: entre las claves de un ciclo corto y rápido (`run`, 14 claves) el pie baja más
## que en ellas.
const SAMPLES: int = 96
## Vértices de la suela: los más bajos del pie en reposo (hasta esto por encima del más bajo).
const SOLE_BAND: float = 0.012
## D207: 4 mm (antes 8), el límite de FP-08.
const SINK_LIMIT: float = 0.004
const SOLES_PATH: String = "res://content/definitions/characters/foot_soles.json"
const FACTIONS: Dictionary = {"azul": "A", "rojo": "B"}


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--write"):
		var data := {}
		for side: String in FACTIONS:
			data[FACTIONS[side]] = await _measure(side)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SOLES_PATH.get_base_dir()))
		var file := FileAccess.open(SOLES_PATH, FileAccess.WRITE)
		file.store_string(JSON.stringify(data, "	", false))
		file.close()
		print("[SOLE] escrito %s" % SOLES_PATH)
	else:
		await _measure(args[0] if not args.is_empty() else "azul")
	quit()


## Mide un modelo; devuelve {"soles": {pie: [talón, punta]}, "sinking": {clip: hundimiento}}.
func _measure(side: String) -> Dictionary:
	var model := (load(SCENES[side]) as PackedScene).instantiate() as Node3D
	root.add_child(model)
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	await process_frame
	var soles := {}
	for foot_name in ["Foot.L", "Foot.R"]:
		soles[foot_name] = _sole_points(skeleton, skeleton.find_bone(foot_name))
		print("[SOLE] %s %s: %d puntos de suela en el hueso del pie" % [side, foot_name, (soles[foot_name] as PackedVector3Array).size()])
	var rows: Array = []
	for clip in player.get_animation_list():
		var animation := player.get_animation(clip)
		player.play(clip)
		var lowest := INF
		var highest_contact := -INF
		for i in SAMPLES:
			player.seek(animation.length * i / float(SAMPLES), true)
			player.advance(0.0)
			var low_feet := INF
			for foot_name: String in soles:
				var pose := skeleton.get_bone_global_pose(skeleton.find_bone(foot_name))
				for point in soles[foot_name] as PackedVector3Array:
					low_feet = minf(low_feet, (pose * point).y)
			lowest = minf(lowest, low_feet)
			highest_contact = maxf(highest_contact, low_feet)
		rows.append([clip, lowest, highest_contact])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	for row: Array in rows:
		print("[SOLE] %s %-28s pie más bajo: mín %+.3f m · máx %+.3f m" % [side, row[0], row[1], row[2]])
	var out := {"soles": {}, "sinking": {}}
	for foot_name: String in soles:
		var points: Array = []
		for point in soles[foot_name] as PackedVector3Array:
			points.append([snappedf(point.x, 0.0001), snappedf(point.y, 0.0001), snappedf(point.z, 0.0001)])
		out["soles"][foot_name] = points
	for row: Array in rows:
		if row[1] < -SINK_LIMIT:
			out["sinking"][row[0]] = snappedf(-row[1], 0.001)
	model.queue_free()
	await process_frame
	return out


## Talón y punta de la suela: de los vértices pesados sobre todo por `bone`, los de la banda
## más baja en reposo, en el espacio del hueso.
func _sole_points(skeleton: Skeleton3D, bone: int) -> PackedVector3Array:
	var rest := skeleton.get_bone_global_rest(bone)
	var points := PackedVector3Array()
	for mesh_instance: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		var skin := mesh_instance.skin
		var mesh := mesh_instance.mesh
		if skin == null or mesh == null:
			continue
		var binds := {}
		for b in skin.get_bind_count():
			var bound := skin.get_bind_bone(b)
			if bound < 0:
				bound = skeleton.find_bone(skin.get_bind_name(b))
			binds[b] = bound
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones = arrays[Mesh.ARRAY_BONES]
			var weights = arrays[Mesh.ARRAY_WEIGHTS]
			if bones == null or weights == null or vertices.is_empty():
				continue
			var per := (bones as PackedInt32Array).size() / vertices.size()
			for v in vertices.size():
				var best := -1
				var best_weight := 0.0
				for k in per:
					var w: float = weights[v * per + k]
					if w > best_weight:
						best_weight = w
						best = bones[v * per + k]
				if best_weight > 0.6 and binds.get(best, -1) == bone:
					points.append(vertices[v])
	if points.is_empty():
		return points
	var floor_y := INF
	for p in points:
		floor_y = minf(floor_y, p.y)
	var sole := PackedVector3Array()
	var heel := Vector3.INF
	var toe := -Vector3.INF
	for p in points:
		if p.y <= floor_y + SOLE_BAND:
			if p.z < heel.z:
				heel = p
			if p.z > toe.z:
				toe = p
	for p in [heel, toe]:
		sole.append(rest.affine_inverse() * p)
	return sole
