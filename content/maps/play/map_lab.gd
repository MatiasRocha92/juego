class_name MapLab
extends LabField

## WB-1 (JUG-094, D283): partida en un mapa del creador de mapas. Carga `MapData` de `map_path`
## (o usa `pending_map` si el editor lo dejó en memoria), construye el terreno bajo la región de
## navegación (colisión de la capa del mundo: el horneado la lee) y aparece cada escuadrón en su
## aparición, sobre el terreno, en fila perpendicular a donde mira. WB-2: construye los objetos con
## cobertura y saltos (MapObjectBuilder, `gameplay`). WB-3: las casas se registran como edificios y
## se les quita el techo cuando hay soldados del jugador dentro. JUG-099: como en los laboratorios
## de casas, quien cruza una puerta cerrada la tumba de una patada (DoorBreaching) y las órdenes de
## entrar despejan las habitaciones (RoomClearing), en todas las casas del mapa. Toda la IA es la del
## laboratorio de campo (LabField), con sus herramientas para añadir soldados.
## «◀ Editor» (o F12) vuelve al creador de mapas con el mismo mapa.
## JUG-112 (D303): «Guardar el campo en el mapa» guarda en el mapa lo que dejaron las
## explosiones (cráteres, pasto quemado, manchas, casas rotas, muebles y puertas que ya no están,
## escombros y cascotes, tal cual) y al cargar el mapa se vuelve a poner. «Borrar el campo» lo quita.
## JUG-217: un Bradley del Bando A (azul) detrás de la primera aparición azul (VehicleForce): se
## selecciona y se manda con los mismos controles que los soldados (SelectionController, CommandInput).
## Sus rutas usan la navegación de vehículos, que se invalida con cráteres, casas rotas, trincheras y
## objetos sueltos. `with_vehicles = false` lo quita (pruebas que no lo quieran).

const EDITOR_SCENE: String = "res://content/maps/editor/map_editor.tscn"
const PLAY_SCENE_PATH: String = "res://content/maps/play/map_play.tscn"
## JUG-120: velocidad de la cámara lenta (U).
const SLOW_MOTION: float = 0.1
## Si el mapa no tiene apariciones (no debería: el editor lo valida), un escuadrón azul aquí.
const FALLBACK_SPAWN: Vector3 = Vector3(0, 0, 10)
## JUG-217: vehículo del jugador y dónde aparece (detrás de la primera aparición azul, m).
const PLAYER_VEHICLE: VehicleDefinition = preload("res://content/definitions/vehicles/bradley_m3a3.tres")
const ENEMY_VEHICLE: VehicleDefinition = preload("res://content/definitions/vehicles/btr_82a.tres")
## JUG-295: y su BMP-2M, a estos metros del BTR.
const ENEMY_IFV: VehicleDefinition = preload("res://content/definitions/vehicles/bmp_2m.tres")
const ENEMY_VEHICLE_SPACING: float = 9.0
const VEHICLE_SPAWN_BEHIND: float = 14.0
const VEHICLE_SPAWN_SEARCH: float = 30.0
const VEHICLE_EDGE_MARGIN: float = 3.0

## Ruta del mapa que abrir. Las pruebas y el editor la fijan antes de cambiar de escena.
static var map_path: String = ""
## Mapa ya cargado (el editor lo pasa sin releer el archivo).
static var pending_map: MapData = null
## F8-1 (D296): casas destructibles del laboratorio de destrucción ({"seed", "position", "yaw"}). No
## son objetos del mapa (el modelo de datos del edificio destructible aún no está en el creador).
static var pending_structures: Array[Dictionary] = []
## JUG-217: si la partida pone el Bradley azul.
static var with_vehicles: bool = true

var map: MapData
var terrain: MapTerrain
## JUG-145/146 (WB-6): caminos del mapa (con colisión; las explosiones rompen el asfalto).
var roads: RoadNetwork
var door_breaching := DoorBreaching.new()
var clearing := RoomClearing.new()
## JUG-105 (D295): cráteres de las explosiones en el terreno.
var craters := CraterService.new()
## JUG-266: huellas en el suelo blando (se guardan con el campo).
var ground_marks := GroundMarks.new()
## JUG-313: suelo con menos blandura que esto (GroundMarks) es duro: las chispas de un HE rebotan a ras.
const HARD_GROUND: float = 0.3
var grass_trample := GrassTrample.new()
## JUG-268: surcos de las orugas.
var terrain_ruts := TerrainRuts.new()
var footprints := Footprints.new()
var rut_patches := RutPatches.new()
## JUG-273: charcos en los cráteres del barro y barro salpicado por las explosiones.
var puddles := CraterPuddles.new()
var mud_splats := MudSplats.new()
## JUG-276: la onda en árboles y pasto, y las hojas que caen.
var vegetation := VegetationBlast.new()
var leaf_fall := LeafFall.new()
## JUG-277: ramas y troncos que se quiebran.
var tree_breaker := TreeBreaker.new()
var tree_sounds := TreeSounds.new()
## Zona de casas u objetos que cambiaron: lo salpicado ahí se revisa cada SPLATS_CHECK_FRAMES.
var _splats_dirty := AABB()
const SPLATS_CHECK_FRAMES: int = 30
## F8-1 (D296): edificios destructibles y sus escombros.
var structures := StructureService.new()
## JUG-167 (D364): vallas, portones, anexos y adornos sueltos ante las explosiones.
var field_props := FieldProps.new()
## JUG-174 (D381): campos minados marcados del mapa.
var minefields := MinefieldService.new()
## JUG-217: vehículos de la partida (null sin vehículos).
## JUG-258: puestos de la tripulación del Bradley de la partida.
const VEHICLE_CREW_ROLES: PackedStringArray = ["driver", "gunner", "commander"]
var vehicle_force: VehicleForce
var _field_nodes: Array = []
## JUG-115: los soldados se apartan de lo que se derrumba.
var debris_evasion := DebrisEvasion.new()
## JUG-117: trincheras (T: trazar una; en el laboratorio se cava al momento hasta JUG-118).
var trenches := TrenchService.new()
var trench_planner := TrenchPlanner.new()
var trench_litter := TrenchLitter.new()
## JUG-119: los soldados cavan las trincheras trazadas.
var digging := TrenchDigging.new()
## JUG-320 (D634): refugios de las trincheras, su colocación y el menú de T.
var shelters := TrenchShelters.new()
var shelter_planner := ShelterPlanner.new()
var trench_menu := TrenchMenu.new()
## Los edificios que conocen el despeje, las puertas y el humo (la misma lista en los tres).
var _houses: Array[Building] = []
var _structure_label: Label
var _stress_view: bool = false
## JUG-105: la navegación se vuelve a hornear tras los cráteres, agrupando los de NAV_REBAKE_FRAMES.
const NAV_REBAKE_FRAMES: int = 45
## JUG-109 (rendimiento): entre dos horneados pasan al menos estos cuadros (cada uno lee toda la
## geometría en el hilo principal: unos 10 ms en un mapa de 128 m).
const NAV_REBAKE_MIN_GAP: int = 150
var _nav_rebake_in: int = -1
var nav_rebakes: int = 0
var last_bake_call_usec: int = 0
var _last_rebake_frame: int = -100000
## WB-3: planta más baja con soldados del jugador dentro, por edificio (para la vista).
var _inside_levels: Dictionary = {}
## JUG-173 (D370): el jugador decide si se ocultan los tejados (R o el botón «Tejados»). Ocultos: se quitan
## los de todos los edificios y en cada casa con soldados propios dentro se ve hasta la planta más baja en
## la que están. Visibles: siempre puestos, aunque haya soldados dentro.
var roofs_hidden: bool = false
var _roof_button: Button
## JUG-112: casas a las que se volvió a poner el daño guardado (pruebas).
var restored_houses: int = 0
## JUG-175 (C-12): trincheras y pozos del creador, hasta que exista TrenchService (se cavan al empezar).
var _author_trenches: Array[Dictionary] = []
## JUG-184: en mapas de más de NAV_SINGLE_BAKE_MAX m la navegación (y la de pareja) va por teselas
## (NavTiles): de una vez, Godot se cerraba al hornear 512 m. JUG-319: también los de 192 y 256 m: cada
## bomba volvía a leer y hornear el mapa entero (pausas de 45 a 100 ms).
const NAV_SINGLE_BAKE_MAX: int = 160
## Caja alrededor de una casa que cambió: lo que hay que volver a hornear (escombros incluidos).
const STRUCTURE_NAV_REACH: float = 24.0
## Al abrir la partida se hornean primero las teselas a esta distancia de las apariciones (se espera) y el
## resto después, en los hilos de baja prioridad, ya jugando (con 1024 m todo de una vez eran 25 s).
const NAV_FIRST_REACH: float = 160.0
var nav_tiles: NavTiles = null
var _pair_tiles: NavTiles = null
## Para pruebas: trincheras del autor cavadas al empezar.
var author_trenches: Array[Trench] = []
var _field_label: Label
## JUG-297: HUD de la partida (consola, monitor con mapa y barra de arriba).
const BMIS_HUD: PackedScene = preload("res://game/ui/bmis/bmis_hud.tscn")
var bmis: BmisHud


