class_name VehicleLab
extends Node3D

## JUG-211 (D449): laboratorio de vehículos del modo DEV. Un Bradley sobre un terreno de prueba con
## lomas, pozos, una fila de baches, un escalón y una zanja para ver la suspensión independiente.
## JUG-215: controles de RTS. Cámara táctica (WASD o flechas mover, Q/E girar, rueda zoom, clic central
## arrastrar girar); clic izquierdo selecciona el vehículo (o un rectángulo arrastrando), en el vacío
## deselecciona; clic derecho en el suelo = ir allí (VehicleDriver); Mayús + clic derecho = agregar
## punto de paso (ruta visible); Espacio = detener; Alt o Ctrl + clic derecho = apuntar y disparar
## al punto según la cadencia (VehicleGunner: un tiro o una ráfaga corta, luego la torreta vuelve al
## frente). El M242 de 25 mm (JUG-214) tira trazador con explosión chica, retroceso y vainas. La X
## suelta una explosión de verdad (ExplosionService → VehicleBlastDamage) en el mouse: cerca de una
## oruga la daña y puede cortarla.
## Otras teclas: C cámara (RTS libre / RTS siguiendo / artillero), T ruta/campo, F cadencia,
## 1/2/3 proyectil (82 mm, 120 mm, 155 mm), R reparar orugas, L límites del cañón, Esc menú.
## Las pruebas y capturas apagan `manual_control` y usan comandos directos (set_drive, aim_at…) o las
## órdenes públicas (select_vehicles, order_move, order_fire, order_stop). Geometría provisional.
## JUG-217: navegación de vehículos (VehicleNavigation): los conductores rodean casas, muros, árboles y
## bloques; la pista de obstáculos está al oeste (X −40 a −90, Z 10 a 90). `add_obstacle` agrega un
## bloque e invalida la navegación de esa zona (las rutas que pasan por ahí se recalculan). Varios
## seleccionados van en formación (VehicleFormation: línea de dos, cuña de tres o más, a 20 m) y se ceden
## el paso. HUD compacto: una línea de estado arriba, la ayuda de teclas plegada (F1 o «?») y un panel
## chico de selección abajo a la izquierda. Las teclas G y V quedan libres.
## JUG-225: B (o el botón del panel de selección) baja o sube la rampa trasera de los seleccionados (sin
## selección, del principal); a mitad de camino invierte. Pedir marcha con la rampa abajo la sube sola.
## JUG-226: daño por punto. El Bradley lleva tripulación (conductor, artillero, comandante) y pasajeros que son
## soldados del juego, sentados adentro. Tirador de prueba: 4 fusil, 5 12,7 mm, 6 25 mm HEI-T, 7 25 mm APDS-T,
## 8 30 mm; Z (o Alt + clic izquierdo) dispara desde la cámara al punto bajo el mouse (el ángulo es el de la
## cámara). P evacuar (otra vez: cancelar). R reparar orugas en el campo (lleva el tiempo de la ficha, quieto);
## Mayús+R arreglo instantáneo SOLO DEV. El aro de la torreta se repara solo en el taller (recuadro amarillo al
## noreste): entrar y quedarse quieto. Un renglón del HUD dice el daño y otro la tripulación.
## JUG-230: panel «Pruebas de impacto» (tecla I o el botón de la línea de estado), pensado para probar sin saber
## nada técnico: botones de arma (fusil, 12,7, 25 HEI-T, 25 APDS-T, 30 mm, RPG-7 PG-7VL, RPG-7 PG-7V; teclas 4–9 y 0),
## y con el panel abierto un clic izquierdo sobre el vehículo dispara ahí (mantener apretado: ráfaga a la cadencia
## del arma). El tirador se para a 50/100/150/200 m del punto, del lado de la cámara, y se ve (poste azul); o
## dispara desde la cámara. Botones DEV: encender fuego, detonar munición, explotar vehículo, reparar todo, nuevo
## Bradley, ver de cerca y viento (para el RPG). El renglón del último tiro va en el panel. El RPG vuela como cohete
## (RocketProjectiles: dos fases de empuje, viento con efecto veleta, gravedad, autodestrucción a 4,5 s, espoleta
## que falla rasante, contrachorro). Ctrl/Alt + clic derecho del Bradley propio ahora apunta también a otro
## vehículo (antes solo al suelo de atrás).

const BRADLEY: VehicleDefinition = preload("res://content/definitions/vehicles/bradley_m3a3.tres")
## JUG-291: BTR-82A del bando rojo.
const BTR: VehicleDefinition = preload("res://content/definitions/vehicles/btr_82a.tres")
const BTR_FACTION: String = "B"
## JUG-295: BMP-2M del bando rojo.
const BMP: VehicleDefinition = preload("res://content/definitions/vehicles/bmp_2m.tres")
const BMP_SPOT := Vector3(-20.0, 0.0, 12.0)
const BTR_SPOT := Vector3(-10.0, 0.0, 0.0)
var btr_cases: CaseEjector
const EXPLOSIVES: Array[ExplosiveDefinition] = [
	preload("res://content/definitions/weapons/explosive_mortar_82.tres"),
	preload("res://content/definitions/weapons/explosive_mortar_120.tres"),
	preload("res://content/definitions/weapons/explosive_artillery_155.tres"),
]
const EXPLOSIVE_NAMES: PackedStringArray = ["mortero 82 mm", "mortero 120 mm", "artillería 155 mm"]
const BOOT_SCENE: String = "res://game/boot/boot.tscn"
## JUG-226: tirador de prueba (teclas 4–8): ficha contra blindaje y explosivo del impacto (solo el 25 mm HEI-T).
const TEST_WEAPONS: Array[String] = [
	"res://content/definitions/vehicles/armor/ammo_rifle_ball.tres",
	"res://content/definitions/vehicles/armor/ammo_12_7_ap.tres",
	"res://content/definitions/vehicles/armor/ammo_25_hei.tres",
	"res://content/definitions/vehicles/armor/ammo_25_apds.tres",
	"res://content/definitions/vehicles/armor/ammo_30_ap.tres",
	"res://content/definitions/vehicles/armor/ammo_pg7vl_heat.tres",
	"res://content/definitions/vehicles/armor/ammo_pg7v_heat.tres",
]
const TEST_WEAPON_NAMES: PackedStringArray = ["fusil", "12,7 mm", "25 mm HEI-T", "25 mm APDS-T", "30 mm", "RPG-7 PG-7VL",
	"RPG-7 PG-7V"]
## JUG-230: cohetes del tirador de prueba (índice de TEST_WEAPONS → ficha del cohete).
const TEST_ROCKETS: Dictionary = {
	5: preload("res://content/definitions/weapons/rocket_pg7vl.tres"),
	6: preload("res://content/definitions/weapons/rocket_pg7v.tres"),
}
## JUG-230: tiros por segundo con el botón apretado (0: uno por clic). Fusil ametralladora ~600/min, M2 ~550/min,
## M242 ~200/min (cadencia baja), 2A42 ~300/min.
const TEST_RATES: PackedFloat32Array = [10.0, 9.0, 3.3, 3.3, 5.0, 0.0, 0.0]
## JUG-230: distancias del tirador visible (m), su altura sobre el suelo (m) y vientos para el RPG (m/s, hacia el este).
const TEST_DISTANCES: PackedFloat32Array = [50.0, 100.0, 150.0, 200.0]
const SHOOTER_HEIGHT: float = 1.6
const TEST_WINDS: PackedFloat32Array = [0.0, 4.0, 8.0]
## Entre dos RPG de prueba (s; la recarga real lleva varios segundos).
const RPG_COOLDOWN: float = 1.0
const HEI_25: ExplosiveDefinition = preload("res://content/definitions/vehicles/explosive_25mm_hei.tres")
const SOLDIER_SCENE: PackedScene = preload("res://game/units/soldier.tscn")
## Taller (aro de la torreta): centro.
const WORKSHOP_CENTER: Vector3 = Vector3(25.0, 0.0, 60.0)
const CREW_FACTION: String = "A"
## Lo que tocan los disparos de prueba: mundo, soldados, obstáculos, vehículos y torreta/rampa.
const TEST_SHOT_MASK: int = 1 | 2 | (1 << 6) | (1 << 7) | (1 << 9)
## Alcance del disparo de prueba (m). Con 1500 m un rayo vertical no tocaba nada (Jolt); el laboratorio mide menos.
const TEST_SHOT_RANGE: float = 500.0
const GROUND_SIZE: float = 200.0
const GROUND_CELL: float = 0.5
const BATTLE_SEED: int = 20261207
## Escalón: caja de 0,3 m de alto.
const STEP_BOX: AABB = AABB(Vector3(-6.0, 0.0, 16.0), Vector3(12.0, 0.3, 10.0))
## Zanja: en Z = TRENCH_Z, ancho y hondo.
const TRENCH_Z: float = -52.0
const TRENCH_WIDTH: float = 1.6
const TRENCH_DEPTH: float = 0.7
const TRENCH_HALF_LENGTH: float = 14.0
## Lomas: (x, z, alto, radio). Pozos: (x, z, hondo, radio).
const HILLS: Array[Vector4] = [Vector4(22.0, -22.0, 1.6, 6.0), Vector4(-24.0, -28.0, 2.6, 10.0), Vector4(30.0, 18.0, 1.0, 4.0)]
const HOLES: Array[Vector4] = [Vector4(-9.0, -12.0, 0.55, 1.4), Vector4(-9.0, -20.0, 0.5, 1.2), Vector4(-10.5, -28.0, 0.6, 1.5),
	Vector4(-8.0, -36.0, 0.45, 1.1)]
## Fila de baches de 0,25 m cada 2,5 m en X = BUMPS_X.
const BUMPS_X: float = 9.0
## Modos de cámara: 0–2 con la cámara del laboratorio (las capturas usan 0 y 1), 3–4 con la táctica.
const CAMERA_MODES: PackedStringArray = ["persecución", "costado (suspensión)", "artillero", "RTS libre", "RTS siguiendo"]
const CAMERA_CHASE: int = 0
const CAMERA_GUNNER: int = 2
const CAMERA_RTS: int = 3
const CAMERA_FOLLOW: int = 4
## La tecla C pasa por estos modos.
const CAMERA_CYCLE: Array[int] = [3, 4, 2]
const CLICK_THRESHOLD_PX: float = 6.0
## Un clic a menos de esto (px) del centro de un vehículo en pantalla lo selecciona.
const PICK_RADIUS_PX: float = 40.0
const SELECTION_COLOR: Color = Color(0.35, 1.0, 0.45)
## JUG-217: pista de obstáculos (al oeste, lejos de los carriles de las pruebas): [nombre, centro (x, z),
## tamaño (x, alto, z), giro en grados]. Casas y muros que no se pasan; los bloques de hormigón tampoco.
const OBSTACLE_COURSE: Array = [
	["HouseA", Vector2(-55.0, 30.0), Vector3(10.0, 5.0, 8.0), 0.0],
	["HouseB", Vector2(-78.0, 40.0), Vector3(8.0, 6.0, 12.0), 20.0],
	["LongWall", Vector2(-62.0, 58.0), Vector3(30.0, 2.5, 0.6), 0.0],
	["WallWestGate", Vector2(-84.0, 80.0), Vector3(12.0, 2.5, 0.6), 0.0],
	["WallEastGate", Vector2(-62.0, 80.0), Vector3(16.0, 2.5, 0.6), 0.0],
	["WallSide", Vector2(-90.0, 68.0), Vector3(0.6, 2.5, 24.0), 0.0],
	["BlockA", Vector2(-48.0, 14.0), Vector3(1.6, 1.6, 1.6), 0.0],
	["BlockB", Vector2(-52.0, 17.0), Vector3(1.6, 1.6, 1.6), 30.0],
	["BlockC", Vector2(-44.0, 19.0), Vector3(1.6, 1.6, 1.6), 0.0],
	["Shed", Vector2(-64.0, 12.0), Vector3(6.0, 3.0, 4.0), -15.0],
]
## Árboles grandes (x, z, radio del tronco): una fila apretada que no se pasa y algunos sueltos.
const TREES: Array[Vector3] = [Vector3(-44.0, 62.0, 0.4), Vector3(-44.0, 65.0, 0.4), Vector3(-44.0, 68.0, 0.4),
	Vector3(-44.0, 71.0, 0.4), Vector3(-44.0, 74.0, 0.4), Vector3(-44.0, 77.0, 0.4), Vector3(-68.0, 30.0, 0.5),
	Vector3(-60.0, 44.0, 0.45), Vector3(-86.0, 22.0, 0.5)]
const OBSTACLE_COLOR: Color = Color(0.62, 0.6, 0.56)
const HOUSE_COLOR: Color = Color(0.72, 0.66, 0.55)
## JUG-237: suelos del campo (ProceduralGround, shader del terreno de los mapas): 0 pasto seco de base, 1 manchas de pasto
## verde, 2 tierra en las huellas y en lo gastado, 3 barro en pozos y zanja. Pesos por vértice en COLOR.
const GROUND_LAYERS: PackedStringArray = ["proc_dry_grass", "proc_grass", "proc_dirt_road", "proc_mud"]
const GROUND_SHADER: Shader = preload("res://game/maps/terrain_layers.gdshader")
## JUG-237: alrededor del campo de ±GROUND_SIZE/2 sigue el mismo suelo, solo dibujado (sin colisión ni navegación),
## hasta ±SKIRT_HALF m en celdas de SKIRT_CELL m, para que no se vea el borde ni el vacío debajo.
const SKIRT_HALF: float = 1000.0
const SKIRT_CELL: float = 20.0
## JUG-237: cortinas de árboles (lesopolosas) entre campos, afuera del campo de pruebas, solo dibujadas: [x0, z0, x1, z1].
const TREE_BELTS: Array[Vector4] = [Vector4(138.0, -420.0, 138.0, 420.0), Vector4(-420.0, 152.0, 420.0, 152.0),
	Vector4(-420.0, -175.0, 420.0, -175.0), Vector4(-160.0, -420.0, -160.0, 420.0), Vector4(-420.0, 420.0, 420.0, 440.0)]
