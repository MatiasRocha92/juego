class_name StructureService
extends Node

## F8-1 (D296, doc 17 §3.1 y §3.3): destrucción de edificios.
## - Escucha ExplosionService.exploded y pasa cada explosión (con su carga, ExplosiveDefinition.charge_kg)
##   a los edificios destructibles cercanos.
## - Hace avanzar el solucionador de cargas de los edificios con cambios, una pasada por paso de física:
##   el derrumbe en cadena se ve avanzar.
## - Escombros: cada elemento que cae es un cuerpo rígido (Jolt) con su caja; los destruidos por la
##   explosión se parten en trozos más pequeños que salen despedidos. Cuando un trozo se queda quieto
##   SETTLE_SECONDS pasa a escombro estático (tapa balas, bloquea y entra en el horneado de la
##   navegación). Como mucho MAX_ACTIVE_DEBRIS cuerpos rígidos a la vez: lo que pase de ahí se pulveriza
##   (no deja cuerpo). Como mucho MAX_RUBBLE escombros estáticos: se quitan los más viejos.
## - `navigation_dirty` cuando cambia la geometría (quien hornea la navegación la agrupa).
## F8-2 (JUG-107): las explosiones arrancan celdas. Cada celda arrancada lanza fragmentos pequeños
## (FragmentField: suben y caen más lejos cuanto más de lleno pega la explosión y más chicos son, y se
## quedan en el suelo), algún trozo mediano con física y polvo del color del material.
## Las granadas no rompen edificios (ExplosiveDefinition.breaks_structures); sí los objetos con grafo
## (JUG-173: `DestructibleStructure.grenade_damage`).
## JUG-109 (D299, rendimiento):
## - Los trozos pequeños (de una pieza rota o arrancados) van en DEBRIS_LAYER y no chocan entre ellos,
##   solo con el mundo y el escombro pequeño quieto: Jolt no resuelve montones de contactos de golpe.
##   Las piezas grandes que caen enteras siguen en la capa del mundo y chocan con todo.
## - El escombro quieto se dibuja en un solo MultiMesh (RubbleField); su colisión, en un StaticBody3D
##   sin malla. El pequeño (lado mayor < SMALL_RUBBLE) va en SMALL_RUBBLE_LAYER: no tapa balas ni entra
##   en la navegación (no pide volver a hornearla).
## - Una sola malla de caja compartida para los trozos; materiales y polvo reutilizados; un polvo por
##   color en cada explosión; como mucho MAX_CHUNKS_PER_BLAST trozos por explosión.
## - Muebles, escaleras, escalones y puertas (HouseProps): `launch_static` (sale despedido o cae con
##   física) y `shatter` (se rompe en trozos y astillas).
## JUG-110: nada se queda en el aire. Cada vez que algo desaparece (piezas rotas o caídas, celdas
## arrancadas, muebles y puertas que salen, escombros que vuelven a caer o se retiran), su zona entra en
## `disturb`: al paso siguiente los cascotes posados ahí vuelven a volar y cada escombro quieto de la zona
## mira si algo lo sostiene (su forma un poco más abajo toca algo quieto que no sea él); si no, vuelve a
## ser un cuerpo rígido y cae. Lo que aún se mueve (cuerpos rígidos) no cuenta como apoyo.
## Pendiente (F8-3, F8-4): daño de los escombros al caer, coberturas y portales nuevos.

signal navigation_dirty
## JUG-280: en `box` un escombro dejó de tapar el paso.
signal passable_changed(box: AABB)
signal structure_changed(structure: DestructibleStructure)
## F8-4 (JUG-116, D308): una brecha por la que cabe una persona pasó a ser un portal del edificio.
signal breach_opened(structure: DestructibleStructure, portal_id: String)

const MAX_ACTIVE_DEBRIS: int = 120
const MAX_RUBBLE: int = 1500
const SETTLE_SECONDS: float = 1.2
## JUG-312: cuántos se dan por posados como mucho por paso, y cada cuánto se vuelve a mirar uno quieto que no está en equilibrio.
const SETTLES_PER_STEP: int = 6
const RETRY_SECONDS: float = 0.3
const SETTLE_SPEED: float = 0.2
## JUG-278 (D540): marca del cuerpo de un árbol con el tronco entero. Su caja es más alta y recta que el tronco que se ve: una rama
## apoyada en ella parecería flotar. Las ramas y troncos caídos no la chocan ni se apoyan en ella.
## JUG-279 (D541): chocan, en cambio, con el tronco que se ve (TreeBreaker._build_solids), que solo existe en esta capa. No
## cuenta como apoyo: lo que quede enganchado arriba, sin tocar el suelo ni otra cosa, deja de chocarlo y termina de caer.
const TREE_TRUNK_LAYER: int = 1 << 10
const STANDING_TREE: StringName = &"standing_tree"
const TREE_NEAR: float = 30.0
const GROUND_TOUCH: float = 0.12
## Un tronco casi vertical no se da por quieto: se empuja para que se acueste.
const UPRIGHT: float = 0.75
## JUG-311: una hoja de puerta, un marco o una plancha así de fina y así de alta que quedó parada se empuja hasta que caiga, como mucho
## BOARD_PUSHES veces (después está recostada contra algo).
const BOARD_THICKNESS: float = 0.35
const BOARD_HEIGHT: float = 1.2
const BOARD_PUSHES: int = 4
const LAST_CHECKS_PER_STEP: int = 8
const SUPPORT_CHECKS_PER_STEP: int = 10
## JUG-311: marco de puerta de HouseTrims y sus tablas.
const CASING: String = "door_casing"
const CASING_BOARD: float = 0.1
const CASING_COLOR := Color(0.86, 0.85, 0.81)
const TOPPLE_SPIN: float = 0.7
## Un trozo que sigue moviéndose a los MAX_FALL_SECONDS se fija donde esté (no rueda para siempre).
const MAX_FALL_SECONDS: float = 10.0
const CHUNK_IMPULSE: float = 6.0
## Fragmentos pequeños por celda arrancada (como mucho MAX_FRAGMENTS_PER_BLAST por explosión).
const FRAGMENTS_PER_CELL: int = 4
## JUG-333: el montículo recibe las celdas rotas de a tantas.
const POUR_EVERY: int = 4
const MAX_FRAGMENTS_PER_BLAST: int = 600
const FRAGMENT_SIZE: Vector2 = Vector2(0.04, 0.2)
## Velocidad de un fragmento de FRAGMENT_REFERENCE m con la explosión justo en blast_z (m/s); crece con
## lo de lleno que pega (blast_z / Z, hasta MAX_DIRECTNESS) y es mayor cuanto más chico es.
const FRAGMENT_SPEED: float = 4.5
const FRAGMENT_REFERENCE: float = 0.08
const MAX_DIRECTNESS: float = 3.0
const MAX_FRAGMENT_SPEED: float = 32.0
## JUG-108: parte de los fragmentos que sale hacia el lado de la explosión (el resto, hacia dentro).
const OUTWARD_SHARE: float = 0.6
## Trozos medianos (cuerpos rígidos del tamaño de una celda) por cada CELLS_PER_CHUNK celdas arrancadas.
const CELLS_PER_CHUNK: int = 6
const MAX_CHUNKS_PER_ELEMENT: int = 3
const MAX_CHUNKS_PER_BLAST: int = 24
## Cuerpos rígidos nuevos por paso de física como mucho (el resto espera su turno: Jolt no recibe cien de golpe).
const MAX_NEW_BODIES_PER_STEP: int = 12
## Lado máximo de un trozo de lo que queda de un elemento roto entero.
const MAX_CHUNK_SIDE: float = 0.8
## Masa de un cuerpo rígido (kg): las cajas pesan mucho; se limita para que Jolt se porte bien.
const MAX_BODY_MASS: float = 800.0
## F8-3 (JUG-114, D306): el escombro que cae hiere. Daño = (cantidad de movimiento − CRUSH_MIN_MOMENTUM) ×
## CRUSH_DAMAGE_PER_MOMENTUM, hasta CRUSH_MAX_DAMAGE (masa en kg × velocidad en m/s). Un ladrillo suelto
## (2 kg a 6 m/s) no hace nada; un trozo de pared de 50 kg a 4 m/s, unos 70 (abatido si estaba sano); un
## paño de pared o de techo encima, la muerte. Cada cuerpo hiere una vez a cada soldado.
const CRUSH_MIN_MOMENTUM: float = 30.0
const CRUSH_DAMAGE_PER_MOMENTUM: float = 0.4
const CRUSH_MAX_DAMAGE: float = 400.0
## Más despacio que esto (m/s) un cuerpo no hiere (se apoya, no golpea).
const CRUSH_MIN_SPEED: float = 1.5
const CRUSH_DAMAGE_TYPE: String = "crush"
const SOLDIER_LAYER: int = 2
## Densidad de los cascotes para su masa (kg/m³).
const FRAGMENT_DENSITY: float = 1800.0
## Más liviano que esto (kg/m³), un objeto roto se dibuja en tablas.
const WOOD_DENSITY: float = 900.0
## F8-4: los portales de las brechas se llaman así (más un número).
const BREACH_PREFIX: String = "BREACH"
## Un escombro estático así de alto (m) y con una cara así de ancha da cobertura.
const RUBBLE_COVER_HEIGHT: float = 0.5
const RUBBLE_COVER_WIDTH: float = 0.7
## Hasta dónde llega una explosión a los edificios (m, más allá de la caja del edificio).
const BLAST_REACH: float = 12.0
## JUG-109: capas de los trozos en movimiento y del escombro pequeño quieto.
const WORLD_LAYER: int = 1
const DEBRIS_LAYER: int = 16
const SMALL_RUBBLE_LAYER: int = 32
## La de TrackedVehicle.VEHICLE_LAYER.
const VEHICLE_LAYER: int = 1 << 7
## Escombro con el lado mayor por debajo de esto: pequeño (ni balas ni navegación).
const SMALL_RUBBLE: float = 0.55

## JUG-309: se derrumbó el techo de una bodega: su edificio ya no es un sitio al que entrar.
signal vault_collapsed(building: Building)
## JUG-309: la tierra que cubre una bodega cambió (caja en el mundo).
signal earth_moved(box: AABB)

var structures: Array[DestructibleStructure] = []
## Raíz de los escombros (bajo la región de navegación, para que el horneado los lea).
var debris_root: Node3D
## JUG-123 (D317): si está puesto, el polvo de lo que se rompe va al humo volumétrico (punto, color,
## celdas rotas) en vez de a partículas planas.
var dust_sink: Callable
var _dirty: Dictionary = {}
var _debris: Array[RigidBody3D] = []
var _rest_time: Dictionary = {}
var _age: Dictionary = {}
var _rubble: Array[StaticBody3D] = []
var _bounds_cache: Dictionary = {}
var _dust_materials: Dictionary = {}
var _dust_draw: QuadMesh
var _rubble_serial: int = 0
var _pending_dust: Dictionary = {}
var _wake_boxes: Array[AABB] = []
## JUG-311: zona tocada desde la última vez que todo quedó quieto, y los escombros que faltan mirar otra vez.
var _touched := AABB()
## JUG-312: peso, equilibrio y quiebre de los escombros.
var physics := DebrisPhysics.new(self)
var _last_check: Array = []
## JUG-333 (D647): montículos de escombro.
var piles := RubblePiles.new(self)
## Donde había un escombro que volvió a caer: sus cascotes se miran otra vez cuando ya no se mueve (mientras tanto, él mismo los tapa).
var _revived_boxes: Array[AABB] = []
## JUG-311: edificios que esperan el cálculo del apoyo, lo que había en pie en el último y el que está en marcha.
var _support_pending: Dictionary = {}
var _support_seen: Dictionary = {}
var _support_task: int = -1
var _support_job: Dictionary = {}
## JUG-110: zonas donde algo desapareció (los escombros quietos de dentro miran si siguen apoyados).
var _support_boxes: Array[AABB] = []
## JUG-312: escombros de esas zonas que esperan su comprobación, SUPPORT_CHECKS_PER_STEP por paso (de una vez daba tirones).
var _support_queue: Dictionary = {}
var _support_query := PhysicsShapeQueryParameters3D.new()
## Escombros que volvieron a caer (pruebas).
## Piezas de árbol que hubo que soltar de un tronco donde quedaron enganchadas.
var unhooked: int = 0
var revived_rubble: int = 0
var _props: Array[HouseProps] = []
var _vaults: Array[CellarVault] = []
var _ground_height: Callable
## [marco del edificio, caja oculta] de cada edificio visto por dentro.
var _cutaways: Array[Array] = []
const CUTAWAY_FRAMES: int = 15
## Cuerpos rígidos esperando entrar en el mundo.
var _pending_bodies: Array[RigidBody3D] = []
var pulverized: int = 0
var fragments := FragmentField.new()
var rubble_field := RubbleField.new()
var _blast_fragments: int = 0
var _blast_chunks: int = 0
var solver_passes: int = 0
var solver_usec: int = 0
## Perfilado: coste del último paso de física del servicio y de todas las explosiones (µs).
var last_physics_usec: int = 0
var blast_usec_total: int = 0
## F8-3: daño del escombro (null: no hiere, p. ej. en pruebas sin batalla).
var damage: DamageService
var clock: SimulationClock
## Golpes del escombro que hirieron a un soldado (pruebas).
var crush_hits: int = 0
var _crushed: Dictionary = {}
## F8-4: coberturas (null: sin IA de cobertura) y portales de brecha abiertos.
var cover: CoverService
var breach_portals: int = 0
var _breach_serial: int = 0
var _cover_serial: int = 0
var _breach_dirty: Dictionary = {}
var _crush_query := PhysicsShapeQueryParameters3D.new()
var _crush_box := BoxShape3D.new()