func _build_world() -> void:
	# JUG-111 (D304): navmesh pegado al suelo junto a rampas de cascotes y cráteres.
	navigation_detail_max_error = 0.5
	battle_seed = randi()
	map = pending_map if pending_map != null else MapData.load_file(map_path)
	pending_map = null
	if map == null:
		push_error("No se pudo cargar el mapa: %s" % map_path)
		map = MapData.create(128, "vacio")
	terrain = MapTerrain.new()
	terrain.name = "Terrain"
	navigation_region.add_child(terrain)
	terrain.build(map)
	# JUG-145: caminos con colisión, antes del horneado (la navegación los lee).
	roads = RoadNetwork.new()
	roads.name = "Roads"
	roads.terrain = terrain
	navigation_region.add_child(roads)
	roads.build(map, true)
	# WB-2: los objetos, antes del horneado y del registro de coberturas (los dos leen el árbol).
	for item in map.objects:
		var node := MapObjectBuilder.add(navigation_region, map, item, true, $World)
		if node == null:
			push_warning("Mapa %s: objeto %s con definición desconocida «%s»" % [map.map_id, item.object_id, item.definition_id])
			continue
		_field_nodes.append([node, item])
		var mine_size := MapObjectBuilder.minefield_size_of(node)
		if mine_size != Vector3.ZERO:
			minefields.add(node, item, mine_size, func(point: Vector3) -> float: return map.height_at(point))
		var trench_piece := MapObjectBuilder.trench_piece_of(node)
		if not trench_piece.is_empty():
			_author_trenches.append(trench_piece)
		# JUG-171: muros, vallas de ladrillo, bloques y sacos se rompen como las casas.
		var model := MapObjectBuilder.prop_model_of(node)
		if not model.is_empty():
			structures.add_prop(node as StaticBody3D, model)
		# WB-3: las casas del mapa son edificios de la IA (entrar, despejar, defender).
		var house := MapObjectBuilder.building_of(node)
		if house != null:
			dispatcher.buildings.append(house)
			# JUG-108 (D298): las casas del mapa se rompen con las explosiones.
			structures.add_built_house(MapObjectBuilder.builder_of(node))
			var problems := house.validate()
			if not problems.is_empty():
				push_error("Mapa %s: casa %s inválida: %s" % [map.map_id, item.object_id, problems])
	# F8-1: casas destructibles del laboratorio (antes del horneado: la navegación las lee).
	for spec in pending_structures:
		var at: Vector3 = spec["position"]
		structures.add_house(int(spec["seed"]), navigation_region, map.on_ground(at), float(spec.get("yaw", 0.0)))
	pending_structures = []
	# JUG-102 (D291): el terreno no asoma dentro de las casas (antes del horneado).
	terrain.set_cutouts(MapObjectBuilder.cutouts(map))
	tactical_camera.bounds_half_extent = map.half_size()
	tactical_camera.ground_height = map.height_at
	tactical_camera.max_distance = TacticalCamera.BATTLE_MAX_DISTANCE
	tactical_camera.sun = $World/Sun


func _spawn_plan() -> Array[Dictionary]:
	var plan: Array[Dictionary] = []
	if map == null:
		return plan
	for spawn in map.spawns:
		for point in map.squad_points(spawn):
			plan.append({"faction_id": spawn.faction_id, "position": point, "facing": spawn.facing()})
	if plan.is_empty():
		plan.append({"faction_id": FACTION_ID, "position": map.on_ground(FALLBACK_SPAWN), "facing": Vector3.FORWARD})
	return plan


func map_rect() -> Rect2:
	var half := map.half_size() if map != null else 64.0
	return Rect2(-half, -half, 2.0 * half, 2.0 * half)


func _ready_text() -> String:
	return "Mapa «%s» (%d m): %d soldados del Bando %s y %d del Bando %s. ◀ Editor o F12: volver al creador de mapas." % [
		map.display_name, map.size_m, player_units.size(), FACTION_ID, hostile_units.size(), HOSTILE_FACTION_ID]