## Árboles por metro de cortina (dos hileras desparejas).
const TREE_BELT_SPACING_M: float = 4.0
## Lado de los trozos de las cortinas (m).
const TREE_CHUNK_M: float = 100.0
const TREE_SEED: int = 20261210

## JUG-237: suelo, anillo exterior y árboles armados una vez por proceso (son siempre iguales): las pruebas abren el
## laboratorio muchas veces.
static var _scenery_cache: Dictionary = {}
static var _ground_noise: FastNoiseLite

var registry := EntityRegistry.new()
var clock := SimulationClock.new()
var damage := DamageService.new()
var explosions := ExplosionService.new()
var blast_damage := VehicleBlastDamage.new()
var vehicle: TrackedVehicle
## Todos los vehículos, los seleccionados y el conductor y artillero de cada uno.
var vehicles: Array[TrackedVehicle] = []
var selected: Array[TrackedVehicle] = []
var drivers: Dictionary[TrackedVehicle, VehicleDriver] = {}
var gunners: Dictionary[TrackedVehicle, VehicleGunner] = {}
## Lugares de la última orden de movimiento (uno por seleccionado).
var last_spots := PackedVector3Array()
## Cámara del laboratorio (persecución, costado, artillero; las capturas la colocan) y cámara táctica.
var camera := Camera3D.new()
var tactical: TacticalCamera
var camera_mode: int = CAMERA_RTS
var explosive_index: int = 2
## Último punto apuntado con el mouse (mundo) o null.
var aim_point: Variant = null
## Si el teclado y el mouse mandan (las pruebas y capturas lo apagan para dar comandos directos).
var manual_control: bool = true
## Sonido de disparos y explosiones (las pruebas lo apagan antes de agregar el laboratorio).
var with_sound: bool = true
## Si la cámara la coloca otro (capturas): el laboratorio no la mueve.
var camera_locked: bool = false
var sound: SoundService
## JUG-316: la hora del día y su panel (O).
var day: DayCycle
var day_panel: DayPanel
## Proyectiles del arma y vainas (compartidos por los vehículos del laboratorio).
var projectiles := VehicleProjectiles.new()
var cases := CaseEjector.new()
## JUG-216: humo de la pantalla del Bradley (vista) y su dibujo volumétrico (con GPU).
var smoke := SmokeService.new()
var smoke_volumes := SmokeVolumes.new()
var solids := SolidField.new()
## JUG-217: navegación de los vehículos del laboratorio, dibujo de órdenes y obstáculos agregados.
var navigation := VehicleNavigation.new()
## JUG-257: navmesh de los soldados (los que bajan del vehículo): suelo, escalón, pista de obstáculos y bloques
## agregados. Se hornea en un hilo; `soldier_navigation_ready` avisa cuando el mapa ya lo tiene.
var soldier_navigation := NavigationRegion3D.new()
var soldier_navigation_ready: bool = false
var _soldier_navigation_dirty: bool = false
const SOLDIER_NAV_GROUP: StringName = &"vehicle_lab_soldier_nav"
const SOLDIER_NAV_CELL_HEIGHT: float = 0.1
const SOLDIER_NAV_MAX_CLIMB: float = 0.2
var view := VehicleOrderView.new()
var obstacles: Array[StaticBody3D] = []
## JUG-226: ocupantes por vehículo: −1 según el modo (con mando manual tripulación y 8 pasajeros; las pruebas,
## nadie), 0 nadie, 3 solo tripulación, 3 + n con n pasajeros.
var crew_size: int = -1
var test_weapon_index: int = 3
var workshop: VehicleWorkshop
var damage_effects: VehicleDamageEffects
var soldiers: Array[Soldier] = []
var last_test_shot: Dictionary = {}
## JUG-230: cohetes (RPG) del tirador de prueba y estado del panel de pruebas de impacto.
var rockets := RocketProjectiles.new()
## JUG-286: misiles TOW en vuelo, y si el próximo clic derecho marca su blanco.
var missiles := MissileProjectiles.new()
var missile_aiming: bool = false
var _missile_button: Button
var test_mode: bool = false
var test_from_camera: bool = false
var test_distance_index: int = 1
var test_wind_index: int = 0
## Dónde se paró el tirador en el último disparo (mundo) y último vehículo tocado (los botones DEV actúan sobre él).
var shooter_position: Vector3 = Vector3.INF
var last_test_vehicle: TrackedVehicle
var test_shots_fired: int = 0
## JUG-233: vehículos invencibles (VehicleDamageModel.invulnerable): reciben todo lo que se ve de los impactos pero
## ningún daño. Vale para todos los del laboratorio y para los que se agreguen.
var test_invulnerable: bool = false
var _burst_held: bool = false
var _burst_screen := Vector2.ZERO
var _burst_timer: float = 0.0
var _last_rpg_ms: int = -100000
var _test_panel: PanelContainer
var _test_button: Button
var _test_result: Label
var _weapon_buttons: Array[Button] = []
var _source_button: Button
var _distance_button: Button
var _wind_button: Button
var _invulnerable_button: Button
var _shooter_marker: MeshInstance3D

var _world := Node3D.new()
var _effects := Node3D.new()
var _orbit_yaw: float = 0.6
var _orbit_pitch: float = 0.45
var _orbit_distance: float = 16.0
var _dragging: bool = false
## Selección: clic izquierdo apretado, dónde empezó y si ya es un rectángulo.
var _left_down: bool = false
var _left_start := Vector2.ZERO
var _rect_dragging: bool = false
var _drag_rect: ColorRect
## Acciones del jugador que necesitan el espacio físico: se resuelven en el paso de física.
var _pending: Array[Dictionary] = []
var _last_order: String = ""
## HUD compacto (JUG-217): línea de estado, ayuda plegable y panel de selección.
var _hud_label: Label
## JUG-253: panel de daño del vehículo enfocado (a la derecha del panel de selección).
var damage_panel: VehicleDamagePanel
var _dismount_button: Button
var _escort_button: Button
var _status_label: Label
var _help_panel: PanelContainer
var _help_button: Button
var _selection_panel: PanelContainer
var _repair_button: Button
var _coax_button: Button
var _door_button: Button
var _ramp_button: Button
var _evacuate_button: Button
var _aim_marker: MeshInstance3D
var _last_blast: String = ""
var _shake: float = 0.0
var _shake_rng := RandomNumberGenerator.new()


func _ready() -> void:
	_world.name = "World"
	add_child(_world)
	_effects.name = "Effects"
	add_child(_effects)
	for service: Node in [registry, clock, damage, explosions, blast_damage]:
		add_child(service)
	registry.name = "EntityRegistry"
	clock.name = "SimulationClock"
	damage.name = "DamageService"
	explosions.name = "ExplosionService"
	blast_damage.name = "VehicleBlastDamage"
	damage.setup(registry)
	explosions.setup(registry, damage, null, clock, _world, _effects)
	explosions.reseed(BATTLE_SEED)
	blast_damage.setup(explosions)
	explosions.exploded.connect(_on_exploded)
	_build_ground()
	_build_step()
	_build_obstacle_course()
	_bake_soldier_navigation()
	var half := GROUND_SIZE * 0.5
	navigation.setup(get_world_3d(), Rect2(-half, -half, GROUND_SIZE, GROUND_SIZE),
		func(x: float, z: float) -> float: return ground_height(x, z))
	view.name = "OrderView"
	view.ground_height = func(x: float, z: float) -> float: return ground_height(x, z)
	_effects.add_child(view)
	projectiles.name = "VehicleProjectiles"
	projectiles.explosions = explosions
	_world.add_child(projectiles)
	cases.name = "Cases"
	_world.add_child(cases)
	if BRADLEY.main_gun != null:
		cases.setup(BRADLEY.main_gun, VehicleRig.build(BRADLEY, null).case_scene)
	solids.setup(_world, 1)
	# Sin presupuesto, el primer trozo de SolidField (brasas, chispas) se arma de una vez: pico de ~500 ms.
	solids.frame_budget_usec = Lab.SOLID_BUDGET_USEC
	smoke_volumes.name = "SmokeVolumes"
	_world.add_child(smoke_volumes)
	smoke_volumes.setup(solids)
	smoke.name = "SmokeService"
	add_child(smoke)
	smoke.setup(clock)
	# JUG-224: las chispas de los impactos del 25 mm chocan con lo sólido (con presupuesto por cuadro), y con GPU
	# las explosiones echan polvo y humo en el fluido, como en el juego (lab.gd). ExplosionService sigue sin lo
	# sólido aquí: armar sus trozos en la primera explosión costaba ~0,6 s de una vez (test_vehicles, ráfaga).
	projectiles.impact_effect.solids = solids
	if not smoke_volumes.volumes.is_empty():
		smoke.visual_sink = smoke_volumes.add_smoke_grenade
		smoke.drift = SmokeFluid.DEFAULT_WIND * SmokeFluid.WHITE_DRIFT
		explosions.smoke = smoke_volumes
		ExplosionEffect.volumetric_smoke = true
	_build_damage_services()
	rockets.name = "Rockets"
	rockets.explosions = explosions
	rockets.registry = registry
	rockets.damage = damage
	rockets.clock = clock
	rockets.wind_varies = false
	_world.add_child(rockets)
	rockets.detonated.connect(_on_rocket_detonated)
	missiles.name = "Missiles"
	missiles.explosions = explosions
	missiles.registry = registry
	missiles.damage = damage
	missiles.clock = clock
	if not smoke_volumes.volumes.is_empty():
		missiles.smoke_volumes = smoke_volumes
	_world.add_child(missiles)
	rockets.grazed.connect(_on_rocket_grazed)
	vehicle = spawn_vehicle(Vector3(0.0, 0.0, 0.0), 0.0, "BRADLEY-1")
	if manual_control:
		spawn_vehicle(BTR_SPOT, 0.0, "BTR-1", BTR)
		spawn_vehicle(BMP_SPOT, 0.0, "BMP-1", BMP)
	camera.name = "Camera"
	camera.far = 2000.0
	camera.fov = 60.0
	add_child(camera)
	camera.current = true
	_build_tactical_camera()
	_build_aim_marker()
	_build_hud()
	day = DayCycle.attach(self, clock, scene_file_path)
	day_panel = DayPanel.attach(self, day)
	LightShafts.attach(self, day)
	if manual_control:
		var first: Array[TrackedVehicle] = [vehicle]
		select_vehicles(first)
	if with_sound:
		sound = SoundService.new()
		sound.name = "SoundService"
		add_child(sound)
		sound.setup(null)
		sound.connect_explosions(explosions)
		# JUG-251: vehículos (disparo, motor, orugas, lanzahumos, daño) y salida del RPG-7.
		sound.connect_rockets(rockets)
		for each in vehicles:
			sound.register_vehicle(each)


## Agrega un vehículo apoyado en el terreno en `point` (la altura se toma del terreno).
func spawn_vehicle(point: Vector3, yaw: float, id: String, definition: VehicleDefinition = BRADLEY) -> TrackedVehicle:
	var spawned := TrackedVehicle.create(definition, id)
	_world.add_child(spawned)
	spawned.debris_parent = _world
	spawned.place_on_ground(Vector3(point.x, ground_height(point.x, point.z), point.z), yaw)
	blast_damage.register(spawned)
	if spawned.gun != null:
		spawned.gun.projectiles = projectiles
		spawned.gun.cases = cases if definition == BRADLEY else _btr_case_ejector(spawned)
		spawned.gun.fired.connect(_on_fired.bind(spawned))
	for extra in spawned.extra_guns():
		extra.projectiles = projectiles
	if spawned.missile_launcher != null:
		spawned.missile_launcher.projectiles = missiles
		spawned.missile_launcher.registry = registry
		spawned.missile_launcher.faction_id = CREW_FACTION if definition == BRADLEY else BTR_FACTION
		missiles.warm_up(spawned.missile_launcher.definition)
		spawned.missile_launcher.refused.connect(func(reason: String) -> void: _last_order = "%s: %s" % [definition.missile.short_name, reason])
		spawned.missile_launcher.impacted.connect(func(result: Dictionary) -> void: _last_order = "%s: %s" % [definition.missile.short_name, result.get("outcome_name", "impacto")])
	spawned.set_smoke_services(smoke, smoke_volumes if not smoke_volumes.volumes.is_empty() else null)
	vehicles.append(spawned)
	if sound != null:
		sound.register_vehicle(spawned)
	var driver := VehicleDriver.attach(spawned, navigation)
	navigation.vehicles.append(spawned)
	drivers[spawned] = driver
	driver.arrived.connect(func(_point: Vector3) -> void: _last_order = "%s llegó" % spawned.entity_id)
	driver.stuck.connect(func(_point: Vector3, reason: String) -> void: _last_order = "%s atascado: %s" % [spawned.entity_id, reason])
	gunners[spawned] = VehicleGunner.attach(spawned)
	# JUG-226: daño por punto: taller y tripulación.
	if spawned.damage_model != null:
		spawned.damage_model.workshops.append(workshop)
		spawned.damage_model.reseed(hash("%s:%d" % [id, BATTLE_SEED]))
		spawned.damage_model.invulnerable = test_invulnerable
		spawned.crew.evacuation_finished.connect(func(outcome: String) -> void: _last_order = "%s evacuación %s" % [id, outcome])
		var occupants := crew_size if crew_size >= 0 else (3 + definition.passenger_capacity if manual_control else 0)
		if occupants > 0:
			man_vehicle(spawned, occupants)
	return spawned


func _btr_case_ejector(v: TrackedVehicle) -> CaseEjector:
	if btr_cases == null:
		btr_cases = CaseEjector.new()
		btr_cases.name = "BtrCases"
		_world.add_child(btr_cases)
		btr_cases.setup(v.definition.main_gun, v.rig.case_scene)
	return btr_cases


