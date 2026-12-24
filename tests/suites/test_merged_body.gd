extends TestSuite

## JUG-019 (D194): las piezas del cuerpo de cada modelo se unen en una sola malla con piel.
## - PERF-01: azul y rojo con una sola malla del cuerpo, los mismos triángulos y materiales que
##   el glTF, la piel original y la malla compartida entre soldados del mismo modelo;
## - PERF-05: visto pequeño (zoom por defecto) se anima en cuadros alternos, sin perder tiempo de
##   animación; visto grande (zoom cercano), a cada cuadro. Con la cámara en perspectiva (D195),
##   el zoom más lejano.
## - PERF-06: fuera de la vista de la cámara se anima en uno de cada cuatro cuadros, sin perder
##   tiempo de animación; al volver a la vista, se pone al día en el primer cuadro.

const LAB: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const MODELS: Dictionary = {
	"A": "res://assets/characters/soldier_blue.glb",
	"B": "res://assets/characters/soldier_red.glb",
}

var _h: LabHarness
var _lab: Lab


func run() -> void:
	_h = LabHarness.new(tree, LAB)
	_lab = await _h.open()
	for service: Node in [_lab.autonomous_fire, _lab.autonomous_cover, _lab.postures, _lab.peek,
			_lab.contact_search, _lab.care, _lab.help_calls]:
		service.set("enabled", false)
	for faction: String in MODELS:
		var first := _lab.spawn_soldier(faction, Vector3(14, 0, -12), Vector3.BACK)
		var second := _lab.spawn_soldier(faction, Vector3(17, 0, -12), Vector3.BACK)
		await _h.wait_physics(5)
		_check_model(faction, first, second)
	await _check_animation_lod()
	await _h.close_lab()
	await _h.dispose()


func _check_model(faction: String, first: Soldier, second: Soldier) -> void:
	var source := (load(MODELS[faction]) as PackedScene).instantiate()
	var source_parts := source.find_child("Skeleton3D", true, false).find_children("*", "MeshInstance3D", false, false)
	var skeleton := first.visual().find_child("Skeleton3D", true, false) as Skeleton3D
	var parts := skeleton.find_children("*", "MeshInstance3D", false, false)
	var merged := skeleton.get_node_or_null("MergedBody") as MeshInstance3D
	check(merged != null and parts.size() == 1,
		"PERF-01 %s: una sola malla del cuerpo (había %d)" % [faction, source_parts.size()])
	if merged == null:
		source.free()
		return
	check(_triangles(merged.mesh) == _sum_triangles(source_parts),
		"PERF-01 %s: mismos triángulos (%d)" % [faction, _triangles(merged.mesh)])
	check(_materials([merged]) == _materials(source_parts), "PERF-01 %s: los mismos materiales" % faction)
	check(merged.mesh.get_surface_count() < _surfaces(source_parts),
		"PERF-01 %s: menos superficies (%d de %d)" % [faction, merged.mesh.get_surface_count(), _surfaces(source_parts)])
	check(merged.skin != null and merged.skin.get_bind_count() == (source_parts[0] as MeshInstance3D).skin.get_bind_count()
		and merged.get_node_or_null(merged.skeleton) == skeleton, "PERF-01 %s: la piel y el esqueleto del modelo" % faction)
	var other := (second.visual().find_child("Skeleton3D", true, false) as Skeleton3D).get_node_or_null("MergedBody") as MeshInstance3D
	check(other != null and other.mesh == merged.mesh and other.get_node(other.skeleton) != skeleton,
		"PERF-01 %s: malla compartida entre soldados, esqueleto propio" % faction)
	source.free()


func _triangles(mesh: Mesh) -> int:
	var total := 0
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var indices = arrays[Mesh.ARRAY_INDEX]
		total += (indices as PackedInt32Array).size() / 3 if indices != null \
			else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return total


func _sum_triangles(parts: Array[Node]) -> int:
	var total := 0
	for part: MeshInstance3D in parts:
		total += _triangles(part.mesh)
	return total


func _surfaces(parts: Array[Node]) -> int:
	var total := 0
	for part: MeshInstance3D in parts:
		total += part.mesh.get_surface_count()
	return total


func _materials(parts: Array) -> Array:
	var names := {}
	for part: MeshInstance3D in parts:
		for i in part.mesh.get_surface_count():
			names[part.mesh.surface_get_material(i).resource_name] = true
	var sorted := names.keys()
	sorted.sort()
	return sorted


# --- PERF-05 -------------------------------------------------------------------------------------

