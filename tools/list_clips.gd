extends SceneTree

## Lista los clips de un modelo importado. Uso:
##   Godot --headless --path . --script res://tools/list_clips.gd -- res://assets/characters/soldier_blue.glb


func _initialize() -> void:
	var scene := load(OS.get_cmdline_user_args()[0]) as PackedScene
	var node := scene.instantiate()
	for player in node.find_children("*", "AnimationPlayer", true, false):
		var names := (player as AnimationPlayer).get_animation_list()
		print("[CLIPS] %s %d %s" % [player.name, names.size(), names])
		for clip in ["vault", "prone_dive"]:
			if (player as AnimationPlayer).has_animation(clip):
				var animation := (player as AnimationPlayer).get_animation(clip)
				var track := 0
				for t in animation.get_track_count():
					if animation.track_get_key_count(t) > 2:
						track = t
						break
				print("[CLIP] %s %.4f; pista 0 (%s): %d claves, de %.4f a %.4f s" % [clip, animation.length,
					animation.track_get_path(track), animation.track_get_key_count(track), animation.track_get_key_time(track, 0),
					animation.track_get_key_time(track, animation.track_get_key_count(track) - 1)])
	node.free()
	quit()