## JUG-293 DEV: rompe la rueda menos dañada del vehículo de ruedas elegido (o el último). `stage` −1: la pincha. Devuelve cuál.
func dev_wheel(stage: int) -> int:
	var chosen: TrackedVehicle = null
	for v in _command_targets():
		if v.tires != null:
			chosen = v
	for v in vehicles:
		if chosen == null and is_instance_valid(v) and v.tires != null:
			chosen = v
	if chosen == null:
		_last_order = "no hay vehículo de ruedas: «Nuevo BTR-82A»"
		return -1
	var best := -1
	for i in chosen.tires.tires.size():
		if chosen.tires.stage(i) < maxi(stage, 1) and (stage >= 0 or chosen.tires.tires[i].holes == 0) \
				and (best < 0 or chosen.tires.stage(i) > chosen.tires.stage(best)):
			best = i
	if best < 0:
		_last_order = "%s: no quedan ruedas para eso" % chosen.entity_id
		return -1
	if stage < 0:
		for k in 4:
			chosen.tires.puncture(best)
	else:
		var out := chosen.global_transform.basis.x * signf(chosen.road_wheels[best].center.x)
		chosen.tires.set_stage(best, stage, out * 1.5 + Vector3.UP if stage == VehicleTires.Stage.LOST else Vector3.ZERO)
	_last_order = "%s: rueda %d %s" % [chosen.entity_id, best + 1, chosen.tires.describe(best)]
	return best


## JUG-291: agrega un BTR-82A al costado izquierdo (los siguientes, en fila hacia adelante).
func spawn_btr() -> TrackedVehicle:
	var n := 0
	for v in vehicles:
		n += 1 if v.definition == BTR else 0
	var spawned := spawn_vehicle(BTR_SPOT + Vector3(0.0, 0.0, -14.0 * n), 0.0, "BTR-%d" % (n + 1), BTR)
	last_test_vehicle = spawned
	_last_order = "nuevo BTR: %s" % spawned.entity_id
	return spawned


## JUG-295: agrega un BMP-2M al costado izquierdo, con el frente libre para sus misiles.
func spawn_bmp() -> TrackedVehicle:
	var n := 0
	for v in vehicles:
		n += 1 if v.definition == BMP else 0
	var spawned := spawn_vehicle(BMP_SPOT + Vector3(-10.0 * n, 0.0, 0.0), 0.0, "BMP-%d" % (n + 1), BMP)
	last_test_vehicle = spawned
	_last_order = "nuevo BMP: %s" % spawned.entity_id
	return spawned


## JUG-291: cambia de arma (pesada o coaxial) y de puerta los seleccionados que las tienen.
func cycle_weapon() -> void:
	for v in _command_targets():
		if v.weapon_choices() > 1:
			gunners[v].cancel()
			v.cycle_weapon()


func cycle_doors() -> void:
	for v in _command_targets():
		if v.ramp is VehicleSideDoors:
			var doors := v.ramp as VehicleSideDoors
			doors.set_door_mode((doors.door_mode + 1) % VehicleSideDoors.MODE_NAMES.size())


## JUG-226: sube `count` soldados del bando azul: tripulación primero (conductor, artillero, comandante) y
## pasajeros después. Devuelve los soldados.
func man_vehicle(v: TrackedVehicle, count: int) -> Array[Soldier]:
	var list: Array[Soldier] = []
	if v.crew == null:
		return list
	var roles := v.crew.roles()
	for i in mini(count, roles.size()):
		var soldier: Soldier = SOLDIER_SCENE.instantiate()
		soldier.faction_id = CREW_FACTION if v.definition == BRADLEY else BTR_FACTION
		soldier.entity_id = registry.register(soldier, soldier.faction_id)
		soldier.name = soldier.entity_id
		soldier.position = v.global_position + Vector3(0.0, 0.5, 0.0)
		_world.add_child(soldier)
		soldier.setup_combat(clock, damage, hash("%s:%d" % [soldier.entity_id, BATTLE_SEED]))
		v.crew.mount(soldier, roles[i])
		soldiers.append(soldier)
		list.append(soldier)
	return list