func _check_animation_lod() -> void:
	var units: Array[Soldier] = []
	for i in 4:
		units.append(_lab.spawn_soldier(Lab.FACTION_ID, Vector3(8 + i * 2, 0, -22), Vector3.BACK))
	# Que todos estén ya en `idle` (sin transiciones que posicionan el clip a cada cuadro).
	await _h.wait_physics(60)
	var distance := _lab.tactical_camera.distance
	var pivot := _lab.tactical_camera.position
	_lab.tactical_camera.distance = TacticalCamera.MAX_DISTANCE
	var small := await _updates(units, 20)
	check(small["height"] < SoldierVisual.ANIMATION_LOD_PIXELS and small["each"].all(func(n: int) -> bool: return n == 10),
		"PERF-05: pequeño en pantalla (%.0f px), se anima en 10 de 20 cuadros (%s)" % [small["height"], small["each"]])
	check(small["both_phases"], "PERF-05: los soldados se reparten los cuadros")
	check(small["kept_time"], "PERF-05: no pierde tiempo de animación (%s)" % [small["drift"]])
	_lab.tactical_camera.distance = TacticalCamera.MIN_DISTANCE
	_lab.tactical_camera.center_on(units[1].global_position)
	var large := await _updates(units, 20)
	check(large["height"] >= SoldierVisual.ANIMATION_LOD_PIXELS and large["each"].all(func(n: int) -> bool: return n == 20),
		"PERF-05: grande en pantalla (%.0f px), a cada cuadro (%s)" % [large["height"], large["each"]])
	await _check_offscreen(units)
	_lab.tactical_camera.distance = distance
	_lab.tactical_camera.position = pivot


# --- PERF-06 -------------------------------------------------------------------------------------

func _check_offscreen(units: Array[Soldier]) -> void:
	var camera := _lab.tactical_camera
	camera.distance = TacticalCamera.MIN_DISTANCE
	camera.center_on(Vector3(-25, 0, 25))
	await tree.process_frame
	var outside := units.all(func(unit: Soldier) -> bool: return not unit.visual().is_in_view(camera.camera))
	var away := await _updates(units, 20, SoldierVisual.OFFSCREEN_ANIMATION_FRAMES - 1)
	check(outside and away["each"].all(func(n: int) -> bool: return n == 5),
		"PERF-06: fuera de la vista, se anima en 5 de 20 cuadros (%s)" % [away["each"]])
	check(away["kept_time"], "PERF-06: no pierde tiempo de animación (%s)" % [away["drift"]])
	# Vuelve a la vista visto pequeño (30 Hz): aun así, todos se ponen al día en el primer cuadro.
	camera.distance = TacticalCamera.MAX_DISTANCE
	camera.center_on(units[1].global_position)
	var before: Array[float] = []
	for unit in units:
		before.append(_player_of(unit).current_animation_position)
	await tree.process_frame
	var caught_up: Array[bool] = []
	for i in units.size():
		caught_up.append(not is_equal_approx(_player_of(units[i]).current_animation_position, before[i]))
	check(units.all(func(unit: Soldier) -> bool: return unit.visual().is_in_view(camera.camera))
			and units[0].visual().screen_height(camera.camera) < SoldierVisual.ANIMATION_LOD_PIXELS
			and caught_up.all(func(done: bool) -> bool: return done),
		"PERF-06: al volver a la vista se anima en el primer cuadro (%s)" % [caught_up])


func _player_of(unit: Soldier) -> AnimationPlayer:
	return unit.visual().find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer


## Cuenta en cuántos de `frames` cuadros cambia la posición del clip de cada soldado.
## `pending` es cuántos cuadros de tiempo puede tener aún sin aplicar al terminar.
func _updates(units: Array[Soldier], frames: int, pending: int = 1) -> Dictionary:
	var players: Array[AnimationPlayer] = []
	for unit in units:
		players.append(unit.visual().find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer)
	await tree.process_frame
	var last: Array[float] = []
	var start: Array[float] = []
	for player in players:
		last.append(player.current_animation_position)
		start.append(player.current_animation_position)
	var each: Array[int] = []
	each.resize(units.size())
	each.fill(0)
	var first_frame: Array[int] = []
	first_frame.resize(units.size())
	first_frame.fill(-1)
	for frame in frames:
		await tree.process_frame
		for i in players.size():
			var now := players[i].current_animation_position
			if not is_equal_approx(now, last[i]):
				each[i] += 1
				if first_frame[i] < 0:
					first_frame[i] = frame
			last[i] = now
	# Tiempo de clip recorrido frente al tiempo real (idle en bucle: módulo de su duración).
	var drift: Array[float] = []
	var kept := true
	for i in players.size():
		var length := players[i].current_animation_length
		var travelled := fposmod(last[i] - start[i], length)
		var expected := fposmod(frames / 60.0 * players[i].get_playing_speed(), length)
		var error := minf(absf(travelled - expected), length - absf(travelled - expected))
		drift.append(snappedf(error, 0.001))
		kept = kept and error <= pending / 60.0 + 0.001
	var phases := {}
	for value in first_frame:
		phases[value % 2] = true
	return {"each": each, "height": units[0].visual().screen_height(_lab.tactical_camera.camera),
		"both_phases": phases.size() == 2, "kept_time": kept, "drift": drift, "first": first_frame}