func setup(explosions: ExplosionService, root: Node3D, ground_height: Callable = Callable()) -> void:
	debris_root = root
	if ground_height.is_valid():
		_ground_height = ground_height
		fragments.ground_height = _floor_under
	root.add_child(fragments)
	root.add_child(rubble_field)
	piles.prepare()
	if explosions != null:
		explosions.exploded.connect(_on_exploded)
		damage = explosions.damage_service()
		clock = explosions.simulation_clock()
	fragments.soldier_hit.connect(_on_fragment_hit)


## JUG-309: el suelo bajo `point`; en la planta de una bodega, el suyo y no el del terreno.
func _floor_under(point: Vector3) -> float:
	for vault in _vaults:
		if vault.earth != null and is_instance_valid(vault.earth):
			# JUG-328: lejos de la bodega no se pregunta (los cascotes lo piden miles de veces por explosión).
			var away := point - vault.earth.global_position
			if away.x * away.x + away.z * away.z > vault.earth.spec.half.length_squared():
				continue
			var level := vault.earth.floor_under(point)
			if not is_nan(level):
				return level
	# JUG-334: en el cráter del piso de una casa, su tierra.
	for structure: DestructibleStructure in _floors:
		if not is_instance_valid(structure) or _floors[structure].craters.is_empty():
			continue
		var at := structure.global_transform.affine_inverse() * point
		if _floors[structure].is_open(at):
			return structure.global_position.y + _floors[structure].height_at(at.x, at.z)
	return _ground_height.call(point)


## JUG-310: plantas que no se dibujan (Building.hidden_part): tampoco los cascotes y escombros que están ahí. Solo dibujo.
func set_cutaways(boxes: Array[Array]) -> void:
	if boxes == _cutaways:
		return
	_cutaways = boxes
	DebrisLook.set_cutaways(boxes)
	_refresh_cutaways()


## Los trozos con malla propia (los demás los oculta su sombreador).
func _refresh_cutaways() -> void:
	for list: Array in [_debris, _rubble]:
		for body: Variant in list:
			if is_instance_valid(body):
				(body as Node3D).visible = not _is_cut((body as Node3D).global_position)


func _is_cut(point: Vector3) -> bool:
	for entry in _cutaways:
		if (entry[1] as AABB).has_point((entry[0] as Transform3D).affine_inverse() * point):
			return true
	return false


## Añade un edificio destructible (ya construido con su grafo) bajo `parent`, en `transform`.
func add_structure(structure: DestructibleStructure, parent: Node3D, transform: Transform3D) -> void:
	parent.add_child(structure)
	structure.global_transform = transform
	_register(structure)


func _register(structure: DestructibleStructure) -> void:
	structures.append(structure)
	structure.element_destroyed.connect(func(i: int, point: Vector3) -> void: _on_destroyed(structure, i, point))
	structure.element_fell.connect(func(i: int) -> void: _spawn_falling(structure, i))
	structure.cells_removed.connect(func(i: int, removed: PackedInt32Array, point: Vector3, charge_kg: float) -> void:
		_on_cells_removed(structure, i, removed, point, charge_kg))
	structure.cells_detached.connect(func(i: int, cells: PackedInt32Array) -> void: _spawn_detached(structure, i, cells))
	structure.decor_fell.connect(func(nodes: Array) -> void: _drop_decor(structure, nodes))
	structure.host_removed.connect(disturb)
	structure.cover_volume_added.connect(func(volume: CoverVolume, owner_id: String) -> void:
		if cover != null:
			cover.add_volume(volume, owner_id))
	if structure.building != null:
		var mark := func(_a: Variant = null, _b: Variant = null, _c: Variant = null, _d: Variant = null) -> void:
			_breach_dirty[structure] = true
		structure.cells_removed.connect(mark)
		structure.elements_gone.connect(mark)
	structure.elements_gone.connect(func(elements: PackedInt32Array) -> void:
		for i in elements:
			var box := structure.global_transform * structure.graph.world_box(i)
			disturb(box)
			piles.disturb(structure, box))


## Casa destructible generada con `house_seed` en `position` (giro en grados). Laboratorio F8-1.
func add_house(house_seed: int, parent: Node3D, position: Vector3, yaw_degrees: float = 0.0) -> DestructibleStructure:
	var structure := DestructibleStructure.new()
	structure.setup("Structure%d" % structures.size(), StructureBuilder.from_layout(HouseGenerator.generate(house_seed)))
	add_structure(structure, parent, Transform3D(Basis(Vector3.UP, deg_to_rad(yaw_degrees)), position))
	return structure


## JUG-108 (D298): hace destructible una casa del juego ya construida por `builder` (JUG-309: también las
## bodegas, con su bóveda a cubierto: CellarVault). Las piezas quedan dormidas dentro de los cuerpos de la casa hasta que algo las toca.
## JUG-109: con sus muebles, escaleras, escalones y puertas (HouseProps).
func add_built_house(builder: HouseBuilder) -> DestructibleStructure:
	if builder == null or builder.layout == null or not is_instance_valid(builder.building):
		return null
	var structure := DestructibleStructure.new()
	builder.region.add_child(structure)
	structure.global_transform = builder.building.global_transform
	structure.setup_house("%sStructure" % builder.prefix, StructureBuilder.from_layout(builder.layout), builder)
	_register(structure)
	var ground := HouseFloor.of(self, structure, builder)
	if ground != null:
		_floors[structure] = ground
	var props := HouseProps.new()
	props.setup(self, structure, builder)
	_props.append(props)
	if builder.layout.cellar != null:
		var vault := CellarVault.new()
		structure.vault = vault
		vault.setup(self, structure, builder)
		vault.collapsed.connect(func(building: Building) -> void: vault_collapsed.emit(building))
		if vault.earth != null:
			vault.earth.changed.connect(func(box: AABB) -> void:
				structure.last_change = box
				# JUG-310: lo que estaba apoyado en la tierra que se hundió vuelve a caer (con la colisión ya cambiada).
				disturb.call_deferred(box)
				earth_moved.emit(box)
				structure_changed.emit(structure)
				navigation_dirty.emit())
		_vaults.append(vault)
	return structure


## JUG-309: tierra de las bodegas (CraterService la deja marcada en vez de cavar).
func earth_covers() -> Array[CellarEarth]:
	var list: Array[CellarEarth] = []
	for vault in _vaults:
		if vault.earth != null and is_instance_valid(vault.earth):
			list.append(vault.earth)
	return list


func mark_dirty(structure: DestructibleStructure) -> void:
	_dirty[structure] = true


## Polvo de `cells` celdas de `color` en `point`.
func dust_at(point: Vector3, color: Color, cells: int) -> void:
	if dust_sink.is_valid():
		dust_sink.call(point, color, cells)


## Lo que se derrumba sobre `box` (marco `frame`) aplasta a quien está adentro.
func crush_inside(frame: Transform3D, box: AABB, amount: float) -> int:
	if damage == null or debris_root == null or not debris_root.is_inside_tree():
		return 0
	var shape := BoxShape3D.new()
	shape.size = box.size
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = SOLDIER_LAYER
	query.transform = frame * Transform3D(Basis.IDENTITY, box.get_center())
	var crushed := 0
	for result in debris_root.get_world_3d().direct_space_state.intersect_shape(query, 64):
		var soldier := result["collider"] as Soldier
		if soldier == null or soldier.health == null or soldier.health.is_dead():
			continue
		var event := damage.new_event("debris", soldier.entity_id, soldier.get_aim_point(), CRUSH_DAMAGE_TYPE, amount,
			clock.tick if clock != null else 0)
		event.direction = Vector3.DOWN
		event.hit_zone = FireControl.hit_zone_of(soldier, event.impact_position, event.direction)
		crushed += 1 if damage.apply(event) else 0
	crush_hits += crushed
	return crushed


## JUG-171 (D368): hace destructible como las casas un objeto del mapa con modelo de grafo (`host`, construido
## por MapObjectBuilder con sus piezas `model`: PropStructures). La estructura cuelga del mismo padre, en
## su transformación; el cuerpo del objeto la representa hasta el primer daño.
func add_prop(host: StaticBody3D, model: Array, id: String = "") -> DestructibleStructure:
	if host == null or not host.is_inside_tree() or model.is_empty():
		return null
	var typed: Array[Dictionary] = []
	for part: Dictionary in model:
		typed.append(part)
	var built := PropStructures.graph_of(typed)
	var graph: StructureGraph = built["graph"]
	if graph.element_count() == 0:
		return null
	var structure := DestructibleStructure.new()
	host.get_parent().add_child(structure)
	structure.global_transform = host.global_transform
	structure.setup_hosted(id if not id.is_empty() else "%sStructure" % host.name, graph, host, built["colors"], built["patterns"])
	structure.grenade_damage = true
	_register(structure)
	return structure


## Muebles, escaleras, escalones y puertas de la casa `structure` (null si no es una casa del juego).
func props_of(structure: DestructibleStructure) -> HouseProps:
	for props in _props:
		if props.structure == structure:
			return props
	return null


func _on_exploded(report: ExplosionService.ExplosionReport) -> void:
	if report.definition == null or report.definition.charge_kg <= 0.0:
		return
	var start := Time.get_ticks_usec()
	# JUG-173 (D371): las granadas no rompen casas, pero sí los objetos con grafo (muros, sacos...).
	queue_blast(report.origin, report.definition.charge_kg, not report.definition.breaks_structures)
	if report.definition.breaks_structures and not report.airburst:
		strike_floor(report.origin, report.definition.crater_radius, report.definition.crater_depth)
	blast_usec_total += Time.get_ticks_usec() - start


## JUG-334 (D648): impacto directo contra el piso de una planta baja. El hueco se abre cuando la casa terminó de romper esa explosión
## (bajo una pared en pie el piso queda).
func strike_floor(point: Vector3, radius: float, depth: float) -> bool:
	for structure: DestructibleStructure in _floors:
		if is_instance_valid(structure) and _floors[structure].hit(point, radius, depth):
			_open_floors[structure] = FLOOR_WAIT
			return true
	return false


## Pasos hasta abrir el piso, como poco: lo tapa el fogonazo.
const FLOOR_WAIT: int = 4
var _floors: Dictionary[DestructibleStructure, HouseFloor] = {}
var _open_floors: Dictionary[DestructibleStructure, int] = {}


## Terreno (sin casas) bajo `point`.
func terrain_height(point: Vector3) -> float:
	return float(_ground_height.call(point)) if _ground_height.is_valid() else 0.0


func floor_of(structure: DestructibleStructure) -> HouseFloor:
	return _floors.get(structure)


