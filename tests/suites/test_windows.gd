extends TestSuite

## JUG-059 (F4-3, D243): ventanas para disparar y cobertura interior, en la habitación este de
## LabHouse (ventana al sur en x = 2,5 y al este en z = 0; mesa y armario).
## - WIN-01: las ventanas están en el grafo, de la habitación este al exterior, y no son portales:
##   la casa sigue válida y las rutas por habitaciones no cambian.
## - WIN-02: por la ventana no se pasa: de dentro al punto de fuera frente a ella, el camino da la
##   vuelta por una puerta.
## - WIN-04: el alféizar es cobertura baja; la mesa, baja, y el armario, alta.
## JUG-060 (D244): WIN-03 y WIN-05..07 pedían puestos concretos (jambas y alféizares). Ya no hay
## puestos fijos: la IA elige entre toda la cobertura de la habitación. Lo que comprobaban (tomar
## posiciones en las ventanas, disparar por ellas y asomarse inclinado) está en test_room_defense.

const LAB_HOUSE_SCENE: PackedScene = preload("res://content/maps/labs/lab_house.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const EAST_ROOM: Vector3 = Vector3(2.5, 0, 0.0)
## Delante de la ventana del sur: dentro y fuera.
const INSIDE_SOUTH_WINDOW: Vector3 = Vector3(2.5, 0, -2.0)
const OUTSIDE_SOUTH_WINDOW: Vector3 = Vector3(2.5, 0, -4.2)
const WINDOW_IDS: Array[String] = ["south_window", "east_window"]
## Lo más lejos de la línea media de la pared (m) que queda un puesto de ventana: a 0,8 m de la
## cara, más media pared y la llegada.
const POST_DEPTH: float = 1.3
## Lo más lejos de la jamba (m), a lo largo de la pared, que queda un puesto de jamba.
const JAMB_REACH: float = 2.2

var _h: LabHarness
var _lab: LabHouse


func run() -> void:
	_h = LabHarness.new(tree, LAB_HOUSE_SCENE)
	_lab = await _h.open() as LabHouse
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_cover.enabled = false
	_lab.contact_search.enabled = false
	_lab.clearing.enabled = false
	_lab.autonomous_fire.enabled = false
	_check_graph()
	_check_no_path_through()
	# Antes de tomar posiciones: un puesto reservado tapa los sitios a menos de 0,8 m.
	_check_cover_heights()
	await _h.dispose()


func _check_graph() -> void:
	var building := _lab.building
	var sides_ok := true
	for window_id in WINDOW_IDS:
		var window := building.window(window_id)
		sides_ok = sides_ok and window != null and window.sides.has("east") and window.sides.has(Building.OUTSIDE)
	check(sides_ok and building.windows_of("east").size() == 2 and building.windows_of("west").is_empty()
			and building.validate().is_empty() and building.portal_ids().size() == 3
			and building.room_route(Building.OUTSIDE, "east") == (["back"] as Array[String]),
		"WIN-01: dos ventanas de la habitación este al exterior, fuera de los portales; casa válida y rutas iguales (%s, %s)" % [
			building.validate(), building.room_route(Building.OUTSIDE, "east")])


func _check_no_path_through() -> void:
	var map := _lab.navigation_region.get_navigation_map()
	var from := NavigationServer3D.map_get_closest_point(map, INSIDE_SOUTH_WINDOW)
	var to := NavigationServer3D.map_get_closest_point(map, OUTSIDE_SOUTH_WINDOW)
	var path := NavigationServer3D.map_get_path(map, from, to, true)
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	var straight := GroundMath.flat_distance(from, to)
	check(path.size() >= 2 and length > straight * 3.0,
		"WIN-02: por la ventana no se pasa: de dentro a fuera frente a ella hay %.1f m de camino (en línea recta, %.1f m)" % [
			length, straight])


## Qué puesto de ventana es `position`: "sill:<ventana>", "jamb:<ventana>" o "".
func _window_slot(position: Vector3) -> String:
	if _lab.building.room_at(position) != "east":
		return ""
	for window_id in WINDOW_IDS:
		var window := _lab.building.window(window_id)
		var local := _lab.building.to_local(position) - window.center
		if local.dot(window.outward_from("east")) >= 0.0 or absf(local.dot(window.normal)) > POST_DEPTH:
			continue
		var along := absf(local.dot(window.along()))
		if along <= window.width * 0.5:
			return "sill:" + window_id
		if along <= window.width * 0.5 + JAMB_REACH:
			return "jamb:" + window_id
	return ""


func _height_near(center: Vector3, reach: float, keep: Callable = Callable()) -> Array[String]:
	var space := _lab.get_world_3d().direct_space_state
	var heights: Array[String] = []
	for candidate in _lab.cover.candidates_near(center, reach):
		if _lab.building.room_at(candidate.position) == "east" and (not keep.is_valid() or keep.call(candidate)):
			heights.append(PostureController.CoverHeight.keys()[_lab.postures.cover_height(candidate, space)])
	return heights


func _check_cover_heights() -> void:
	# Los puestos quedan a 0,8 m de cada cara (CoverVolume.DEFAULT_STANDOFF).
	var sill := _height_near(INSIDE_SOUTH_WINDOW, 0.8, func(candidate: CoverCandidate) -> bool:
		return _window_slot(candidate.position) == "sill:south_window")
	var table := _height_near(Vector3(LabHouse.TABLE_CENTER.x, 0, LabHouse.TABLE_CENTER.y), 1.4)
	var cabinet := _height_near(Vector3(LabHouse.CABINET_CENTER.x, 0, LabHouse.CABINET_CENTER.y), 1.4)
	check(not sill.is_empty() and sill.all(func(h: String) -> bool: return h == "LOW") and table.has("LOW") and cabinet.has("HIGH"),
		"WIN-04: el alféizar es cobertura baja (%s); la mesa da puestos bajos (%s) y el armario, altos (%s)" % [sill, table, cabinet])