func _start_battle() -> void:
	super._start_battle()
	if light_shafts != null:
		light_shafts.add_houses(structures.structures)
	# JUG-120: en el laboratorio de explosiones, F7 empieza por el 155 mm.
	if map.map_id == "laboratorio_explosiones":
		_heavy_index = HEAVY_155_INDEX
	# JUG-099: sin esto, las puertas cerradas de las casas del mapa no se abrían nunca.
	var houses: Array[Building] = dispatcher.buildings.duplicate()
	_houses = houses
	door_breaching.name = "DoorBreaching"
	$Services.add_child(door_breaching)
	door_breaching.setup(units, houses, clock, hearing)
	door_breaching.door_breached.connect(func(_building: Building, portal_id: String, kicker_id: String) -> void:
		solids.invalidate_all()
		hud.add_log("[EDIF] %s tumba de una patada la puerta %s" % [kicker_id, portal_id]))
	clearing.name = "RoomClearing"
	$Services.add_child(clearing)
	clearing.setup(dispatcher, registry, clock, squads, houses, navigation_region.get_navigation_map(), grenades, cover)
	smoke.buildings = houses
	dispatcher.set_clearing(clearing)
	craters.name = "CraterService"
	$Services.add_child(craters)
	craters.setup(explosions, terrain, map, navigation_region)
	ground_marks.name = "GroundMarks"
	$Services.add_child(ground_marks)
	ground_marks.setup(terrain, map)
	ground_marks.watch(explosions)
	terrain_ruts.name = "TerrainRuts"
	$Services.add_child(terrain_ruts)
	terrain_ruts.setup(terrain, map)
	# JUG-272: relieve de las orugas en el barro.
	rut_patches.name = "RutPatches"
	$World.add_child(rut_patches)
	rut_patches.setup(terrain, map)
	terrain.cutouts_changed.connect(rut_patches.drop_cut)
	# JUG-273: charcos y salpicaduras de barro.
	puddles.name = "CraterPuddles"
	puddles.mud_at = rut_patches.mud_at
	puddles.ground = func() -> PackedFloat32Array: return craters.ground_heights
	$World.add_child(puddles)
	puddles.setup(terrain, map)
	mud_splats.name = "MudSplats"
	$World.add_child(mud_splats)
	mud_splats.setup(terrain, map)
	explosions.mud_splats = mud_splats
	explosions.ground_mud = func(point: Vector3) -> float:
		return 0.0 if roads.on_intact_asphalt(point) or point.y - map.height_at(point) > CraterService.GROUND_TOLERANCE else rut_patches.mud_at(point)
	explosions.ground_hard = func(point: Vector3) -> bool:
		return roads.on_intact_asphalt(point) or ground_marks.softness_at(point) < HARD_GROUND
	craters.crater_made.connect(func(_id: String, center: Vector3, radius: float, _depth: float) -> void:
		mud_splats.erase_circle(center, radius * MudSplats.CRATER_REACH)
		puddles.add(center, radius))
	explosions.exploded.connect(func(report: ExplosionService.ExplosionReport) -> void:
		if report.airburst or report.definition == null or vehicle_force == null or vehicle_force.track_marker == null:
			return
		var wet := explosions.mud_amount(report.origin)
		if wet > 0.0:
			vehicle_force.track_marker.mud.splash(report.origin, report.definition.crater_radius, wet, vehicle_force.vehicles))
	# JUG-271: pisadas en barro y tierra blanda.
	footprints.name = "Footprints"
	footprints.registry = registry
	footprints.sun = $World/Sun
	$World.add_child(footprints)
	footprints.setup(terrain, map)
	craters.crater_made.connect(func(_id: String, center: Vector3, radius: float, _depth: float) -> void:
		footprints.erase_circle(center, radius * Footprints.CRATER_REACH))
	terrain.cutouts_changed.connect(footprints.erase_cut)
	# JUG-267: el pasto que doblan los soldados.
	grass_trample.name = "GrassTrample"
	grass_trample.registry = registry
	grass_trample.marks = ground_marks
	grass_trample.grass = terrain.grass
	$Services.add_child(grass_trample)
	leaf_fall.name = "LeafFall"
	leaf_fall.ground = func(point: Vector3) -> float: return trenches.exact_height(map, point)
	leaf_fall.native_ground = func() -> RefCounted: return trenches.sampler(map)
	terrain_ruts.changed.connect(func(area: Rect2i) -> void:
		var corner := map.vertex_position(area.position.x, area.position.y)
		leaf_fall.ground_changed(AABB(corner, Vector3(area.size.x, 0.0, area.size.y) * MapData.CELL_M)))
	$World.add_child(leaf_fall)
	vegetation.name = "VegetationBlast"
	vegetation.leaves = leaf_fall
	vegetation.materials = func() -> Array[ShaderMaterial]:
		var all := TreeModels.materials().duplicate()
		for grass_material: ShaderMaterial in [terrain.grass.material(), roads.grass_material()]:
			if grass_material != null:
				all.append(grass_material)
		return all
	$Services.add_child(vegetation)
	vegetation.setup(explosions)
	craters.navigation_dirty.connect(func() -> void:
		if _nav_rebake_in < 0:
			_nav_rebake_in = NAV_REBAKE_FRAMES)
	# JUG-184: en mapas grandes, qué teselas de la navegación hay que volver a hornear.
	if nav_tiles != null:
		craters.crater_made.connect(func(_id: String, center: Vector3, radius: float, depth: float) -> void:
			var reach := Vector3(radius + 1.0, depth + 1.0, radius + 1.0)
			nav_tiles.mark_dirty(AABB(center - reach, reach * 2.0)))
	# JUG-120: lo que cambia la geometría vuelve a armar lo sólido del humo y la onda.
	craters.crater_made.connect(func(_id: String, center: Vector3, radius: float, depth: float) -> void:
		solids.invalidate(AABB(center - Vector3(radius, depth + 1.0, radius), Vector3(radius, depth + 1.0, radius) * 2.0)))
	# JUG-146: el cráter rompe la carpeta de los caminos que toca (la navegación ya se rehornea por el cráter).
	craters.crater_made.connect(func(_id: String, center: Vector3, radius: float, _depth: float) -> void:
		roads.damage_at(center, radius))
	# JUG-147: una granada no rompe la carpeta entera (sin cráter debajo); deja bache, grietas y hollín.
	craters.blocks_crater = roads.resists
	craters.crater_skipped.connect(func(_id: String, origin: Vector3, definition: ExplosiveDefinition) -> void:
		roads.on_blast_without_crater(origin, definition))
	structures.name = "StructureService"
	$Services.add_child(structures)
	if explosions.smoke != null:
		structures.dust_sink = explosions.smoke.add_dust
		# JUG-136: el polvo de cada explosión, del color del suelo donde cae.
		explosions.smoke.ground_dust = func(point: Vector3) -> Color: return GroundDust.at(map, point)
	structures.cover = cover
	# JUG-180 (D406): el suelo de los cascotes chicos y del apoyo de los escombros cuenta el fondo de las trincheras
	# (antes, el terreno: se quedaban en el aire sobre el hueco).
	structures.setup(explosions, navigation_region, func(point: Vector3) -> float: return trenches.ground_height(map, point))
	structures.structure_changed.connect(func(structure: DestructibleStructure) -> void:
		_mark_splats(structure.last_change.grow(1.0)))
	field_props.changed.connect(_mark_splats)
	# JUG-309: la tierra de las bodegas y su derrumbe.
	craters.earth_covers = structures.earth_covers
	structures.earth_moved.connect(func(box: AABB) -> void:
		var near := box.grow(0.5)
		for unit in units:
			if is_instance_valid(unit) and near.has_point(unit.global_position):
				unit.ground_changed())
	structures.vault_collapsed.connect(func(house: Building) -> void:
		house.set_roof_hidden(false)
		house.set_view_level(house.top_level())
		dispatcher.buildings.erase(house)
		_update_cutaways()
		hud.add_log("[EDIF] se derrumbó el techo de la bodega %s" % house.name))
	structures.breach_opened.connect(func(structure: DestructibleStructure, portal_id: String) -> void:
		hud.add_log("[EDIF] brecha transitable en %s: portal %s" % [structure.name, portal_id]))
	navigation_region.bake_finished.connect(cover.navigation_changed)
	# JUG-122: solo la zona de la casa que cambió (invalidarlo todo rehacía miles de trozos por derrumbe).
	structures.structure_changed.connect(func(structure: DestructibleStructure) -> void:
		solids.invalidate(structure.last_change.grow(0.5)))
	if nav_tiles != null:
		structures.structure_changed.connect(func(structure: DestructibleStructure) -> void:
			nav_tiles.mark_dirty(AABB(structure.global_position - Vector3.ONE * STRUCTURE_NAV_REACH, Vector3.ONE * STRUCTURE_NAV_REACH * 2.0)))
	structures.navigation_dirty.connect(func() -> void:
		if _nav_rebake_in < 0:
			_nav_rebake_in = NAV_REBAKE_FRAMES)
	# JUG-167: los objetos sueltos (vallas, portones, anexos, adornos) se rompen o salen despedidos.
	field_props.name = "FieldProps"
	$Services.add_child(field_props)
	field_props.setup(explosions, structures)
	# JUG-168: pedazos de vallas y portones (vuelan, quedan un rato y se hunden).
	var splinters := SplinterField.new()
	splinters.name = "Splinters"
	splinters.solids = solids
	add_child(splinters)
	field_props.splinters = splinters
	tree_breaker.name = "TreeBreaker"
	$Services.add_child(tree_breaker)
	tree_breaker.setup(structures, leaf_fall)
	field_props.breaker = tree_breaker
	tree_sounds.setup(player_sound, tree_breaker)
	craters.crater_made.connect(func(_id: String, center: Vector3, radius: float, depth: float) -> void:
		var reach := Vector3(radius * 1.6, depth + 3.0, radius * 1.6)
		tree_breaker.ground_changed(AABB(center - reach, reach * 2.0))
		leaf_fall.ground_changed(AABB(center - reach, reach * 2.0)))
	tree_breaker.uprooted.connect(field_props.forget)
	for pair: Array in _field_nodes:
		field_props.add(pair[0], pair[1])
	_field_nodes.clear()
	field_props.changed.connect(func(box: AABB) -> void: solids.invalidate(box.grow(1.0)))
	minefields.name = "Minefields"
	$Services.add_child(minefields)
	minefields.setup(explosions)
	minefields.mine_exploded.connect(func(field_id: String, _index: int, _point: Vector3) -> void:
		hud.add_log("[MINA] estalla una mina en %s" % field_id))
	debris_evasion.name = "DebrisEvasion"
	$Services.add_child(debris_evasion)
	debris_evasion.setup(dispatcher, clock, structures, units)
	debris_evasion.set_navigation_map(navigation_region.get_navigation_map())
	trenches.name = "TrenchService"
	$Services.add_child(trenches)
	trenches.cover = cover
	trenches.soldiers = units
	trenches.solids = solids
	trenches.setup(explosions, terrain, map, navigation_region, craters)
	# JUG-319 (D633): lo que cae adentro.
	trench_litter.ground = func(point: Vector3) -> float: return trenches.ground_height(map, point)
	trench_litter.native_ground = func() -> RefCounted: return trenches.sampler(map)
	$World.add_child(trench_litter)
	trenches.litter = trench_litter
	explosions.clod_rest = func(at: Vector3, size: float, color: Color) -> bool:
		return trench_litter.keep(at, size, color, map.height_at(at)) if not is_nan(trenches.surface_height(at)) else false
	trenches.trench_destroyed.connect(func(trench: Trench) -> void:
		digging.cancel(trench)
		hud.add_log("[TRINCHERA] %s desaparece entre los cráteres" % trench.trench_id))
	digging.name = "TrenchDigging"
	$Services.add_child(digging)
	digging.setup(dispatcher, clock, trenches, map)
	_start_shelters(splinters)
	# JUG-177 (D393): solo la zona que cambió (antes, la trinchera entera tras cada bomba).
	trenches.geometry_changed.connect(func(box: AABB) -> void:
		solids.invalidate(box)
		# JUG-180 (D406): lo posado donde ahora hay (más) hueco vuelve a caer.
		var above := AABB(box.position, box.size + Vector3.UP * 3.0)
		structures.disturb(above)
		structures.fragments.wake_in(above)
		tree_breaker.ground_changed(above)
		trench_litter.ground_changed(above)
		leaf_fall.ground_changed(above.grow(TrenchService.EXACT_MARGIN_M)))
	trenches.navigation_dirty.connect(func() -> void:
		if _nav_rebake_in < 0:
			_nav_rebake_in = NAV_REBAKE_FRAMES)
	if nav_tiles != null:
		trenches.geometry_changed.connect(func(box: AABB) -> void: nav_tiles.mark_dirty(box.grow(1.0)))
	trench_planner.name = "TrenchPlanner"
	trench_planner.camera = tactical_camera.camera
	trench_planner.map = map
	trench_planner.blocked = terrain.cutouts.duplicate()
	trench_planner.obstacles = TrenchObstacles.build(map)
	add_child(trench_planner)
	trench_planner.planned.connect(_on_trench_planned)
	shelters.obstacles = trench_planner.obstacles
	shelter_planner.name = "ShelterPlanner"
	shelter_planner.camera = tactical_camera.camera
	shelter_planner.map = map
	shelter_planner.shelters = shelters
	add_child(shelter_planner)
	shelter_planner.planned.connect(_on_shelter_planned)
	$Presentation/HudLayer.add_child(trench_menu)
	trench_menu.chosen.connect(_on_trench_action)
	# JUG-118: en una partida de un mapa del creador las coberturas no se dibujan hasta pulsar F4 (con
	# trincheras y paredes rotas llenaban la vista de líneas).
	cover_debug.visible = false
	# JUG-112: el campo guardado (tras construir las casas y los servicios).
	if not map.battle.is_empty():
		restored_houses = structures.restore_field(map.battle)
		craters.restore_field(map.battle)
		ground_marks.restore(map.battle.get("ground_marks", {}))
		terrain_ruts.restore(map.battle.get("ruts", {}))
		footprints.restore(str(map.battle.get("footprints", "")))
		rut_patches.restore(str(map.battle.get("rut_patches", "")))
		puddles.restore(map.battle.get("puddles", []))
		mud_splats.restore(map.battle.get("mud_splats", {}))
		vegetation.restore(map.battle.get("leaf_loss", {}))
		trenches.restore_field(map.battle.get("trenches", []))
		shelters.restore()
		trench_litter.restore(map.battle.get("trench_litter", []))
		roads.restore_field(map.battle.get("road_damage", []))
		field_props.restore_state(map.battle.get("field_props", []))
		tree_breaker.restore(map.battle.get("trees", {}))
		tree_breaker.check_ground(AABB(Vector3(-1e4, -1e3, -1e4), Vector3(2e4, 2e3, 2e4)), true)
		var mines_gone: Variant = map.battle.get("mines", {})
		minefields.restore_state(mines_gone if mines_gone is Dictionary else {})
	# JUG-175 (D386): las trincheras trazadas con la herramienta de caminos.
	for road in map.roads:
		if road.is_trench() and road.points.size() >= 2:
			_author_trenches.append({"line": TrenchBand.polyline(road.points), "ramp_start": Trench.RAMP, "ramp_end": Trench.RAMP,
				"join": true, "road_id": road.road_id, "width": road.trench_floor_width(), "depth": road.trench_depth,
				"style": road.trench_style, "braced": road.trench_braced})
	# JUG-175 (D384): las trincheras del creador, ya cavadas. Con un campo guardado que ya las tiene, vienen de
	# él (con su daño); un campo guardado antes de ponerlas no las tiene: se cavan igual.
	if not TrenchService.has_author_trenches(map.battle.get("trenches", [])):
		author_trenches = trenches.add_author_trenches(_author_trenches)
		_place_author_shelters()
	_author_trenches.clear()
	if with_vehicles:
		_spawn_vehicles()
	bmis = BMIS_HUD.instantiate()
	# Encima del HUD anterior y debajo del menú de las casas.
	$Presentation/HudLayer.add_child(bmis)
	$Presentation/HudLayer.move_child(bmis, hud.get_index() + 1)
	bmis.setup(self)
	if vehicle_force != null:
		bmis.add_vehicles(vehicle_force)
	game_menu.add_action("BackToEditorMenu", "Volver al creador de mapas (F12)", func() -> void:
		game_menu.close()
		back_to_editor())
	# Lo de probar (soldados, disparos, guardar el campo, tejados), junto en el panel «PRUEBAS».
	var tools := get_node("FieldToolsLayer/FieldTools") as FieldTools
	# JUG-297: abierto, tapa la brújula y no al revés.
	(tools.get_parent() as CanvasLayer).layer = 2
	tools.set_top_margin(42.0)
	bmis.set_tools(tools)
	# JUG-112: «◀ Editor», «Guardar el campo en el mapa» y «Borrar el campo» en una fila; el mensaje debajo.
	var row := HBoxContainer.new()
	row.name = "MapButtons"
	row.add_theme_constant_override("separation", 8)
	tools.add_extra(row)
	var back := Button.new()
	back.name = "BackToEditor"
	back.text = "◀ Editor"
	back.pressed.connect(back_to_editor)
	row.add_child(back)
	var save_field := Button.new()
	save_field.name = "SaveField"
	save_field.text = "Guardar el campo en el mapa"
	save_field.tooltip_text = "Guarda en el mapa los cráteres, las casas rotas y los escombros tal como están ahora"
	save_field.pressed.connect(func() -> void: _report_field(save_field_to_map()))
	row.add_child(save_field)
	var clear_field := Button.new()
	clear_field.name = "ClearField"
	clear_field.text = "Borrar el campo"
	clear_field.pressed.connect(func() -> void: _report_field(clear_saved_field()))
	row.add_child(clear_field)
	_roof_button = Button.new()
	_roof_button.name = "RoofToggle"
	_roof_button.toggle_mode = true
	_roof_button.tooltip_text = "Oculta o muestra los tejados de los edificios para ver adentro (tecla R)"
	_roof_button.toggled.connect(set_roofs_hidden)
	row.add_child(_roof_button)
	set_roofs_hidden(roofs_hidden)
	_field_label = Label.new()
	_field_label.name = "FieldStatus"
	_field_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_field_label.add_theme_constant_override("outline_size", 4)
	tools.add_extra(_field_label)
	if not map.battle.is_empty():
		_report_field("Campo guardado puesto: %d casas con daño" % restored_houses)
	if not structures.structures.is_empty():
		_structure_label = Label.new()
		_structure_label.name = "StructureStats"
		_structure_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_structure_label.add_theme_constant_override("outline_size", 4)
		tools.add_extra(_structure_label)