func _step_floors() -> void:
	for structure: DestructibleStructure in _open_floors.keys():
		if not is_instance_valid(structure):
			_open_floors.erase(structure)
			continue
		if _open_floors[structure] < 0:
			# Ya se está abriendo: un trozo por paso.
			if not _floors[structure].build_step():
				_open_floors.erase(structure)
				_floor_opened(structure)
			return
		# Sin pasar de 0 mientras la casa sigue rompiéndose: negativo quiere decir que ya se está abriendo.
		_open_floors[structure] = maxi(_open_floors[structure] - 1, 0)
		if _open_floors[structure] > 0 or _busy.has(structure) or _blast_queue.any(func(job: Array) -> bool: return job[0] == structure):
			continue
		if _floors[structure].break_cells():
			_open_floors[structure] = -1
		else:
			_open_floors.erase(structure)
		return


func _floor_opened(structure: DestructibleStructure) -> void:
	var box := _floors[structure].changed_box()
	disturb(box)
	piles.disturb(structure, box)
	structure.last_change = box
	structure_changed.emit(structure)
	navigation_dirty.emit()


## JUG-304: piezas que se arman por paso y elementos que se calculan por paso (cantidades, no tiempo: el resultado
## es el mismo en cualquier máquina).
const WAKE_PER_STEP: int = 20
const ELEMENTS_PER_STEP: int = 250
## Un muro o unos sacos no llenan el paso.
const SMALL_GRAPH: int = 60
## Roturas por calcular: [edificio, punto, carga, número de explosión].
var _blast_queue: Array[Array] = []
var _blast_serial: int = 0
var _counted_serial: int = 0
## Edificios a mitad de una rotura, y si algo cambió.
var _busy: Dictionary[DestructibleStructure, bool] = {}


## Como `blast`, repartida en los pasos siguientes: la explosión ya carga bastante su propio paso.
func queue_blast(point: Vector3, charge_kg: float, grenade_only: bool = false) -> void:
	_blast_serial += 1
	if not grenade_only:
		for vault in _vaults:
			if is_instance_valid(vault.structure):
				vault.hit(point, charge_kg)
	for structure in structures:
		if (not grenade_only or structure.grenade_damage) and _reaches(structure, point):
			_blast_queue.append([structure, point, charge_kg, _blast_serial])
	physics.blast(point, charge_kg)
	piles.blast(point, charge_kg)


## Termina ya las roturas de las explosiones que esperan su paso.
func finish_blasts() -> void:
	while not _blast_queue.is_empty() or not _busy.is_empty():
		for structure: DestructibleStructure in _busy.keys():
			if is_instance_valid(structure):
				structure.finish()
				_close(structure)
			else:
				_busy.erase(structure)
		if not _blast_queue.is_empty():
			_step_structures()


func _reaches(structure: DestructibleStructure, point: Vector3) -> bool:
	return _bounds(structure).grow(BLAST_REACH).has_point(structure.global_transform.affine_inverse() * point)


## Explosión de `charge_kg` kilos de TNT en `point`: daña los edificios cercanos.
## Con `grenade_only`, solo los que aceptan granadas (DestructibleStructure.grenade_damage).
func blast(point: Vector3, charge_kg: float, grenade_only: bool = false) -> int:
	var destroyed := 0
	_blast_fragments = 0
	_blast_chunks = 0
	for structure in structures:
		if grenade_only and not structure.grenade_damage:
			continue
		if not _reaches(structure, point):
			continue
		var before := structure.graph.alive_count()
		var changed := structure.apply_blast(point, charge_kg).size() > 0 or not structure.graph.last_removed.is_empty()
		destroyed += before - structure.graph.alive_count()
		if changed:
			_dirty[structure] = true
			navigation_dirty.emit()
	_flush_dust()
	return destroyed


func _bounds(structure: DestructibleStructure) -> AABB:
	if _bounds_cache.has(structure):
		return _bounds_cache[structure]
	var box := AABB()
	for i in structure.graph.element_count():
		box = structure.graph.world_box(i) if i == 0 else box.merge(structure.graph.world_box(i))
	_bounds_cache[structure] = box
	return box


func _physics_process(delta: float) -> void:
	var start := Time.get_ticks_usec()
	var finished := _step_structures()
	_step_support()
	if not _open_floors.is_empty():
		_step_floors()
	for vault in _vaults:
		if is_instance_valid(vault.structure):
			vault.step()
	_admit_bodies()
	_update_debris(delta)
	if not _support_boxes.is_empty() or not _support_queue.is_empty():
		_check_rubble_support()
	_check_last_rubble()
	piles.step(delta)
	if not _wake_boxes.is_empty():
		_wake_fragments()
	if not _cutaways.is_empty() and Engine.get_physics_frames() % CUTAWAY_FRAMES == 0:
		_refresh_cutaways()
	if damage != null:
		_check_crush()
	if not _breach_dirty.is_empty() and not finished:
		var structure: DestructibleStructure = _breach_dirty.keys()[0]
		_breach_dirty.erase(structure)
		if is_instance_valid(structure):
			update_breaches(structure)
	last_physics_usec = Time.get_ticks_usec() - start


## Devuelve si terminó una rotura (el paso ya hizo bastante).
func _step_structures() -> bool:
	var t0 := Time.get_ticks_usec()
	var finished := false
	var wake := WAKE_PER_STEP
	for structure: DestructibleStructure in _busy.keys():
		if not is_instance_valid(structure):
			_busy.erase(structure)
			continue
		if finished or wake <= 0:
			break
		var waiting := structure._waking.size()
		if structure.advance(wake):
			finished = _close(structure)
		wake -= waiting
	var used := 0
	var k := 0
	while not finished and k < _blast_queue.size() and used < ELEMENTS_PER_STEP:
		var structure: DestructibleStructure = _blast_queue[k][0] if is_instance_valid(_blast_queue[k][0]) else null
		if structure == null:
			_blast_queue.remove_at(k)
			continue
		if _busy.has(structure):
			k += 1
			continue
		var job: Array = _blast_queue.pop_at(k)
		if job[3] != _counted_serial:
			_counted_serial = job[3]
			_blast_fragments = 0
			_blast_chunks = 0
		structure.begin_blast(job[1], job[2])
		used += structure.graph.element_count()
		var changed := not structure.graph.last_removed.is_empty()
		if changed:
			_dirty[structure] = true
		_busy[structure] = changed
		# Una casa cambia en otro paso; un muro o unos sacos, en este.
		if not changed or structure.graph.element_count() <= SMALL_GRAPH:
			structure.finish()
			_close(structure)
	for structure: DestructibleStructure in _dirty.keys():
		if finished or used >= ELEMENTS_PER_STEP:
			break
		if not is_instance_valid(structure):
			_dirty.erase(structure)
			continue
		if _busy.has(structure):
			continue
		# Al final de la fila: que no pase siempre primero el mismo.
		_dirty.erase(structure)
		var changed := structure.begin_step()
		used += structure.graph.element_count()
		solver_passes += 1
		if changed:
			_dirty[structure] = true
		elif structure.graph.strict_support:
			_support_pending[structure] = true
		_busy[structure] = changed
		# Una casa cambia en otro paso; un muro o unos sacos, en este.
		if not changed or structure.graph.element_count() <= SMALL_GRAPH:
			structure.finish()
			_close(structure)
	solver_usec += Time.get_ticks_usec() - t0
	return finished


## JUG-311: el apoyo celda a celda del edificio que ya no cambia, en otro hilo y de a uno.
func _step_support() -> void:
	if _support_task >= 0:
		if not WorkerThreadPool.is_task_completed(_support_task):
			return
		_finish_support()
	for structure: DestructibleStructure in _support_pending.keys():
		if not is_instance_valid(structure):
			_support_pending.erase(structure)
			continue
		if _dirty.has(structure) or _busy.has(structure):
			continue
		_support_pending.erase(structure)
		var graph := structure.graph
		var signature := graph.support_signature()
		if _support_seen.get(structure) == signature:
			continue
		_support_seen[structure] = signature
		var job := {"structure": structure}
		_support_job = job
		_support_task = WorkerThreadPool.add_task(_run_support.bind(job, graph.support, graph.cells.duplicate(), graph.alive.duplicate(),
			graph.link_broken.duplicate(), graph.shielded.duplicate()), false, "Apoyo de un edificio")
		return


static func _run_support(job: Dictionary, check: SupportCheck, cells: PackedByteArray, alive: PackedByteArray, broken: PackedByteArray,
		shielded: Dictionary) -> void:
	job["loose"] = check.run(cells, alive, broken, shielded)


## Lo que perdió el apoyo cae en la próxima pasada. Si el edificio cambió mientras tanto vale igual: con menos en pie, no se
## sostiene mejor.
func _finish_support() -> void:
	WorkerThreadPool.wait_for_task_completion(_support_task)
	_support_task = -1
	var job := _support_job
	_support_job = {}
	if not is_instance_valid(job["structure"]) or (job["loose"] as Dictionary).is_empty():
		return
	var structure: DestructibleStructure = job["structure"]
	structure.graph.pending_drop = job["loose"]
	_dirty[structure] = true


## Si queda algún edificio por asentarse.
func is_settling() -> bool:
	return not _support_queue.is_empty() or not _revived_boxes.is_empty() or _touched.size != Vector3.ZERO or not _last_check.is_empty() or _is_breaking()


func _is_breaking() -> bool:
	return _support_task >= 0 or not _support_pending.is_empty() or not _dirty.is_empty() or not _busy.is_empty() or not _blast_queue.is_empty()


func _exit_tree() -> void:
	piles.finish()
	if _support_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_support_task)
		_support_task = -1


## `structure` terminó una rotura: avisa si cambió algo.
func _close(structure: DestructibleStructure) -> bool:
	var changed := _busy[structure]
	_busy.erase(structure)
	_flush_dust()
	if changed:
		structure_changed.emit(structure)
		navigation_dirty.emit()
	return changed


## F8-3 (JUG-114): cada cuerpo que cae rápido mira si toca a un soldado (una consulta con su caja y, para
## cada soldado dentro, si alguna de sus formas lo toca) y le hace daño una vez por su cantidad de
## movimiento.
const LOOSE_BOX: StringName = &"loose_box"


## JUG-328: caja en el mundo de un cuerpo que se mueve, medida una vez en su marco: `_body_bounds` recorre todas sus formas en
## cada paso. Girado queda algo más grande que la justa.
static func loose_bounds(body: Node3D) -> AABB:
	var seen: Array = body.get_meta(LOOSE_BOX, [])
	if seen.is_empty() or int(seen[0]) != body.get_child_count():
		seen = [body.get_child_count(), body.global_transform.affine_inverse() * _body_bounds(body)]
		body.set_meta(LOOSE_BOX, seen)
	return body.global_transform * (seen[1] as AABB)


func _check_crush() -> void:
	var space := debris_root.get_world_3d().direct_space_state if debris_root != null and debris_root.is_inside_tree() else null
	if space == null:
		return
	_crush_query.collision_mask = SOLDIER_LAYER
	_crush_query.shape = _crush_box
	var shared := _debris.size() > SHARE_CHECKS
	var turn := Engine.get_physics_frames() & 1
	for body in _debris:
		if not is_instance_valid(body) or (shared and _turn_of(body) != turn):
			continue
		var velocity := body.linear_velocity
		var speed := velocity.length()
		if speed < CRUSH_MIN_SPEED or body.mass * speed < CRUSH_MIN_MOMENTUM:
			continue
		var bounds := loose_bounds(body).grow(0.05)
		if shared:
			# Lo que recorre hasta que le vuelve a tocar.
			bounds = bounds.merge(AABB(bounds.position + velocity * get_physics_process_delta_time(), bounds.size))
		_crush_box.size = bounds.size
		_crush_query.transform = Transform3D(Basis.IDENTITY, bounds.get_center())
		for result in space.intersect_shape(_crush_query, 8):
			var soldier := result["collider"] as Soldier
			if soldier == null or soldier.health == null or soldier.health.is_dead():
				continue
			var hit: Dictionary = _crushed.get(body, {})
			if hit.has(soldier.entity_id):
				continue
			var point := _touch_point(body, soldier)
			if not point.is_finite():
				continue
			hit[soldier.entity_id] = true
			_crushed[body] = hit
			_crush(soldier, point, velocity, body.mass)


