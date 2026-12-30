class_name Lab
extends Node3D

## Base de los laboratorios: servicios de batalla, soldados, navegación horneada y
## presentación. Cada laboratorio define su escenario en la escena y sus soldados en
## `_spawn_plan()`. Las órdenes se aceptan cuando la navegación está sincronizada.

signal ready_for_commands

const SOLDIER_SCENE: PackedScene = preload("res://game/units/soldier.tscn")
const COVER_WEIGHTS: CoverWeights = preload("res://content/definitions/ai/cover_weights.tres")
## Bando del jugador.
const FACTION_ID: String = "A"
const ID_PREFIX_BY_FACTION: Dictionary = {"A": "A-SOL", "B": "B-SOL"}
const AGENT_RADIUS: float = 0.5
const AGENT_HEIGHT: float = 1.75
## Radio del navmesh de pareja (rescatista que arrastra a un herido, D103).
const PAIR_AGENT_RADIUS: float = 0.75
const WORLD_LAYER_MASK: int = 1
const NAVIGATION_READY_TIMEOUT_FRAMES: int = 300
const NAVIGATION_PROBE_TOLERANCE: float = 0.3
const NAVIGATION_EDGE_MAX_LENGTH: float = 3.0
## Mantener los valores históricos salvo laboratorios de pasos estrechos explícitos.
@export var navigation_agent_radius: float = AGENT_RADIUS
@export var navigation_cell_size: float = 0.25
## Distancia máxima entre la sonda de aparición y el navmesh para dar la navegación por lista. En
## un mapa del usuario la aparición puede caer junto a un borde que el radio del agente recorta
## (JUG-098); el navmesh viejo responde con el origen, mucho más lejos.
@export var navigation_probe_tolerance: float = NAVIGATION_PROBE_TOLERANCE
## Semilla de la batalla por defecto: la de siempre para los laboratorios y sus pruebas.
const DEFAULT_BATTLE_SEED: int = 20261020
## Granada de prueba de F6 (RTS-025).
## JUG-066 (D250): granadas de cada bando.
const RGD5_DEFINITION: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_rgd5.tres")
const M67_DEFINITION: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_m67.tres")
const TEST_RAY_LENGTH: float = 2000.0
## JUG-068 (D252): proyectiles de prueba de F7 (Mayús+F7 cambia cuál) y armas de gran calibre de
## F9 (para los seleccionados, en orden; vuelve al fusil).
const HEAVY_EXPLOSIVES: Array[ExplosiveDefinition] = [
	preload("res://content/definitions/weapons/explosive_mortar_82.tres"),
	preload("res://content/definitions/weapons/explosive_mortar_120.tres"),
	preload("res://content/definitions/weapons/explosive_artillery_152.tres"),
	# JUG-195: andanada de Grad (12 cohetes de 122 mm).
	preload("res://content/definitions/weapons/explosive_grad_122.tres"),
	# JUG-117: el de 155 mm (OTAN), el que hace ceder las paredes de las trincheras.
	preload("res://content/definitions/weapons/explosive_artillery_155.tres"),
	# JUG-262: con espoleta de proximidad (estallan en el aire, sin cráter).
	preload("res://content/definitions/weapons/explosive_artillery_155_airburst.tres"),
	preload("res://content/definitions/weapons/explosive_mortar_120_airburst.tres"),
]
## JUG-262: el 155 mm de suelo (con el que empieza F7 en el laboratorio de explosiones).
const HEAVY_155_INDEX: int = 4
const HEAVY_WEAPONS: Array[WeaponDefinition] = [
	preload("res://content/definitions/weapons/mg_12_7_provisional.tres"),
	preload("res://content/definitions/weapons/autocannon_30_provisional.tres"),
]
var _heavy_index: int = 0
## JUG-069 (D253): disparo de prueba con el ratón (FieldTools): la bala sale desde
## TEST_SHOT_DISTANCE detrás del punto (en la dirección en que mira la cámara) y TEST_SHOT_RISE
## más alta, y da en lo que hay bajo el cursor: un soldado vivo, tendido o muerto.
const TEST_SHOT_DISTANCE: float = 20.0
const TEST_SHOT_RISE: float = 1.5
## Capas del clic: escenario, soldados y ragdolls.
const TEST_SHOT_MASK: int = 1 | 2 | 4
var _test_rng := RandomNumberGenerator.new()
## Heridos que se pueden colocar con las herramientas (D108).
## LEG_RIGHT y LEG_LEFT (JUG-054): una bala en esa pierna; se vendará solo (SelfAid).
enum Casualty { NONE, DOWNED, CRITICAL, WOUNDED, LEG_RIGHT, LEG_LEFT, ARM_RIGHT }
## Daño de cada herido: [zona, cantidad]. Con el perfil de bala: el cuerpo sin salud queda
## abatido, con 25 de más (`critical_overkill`) crítico y 40 en el cuerpo, herido leve.
## JUG-053 (D237): el crítico, antes en la cabeza, que ahora mata.
const CASUALTY_DAMAGE: Dictionary = {
	Casualty.DOWNED: ["body", 100.0],
	Casualty.CRITICAL: ["body", 130.0],
	Casualty.WOUNDED: ["body", 40.0],
	Casualty.LEG_RIGHT: ["leg_right", 34.0],
	Casualty.LEG_LEFT: ["leg_left", 34.0],
	# JUG-055 (D239): una bala en el brazo derecho; lo cura un compañero (BuddyAid).
	Casualty.ARM_RIGHT: ["arm_right", 34.0],
}

var units: Array[Soldier] = []
var player_units: Array[Soldier] = []
var hostile_units: Array[Soldier] = []
var is_ready_for_commands: bool = false
## Bando que selecciona y manda el jugador (`set_controlled_faction`, D083). Las pruebas y
## herramientas siguen usando FACTION_ID.
var controlled_faction_id: String = FACTION_ID
## Semilla de la batalla (D086): escalonado de la percepción y, mezclada con el ID de cada
## soldado, su dispersión. Solo con el ID, los mismos IDs tenían siempre la misma suerte y
## un bando ganaba casi todos los combates simétricos. Se fija antes de crear soldados
## (`_build_world`) o se cambia con `reseed`.
var battle_seed: int = DEFAULT_BATTLE_SEED
## Mapa del navmesh de pareja (`_bake_pair_navigation`, D103).
var pair_map: RID
var _pair_region: RID

