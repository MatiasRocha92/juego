extends TestSuite

## JUG-310 (D624): nada queda flotando en una bodega rota (medido con la física, FloatProbe), en los dos tipos.
## - CF-1: con la entrada, el cuello, el techo y la escalera rotos, no flotan cascotes, escombros, paredes ni techos.
## - CF-2: los cascotes que caen en el hueco bajan a la escalera (antes, a la altura de la puerta).
## - CF-3: al derrumbarse el techo cae la pared del cuello que descansaba en él.
## - CF-4: al mirar la bóveda no se ven los cascotes de las plantas ocultas; al volver, sí.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const HEAVY: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_152.tres")
const TEST_ID: String = "prueba_bodega_flota"
## Cascotes sueltos que se perdonan, de los cientos que hay (uno que quedó de canto entre dos escombros).
const STRAY_FRAGMENTS: int = 5
## Puntos de la muestra de tierra (cada 20 cm) que se perdonan: el borde de un agujero.
const STRAY_EARTH: int = 3

var _h: LabHarness
var _lab: MapLab


func run() -> void:
	var map := MapData.create(128, TEST_ID)
	map.add_spawn("A", Vector3(0, 0, -30), 0.0, 1)
	map.add_spawn("B", Vector3(55, 0, 58), 0.0, 1)
	for k in 2:
		map.add_object("cellar", Vector3(k * 26.0, 0, 0), 0.0, {"seed": k})
	map.save()
	MapLab.map_path = MapData.path_for(TEST_ID)
	_h = LabHarness.new(tree, PLAY_SCENE)
	_lab = await _h.open() as MapLab
	seed(310)
	for structure in _lab.structures.structures.duplicate():
		if structure.vault != null:
			await _check(structure)
	await _h.dispose()
	MapLab.map_path = ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(MapData.path_for(TEST_ID)))


func _check(cellar: DestructibleStructure) -> void:
	var vault := cellar.vault
	var spec := vault.earth.spec
	var middle := spec.neck.get_center()
	var kind := "de frente" if spec.front else "de cuello"
	var floating := {}
	await _shell(vault, middle.x, spec.neck.position.y + 0.5)
	await _shell(vault, spec.neck.end.x + 0.6, middle.y)
	floating["entrada"] = FloatProbe.floating(_lab.structures, cellar)
	var on_steps := _on_steps(vault)
	check(on_steps > 0, "CF-2 (%s): %d cascotes en la escalera" % [kind, on_steps])
	_check_hidden(vault, kind)
	vault.damage = CellarVault.HEAVY_SHELL.charge_kg * 7.0
	await _shell(vault, spec.half.x - 1.1, 0.6)
	floating["derrumbe"] = FloatProbe.floating(_lab.structures, cellar)
	var graph := cellar.graph
	var beside := graph.names.find("NeckSlope1_1")
	check(vault.is_collapsed and (graph.alive[beside] == 0 or graph.integrity[beside] < 0.1),
		"CF-3 (%s): derrumbado %s; la pared del lado de la bóveda queda al %.2f" % [kind, vault.is_collapsed, graph.integrity[beside]])
	await _shell(vault, middle.x, 0.0)
	floating["escalera"] = FloatProbe.floating(_lab.structures, cellar)
	var problems: Array[String] = []
	for label: String in floating:
		var found: Dictionary = floating[label]
		if found["fragments"].size() > STRAY_FRAGMENTS or not (found["rubble"].is_empty() and found["walls"].is_empty() and found["roofs"].is_empty()
				and found["earth"].size() <= STRAY_EARTH):
			problems.append("%s: %s" % [label, found])
	check(problems.is_empty(), "CF-1 (%s): flota: %s" % [kind, problems])


func _shell(vault: CellarVault, x: float, z: float) -> void:
	var above := vault.building.to_global(Vector3(x, 12.0, z))
	var hit := _lab.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(above, above + Vector3.DOWN * 20.0, 1))
	_lab.explosions.detonate(HEAVY, hit.get("position", above))
	for frame in 60:
		await tree.physics_frame
	for frame in 900:
		if _lab.structures.active_debris() == 0 and _lab.structures.fragments.flying_count() == 0 and not _lab.structures.is_settling():
			break
		await tree.physics_frame


func _on_steps(vault: CellarVault) -> int:
	var neck := vault.earth.spec.neck
	var count := 0
	var field := _lab.structures.fragments
	for k in field.fragment_count():
		var at := vault.building.to_local(field.position_of(k))
		if at.x > neck.position.x + 0.25 and at.x < neck.end.x - 0.25 and at.z > -1.2 and at.z < 1.8 and at.y > 0.0 and at.y < 2.7:
			count += 1
	return count


func _check_hidden(vault: CellarVault, kind: String) -> void:
	vault.building.set_view_level(0)
	var part := vault.building.hidden_part()
	var frame := vault.building.global_transform
	_lab.structures.set_cutaways([[frame, part]] as Array[Array])
	var shown := 0
	var hidden := 0
	for body in _lab.structures._rubble:
		if is_instance_valid(body) and part.has_point(frame.affine_inverse() * body.global_position):
			hidden += 1
			shown += 1 if body.visible else 0
	var count: int = DebrisLook.material().get_shader_parameter(&"cut_count")
	vault.building.set_view_level(vault.building.top_level())
	_lab.structures.set_cutaways([])
	var back := _lab.structures._rubble.all(func(body: Variant) -> bool: return not is_instance_valid(body) or (body as Node3D).visible)
	check(part.has_volume() and part.position.y > 2.0 and shown == 0 and count == 1 and back,
		"CF-4 (%s): %d escombros ocultos, %d a la vista; cajas del sombreador %d; vuelven %s" % [kind, hidden, shown, count, back])