## Dónde toca alguna forma de `body` al soldado (su caja: de los pies a su cabeza según su postura, 0,35 m
## de radio); INF si no toca.
func _touch_point(body: RigidBody3D, soldier: Soldier) -> Vector3:
	var feet := soldier.global_position
	var height := clampf(soldier.get_head_point().y - feet.y + 0.15, 0.3, 1.9)
	var standing := AABB(feet + Vector3(-0.35, 0.0, -0.35), Vector3(0.7, height, 0.7))
	for child in body.get_children():
		var shape := child as CollisionShape3D
		if shape == null or not (shape.shape is BoxShape3D):
			continue
		var size := (shape.shape as BoxShape3D).size
		var box := shape.global_transform * AABB(-size * 0.5, size)
		if box.intersects(standing):
			var overlap := box.intersection(standing)
			return Vector3(feet.x, overlap.end.y, feet.z)
	return Vector3.INF


## Cascote que da a un soldado: hiere solo si lleva bastante cantidad de movimiento.
func _on_fragment_hit(soldier_node: Node, point: Vector3, velocity: Vector3, size: Vector3) -> void:
	var soldier := soldier_node as Soldier
	if soldier == null or damage == null or soldier.health == null or soldier.health.is_dead():
		return
	_crush(soldier, point, velocity, FRAGMENT_DENSITY * size.x * size.y * size.z)


func _crush(soldier: Soldier, point: Vector3, velocity: Vector3, mass: float) -> void:
	var momentum := mass * velocity.length()
	if momentum < CRUSH_MIN_MOMENTUM:
		return
	var amount := minf((momentum - CRUSH_MIN_MOMENTUM) * CRUSH_DAMAGE_PER_MOMENTUM, CRUSH_MAX_DAMAGE)
	var event := damage.new_event("debris", soldier.entity_id, point, CRUSH_DAMAGE_TYPE, amount,
		clock.tick if clock != null else 0)
	event.direction = velocity.normalized()
	event.hit_zone = FireControl.hit_zone_of(soldier, point, event.direction)
	if damage.apply(event):
		crush_hits += 1


## F8-4 (JUG-116, D308): cada brecha de las paredes de `structure` (BreachFinder) por la que cabe una persona
## es un portal OPENING de su edificio (las habitaciones de sus lados las deduce `rebuild_graph`). Si ya
## hay un portal en ese tramo de la línea de la pared (puerta, hueco o brecha), no se añade otro; una
## brecha que crece ensancha su portal. Devuelve cuántos portales añadió.
func update_breaches(structure: DestructibleStructure) -> int:
	var building := structure.building
	if building == null or not is_instance_valid(building):
		return 0
	var added := 0
	var changed := false
	for gap in BreachFinder.breaches(structure.graph):
		var existing := _portal_on(building, gap)
		if existing.is_empty():
			_breach_serial += 1
			var portal_id := "%s-%d" % [BREACH_PREFIX, _breach_serial]
			building.add_portal(portal_id, Building.PortalKind.OPENING, gap["center"], gap["normal"], gap["width"], gap["height"])
			breach_portals += 1
			added += 1
			changed = true
			breach_opened.emit(structure, portal_id)
		elif existing.begins_with(BREACH_PREFIX):
			var portal := building.portal(existing)
			if float(gap["width"]) > portal.width + 0.01:
				portal.center = gap["center"]
				portal.width = gap["width"]
				changed = true
	if changed:
		building.rebuild_graph()
		# JUG-333: delante de una brecha el montículo baja para que se pueda pasar.
		piles.disturb(structure, structure.last_change)
	return added


## El portal (no escalera) de `building` en el mismo tramo de la línea de la brecha `gap`; "" si no hay.
static func _portal_on(building: Building, gap: Dictionary) -> String:
	var center: Vector3 = gap["center"]
	var normal: Vector3 = gap["normal"]
	var along := Vector3.UP.cross(normal)
	for portal_id in building.portal_ids():
		var portal := building.portal(portal_id)
		if portal.kind == Building.PortalKind.STAIRS or absf(portal.normal.dot(normal)) < 0.9:
			continue
		var offset := portal.center - center
		if absf(offset.dot(normal)) > 0.3 or absf(offset.y) > 0.3:
			continue
		if absf(offset.dot(along)) <= (portal.width + float(gap["width"])) * 0.5 + 0.05:
			return portal_id
	return ""


## F8-4: un escombro estático grande da cobertura (una caja con sus medidas en el mundo; los rayos de
## CoverEvaluator miden lo que tapa).
func _add_rubble_cover(rubble: StaticBody3D, bounds: AABB) -> void:
	if cover == null or bounds.size.y < RUBBLE_COVER_HEIGHT or maxf(bounds.size.x, bounds.size.z) < RUBBLE_COVER_WIDTH:
		return
	_cover_serial += 1
	var volume := CoverVolume.new()
	volume.name = "CoverVolume"
	volume.box_size = bounds.size
	rubble.add_child(volume)
	volume.global_transform = Transform3D(Basis.IDENTITY, bounds.get_center())
	cover.add_volume(volume, "Rubble%d" % _cover_serial)


## JUG-277: la cobertura de un tronco caído es la del tramo más grueso, no la de la caja que encierra toda la copa.
func _cover_of(rubble: StaticBody3D, bounds: AABB) -> void:
	var branch: Node = null
	var thickest: CollisionShape3D = null
	for child in rubble.get_children():
		if child.has_meta(TreeModels.MODEL_META):
			branch = child
		elif child is CollisionShape3D and (child as CollisionShape3D).shape is BoxShape3D:
			if thickest == null or ((child as CollisionShape3D).shape as BoxShape3D).size.x > (thickest.shape as BoxShape3D).size.x:
				thickest = child
	if branch == null:
		_add_rubble_cover(rubble, bounds)
		return
	if thickest == null or cover == null:
		return
	# El tramo está a lo largo de su eje Y. Parado o muy inclinado no sirve de parapeto.
	var size := (thickest.shape as BoxShape3D).size
	var along := thickest.global_basis.y.normalized()
	if size.x < RUBBLE_COVER_HEIGHT or size.y < RUBBLE_COVER_WIDTH or absf(along.y) > 0.35:
		return
	_cover_serial += 1
	var volume := CoverVolume.new()
	volume.name = "CoverVolume"
	volume.box_size = Vector3(size.y, size.x, size.x)
	rubble.add_child(volume)
	volume.global_transform = Transform3D(Basis(Vector3.UP, atan2(-along.z, along.x)), thickest.global_position)
	cover.add_volume(volume, "Rubble%d" % _cover_serial)


## JUG-110: en `box` (mundo) desapareció algo: lo que estaba apoyado ahí vuelve a caer si ya no lo
## sostiene nada (al paso siguiente, cuando el cuerpo quitado ya no está).
func disturb(box: AABB) -> void:
	_wake_boxes.append(box.grow(0.3))
	_touched = box.grow(0.3) if _touched.size == Vector3.ZERO else _touched.merge(box.grow(0.3))
	_support_boxes.append(box.grow(0.3))


## Cada escombro quieto dentro de las zonas tocadas: si no lo sostiene nada, vuelve a caer.
func _check_rubble_support() -> void:
	var boxes := _support_boxes
	_support_boxes = []
	var space := debris_root.get_world_3d().direct_space_state if debris_root != null and debris_root.is_inside_tree() else null
	if space == null:
		return
	for rubble in _rubble if not boxes.is_empty() else [] as Array[StaticBody3D]:
		if not is_instance_valid(rubble) or _support_queue.has(rubble):
			continue
		var bounds: AABB = rubble.get_meta(&"rubble_aabb", AABB(rubble.global_position - Vector3.ONE * 0.5, Vector3.ONE))
		for box in boxes:
			if box.intersects(bounds):
				_support_queue[rubble] = true
				break
	var falling: Array[StaticBody3D] = []
	for rubble: Variant in _support_queue.keys().slice(0, SUPPORT_CHECKS_PER_STEP):
		_support_queue.erase(rubble)
		if is_instance_valid(rubble) and rubble.is_inside_tree() and not _is_supported(space, rubble, AABB()):
			falling.append(rubble)
	for rubble in falling:
		_revive(rubble)


## JUG-311: cuando todo se asentó, otra mirada a los escombros de alrededor, de a pocos por paso: algo que los sostenía se pudo
## ir mientras se posaban.
func _check_last_rubble() -> void:
	if not _debris.is_empty() or not _pending_bodies.is_empty() or not _support_queue.is_empty() or _is_breaking():
		return
	if _last_check.is_empty():
		for box in _revived_boxes:
			fragments.wake_in(box)
		_revived_boxes = []
		if _touched.size == Vector3.ZERO:
			return
		for rubble in _rubble:
			if is_instance_valid(rubble) and _touched.intersects(rubble.get_meta(&"rubble_aabb", AABB(rubble.global_position, Vector3.ZERO))):
				_last_check.append(rubble)
		_touched = AABB()
	var space := debris_root.get_world_3d().direct_space_state if debris_root != null and debris_root.is_inside_tree() else null
	if space == null:
		_last_check.clear()
		return
	for k in mini(LAST_CHECKS_PER_STEP, _last_check.size()):
		var rubble: Variant = _last_check.pop_back()
		if is_instance_valid(rubble) and _rubble.has(rubble) and not _still_supported(space, rubble):
			_revive(rubble)


func _still_supported(space: PhysicsDirectSpaceState3D, rubble: StaticBody3D) -> bool:
	return _is_supported(space, rubble, AABB()) if _is_tree_piece(rubble) else physics.still_holds(space, rubble)


## Si algo quieto (no un cuerpo rígido) toca las formas de `rubble` bajadas unos centímetros, o está en el
## suelo (`bounds`: su caja en el mundo).
func _is_supported(space: PhysicsDirectSpaceState3D, rubble: CollisionObject3D, _box: AABB) -> bool:
	# JUG-312: no basta con tocar algo: tiene que estar en equilibrio.
	if not _is_tree_piece(rubble):
		return physics.is_balanced(space, rubble)
	_support_query.collision_mask = WORLD_LAYER | SMALL_RUBBLE_LAYER
	var ignored: Array[RID] = [rubble.get_rid()]
	for tree in _standing_trees(rubble.global_position):
		ignored.append(tree.get_rid())
	_support_query.exclude = ignored
	for child in rubble.get_children():
		var shape := child as CollisionShape3D
		if shape == null or shape.shape == null:
			continue
		_support_query.shape = shape.shape
		_support_query.transform = shape.global_transform.translated(Vector3.DOWN * 0.08)
		for result in space.intersect_shape(_support_query, 8):
			if not (result["collider"] is RigidBody3D):
				return true
	return _touches_ground(rubble)


## JUG-279: si algún tramo de una rama o tronco está a menos de GROUND_TOUCH del suelo que tiene justo debajo (en la pendiente de un
## cráter, el suelo bajo su centro no dice nada de sus puntas).
func _touches_ground(piece: Node3D) -> bool:
	for child in piece.get_children():
		var part := child as CollisionShape3D
		if part == null or not part.shape is BoxShape3D:
			continue
		var half := (part.shape as BoxShape3D).size * 0.5
		var along := part.global_basis.y.normalized()
		var under := half.x * sqrt(maxf(1.0 - along.y * along.y, 0.0))
		for i in 9:
			var at := part.global_position + along * half.y * (i / 4.0 - 1.0) + Vector3.DOWN * under
			if at.y - float(fragments.ground_height.call(at)) < GROUND_TOUCH:
				return true
	return false