@onready var registry: EntityRegistry = $Services/EntityRegistry
@onready var clock: SimulationClock = $Services/SimulationClock
@onready var dispatcher: CommandDispatcher = $Services/CommandDispatcher
@onready var damage: DamageService = $Services/DamageService
@onready var perception: PerceptionService = $Services/PerceptionService
@onready var autonomous_fire: AutonomousFire = $Services/AutonomousFire
@onready var cover: CoverService = $Services/CoverService
@onready var autonomous_cover: AutonomousCover = $Services/AutonomousCover
@onready var suppression: SuppressionService = $Services/SuppressionService
@onready var peek: PeekController = $Services/PeekController
@onready var squad: SquadController = $Services/SquadController
@onready var bounds: BoundingAdvance = $Services/BoundingAdvance
## Se crea en código para no tocar la escena de cada laboratorio (RTS-006).
var postures := PostureController.new()
## Fuego en marcha (RTS-017, D116), también en código.
var moving_fire := MovingFire.new()
## Marcha en grupo: sectores de barrida y reagruparse (RTS-036, D137), también en código.
var march := MarchDiscipline.new()
## Turnos de salida (RTS-038, D142), también en código.
var traffic := TrafficCoordinator.new()
## Oído (RTS-007, D093), también en código.
var hearing := HearingService.new()
var defender_retreat := DefenderRetreat.new()
## JUG-084 (D271): los que no tienen orden dejan pasar a los que sí.
var give_way := GiveWayService.new()
## F6-2 (D274): mapa de amenaza conocido (por soldado, desde su memoria) y su vista (F11).
var threat_map := ThreatMap.new()
## F6-5 (D277): moral de cada soldado.
var morale := MoraleService.new()
## F6-6 (D278): retirada o rendición del quebrado.
var break_response := BreakResponse.new()
## F6-8 (D279, M4-F): mando del bando rival (apagado hasta que un mapa o laboratorio le da objetivo).
var enemy_command := EnemyCommander.new()
var threat_map_view := ThreatMapView.new()
var fire_reaction := FireReaction.new()
var blind_fire := BlindFire.new()
## Señales visuales (RTS-007, D094) y su gesto provisional, también en código.
var signals := SignalService.new()
var gesture_view := GestureView.new()
## Avance cauteloso hacia el último contacto (RTS-008, D099), también en código.
var contact_search := ContactSearch.new()
## Atención a heridos: RCP y tratamiento (RTS-010 y RTS-011, D101 y D102), también en código.
var care := CasualtyCare.new()
## JUG-054 (D238): el herido en una pierna se venda solo, también en código.
var self_aid := SelfAid.new()
## JUG-055 (D239): un compañero cura al herido que sigue en pie, también en código.
var buddy_aid := BuddyAid.new()
## Petición de ayuda de los abatidos (RTS-016, D110), también en código.
var help_calls := HelpCalls.new()
## Agarre provisional del arrastre (RTS-012, D103), también en código.
var drag_view := DragView.new()
## Rótulo «¡AYUDA!» sobre el abatido que la pide (D115), también en código.
var help_view := HelpCallView.new()
## Escuadrones de 6 y su política de rescate (RTS-018, D121), también en código.
var squads := SquadRoster.new()
## JUG-301: nombres y jerarquías.
var identities := IdentityService.new()
## Panel de escuadrones (D121) y minimapa (RTS-019, D122), en la capa del HUD.
var squad_panel := SquadPanel.new()
var minimap := Minimap.new()
## JUG-297: menú de Esc (teclas, ayudas, interfaz, reiniciar y salir).
var game_menu := GameMenu.new()
## JUG-316: la hora del día y su panel (O).
var day: DayCycle
var day_panel: DayPanel
var light_shafts: LightShafts
## Vista previa de puestos con Ctrl (D123), en el mundo.
var cover_preview := CoverPreview.new()
## Explosiones (RTS-025, D128): metralla y onda por la línea de tiro; F6 hace explotar una de prueba.
var explosions := ExplosionService.new()
## JUG-120 (D314): lo sólido del mundo, para que el polvo, el humo y la onda que se ven no lo atraviesen.
var solids := SolidField.new()
const SOLID_BUDGET_USEC: int = 2500
## JUG-121 (D314): gas de las explosiones (humo y polvo con presión, flotación, viento y choques).
var gas := GasService.new()
var gas_view := GasView.new()
## JUG-123 (D317): humo volumétrico (fluido en la GPU). Con GPU reemplaza el dibujo de GasView y las
## bocanadas de los chorros, y GasService deja de recibir explosiones (JUG-125, D319).
var smoke_volumes := SmokeVolumes.new()
## JUG-042 (D226): granadas de mano en vuelo (las lanza la entrada agresiva).
var grenades := GrenadeService.new()
## JUG-195 (D416): mortero, artillería y Grad con tiempo de vuelo (F7 y el disparo de prueba).
var indirect_fire := IndirectFireService.new()
var incoming_view := IncomingShellView.new()
## JUG-302: granadas y fuego de apoyo por orden del jugador; JUG-303: apoyos del comandante.
var grenade_orders := GrenadeOrders.new()
var support_fire := SupportFire.new()
var support_calls := SupportCallService.new()
var target_picker := TargetPicker.new()
var infantry_orders: InfantryOrders
## JUG-061 (D245): nubes de las granadas de humo; tapan la vista (PerceptionService).
var smoke := SmokeService.new()
## JUG-042: clic izquierdo en una casa: entrar, entrada táctica o agresiva.
var building_menu := BuildingMenu.new()
## JUG-182 (doc 20, D407): sonido del jugador. Solo escucha eventos: no cambia la simulación.
var player_sound := SoundService.new()
@onready var navigation_region: NavigationRegion3D = $World/NavigationRegion3D
@onready var units_root: Node3D = $World/Units
@onready var markers_root: Node3D = $World/Markers
@onready var tactical_camera: TacticalCamera = $Presentation/TacticalCamera
@onready var selection: SelectionController = $Presentation/SelectionController
@onready var command_input: CommandInput = $Presentation/CommandInput
@onready var hud: Hud = $Presentation/HudLayer/Hud
@onready var sight_debug: SightDebugView = $Presentation/SightDebugView
@onready var cover_debug: CoverDebugView = $Presentation/CoverDebugView
## F6-1 (D273): F10, decisiones de utilidad de los seleccionados.
var decision_debug := DecisionDebugView.new()