## JUG-217: el Bradley azul, su navegación y su conexión con la selección y las órdenes del jugador.
func _spawn_vehicles() -> void:
	vehicle_force = VehicleForce.new()
	vehicle_force.name = "Vehicles"
	$World.add_child(vehicle_force)
	vehicle_force.controlled_faction_id = controlled_faction_id
	vehicle_force.identities = identities
	vehicle_force.smoke = smoke
	vehicle_force.smoke_volumes = smoke_volumes
	vehicle_force.solids = solids
	vehicle_force.missiles.registry = registry
	vehicle_force.missiles.damage = damage
	vehicle_force.missiles.clock = clock
	vehicle_force.setup(explosions, map_rect(), func(x: float, z: float) -> float: return trenches.ground_height(map, Vector3(x, 0.0, z)),
		player_sound)
	vehicle_force.message.connect(hud.add_log)
	vehicle_force.tree_pusher.breaker = tree_breaker
	structures.passable_changed.connect(vehicle_force.invalidate_area)
	# JUG-266: huellas de las orugas.
	vehicle_force.track_marker = VehicleTrackMarker.new()
	vehicle_force.track_marker.name = "TrackMarker"
	vehicle_force.track_marker.marks = ground_marks
	vehicle_force.track_marker.ruts = terrain_ruts
	vehicle_force.track_marker.footprints = footprints
	vehicle_force.track_marker.patches = rut_patches
	vehicle_force.track_marker.trenches = trenches
	vehicle_force.track_marker.splats = mud_splats
	var vehicle_mud := VehicleMud.new()
	vehicle_mud.name = "VehicleMud"
	vehicle_mud.map = map
	vehicle_mud.material = vehicle_force.damage_effects.burnt_material()
	vehicle_force.track_marker.mud = vehicle_mud
	vehicle_force.add_child(vehicle_mud)
	vehicle_force.add_child(vehicle_force.track_marker)
	selection.vehicles = vehicle_force
	command_input.vehicles = vehicle_force
	# Lo que cambia la geometría invalida la navegación de vehículos de esa zona.
	craters.crater_made.connect(func(_id: String, center: Vector3, radius: float, depth: float) -> void:
		vehicle_force.invalidate_area(AABB(center - Vector3(radius, depth + 1.0, radius), Vector3(radius, depth + 1.0, radius) * 2.0)))
	structures.structure_changed.connect(func(structure: DestructibleStructure) -> void:
		vehicle_force.invalidate_area(AABB(structure.global_position - Vector3.ONE * STRUCTURE_NAV_REACH, Vector3.ONE * STRUCTURE_NAV_REACH * 2.0)))
	trenches.geometry_changed.connect(func(box: AABB) -> void: vehicle_force.invalidate_area(box))
	field_props.changed.connect(func(box: AABB) -> void: vehicle_force.invalidate_area(box))
	var spawn_point := map.on_ground(FALLBACK_SPAWN)
	var facing := Vector3.FORWARD
	for spawn in map.spawns:
		if spawn.faction_id == FACTION_ID:
			facing = spawn.facing()
			spawn_point = _behind_spawn(spawn, PLAYER_VEHICLE)
			break
	spawn_point = _vehicle_spot(spawn_point, PLAYER_VEHICLE)
	vehicle_force.cover = cover
	vehicle_force.care = care
	vehicle_force.dispatcher = dispatcher
	vehicle_force.soldiers = registry.soldiers
	var bradley := vehicle_force.spawn(PLAYER_VEHICLE, spawn_point, atan2(-facing.x, -facing.z), "A-VEH-1", FACTION_ID)
	_man_vehicle(bradley)
	_spawn_enemy_vehicle()
	hud.add_log("[VEH] Bradley A-VEH-1 del Bando A en (%.0f; %.0f): clic para seleccionarlo, clic derecho para moverlo, Alt + clic derecho para disparar" % [
		spawn_point.x, spawn_point.z])


## JUG-295: detrás de la salida de su bando; si el borde del mapa lo deja encima de su infantería, a un costado de ella.
func _behind_spawn(spawn: MapData.Spawn, definition: VehicleDefinition) -> Vector3:
	var at := Vector3(spawn.x, 0.0, spawn.z)
	var facing := spawn.facing()
	var spot := _inside_map(at - facing * VEHICLE_SPAWN_BEHIND, definition)
	if GroundMath.flat_distance(spot, at) < definition.hull_length * 0.5 + 3.0:
		var side := facing.cross(Vector3.UP) * ENEMY_VEHICLE_SPACING
		spot = spot + side if _inside_map(spot + side, definition).is_equal_approx(spot + side) else spot - side
	return spot


## JUG-295: lugar libre más cercano a `wanted` con el vehículo entero sobre el terreno (uno que asomaba del borde se caía
## del mapa).
func _vehicle_spot(wanted: Vector3, definition: VehicleDefinition) -> Vector3:
	var at := _inside_map(wanted, definition)
	var free := vehicle_force.navigation.nearest_free(at, VEHICLE_SPAWN_SEARCH)
	if free.is_finite():
		at = _inside_map(free, definition)
	at.y = trenches.ground_height(map, at)
	return at