## JUG-226: disparo de prueba con la munición `weapon_index` (TEST_WEAPONS) de `from` hacia `to` (mundo). Si toca un
## vehículo lo resuelve su modelo de daño; el 25 mm HEI-T además estalla (salvo que rebote). Devuelve el resultado.
func test_shot(from: Vector3, to: Vector3, weapon_index: int = -1) -> Dictionary:
	var index := test_weapon_index if weapon_index < 0 else weapon_index
	test_shots_fired += 1
	if TEST_ROCKETS.has(index):
		# JUG-230: el RPG vuela como cohete (el resultado llega al tocar: `rockets.last_result`).
		var definition: RocketDefinition = TEST_ROCKETS[index]
		rockets.fire(definition, from, RocketProjectiles.aim_direction(definition, from, to), "TIRADOR")
		last_test_shot = {"hit": false, "weapon": TEST_WEAPON_NAMES[index], "rocket": true}
		return last_test_shot
	var profile := ArmorPenetration.by_path(TEST_WEAPONS[index])
	var direction := (to - from).normalized()
	var query := PhysicsRayQueryParameters3D.create(from, from + direction * TEST_SHOT_RANGE, TEST_SHOT_MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	last_test_shot = {"hit": not hit.is_empty(), "weapon": TEST_WEAPON_NAMES[index]}
	if hit.is_empty():
		return last_test_shot
	var target := TrackedVehicle.of_collider(hit["collider"])
	var point: Vector3 = hit["position"]
	if target != null and target.damage_model != null:
		last_test_shot = target.damage_model.resolve_ray_hit(hit, direction, profile, from.distance_to(point), "TIRADOR")
		last_test_shot["weapon"] = TEST_WEAPON_NAMES[index]
		last_test_shot["hit"] = true
		last_test_vehicle = target
	if profile.kind == ArmorPenetration.Kind.HEI and int(last_test_shot.get("outcome", -1)) != VehicleDamageModel.Outcome.RICOCHET:
		# JUG-233: contra la chapa de un vehículo no hay explosión de suelo (sin tierra ni polvo; la dibuja el daño).
		explosions.detonate(HEI_25, point - direction * 0.05 - Vector3.UP * ExplosionService.ORIGIN_LIFT, "TIRADOR",
			target != null)
		# JUG-239: fuera del vehículo (suelo, árbol) el destello y las chispas los dibuja ShellImpactEffect, como con
		# un tiro del cañón (VehicleProjectiles).
		if target == null and projectiles != null and projectiles.impact_effect != null:
			projectiles.impact_effect.play(point, hit["normal"], direction, HeBurstFx.surface_of(hit["collider"], point, explosions))
	return last_test_shot


## JUG-226: evacuar los seleccionados (o el principal); si alguno ya evacúa, se cancela en todos. Devuelve si empezó.
## JUG-257: U: si quedan pasajeros adentro, desembarcan en abanico; si no, los de afuera suben. Devuelve cuántos.
func order_dismount_or_embark() -> int:
	var total := 0
	var any_inside := false
	for v in _command_targets():
		if v.crew == null:
			continue
		for role: String in v.crew.occupants:
			if role.begins_with("passenger_") and v.crew.is_capable(role):
				any_inside = true
	for v in _command_targets():
		if v.crew == null:
			continue
		total += v.crew.dismount() if any_inside else v.crew.embark()
	_last_order = "%s (%d)" % ["desembarcar" if any_inside else "embarcar", total]
	return total


## JUG-257: H: los de afuera siguen al vehículo detrás en dos filas (o se quedan en sus puestos).
func toggle_escort() -> bool:
	var on := true
	for v in _command_targets():
		if v.crew != null:
			on = not v.crew.dismount_group.escort_enabled
			break
	for v in _command_targets():
		if v.crew != null:
			v.crew.dismount_group.escort_enabled = on
	_last_order = "escolta %s" % ("sí: lo siguen detrás en dos filas" if on else "no: se quedan en sus puestos")
	return on


func order_evacuate() -> bool:
	var targets := _command_targets()
	var any_evacuating := false
	for v in targets:
		if v.crew != null and v.crew.is_evacuating():
			any_evacuating = true
	var count := 0
	for v in targets:
		if any_evacuating:
			if v.cancel_evacuation():
				count += 1
		elif v.evacuate():
			count += 1
	if any_evacuating:
		_last_order = "evacuación cancelada (%d)" % count
	else:
		_last_order = "evacuar (%d)" % count if count > 0 else "nadie puede evacuar"
	return count > 0 and not any_evacuating


func _build_damage_services() -> void:
	workshop = VehicleWorkshop.new()
	workshop.name = "Workshop"
	workshop.position = Vector3(WORKSHOP_CENTER.x, ground_height(WORKSHOP_CENTER.x, WORKSHOP_CENTER.z), WORKSHOP_CENTER.z)
	_world.add_child(workshop)
	# El dibujo de daños (JUG-227, uno por mapa): chispas, marcas, fuego, deflagración, quemado.
	damage_effects = VehicleDamageEffects.new()
	damage_effects.name = "VehicleDamageEffects"
	if not smoke_volumes.volumes.is_empty():
		damage_effects.smoke_volumes = smoke_volumes
	damage_effects.solids = solids
	_world.add_child(damage_effects)
	blast_damage.set_effects(damage_effects)


# --- Órdenes (también para pruebas y capturas) ----------------------------------------------

func select_vehicles(list: Array[TrackedVehicle], additive: bool = false) -> void:
	if not additive:
		selected.clear()
	for v in list:
		if not selected.has(v):
			selected.append(v)


## Mueve los seleccionados a `point` (con `queue`, lo agrega como punto de paso). JUG-217: varios
## vehículos van en formación (VehicleFormation), cada uno a su lugar; la ruta la calcula la navegación.
## Devuelve si alguno recibió la orden; los lugares quedan en `last_spots`.
func order_move(point: Vector3, queue: bool = false) -> bool:
	if selected.is_empty():
		return false
	last_spots = VehicleFormation.order_move(selected, drivers, point, queue,
		func(x: float, z: float) -> float: return ground_height(x, z))
	_last_order = "%s: %s%s" % ["punto de paso" if queue else "ir", _format_point(point),
		" (formación de %d)" % selected.size() if selected.size() > 1 else ""]
	return true


## JUG-257: navmesh de soldados con los colisionadores estáticos del mundo (capa 1) y de obstáculos (capa 7), como
## los laboratorios de infantería (Lab._bake_navigation). Los vehículos (RigidBody3D) no entran: los soldados los
## rodean con la evitación y el grupo de desembarco.
func _bake_soldier_navigation() -> void:
	var nav_mesh := NavigationMesh.new()
	nav_mesh.agent_radius = Lab.AGENT_RADIUS
	nav_mesh.agent_height = ceilf(Lab.AGENT_HEIGHT / SOLDIER_NAV_CELL_HEIGHT) * SOLDIER_NAV_CELL_HEIGHT
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.geometry_collision_mask = Lab.WORLD_LAYER_MASK | MapObjectBuilder.OBSTACLE_LAYER
	nav_mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_WITH_CHILDREN
	nav_mesh.geometry_source_group_name = SOLDIER_NAV_GROUP
	nav_mesh.edge_max_length = Lab.NAVIGATION_EDGE_MAX_LENGTH
	# El escalón de 0,3 m no lo sube un soldado caminando (lo trababa): que la ruta lo rodee. Hace falta una celda
	# baja para distinguir 0,2 de 0,3 m.
	nav_mesh.cell_height = SOLDIER_NAV_CELL_HEIGHT
	nav_mesh.agent_max_climb = SOLDIER_NAV_MAX_CLIMB
	NavigationServer3D.map_set_cell_height(get_world_3d().navigation_map, SOLDIER_NAV_CELL_HEIGHT)
	_world.add_to_group(SOLDIER_NAV_GROUP)
	soldier_navigation.name = "SoldierNavigation"
	soldier_navigation.navigation_mesh = nav_mesh
	add_child(soldier_navigation)
	soldier_navigation.bake_finished.connect(_on_soldier_navigation_baked)
	_rebake_soldier_navigation()


## La región lee la geometría en el hilo principal (unos 20 ms) y hornea en otro hilo (unos 250 ms). Un cambio a
## mitad de horneado vuelve a hornear al terminar.
func _rebake_soldier_navigation() -> void:
	if soldier_navigation.is_baking():
		_soldier_navigation_dirty = true
		return
	soldier_navigation.bake_navigation_mesh(true)


func _on_soldier_navigation_baked() -> void:
	if _soldier_navigation_dirty:
		_soldier_navigation_dirty = false
		soldier_navigation.bake_navigation_mesh(true)
		return
	soldier_navigation_ready = true


## JUG-217: agrega un bloque (obstáculo) e invalida la navegación de su zona: las rutas que pasan por
## ahí se recalculan. `point`: centro de la base sobre el terreno.
func add_obstacle(point: Vector3, size: Vector3, yaw_degrees: float = 0.0, obstacle_name: String = "Obstacle") -> StaticBody3D:
	var body := _add_box_body(obstacle_name, Vector3(point.x, ground_height(point.x, point.z), point.z), size, yaw_degrees, OBSTACLE_COLOR)
	navigation.invalidate_area(_body_box(body, size))
	_rebake_soldier_navigation()
	return body


## Quita un obstáculo agregado e invalida la navegación de su zona.
func remove_obstacle(body: StaticBody3D) -> void:
	if not obstacles.has(body):
		return
	obstacles.erase(body)
	var size: Vector3 = body.get_meta("size")
	navigation.invalidate_area(_body_box(body, size))
	body.get_parent().remove_child(body)
	body.queue_free()
	_rebake_soldier_navigation()


## Los seleccionados apuntan a `point` y disparan según su cadencia.
func order_fire(point: Vector3) -> bool:
	if selected.is_empty():
		return false
	for v in selected:
		gunners[v].fire_at(point)
	aim_point = point
	_last_order = "fuego sobre %s" % _format_point(point)
	return true


## JUG-286: levanta el TOW de los seleccionados y espera el clic derecho sobre el blanco; otra vez, cancela.
func toggle_missile_aim() -> bool:
	missile_aiming = not missile_aiming and not selected.is_empty()
	for v in selected:
		if v.missile_launcher == null:
			continue
		if missile_aiming:
			drivers[v].stop()
			v.missile_launcher.raise()
		elif v.missile_launcher.missile == null:
			gunners[v].cancel()
			v.missile_launcher.stow()
	_last_order = "Misil: clic derecho sobre el blanco (M cancela)" if missile_aiming else "misil cancelado"
	return missile_aiming


## JUG-286: un misil del primer seleccionado que puede, contra `target` o el punto.
func order_missile(point: Vector3, target: TrackedVehicle = null) -> bool:
	missile_aiming = false
	var reason := "ningún vehículo con misiles"
	var follower: TrackedVehicle = null
	for v in selected:
		if v.missile_launcher == null:
			continue
		reason = v.missile_launcher.refusal_for(point, target)
		if reason.is_empty():
			drivers[v].stop()
			_last_order = "misil sobre %s" % (target.entity_id if target != null else _format_point(point))
			return gunners[v].fire_missile(point, target)
		if follower == null:
			follower = v
	if follower != null and target != null:
		gunners[follower].follow(target)
	_last_order = "Misil: %s" % reason
	return false


## JUG-216: salva de granadas de humo de los seleccionados (o del principal). Devuelve cuántos dispararon.
func order_smoke() -> int:
	var fired := 0
	for v in _command_targets():
		if v.smoke_launcher != null and v.fire_smoke_grenades():
			fired += 1
	_last_order = "salva de humo (%d)" % fired if fired > 0 else "sin granadas de humo listas"
	return fired


## JUG-216: prende el humo de motor si alguno lo tenía apagado; si no, lo apaga.
func order_engine_smoke() -> bool:
	var turn_on := false
	for v in _command_targets():
		if v.smoke_launcher != null and not v.smoke_launcher.engine_smoke_on:
			turn_on = true
	for v in _command_targets():
		if v.smoke_launcher != null:
			v.set_engine_smoke(turn_on)
	_last_order = "humo de motor %s" % ("prendido" if turn_on else "apagado")
	return turn_on


## JUG-225: baja la rampa trasera si alguno de los seleccionados (o el principal) la tiene cerrada o subiendo;
## si no, la sube en todos. Devuelve true si ahora bajan.
func order_ramp() -> bool:
	var targets := _command_targets()
	var lower := false
	for v in targets:
		if v.ramp != null and (v.ramp.is_closed() or v.ramp.state == VehicleRamp.State.RAISING):
			lower = true
	var count := 0
	for v in targets:
		if v.ramp != null and (v.open_ramp() if lower else v.close_ramp()):
			count += 1
	_last_order = "%s rampa (%d)" % ["bajar" if lower else "subir", count] if count > 0 else "sin rampa para mover"
	return lower


## Los seleccionados se detienen y dejan de disparar.
func order_stop() -> void:
	for v in selected:
		drivers[v].stop()
		gunners[v].cancel()
	if not selected.is_empty():
		_last_order = "detenerse"


## Altura del terreno (sin el escalón) en (x, z).
static func ground_height(x: float, z: float) -> float:
	var h := 0.0
	for hill in HILLS:
		var d2 := (Vector2(x, z) - Vector2(hill.x, hill.y)).length_squared()
		h += hill.z * exp(-d2 / (hill.w * hill.w))
	for hole in HOLES:
		var d2 := (Vector2(x, z) - Vector2(hole.x, hole.y)).length_squared()
		h -= hole.z * exp(-d2 / (hole.w * hole.w))
	# Baches: lomitos de 0,25 m a lo ancho de un carril.
	if absf(x - BUMPS_X) < 2.5 and z < -8.0 and z > -40.0:
		var phase := fposmod(z, 2.5) / 2.5
		h += 0.25 * maxf(0.0, sin(phase * TAU)) * smoothstep(2.5, 1.8, absf(x - BUMPS_X))
	# Zanja con bordes suaves.
	if absf(x) < TRENCH_HALF_LENGTH:
		var across := absf(z - TRENCH_Z)
		var ends := smoothstep(TRENCH_HALF_LENGTH, TRENCH_HALF_LENGTH - 1.0, absf(x))
		h -= TRENCH_DEPTH * smoothstep(TRENCH_WIDTH * 0.5 + 0.25, TRENCH_WIDTH * 0.5 - 0.1, across) * ends
	return h


func _physics_process(_delta: float) -> void:
	# Clics y teclas que necesitan rayos: aquí, donde las consultas al espacio físico son seguras.
	_step_burst(_delta)
	var actions := _pending.duplicate()
	_pending.clear()
	for action in actions:
		_resolve(action)


func _process(delta: float) -> void:
	_shake = maxf(0.0, _shake - delta * 0.25)
	if manual_control and _is_rts_mode():
		var direction := Vector2.ZERO
		if Input.is_physical_key_pressed(KEY_UP):
			direction.y -= 1.0
		if Input.is_physical_key_pressed(KEY_DOWN):
			direction.y += 1.0
		if Input.is_physical_key_pressed(KEY_LEFT):
			direction.x -= 1.0
		if Input.is_physical_key_pressed(KEY_RIGHT):
			direction.x += 1.0
		tactical.pan(direction, delta)
	_place_camera()
	var active := active_camera()
	if sound != null:
		sound.set_listener_point(active.global_position, 0.0, active.global_rotation.y)
	view.update_view(vehicles, selected, drivers)
	_update_aim_marker()
	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if not manual_control:
		return
	var button := event as InputEventMouseButton
	if button != null:
		_on_mouse_button(button)
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		if _burst_held:
			_burst_screen = motion.position
		if _dragging:
			_orbit_yaw -= motion.relative.x * 0.006
			_orbit_pitch = clampf(_orbit_pitch + motion.relative.y * 0.004, 0.05, 1.4)
		elif _left_down and (motion.position - _left_start).length() > CLICK_THRESHOLD_PX:
			_rect_dragging = true
			_drag_rect.visible = true
			var rect := Rect2(_left_start, Vector2.ZERO).expand(motion.position)
			_drag_rect.position = rect.position
			_drag_rect.size = rect.size
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.physical_keycode:
		KEY_SPACE:
			order_stop()
		KEY_C:
			var index := CAMERA_CYCLE.find(camera_mode)
			camera_mode = CAMERA_CYCLE[(index + 1) % CAMERA_CYCLE.size()]
			if camera_mode == CAMERA_RTS or camera_mode == CAMERA_FOLLOW:
				tactical.center_on(focus_vehicle().global_position)
		KEY_L:
			for v in _command_targets():
				v.show_limits = not v.show_limits
		KEY_R:
			if key.shift_pressed:
				dev_repair()
			else:
				order_repair()
		KEY_P:
			order_evacuate()
		KEY_U:
			order_dismount_or_embark()
		KEY_H:
			toggle_escort()
		KEY_Z:
			_pending.append({"kind": "test_shot", "screen": get_viewport().get_mouse_position()})
		KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
			select_test_weapon(key.physical_keycode - KEY_4)
		KEY_0:
			select_test_weapon(6)
		KEY_I:
			toggle_test_mode()
		KEY_F:
			for v in _command_targets():
				if v.gun != null:
					v.active_gun().cycle_fire_mode()
		KEY_X:
			_pending.append({"kind": "blast", "screen": get_viewport().get_mouse_position()})
		KEY_T:
			for v in _command_targets():
				v.set_on_road(not v.state.on_road)
		KEY_1, KEY_2, KEY_3:
			explosive_index = key.physical_keycode - KEY_1
		KEY_F1:
			toggle_help()
		KEY_G:
			order_smoke()
		KEY_B:
			order_ramp()
		KEY_M:
			toggle_missile_aim()
		KEY_V:
			order_engine_smoke()
		KEY_ESCAPE:
			get_tree().change_scene_to_file(BOOT_SCENE)


func _on_mouse_button(button: InputEventMouseButton) -> void:
	match button.button_index:
		MOUSE_BUTTON_MIDDLE:
			# En la vista RTS gira e inclina la cámara táctica (JUG-323).
			_dragging = button.pressed and not _is_rts_mode()
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			# La cámara táctica hace su propio zoom; la del laboratorio, el de la órbita.
			if button.pressed and not _is_rts_mode():
				var factor := 0.9 if button.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1
				_orbit_distance = clampf(_orbit_distance * factor, 6.0, 80.0)
		MOUSE_BUTTON_LEFT:
			if button.pressed and button.alt_pressed:
				_pending.append({"kind": "test_shot", "screen": button.position})
				return
			# JUG-230: con el panel de pruebas abierto el clic dispara (mantener: ráfaga).
			if test_mode:
				_burst_held = button.pressed
				_burst_screen = button.position
				_burst_timer = 0.0
				if button.pressed:
					_pending.append({"kind": "test_shot", "screen": button.position})
				return
			if button.pressed:
				_left_down = true
				_left_start = button.position
				_rect_dragging = false
			elif _left_down:
				_left_down = false
				_drag_rect.visible = false
				if _rect_dragging:
					_select_in_rect(Rect2(_left_start, Vector2.ZERO).expand(button.position), button.shift_pressed)
				else:
					_pending.append({"kind": "select", "screen": button.position, "additive": button.shift_pressed})
				_rect_dragging = false
		MOUSE_BUTTON_RIGHT:
			if button.pressed and missile_aiming:
				_pending.append({"kind": "missile", "screen": button.position})
				return
			if button.pressed:
				var fire := button.alt_pressed or button.ctrl_pressed
				_pending.append({"kind": "fire" if fire else "move", "screen": button.position,
					"queue": button.shift_pressed and not fire})


func _resolve(action: Dictionary) -> void:
	var screen: Vector2 = action["screen"]
	match String(action["kind"]):
		"select":
			var picked := _pick_vehicle(screen)
			if picked != null:
				var list: Array[TrackedVehicle] = [picked]
				select_vehicles(list, bool(action["additive"]))
			elif not bool(action["additive"]):
				selected.clear()
		"move", "fire":
			var point: Variant = _pick_fire_target(screen) if action["kind"] == "fire" else _pick(screen)
			if point == null:
				return
			var accepted := order_fire(point) if action["kind"] == "fire" else order_move(point, bool(action["queue"]))
			OrderMarker.spawn(_effects, point, accepted)
		"missile":
			var others: Array[TrackedVehicle] = []
			for v in vehicles:
				if is_instance_valid(v) and not selected.has(v):
					others.append(v)
			var victim := VehicleForce.pick(active_camera(), others, screen)
			var spot: Variant = victim.global_position + Vector3.UP * MissileProjectiles.TARGET_HEIGHT if victim != null else _pick(screen)
			if spot != null:
				var accepted := order_missile(spot, victim)
				OrderMarker.spawn(_effects, spot, accepted, "" if accepted else _last_order)
		"blast":
			var point: Variant = _pick(screen)
			if point != null:
				blast_at(point)
		"test_shot":
			var target: Variant = _pick_test_point(screen)
			if target != null:
				fire_test_at(target)


## Cámara que se ve ahora.
func active_camera() -> Camera3D:
	return tactical.camera if tactical != null and tactical.camera.current else camera


## Vehículo que siguen la cámara y el HUD: el primero seleccionado o el principal.
func focus_vehicle() -> TrackedVehicle:
	return selected[0] if not selected.is_empty() else vehicle


## A quién afectan las teclas F, L y T: los seleccionados o, sin selección, el principal.
func _command_targets() -> Array[TrackedVehicle]:
	if not selected.is_empty():
		return selected.duplicate()
	var list: Array[TrackedVehicle] = [vehicle]
	return list


func _is_rts_mode() -> bool:
	return not camera_locked and (camera_mode == CAMERA_RTS or camera_mode == CAMERA_FOLLOW)


func _select_in_rect(rect: Rect2, additive: bool) -> void:
	var cam := active_camera()
	var list: Array[TrackedVehicle] = []
	for v in vehicles:
		if cam.is_position_behind(v.global_position):
			continue
		if rect.has_point(cam.unproject_position(v.global_position)):
			list.append(v)
	select_vehicles(list, additive)


## Vehículo bajo `screen_position`: el que toca el rayo o, si no, el más cercano en pantalla.
func _pick_vehicle(screen_position: Vector2) -> TrackedVehicle:
	var cam := active_camera()
	var origin := cam.project_ray_origin(screen_position)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + cam.project_ray_normal(screen_position) * 1500.0,
		TrackedVehicle.VEHICLE_LAYER | TrackedVehicle.GROUND_MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and hit["collider"] is TrackedVehicle:
		return hit["collider"]
	var best: TrackedVehicle = null
	var best_distance := PICK_RADIUS_PX
	for v in vehicles:
		if cam.is_position_behind(v.global_position):
			continue
		var d := cam.unproject_position(v.global_position + Vector3.UP).distance_to(screen_position)
		if d < best_distance:
			best_distance = d
			best = v
	return best


## Suelta una explosión del proyectil elegido en `point` (mundo, sobre el suelo).
func blast_at(point: Vector3) -> ExplosionService.ExplosionReport:
	return explosions.detonate(EXPLOSIVES[explosive_index], point)


## SOLO DEV (Mayús+R): deja sanos al instante a los seleccionados (sin selección, el principal).
func repair() -> void:
	dev_repair()


func dev_repair() -> void:
	for v in _command_targets():
		if v.damage_model != null:
			v.damage_model.dev_restore()
		else:
			v.repair_tracks()
	_last_order = "DEV: arreglo instantáneo"


## JUG-226: reparar las orugas en el campo (lleva el tiempo de la ficha con el vehículo quieto). Devuelve si
## alguno empezó.
func order_repair() -> bool:
	var started := 0
	var reasons := PackedStringArray()
	for v in _command_targets():
		if v.damage_model == null:
			continue
		var reason := v.damage_model.start_track_repair()
		if reason.is_empty():
			started += 1
		else:
			reasons.append(reason)
	_last_order = "reparar orugas (%d)" % started if started > 0 else "no se puede reparar: %s" % ", ".join(reasons)
	return started > 0


## Disparo de un vehículo: sonido y sacudida de cámara (lo demás lo hace el arma).
func _on_fired(_muzzle: Transform3D, _direction: Vector3, shooter: TrackedVehicle) -> void:
	if shooter == vehicle:
		_shake = minf(_shake + shooter.gun.definition.camera_shake, 0.08)
	# JUG-251: el sonido del disparo lo pone SoundService.register_vehicle (con el motor, las orugas y el daño).


func _on_exploded(report: ExplosionService.ExplosionReport) -> void:
	var parts: PackedStringArray = []
	for hit in blast_damage.last_hits:
		if hit.has("wheel"):
			parts.append("rueda %d: %.0f de daño a %.1f m" % [int(hit["wheel"]) + 1, hit["damage"], hit["distance"]])
			continue
		parts.append("%s %.0f de daño a %.1f m%s%s" % ["izq." if hit["track"] == 0 else "der.", hit["damage"],
			hit["distance"], " (tapada por el casco)" if hit["shadowed"] else "", ": ¡CORTADA!" if hit["broke"] else ""])
	_last_blast = "%s: %s" % [report.definition.explosive_id, "sin daño a orugas ni ruedas" if parts.is_empty() else ", ".join(parts)]


# --- Escenario -----------------------------------------------------------------------------

func _build_ground() -> void:
	if not _scenery_cache.has("ground"):
		_scenery_cache["ground"] = _make_ground_mesh()
		_scenery_cache["ground_shape"] = (_scenery_cache["ground"] as ArrayMesh).create_trimesh_shape()
		_scenery_cache["skirt"] = _make_skirt_mesh()
	var instance := MeshInstance3D.new()
	instance.name = "Ground"
	instance.mesh = _scenery_cache["ground"]
	_world.add_child(instance)
	var body := StaticBody3D.new()
	body.name = "GroundBody"
	var shape := CollisionShape3D.new()
	shape.shape = _scenery_cache["ground_shape"]
	body.add_child(shape)
	_world.add_child(body)
	# JUG-237: el suelo sigue afuera del campo (solo dibujo) y hay cortinas de árboles a lo lejos.
	var skirt := MeshInstance3D.new()
	skirt.name = "GroundSkirt"
	skirt.mesh = _scenery_cache["skirt"]
	skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world.add_child(skirt)
	_build_tree_belts()
	# Rejilla de 5 m para leer la velocidad y los giros (JUG-237: más tenue sobre el suelo con textura).
	var grid := ImmediateMesh.new()
	var grid_material := StandardMaterial3D.new()
	grid_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	grid_material.albedo_color = Color(0.12, 0.11, 0.08, 0.3)
	grid_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	grid.surface_begin(Mesh.PRIMITIVE_LINES, grid_material)
	for k in range(-6, 7):
		for t in range(-30, 30):
			var a := k * 5.0
			var z0 := t * 1.0
			grid.surface_add_vertex(Vector3(a, ground_height(a, z0) + 0.03, z0))
			grid.surface_add_vertex(Vector3(a, ground_height(a, z0 + 1.0) + 0.03, z0 + 1.0))
			grid.surface_add_vertex(Vector3(z0, ground_height(z0, a) + 0.03, a))
			grid.surface_add_vertex(Vector3(z0 + 1.0, ground_height(z0 + 1.0, a) + 0.03, a))
	grid.surface_end()
	var grid_instance := MeshInstance3D.new()
	grid_instance.name = "Grid"
	grid_instance.mesh = grid
	grid_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world.add_child(grid_instance)


## JUG-237: malla del campo (la misma altura y celdas que antes; la colisión sale de ella) con los pesos de los suelos.
static func _make_ground_mesh() -> ArrayMesh:
	var cells := int(GROUND_SIZE / GROUND_CELL)
	var half := GROUND_SIZE * 0.5
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in cells + 1:
		for i in cells + 1:
			var x := -half + i * GROUND_CELL
			var z := -half + j * GROUND_CELL
			var y := ground_height(x, z)
			tool.set_color(_ground_weights(x, z, y))
			tool.set_uv(Vector2(x, z) * 0.25)
			# JUG-316: como MapTerrain; el relieve del suelo necesita la tangente.
			tool.set_tangent(Plane(1.0, 0.0, 0.0, -1.0))
			tool.add_vertex(Vector3(x, y, z))
	for j in cells:
		for i in cells:
			var a := j * (cells + 1) + i
			var b := a + 1
			var c := a + cells + 1
			var d := c + 1
			tool.add_index(a)
			tool.add_index(b)
			tool.add_index(c)
			tool.add_index(b)
			tool.add_index(d)
			tool.add_index(c)
	tool.generate_normals()
	var mesh := tool.commit()
	mesh.surface_set_material(0, _ground_material())
	return mesh


## JUG-237: anillo alrededor del campo, plano (las alturas del campo ya son 0 en el borde), sin el cuadrado del centro.
static func _make_skirt_mesh() -> ArrayMesh:
	var half := GROUND_SIZE * 0.5
	var cells := int(SKIRT_HALF * 2.0 / SKIRT_CELL)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_normal(Vector3.UP)
	for j in cells:
		for i in cells:
			var x0 := -SKIRT_HALF + i * SKIRT_CELL
			var z0 := -SKIRT_HALF + j * SKIRT_CELL
			var x1 := x0 + SKIRT_CELL
			var z1 := z0 + SKIRT_CELL
			if x0 >= -half and x1 <= half and z0 >= -half and z1 <= half:
				continue
			var corners: Array[Vector3] = [Vector3(x0, 0.0, z0), Vector3(x1, 0.0, z0), Vector3(x0, 0.0, z1),
				Vector3(x1, 0.0, z0), Vector3(x1, 0.0, z1), Vector3(x0, 0.0, z1)]
			for p in corners:
				tool.set_color(_ground_weights(p.x, p.z, 0.0))
				tool.set_normal(Vector3.UP)
				tool.set_tangent(Plane(1.0, 0.0, 0.0, -1.0))
				tool.add_vertex(p)
	var mesh := tool.commit()
	mesh.surface_set_material(0, _ground_material())
	return mesh


## JUG-237: material del suelo: el shader del terreno de los mapas con cuatro suelos procedurales.
static func _ground_material() -> ShaderMaterial:
	if _scenery_cache.has("ground_material"):
		return _scenery_cache["ground_material"]
	var material := ShaderMaterial.new()
	material.shader = GROUND_SHADER
	material.set_shader_parameter("layered", true)
	var tiles := Vector4.ONE * 4.0
	var angles := Vector4(0.0, 0.6, 1.3, 2.1)
	var breakup := Vector4.ONE
	for k in GROUND_LAYERS.size():
		var definition := ProceduralGround.get_definition(GROUND_LAYERS[k])
		var folder := "%s/%s/%s/%s" % [ProceduralGround.ROOT, definition.category, definition.ground_id, definition.ground_id]
		tiles[k] = definition.tile_m
		breakup[k] = 0.0 if definition.regular else 1.0
		material.set_shader_parameter("albedo%d" % k, load(folder + "_diff.png"))
		material.set_shader_parameter("normal%d" % k, load(folder + "_nor_gl.png"))
		material.set_shader_parameter("rough%d" % k, load(folder + "_rough.png"))
	# JUG-316: sin esta textura el sombreador leía una pendiente fuerte y constante: manchas negras con el sol en otro lado.
	material.set_shader_parameter("relief_map", MapTerrain.RELIEF_MAP)
	material.set_shader_parameter("tile_m", 4.0)
	material.set_shader_parameter("layer_tile", tiles)
	material.set_shader_parameter("layer_angle", angles)
	material.set_shader_parameter("layer_breakup", breakup)
	_scenery_cache["ground_material"] = material
	return material


## JUG-237: pesos de los suelos (r pasto seco, g pasto verde, b tierra, a barro) en (x, z) con altura `y`: manchas de
## pasto verde, huellas de tierra en cruz por el centro (donde arranca el Bradley) y en el taller, barro en lo hondo.
static func _ground_weights(x: float, z: float, y: float) -> Color:
	if _ground_noise == null:
		_ground_noise = FastNoiseLite.new()
		_ground_noise.seed = TREE_SEED
		_ground_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_ground_noise.frequency = 0.025
		_ground_noise.fractal_octaves = 3
	var n := _ground_noise.get_noise_2d(x, z)
	var green := smoothstep(-0.2, 0.3, n) * 0.7
	var wobble := sin(z * 0.11) * 1.2 + sin(x * 0.07) * 0.8
	var track_ns := smoothstep(3.2, 1.6, absf(x + wobble)) * smoothstep(75.0, 60.0, absf(z))
	var track_ew := smoothstep(3.2, 1.6, absf(z - wobble)) * smoothstep(75.0, 60.0, absf(x))
	var worn := smoothstep(14.0, 6.0, Vector2(x, z).length()) * 0.8
	var yard := smoothstep(12.0, 7.0, Vector2(x - WORKSHOP_CENTER.x, z - WORKSHOP_CENTER.z).length())
	var dirt := clampf(maxf(maxf(track_ns, track_ew), maxf(worn, yard)) + (_ground_noise.get_noise_2d(z * 3.0, x * 3.0) - 0.2) * 0.4,
		0.0, 1.0)
	var mud := smoothstep(-0.12, -0.35, y)
	var rest := (1.0 - dirt) * (1.0 - mud)
	return Color(rest * (1.0 - green), rest * green, dirt * (1.0 - mud), mud)


## JUG-237: cortinas de árboles afuera del campo (solo dibujo, sin colisión: no cambian rutas ni tiros del laboratorio).
## Troncos y copas en MultiMesh por trozos de TREE_CHUNK_M m (la cámara descarta los que no ve), compartidos entre
## laboratorios; copas de dos o tres bollos de pocas caras. Todo cuelga del nodo «TreeBelts».
func _build_tree_belts() -> void:
	if not _scenery_cache.has("tree_chunks"):
		_make_tree_belts()
	var belts := Node3D.new()
	belts.name = "TreeBelts"
	_world.add_child(belts)
	var k := 0
	for chunk: Array in _scenery_cache["tree_chunks"]:
		for part: MultiMesh in chunk:
			var instance := MultiMeshInstance3D.new()
			instance.name = "TreeChunk%d" % k
			instance.multimesh = part
			belts.add_child(instance)
			k += 1


static func _make_tree_belts() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = TREE_SEED
	var half := GROUND_SIZE * 0.5 + 6.0
	# Trozo (x, z en pasos de TREE_CHUNK_M) -> [troncos, copas, colores de las copas].
	var cells: Dictionary = {}
	var positions := PackedVector2Array()
	for belt in TREE_BELTS:
		var a := Vector2(belt.x, belt.y)
		var b := Vector2(belt.z, belt.w)
		var length := a.distance_to(b)
		var along := (b - a) / length
		var across := Vector2(-along.y, along.x)
		var count := int(length / TREE_BELT_SPACING_M)
		for k in count:
			if rng.randf() < 0.12:
				continue
			var at := a + along * (k + rng.randf_range(-0.3, 0.3)) * TREE_BELT_SPACING_M 				+ across * (rng.randf_range(-2.5, 2.5) + (3.0 if k % 2 == 0 else -3.0))
			if absf(at.x) < half and absf(at.y) < half:
				continue
			positions.append(at)
			var key := Vector2i(floori(at.x / TREE_CHUNK_M), floori(at.y / TREE_CHUNK_M))
			if not cells.has(key):
				cells[key] = [[], [], []]
			var cell: Array = cells[key]
			var height := rng.randf_range(7.0, 12.0)
			(cell[0] as Array).append(Transform3D(Basis.from_scale(Vector3(1.0, height * 0.6, 1.0)), Vector3(at.x, height * 0.3, at.y)))
			var tone := Color(0.16, 0.24, 0.1).lerp(Color(0.3, 0.33, 0.14), rng.randf())
			for blob in rng.randi_range(2, 3):
				var radius := rng.randf_range(2.2, 3.4)
				var offset := Vector3(rng.randf_range(-1.4, 1.4), height * rng.randf_range(0.62, 0.85), rng.randf_range(-1.4, 1.4))
				var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(radius, radius * rng.randf_range(0.8, 1.1), radius))
				(cell[1] as Array).append(Transform3D(basis, Vector3(at.x, 0.0, at.y) + offset))
				(cell[2] as Array).append(tone.lightened(rng.randf_range(-0.08, 0.1)))
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.16
	trunk_mesh.bottom_radius = 0.24
	trunk_mesh.height = 1.0
	trunk_mesh.radial_segments = 5
	trunk_mesh.rings = 1
	trunk_mesh.cap_bottom = false
	var trunk_material := StandardMaterial3D.new()
	trunk_material.albedo_color = Color(0.24, 0.2, 0.16)
	trunk_material.roughness = 1.0
	trunk_mesh.material = trunk_material
	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 1.0
	crown_mesh.height = 2.0
	crown_mesh.radial_segments = 8
	crown_mesh.rings = 4
	var crown_material := StandardMaterial3D.new()
	crown_material.vertex_color_use_as_albedo = true
	crown_material.roughness = 1.0
	crown_mesh.material = crown_material
	var chunks: Array = []
	for key: Vector2i in cells:
		var cell: Array = cells[key]
		var trunks: Array = cell[0]
		var crowns: Array = cell[1]
		var colors: Array = cell[2]
		var trunk_mm := MultiMesh.new()
		trunk_mm.transform_format = MultiMesh.TRANSFORM_3D
		trunk_mm.mesh = trunk_mesh
		trunk_mm.instance_count = trunks.size()
		for i in trunks.size():
			trunk_mm.set_instance_transform(i, trunks[i])
		var crown_mm := MultiMesh.new()
		crown_mm.transform_format = MultiMesh.TRANSFORM_3D
		crown_mm.use_colors = true
		crown_mm.mesh = crown_mesh
		crown_mm.instance_count = crowns.size()
		for i in crowns.size():
			crown_mm.set_instance_transform(i, crowns[i])
			crown_mm.set_instance_color(i, colors[i])
		chunks.append([trunk_mm, crown_mm])
	_scenery_cache["tree_chunks"] = chunks
	_scenery_cache["tree_positions"] = positions