func _ready() -> void:
	_build_world()
	dispatcher.setup(registry, clock, cover, squad, bounds, care)
	damage.setup(registry)
	perception.setup(clock)
	cover.setup(clock, registry)
	cover.collect($World)
	squad.setup(cover, COVER_WEIGHTS)
	bounds.setup(dispatcher, registry, squad, cover, clock, COVER_WEIGHTS)
	bounds.postures = postures
	suppression.setup(clock)
	$Services.add_child(explosions)
	explosions.setup(registry, damage, suppression, clock, $World, markers_root)
	solids.setup($World, WORLD_LAYER_MASK)
	# JUG-187: los trocitos y la tierra que cae no arman más de esto de lo sólido por cuadro (esperan al siguiente).
	solids.frame_budget_usec = SOLID_BUDGET_USEC
	explosions.solids = solids
	gas.name = "GasService"
	$Services.add_child(gas)
	gas.setup(clock, solids, battle_seed + 7)
	explosions.gas = gas
	gas_view.name = "GasView"
	# Fuera de Markers: ahí solo van las marcas de órdenes (las pruebas las cuentan).
	$World.add_child(gas_view)
	gas_view.setup(gas)
	smoke_volumes.name = "SmokeVolumes"
	$World.add_child(smoke_volumes)
	smoke_volumes.setup(solids)
	# JUG-222: los soldados que andan dentro del humo lo apartan (solo dibujo).
	smoke_volumes.registry = registry
	if not smoke_volumes.volumes.is_empty():
		explosions.smoke = smoke_volumes
		gas_view.visible = false
		# JUG-125 (D319): con humo volumétrico, el gas por partículas no se ve y nadie lo usa todavía (la
		# vista sigue con SmokeService): simularlo costaba 3–10 ms de CPU por paso y daba los tirones.
		explosions.gas = null
		ExplosionEffect.volumetric_smoke = true
	else:
		ExplosionEffect.volumetric_smoke = false
	explosions.warm_up_effects(HEAVY_EXPLOSIVES[0])
	grenades.name = "GrenadeService"
	$Services.add_child(grenades)
	grenades.setup(clock, explosions, $World, markers_root)
	indirect_fire.name = "IndirectFireService"
	$Services.add_child(indirect_fire)
	indirect_fire.setup(clock, explosions, $World)
	# JUG-260: el proyectil que se ve llegar en las últimas décimas.
	incoming_view.name = "IncomingShellView"
	$World.add_child(incoming_view)
	incoming_view.setup(indirect_fire, clock)
	indirect_fire.impacted.connect(func(shell: IndirectFireService.Shell, report: ExplosionService.ExplosionReport) -> void:
		# Los apoyos del comandante no son de prueba: no llenan el registro con su detalle.
		if not shell.source_id.begins_with(SupportCallService.SOURCE_PREFIX):
			_log_explosion(report))
	# JUG-068 (D252, el usuario): el Bando A (azul) lanza la M67; el hostil (rojo), la RGD-5.
	grenades.definitions = {FACTION_ID: M67_DEFINITION, "B": RGD5_DEFINITION}
	smoke.name = "SmokeService"
	$Services.add_child(smoke)
	smoke.setup(clock, markers_root)
	# JUG-138: con GPU, la nube de la granada de humo se dibuja con el humo volumétrico.
	if not smoke_volumes.volumes.is_empty():
		smoke.visual_sink = smoke_volumes.add_smoke_grenade
		smoke.drift = SmokeFluid.DEFAULT_WIND * SmokeFluid.WHITE_DRIFT
	grenades.smoke = smoke
	grenade_orders.name = "GrenadeOrders"
	$Services.add_child(grenade_orders)
	grenade_orders.setup(dispatcher, clock, grenades)
	dispatcher.set_grenade_orders(grenade_orders)
	support_fire.name = "SupportFire"
	$Services.add_child(support_fire)
	support_fire.setup(dispatcher, clock, units_root)
	support_calls.name = "SupportCallService"
	$Services.add_child(support_calls)
	support_calls.setup(indirect_fire, smoke, clock, dispatcher)
	perception.smoke = smoke
	peek.setup(dispatcher, registry, clock, cover)
	# La cobertura se conecta antes que el fuego: tras un barrido, primero se decide si
	# ponerse a cubierto y solo después, si se queda, a quién disparar.
	autonomous_cover.setup(dispatcher, registry, perception, cover, COVER_WEIGHTS, clock, peek)
	autonomous_fire.setup(dispatcher, registry, perception, cover)
	autonomous_fire.clock = clock
	moving_fire.name = "MovingFire"
	$Services.add_child(moving_fire)
	moving_fire.setup(dispatcher, registry, perception, autonomous_fire)
	march.name = "MarchDiscipline"
	$Services.add_child(march)
	march.setup(dispatcher, clock, units_root)
	traffic.name = "TrafficCoordinator"
	$Services.add_child(traffic)
	traffic.setup(clock)
	dispatcher.traffic = traffic
	# Después del fuego autónomo: ve el ataque que este acaba de empezar (D089).
	postures.name = "PostureController"
	$Services.add_child(postures)
	postures.setup(dispatcher, perception, cover, clock, peek)
	postures.reseed(battle_seed)
	hearing.name = "HearingService"
	$Services.add_child(hearing)
	hearing.setup(clock)
	hearing.reseed(battle_seed)
	# JUG-082 (D269): giro hacia unos disparos oídos; los demás que giran a un soldado parado (la IA de
	# cobertura, el despeje) lo respetan mientras dura (`Soldier.is_alerted`).
	fire_reaction.name = "FireReaction"
	$Services.add_child(fire_reaction)
	fire_reaction.setup(suppression, clock)
	# JUG-083 (D270): ráfaga a través de una pared fina al oír a alguien detrás.
	blind_fire.name = "BlindFire"
	$Services.add_child(blind_fire)
	blind_fire.setup(dispatcher, perception, clock)
	# JUG-081 (D268): repliegue de los defensores (tras el barrido, como AutonomousCover).
	defender_retreat.name = "DefenderRetreat"
	$Services.add_child(defender_retreat)
	defender_retreat.setup(dispatcher, registry, perception, clock)
	give_way.name = "GiveWayService"
	$Services.add_child(give_way)
	give_way.setup(dispatcher, registry, clock)
	threat_map.name = "ThreatMap"
	$Services.add_child(threat_map)
	threat_map.setup(clock)
	dispatcher.threat_map = threat_map
	morale.name = "MoraleService"
	$Services.add_child(morale)
	morale.setup(registry, clock, dispatcher)
	morale.cover = cover
	break_response.name = "BreakResponse"
	$Services.add_child(break_response)
	break_response.setup(dispatcher, registry, clock, threat_map, morale)
	enemy_command.name = "EnemyCommander"
	$Services.add_child(enemy_command)
	enemy_command.setup(dispatcher, registry, clock)
	signals.name = "SignalService"
	$Services.add_child(signals)
	signals.setup(perception, cover, clock)
	signals.reseed(battle_seed)
	peek.reseed(battle_seed)
	# Después de AutonomousCover: no da un paso si esta acaba de mandarlo a cubrirse.
	contact_search.name = "ContactSearch"
	$Services.add_child(contact_search)
	contact_search.setup(dispatcher, registry, perception, cover, autonomous_cover, peek, clock)
	care.name = "CasualtyCare"
	$Services.add_child(care)
	care.setup(dispatcher, registry, clock, autonomous_cover, peek, cover)
	self_aid.name = "SelfAid"
	$Services.add_child(self_aid)
	self_aid.setup(dispatcher, cover, clock, peek)
	buddy_aid.name = "BuddyAid"
	$Services.add_child(buddy_aid)
	buddy_aid.setup(dispatcher, registry, clock, cover, peek)
	dispatcher.set_buddy_aid(buddy_aid)
	contact_search.care = care
	autonomous_fire.retreat = defender_retreat
	squads.name = "SquadRoster"
	$Services.add_child(squads)
	squads.setup(registry)
	care.squads = squads
	buddy_aid.squads = squads
	bounds.squads = squads
	# Antes de CasualtyCare en la física (prioridad 9 frente a 10).
	help_calls.name = "HelpCalls"
	$Services.add_child(help_calls)
	help_calls.setup(clock)
	help_calls.reseed(battle_seed)
	help_calls.help_called.connect(care.on_help_called)
	signals.signal_emitted.connect(_log_signal)
	gesture_view.name = "GestureView"
	$Presentation.add_child(gesture_view)
	gesture_view.setup(signals, registry)
	drag_view.name = "DragView"
	$Presentation.add_child(drag_view)
	drag_view.setup(care, registry)
	help_view.name = "HelpCallView"
	$Presentation.add_child(help_view)
	decision_debug.name = "DecisionDebugView"
	$Presentation.add_child(decision_debug)
	threat_map_view.name = "ThreatMapView"
	$Presentation.add_child(threat_map_view)
	player_sound.name = "SoundService"
	$Presentation.add_child(player_sound)
	player_sound.setup(tactical_camera)
	player_sound.connect_explosions(explosions)
	player_sound.connect_indirect_fire(indirect_fire)
	# JUG-197 (S-4): la misma lista de edificios (se llena después; solo la lee).
	player_sound.buildings = dispatcher.buildings
	dispatcher.message.connect(hud.add_log)
	hud.setup(registry, cover, autonomous_cover, peek, bounds, postures, signals, contact_search, care)
	hud.self_aid = self_aid
	hud.buddy_aid = buddy_aid
	_spawn_soldiers()
	hud.squads = squads
	sight_debug.setup(units, selection, registry)
	cover_debug.setup(cover, registry, units)
	decision_debug.setup(units, autonomous_cover, clock)
	threat_map_view.setup(units, threat_map)
	selection.setup(tactical_camera.camera, player_units, squads)
	selection.selection_changed.connect(hud.set_selected_ids)
	selection.drag_rect_changed.connect(hud.set_selection_rect)
	command_input.setup(tactical_camera.camera, selection, dispatcher, markers_root, FACTION_ID, hostile_units, player_units)
	command_input.squad_controller = squad
	command_input.squads = squads
	selection.buildings = dispatcher.buildings
	$Presentation/HudLayer.add_child(building_menu)
	building_menu.setup(selection, command_input)
	$Presentation/HudLayer.add_child(squad_panel)
	squad_panel.setup(self)
	# Último hijo: recibe los clics antes que la selección y las órdenes.
	target_picker.name = "TargetPicker"
	add_child(target_picker)
	target_picker.setup(tactical_camera.camera, func() -> Array[Building]: return dispatcher.buildings)
	infantry_orders = InfantryOrders.new(self)
	command_input.orders = infantry_orders
	$Presentation/HudLayer.add_child(minimap)
	minimap.setup(self)
	$Presentation.add_child(game_menu)
	game_menu.add_view("SightView", "Líneas de visión de todos (Mayús + F10)", func() -> bool: return sight_debug.show_all, func(on: bool) -> void: sight_debug.show_all = on)
	game_menu.add_view("CoverView", "Coberturas (Mayús + F11)", func() -> bool: return cover_debug.visible, func(on: bool) -> void: cover_debug.visible = on)
	game_menu.add_view("DecisionView", "Por qué deciden los elegidos (F10)", func() -> bool: return decision_debug.visible, func(on: bool) -> void: decision_debug.visible = on)
	game_menu.add_view("ThreatView", "Dónde les pueden ver a los elegidos (F11)", func() -> bool: return threat_map_view.visible, func(on: bool) -> void: threat_map_view.visible = on)
	day = DayCycle.attach(self, clock, day_key())
	day_panel = DayPanel.attach($Presentation, day)
	light_shafts = LightShafts.attach(self, day, _shafts_ground)
	game_menu.add_view("LightShafts", "Luz volumétrica (rayos de sol, aire encendido)", func() -> bool: return HudSettings.shared().light_shafts,
		func(on: bool) -> void: HudSettings.shared().set_light_shafts(on))
	if day_panel != null:
		game_menu.add_action("DayHour", "Hora del día (O)", func() -> void:
			game_menu.close()
			day_panel.open())
	$World.add_child(cover_preview)
	cover_preview.setup(tactical_camera.camera, selection, squad, bounds)
	cover_preview.squads = squads
	cover_preview.dispatcher = dispatcher

	await _bake_navigation()
	await _bake_pair_navigation()
	cover.add_generated(navigation_region.get_navigation_map())
	dispatcher.set_navigation_map(navigation_region.get_navigation_map())
	autonomous_cover.set_navigation_map(navigation_region.get_navigation_map())
	contact_search.set_navigation_map(navigation_region.get_navigation_map())
	break_response.set_navigation_map(navigation_region.get_navigation_map())
	care.set_navigation_map(navigation_region.get_navigation_map(), pair_map)
	buddy_aid.set_navigation_map(navigation_region.get_navigation_map())
	squad.set_navigation_map(navigation_region.get_navigation_map())
	perception.start(battle_seed)
	# JUG-187: lo que la primera explosión pagaba de una vez (lo sólido del efecto).
	solids.warm_up(Vector3.ZERO)
	WoundVisual.warm_up()
	is_ready_for_commands = true
	hud.add_log(_ready_text())
	_start_battle()
	ready_for_commands.emit()