## El escombro quieto vuelve a ser un cuerpo rígido en el mismo sitio (con sus formas y su aspecto).
func _revive(rubble: StaticBody3D) -> RigidBody3D:
	_rubble.erase(rubble)
	var bounds: AABB = rubble.get_meta(&"rubble_aabb", AABB(rubble.global_position - Vector3.ONE * 0.5, Vector3.ONE))
	var boxes: Array = rubble.get_meta(&"rubble_source", [])
	var color: Color = rubble.get_meta(&"rubble_color", Color.GRAY)
	if rubble.has_meta(&"rubble_boxes"):
		rubble_field.remove_boxes(rubble.get_meta(&"rubble_boxes"), int(rubble.get_meta(&"rubble_id")))
	var transform := rubble.global_transform
	rubble.get_parent().remove_child(rubble)
	disturb(bounds)
	if _debris.size() + _pending_bodies.size() >= MAX_ACTIVE_DEBRIS:
		pulverized += 1
		physics.unload(rubble)
		rubble.queue_free()
		navigation_dirty.emit()
		return null
	revived_rubble += 1
	_revived_boxes.append(bounds.grow(0.3))
	var body := RigidBody3D.new()
	body.name = "Debris"
	body.mass = float(rubble.get_meta(&"rubble_mass", 50.0))
	body.collision_layer = rubble.collision_layer if rubble.collision_layer == WORLD_LAYER else DEBRIS_LAYER
	body.collision_mask = WORLD_LAYER | SMALL_RUBBLE_LAYER
	if rubble.has_meta(&"rubble_small"):
		body.set_meta(&"rubble_small", true)
	for child in rubble.get_children():
		rubble.remove_child(child)
		body.add_child(child)
	var look: DebrisLook = rubble.get_meta(&"rubble_look", DebrisLook.plain(color))
	if not boxes.is_empty():
		body.add_child(look.drawing(boxes))
	physics.woke(rubble, body)
	rubble.queue_free()
	_add_debris(body, transform, boxes, color, true, look)
	if body.collision_layer == WORLD_LAYER:
		navigation_dirty.emit()
	return body


## Un cuerpo en movimiento que ya no está (se partió).
func _drop_body(body: RigidBody3D) -> void:
	_debris.erase(body)
	_pending_bodies.erase(body)
	_rest_time.erase(body)
	_age.erase(body)
	_crushed.erase(body)
	physics.forget(body)
	if body.get_parent() != null:
		body.get_parent().remove_child(body)
	body.queue_free()


## Los cascotes posados donde ya no hay nada vuelven a caer (una pasada por todos, con todas las cajas).
func _wake_fragments() -> void:
	var boxes := _wake_boxes
	_wake_boxes = []
	var all := boxes[0]
	for box in boxes:
		all = all.merge(box)
	if boxes.size() > 24:
		fragments.wake_in(all)
		return
	for box in boxes:
		fragments.wake_in(box)


## JUG-112 (D303): el campo de ahora para guardarlo en el mapa: daño de cada casa (por su nombre), cada
## escombro (quieto o aún cayendo, en su sitio de ahora: sus formas de colisión y las cajas con que se
## dibuja) y los cascotes posados.
func capture_field() -> Dictionary:
	var houses: Dictionary = {}
	for structure in structures:
		if not is_instance_valid(structure):
			continue
		var entry := structure.capture_damage()
		var props := props_of(structure)
		if props != null:
			entry.merge(props.capture_state())
		if structure.vault != null:
			entry["vault"] = structure.vault.capture()
		var heaps := piles.capture(structure)
		if not heaps.is_empty():
			entry["piles"] = heaps
		if _floors.has(structure) and not _floors[structure].craters.is_empty():
			entry["floor"] = _floors[structure].capture()
		houses[str(structure.name)] = entry
	var rubble: Array = []
	for body: CollisionObject3D in _rubble + _debris + _pending_bodies:
		if is_instance_valid(body) and body.is_inside_tree():
			rubble.append(_rubble_record(body))
	return {"houses": houses, "rubble": rubble, "fragments": MapData.encode_bytes(fragments.capture_resting().to_byte_array()),
		"fragment_looks": MapData.encode_bytes(fragments.capture_looks().to_byte_array())}


## JUG-112: vuelve a poner un campo guardado (capture_field) tras construir las casas. Lo que quede en el
## aire (se guardó cayendo o se movió la casa que lo sostenía) vuelve a caer. Devuelve las casas puestas.
func restore_field(data: Dictionary) -> int:
	var restored := 0
	var houses: Dictionary = data.get("houses", {})
	for structure in structures:
		var entry: Variant = houses.get(str(structure.name))
		if not entry is Dictionary or not structure.restore_damage(entry):
			continue
		restored += 1
		var props := props_of(structure)
		if props != null:
			props.restore_state(entry)
		if structure.vault != null:
			structure.vault.restore((entry as Dictionary).get("vault", {}))
		if _floors.has(structure) and _floors[structure].restore((entry as Dictionary).get("floor")) and _floors[structure].rebuild().size != Vector3.ZERO:
			_floor_opened(structure)
		piles.restore(structure, (entry as Dictionary).get("piles"))
		_dirty[structure] = true
		# F8-4 (JUG-116): las brechas del daño guardado son portales.
		if structure.building != null:
			_breach_dirty[structure] = true
	for entry: Variant in data.get("rubble", []):
		if entry is Dictionary:
			_place_rubble(entry)
	fragments.restore_resting(Marshalls.base64_to_raw(str(data.get("fragments", ""))).to_float32_array(),
		Marshalls.base64_to_raw(str(data.get("fragment_looks", ""))).to_float32_array())
	navigation_dirty.emit()
	return restored


static func _pack_transform(out: PackedFloat32Array, t: Transform3D) -> void:
	out.append_array([t.basis.x.x, t.basis.x.y, t.basis.x.z, t.basis.y.x, t.basis.y.y, t.basis.y.z,
		t.basis.z.x, t.basis.z.y, t.basis.z.z, t.origin.x, t.origin.y, t.origin.z])


static func _unpack_transform(data: PackedFloat32Array, at: int) -> Transform3D:
	return Transform3D(Basis(Vector3(data[at], data[at + 1], data[at + 2]), Vector3(data[at + 3], data[at + 4], data[at + 5]),
		Vector3(data[at + 6], data[at + 7], data[at + 8])), Vector3(data[at + 9], data[at + 10], data[at + 11]))


## Un escombro: transformación, formas de caja (transformación local + tamaño) y cajas de dibujo
## (transformación local + tamaño + color). Si se dibuja con sus propias mallas (muebles, puertas, marcos
## de ventana), una caja por malla con su color.
func _rubble_record(body: CollisionObject3D) -> Dictionary:
	var color: Color = body.get_meta(&"rubble_color", Color.GRAY)
	var source: Array = body.get_meta(&"rubble_source", body.get_meta(&"rubble_boxes", [])) if body is StaticBody3D \
		else body.get_meta(&"rubble_boxes", [])
	var shapes := PackedFloat32Array()
	var draws := PackedFloat32Array()
	var shape_count := 0
	var draw_count := 0
	for child in body.get_children():
		var shape := child as CollisionShape3D
		if shape != null and shape.shape is BoxShape3D:
			_pack_transform(shapes, shape.transform)
			var size := (shape.shape as BoxShape3D).size
			shapes.append_array([size.x, size.y, size.z])
			shape_count += 1
	for entry: Variant in source:
		if entry is Array and (entry as Array).size() >= 2 and entry[0] is Transform3D:
			_pack_transform(draws, entry[0])
			var size: Vector3 = entry[1]
			draws.append_array([size.x, size.y, size.z, color.r, color.g, color.b])
			draw_count += 1
	if draw_count == 0:
		for child in body.get_children():
			var mesh := child as GeometryInstance3D
			if mesh == null or not mesh.visible or mesh is MultiMeshInstance3D:
				continue
			var box := mesh.get_aabb()
			var tint := _mesh_color(mesh, color)
			_pack_transform(draws, mesh.transform * Transform3D(Basis.IDENTITY, box.get_center()))
			draws.append_array([box.size.x, box.size.y, box.size.z, tint.r, tint.g, tint.b])
			draw_count += 1
	var data := PackedFloat32Array()
	_pack_transform(data, body.global_transform)
	data.append(shape_count)
	data.append_array(shapes)
	data.append(draw_count)
	data.append_array(draws)
	var mass: float = body.get_meta(&"rubble_mass", 50.0) if body is StaticBody3D else (body as RigidBody3D).mass
	var record := {"layer": WORLD_LAYER if body.collision_layer == WORLD_LAYER else SMALL_RUBBLE_LAYER, "mass": mass,
		"color": [color.r, color.g, color.b], "data": MapData.encode_bytes(data.to_byte_array())}
	for child in body.get_children():
		if child.has_meta(TreeModels.MODEL_META):
			record["tree"] = TreeModels.capture_piece(child as MeshInstance3D)
	# JUG-307: el material de los trozos de casa (lo que lleva sus propias mallas se guarda con el color de cada una).
	if not source.is_empty() and body.has_meta(&"rubble_look"):
		record["look"] = (body.get_meta(&"rubble_look") as DebrisLook).save()
	return record


static func _mesh_color(mesh: GeometryInstance3D, fallback: Color) -> Color:
	var material: Material = mesh.material_override
	if material == null and mesh is MeshInstance3D and (mesh as MeshInstance3D).mesh != null \
			and (mesh as MeshInstance3D).mesh.get_surface_count() > 0:
		material = (mesh as MeshInstance3D).get_active_material(0)
	return HouseSurfaces.color_of(material, fallback)


## Escombro quieto guardado (_rubble_record), como lo deja _make_rubble; si no lo sostiene nada, vuelve a
## caer (disturb).
func _place_rubble(entry: Dictionary) -> void:
	var data := Marshalls.base64_to_raw(str(entry.get("data", ""))).to_float32_array()
	if data.size() < 14 or debris_root == null:
		return
	var transform := _unpack_transform(data, 0)
	var at := 12
	var shape_count := int(data[at])
	at += 1
	if shape_count <= 0 or data.size() < at + shape_count * 15 + 1:
		return
	var rubble := StaticBody3D.new()
	rubble.name = "Rubble"
	for n in shape_count:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		shape.transform = _unpack_transform(data, at)
		box.size = Vector3(data[at + 12], data[at + 13], data[at + 14]).max(Vector3.ONE * 0.02)
		shape.shape = box
		rubble.add_child(shape)
		at += 15
	var draw_count := int(data[at])
	at += 1
	var listed: Array = entry.get("color", [0.5, 0.5, 0.5])
	var color := Color(float(listed[0]), float(listed[1]), float(listed[2])) if listed.size() >= 3 else Color.GRAY
	var look := DebrisLook.restore(entry.get("look"), color)
	var source: Array = []
	var tints: Array[Color] = []
	for n in draw_count:
		if data.size() < at + 18:
			break
		source.append([_unpack_transform(data, at), Vector3(data[at + 12], data[at + 13], data[at + 14])])
		tints.append(Color(data[at + 15], data[at + 16], data[at + 17]))
		at += 18
	if entry.get("tree") is Dictionary:
		var branch := TreeModels.restore_piece(entry["tree"])
		if branch != null:
			rubble.add_child(branch)
			source.clear()
	rubble.collision_layer = WORLD_LAYER if int(entry.get("layer", SMALL_RUBBLE_LAYER)) == WORLD_LAYER else SMALL_RUBBLE_LAYER
	rubble.collision_mask = 0
	debris_root.add_child(rubble)
	rubble.global_transform = transform
	var bounds := _body_bounds(rubble)
	rubble.set_meta(&"rubble_aabb", bounds)
	rubble.set_meta(&"rubble_source", source)
	rubble.set_meta(&"rubble_color", color)
	rubble.set_meta(&"rubble_look", look)
	rubble.set_meta(&"rubble_mass", float(entry.get("mass", 50.0)))
	if rubble.collision_layer == WORLD_LAYER:
		_cover_of(rubble, bounds)
	if not source.is_empty():
		while rubble_field.free_slots() < source.size() and not _rubble.is_empty():
			_retire(_rubble.pop_front())
		_rubble_serial += 1
		var to_field := rubble_field.global_transform.affine_inverse() * transform
		var indices := PackedInt32Array()
		for n in source.size():
			indices.append(rubble_field.add_box(to_field * (source[n][0] as Transform3D), source[n][1], look if entry.has("look") else DebrisLook.plain(tints[n]), _rubble_serial))
		rubble.set_meta(&"rubble_boxes", indices)
		rubble.set_meta(&"rubble_id", _rubble_serial)
	physics.trust(rubble)
	_rubble.append(rubble)
	_support_boxes.append(bounds.grow(0.05))


## Si algún edificio sigue derrumbándose (pasadas pendientes) o hay escombros moviéndose.
func is_settled() -> bool:
	return _dirty.is_empty() and _busy.is_empty() and _blast_queue.is_empty() and _debris.is_empty() and _pending_bodies.is_empty() and _support_queue.is_empty()