## JUG-237: dónde están los árboles de las cortinas (x, z), para pruebas (sin pantalla el MultiMesh no devuelve las
## posiciones).
static func tree_positions() -> PackedVector2Array:
	if not _scenery_cache.has("tree_positions"):
		_make_tree_belts()
	return _scenery_cache["tree_positions"]


func _build_step() -> void:
	var body := StaticBody3D.new()
	body.name = "Step"
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	# La caja baja 1 m bajo el suelo para no dejar huecos; arriba queda a 0,3 m.
	box.size = STEP_BOX.size + Vector3(0.0, 1.0, 0.0)
	shape.shape = box
	body.add_child(shape)
	body.position = STEP_BOX.get_center() - Vector3(0.0, 0.5, 0.0)
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box.size
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.55, 0.53, 0.5)
	mesh.material = material
	mesh_instance.mesh = mesh
	body.add_child(mesh_instance)
	_world.add_child(body)


## JUG-217: pista de obstáculos para la navegación de vehículos (casas, muros con portón, bloques y árboles).
func _build_obstacle_course() -> void:
	for entry: Array in OBSTACLE_COURSE:
		var center: Vector2 = entry[1]
		var size: Vector3 = entry[2]
		var color := HOUSE_COLOR if String(entry[0]).begins_with("House") or entry[0] == "Shed" else OBSTACLE_COLOR
		_add_box_body(entry[0], Vector3(center.x, ground_height(center.x, center.y), center.y), size, entry[3], color)
	var trunk_material := StandardMaterial3D.new()
	trunk_material.albedo_color = Color(0.36, 0.27, 0.18)
	var crown_material := StandardMaterial3D.new()
	crown_material.albedo_color = Color(0.22, 0.36, 0.17)
	for i in TREES.size():
		var tree := TREES[i]
		var body := StaticBody3D.new()
		body.name = "Tree%d" % i
		var shape := CollisionShape3D.new()
		var cylinder := CylinderShape3D.new()
		cylinder.radius = tree.z
		cylinder.height = 7.0
		shape.shape = cylinder
		body.add_child(shape)
		var trunk := MeshInstance3D.new()
		var trunk_mesh := CylinderMesh.new()
		trunk_mesh.top_radius = tree.z * 0.8
		trunk_mesh.bottom_radius = tree.z
		trunk_mesh.height = 7.0
		trunk_mesh.material = trunk_material
		trunk.mesh = trunk_mesh
		body.add_child(trunk)
		var crown := MeshInstance3D.new()
		var crown_mesh := SphereMesh.new()
		crown_mesh.radius = 2.4
		crown_mesh.height = 4.0
		crown_mesh.material = crown_material
		crown.mesh = crown_mesh
		crown.position = Vector3(0.0, 4.5, 0.0)
		body.add_child(crown)
		body.position = Vector3(tree.x, ground_height(tree.x, tree.y) + 3.0, tree.y)
		_world.add_child(body)


