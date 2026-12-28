extends TestSuite

## JUG-312 (D626): colisiones que no se ven en una bodega rota (dibujos/fisicas-bodegas.png), en los dos tipos.
## - CP-1: la escalera es hueca: por debajo se llega hasta la losa, no a un bloque macizo.
## - CP-2: con la losa cortada, el tramo que no llega al piso ni al rellano cae, y ahí no queda nada donde chocar.
## - CP-3: derrumbada y con cráteres pegados al pozo, ninguna pared de tierra invisible asoma donde el cráter bajó el suelo.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const HEAVY: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_152.tres")
const TEST_ID: String = "prueba_bodega_pozo"
## m² que se perdonan (el borde de un cráter entre dos muestras).
const SPARE: float = 0.1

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
	seed(312)
	for structure in _lab.structures.structures.duplicate():
		if structure.vault != null:
			await _check(structure.vault)
	await _h.dispose()
	MapLab.map_path = ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(MapData.path_for(TEST_ID)))


func _check(vault: CellarVault) -> void:
	var stair := vault.stair
	var spec := vault.earth.spec
	var kind := "de frente" if spec.front else "de cuello"
	var problems: Array[String] = []
	for k in range(4, CellarStair.STEPS, 3):
		var high := _under(vault, k)
		var expected := (k + 1.0) * CellarStair.LEVEL / CellarStair.STEPS - CellarStair.DROP - CellarStair.THICK
		if absf(high - expected) > 0.2:
			problems.append("peldaño %d: debajo hay %.2f m, se dibujan %.2f" % [k, high, expected])
	check(problems.is_empty(), "CP-1 (%s): %s" % [kind, problems])
	var states := Array(stair.states)
	for k in [5, 6, 12]:
		states[k] = CellarStair.State.GONE
	stair.states = PackedByteArray(states)
	stair._drop_unheld()
	stair._rebuild()
	var wrong: Array[String] = []
	for k in CellarStair.STEPS:
		var gone := k >= 5 and k <= 12
		if (stair.states[k] == CellarStair.State.GONE) != gone:
			wrong.append("peldaño %d en estado %d" % [k, stair.states[k]])
		if gone and k > 5 and k < 12 and _under(vault, k) < 2.9:
			wrong.append("peldaño %d: queda algo a %.2f m" % [k, _under(vault, k)])
	check(wrong.is_empty(), "CP-2 (%s): %s" % [kind, wrong])
	vault.damage = CellarVault.HEAVY_SHELL.charge_kg * 7.0
	await _shell(vault, spec.half.x - 1.1, 0.6)
	for k in 8:
		var angle := TAU * k / 8.0 + 0.3
		var out := 0.9 if k % 2 == 0 else 0.1
		await _shell(vault, cos(angle) * (spec.half.x + out), sin(angle) * (spec.half.y + out))
	for frame in 60:
		await tree.physics_frame
	vault.earth.finish()
	var at := vault.building.global_position
	var area := Rect2(at.x - spec.half.x - 2.0, at.z - spec.half.y - 2.0, spec.half.x * 2.0 + 4.0, spec.half.y * 2.0 + 4.0)
	var ghosts := await GhostProbe.find(_lab, _lab.structures, area, at.y + 12.0, at.y - 1.0, _lab.terrain.cutouts)
	var hidden := 0.0
	for name: String in ghosts:
		if name.contains("Earth") or name.contains("Stairs"):
			hidden += float(ghosts[name][0])
	check(vault.is_collapsed and hidden <= SPARE, "CP-3 (%s): %.2f m² que no se ven: %s" % [kind, hidden, ghosts])


## Alto libre (m) bajo el peldaño `k`, medido desde el piso; 3 si no hay nada.
func _under(vault: CellarVault, k: int) -> float:
	var at := vault.stair._step_box(k).get_center()
	var from := vault.building.to_global(Vector3(at.x, 0.05, at.z))
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 2.95, 1)
	var hit := _lab.get_world_3d().direct_space_state.intersect_ray(ray)
	return float(hit["position"].y) - from.y + 0.05 if not hit.is_empty() else 3.0


func _shell(vault: CellarVault, x: float, z: float) -> void:
	var above := vault.building.to_global(Vector3(x, 12.0, z))
	var hit := _lab.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(above, above + Vector3.DOWN * 20.0, 1))
	_lab.explosions.detonate(HEAVY, hit.get("position", above))
	for frame in 30:
		await tree.physics_frame