## Escenario construido en código, antes de recoger coberturas y hornear la navegación
## (bajo `navigation_region`). Los laboratorios de escena no lo usan.
func _build_world() -> void:
	pass


## Con qué nombre se recuerda la hora elegida al reiniciar.
func day_key() -> String:
	return scene_file_path


## Órdenes propias del laboratorio al empezar. Van antes de `ready_for_commands`, así quien
## espera esa señal (pruebas y herramientas) siempre actúa después y puede sustituirlas.
func _start_battle() -> void:
	pass


## JUG-297: Esc que nadie usó (soltar la selección, cancelar una obra o una colocación): abre el menú. La raíz
## recibe la entrada después que todos sus hijos.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_pressed() and not event.is_echo() and (event as InputEventKey).keycode == KEY_ESCAPE:
		game_menu.open()
		get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo() or not event is InputEventKey:
		return
	if event.keycode == KEY_F12 and event.shift_pressed:
		get_tree().reload_current_scene()
	elif event.keycode == KEY_F6:
		_test_explosion()
	elif event.keycode == KEY_F7 and (event as InputEventKey).shift_pressed:
		_heavy_index = (_heavy_index + 1) % HEAVY_EXPLOSIVES.size()
		hud.add_log("Proyectil de prueba (F7): %s" % HEAVY_EXPLOSIVES[_heavy_index].explosive_id)
	elif event.keycode == KEY_F7:
		_test_explosion(HEAVY_EXPLOSIVES[_heavy_index])
	elif event.keycode == KEY_F8:
		GoreSettings.set_enabled(not GoreSettings.is_enabled())
		hud.add_log("Contenido gráfico (sangre y miembros arrancados): %s" % ("sí" if GoreSettings.is_enabled() else "no"))
	elif event.keycode == KEY_F9:
		_cycle_heavy_weapon()


