extends SceneTree

## JUG-124: cuánto humo queda en el volumen y dónde (con ventana: necesita GPU). 155 mm en campo abierto;
## a cada momento: total de humo claro, hollín y polvo, altura media sobre la explosión y cuánto está a
## menos de 5 celdas del borde (lados o techo).
## Uso: Godot --resolution 800x450 --fixed-fps 60 --path . --script res://tools/probe_smoke_budget.gd

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const A155: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_155.tres")
const MOMENTS: Array[float] = [1.0, 3.0, 6.0, 10.0, 15.0, 20.0, 30.0]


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
	var at := lab.map.on_ground(Vector3(14, 0, 12))
	lab.explosions.detonate(A155, at)
	var fluid: SmokeFluid = null
	for v in lab.smoke_volumes.volumes:
		if v.active:
			fluid = v
	var elapsed := 0.0
	for moment in MOMENTS:
		while elapsed < moment:
			await process_frame
			elapsed += 1.0 / 60.0
		var sca := fluid.read_scalars()
		var d := SmokeFluid.DIMS
		var sums := Vector3.ZERO
		var height := 0.0
		var near_edge := 0.0
		for z in d.z:
			for y in d.y:
				for x in d.x:
					var idx := ((z * d.y + y) * d.x + x) * 8
					var light := sca.decode_half(idx)
					var dust := sca.decode_half(idx + 4)
					var soot := sca.decode_half(idx + 6)
					var m := light + dust + soot
					if m < 0.001:
						continue
					sums += Vector3(light, soot, dust)
					height += m * (fluid.cell_center(Vector3i(x, y, z)).y - at.y)
					if mini(mini(x, d.x - 1 - x), mini(mini(z, d.z - 1 - z), d.y - 1 - y)) < 5:
						near_edge += m
		var total := sums.x + sums.y + sums.z
		print("[BUDGET] %4.1f s: claro %.0f, hollín %.0f, polvo %.0f; altura media %.1f m; junto al borde %.0f%%" % [
			moment, sums.x, sums.y, sums.z, height / maxf(total, 0.001), 100.0 * near_edge / maxf(total, 0.001)])
	quit()
