extends SceneTree


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for side in ["red", "blue"]:
		var path := "res://assets/characters/soldier_%s.glb" % side
		var scene := load(path) as PackedScene
		if scene == null:
			push_error("Could not load %s" % path)
			quit(1)
			return
		var instance := scene.instantiate()
		root.add_child(instance)
		var players := instance.find_children("*", "AnimationPlayer", true, false)
		var skeletons := instance.find_children("*", "Skeleton3D", true, false)
		var meshes := instance.find_children("*", "MeshInstance3D", true, false)
		if players.is_empty() or skeletons.is_empty() or meshes.is_empty():
			push_error("Incomplete import for %s" % side)
			quit(1)
			return
		var animation_player := players[0] as AnimationPlayer
		var names := animation_player.get_animation_list()
		print("%s: meshes=%d skeletons=%d animations=%s" % [side, meshes.size(), skeletons.size(), names])
		var skeleton := skeletons[0] as Skeleton3D
		var bones := PackedStringArray()
		for bone in skeleton.get_bone_count():
			bones.append(skeleton.get_bone_name(bone))
		print("%s: %d bones %s" % [side, bones.size(), bones])
		for required in ["idle", "walk", "run", "aim", "fire", "crouch_transition", "crouch_idle", "crouch_aim", "crouch_fire",
				"wounded_walk", "down", "lying", "dragged", "get_up", "grip", "drag", "cpr", "treat", "walk_back", "call_help", "pickup", "walk_empty", "idle_empty"]:
			if not names.has(required):
				push_error("%s missing animation %s" % [side, required])
				quit(1)
				return
		for motion in ["idle", "walk", "run", "down", "get_up", "pickup"]:
			var clip := animation_player.get_animation(motion)
			print("%s %s: %.3f s, loop=%s, tracks=%d" % [side, motion, clip.length, clip.loop_mode, clip.get_track_count()])
		instance.queue_free()
	quit(0)