func active_debris() -> int:
	return _debris.size() + _pending_bodies.size()


func rubble_count() -> int:
	return _rubble.size()


## Celdas arrancadas: fragmentos pequeños que salen despedidos, algún trozo mediano y polvo.
func _on_cells_removed(structure: DestructibleStructure, i: int, removed: PackedInt32Array, point: Vector3, charge_kg: float) -> void:
	var graph := structure.graph
	var color := structure.element_color(i)
	var look := structure.element_look(i)
	var root := pow(maxf(charge_kg, 0.001), 1.0 / 3.0)
	var to_world := structure.global_transform * graph.frames[i]
	var chunks := mini(removed.size() / CELLS_PER_CHUNK, MAX_CHUNKS_PER_ELEMENT)
	var sum := Vector3.ZERO
	var thin := 3 - graph.cell_u[i] - graph.cell_v[i]
	var inverse := to_world.basis.inverse()
	# JUG-333: la mitad de los trozos y cascotes; el resto del volumen, al montículo.
	var heaped := piles.handles(structure)
	var per_cell := FRAGMENTS_PER_CELL / 2 if heaped else FRAGMENTS_PER_CELL
	var most := MAX_FRAGMENTS_PER_BLAST / 2 if heaped else MAX_FRAGMENTS_PER_BLAST
	for k in removed.size():
		var cell := graph.cell_box(i, removed[k])
		var center := to_world * cell.get_center()
		sum += center
		var distance := maxf(center.distance_to(point) - cell.size.length() * 0.5, 0.0)
		var directness := clampf(graph.materials[i].blast_z / maxf(distance / root, 0.05), 0.3, MAX_DIRECTNESS)
		var away := (center - point).normalized() if center.distance_to(point) > 0.01 else Vector3.UP
		if heaped and k % POUR_EVERY == 0:
			var facing := graph.frames[i].basis * Vector3(float(thin == 0), float(thin == 1), float(thin == 2))
			if (structure.global_transform.basis * facing).dot(away) > 0.0:
				facing = -facing
			piles.pour_wall(structure, graph.frames[i] * cell.get_center(), facing, cell.size[thin], cell.size.x * cell.size.y * cell.size.z * mini(POUR_EVERY, removed.size() - k), look,
				graph.materials[i].density)
		# Hacia fuera: lo mismo con el grosor de la pieza al revés (el material que rebota hacia el lado
		# de la explosión; el resto sale despedido hacia dentro).
		var local_away := inverse * away
		local_away[thin] = -local_away[thin]
		var outward := (to_world.basis * local_away).normalized()
		for f in per_cell:
			if _blast_fragments >= most:
				break
			_blast_fragments += 1
			var size := randf_range(FRAGMENT_SIZE.x, FRAGMENT_SIZE.y)
			var base := outward if randf() < OUTWARD_SHARE else away
			var direction := (base + _random_unit() * 0.45 + Vector3.UP * randf_range(0.35, 1.1)).normalized()
			var speed := minf(FRAGMENT_SPEED * directness * sqrt(FRAGMENT_REFERENCE / size) * randf_range(0.6, 1.3), MAX_FRAGMENT_SPEED)
			fragments.spawn(center + _random_unit() * cell.size.length() * 0.3, direction * speed, size, color, look)
		if k < chunks and not (heaped and (active_debris() >= RubblePiles.MAX_LOOSE or piles.takes(structure))):
			var body := _spawn_chunk(Transform3D(to_world.basis, center), cell.size * 0.95, look, graph.full_masses[i] / graph.cell_count(i))
			if body != null:
				body.linear_velocity += (away + Vector3.UP * 0.5).normalized() * minf(CHUNK_IMPULSE * directness * 0.5, 12.0)
	_add_dust(sum / maxf(removed.size(), 1), color, removed.size())
	disturb(to_world * _removed_box(graph, i, removed))


func _removed_box(graph: StructureGraph, i: int, removed: PackedInt32Array) -> AABB:
	var box := graph.cell_box(i, removed[0])
	for c in removed:
		box = box.merge(graph.cell_box(i, c))
	return box


## Elemento roto entero: lo que quedaba de él sale en trozos de como mucho MAX_CHUNK_SIDE (y, pasado el
## límite de trozos de la explosión, en fragmentos).
func _on_destroyed(structure: DestructibleStructure, i: int, point: Vector3) -> void:
	var graph := structure.graph
	var to_world := structure.global_transform * graph.frames[i]
	var color := structure.element_color(i)
	var look := structure.element_look(i)
	for rect in graph.cell_rects(i):
		var counts := Vector3i(maxi(1, ceili(rect.size.x / MAX_CHUNK_SIDE)), maxi(1, ceili(rect.size.y / MAX_CHUNK_SIDE)),
			maxi(1, ceili(rect.size.z / MAX_CHUNK_SIDE)))
		var piece := rect.size / Vector3(counts)
		for x in counts.x:
			for y in counts.y:
				for z in counts.z:
					var center := to_world * (rect.position + Vector3((x + 0.5) * piece.x, (y + 0.5) * piece.y, (z + 0.5) * piece.z))
					var away := (center - point).normalized() if center.distance_to(point) > 0.01 else Vector3.UP
					var mass := piece.x * piece.y * piece.z * graph.materials[i].density
					if piles.takes(structure) or piles.handles(structure) and active_debris() >= RubblePiles.MAX_LOOSE:
						piles.pour(structure, structure.global_transform.affine_inverse() * center, piece.x * piece.y * piece.z, look, graph.materials[i].density)
						continue
					var body := _spawn_chunk(Transform3D(to_world.basis, center), piece * 0.94, look, mass)
					if body != null:
						body.linear_velocity += (away + Vector3.UP * 0.6).normalized() * CHUNK_IMPULSE
					elif piles.handles(structure):
						piles.pour(structure, structure.global_transform.affine_inverse() * center, piece.x * piece.y * piece.z, look, graph.materials[i].density)
					elif _blast_fragments < MAX_FRAGMENTS_PER_BLAST:
						for f in 3:
							_blast_fragments += 1
							fragments.spawn(center, (away + Vector3.UP * randf_range(0.3, 1.0) + _random_unit() * 0.4).normalized()
								* randf_range(3.0, 9.0), randf_range(0.08, 0.2), color, look)


## Elemento sin apoyo: cae entero, con sus agujeros (una caja de colisión por rectángulo de celdas) y el
## aspecto que tenía (el material de la casa; recortado a su contorno si lo tiene).
func _spawn_falling(structure: DestructibleStructure, i: int) -> void:
	_spawn_cells(structure, i, structure.graph.cell_rects(i), structure.graph.masses[i])


## JUG-111: trozo de un elemento que se quedó sin unión ni suelo: cae entero con su aspecto.
func _spawn_detached(structure: DestructibleStructure, i: int, cells: PackedInt32Array) -> void:
	var graph := structure.graph
	disturb(structure.global_transform * (graph.frames[i] * _removed_box(graph, i, cells)))
	_spawn_cells(structure, i, graph.cell_rects_of(i, cells), graph.full_masses[i] * cells.size() / maxf(graph.cell_total[i], 1))


## Cuerpo rígido con los rectángulos `rects` (cajas locales del elemento `i`) y su aspecto.
func _spawn_cells(structure: DestructibleStructure, i: int, rects: Array[AABB], mass: float) -> void:
	var graph := structure.graph
	if rects.is_empty():
		return
	# Las piezas grandes chocan con todo (se amontonan); las pequeñas, como los trozos.
	var span := rects[0]
	var solid := 0.0
	for rect in rects:
		span = span.merge(rect)
		solid += rect.size.x * rect.size.y * rect.size.z
	var big := span.size[graph.cell_u[i]] > 1.0 or span.size[graph.cell_v[i]] > 1.0
	var full := active_debris() >= (RubblePiles.MAX_LOOSE if piles.handles(structure) else MAX_ACTIVE_DEBRIS)
	if full or debris_root == null or not big and piles.takes(structure):
		# JUG-333: lo que no sale suelto queda en el montículo.
		piles.pour(structure, graph.frames[i] * span.get_center(), solid, structure.element_look(i), graph.materials[i].density)
		pulverized += 1 if full else 0
		return
	var center := graph.boxes[i].get_center()
	var tool := DestructibleStructure.MeshData.new()
	var boxes: Array = []
	var body := RigidBody3D.new()
	body.name = "Debris"
	body.mass = clampf(mass, 5.0, MAX_BODY_MASS)
	for rect in rects:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = rect.size * 0.98
		shape.shape = box
		shape.position = rect.get_center() - center
		body.add_child(shape)
		boxes.append([Transform3D(Basis.IDENTITY, rect.get_center() - center), rect.size * 0.98])
		if not graph.polygons[i].is_empty():
			DestructibleStructure.append_clipped(tool, rect, graph.polygons[i], graph.cell_u[i], graph.cell_v[i], center)
	if graph.polygons[i].is_empty():
		# JUG-307: con el borde roto y las hiladas a la vista, igual que cuando se quede quieto.
		body.add_child(structure.element_look(i).drawing(boxes))
	else:
		var mesh := MeshInstance3D.new()
		mesh.name = "Mesh"
		mesh.mesh = tool.commit()
		# JUG-306: en un trozo suelto el dibujo se mueve con él.
		mesh.material_override = HouseSurfaces.loose_material(structure.element_material(i))
		body.add_child(mesh)
	body.collision_layer = WORLD_LAYER if big else DEBRIS_LAYER
	body.collision_mask = WORLD_LAYER | SMALL_RUBBLE_LAYER
	_add_debris(body, structure.element_transform(i), boxes, structure.element_color(i), true, structure.element_look(i))
	if graph.strict_support:
		# JUG-310: que se vuelque al caer, en vez de quedar parado.
		body.angular_velocity = Vector3(randf_range(-0.8, 0.8), 0.0, randf_range(-0.8, 0.8))


## JUG-111: adornos de una ventana sin pared (marco, vidrio, molduras): caen juntos como un cuerpo rígido
## con una caja que los envuelve. Si ya hay demasiados cuerpos, se ocultan.
func _drop_decor(structure: DestructibleStructure, nodes: Array) -> void:
	var meshes: Array[GeometryInstance3D] = []
	var bounds := AABB()
	for node: Variant in nodes:
		var mesh := node as GeometryInstance3D
		if mesh == null or not is_instance_valid(mesh) or not mesh.is_inside_tree():
			continue
		var part: AABB = mesh.global_transform * mesh.get_aabb()
		if mesh.name.begins_with(CASING):
			_break_casing(mesh)
			continue
		bounds = part if meshes.is_empty() else bounds.merge(part)
		meshes.append(mesh)
	if meshes.is_empty():
		return
	disturb(bounds)
	if _debris.size() + _pending_bodies.size() >= MAX_ACTIVE_DEBRIS or debris_root == null:
		for mesh in meshes:
			mesh.visible = false
		return
	var body := RigidBody3D.new()
	body.name = "Debris"
	var size := bounds.size.max(Vector3.ONE * 0.06)
	body.mass = clampf(size.x * size.y * size.z * 300.0, 3.0, 60.0)
	body.collision_layer = DEBRIS_LAYER
	body.collision_mask = WORLD_LAYER | SMALL_RUBBLE_LAYER
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var origin := Transform3D(Basis.IDENTITY, bounds.get_center())
	for mesh in meshes:
		var global := mesh.global_transform
		mesh.get_parent().remove_child(mesh)
		mesh.transform = origin.affine_inverse() * global
		mesh.visible = true
		body.add_child(mesh)
	_add_debris(body, origin, [], Color(0.6, 0.6, 0.6), true)
	body.angular_velocity = _random_unit() * 1.5