## JUG-068: F9: los seleccionados pasan al arma siguiente de gran calibre (o vuelven al fusil).
func _cycle_heavy_weapon() -> void:
	for soldier in selection.selected_units():
		var current := soldier.weapon.definition
		var index := HEAVY_WEAPONS.find(current)
		if index < 0:
			soldier.set_meta(&"rifle_definition", current)
			soldier.weapon.definition = HEAVY_WEAPONS[0]
		elif index + 1 < HEAVY_WEAPONS.size():
			soldier.weapon.definition = HEAVY_WEAPONS[index + 1]
		else:
			soldier.weapon.definition = soldier.get_meta(&"rifle_definition", current)
		hud.add_log("%s: %s" % [soldier.entity_id, soldier.weapon.definition.weapon_id])


## F6: una granada explota en el suelo bajo el cursor (RTS-025). JUG-066: la del bando que se
## controla (M67 el azul, RGD-5 el rojo; JUG-068), con derribo, aturdimiento y amputación.
## JUG-068: con `definition`, ese proyectil (F7). JUG-069: en `screen_pos` (por defecto, el cursor).
func _test_explosion(definition: ExplosiveDefinition = null, screen_pos: Vector2 = Vector2.INF) -> void:
	var camera := tactical_camera.camera
	if not screen_pos.is_finite():
		screen_pos = get_viewport().get_mouse_position()
	var from := camera.project_ray_origin(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(from, from + camera.project_ray_normal(screen_pos) * TEST_RAY_LENGTH,
		WORLD_LAYER_MASK)
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	if definition == null:
		definition = grenades.definition_for(controlled_faction_id)
	# JUG-195 (D416): mortero, artillería y Grad llegan después de su tiempo de vuelo, disparados
	# desde el lado enemigo; granadas y minas, al instante.
	if definition.flight_time_s > 0.0 and not indirect_fire.instant:
		indirect_fire.fire(definition, hit["position"], _enemy_direction(), "test")
		hud.add_log("Fuego de prueba (%s): %d proyectil(es), llega(n) en %.0f s" % [definition.explosive_id,
			definition.salvo_count, definition.flight_time_s])
		return
	_log_explosion(explosions.detonate(definition, hit["position"]))


## JUG-195: de dónde dispara la artillería de prueba: del lado del enemigo del bando que se manda.
func _enemy_direction() -> Vector3:
	return LabField.facing_of(controlled_faction_id)


func _log_explosion(report: ExplosionService.ExplosionReport) -> void:
	var definition := report.definition
	var hits := PackedStringArray()
	for entity_id: String in report.fragment_hits:
		hits.append("%s ×%d" % [entity_id, report.hits_on(entity_id)])
	var maimed := PackedStringArray()
	for entity_id: String in report.amputations:
		maimed.append("%s (%s)" % [entity_id, report.amputations[entity_id]])
	for entity_id: String in report.devastations:
		maimed.append("%s (destrozo: %s)" % [entity_id, ", ".join(PackedStringArray(report.devastations[entity_id]))])
	hud.add_log("Explosión de prueba (%s): onda %s; metralla %s; derribados %s; aturdidos %s; amputaciones %s" % [
		definition.explosive_id,
		", ".join(report.blast_ids) if not report.blast_ids.is_empty() else "nadie",
		", ".join(hits) if not hits.is_empty() else "nadie",
		", ".join(PackedStringArray(report.knockdowns.keys())) if not report.knockdowns.is_empty() else "nadie",
		", ".join(PackedStringArray(report.staggers.keys())) if not report.staggers.is_empty() else "nadie",
		", ".join(maimed) if not maimed.is_empty() else "nadie"])


## JUG-139: granada de humo de prueba: se enciende donde apunta el ratón (`screen_pos`), como la de un
## soldado (SmokeService: tapa la vista; con GPU, el humo volumétrico). Devuelve el punto, o INF.
func test_smoke(screen_pos: Vector2) -> Vector3:
	var camera := tactical_camera.camera
	var from := camera.project_ray_origin(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(from, from + camera.project_ray_normal(screen_pos) * TEST_RAY_LENGTH,
		WORLD_LAYER_MASK, Building.hidden_roof_rids(dispatcher.buildings))
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return Vector3.INF
	var point: Vector3 = hit["position"]
	smoke.add_cloud(point)
	hud.add_log("Granada de humo de prueba en (%.1f, %.1f, %.1f)" % [point.x, point.y, point.z])
	return point


## JUG-069 (D253): con el ratón, `item` (WeaponDefinition: una bala; ExplosiveDefinition: una
## explosión) en `screen_pos`. Devuelve el ID del soldado alcanzado por la bala, o "".
func test_fire(item: Resource, screen_pos: Vector2) -> String:
	if item is ExplosiveDefinition:
		_test_explosion(item as ExplosiveDefinition, screen_pos)
		return ""
	var definition := item as WeaponDefinition
	if definition == null:
		return ""
	var camera := tactical_camera.camera
	var from := camera.project_ray_origin(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(from, from + camera.project_ray_normal(screen_pos) * TEST_RAY_LENGTH,
		TEST_SHOT_MASK, Building.hidden_roof_rids(dispatcher.buildings))
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return ""
	var point: Vector3 = hit["position"]
	var victim := _soldier_of(hit["collider"] as Node)
	var ahead := GroundMath.flat(-camera.global_basis.z)
	ahead = ahead.normalized() if ahead.length() > 0.01 else Vector3.FORWARD
	var muzzle := point - ahead * TEST_SHOT_DISTANCE + Vector3.UP * TEST_SHOT_RISE
	var direction := (point - muzzle).normalized()
	TracerEffect.spawn(markers_root, muzzle, point)
	if victim == null:
		hud.add_log("Disparo de prueba (%s): al suelo" % definition.weapon_id)
		return ""
	var bone: String = (hit["collider"] as PhysicalBone3D).bone_name if hit["collider"] is PhysicalBone3D else ""
	return apply_test_bullet(definition, victim, point, direction, bone)


## Hueso del ragdoll alcanzado → parte que arranca la bala (el tronco y la cabeza, nada).
const RAGDOLL_BONE_PARTS: Dictionary = {
	"Foot.L": "foot_left", "Foot.R": "foot_right", "LegLower.L": "shin_left", "LegLower.R": "shin_right",
	"LegUpper.L": "thigh_left", "LegUpper.R": "thigh_right", "ArmLower.L": "forearm_left",
	"ArmLower.R": "forearm_right", "ArmUpper.L": "upper_arm_left", "ArmUpper.R": "upper_arm_right",
}


func _state_text(unit: Soldier) -> String:
	var text := unit.health.describe()
	return text if not text.is_empty() else ("ileso (inmortal)" if unit.health.invulnerable else "ileso")


## JUG-069: una bala de `definition` le da a `victim` en `point` viniendo de `direction`: el daño
## (vivo) y, de gran calibre, el miembro arrancado (también al caído o al muerto). En el ragdoll
## (`bone`, el hueso alcanzado), la parte es la de ese hueso.
func apply_test_bullet(definition: WeaponDefinition, victim: Soldier, point: Vector3, direction: Vector3,
		bone: String = "") -> String:
	var zone := FireControl.hit_zone_of(victim, point, direction)
	var amount := definition.damage if zone != "body" else _test_rng.randf_range(definition.torso_damage_min,
		definition.torso_damage_max)
	var before := _state_text(victim)
	if not victim.health.is_dead():
		var event := damage.new_event("prueba", victim.entity_id, point, "bullet", amount, clock.tick)
		event.hit_zone = zone
		event.direction = direction
		damage.apply(event)
	var lost := ""
	if not bone.is_empty():
		if RAGDOLL_BONE_PARTS.has(bone) and _test_rng.randf() < definition.limb_amputation_chance:
			lost = RAGDOLL_BONE_PARTS[bone]
	else:
		lost = LimbLoss.bullet_zone(definition.limb_amputation_chance, zone, point.y - victim.global_position.y,
			victim.posture.is_prone(), _test_rng)
	if not lost.is_empty():
		victim.health.amputate(lost, point - direction * 0.5)
	hud.add_log("Disparo de prueba (%s) a %s en %s: %s → %s%s" % [definition.weapon_id, victim.entity_id, zone, before,
		_state_text(victim), "; arrancado: %s" % lost if not lost.is_empty() else ""])
	return victim.entity_id


## El soldado al que pertenece `node` (su cuerpo o un hueso de su ragdoll), o null.
static func _soldier_of(node: Node) -> Soldier:
	while node != null:
		if node is Soldier:
			return node as Soldier
		node = node.get_parent()
	return null


## Soldados del laboratorio, en orden de aparición: [{faction_id, position, facing?}].
func _spawn_plan() -> Array[Dictionary]:
	return []


## Área del mapa en el plano (x, z) para el minimapa (D122): por defecto, los límites de la cámara.
func map_rect() -> Rect2:
	var half := tactical_camera.bounds_half_extent
	return Rect2(-half, -half, 2.0 * half, 2.0 * half)


func _ready_text() -> String:
	return "Laboratorio listo: %d soldados del Bando %s." % [player_units.size(), FACTION_ID]


## Hornea el navmesh desde los colisionadores de la capa `world` hijos de la región y espera
## a que el mapa responda con ese navmesh. En 4.7 la región se construye en un hilo aparte:
## un cambio de iteración del mapa no garantiza que ya incluya el navmesh nuevo (durante
## unos frames las consultas devuelven el origen). Por eso se comprueba con una consulta real.
## JUG-111 (D304): error de altura máximo del detalle del navmesh (1 m: el de Godot). MapLab lo baja: con
## 1 m, junto a la rampa de una brecha el navmesh quedaba 0,7 m sobre el suelo y el agente no daba por
## alcanzado su primer punto (path_desired_distance 0,6 medido en 3D). En los laboratorios de casas se
## deja el de Godot: sus pruebas de escaleras están ajustadas con él.
var navigation_detail_max_error: float = 1.0


func _bake_navigation() -> void:
	var nav_mesh := NavigationMesh.new()
	nav_mesh.agent_radius = navigation_agent_radius
	nav_mesh.cell_size = navigation_cell_size
	nav_mesh.agent_height = AGENT_HEIGHT
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.geometry_collision_mask = WORLD_LAYER_MASK | MapObjectBuilder.OBSTACLE_LAYER
	# Polígonos más pequeños: A* recorre polígonos, no metros, y con polígonos de 12 m
	# elegía rodear una pared por el lado largo.
	nav_mesh.edge_max_length = NAVIGATION_EDGE_MAX_LENGTH
	nav_mesh.detail_sample_max_error = navigation_detail_max_error
	NavigationServer3D.map_set_cell_size(navigation_region.get_navigation_map(), nav_mesh.cell_size)
	navigation_region.navigation_mesh = nav_mesh
	navigation_region.bake_navigation_mesh(false)

	var map := navigation_region.get_navigation_map()
	var probe: Vector3 = _spawn_plan()[0]["position"]
	for frame in NAVIGATION_READY_TIMEOUT_FRAMES:
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(map) == 0:
			continue
		# El mapa es el del mundo y sobrevive al laboratorio anterior: hasta que solo tiene
		# esta región, la consulta puede responder con el navmesh viejo (D103).
		var regions := NavigationServer3D.map_get_regions(map)
		# JUG-174: más las regiones propias de la escena (campos minados).
		var expected := _navigation_region_rids()
		if regions.size() != expected.size() or not expected.all(func(rid: RID) -> bool: return regions.has(rid)):
			continue
		var snapped := NavigationServer3D.map_get_closest_point(map, probe)
		if GroundMath.flat_distance(snapped, probe) < navigation_probe_tolerance:
			return
	push_error("La navegación no respondió tras %d frames de física." % NAVIGATION_READY_TIMEOUT_FRAMES)


## JUG-174: regiones de navegación de esta escena en el mapa del mundo (la principal; MapLab suma las de
## los campos minados).
func _navigation_region_rids() -> Array[RID]:
	return [navigation_region.get_rid()]


## Navmesh de pareja (D103): la misma geometría horneada con PAIR_AGENT_RADIUS en un mapa
## propio. Por él va quien arrastra a un herido: una puerta por la que cabe un soldado puede
## no dejar pasar a los dos. Se hornea en el hilo principal (síncrono) y se espera, como el
## principal, a que el mapa responda. No usar `map_set_use_async_iterations(pair_map,
## false)`: en 4.7.2 deja sin navegación al siguiente laboratorio que se abre en la misma
## sesión (lo encontraron las pruebas de RTS-012).
func _bake_pair_navigation() -> void:
	var nav_mesh := NavigationMesh.new()
	nav_mesh.agent_radius = PAIR_AGENT_RADIUS
	nav_mesh.agent_height = AGENT_HEIGHT
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.geometry_collision_mask = WORLD_LAYER_MASK | MapObjectBuilder.OBSTACLE_LAYER
	nav_mesh.edge_max_length = NAVIGATION_EDGE_MAX_LENGTH
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nav_mesh, source, navigation_region)
	NavigationServer3D.bake_from_source_geometry_data(nav_mesh, source)
	pair_map = NavigationServer3D.map_create()
	NavigationServer3D.map_set_active(pair_map, true)
	_pair_region = NavigationServer3D.region_create()
	NavigationServer3D.region_set_map(_pair_region, pair_map)
	NavigationServer3D.region_set_navigation_mesh(_pair_region, nav_mesh)
	var probe: Vector3 = _spawn_plan()[0]["position"]
	for frame in NAVIGATION_READY_TIMEOUT_FRAMES:
		await get_tree().physics_frame
		if NavigationServer3D.map_get_iteration_id(pair_map) == 0:
			continue
		# El dueño del punto más cercano, no la distancia: el navmesh de pareja puede quedar
		# lejos de un soldado que aparece pegado a una pared.
		if NavigationServer3D.map_get_closest_point_owner(pair_map, probe) == _pair_region:
			return
	push_error("La navegación de pareja no respondió tras %d frames de física." % NAVIGATION_READY_TIMEOUT_FRAMES)


func _exit_tree() -> void:
	if _pair_region.is_valid():
		NavigationServer3D.free_rid(_pair_region)
	if pair_map.is_valid():
		NavigationServer3D.free_rid(pair_map)


## Cambia la semilla de la batalla en curso: dispersión de cada soldado y escalonado de la
## percepción. Las pruebas y medidas lo llaman al abrir, antes de que nadie dispare.
func reseed(new_seed: int) -> void:
	battle_seed = new_seed
	for unit in units:
		unit.fire_control.reseed(_combat_seed(unit))
	perception.restagger(new_seed)
	postures.reseed(new_seed)
	hearing.reseed(new_seed)
	explosions.reseed(new_seed)
	indirect_fire.reseed(new_seed + 13)
	gas.reseed(new_seed + 7)
	signals.reseed(new_seed)
	peek.reseed(new_seed)
	help_calls.reseed(new_seed)


func _combat_seed(soldier: Soldier) -> int:
	return hash("%s:%d" % [soldier.entity_id, battle_seed])


func _spawn_soldiers() -> void:
	for entry in _spawn_plan():
		_create_soldier(entry["faction_id"], entry["position"], entry.get("facing", Vector3.FORWARD))


## Añade un soldado durante la batalla, en el punto del navmesh más cercano a `position`.
## Devuelve null (y lo dice en el registro) si ese punto está a más de
## NAVIGATION_PROBE_TOLERANCE: dentro de una pared o fuera del mapa (D083).
func spawn_soldier(faction_id: String, position: Vector3, facing: Vector3 = Vector3.FORWARD,
		invulnerable: bool = false) -> Soldier:
	var snapped := NavigationServer3D.map_get_closest_point(navigation_region.get_navigation_map(), position)
	if not is_ready_for_commands or GroundMath.flat_distance(snapped, position) > NAVIGATION_PROBE_TOLERANCE:
		hud.add_log("No se puede añadir un soldado ahí: el punto no es transitable")
		return null
	# En el punto pedido, que está en el suelo: el navmesh queda unos centímetros por encima.
	var soldier := _create_soldier(faction_id, position, facing)
	soldier.health.invulnerable = invulnerable
	_refresh_presentation()
	hud.add_log("%s añadido (Bando %s)" % [soldier.entity_id, faction_id])
	if invulnerable:
		hud.add_log("%s de prueba: vida infinita; IA y supresión activas" % soldier.entity_id)
	return soldier


## Hiere a `soldier` según `kind` con un impacto de bala, por DamageService y HealthComponent
## como cualquier otro daño (D108). Devuelve si se aplicó.
func wound_soldier(soldier: Soldier, kind: Casualty) -> bool:
	if not CASUALTY_DAMAGE.has(kind):
		return false
	var entry: Array = CASUALTY_DAMAGE[kind]
	var event := damage.new_event("herramientas", soldier.entity_id, soldier.get_center(), "bullet", entry[1], clock.tick)
	event.hit_zone = entry[0]
	return damage.apply(event)


## El jugador pasa a seleccionar y mandar a `faction_id`; la selección se vacía.
func set_controlled_faction(faction_id: String) -> void:
	controlled_faction_id = faction_id
	selection.clear_selection()
	_refresh_presentation()
	hud.add_log("Ahora mandas al Bando %s" % faction_id)


## La selección, las órdenes y la depuración guardan copias de las listas de soldados.
func _refresh_presentation() -> void:
	sight_debug.setup(units, selection, registry)
	cover_debug.setup(cover, registry, units)
	decision_debug.setup(units, autonomous_cover, clock)
	threat_map_view.setup(units, threat_map)
	selection.setup(tactical_camera.camera, faction_units(), squads)
	command_input.setup(tactical_camera.camera, selection, dispatcher, markers_root, controlled_faction_id, enemy_units(), faction_units())


## Todos los del bando que manda el jugador, también los caídos (RCP desde CommandInput).
func faction_units() -> Array[Soldier]:
	var found: Array[Soldier] = []
	for unit in units:
		if unit.faction_id == controlled_faction_id:
			found.append(unit)
	return found


func enemy_units() -> Array[Soldier]:
	var found: Array[Soldier] = []
	for unit in units:
		if unit.faction_id != controlled_faction_id:
			found.append(unit)
	return found


## `roster`: false para la tripulación de un vehículo (JUG-258): está en `units` (servicios, selección al bajar) pero no
## en `player_units`/`hostile_units`, que son la infantería de la partida.
func _create_soldier(faction_id: String, position: Vector3, facing: Vector3, roster: bool = true) -> Soldier:
	var soldier: Soldier = SOLDIER_SCENE.instantiate()
	soldier.faction_id = faction_id
	soldier.entity_id = registry.register(soldier, ID_PREFIX_BY_FACTION[soldier.faction_id])
	soldier.name = soldier.entity_id
	identities.identify(soldier, battle_seed)
	soldier.position = position
	units_root.add_child(soldier)
	# Una regla común de combate, tanto en campo principal como en ensayos.
	soldier.weapon.clearance_enabled = true
	soldier.face(facing)
	perception.register(soldier)
	hearing.register(soldier)
	defender_retreat.register(soldier)
	give_way.register(soldier)
	morale.register(soldier)
	signals.register(soldier)
	cover.watch_unit(soldier)
	autonomous_cover.register(soldier)
	contact_search.register(soldier)
	care.register(soldier)
	self_aid.register(soldier)
	buddy_aid.register(soldier)
	help_calls.register(soldier)
	help_view.register(soldier)
	# D175: la guardia de cobertura pertenece a simulación, aun sin presentación.
	soldier.weapon.cover = cover
	squads.assign(soldier)
	squad.register(soldier)
	peek.watch_unit(soldier)
	# Con la misma semilla de batalla, la dispersión de cada soldado se repite entre ejecuciones.
	soldier.setup_combat(clock, damage, _combat_seed(soldier))
	suppression.register(soldier)
	explosions.register(soldier)
	# JUG-194 (S-2): el sonido del jugador escucha los disparos (solo presentación).
	player_sound.register(soldier)
	soldier.shot_fired.connect(_on_shot_fired.bind(soldier))
	soldier.went_down.connect(_on_soldier_down.bind(soldier))
	soldier.died.connect(_on_soldier_died)
	soldier.died.connect(func(entity_id: String, _cause: String) -> void: squads.remove(entity_id))
	# Después del registro de la baja: el resumen del avance va detrás de la línea [DMG].
	bounds.watch_unit(soldier)
	dispatcher.watch_unit(soldier)
	units.append(soldier)
	if not roster:
		return soldier
	if soldier.faction_id == FACTION_ID:
		player_units.append(soldier)
	else:
		hostile_units.append(soldier)
	return soldier


## Registro de cada señal con sus receptores y los motivos de rechazo (doc 09: depuración).
func _log_signal(tactical_signal: TacticalSignal, receivers: Array[String], rejections: Dictionary) -> void:
	var parts := PackedStringArray()
	for receiver_id in receivers:
		parts.append("%s recibe" % receiver_id)
	for rejected_id: String in rejections:
		parts.append("%s %s" % [rejected_id, rejections[rejected_id]])
	hud.add_log("[SIG] %s señala enemigo: %s" % [tactical_signal.emitter_id, "; ".join(parts) if not parts.is_empty() else "nadie lo ve"])


## Fuera de combate, con el motivo de la clasificación (D100). Sale de la selección.
## La trazadora y el fogonazo salen de la boca del fusil que se ve (D112); el impacto ya lo
## resolvió la línea de tiro de la simulación, que termina en `to`.
func _on_shot_fired(from: Vector3, to: Vector3, soldier: Soldier) -> void:
	var muzzle := soldier.visual_muzzle_point()
	TracerEffect.spawn(markers_root, muzzle if muzzle.is_finite() else from, to)


func _on_soldier_down(entity_id: String, killer_id: String, soldier: Soldier) -> void:
	selection.deselect_unit(soldier)
	# Una explosión sin causante (F6, RTS-025) no tiene ID.
	var cause := killer_id if not killer_id.is_empty() else "una explosión"
	hud.add_log("[DMG] %s abatido por %s (%s)" % [entity_id, cause, soldier.health.last_reason])


func _on_soldier_died(entity_id: String, cause: String) -> void:
	hud.add_log("[DMG] %s muere: %s" % [entity_id, cause])


## JUG-335: altura del suelo bajo un punto, para la bruma. Los laboratorios son planos; MapLab usa su terreno.
func _shafts_ground(_point: Vector3) -> float:
	return 0.0