func _inside_map(point: Vector3, definition: VehicleDefinition) -> Vector3:
	var half := map.size_m * 0.5 - definition.hull_length * 0.5 - VEHICLE_EDGE_MARGIN
	return Vector3(clampf(point.x, -half, half), point.y, clampf(point.z, -half, half))


## JUG-291: el BTR-82A del Bando B, detrás de su salida, con tripulación y siete infantes adentro.
func _spawn_enemy_vehicle() -> void:
	for spawn in map.spawns:
		if spawn.faction_id != HOSTILE_FACTION_ID:
			continue
		var facing := spawn.facing()
		var at := _vehicle_spot(_behind_spawn(spawn, ENEMY_VEHICLE), ENEMY_VEHICLE)
		# JUG-295: el BMP-2M, a un costado del BTR (el que entra en el mapa).
		var side := facing.cross(Vector3.UP) * ENEMY_VEHICLE_SPACING
		var beside := _vehicle_spot(at + side, ENEMY_IFV)
		if GroundMath.flat_distance(beside, at) < ENEMY_VEHICLE_SPACING * 0.6:
			beside = _vehicle_spot(at - side, ENEMY_IFV)
		var btr := vehicle_force.spawn(ENEMY_VEHICLE, at, atan2(-facing.x, -facing.z), "B-VEH-1", HOSTILE_FACTION_ID)
		_man_vehicle(btr, HOSTILE_FACTION_ID, ENEMY_VEHICLE.passenger_capacity)
		if beside.distance_to(at) > ENEMY_VEHICLE_SPACING * 0.6:
			var bmp := vehicle_force.spawn(ENEMY_IFV, beside, atan2(-facing.x, -facing.z), "B-VEH-2", HOSTILE_FACTION_ID)
			_man_vehicle(bmp, HOSTILE_FACTION_ID, ENEMY_IFV.passenger_capacity)
			hud.add_log("[VEH] BMP-2M B-VEH-2 del Bando B en (%.0f; %.0f)" % [beside.x, beside.z])
		hud.add_log("[VEH] BTR-82A B-VEH-1 del Bando B en (%.0f; %.0f)" % [at.x, at.z])
		return


## JUG-258: tripulación del vehículo (conductor, artillero y comandante): soldados del juego de su bando, en su propia
## escuadra, sentados adentro (los servicios los ignoran mientras van adentro; si evacúan, son infantería normal).
func _man_vehicle(v: TrackedVehicle, faction: String = FACTION_ID, passengers: int = 0) -> void:
	if v.crew == null:
		return
	var squad: Squad = null
	for role: String in VEHICLE_CREW_ROLES:
		var soldier := _create_soldier(faction, v.global_position, -v.global_transform.basis.z, false)
		squad = squads.move_to_squad(soldier, squad)
		v.crew.mount(soldier, role)
	# JUG-291: los que transporta, en su propia escuadra.
	squad = null
	for i in passengers:
		var soldier := _create_soldier(faction, v.global_position, -v.global_transform.basis.z, false)
		squad = squads.move_to_squad(soldier, squad)
		v.crew.mount(soldier, "passenger_%d" % i)
	_refresh_presentation()


func day_key() -> String:
	return map.map_id if map != null else super.day_key()


func set_controlled_faction(faction_id: String) -> void:
	super.set_controlled_faction(faction_id)
	if vehicle_force != null:
		vehicle_force.controlled_faction_id = faction_id


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and event is InputEventKey and (event as InputEventKey).keycode == KEY_F12 \
			and not (event as InputEventKey).shift_pressed:
		back_to_editor()
		return
	# JUG-117: T traza una trinchera. JUG-119: con soldados seleccionados y el cursor sobre una trinchera
	# sin terminar, esos soldados pasan a cavarla (o siguen la obra parada).
	if event.is_pressed() and not event.is_echo() and event is InputEventKey and (event as InputEventKey).keycode == KEY_T \
			and not trench_planner.active and not shelter_planner.active:
		var pointed := trenches.trench_at(_ground_under_mouse())
		var shelter_stub := shelters.stub_at(_ground_under_mouse())
		if shelter_stub != null:
			pointed = shelter_stub
		var ready_units := not selected_diggers().is_empty()
		if pointed != null and pointed.roofed and not shelters.is_finished(pointed) and ready_units:
			_build_shelter(pointed)
		elif pointed != null and not pointed.roofed and pointed.remaining_sections() > 0 and ready_units:
			_dig(pointed)
		elif pointed != null and (shelters.is_finished(pointed) or (not pointed.roofed and pointed.is_dug())):
			# JUG-320: sobre una trinchera hecha, qué hacerle.
			trench_menu.open_at(pointed, ready_units, shelters.needs_repair(pointed), get_viewport().get_mouse_position())
		else:
			_begin_tracing()
		get_viewport().set_input_as_handled()
		return
	# JUG-118/119: Supr sobre una trinchera: si tiene obra o algo planeado, la cancela (lo cavado se queda);
	# si no, la borra (el terreno vuelve a estar entero).
	if event.is_pressed() and not event.is_echo() and event is InputEventKey and (event as InputEventKey).keycode == KEY_DELETE \
			and not trench_planner.active:
		var trench := shelters.stub_at(_ground_under_mouse())
		if trench == null:
			trench = trenches.trench_at(_ground_under_mouse())
		if trench != null:
			hud.add_log(delete_trench(trench))
			get_viewport().set_input_as_handled()
			return
	# JUG-173: R oculta o muestra los tejados.
	if event.is_pressed() and not event.is_echo() and event is InputEventKey and (event as InputEventKey).keycode == KEY_R:
		set_roofs_hidden(not roofs_hidden)
		hud.add_log("Tejados: %s" % ("ocultos" if roofs_hidden else "visibles"))
		get_viewport().set_input_as_handled()
		return
	# JUG-120: U alterna la cámara lenta (una décima) para mirar las explosiones.
	# JUG-258: con un vehículo seleccionado, U es desembarcar o embarcar (CommandInput).
	if event.is_pressed() and not event.is_echo() and event is InputEventKey and (event as InputEventKey).keycode == KEY_U \
			and selection.selected_vehicles().is_empty():
		Engine.time_scale = 1.0 if Engine.time_scale < 1.0 else SLOW_MOTION
		hud.add_log("Cámara lenta: %s" % ("sí (×%.1f)" % SLOW_MOTION if Engine.time_scale < 1.0 else "no"))
		get_viewport().set_input_as_handled()
		return
	# JUG-136: J alterna la rejilla fina del humo (para comparar; borra el humo que haya).
	if event.is_pressed() and not event.is_echo() and event is InputEventKey and (event as InputEventKey).keycode == KEY_J 			and explosions.smoke != null:
		explosions.smoke.set_fine_grid(not SmokeFluid.fine_grid())
		hud.add_log("Humo con rejilla fina: %s" % ("sí (0,375 m)" if SmokeFluid.fine_grid() else "no (0,5 m)"))
		get_viewport().set_input_as_handled()
		return
	# F8-1: K muestra en colores lo cerca que está cada pieza de romperse.
	if event.is_pressed() and not event.is_echo() and event is InputEventKey and (event as InputEventKey).keycode == KEY_K 			and not structures.structures.is_empty():
		_stress_view = not _stress_view
		for structure in structures.structures:
			structure.set_stress_view(_stress_view)
		return
	super._unhandled_key_input(event)


## JUG-120: la cámara lenta no sigue en otra escena.
func _exit_tree() -> void:
	if nav_tiles != null:
		nav_tiles.free_regions()
	if _pair_tiles != null:
		_pair_tiles.free_regions()
	if _whole_nav != null:
		_whole_nav.finish_whole()
	super._exit_tree()
	Engine.time_scale = 1.0
	SmokeFluid.use_fine_grid(false)


## WB-3 / JUG-173: con los tejados ocultos (lo elige el jugador), en cada casa con soldados del jugador
## dentro se ve hasta la planta más baja en la que están (solo dibujado).
## JUG-273: algo construido cambió en `box`.
func _mark_splats(box: AABB) -> void:
	_splats_dirty = box if _splats_dirty.size == Vector3.ZERO else _splats_dirty.merge(box)


func _physics_process(_delta: float) -> void:
	if not is_ready_for_commands:
		return
	if _splats_dirty.size != Vector3.ZERO and Engine.get_physics_frames() % SPLATS_CHECK_FRAMES == 0:
		mud_splats.recheck(_splats_dirty)
		_splats_dirty = AABB()
	_update_navigation_rebake()
	minefields.check(units)
	if _structure_label != null:
		var alive := 0
		var total := 0
		for structure in structures.structures:
			alive += structure.graph.alive_count()
			total += structure.graph.element_count()
		_structure_label.text = "Casas: piezas en pie %d/%d · cayendo %d · escombros %d\npulverizadas %d · %.2f ms/pasada · K: cargas" % [
			alive, total, structures.active_debris(), structures.rubble_count(), structures.pulverized,
			structures.solver_usec / 1000.0 / maxf(structures.solver_passes, 1)]
	var view_changed := false
	for house in dispatcher.buildings:
		var lowest := -1
		for soldier in units:
			if not roofs_hidden:
				break
			if not is_instance_valid(soldier) or soldier.faction_id != controlled_faction_id:
				continue
			var room_id := house.room_at(soldier.global_position)
			if room_id != Building.OUTSIDE:
				var level := house.room(room_id).level
				lowest = level if lowest < 0 else mini(lowest, level)
		var state := (lowest + 1) * 2 + (1 if roofs_hidden else 0)
		if _inside_levels.get(house, -2) == state:
			continue
		_inside_levels[house] = state
		house.set_roof_hidden(roofs_hidden)
		house.set_view_level(lowest if lowest >= 0 else house.top_level())
		view_changed = true
	if view_changed:
		_update_cutaways()