## Caja estática (colisión del mundo y dibujo) apoyada en `base` (centro de la base).
func _add_box_body(body_name: String, base: Vector3, size: Vector3, yaw_degrees: float, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	# Medio metro bajo el suelo para no dejar huecos en las lomas.
	box.size = size + Vector3(0.0, 0.5, 0.0)
	shape.shape = box
	body.add_child(shape)
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box.size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material = material
	mesh_instance.mesh = mesh
	body.add_child(mesh_instance)
	body.position = base + Vector3(0.0, size.y * 0.5 - 0.25, 0.0)
	body.rotation.y = deg_to_rad(yaw_degrees)
	body.set_meta("size", size)
	_world.add_child(body)
	obstacles.append(body)
	return body


## Caja del mundo que ocupa un obstáculo (girado: su caja envolvente).
static func _body_box(body: StaticBody3D, size: Vector3) -> AABB:
	var reach := Vector2(size.x, size.z).length() * 0.5
	return AABB(body.global_position - Vector3(reach, size.y, reach), Vector3(reach, size.y, reach) * 2.0)


func _build_aim_marker() -> void:
	_aim_marker = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.25
	sphere.height = 0.5
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1.0, 0.3, 0.2)
	sphere.material = material
	_aim_marker.mesh = sphere
	_aim_marker.visible = false
	add_child(_aim_marker)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "Hud"
	add_child(layer)
	_drag_rect = ColorRect.new()
	_drag_rect.name = "SelectionRect"
	_drag_rect.color = Color(0.4, 1.0, 0.5, 0.15)
	_drag_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drag_rect.visible = false
	layer.add_child(_drag_rect)
	var border := ReferenceRect.new()
	border.editor_only = false
	border.border_color = SELECTION_COLOR
	border.border_width = 1.5
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	border.set_anchors_preset(Control.PRESET_FULL_RECT)
	_drag_rect.add_child(border)
	var translucent := DevTheme.box(Color(DevTheme.PANEL, 0.78), DevTheme.LINE, 0, 4)
	translucent.content_margin_left = 8
	translucent.content_margin_right = 8
	translucent.content_margin_top = 3
	translucent.content_margin_bottom = 3
	# JUG-217: una línea de estado arriba a la izquierda con el botón «?» de la ayuda.
	var bar := PanelContainer.new()
	bar.name = "StatusBar"
	bar.theme = DevTheme.shared()
	bar.add_theme_stylebox_override("panel", translucent)
	bar.position = Vector2(8, 8)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	bar.add_child(row)
	_help_button = Button.new()
	_help_button.name = "HelpButton"
	_help_button.text = "?"
	_help_button.toggle_mode = true
	_help_button.focus_mode = Control.FOCUS_NONE
	_help_button.tooltip_text = "Teclas del laboratorio (F1)"
	_help_button.toggled.connect(func(on: bool) -> void: _help_panel.visible = on)
	row.add_child(_help_button)
	_test_button = Button.new()
	_test_button.name = "TestButton"
	_test_button.text = "Pruebas de impacto (I)"
	_test_button.toggle_mode = true
	_test_button.focus_mode = Control.FOCUS_NONE
	_test_button.tooltip_text = "Panel para disparar al Bradley con cada arma y ver los daños (tecla I)"
	_test_button.toggled.connect(func(on: bool) -> void: _set_test_mode(on))
	row.add_child(_test_button)
	_status_label = Label.new()
	_status_label.name = "Status"
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_status_label)
	# La ayuda: plegada al empezar (F1 o «?»).
	_help_panel = PanelContainer.new()
	_help_panel.name = "HelpPanel"
	_help_panel.theme = DevTheme.shared()
	_help_panel.add_theme_stylebox_override("panel", translucent)
	_help_panel.position = Vector2(8, 44)
	_help_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_help_panel.visible = false
	layer.add_child(_help_panel)
	var keys := Label.new()
	keys.text = "\n".join(PackedStringArray([
		"Clic izq. seleccionar (arrastrar: rectángulo; en el vacío: soltar) · clic der. ir (varios: en formación)",
		"Mayús + clic der. punto de paso · Espacio detener · Alt o Ctrl + clic der. disparar al punto · F cadencia",
		"WASD o flechas mover cámara · Q/E girar · rueda zoom · rueda apretada: girar e inclinar · C cámara (libre / siguiendo / artillero)",
		"B bajar/subir la rampa trasera · M misil (después, clic derecho sobre el blanco, a 65 m o más) · G salva de humo · V humo de motor · T ruta/campo · X explosión en el mouse · 1/2/3 proyectil · L límites · F1 esta ayuda · Esc menú",
			"Pruebas de impacto: I abre el panel; con el panel abierto, clic izq. sobre el vehículo dispara ahí (mantener: ráfaga)",
		"Armas: 4 fusil · 5 12,7 · 6 25 HEI-T · 7 25 APDS-T · 8 30 mm · 9 RPG-7 PG-7VL · 0 RPG-7 PG-7V · Z o Alt + clic izq. disparar sin el panel",
		"El tirador se para a la distancia del panel (poste azul) del lado de la cámara · botones: fuego, munición, explotar, reparar todo, nuevo Bradley · P evacuar",
		"U desembarcar / embarcar pasajeros · H escoltar al vehículo (detrás en dos filas) · R reparar orugas en el campo (quieto, lleva tiempo) · Mayús+R arreglo instantáneo (solo DEV) · aro de torreta: en el taller amarillo (noreste), quieto",
		"Pista de obstáculos al oeste (X −40 a −90): los vehículos rodean casas, muros, árboles y bloques"]))
	DevTheme.dim(keys)
	_help_panel.add_child(keys)
	# Panel de selección chico abajo a la izquierda.
	_selection_panel = PanelContainer.new()
	_selection_panel.name = "SelectionPanel"
	_selection_panel.theme = DevTheme.shared()
	_selection_panel.add_theme_stylebox_override("panel", translucent)
	_selection_panel.anchor_top = 1.0
	_selection_panel.anchor_bottom = 1.0
	_selection_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_selection_panel.offset_left = 8
	_selection_panel.offset_bottom = -8
	layer.add_child(_selection_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	_selection_panel.add_child(box)
	_hud_label = Label.new()
	_hud_label.name = "State"
	box.add_child(_hud_label)
	_repair_button = Button.new()
	_repair_button.name = "RepairButton"
	_repair_button.text = "Reparar orugas (R)"
	_repair_button.focus_mode = Control.FOCUS_NONE
	_repair_button.tooltip_text = "Reparación en el campo: el vehículo quieto, lleva el tiempo de la ficha"
	_repair_button.pressed.connect(func() -> void: order_repair())
	_repair_button.visible = false
	box.add_child(_repair_button)
	_ramp_button = Button.new()
	_ramp_button.name = "RampButton"
	_ramp_button.text = "Bajar rampa (B)"
	_ramp_button.focus_mode = Control.FOCUS_NONE
	_ramp_button.tooltip_text = "Baja o sube la rampa trasera (tecla B)"
	_ramp_button.pressed.connect(func() -> void: order_ramp())
	var hatch_row := HBoxContainer.new()
	box.add_child(hatch_row)
	hatch_row.add_child(_ramp_button)
	_missile_button = Button.new()
	_missile_button.name = "MissileButton"
	_missile_button.text = "Misil (M)"
	_missile_button.focus_mode = Control.FOCUS_NONE
	_missile_button.tooltip_text = "Levanta el lanzador; después, clic derecho sobre el blanco (tecla M; otra vez cancela)"
	_missile_button.pressed.connect(func() -> void: toggle_missile_aim())
	hatch_row.add_child(_missile_button)
	_evacuate_button = Button.new()
	_evacuate_button.name = "EvacuateButton"
	_evacuate_button.text = "Evacuar (P)"
	_evacuate_button.focus_mode = Control.FOCUS_NONE
	_evacuate_button.tooltip_text = "Los ocupantes capaces bajan por la rampa y las escotillas (tecla P; otra vez cancela)"
	_evacuate_button.visible = false
	_evacuate_button.pressed.connect(func() -> void: order_evacuate())
	box.add_child(_evacuate_button)
	_dismount_button = Button.new()
	_dismount_button.name = "DismountButton"
	_dismount_button.text = "Desembarcar (U)"
	_dismount_button.focus_mode = Control.FOCUS_NONE
	_dismount_button.tooltip_text = "Los pasajeros salen de a uno por la rampa en abanico y vigilan alrededor; otra vez: suben (tecla U)"
	_dismount_button.visible = false
	_dismount_button.pressed.connect(func() -> void: order_dismount_or_embark())
	box.add_child(_dismount_button)
	_coax_button = _test_action(hatch_row, "", "Cambia de arma o munición: explosiva, perforante o coaxial", cycle_weapon)
	_door_button = _test_action(hatch_row, "", "Por qué puerta sube y baja la infantería", cycle_doors)
	_coax_button.visible = false
	_door_button.visible = false
	_escort_button = Button.new()
	_escort_button.name = "EscortButton"
	_escort_button.toggle_mode = true
	_escort_button.text = "Escoltar al vehículo (H)"
	_escort_button.focus_mode = Control.FOCUS_NONE
	_escort_button.tooltip_text = "Los de afuera lo siguen detrás en dos filas cuando anda (tecla H)"
	_escort_button.visible = false
	_escort_button.pressed.connect(func() -> void: toggle_escort())
	box.add_child(_escort_button)
	damage_panel = VehicleDamagePanel.new()
	damage_panel.anchor_top = 1.0
	damage_panel.anchor_bottom = 1.0
	damage_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	damage_panel.offset_bottom = -8
	layer.add_child(damage_panel)
	_build_test_panel(layer, translucent)
	_build_shooter_marker()


## Pliega o despliega la ayuda de teclas (F1 o «?»).
func toggle_help() -> void:
	if _help_button != null:
		_help_button.button_pressed = not _help_button.button_pressed


func help_visible() -> bool:
	return _help_panel != null and _help_panel.visible


func _update_hud() -> void:
	if _hud_label == null or vehicle == null:
		return
	var status := "Vehículos · cámara (C): %s · proyectil (1/2/3): %s · tirador (4–0, Z): %s" % [CAMERA_MODES[camera_mode],
		EXPLOSIVE_NAMES[explosive_index], TEST_WEAPON_NAMES[test_weapon_index]]
	if not _last_order.is_empty():
		status += " · %s" % _last_order
	if not test_mode and last_test_shot.has("outcome_name"):
		status += " · último tiro: %s" % last_test_shot["outcome_name"]
	_status_label.text = status
	_update_test_panel()
	_selection_panel.visible = not selected.is_empty()
	damage_panel.set_vehicle(null if selected.is_empty() else focus_vehicle())
	if damage_panel.visible:
		damage_panel.offset_left = _selection_panel.position.x + _selection_panel.size.x + 8.0
	if selected.is_empty():
		_dismount_button.visible = false
		_escort_button.visible = false
		_repair_button.visible = false
		_ramp_button.visible = false
		_evacuate_button.visible = false
		return
	var lines: PackedStringArray = []
	for v in selected.slice(0, 4):
		lines.append("%s · %.0f km/h · %s" % [v.entity_id, v.forward_speed() * 3.6, _order_text(v)])
	if selected.size() > 4:
		lines.append("… y %d más" % (selected.size() - 4))
	var v := focus_vehicle()
	var s := v.state
	var gun_text := ""
	if v.gun != null:
		var active := v.active_gun()
		gun_text = " · %s (F): %s" % [active.definition.display_name, active.fire_mode_name()]
		if not active.ammo_text().is_empty():
			gun_text += " · %s" % active.ammo_text()
	lines.append("Torreta %.0f° (%s) · cañón %+.1f°%s · %s" % [rad_to_deg(s.turret_yaw), gunners[v].status_name(),
		rad_to_deg(s.gun_pitch), gun_text, "ruta" if s.on_road else "campo"])
	if v.rig.wheeled:
		var left := v.tires.side_text(0) if v.tires != null else ""
		var right := v.tires.side_text(1) if v.tires != null else ""
		lines.append("Ruedas: izq. %s · der. %s · volante %.0f°" % ["sanas" if left.is_empty() else left, "sanas" if right.is_empty() else right,
			rad_to_deg(v.wheeled_gear.wheel_angles[0])])
	else:
		lines.append("Orugas: izq. %s · der. %s" % [_track_text(v, 0), _track_text(v, 1)])
	if v.smoke_launcher != null:
		var sl := v.smoke_launcher
		lines.append("Humo (G): %d listas, %d de reserva%s · motor (V): %s" % [sl.ready_count(), sl.reserve,
			" (recargando %.0f s)" % sl.reload_left if sl.is_reloading() else "",
			"prendido, quedan %.0f s" % sl.engine_smoke_left() if sl.engine_smoke_on else "apagado"])
	if v.missile_launcher != null:
		lines[lines.size() - 1] += " · %s (M): %s" % [v.missile_launcher.definition.short_name, v.missile_launcher.status_text()]
	# Cerrada no ocupa renglón (el botón ya dice «Bajar rampa»).
	if v.ramp != null and not v.ramp.is_closed():
		var r := v.ramp
		var detail := ""
		if r.is_moving():
			detail = " %.0f %%" % (clampf(r.progress(), 0.0, 1.0) * 100.0)
		elif r.is_open():
			detail = " (apoyada)" if r.ground_contact else " (sin apoyo)"
		if r is VehicleSideDoors:
			lines.append("Puertas (B): %s · %s" % [r.state_name(), (r as VehicleSideDoors).mode_name()])
		else:
			lines.append("Rampa (B): %s%s · %.0f° bajada" % [r.state_name(), detail, r.angle_deg() - r.closed_angle_deg()])
	if v.damage_model != null:
		# Solo con algo roto o reparando (el panel sano queda compacto).
		# JUG-253: el detalle va en el panel de daño (a la derecha); acá queda el renglón corto.
		if v.damage_model.overall_text() != "OPERATIVO":
			lines.append("Daño: %s (detalle en el panel)" % v.damage_model.overall_text().to_lower())
	if not _last_blast.is_empty():
		lines.append(_last_blast)
	_hud_label.text = "\n".join(lines)
	_ramp_button.visible = v.ramp != null
	if v.ramp != null:
		_ramp_button.text = "Bajar rampa (B)" if v.ramp.is_closed() or v.ramp.state == VehicleRamp.State.RAISING else "Subir rampa (B)"
		if v.ramp is VehicleSideDoors:
			_ramp_button.text = _ramp_button.text.replace("Bajar rampa", "Abrir puertas").replace("Subir rampa", "Cerrar puertas")
			_door_button.text = "Puerta: %s" % (v.ramp as VehicleSideDoors).mode_name()
	_door_button.visible = v.ramp is VehicleSideDoors
	_coax_button.visible = v.weapon_choices() > 1
	if _coax_button.visible:
		_coax_button.text = "Arma: %s" % v.active_gun().definition.display_name
	if v.crew != null:
		var inside := false
		for role: String in v.crew.occupants:
			inside = inside or (role.begins_with("passenger_") and v.crew.is_capable(role))
		var outside := v.crew.dismount_group.count()
		_dismount_button.visible = inside or outside > 0
		_dismount_button.text = "Desembarcar (U)" if inside else "Embarcar (U)"
		_escort_button.visible = outside > 0
		_escort_button.set_pressed_no_signal(v.crew.dismount_group.escort_enabled)
	_evacuate_button.visible = v.crew != null and v.crew.count() > 0
	if _evacuate_button.visible:
		_evacuate_button.text = "Cancelar evacuación (P)" if v.crew.is_evacuating() else "Evacuar (P)"
	_repair_button.visible = v.is_track_broken(0) or v.is_track_broken(1) \
		or s.track_integrity[0] < v.definition.track_integrity or s.track_integrity[1] < v.definition.track_integrity \
		or v.tires != null and v.tires.damaged_count() > 0
	_repair_button.text = "Cambiar ruedas (R)" if v.rig.wheeled else "Reparar orugas (R)"


func _order_text(v: TrackedVehicle) -> String:
	var driver := drivers[v]
	match driver.status:
		VehicleDriver.Status.MOVING:
			if driver.is_planning():
				return "calculando ruta"
			if driver.recovering:
				return "trabado: retrocede y reintenta"
			var how := "girando en el lugar" if driver.pivoting else ("en reversa" if driver.reversing else "adelante")
			if driver.yielding:
				how = "cede el paso"
			return "yendo (%s), faltan %.0f m, %d punto(s)" % [how, driver.remaining_distance(), driver.waypoints.size()]
		VehicleDriver.Status.STUCK:
			return "atascado: %s" % driver.failure_reason
	return driver.status_name()


func _track_text(v: TrackedVehicle, track: int) -> String:
	if v.is_track_broken(track):
		return "CORTADA (sin tracción)"
	return "%.0f %%" % (v.state.track_integrity[track] / v.definition.track_integrity * 100.0)


static func _format_point(point: Vector3) -> String:
	return "(%.0f; %.0f)" % [point.x, point.z]


func _build_tactical_camera() -> void:
	tactical = TacticalCamera.new()
	tactical.name = "TacticalCamera"
	tactical.bounds_half_extent = GROUND_SIZE * 0.5 - 5.0
	tactical.max_distance = TacticalCamera.BATTLE_MAX_DISTANCE
	var tactical_camera := Camera3D.new()
	tactical_camera.name = "Camera"
	tactical_camera.far = 2000.0
	tactical.add_child(tactical_camera)
	add_child(tactical)
	# Las pruebas y capturas no tienen teclado ni mouse: la cámara táctica no lee la entrada.
	tactical.set_process(manual_control)
	tactical.set_process_unhandled_input(manual_control)
	tactical.center_on(vehicle.global_position)


func _place_camera() -> void:
	if vehicle == null:
		return
	var rts := _is_rts_mode()
	if tactical.input_enabled != rts:
		tactical.input_enabled = rts
	if tactical != null and tactical.camera.current != rts:
		if rts:
			tactical.camera.make_current()
		else:
			camera.make_current()
	if rts:
		if camera_mode == CAMERA_FOLLOW:
			tactical.center_on(focus_vehicle().global_position)
		return
	if not camera_locked:
		_place_camera_base()
	if _shake > 0.0:
		camera.global_position += Vector3(_shake_rng.randf_range(-1.0, 1.0), _shake_rng.randf_range(-1.0, 1.0),
			_shake_rng.randf_range(-1.0, 1.0)) * _shake


func _place_camera_base() -> void:
	var focus := focus_vehicle()
	var xf := focus.global_transform
	match camera_mode:
		0:
			var heading := atan2(-xf.basis.z.x, -xf.basis.z.z)
			var yaw := heading + PI + _orbit_yaw
			var offset := Vector3(sin(yaw) * cos(_orbit_pitch), sin(_orbit_pitch), cos(yaw) * cos(_orbit_pitch)) * _orbit_distance
			var target := xf.origin + Vector3.UP * 1.5
			camera.global_position = target + offset
			camera.look_at(target, Vector3.UP)
		1:
			var side := xf * Vector3(-6.5, 1.2, 0.2)
			camera.global_position = side
			camera.look_at(xf * Vector3(-1.3, 0.5, 0.2), Vector3.UP)
		2:
			var gun := focus.gun_node.global_transform
			camera.global_transform = Transform3D(gun.basis.orthonormalized(), gun.origin)
			camera.global_position = gun * Vector3(0.6, 0.9, 3.5)


func _update_aim_marker() -> void:
	var busy := false
	for v in vehicles:
		if gunners.has(v) and gunners[v].status != VehicleGunner.Status.IDLE:
			busy = true
	_aim_marker.visible = busy and aim_point != null
	if _aim_marker.visible:
		_aim_marker.global_position = aim_point


## Punto del suelo o de un obstáculo bajo `screen_position` (sin el propio vehículo), o null.
func _pick(screen_position: Vector2) -> Variant:
	var cam := active_camera()
	var origin := cam.project_ray_origin(screen_position)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + cam.project_ray_normal(screen_position) * 1500.0,
		TrackedVehicle.GROUND_MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return null if hit.is_empty() else hit["position"]


# --- JUG-230: pruebas de impacto -----------------------------------------------------------

## Elige el arma del tirador de prueba (índice de TEST_WEAPONS).
func select_test_weapon(index: int) -> void:
	test_weapon_index = clampi(index, 0, TEST_WEAPONS.size() - 1)
	_burst_held = false


## Abre o cierra el panel de pruebas de impacto (con el panel abierto el clic izquierdo dispara).
func toggle_test_mode() -> void:
	if _test_button != null:
		_test_button.button_pressed = not _test_button.button_pressed
	else:
		_set_test_mode(not test_mode)


func _set_test_mode(on: bool) -> void:
	test_mode = on
	_burst_held = false
	if _test_panel != null:
		_test_panel.visible = on
	if on and shooter_position == Vector3.INF:
		shooter_position = test_shooter_position(focus_vehicle().global_position + Vector3.UP * 1.2)


## Dónde se para el tirador para pegarle a `point`: a la distancia elegida, del lado de la cámara (así pega en la
## cara que se ve), a SHOOTER_HEIGHT m del suelo; o en la cámara misma.
func test_shooter_position(point: Vector3) -> Vector3:
	var cam := active_camera()
	if test_from_camera:
		return cam.global_position
	var flat := cam.global_position - point
	flat.y = 0.0
	if flat.length() < 0.5:
		flat = Vector3.RIGHT
	var spot := point + flat.normalized() * TEST_DISTANCES[test_distance_index]
	spot.y = ground_height(spot.x, spot.z) + SHOOTER_HEIGHT
	return spot


## Dispara el arma elegida (o `weapon_index`) al punto `point` (mundo) desde el tirador. Devuelve el resultado.
func fire_test_at(point: Vector3, weapon_index: int = -1) -> Dictionary:
	var index := test_weapon_index if weapon_index < 0 else weapon_index
	if TEST_ROCKETS.has(index):
		if Time.get_ticks_msec() - _last_rpg_ms < int(RPG_COOLDOWN * 1000.0) and manual_control:
			return last_test_shot
		_last_rpg_ms = Time.get_ticks_msec()
	var from := test_shooter_position(point)
	shooter_position = from
	var direction := (point - from).normalized()
	var result := test_shot(from, point + direction * 0.5, index)
	last_test_shot["distance_m"] = from.distance_to(point)
	if not TEST_ROCKETS.has(index):
		var end: Vector3 = result.get("point", point) if bool(result.get("hit", false)) else from + direction * TEST_SHOT_RANGE
		# El trazo nace un poco delante del tirador (con la cámara encima no tapa la vista).
		TracerEffect.spawn(_effects, from + direction * minf(2.0, from.distance_to(end) * 0.5), end)
	return last_test_shot


## Punto bajo el mouse para el tirador de prueba: el vehículo (casco, torreta o rampa) o el suelo.
func _pick_test_point(screen: Vector2) -> Variant:
	var cam := active_camera()
	var origin := cam.project_ray_origin(screen)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + cam.project_ray_normal(screen) * 1500.0, TEST_SHOT_MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return null if hit.is_empty() else hit["position"]


## Punto para «disparar a» de los seleccionados: el suelo, un obstáculo u OTRO vehículo (los seleccionados no tapan).
func _pick_fire_target(screen: Vector2) -> Variant:
	var cam := active_camera()
	var origin := cam.project_ray_origin(screen)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + cam.project_ray_normal(screen) * 1500.0,
		TrackedVehicle.GROUND_MASK | TrackedVehicle.VEHICLE_LAYER | TrackedVehicle.TURRET_LAYER)
	var own: Array[RID] = []
	var space := get_world_3d().direct_space_state
	for attempt in 4:
		query.exclude = own
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return null
		var v := TrackedVehicle.of_collider(hit["collider"])
		if v == null or not selected.has(v):
			return hit["position"]
		own.append(hit["rid"])
	return null


