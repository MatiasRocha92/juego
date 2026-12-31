@tool
extends EditorScenePostImport
## Al importar `soldier_anims.glb`: marca los bucles según `soldier_clips.json` y saca la malla de prueba.

const CLIPS: String = "res://assets/characters/soldiers_v2/soldier_clips.json"


func _post_import(scene: Node) -> Object:
	var clips: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(CLIPS)) as Dictionary)["clips"]
	for mesh: Node in scene.find_children("*", "MeshInstance3D", true, false) + scene.find_children("*", "ImporterMeshInstance3D", true, false):
		mesh.get_parent().remove_child(mesh)
		mesh.free()
	var player := scene.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	for clip: StringName in player.get_animation_list():
		var info: Dictionary = clips.get(String(clip), {})
		player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR if info.get("loop", false) else Animation.LOOP_NONE
	return scene