## JUG-310: los cascotes de lo que no se dibuja tampoco se ven (quedaban en el aire al mirar una planta de abajo).
func _update_cutaways() -> void:
	var boxes: Array[Array] = []
	for house in dispatcher.buildings:
		var part := house.hidden_part()
		if part.has_volume():
			boxes.append([house.global_transform, part])
	structures.set_cutaways(boxes)


## JUG-174: la región principal y las de los campos minados.
func _navigation_region_rids() -> Array[RID]:
	var rids: Array[RID] = [navigation_region.get_rid()]
	if nav_tiles != null:
		rids.append_array(nav_tiles.region_rids())
	for field in minefields.fields:
		var region: NavigationRegion3D = field["region"]
		if region != null and is_instance_valid(region):
			rids.append(region.get_rid())
	return rids


## JUG-173: oculta o muestra los tejados de todos los edificios (lo decide el jugador en la partida).
func set_roofs_hidden(hidden: bool) -> void:
	roofs_hidden = hidden
	if _roof_button != null:
		_roof_button.text = "Tejados: %s (R)" % ("ocultos" if hidden else "visibles")
		_roof_button.set_pressed_no_signal(hidden)


## JUG-105: tras un cráter, vuelve a hornear la navegación (en un hilo; si ya está horneando,
## espera a que acabe y repite).
const NAV_GATHER_USEC: int = 1500
## JUG-330: el rehorneado de un mapa sin teselas, con la lectura también repartida (de golpe eran 13 ms en el laboratorio).
var _whole_nav: NavTiles


func _update_navigation_rebake() -> void:
	if _whole_nav != null:
		var mesh := _whole_nav.poll_whole()
		if mesh != null:
			navigation_region.navigation_mesh = mesh
			nav_rebakes += 1
			navigation_region.bake_finished.emit()
	if nav_tiles != null and nav_tiles.poll():
		# Lo mismo que avisa el horneado de una región entera (coberturas generadas y pruebas).
		navigation_region.bake_finished.emit()
		_bake_rest(nav_tiles)
	if _pair_tiles != null and _pair_tiles.poll():
		_bake_rest(_pair_tiles)
	if _nav_rebake_in < 0:
		return
	if _nav_rebake_in > 0:
		_nav_rebake_in -= 1
		# Volvió a cambiar algo: lo que se estaba leyendo ya no vale.
		if _whole_nav != null:
			_whole_nav.restart_gather()
		return
	if is_navigation_baking() or Engine.get_physics_frames() - _last_rebake_frame < NAV_REBAKE_MIN_GAP:
		return
	# JUG-330: la geometría se lee en varios pasos antes de lanzarlo.
	if nav_tiles != null:
		# JUG-184: solo las teselas que tocan lo que cambió (si no se sabe qué, todas).
		if not nav_tiles.has_dirty():
			nav_tiles.mark_all_dirty()
		if not nav_tiles.gather(NAV_GATHER_USEC):
			return
	else:
		if _whole_nav == null:
			_whole_nav = NavTiles.new()
			_whole_nav.setup_whole(terrain, navigation_region, navigation_region.navigation_mesh)
		if not _whole_nav.gather(NAV_GATHER_USEC):
			return
	_last_rebake_frame = Engine.get_physics_frames()
	_nav_rebake_in = -1
	if nav_tiles != null:
		nav_rebakes += 1
	var t0 := Time.get_ticks_usec()
	if nav_tiles != null:
		nav_tiles.start()
	else:
		_whole_nav.bake_whole()
	# Medida (perfilado): lo que tarda el hilo principal en lanzar el horneado (lee la geometría).
	last_bake_call_usec = Time.get_ticks_usec() - t0


## JUG-184: ¿hay un horneado de la navegación en curso (región entera o teselas)?
func is_navigation_baking() -> bool:
	return (_whole_nav != null and _whole_nav.is_whole_baking()) or navigation_region.is_baking() or (nav_tiles != null and nav_tiles.is_baking())


func uses_nav_tiles() -> bool:
	return map != null and map.size_m > NAV_SINGLE_BAKE_MAX


## JUG-184: malla de navegación con los ajustes del horneado del laboratorio (Lab._bake_navigation).
func _navigation_template(radius: float, cell_size: float, detail_error: float) -> NavigationMesh:
	var nav_mesh := NavigationMesh.new()
	nav_mesh.agent_radius = radius
	nav_mesh.cell_size = cell_size
	nav_mesh.agent_height = AGENT_HEIGHT
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.geometry_collision_mask = WORLD_LAYER_MASK | MapObjectBuilder.OBSTACLE_LAYER
	nav_mesh.edge_max_length = NAVIGATION_EDGE_MAX_LENGTH
	nav_mesh.detail_sample_max_error = detail_error
	return nav_mesh


## JUG-184: en mapas grandes, por teselas en los hilos de trabajo; espera como Lab._bake_navigation a que el
## mapa de navegación responda en la primera aparición.
func _bake_navigation() -> void:
	if not uses_nav_tiles():
		await super._bake_navigation()
		return
	var nav_map := navigation_region.get_navigation_map()
	var template := _navigation_template(navigation_agent_radius, navigation_cell_size, navigation_detail_max_error)
	NavigationServer3D.map_set_cell_size(nav_map, template.cell_size)
	# La región del nodo queda vacía (sigue en el mapa: la usan las señales y las pruebas).
	navigation_region.navigation_mesh = NavigationMesh.new()
	nav_tiles = NavTiles.new()
	nav_tiles.setup(map, terrain, navigation_region, template, nav_map)
	_mark_near_spawns(nav_tiles)
	nav_tiles.start(true)
	while not nav_tiles.poll():
		await get_tree().physics_frame
	var probe: Vector3 = _spawn_plan()[0]["position"]
	for frame in NAVIGATION_READY_TIMEOUT_FRAMES:
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(nav_map) == 0:
			continue
		var regions := NavigationServer3D.map_get_regions(nav_map)
		var expected := _navigation_region_rids()
		if regions.size() != expected.size() or not expected.all(func(rid: RID) -> bool: return regions.has(rid)):
			continue
		if GroundMath.flat_distance(NavigationServer3D.map_get_closest_point(nav_map, probe), probe) < navigation_probe_tolerance:
			_bake_rest(nav_tiles)
			return
	_bake_rest(nav_tiles)
	push_error("La navegación por teselas no respondió tras %d frames de física." % NAVIGATION_READY_TIMEOUT_FRAMES)


## JUG-184: la de pareja (D103), también por teselas en mapas grandes (no se vuelve a hornear, como antes).
func _bake_pair_navigation() -> void:
	if not uses_nav_tiles():
		await super._bake_pair_navigation()
		return
	var template := _navigation_template(PAIR_AGENT_RADIUS, 0.25, 1.0)
	pair_map = NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(pair_map, template.cell_size)
	NavigationServer3D.map_set_active(pair_map, true)
	_pair_tiles = NavTiles.new()
	_pair_tiles.setup(map, terrain, navigation_region, template, pair_map)
	_mark_near_spawns(_pair_tiles)
	_pair_tiles.start(true)
	while not _pair_tiles.poll():
		await get_tree().physics_frame
	_bake_rest(_pair_tiles)
	var probe: Vector3 = _spawn_plan()[0]["position"]
	var owned := _pair_tiles.region_rids()
	for frame in NAVIGATION_READY_TIMEOUT_FRAMES:
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(pair_map) == 0:
			continue
		if owned.has(NavigationServer3D.map_get_closest_point_owner(pair_map, probe)):
			return
	push_error("La navegación de pareja por teselas no respondió tras %d frames de física." % NAVIGATION_READY_TIMEOUT_FRAMES)


## JUG-184: marca las teselas cercanas a las apariciones (lo primero que se hornea).
func _mark_near_spawns(tiles: NavTiles) -> void:
	var reach := Vector3(NAV_FIRST_REACH, 0.0, NAV_FIRST_REACH)
	for entry in _spawn_plan():
		var point: Vector3 = entry["position"]
		tiles.mark_dirty(AABB(point - reach, reach * 2.0))


## JUG-184: lo que falta del horneado inicial, en segundo plano (si no hay ya un horneado en curso).
func _bake_rest(tiles: NavTiles) -> void:
	if tiles.is_baking() or tiles.is_complete():
		return
	tiles.mark_missing()
	tiles.start(false)


