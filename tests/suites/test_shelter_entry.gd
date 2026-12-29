extends TestSuite
## JUG-321 (D635): en una trinchera de excavadora (angosta y en curva) todos los que caben llegan a entrar en el refugio.
## Antes, a quien se le paraba un compañero en su lugar se daba por llegado en la puerta y se quedaba afuera (3 de 4 y 4 de 6).
## - SE-01: el precario, con ocho soldados mandados desde el campo.
## - SE-02: el de rollizos, igual.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const LIMIT_SECONDS: float = 40.0


func run() -> void:
	for n in 2:
		await _check_kind(["dugout", "logs"][n], "SE-0%d" % (n + 1))


## Una partida por tipo: la falla dependía de por dónde llega cada uno.
func _check_kind(kind_id: String, label: String) -> void:
	var map := MapData.create(96, "prueba_entrada_refugio")
	map.add_spawn("A", Vector3(0, 0, 12), 0.0, 8)
	var road := map.add_road(MapData.Road.KIND_TRENCH, TrenchStyle.default_width(1) + 2.0 * Trench.BATTER,
		PackedVector2Array([Vector2(-16, 6), Vector2(-5, 3), Vector2(5, 3), Vector2(16, 7)]))
	road.trench_style = 1
	road.trench_braced = true
	MapLab.pending_map = map
	var h := LabHarness.new(tree, PLAY_SCENE)
	var lab := await h.open() as MapLab
	var main: Trench = lab.author_trenches[0]
	var stub := lab.shelters.place_built(lab.shelters.plan_at(main.point_at(main.length * 0.5) + Vector3(0, 0, -2.5), kind_id))
	check(stub != null, "%s: el refugio cabe en la trinchera de excavadora" % label)
	if stub != null:
		await _check_entry(lab, stub, label)
	await h.dispose()


func _check_entry(lab: MapLab, stub: Trench, label: String) -> void:
	var shelter := lab.shelters.shelter_of(stub)
	shelter.home_faction = lab.registry.soldiers()[0].faction_id
	# El navmesh de la trinchera con el refugio.
	for n in 300:
		await tree.physics_frame
	var ids: Array[String] = []
	for soldier in lab.registry.soldiers():
		ids.append(soldier.entity_id)
	lab.dispatcher.submit(lab.dispatcher.create_command(Command.Kind.MOVE, "prueba", shelter.home_faction, ids, shelter.room_floor(TrenchShelter.ROOM)))
	var expected := shelter.capacity
	var settled := 0
	var frames := 0
	while settled < 60 and frames < 60 * LIMIT_SECONDS:
		await tree.physics_frame
		frames += 1
		settled = settled + 1 if _inside(lab, shelter) == expected else 0
	check(settled >= 60, "%s: %s: de %d mandados entran %d de %d (en %.1f s)" % [label, shelter.kind.title, ids.size(), _inside(lab, shelter), expected, frames / 60.0])


func _inside(lab: MapLab, shelter: TrenchShelter) -> int:
	var count := 0
	for soldier in lab.registry.soldiers():
		count += 1 if shelter.is_inside(soldier.global_position) else 0
	return count