## JUG-311: el marco de una puerta se desarma en sus tres tablas (entero, su caja tapaba el vano y se quedaba parado en el aire).
func _break_casing(mesh: GeometryInstance3D) -> void:
	var box := mesh.get_aabb()
	var place := mesh.global_transform
	mesh.visible = false
	disturb(place * box)
	var look := DebrisLook.new(DebrisLook.Kind.WOOD, CASING_COLOR, CASING_COLOR)
	var wide := 0 if box.size.x > box.size.z else 2
	for k in 3:
		var size := Vector3.ONE * CASING_BOARD
		size.y = box.size[wide] * 0.95 if k == 2 else box.size.y * 0.95
		var at := box.get_center()
		var turn := Basis.IDENTITY
		if k == 2:
			at.y = box.end.y - CASING_BOARD
			turn = Basis(Vector3.BACK if wide == 0 else Vector3.RIGHT, PI * 0.5)
		else:
			at[wide] += (box.size[wide] * 0.5 - CASING_BOARD) * (1.0 if k == 0 else -1.0)
		var board := _spawn_chunk(place * Transform3D(turn, at), size, look, 8.0)
		if board != null and k < 2:
			board.angular_velocity = place.basis.y.cross(_random_unit()).normalized() * TOPPLE_SPIN * 1.5


func _random_unit() -> Vector3:
	return Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).limit_length(1.0)


func _add_dust(point: Vector3, color: Color, cells: int) -> void:
	var key := Color(snappedf(color.r, 0.1), snappedf(color.g, 0.1), snappedf(color.b, 0.1))
	if not _pending_dust.has(key):
		_pending_dust[key] = [Vector3.ZERO, 0, 0]
	var entry: Array = _pending_dust[key]
	entry[0] = (entry[0] as Vector3) + point * cells
	entry[1] = int(entry[1]) + cells
	entry[2] = int(entry[2]) + 1


func _flush_dust() -> void:
	for key: Color in _pending_dust:
		var entry: Array = _pending_dust[key]
		var cells := int(entry[1])
		if cells > 0:
			_dust((entry[0] as Vector3) / cells, key, cells)
	_pending_dust.clear()


## Polvo del color del material (solo dibujo): partículas que suben, se abren y se desvanecen.
func _dust(point: Vector3, color: Color, cells: int) -> void:
	if dust_sink.is_valid():
		dust_sink.call(point, color, cells)
		return
	if debris_root == null:
		return
	var particles := GPUParticles3D.new()
	particles.name = "Dust"
	particles.one_shot = true
	particles.explosiveness = 0.85
	particles.amount = clampi(cells * 2, 12, 120)
	particles.lifetime = 4.0
	particles.process_material = _dust_material(color, clampf(0.8 + cells * 0.02, 0.8, 2.5))
	particles.draw_pass_1 = _dust_quad()
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	debris_root.add_child(particles)
	particles.global_position = point
	particles.emitting = true
	particles.finished.connect(particles.queue_free)


func _dust_material(color: Color, radius: float) -> ParticleProcessMaterial:
	var key := [color, snappedf(radius, 0.5)]
	if _dust_materials.has(key):
		return _dust_materials[key]
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = snappedf(radius, 0.5)
	process.direction = Vector3.UP
	process.spread = 70.0
	process.initial_velocity_min = 0.8
	process.initial_velocity_max = 3.5
	process.gravity = Vector3(0, 0.15, 0)
	process.damping_min = 0.6
	process.damping_max = 1.2
	process.scale_min = 0.8
	process.scale_max = 1.8
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.4))
	grow.add_point(Vector2(1.0, 2.2))
	var grow_texture := CurveTexture.new()
	grow_texture.curve = grow
	process.scale_curve = grow_texture
	var fade := Gradient.new()
	var dust_color := color.lerp(Color(0.62, 0.58, 0.52), 0.5)
	fade.set_color(0, Color(dust_color, 0.55))
	fade.set_color(1, Color(dust_color, 0.0))
	var fade_texture := GradientTexture1D.new()
	fade_texture.gradient = fade
	process.color_ramp = fade_texture
	_dust_materials[key] = process
	return process


func _dust_quad() -> QuadMesh:
	if _dust_draw != null:
		return _dust_draw
	_dust_draw = QuadMesh.new()
	_dust_draw.size = Vector2(1.2, 1.2)
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = _dust_texture()
	_dust_draw.material = material
	return _dust_draw


static var _dust_image: ImageTexture


static func _dust_texture() -> ImageTexture:
	if _dust_image != null:
		return _dust_image
	var size := 64
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var d := Vector2(x - size * 0.5 + 0.5, y - size * 0.5 + 0.5).length() / (size * 0.5)
			image.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0) ** 1.6))
	_dust_image = ImageTexture.create_from_image(image)
	return _dust_image


## Trozo pequeño: una caja de colisión de `size`, dibujada según `look` (JUG-307: ladrillos sueltos, tablas…), en DEBRIS_LAYER. Null si ya
## hay demasiados trozos (en la explosión o en total).
func _spawn_chunk(transform: Transform3D, size: Vector3, look: DebrisLook, mass: float) -> RigidBody3D:
	if _debris.size() + _pending_bodies.size() >= MAX_ACTIVE_DEBRIS or debris_root == null or _blast_chunks >= MAX_CHUNKS_PER_BLAST:
		pulverized += 1
		return null
	_blast_chunks += 1
	var body := RigidBody3D.new()
	body.name = "Debris"
	body.mass = clampf(mass, 5.0, MAX_BODY_MASS)
	body.collision_layer = DEBRIS_LAYER
	body.collision_mask = WORLD_LAYER | SMALL_RUBBLE_LAYER
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var boxes := look.layout(size)
	body.add_child(look.drawing(boxes))
	_add_debris(body, transform, boxes, look.color, false, look)
	body.angular_velocity = Vector3(randf_range(-0.6, 0.6), randf_range(-0.3, 0.3), randf_range(-0.6, 0.6))
	return body


## Pone `body` en el mundo como escombro en movimiento. `boxes` ([[transformación local, tamaño], ...]):
## las cajas con que se dibujará cuando se quede quieto (vacío: se queda con sus propias mallas).
## `look`: el material con que se dibujan (sin él, liso de `color`).
## `first`: entra antes que los demás en espera (lo que ocupa el sitio de algo que se acaba de quitar).
func _add_debris(body: RigidBody3D, transform: Transform3D, boxes: Array, color: Color, first: bool = false,
		look: DebrisLook = null) -> void:
	body.continuous_cd = false
	if body.collision_layer == WORLD_LAYER:
		# JUG-312: si solo el vehículo lo veía a él, una chapa lo empujaba como si pesara infinito y lo volcaba.
		body.collision_mask |= VEHICLE_LAYER
	body.set_meta(&"rubble_boxes", boxes)
	body.set_meta(&"rubble_color", color)
	body.set_meta(&"rubble_look", look if look != null else DebrisLook.plain(color))
	body.transform = transform
	if _is_tree_piece(body):
		for tree in _standing_trees(transform.origin):
			body.add_collision_exception_with(tree)
	if first:
		_pending_bodies.push_front(body)
	else:
		_pending_bodies.append(body)


func _unhook(body: RigidBody3D) -> void:
	if body.collision_mask & TREE_TRUNK_LAYER:
		body.collision_mask &= ~TREE_TRUNK_LAYER
		unhooked += 1


static func _is_tree_piece(body: Node) -> bool:
	for child in body.get_children():
		if child.has_meta(TreeModels.MODEL_META):
			return true
	return false


func _standing_trees(point: Vector3) -> Array[StaticBody3D]:
	var out: Array[StaticBody3D] = []
	for node in get_tree().get_nodes_in_group(VegetationBlast.GROUP):
		var body := node.get_parent() as StaticBody3D
		if body != null and body.has_meta(STANDING_TREE) and body.global_position.distance_squared_to(point) < TREE_NEAR * TREE_NEAR:
			out.append(body)
	return out


## JUG-280: el escombro `rubble` deja de tapar el paso y de dar cobertura (un blindado lo aplastó).
func make_passable(rubble: StaticBody3D) -> void:
	var bounds: AABB = rubble.get_meta(&"rubble_aabb", AABB(rubble.global_position - Vector3.ONE, Vector3.ONE * 2.0))
	rubble.set_meta(&"rubble_small", true)
	rubble.set_meta(&"rubble_aabb", _body_bounds(rubble))
	disturb(bounds)
	if rubble.collision_layer != WORLD_LAYER:
		return
	rubble.collision_layer = SMALL_RUBBLE_LAYER
	for child in rubble.get_children():
		if child is CoverVolume:
			rubble.remove_child(child)
			child.queue_free()
	if cover != null:
		cover.prune_dead()
	passable_changed.emit(bounds)
	navigation_dirty.emit()


## Si el tramo más grueso de la pieza quedó casi vertical.
static func _is_upright(body: Node3D) -> bool:
	var most := 0.0
	var steep := 0.0
	for child in body.get_children():
		if child is CollisionShape3D and (child as CollisionShape3D).shape is BoxShape3D:
			var size := ((child as CollisionShape3D).shape as BoxShape3D).size
			var volume := size.x * size.y * size.z
			if volume > most and size.y > size.x * 2.0:
				most = volume
				steep = absf((child as CollisionShape3D).global_basis.y.normalized().y)
	return steep > UPRIGHT


## Empuja una plancha que se quedó de canto. Devuelve si la empujó.
func _push_board(body: RigidBody3D) -> bool:
	var pushes: int = body.get_meta(&"board_pushes", 0)
	if pushes >= BOARD_PUSHES:
		return false
	var shape: CollisionShape3D
	for child in body.get_children():
		if child is CollisionShape3D:
			if shape != null or not (child as CollisionShape3D).shape is BoxShape3D:
				return false
			shape = child
	if shape == null:
		return false
	var size := (shape.shape as BoxShape3D).size
	var thin := size.min_axis_index()
	var normal := shape.global_basis[thin].normalized()
	if size[thin] > BOARD_THICKNESS or _body_bounds(body).size.y < BOARD_HEIGHT or absf(normal.y) > 0.5 or size[3 - thin - size.max_axis_index()] < BOARD_THICKNESS:
		return false
	body.set_meta(&"board_pushes", pushes + 1)
	var side := 1.0 if normal.y > 0.0 else -1.0
	# Sigue hacia donde ya se inclina; a la tercera, al revés.
	body.angular_velocity = Vector3.UP.cross(normal).normalized() * TOPPLE_SPIN * 1.5 * side * (-1.0 if pushes < 2 else 1.0)
	body.sleeping = false
	_rest_time[body] = 0.0
	return true


## Mete en el mundo los cuerpos en espera (como mucho MAX_NEW_BODIES_PER_STEP por paso).
func _admit_bodies() -> void:
	var admitted := 0
	while not _pending_bodies.is_empty() and admitted < MAX_NEW_BODIES_PER_STEP:
		var body: RigidBody3D = _pending_bodies.pop_front()
		admitted += 1
		if not is_instance_valid(body):
			continue
		var transform := body.transform
		debris_root.add_child(body)
		body.global_transform = transform
		_debris.append(body)
		_rest_time[body] = 0.0
		_age[body] = 0.0


## JUG-109: un cuerpo estático de la casa (mueble, escalera, puerta) pasa a cuerpo rígido con sus mismas
## formas y mallas, con `impulse` (N·s). Devuelve el cuerpo rígido (null si ya hay demasiados: entonces
## se rompe en trozos).
func launch_static(body: StaticBody3D, impulse: Vector3, density: float, color: Color) -> RigidBody3D:
	if not is_instance_valid(body) or debris_root == null:
		return null
	if _debris.size() + _pending_bodies.size() >= MAX_ACTIVE_DEBRIS:
		return null
	var transform := body.global_transform
	disturb(_body_bounds(body))
	var rigid := RigidBody3D.new()
	rigid.name = "Debris"
	var volume := 0.0
	for child in body.get_children():
		if child is CoverVolume:
			continue
		if child is MeshInstance3D and (child as MeshInstance3D).mesh != null:
			var size := (child as MeshInstance3D).get_aabb().size
			volume += size.x * size.y * size.z
		body.remove_child(child)
		rigid.add_child(child)
	rigid.mass = clampf(volume * density, 5.0, MAX_BODY_MASS)
	rigid.collision_layer = DEBRIS_LAYER
	rigid.collision_mask = WORLD_LAYER | SMALL_RUBBLE_LAYER
	body.get_parent().remove_child(body)
	body.queue_free()
	_add_debris(rigid, transform, [], color, true)
	rigid.linear_velocity = impulse / rigid.mass
	rigid.angular_velocity = _random_unit() * 3.0
	navigation_dirty.emit()
	return rigid