## Ráfaga sostenida: con el botón apretado en modo de pruebas, tiros a la cadencia del arma.
func _step_burst(delta: float) -> void:
	if not _burst_held or not test_mode:
		return
	# Soltado fuera de la vista (sobre un botón): el evento no llega aquí.
	if manual_control and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_burst_held = false
		return
	var rate := TEST_RATES[test_weapon_index]
	if rate <= 0.0:
		return
	_burst_timer += delta
	var interval := 1.0 / rate
	while _burst_timer >= interval:
		_burst_timer -= interval
		_pending.append({"kind": "test_shot", "screen": _burst_screen})


## Agrega otro Bradley de blanco al costado (con la misma dotación que el principal). Devuelve el nuevo.
## JUG-296: con los tres del comienzo, a 70 m o más, en fila y a la vista: les llegan el TOW y el Kornet.
func spawn_target_bradley() -> TrackedVehicle:
	var k := vehicles.size()
	var spot := Vector3(14.0 * k, 0.0, 6.0) if k < 3 else Vector3(70.0 + 12.0 * ((k - 3) / 5), 0.0, 6.0 - 14.0 * ((k - 3) % 5))
	var spawned := spawn_vehicle(spot, 0.0, "BRADLEY-%d" % (k + 1))
	last_test_vehicle = spawned
	_last_order = "nuevo blanco: %s" % spawned.entity_id
	return spawned