## JUG-105: mapa del «Laboratorio de cráteres» del menú: 128 m con pasto, una loma, dos casas, el
## escuadrón azul al sur (los rojos se añaden con «+ Rojo»). Se prueba con F6 (granada) y F7 (mortero o
## artillería; Mayús+F7 cambia) en el cursor.
static func crater_lab_map() -> MapData:
	var map := MapData.create(128, "laboratorio_crateres")
	map.display_name = "Laboratorio de cráteres"
	map.grass_density.resize(map.side() * map.side())
	map.grass_density.fill(120)
	for iz in map.side():
		for ix in map.side():
			var point := map.vertex_position(ix, iz)
			var distance := Vector2(point.x - 25.0, point.z + 5.0).length()
			if distance < 18.0:
				map.set_height(ix, iz, 2.5 * (0.5 + 0.5 * cos(PI * distance / 18.0)))
	map.add_spawn("A", Vector3(0, 0, 30), 180.0, 4)
	for spec: Array in [[Vector3(-22, 0, 0), 2], [Vector3(-22, 0, -22), 5]]:
		var house := map.add_object(MapObjectCatalog.HOUSE_ID, spec[0], 0.0, {"seed": spec[1]})
		house.y = MapObjectBuilder.auto_base_height(map, house)
	return map


## JUG-120 (D314): mapa del «Laboratorio de explosiones» del menú: 128 m llanos con pasto, una casa al
## norte (para explosiones dentro y junto a paredes) y campo abierto. F7 en el cursor (Mayús+F7: cuál;
## empieza en el 155 mm), U: cámara lenta, J: rejilla fina del humo (JUG-136).
## `painted` (JUG-136): con suelos distintos (false: todo liso, como antes; para medir igual que antes).
static func explosion_lab_map(painted: bool = true) -> MapData:
	var map := MapData.create(128, "laboratorio_explosiones")
	map.display_name = "Laboratorio de explosiones"
	map.grass_density.resize(map.side() * map.side())
	map.grass_density.fill(110)
	if painted:
		_paint_explosion_lab_ground(map)
	map.add_spawn("A", Vector3(-20, 0, 30), 180.0, 4)
	var house := map.add_object(MapObjectCatalog.HOUSE_ID, Vector3(0, 0, -14), 0.0, {"seed": 11})
	house.y = MapObjectBuilder.auto_base_height(map, house)
	return map


## JUG-136 (D330): suelos distintos para ver el color del polvo: pasto (lo de siempre, donde apuntan las
## capturas), una franja de asfalto y escombro de hormigón al sur (z 22–28), barro al oeste y tierra con
## cascotes junto a la casa. Sin pasto encima del asfalto, el barro ni la tierra.
static func _paint_explosion_lab_ground(map: MapData) -> void:
	var layers: Array[int] = [map.ground_layer_index("grass_ground"), map.ground_layer_index("concrete_debris"),
		map.ground_layer_index("brown_mud"), map.ground_layer_index("rubble")]
	if layers.has(-1):
		return
	for iz in map.side():
		for ix in map.side():
			var p := map.vertex_position(ix, iz)
			var road := 1.0 - smoothstep(2.5, 3.5, absf(p.z - 25.0))
			var mud := 1.0 - smoothstep(6.0, 8.0, Vector2(p.x + 30.0, p.z - 4.0).length())
			var dirt := 1.0 - smoothstep(5.0, 7.0, Vector2(p.x + 22.0, p.z + 12.0).length())
			var grass := maxf(1.0 - road - mud - dirt, 0.0)
			var weights: Array[float] = [grass, road, mud, dirt]
			var total := grass + road + mud + dirt
			var index := map.index_of(ix, iz)
			var word := 0
			var left := MapData.FULL_WEIGHT
			for k in 4:
				var byte := left if k == 3 else mini(roundi(weights[k] / total * MapData.FULL_WEIGHT), left)
				left -= byte
				word |= byte << (8 * layers[k])
			map.set_ground_word(index, word)
			map.grass_density[index] = roundi(110.0 * grass)


## F8-1 (D296): mapa del «Laboratorio de destrucción» del menú: 128 m llanos con pasto y el
## escuadrón azul; las casas destructibles van en `pending_structures` (destruction_lab_houses()).
static func destruction_lab_map() -> MapData:
	var map := MapData.create(128, "laboratorio_destruccion")
	map.display_name = "Laboratorio de destrucción"
	map.grass_density.resize(map.side() * map.side())
	map.grass_density.fill(90)
	map.add_spawn("A", Vector3(0, 0, 34), 180.0, 4)
	# JUG-108: detrás, tres casas comunes del juego (se rompen igual que cualquier casa del mapa): de dos
	# plantas, de una con veranda y una dañada.
	for spec: Array in [[Vector3(-22, 0, -26), {"seed": 4, "floors": 2}], [Vector3(0, 0, -26), {"seed": 11}],
			[Vector3(22, 0, -26), {"seed": 7, "damage": "damaged"}]]:
		var house := map.add_object(MapObjectCatalog.HOUSE_ID, spec[0], 0.0, spec[1])
		house.y = MapObjectBuilder.auto_base_height(map, house)
	return map


## Casas del laboratorio de destrucción: tres de dos y tres plantas, separadas.
static func destruction_lab_houses() -> Array[Dictionary]:
	return [
		{"seed": 18, "position": Vector3(-20, 0, 0), "yaw": 0.0},
		{"seed": 6, "position": Vector3(4, 0, -4), "yaw": 0.0},
		{"seed": 9, "position": Vector3(28, 0, 2), "yaw": 15.0},
	]


## JUG-117/119: trinchera trazada: queda planeada (banda en el suelo); la cava uno de los seleccionados y los
## demás montan guardia (D313).
func _on_trench_planned(line: PackedVector3Array) -> void:
	var trench := trenches.add_trench(line, trench_planner.style)
	if trench == null:
		return
	trenches.mark_dirty(trench)
	if selected_diggers().is_empty():
		hud.add_log("[TRINCHERA] %s de %.1f m planeada: selecciona soldados y pulsa T sobre ella para que la caven" % [trench.trench_id, trench.length])
		return
	_dig(trench)


## Soldados del jugador seleccionados que pueden cavar.
func selected_diggers() -> Array[Soldier]:
	var out: Array[Soldier] = []
	for soldier in player_units:
		if is_instance_valid(soldier) and soldier.is_selected() and soldier.is_capable() and not soldier.surrendered:
			out.append(soldier)
	return out


func _dig(trench: Trench) -> void:
	var job := digging.assign(trench, selected_diggers())
	hud.add_log("[TRINCHERA] %s de %.1f m: la cava %s (%.0f s de obra, %d %% hecho); %d de guardia en la cobertura" % [
		trench.trench_id, trench.length, job["digger"], TrenchDigging.job_seconds(trench.length, trench.style),
		roundi(trench.done_fraction() * 100.0), (job["guards"] as Array).size()])


func _begin_tracing() -> void:
	trench_planner.begin()
	hud.add_log("Trinchera: clic para fijar puntos, clic derecho o Intro para acabar, Tab cambia entre a mano y con excavadora, Esc para cancelar")


# --- JUG-320: refugios y refuerzo ----------------------------------------------------------------------

func _start_shelters(splinters: SplinterField) -> void:
	shelters.name = "TrenchShelters"
	$Services.add_child(shelters)
	shelters.structures = structures
	shelters.splinters = splinters
	shelters.setup(trenches, map, $World, navigation_region, explosions, craters)
	digging.shelters = shelters
	perception.screens.append(shelters.blocks_sight)
	shelters.opened.connect(func(shelter: TrenchShelter) -> void:
		dispatcher.buildings.append(shelter)
		_houses.append(shelter))
	shelters.collapsed.connect(func(shelter: TrenchShelter) -> void:
		digging.cancel(shelter.stub)
		dispatcher.buildings.erase(shelter)
		_houses.erase(shelter)
		_inside_levels.erase(shelter)
		if TrenchShelters.integrity_of(shelter.stub) <= 0.0:
			hud.add_log("[REFUGIO] se hunde el refugio %s" % shelter.stub.trench_id))
	shelters.changed.connect(func(box: AABB) -> void:
		solids.invalidate(box)
		if nav_tiles != null:
			nav_tiles.mark_dirty(box.grow(1.0))
		if vehicle_force != null:
			vehicle_force.invalidate_area(box)
		if _nav_rebake_in < 0:
			_nav_rebake_in = NAV_REBAKE_FRAMES)
	# Los que no entraron toman posiciones en la trinchera, junto a la puerta.
	dispatcher.overflowed.connect(_seat_outside)
	trenches.brace_broken.connect(func(trench: Trench, k: int, left: bool) -> void:
		var s := trench.section_distance(k)
		var inward := Vector3.UP.cross(trench.direction_at(s)) * (-1.0 if left else 1.0)
		var at := map.on_ground(trench.point_at(s) - inward * trench.half_top() * 0.9)
		for n in 5:
			splinters.add(Transform3D(Basis.from_euler(Vector3(randf() * 3.0, randf() * 3.0, randf())), at + Vector3.DOWN * randf() * trench.depth),
				Vector3(randf_range(0.2, 0.55), 0.03, 0.1), inward * randf_range(1.0, 4.0) + Vector3.UP * randf_range(0.5, 3.0), TrenchRevetment.WOOD[n % 4]))