## JUG-277: un cuerpo ya armado (rama o tronco de un árbol) entra como escombro: mismos límites, asentado y guardado.
func add_body(body: RigidBody3D, transform: Transform3D, color: Color) -> void:
	_add_debris(body, transform, [], color, true)


## JUG-109: rompe en trozos y astillas una caja `size` en `transform` (mundo) alcanzada por una explosión
## en `point`. JUG-167: con `max_pieces` (> 0), los trozos crecen para no pasar de esa cantidad (un
## cobertizo entero no se hace cientos de pedazos).
func shatter(transform: Transform3D, size: Vector3, color: Color, density: float, point: Vector3, max_pieces: int = 0) -> void:
	# JUG-307: lo liviano es madera (muebles, puertas, galpones); lo demás, terrones.
	var look := DebrisLook.new(DebrisLook.Kind.WOOD if density < WOOD_DENSITY else DebrisLook.Kind.LUMP, color, color)
	disturb(transform * AABB(-size * 0.5, size))
	var side := 0.5
	if max_pieces > 0:
		side = maxf(side, pow(size.x * size.y * size.z / max_pieces, 1.0 / 3.0))
	var counts := Vector3i(maxi(1, ceili(size.x / side)), maxi(1, ceili(size.y / side)), maxi(1, ceili(size.z / side)))
	while max_pieces > 0 and counts.x * counts.y * counts.z > max_pieces:
		side *= 1.1
		counts = Vector3i(maxi(1, ceili(size.x / side)), maxi(1, ceili(size.y / side)), maxi(1, ceili(size.z / side)))
	var piece := size / Vector3(counts)
	for x in counts.x:
		for y in counts.y:
			for z in counts.z:
				var local := -size * 0.5 + Vector3((x + 0.5) * piece.x, (y + 0.5) * piece.y, (z + 0.5) * piece.z)
				var center := transform * local
				var away := (center - point).normalized() if center.distance_to(point) > 0.01 else Vector3.UP
				var body := _spawn_chunk(Transform3D(transform.basis, center), piece * 0.9, look, piece.x * piece.y * piece.z * density)
				if body != null:
					body.linear_velocity += (away + Vector3.UP * 0.6).normalized() * CHUNK_IMPULSE
				for f in 4:
					if _blast_fragments >= MAX_FRAGMENTS_PER_BLAST:
						break
					_blast_fragments += 1
					fragments.spawn(center + _random_unit() * piece.length() * 0.3, (away + Vector3.UP * randf_range(0.3, 1.1)
						+ _random_unit() * 0.5).normalized() * randf_range(3.0, 12.0), randf_range(0.04, 0.16), color, look)
	_add_dust(transform.origin, color, counts.x * counts.y * counts.z * 2)


## Si `collider` es un escombro suelto, posado o moviéndose.
func is_loose(collider: Object) -> bool:
	return collider is RigidBody3D or collider is StaticBody3D and _rubble.has(collider)


## Segundos que lleva quieto un cuerpo que todavía es rígido (0 si se mueve o ya está posado).
func rest_of(body: Variant) -> float:
	return float(_rest_time.get(body, 0.0))


const SHARE_CHECKS: int = 24


## En qué paso (par o impar) le toca a `body`.
static func _turn_of(body: Object) -> int:
	return (body.get_instance_id() >> 25 ^ body.get_instance_id()) & 1


func _update_debris(delta: float) -> void:
	var settled: Array[RigidBody3D] = []
	# JUG-330: con muchos, cada escombro se revisa uno de cada dos pasos (con el doble de tiempo).
	var shared := _debris.size() > SHARE_CHECKS
	var turn := Engine.get_physics_frames() & 1
	if shared:
		delta *= 2.0
	for body in _debris:
		if not is_instance_valid(body):
			settled.append(body)
			continue
		if shared and _turn_of(body) != turn:
			continue
		_age[body] = float(_age[body]) + delta
		physics.watch(body)
		var slow := body.linear_velocity.length() < SETTLE_SPEED and body.angular_velocity.length() < SETTLE_SPEED * 2.0
		_rest_time[body] = (float(_rest_time[body]) + delta) if (slow or body.sleeping) else 0.0
		if float(_rest_time[body]) == 0.0 and body.has_meta(&"next_look"):
			body.remove_meta(&"next_look")
		if float(_rest_time[body]) >= SETTLE_SECONDS and settled.size() < SETTLES_PER_STEP and float(_rest_time[body]) >= float(body.get_meta(&"next_look", 0.0)) or float(_age[body]) >= MAX_FALL_SECONDS or body.global_position.y < -50.0:
			settled.append(body)
	physics.break_hit()
	if settled.is_empty():
		return
	var navigation_changed := false
	var space := debris_root.get_world_3d().direct_space_state if debris_root != null and debris_root.is_inside_tree() else null
	for body in settled:
		if is_instance_valid(body) and body.is_queued_for_deletion():
			continue
		# JUG-110: quieto pero apoyado solo en algo que aún se mueve (u otra cosa que ya no está): sigue
		# siendo un cuerpo rígido (si pasa mucho rato así, se pulveriza).
		var alive := is_instance_valid(body) and body.global_position.y > -50.0
		var supported := not alive or space == null or _is_supported(space, body, _body_bounds(body))
		if supported and alive and float(_age[body]) < MAX_FALL_SECONDS * 2.0 and _is_tree_piece(body):
			# JUG-278: no se congela a mitad de la caída ni parado en equilibrio.
			var tipped := _is_upright(body)
			if tipped:
				body.angular_velocity = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized() * TOPPLE_SPIN
				# Sigue parado aunque se lo empujó: está recostado contra un tronco.
				if float(_age[body]) > MAX_FALL_SECONDS:
					_unhook(body)
			if tipped or float(_rest_time[body]) < SETTLE_SECONDS:
				_rest_time[body] = 0.0 if tipped else _rest_time[body]
				body.sleeping = false
				continue
		if supported and alive and (_push_board(body) or physics.sag(space, body)):
			continue
		if not supported and float(_age[body]) < MAX_FALL_SECONDS * 2.0:
			# JUG-312: el rato quieto sigue contando; si algo de verdad no lo sostiene, se mueve y vuelve a cero.
			body.set_meta(&"next_look", rest_of(body) + RETRY_SECONDS)
			body.sleeping = false
			_unhook(body)
			continue
		_debris.erase(body)
		if is_instance_valid(body):
			if alive and supported:
				navigation_changed = _make_rubble(body) or navigation_changed
			elif alive:
				pulverized += 1
			body.queue_free()
		_rest_time.erase(body)
		_age.erase(body)
		_crushed.erase(body)
		physics.forget(body)
	if navigation_changed:
		navigation_dirty.emit()


## El trozo quieto pasa a escombro estático en el mismo sitio: colisión en un StaticBody3D sin malla y el
## dibujo en RubbleField (o con sus propias mallas, si no es de cajas). Devuelve si cambia la navegación
## (escombro grande, en la capa del mundo).
func _make_rubble(body: RigidBody3D) -> bool:
	var rubble := StaticBody3D.new()
	rubble.name = "Rubble"
	var boxes: Array = body.get_meta(&"rubble_boxes", [])
	var color: Color = body.get_meta(&"rubble_color", Color.GRAY)
	var look: DebrisLook = body.get_meta(&"rubble_look", DebrisLook.plain(color))
	var largest := 0.0
	for child in body.get_children():
		if child is CollisionShape3D:
			var copy := child.duplicate() as CollisionShape3D
			rubble.add_child(copy)
			var shape := copy.shape as BoxShape3D
			largest = maxf(largest, maxf(shape.size.x, maxf(shape.size.y, shape.size.z)) if shape != null else 1.0)
		elif child.has_meta(TreeModels.MODEL_META):
			# JUG-277: la rama lleva datos por instancia: se muda la misma.
			body.remove_child(child)
			rubble.add_child(child)
		elif boxes.is_empty() and child is MeshInstance3D:
			rubble.add_child(child.duplicate())
	var big := largest >= SMALL_RUBBLE and not body.has_meta(&"rubble_small") and not _touches_vehicle(body)
	if body.has_meta(&"rubble_small"):
		rubble.set_meta(&"rubble_small", true)
	rubble.collision_layer = WORLD_LAYER if big else SMALL_RUBBLE_LAYER
	rubble.collision_mask = 0
	debris_root.add_child(rubble)
	rubble.global_transform = body.global_transform
	rubble.set_meta(&"rubble_aabb", _body_bounds(rubble))
	rubble.set_meta(&"rubble_source", boxes)
	rubble.set_meta(&"rubble_color", color)
	rubble.set_meta(&"rubble_look", look)
	rubble.set_meta(&"rubble_mass", body.mass)
	physics.settle(body, rubble)
	physics.load_house(debris_root.get_world_3d().direct_space_state if debris_root.is_inside_tree() else null, rubble)
	if big:
		_cover_of(rubble, rubble.get_meta(&"rubble_aabb"))
	if not boxes.is_empty():
		# JUG-110: hueco para sus cajas (se retiran los escombros más viejos).
		while rubble_field.free_slots() < boxes.size() and not _rubble.is_empty():
			_retire(_rubble.pop_front())
		_rubble_serial += 1
		var to_field := rubble_field.global_transform.affine_inverse() * body.global_transform
		var indices := PackedInt32Array()
		for entry: Array in boxes:
			indices.append(rubble_field.add_box(to_field * (entry[0] as Transform3D), entry[1], look, _rubble_serial))
		rubble.set_meta(&"rubble_boxes", indices)
		rubble.set_meta(&"rubble_id", _rubble_serial)
	_rubble.append(rubble)
	while _rubble.size() > MAX_RUBBLE:
		_retire(_rubble.pop_front())
	return big


## Si queda apoyado contra un vehículo: ahí no puede volverse un bloque fijo.
func _touches_vehicle(body: RigidBody3D) -> bool:
	if not body.is_inside_tree():
		return false
	var space := body.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = VEHICLE_LAYER
	query.margin = 0.05
	for child in body.get_children():
		var part := child as CollisionShape3D
		if part == null or part.shape == null:
			continue
		query.shape = part.shape
		query.transform = part.global_transform
		if not space.intersect_shape(query, 1).is_empty():
			return true
	return false


## Quita un escombro viejo (lo que tenía encima vuelve a caer).
func _retire(old: StaticBody3D) -> void:
	if not is_instance_valid(old):
		return
	disturb(old.get_meta(&"rubble_aabb", AABB(old.global_position - Vector3.ONE, Vector3.ONE * 2.0)))
	physics.unload(old)
	if old.get_parent() != null:
		old.get_parent().remove_child(old)
	if old.has_meta(&"rubble_boxes"):
		rubble_field.remove_boxes(old.get_meta(&"rubble_boxes"), int(old.get_meta(&"rubble_id")))
	old.queue_free()


## JUG-115: los cuerpos de escombro que están cayendo o volando (para que los soldados se aparten).
func falling_debris() -> Array[RigidBody3D]:
	var out: Array[RigidBody3D] = []
	for body in _debris:
		if is_instance_valid(body) and not body.freeze and body.linear_velocity.length() >= CRUSH_MIN_SPEED:
			out.append(body)
	return out


## Caja en el mundo de las formas de colisión (cajas) y mallas de `body`.
static func _body_bounds(body: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for child in body.get_children():
		var part := AABB()
		if child is CollisionShape3D and (child as CollisionShape3D).shape is BoxShape3D:
			var size := ((child as CollisionShape3D).shape as BoxShape3D).size
			part = (child as CollisionShape3D).global_transform * AABB(-size * 0.5, size)
		elif child is CollisionShape3D and (child as CollisionShape3D).shape != null:
			part = (child as CollisionShape3D).global_transform * (child as CollisionShape3D).shape.get_debug_mesh().get_aabb()
		elif child is MeshInstance3D and (child as MeshInstance3D).mesh != null and not child.has_meta(TreeModels.MODEL_META):
			part = (child as MeshInstance3D).global_transform * (child as MeshInstance3D).get_aabb()
		else:
			continue
		box = part if first else box.merge(part)
		first = false
	return box if not first else AABB(body.global_position - Vector3.ONE * 0.5, Vector3.ONE)
