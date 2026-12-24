extends SceneTree

## JUG-269: costo de los cráteres con el desmoronado. Cinco 155 mm encimados en el laboratorio de explosiones; mide
## CraterService.usec_total por cráter y cuántos se desmoronaron. Uso: Godot --headless --path . --script res://tools/measure_slump.gd

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const SHELL: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_152.tres")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	MapLab.pending_map = MapLab.explosion_lab_map()
	change_scene_to_packed(PLAY_SCENE)
	var lab: MapLab = null
	for i in 900:
		await physics_frame
		if current_scene is MapLab and (current_scene as MapLab).is_ready_for_commands:
			lab = current_scene
			break
	for k in 5:
		var before := lab.craters.usec_total
		var at := lab.map.on_ground(Vector3(30 + k * 1.2, 0, -30 + k * 0.7))
		lab.explosions.detonate(SHELL, at)
		print("[REPOSO] cráter %d: %.1f ms, desmoronados hasta ahora %d, pendiente máx %.2f" % [k, (lab.craters.usec_total - before) / 1000.0,
			lab.craters.slump_count, TerrainSlump.steepest(lab.map, Rect2i(80, 20, 30, 30))])
		for i in 30:
			await physics_frame
	quit()