func _seat_outside(command: Command, actor_ids: Array[String], building: Building) -> void:
	hud.add_log("[REFUGIO] caben %d: %d %s afuera, en la trinchera" % [building.capacity, actor_ids.size(), "queda" if actor_ids.size() == 1 else "quedan"])
	var portal := building.portal(building.portal_ids()[0])
	# Pasando la puerta, del lado contrario al que vienen: en la trinchera, angosta, taparían a los que faltan entrar.
	var from := 0.0
	for entity_id in actor_ids:
		from += building.to_local(registry.get_entity(entity_id).global_position).dot(portal.along())
	var point := building.to_global(portal.center - portal.normal * 1.0 - portal.along() * 3.0 * (1.0 if from >= 0.0 else -1.0))
	var post := dispatcher.create_command(Command.Kind.OCCUPY_COVER_LINE, command.issuer_id, command.faction_id, actor_ids, point)
	var result := dispatcher.submit(post)
	if result.rejected_actor_ids.is_empty():
		return
	var rest := dispatcher.create_command(Command.Kind.MOVE, command.issuer_id, command.faction_id, result.rejected_actor_ids.duplicate(), point)
	dispatcher.submit(rest)


func _on_trench_action(action: TrenchMenu.Action, trench: Trench, kind_id: String = "") -> void:
	if not trenches.trenches.has(trench):
		return
	match action:
		TrenchMenu.Action.BRACE:
			brace_trench(trench)
		TrenchMenu.Action.SHELTER:
			shelter_planner.begin(kind_id)
			hud.add_log("Refugio: muévelo a lo largo de una trinchera y haz clic para ponerlo; clic derecho cancela")
		TrenchMenu.Action.NEW_TRENCH:
			_begin_tracing()
		TrenchMenu.Action.REPAIR:
			_build_shelter(trench)
		TrenchMenu.Action.REMOVE:
			hud.add_log(delete_trench(trench))


## Uno de los seleccionados pone tablas y troncos en `trench`; los demás montan guardia.
func brace_trench(trench: Trench) -> void:
	var sections := trench.sections_to_brace()
	var job := digging.assign(trench, selected_diggers(), TrenchDigging.Job.BRACE)
	hud.add_log("[TRINCHERA] %s: %s la refuerza con tablas y troncos (%.0f m, %.0f s de obra)" % [
		trench.trench_id, job["digger"], sections * Trench.SECTION, TrenchDigging.brace_seconds(sections)])


func _on_shelter_planned(plan: Dictionary) -> void:
	var stub := shelters.place(plan)
	if stub == null:
		return
	if selected_diggers().is_empty():
		hud.add_log("[REFUGIO] %s marcado: selecciona soldados y pulsa T sobre él para que lo hagan" % stub.trench_id)
		return
	_build_shelter(stub)


func _build_shelter(stub: Trench) -> void:
	var repair := shelters.is_finished(stub)
	var kind := ShelterKind.of(stub)
	var job := digging.assign(stub, selected_diggers(), TrenchDigging.Job.SHELTER)
	hud.add_log("[REFUGIO] %s: lo %s %s (%.0f s de obra)" % [stub.trench_id, "repara" if repair else "hace", job["digger"],
		kind.repair_seconds if repair else kind.dig_seconds + kind.build_seconds])


## Los refugios puestos en el creador de mapas: cada uno, en la trinchera más cercana.
func _place_author_shelters() -> void:
	for item in map.objects:
		var known := MapObjectCatalog.get_definition(item.definition_id)
		if known == null or known.kind != "shelter":
			continue
		var plan := shelters.plan_at(Vector3(item.x, 0.0, item.z), ShelterKind.by_object(item.definition_id).id)
		if shelters.place_built(plan, true) == null:
			push_warning("Mapa %s: el refugio %s no se puede poner: %s" % [map.map_id, item.object_id, plan["reason"]])
			hud.add_log("[REFUGIO] %s no se puede poner: %s" % [item.object_id, plan["reason"]])


## Supr sobre `trench`: con obra o algo planeado, la cancela (lo cavado se queda); si no, la borra.
## Devuelve el mensaje.
func delete_trench(trench: Trench) -> String:
	var has_plan := false
	for k in trench.section_count():
		has_plan = has_plan or trench.is_section_planned(k)
	if trench.roofed:
		digging.cancel(trench)
		shelters.remove(trench)
		_lift_buried(trench)
		return "[REFUGIO] %s quitado" % trench.trench_id
	if has_plan or not digging.workers_of(trench).is_empty():
		digging.cancel(trench)
		if trenches.cancel_planned(trench):
			return "[TRINCHERA] %s: obra cancelada; queda lo cavado (Supr otra vez para borrarla)" % trench.trench_id
		return "[TRINCHERA] %s: obra cancelada (no había nada cavado)" % trench.trench_id
	# JUG-321: con sus refugios: sin ella quedarían enterrados.
	for stub: Trench in trenches.trenches.duplicate():
		if stub.roofed and GroundMath.flat_distance(trench.point_at(TrenchDigging._along(trench, stub.points[0])), stub.points[0]) < 0.3:
			digging.cancel(stub)
			shelters.remove(stub)
			_lift_buried(stub)
	trenches.remove_trench(trench)
	_lift_buried(trench)
	return "[TRINCHERA] %s borrada" % trench.trench_id


## JUG-321 (D635): los que estaban en el hueco de `trench`, ya quitada, suben al terreno que volvió (o al fondo de otra
## trinchera, si allí sigue habiendo una).
func _lift_buried(trench: Trench) -> void:
	for soldier in registry.soldiers():
		var at := soldier.global_position
		var s := TrenchDigging._along(trench, at)
		if soldier.is_aboard() or GroundMath.flat_distance(trench.point_at(s), at) > trench.half_top() + 0.3:
			continue
		var ground := map.height_at(at)
		var hollow := TrenchShape.height_at(map, trenches.trenches, Vector2(at.x, at.z))
		if at.y < (ground if is_nan(hollow) else hollow) - 0.1:
			soldier.global_position.y = (ground if is_nan(hollow) else hollow) + 0.05


## JUG-112 (D303): guarda en el mapa el campo de ahora (el terreno con sus cráteres pasa a ser el del
## mapa) y lo escribe en su archivo. Devuelve el mensaje para el jugador.
func save_field_to_map() -> String:
	var field := structures.capture_field()
	field.merge(craters.capture_field())
	field["ground_marks"] = ground_marks.capture()
	terrain_ruts.flush()
	field["ruts"] = terrain_ruts.capture()
	field["footprints"] = footprints.capture()
	field["rut_patches"] = rut_patches.capture()
	field["puddles"] = puddles.capture()
	field["mud_splats"] = mud_splats.capture()
	field["leaf_loss"] = vegetation.capture()
	field["trees"] = tree_breaker.capture()
	field["trenches"] = trenches.capture_field()
	field["trench_litter"] = trench_litter.capture()
	field["road_damage"] = roads.capture_field()
	# JUG-173: vallas, portones, cajas, pozos y árboles rotos o despedidos.
	field["field_props"] = field_props.capture_state()
	# JUG-174: minas que estallaron o se destruyeron.
	field["mines"] = minefields.capture_state()
	field["undo"] = craters.terrain_undo(map.battle.get("undo", {}))
	map.battle = field
	craters.accept_as_base()
	var error := map.save(map_path) if not map_path.is_empty() else map.save()
	var houses := 0
	for key: String in (field["houses"] as Dictionary):
		var entry: Dictionary = field["houses"][key]
		if not (entry["dead"] as Array).is_empty() or not (entry["holes"] as Dictionary).is_empty():
			houses += 1
	var text := "Campo guardado: %d casas dañadas, %d escombros, %d cráteres, %d trincheras" % [houses, (field["rubble"] as Array).size(),
		(field["scorch"] as Array).size(), (field["trenches"] as Array).size()]
	return text if error == OK else "No se pudo guardar el mapa (%s)" % error_string(error)


## JUG-112: quita el campo guardado del mapa: el terreno vuelve a como estaba antes de los cráteres
## guardados (solo donde los hubo) y las casas, enteras, al volver a probarlo.
func clear_saved_field() -> String:
	craters.undo_terrain(map.battle.get("undo", {}))
	map.battle = {}
	ground_marks.clear()
	footprints.clear()
	rut_patches.clear()
	puddles.clear()
	mud_splats.clear()
	vegetation.restore({})
	terrain_ruts.setup(terrain, map)
	# JUG-118: las trincheras se quitan también de la partida en curso.
	shelters.clear_all()
	trenches.clear_all()
	var error := map.save(map_path) if not map_path.is_empty() else map.save()
	return "Campo borrado del mapa (vuelve a estar como antes al volver a probarlo)" if error == OK \
		else "No se pudo guardar el mapa (%s)" % error_string(error)


## Punto del suelo bajo el ratón (INF si no hay).
func _ground_under_mouse() -> Vector3:
	var camera := tactical_camera.camera
	var screen := get_viewport().get_mouse_position()
	var from := camera.project_ray_origin(screen)
	var query := PhysicsRayQueryParameters3D.create(from, from + camera.project_ray_normal(screen) * TEST_RAY_LENGTH, WORLD_LAYER_MASK)
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	return hit["position"] if not hit.is_empty() else Vector3.INF


func _report_field(text: String) -> void:
	if _field_label != null:
		_field_label.text = text
	hud.add_log("[MAPA] " + text)


func back_to_editor() -> void:
	# JUG-105: los cráteres son de la partida, no del mapa que se edita.
	craters.restore_map()
	MapEditor.pending_map = map
	get_tree().change_scene_to_file(EDITOR_SCENE)


func _shafts_ground(point: Vector3) -> float:
	return map.on_ground(point).y if map != null else 0.0