## Vehículos sobre los que actúan los botones DEV: el último tocado por el tirador o, si no, los seleccionados (o el
## principal).
func _dev_targets() -> Array[TrackedVehicle]:
	if last_test_vehicle != null and is_instance_valid(last_test_vehicle):
		var list: Array[TrackedVehicle] = [last_test_vehicle]
		return list
	return _command_targets()


func dev_fire() -> int:
	var count := 0
	for v in _dev_targets():
		if v.damage_model != null and v.damage_model.dev_start_fire("fuel_upper"):
			count += 1
	_last_order = "DEV: fuego en el tanque (%d)" % count
	return count


func dev_ammo() -> int:
	var count := 0
	for v in _dev_targets():
		if v.damage_model != null and v.damage_model.dev_ignite_ammo():
			count += 1
	_last_order = "DEV: munición encendida (%d)" % count
	return count


func dev_explode_vehicle() -> int:
	var count := 0
	for v in _dev_targets():
		if v.damage_model != null and v.damage_model.dev_explode():
			count += 1
	_last_order = "DEV: vehículo explotado (%d)" % count
	return count


## JUG-233: vehículos invencibles sí o no (todos los del laboratorio y los que se agreguen después).
func set_test_invulnerable(on: bool) -> void:
	test_invulnerable = on
	for v in vehicles:
		if v.damage_model != null:
			v.damage_model.invulnerable = on
	_last_order = "invencible: %s (los impactos se ven, no dañan)" % ("sí" if on else "no")


func toggle_test_invulnerable() -> void:
	set_test_invulnerable(not test_invulnerable)


## DEV: deja sanos todos los vehículos del laboratorio.
func dev_repair_all() -> void:
	for v in vehicles:
		if v.damage_model != null:
			v.damage_model.dev_restore()
		else:
			v.repair_tracks()
		# JUG-233: también las marcas (el Bradley invencible las acumula).
		if damage_effects != null:
			damage_effects.clear_marks(v)
	_last_order = "DEV: todo reparado"


## Cámara de cerca (órbita alrededor del blanco; rueda acerca, clic central gira) o vuelta a la táctica.
func toggle_close_camera() -> void:
	if camera_mode == CAMERA_CHASE:
		camera_mode = CAMERA_RTS
		tactical.center_on(focus_vehicle().global_position)
		return
	var target := last_test_vehicle if last_test_vehicle != null and is_instance_valid(last_test_vehicle) else focus_vehicle()
	var list: Array[TrackedVehicle] = [target]
	select_vehicles(list)
	camera_mode = CAMERA_CHASE
	_orbit_distance = 11.0
	_orbit_pitch = 0.3
	_orbit_yaw = 1.2


func cycle_test_distance() -> void:
	test_distance_index = (test_distance_index + 1) % TEST_DISTANCES.size()
	test_from_camera = false


func toggle_test_source() -> void:
	test_from_camera = not test_from_camera


func cycle_wind() -> void:
	test_wind_index = (test_wind_index + 1) % TEST_WINDS.size()
	rockets.wind_base = Vector3(TEST_WINDS[test_wind_index], 0.0, 0.0)


## Texto del último tiro (también para el RPG cuando llega).
func test_result_text() -> String:
	var t := last_test_shot
	if t.is_empty():
		return "Todavía no disparaste. Elegí un arma y hacé clic sobre el vehículo."
	if bool(t.get("rocket", false)) and not t.has("outcome_name"):
		return "%s en vuelo…" % t["weapon"]
	if not t.has("outcome_name"):
		return "%s: no tocó nada" % t["weapon"]
	var text := "%s a %.0f m: %s" % [t["weapon"], float(t.get("distance_m", 0.0)), t["outcome_name"]]
	if String(t.get("region", "")) != "":
		text += " · %s · %.0f° · %.0f mm efectivos contra %.0f" % [t["region"], float(t.get("angle_deg", 0.0)),
			float(t.get("effective_mm", 0.0)), float(t.get("penetration_mm", 0.0))]
	if String(t.get("external", "")) != "":
		text += " · pieza externa: %s" % t["external"]
	var parts := PackedStringArray()
	for id: String in t.get("parts", PackedStringArray()):
		parts.append(last_test_vehicle.damage_model.part_name(id) if is_instance_valid(last_test_vehicle) else id)
	if not parts.is_empty():
		text += "\nDañó: %s" % ", ".join(parts)
	var hurt: PackedStringArray = t.get("crew", PackedStringArray())
	if not hurt.is_empty():
		text += " · heridos: %d" % hurt.size()
	if bool(t.get("exited", false)):
		text += "\nATRAVESÓ: salió por %s" % t.get("exit_region", "")
	elif t.has("exit_region"):
		text += "\nNo salió por %s (le quedaban %.0f mm, hacían falta %.0f)" % [t["exit_region"], float(t.get("residual_mm", 0.0)),
			float(t.get("exit_mm", 0.0))]
	if test_invulnerable:
		text += "
INVENCIBLE: lo de arriba es lo que habría pasado; no se aplicó ningún daño"
	return text


func _on_rocket_detonated(point: Vector3, result: Dictionary) -> void:
	var weapon := String(last_test_shot.get("weapon", "RPG-7"))
	var distance := float(last_test_shot.get("distance_m", 0.0))
	last_test_shot = result.duplicate()
	last_test_shot["weapon"] = weapon
	last_test_shot["distance_m"] = distance
	last_test_shot["rocket"] = true
	last_test_shot["hit"] = true
	if not last_test_shot.has("outcome_name"):
		last_test_shot["outcome_name"] = "estalló en el suelo"
	for v in vehicles:
		if is_instance_valid(v) and v.global_position.distance_to(point) < 6.0:
			last_test_vehicle = v
	var blasted := rockets.last_backblast.size()
	if blasted > 0:
		last_test_shot["outcome_name"] = "%s · contrachorro sobre %d soldado(s)" % [last_test_shot["outcome_name"], blasted]


func _on_rocket_grazed(_point: Vector3) -> void:
	last_test_shot["outcome_name"] = "rasante: la espoleta no detonó y el cohete patinó"


func _build_test_panel(layer: CanvasLayer, style: StyleBox) -> void:
	_test_panel = PanelContainer.new()
	_test_panel.name = "TestPanel"
	_test_panel.theme = DevTheme.shared()
	_test_panel.add_theme_stylebox_override("panel", style)
	_test_panel.anchor_left = 1.0
	_test_panel.anchor_right = 1.0
	_test_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_test_panel.offset_right = -8
	_test_panel.offset_top = 8
	_test_panel.visible = false
	layer.add_child(_test_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	_test_panel.add_child(box)
	var title := Label.new()
	title.text = "Pruebas de impacto · clic izq. sobre el vehículo: disparar · mantener: ráfaga"
	box.add_child(title)
	var weapons := HBoxContainer.new()
	box.add_child(weapons)
	var short_names := ["Fusil (4)", "12,7 (5)", "25 HEI (6)", "25 APDS (7)", "30 mm (8)", "RPG VL (9)", "RPG V (0)"]
	var tips := ["Bala de fusil 7,62: nunca perfora, deja marca", "Ametralladora 12,7 mm perforante",
		"25 mm explosivo (M242 del Bradley): estalla en la chapa", "25 mm subcalibre: perfora el costado",
		"30 mm perforante (BMP-2): perfora y puede atravesar", "RPG-7 con PG-7VL: carga hueca de ~500 mm",
		"RPG-7 con PG-7V: carga hueca de ~260 mm"]
	for i in short_names.size():
		var b := Button.new()
		b.text = short_names[i]
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = tips[i]
		b.pressed.connect(select_test_weapon.bind(i))
		weapons.add_child(b)
		_weapon_buttons.append(b)
	var shooter := HBoxContainer.new()
	box.add_child(shooter)
	_source_button = _test_action(shooter, "", "Tirador visible (poste azul) del lado de la cámara, o la cámara misma",
		toggle_test_source)
	_distance_button = _test_action(shooter, "", "Distancia del tirador al punto: 50, 100, 150 o 200 m", cycle_test_distance)
	_wind_button = _test_action(shooter, "", "Viento hacia el este para el RPG (el cohete se tuerce HACIA el viento)", cycle_wind)
	_test_action(shooter, "Ver de cerca", "Cámara cerca del blanco (otra vez: vuelve a la táctica)", toggle_close_camera)
	var dev := HBoxContainer.new()
	box.add_child(dev)
	_test_action(dev, "Encender fuego", "DEV: incendio en el tanque sin extintor", func() -> void: dev_fire())
	_test_action(dev, "Detonar munición", "DEV: la munición se enciende y deflagra por las escotillas", func() -> void: dev_ammo())
	_test_action(dev, "Explotar vehículo", "DEV: explosión catastrófica", func() -> void: dev_explode_vehicle())
	_test_action(dev, "Reparar todo (DEV)", "DEV: deja sanos todos los vehículos", dev_repair_all)
	_test_action(dev, "+ Bradley", "Agrega otro Bradley de blanco, a unos 70 m a la derecha", func() -> void: spawn_target_bradley())
	_test_action(dev, "+ BTR-82A", "Agrega un BTR-82A del bando rojo al costado izquierdo", func() -> void: spawn_btr())
	_test_action(dev, "+ BMP-2M", "Agrega un BMP-2M del bando rojo al costado izquierdo", func() -> void: spawn_bmp())
	# JUG-293: ruedas del vehículo elegido (o del último de prueba), de a una.
	var wheels := HBoxContainer.new()
	dev.get_parent().add_child(wheels)
	var wheel_title := Label.new()
	wheel_title.text = "Ruedas:"
	wheels.add_child(wheel_title)
	_test_action(wheels, "Pinchar", "DEV: cuatro balazos de fusil en la rueda siguiente (se desinfla de a poco)", func() -> void: dev_wheel(-1))
	_test_action(wheels, "Desinflar", "DEV: rueda siguiente sin aire", func() -> void: dev_wheel(VehicleTires.Stage.FLAT))
	_test_action(wheels, "Reventar", "DEV: goma rota", func() -> void: dev_wheel(VehicleTires.Stage.BURST))
	_test_action(wheels, "Sin goma", "DEV: queda en llanta", func() -> void: dev_wheel(VehicleTires.Stage.RIM))
	_test_action(wheels, "Arrancar", "DEV: sale la rueda entera", func() -> void: dev_wheel(VehicleTires.Stage.LOST))
	_invulnerable_button = _test_action(dev, "", "Invencible: los impactos se ven (marcas, chispas, perforar, atravesar) pero no hacen daño, fuego ni explosión. Vale también para los Bradley nuevos. «Reparar todo» borra las marcas",
		toggle_test_invulnerable)
	_invulnerable_button.toggle_mode = true
	_test_result = Label.new()
	_test_result.name = "TestResult"
	_test_result.custom_minimum_size = Vector2(620, 0)
	_test_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	DevTheme.dim(_test_result)
	box.add_child(_test_result)


func _test_action(row: HBoxContainer, text: String, tip: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.tooltip_text = tip
	b.pressed.connect(action)
	row.add_child(b)
	return b


func _update_test_panel() -> void:
	if _test_panel == null:
		return
	if _shooter_marker != null:
		_shooter_marker.visible = test_mode and not test_from_camera and shooter_position != Vector3.INF
		if _shooter_marker.visible:
			_shooter_marker.global_position = shooter_position - Vector3.UP * (SHOOTER_HEIGHT - 1.4)
	if not _test_panel.visible:
		return
	for i in _weapon_buttons.size():
		_weapon_buttons[i].set_pressed_no_signal(i == test_weapon_index)
	_source_button.text = "Desde: la cámara" if test_from_camera else "Desde: tirador"
	_distance_button.text = "Distancia %.0f m" % TEST_DISTANCES[test_distance_index]
	_distance_button.disabled = test_from_camera
	_wind_button.text = "Viento %.0f m/s" % TEST_WINDS[test_wind_index]
	_invulnerable_button.text = "Invencible: sí" if test_invulnerable else "Invencible: no"
	_invulnerable_button.set_pressed_no_signal(test_invulnerable)
	_test_result.text = test_result_text()


func _build_shooter_marker() -> void:
	_shooter_marker = MeshInstance3D.new()
	_shooter_marker.name = "ShooterMarker"
	var pole := CylinderMesh.new()
	pole.top_radius = 0.12
	pole.bottom_radius = 0.25
	pole.height = 2.8
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.3, 0.55, 1.0)
	pole.material = material
	_shooter_marker.mesh = pole
	_shooter_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shooter_marker.visible = false
	add_child(_shooter_marker)
