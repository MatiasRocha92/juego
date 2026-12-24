class_name CombatSoak
extends RefCounted

## Prueba de resistencia del combate (M2-8). Encadena rondas en el laboratorio de combate
## con fuego autónomo de los dos bandos y órdenes de movimiento aleatorias (con semilla)
## para que se encuentren. Cada ronda acaba cuando cae un bando o pasa ROUND_SECONDS; se
## cierra el laboratorio y se abre otro. En cada frame se comprueban invariantes:
## - ningún disparo sale con el objetivo tapado por el escenario;
## - ningún ATTACK autónomo apunta a un enemigo que el soldado no ve;
## - ningún DamageEvent se aplica dos veces y la salud se queda en [0, máximo];
## - abatido ⇔ salud 0, y un abatido no tiene orden en curso;
## - ninguna cobertura reservada por un abatido y nadie con dos reservas;
## - supresión en [0, 1] y con el nivel que le toca fuera de la franja entre umbrales;
## - ningún ATTACK autónomo de un soldado en alto el fuego;
## - nadie asomado sin su reserva;
## - cada unidad aceptada en una orden de ocupar línea sale con su puesto reservado, y dos
##   unidades nunca reciben el mismo;
## - ningún disparo de supresión con la zona tapada lejos ni fuera de su cono de dispersión.
## Las órdenes aleatorias incluyen cambios de postura de fuego. Con el laboratorio de
## cobertura (M3) se prueban además la cobertura autónoma, el asomo y órdenes de ocupar
## la línea de cobertura junto a un puesto al azar (M3-22) y de fuego de supresión a lo que
## recuerda el tirador o a un punto al azar (M3-27). Con el laboratorio de saltos, también
## órdenes de avance por saltos hacia un puesto al azar (M3-32), con dos invariantes más:
## - el elemento que cubre en un avance nunca se mueve;
## - nadie en un avance recibe órdenes de moverse de la IA de cobertura o del asomo.
## RCP y tratamiento (D101, D102), en todos: estabilizado solo desde abatido o crítico; una RCP
## en curso siempre sobre un crítico y un tratamiento sobre un abatido, con su reserva y un
## rescatista capaz a su lado; nadie atiende estando abatido; cada botiquín cuadra (cargas +
## gastadas = las de inicio). Las órdenes aleatorias incluyen a veces atender a un caído.
## Los errores del motor los cuenta quien llama (ErrorCatcher).

const LAB_COMBAT_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_combat.tscn")
const LAB_COVER_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_cover.tscn")
const LAB_BOUNDS_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_bounds.tscn")
const LAB_FIELD_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const ROUND_SECONDS: float = 90.0
const ORDER_INTERVAL_TICKS: int = 60 * 4
const ARENA_HALF_EXTENT: float = 28.0
const SOAK_ISSUER_ID: String = "soak"
const MAX_VIOLATIONS_KEPT: int = 10
## Probabilidad, en cada tanda de órdenes aleatorias, de cambiar la postura de fuego de un
## soldado de cada bando.
const STANCE_ORDER_CHANCE: float = 0.3
## Probabilidad de que la tanda de un bando sea, en vez de MOVE, una orden de ocupar línea
## para varios de sus soldados (solo con coberturas).
const LINE_ORDER_CHANCE: float = 0.3
## Desvío máximo del punto de la orden de línea respecto al puesto elegido.
const LINE_ORDER_SPREAD: float = 4.0
## Probabilidad, en cada tanda de un bando con coberturas, de una orden de supresión.
const SUPPRESS_ORDER_CHANCE: float = 0.3
const SUPPRESS_ORDER_SECONDS: float = 4.0
## Margen sobre el cono de dispersión al comprobar la dirección de un disparo.
const SPREAD_TOLERANCE_DEGREES: float = 0.05
## Probabilidad de que la tanda de un bando sea un avance por saltos (solo en el
## laboratorio de saltos, D076).
const ADVANCE_ORDER_CHANCE: float = 0.3
## Probabilidad, en cada tanda de un bando, de cambiar la postura de un soldado (RTS-006).
const POSTURE_CHANCE: float = 0.3
## Campo de pruebas: probabilidad de añadir un soldado en cada tanda, y tope por ronda.
const SPAWN_CHANCE: float = 0.25
const MAX_SPAWNS_PER_ROUND: int = 4
## Probabilidad, en cada tanda de un bando con algún crítico, de mandar a uno a reanimarlo.
const CPR_ORDER_CHANCE: float = 0.5
## Distancia máxima rescatista–víctima durante la RCP: la de contacto y un margen por la
## evitación, que puede empujar al que está quieto.
const CPR_MAX_DISTANCE: float = CasualtyCare.CONTACT_DISTANCE + 0.5
const DRAG_MAX_DISTANCE: float = DragRelation.DRAG_DISTANCE + DragRelation.MAX_SLACK + 0.1
const DRAG_OVERLAP_RADIUS: float = 0.25

var rounds: int = 0
var ticks: int = 0
var shots: int = 0
var deaths: int = 0
var wins: Dictionary = {"A": 0, "B": 0, "ninguno": 0}
var orders: int = 0
var line_orders: int = 0
## Unidades aceptadas en órdenes de línea (cada una con su puesto).
var line_posts: int = 0
var suppress_orders: int = 0
var suppress_shots: int = 0
var advance_orders: int = 0
## Unidades aceptadas en avances y saltos dados.
var advance_members: int = 0
var bounds: int = 0
var spawn_attempts: int = 0
var spawned: int = 0
var posture_requests: int = 0
## JUG-007: opcional para conservar la secuencia de la base sin --dives.
var include_dives: bool = false
var dives: int = 0
var peeks: int = 0
var heard_zones: int = 0
var signals_emitted: int = 0
var signals_received: int = 0
var search_steps: int = 0
var cpr_orders: int = 0
var cpr_started: int = 0
var stabilized: int = 0
var treatments: int = 0
var drags: int = 0
var treated: int = 0
var cover_fire: int = 0
var sheltered: int = 0
## entity_id → posición del frame anterior de los que no pueden actuar (D103).
var _last_body_position: Dictionary = {}
## Arrastrados en la comprobación anterior: el tick en que se suelta, el paso ya lo movió.
var _dragged_before: Dictionary = {}
## JUG-065 (D249): quien saltaba en la comprobación anterior (el salto termina aunque lo abatan).
var _vaulting_before: Dictionary = {}
## entity_id → estado de salud del frame anterior (invariantes de D100).
var _last_health: Dictionary = {}
var pinned_events: int = 0
var violations: Array[String] = []
var violation_count: int = 0

var _tree: SceneTree
var _rng := RandomNumberGenerator.new()
var _scene: PackedScene
var _harness: LabHarness
var _lab: Lab
var _applied_event_ids: Dictionary = {}
var _spawned_this_round: int = 0


## `scene`: laboratorio de combate (por defecto) o de cobertura.
func _init(tree: SceneTree, rng_seed: int, scene: PackedScene = LAB_COMBAT_SCENE) -> void:
	_tree = tree
	_rng.seed = rng_seed
	_scene = scene


func run(minutes: float) -> void:
	_harness = LabHarness.new(_tree, _scene)
	var target_ticks := int(minutes * 60.0 * SimulationClock.TICKS_PER_SECOND)
	while ticks < target_ticks:
		await _run_round(target_ticks - ticks)
	await _harness.dispose()


func summary() -> String:
	return "%d rondas, %.1f min simulados, %d disparos, %d bajas, %d órdenes aleatorias (%d de línea, %d puestos asignados, %d de supresión con %d disparos, %d de avance con %d unidades y %d saltos), %d asomos, %d inmovilizaciones, %d posturas pedidas, %d zonas oídas, %d señales (%d recibidas), %d pasos de avance cauteloso, %d RCP y %d tratamientos (%d órdenes, %d estabilizados, %d levantados, %d arrastres, %d coberturas, %d a cubierto sin botiquín), %d soldados añadidos de %d intentos, victorias %s, %d violaciones" % [
		rounds, ticks / 3600.0, shots, deaths, orders, line_orders, line_posts, suppress_orders, suppress_shots,
		advance_orders, advance_members, bounds, peeks, pinned_events, posture_requests, heard_zones, signals_emitted, signals_received, search_steps, cpr_started, treatments, cpr_orders, stabilized, treated, drags, cover_fire, sheltered, spawned, spawn_attempts, wins, violation_count]


func _run_round(max_ticks: int) -> void:
	_lab = await _harness.open()
	_last_health.clear()
	_last_body_position.clear()
	_dragged_before.clear()
	_vaulting_before.clear()
	# Una batalla distinta por ronda (D086), repetible con la semilla de la prueba.
	_lab.reseed(_rng.randi())
	rounds += 1
	_applied_event_ids.clear()
	_spawned_this_round = 0
	_watch(_lab)
	var round_ticks := mini(int(ROUND_SECONDS * SimulationClock.TICKS_PER_SECOND), max_ticks)
	var frame := 0
	while frame < round_ticks and _alive_count("A") > 0 and _alive_count("B") > 0:
		await _tree.physics_frame
		frame += 1
		# Antes de las órdenes: una orden nueva se nota en el estado al frame siguiente.
		_check_state()
		if include_dives and frame % 30 == 0:
			_random_dive()
		if frame % ORDER_INTERVAL_TICKS == 0:
			_random_orders()
			_random_spawn()
	ticks += frame
	peeks += _lab.peek.started_count
	heard_zones += _lab.hearing.heard_count
	signals_emitted += _lab.signals.emitted_count
	signals_received += _lab.signals.received_count
	search_steps += _lab.contact_search.step_count
	cpr_started += _lab.care.cpr_started_count
	stabilized += _lab.care.stabilized_count
	treatments += _lab.care.treatment_started_count
	drags += _lab.care.drag_count
	treated += _lab.care.treated_count
	cover_fire += _lab.care.cover_fire_count
	sheltered += _lab.care.sheltered_count
	bounds += _lab.bounds.bound_count
	if _alive_count("A") == 0:
		wins["B"] += 1
	elif _alive_count("B") == 0:
		wins["A"] += 1
	else:
		wins["ninguno"] += 1
	await _harness.close_lab()


func _random_dive() -> void:
	for unit in _lab.units:
		if unit.posture.dive_blocker().is_empty() and _rng.randf() < 0.2:
			var result := _lab.dispatcher.submit(_lab.dispatcher.create_command(Command.Kind.DIVE,
				SOAK_ISSUER_ID, unit.faction_id, [unit.entity_id] as Array[String]))
			dives += result.accepted_actor_ids.size()
			return


func _watch(lab: Lab) -> void:
	for unit in lab.units:
		_watch_unit(unit)
	lab.suppression.level_changed.connect(func(_soldier: Soldier, level: SuppressionState.Level) -> void:
		pinned_events += 1 if level == SuppressionState.Level.PINNED else 0)
	lab.damage.damage_applied.connect(func(event: DamageEvent) -> void:
		if _applied_event_ids.has(event.event_id):
			_violation("evento %s aplicado dos veces" % event.event_id)
		_applied_event_ids[event.event_id] = true)
	lab.dispatcher.command_resolved.connect(_check_line_order)
	lab.dispatcher.command_resolved.connect(func(result: CommandResult) -> void:
		if result.issuer_id != Command.AUTONOMOUS_ISSUER_ID or result.kind == "ATTACK":
			return
		for actor_id in result.accepted_actor_ids:
			if lab.bounds.is_advancing(actor_id):
				_violation("%s autónomo a %s, que está en un avance" % [result.kind, actor_id]))
	lab.dispatcher.command_resolved.connect(func(result: CommandResult) -> void:
		if result.issuer_id != Command.AUTONOMOUS_ISSUER_ID or result.kind != "ATTACK":
			return
		for actor_id in result.accepted_actor_ids:
			var actor := lab.registry.get_entity(actor_id) as Soldier
			var record := actor.memory.get_record(result.target_entity_id)
			if record == null or not record.is_visible:
				_violation("ATTACK autónomo de %s a %s sin verlo" % [actor_id, result.target_entity_id])
			if actor.fire_stance == Soldier.FireStance.HOLD_FIRE:
				_violation("ATTACK autónomo de %s en alto el fuego" % actor_id))


func _watch_unit(unit: Soldier) -> void:
	unit.shot_fired.connect(func(from: Vector3, to: Vector3) -> void:
		shots += 1
		if unit.weapon.clearance_enabled and not unit.weapon.is_aim_ready():
			_violation("%s dispara sin espacio/encare del cañón" % unit.entity_id)
		var target := unit.fire_control.target
		# Si este disparo acaba de abatirlo, llegó a él: tendido, su punto de mira ya es otro.
		if target != null and target.is_capable() and unit.fire_control.line_blocker(target) == LineOfFire.Blocker.WORLD:
			_violation("disparo de %s a %s tapado por el escenario" % [unit.entity_id, target.entity_id])
		if unit.posture.is_transitioning():
			_violation("disparo de %s mientras cambia de postura" % unit.entity_id)
		if unit.fire_control.is_suppressing:
			_check_suppress_shot(unit, from, to))
	unit.went_down.connect(func(_id: String, _killer: String) -> void: deaths += 1)


## Campo de pruebas (M3-41): a veces se añade un soldado a un bando en un punto al azar,
## como con el botón. Los puntos dentro de una pared se rechazan.
func _random_spawn() -> void:
	if not (_lab is LabField) or _spawned_this_round >= MAX_SPAWNS_PER_ROUND or _rng.randf() >= SPAWN_CHANCE:
		return
	var faction_id: String = "A" if _rng.randf() < 0.5 else "B"
	var point := Vector3(_rng.randf_range(-ARENA_HALF_EXTENT, ARENA_HALF_EXTENT), 0.0,
		_rng.randf_range(-ARENA_HALF_EXTENT, ARENA_HALF_EXTENT))
	var soldier := _lab.spawn_soldier(faction_id, point, LabField.facing_of(faction_id))
	spawn_attempts += 1
	if soldier == null:
		return
	_spawned_this_round += 1
	spawned += 1
	_watch_unit(soldier)


func _check_suppress_shot(unit: Soldier, from: Vector3, to: Vector3) -> void:
	suppress_shots += 1
	var fire := unit.fire_control
	if fire.zone_blocker(fire.suppress_point) == LineOfFire.Blocker.WORLD:
		_violation("disparo de supresión de %s con la zona tapada lejos" % unit.entity_id)
	var angle := rad_to_deg((to - from).angle_to(fire.suppress_point - from))
	if angle > fire.spread_degrees() + SPREAD_TOLERANCE_DEGREES:
		_violation("disparo de supresión de %s a %.2f° de la zona (cono %.2f°)" % [unit.entity_id, angle, fire.spread_degrees()])


func _check_line_order(result: CommandResult) -> void:
	if result.kind != "OCCUPY_COVER_LINE":
		return
	var posts: Dictionary = {}
	for actor_id in result.accepted_actor_ids:
		var held := _lab.cover.held_by(actor_id)
		if held == null:
			_violation("%s aceptado en %s sin puesto reservado" % [actor_id, result.command_id])
		elif posts.has(held.candidate_id):
			_violation("%s: %s asignado a %s y %s" % [result.command_id, held.candidate_id, posts[held.candidate_id], actor_id])
		else:
			posts[held.candidate_id] = actor_id
	line_posts += result.accepted_actor_ids.size()


## Cada pocos segundos, uno o dos soldados vivos de cada bando reciben un MOVE a un punto
## al azar. Los destinos imposibles se rechazan, como con el jugador. Con coberturas, a
## veces la tanda es una orden de ocupar línea para varios a la vez.
func _random_orders() -> void:
	for faction_id: String in ["A", "B"]:
		var alive: Array[Soldier] = []
		for unit in _lab.units:
			if unit.faction_id == faction_id and unit.is_capable():
				alive.append(unit)
		if alive.is_empty():
			continue
		# D125: un sitio de cada cara del mapa (solo sirven de destino de las órdenes).
		var candidates := _lab.cover.candidates_near(Vector3.ZERO, ARENA_HALF_EXTENT * 2.0, Vector3.INF, 1)
		if (_lab is LabBounds or _lab is LabField) and alive.size() >= BoundingAdvance.MIN_MEMBERS and _rng.randf() < ADVANCE_ORDER_CHANCE:
			_random_advance_order(faction_id, alive, candidates)
			continue
		if not candidates.is_empty() and _rng.randf() < LINE_ORDER_CHANCE:
			_random_line_order(faction_id, alive, candidates)
			continue
		for i in _rng.randi_range(1, mini(2, alive.size())):
			var unit: Soldier = alive[_rng.randi_range(0, alive.size() - 1)]
			var destination := Vector3(_rng.randf_range(-ARENA_HALF_EXTENT, ARENA_HALF_EXTENT), 0.0,
				_rng.randf_range(-ARENA_HALF_EXTENT, ARENA_HALF_EXTENT))
			var actor_ids: Array[String] = [unit.entity_id]
			_lab.dispatcher.submit(_lab.dispatcher.create_command(Command.Kind.MOVE, SOAK_ISSUER_ID,
				faction_id, actor_ids, destination))
			orders += 1
		if _rng.randf() < STANCE_ORDER_CHANCE:
			var unit: Soldier = alive[_rng.randi_range(0, alive.size() - 1)]
			var actor_ids: Array[String] = [unit.entity_id]
			var command := _lab.dispatcher.create_command(Command.Kind.SET_FIRE_STANCE, SOAK_ISSUER_ID,
				faction_id, actor_ids)
			var hold := unit.fire_stance == Soldier.FireStance.FIRE_AT_WILL
			command.parameters = {Command.STANCE_PARAMETER:
				Soldier.FireStance.HOLD_FIRE if hold else Soldier.FireStance.FIRE_AT_WILL}
			_lab.dispatcher.submit(command)
			orders += 1
		if _rng.randf() < POSTURE_CHANCE:
			var unit: Soldier = alive[_rng.randi_range(0, alive.size() - 1)]
			unit.posture.request(Posture.Stance.STANDING if unit.posture.target_stance == Posture.Stance.CROUCHED
				else Posture.Stance.CROUCHED)
			posture_requests += 1
		if not candidates.is_empty() and _rng.randf() < SUPPRESS_ORDER_CHANCE:
			_random_suppress_order(faction_id, alive)
		_random_cpr_order(faction_id, alive)


## Si el bando tiene algún abatido o crítico, a veces manda a un soldado al azar a atenderlo
## (RCP o tratamiento; muchas se rechazarán: lejos, ya atendido o con el intento gastado).
func _random_cpr_order(faction_id: String, alive: Array[Soldier]) -> void:
	var critical: Array[Soldier] = []
	for unit in _lab.units:
		if unit.faction_id == faction_id and unit.health.state in [HealthComponent.State.DOWNED, HealthComponent.State.CRITICAL]:
			critical.append(unit)
	if critical.is_empty() or _rng.randf() >= CPR_ORDER_CHANCE:
		return
	var victim: Soldier = critical[_rng.randi_range(0, critical.size() - 1)]
	var unit: Soldier = alive[_rng.randi_range(0, alive.size() - 1)]
	var actor_ids: Array[String] = [unit.entity_id]
	var kind := Command.Kind.CPR if CasualtyCare.kind_for(victim) == CasualtyCare.Kind.CPR else Command.Kind.TREAT
	_lab.dispatcher.submit(_lab.dispatcher.create_command(kind, SOAK_ISSUER_ID, faction_id,
		actor_ids, victim.global_position, victim.entity_id))
	orders += 1
	cpr_orders += 1


## Un soldado suprime la última posición de la amenaza que mejor recuerda o, si no recuerda
## ninguna, un punto al azar (muchas se rechazarán: fuera de alcance o sin línea).
func _random_suppress_order(faction_id: String, alive: Array[Soldier]) -> void:
	var unit: Soldier = alive[_rng.randi_range(0, alive.size() - 1)]
	var threats := unit.memory.strongest(1)
	var point := threats[0].last_position if not threats.is_empty() else Vector3(
		_rng.randf_range(-ARENA_HALF_EXTENT, ARENA_HALF_EXTENT), 0.0,
		_rng.randf_range(-ARENA_HALF_EXTENT, ARENA_HALF_EXTENT))
	var actor_ids: Array[String] = [unit.entity_id]
	var command := _lab.dispatcher.create_command(Command.Kind.SUPPRESS, SOAK_ISSUER_ID, faction_id, actor_ids, point)
	command.parameters = {Command.SECONDS_PARAMETER: SUPPRESS_ORDER_SECONDS}
	_lab.dispatcher.submit(command)
	orders += 1
	suppress_orders += 1


func _random_line_order(faction_id: String, alive: Array[Soldier], candidates: Array[CoverCandidate]) -> void:
	# Con la semilla de la prueba, no con shuffle(), que usa el generador global.
	var left := alive.duplicate()
	var actor_ids: Array[String] = []
	for i in _rng.randi_range(mini(2, alive.size()), alive.size()):
		var unit: Soldier = left.pop_at(_rng.randi_range(0, left.size() - 1))
		actor_ids.append(unit.entity_id)
	var post: CoverCandidate = candidates[_rng.randi_range(0, candidates.size() - 1)]
	var center := post.position + Vector3(_rng.randf_range(-LINE_ORDER_SPREAD, LINE_ORDER_SPREAD), 0.0,
		_rng.randf_range(-LINE_ORDER_SPREAD, LINE_ORDER_SPREAD))
	_lab.dispatcher.submit(_lab.dispatcher.create_command(Command.Kind.OCCUPY_COVER_LINE, SOAK_ISSUER_ID,
		faction_id, actor_ids, center))
	orders += 1
	line_orders += 1


## Avance por saltos de dos o más soldados hacia un puesto al azar (muchos se rechazarán:
## sin coberturas hacia él a distancia de un salto).
func _random_advance_order(faction_id: String, alive: Array[Soldier], candidates: Array[CoverCandidate]) -> void:
	var left := alive.duplicate()
	var actor_ids: Array[String] = []
	for i in _rng.randi_range(BoundingAdvance.MIN_MEMBERS, alive.size()):
		var unit: Soldier = left.pop_at(_rng.randi_range(0, left.size() - 1))
		actor_ids.append(unit.entity_id)
	var post: CoverCandidate = candidates[_rng.randi_range(0, candidates.size() - 1)]
	var result := _lab.dispatcher.submit(_lab.dispatcher.create_command(Command.Kind.ADVANCE_BY_BOUNDS, SOAK_ISSUER_ID,
		faction_id, actor_ids, post.position))
	orders += 1
	advance_orders += 1
	advance_members += result.accepted_actor_ids.size()


func _check_state() -> void:
	var dragged: Dictionary = {}
	for drag in _lab.care.drags():
		dragged[drag.casualty_id] = drag
	for entity_id in _lab.bounds.covering_ids():
		var covering := _lab.registry.get_entity(entity_id) as Soldier
		if covering.locomotion.is_moving:
			_violation("%s se mueve mientras su elemento cubre" % entity_id)
	for unit in _lab.units:
		var health := unit.health
		if health.invulnerable and (health.current != health.max_health or health.state != HealthComponent.State.OPERATIONAL):
			_violation("%s de prueba perdió salud/capacidad" % unit.entity_id)
		if unit.posture.is_diving() and (not unit.is_capable() or unit.locomotion.is_moving
				or not unit.posture.is_ground_transition()):
			_violation("%s con descenso incompatible con salud, marcha o postura" % unit.entity_id)
		if health.current < 0.0 or health.current > health.max_health:
			_violation("%s con salud fuera de rango (%.1f)" % [unit.entity_id, health.current])
		if unit.is_capable() == (health.current <= 0.0):
			_violation("%s: abatido=%s con salud %.1f" % [unit.entity_id, not unit.is_capable(), health.current])
		if not unit.is_capable() and unit.has_active_order():
			_violation("%s abatido con una orden en curso" % unit.entity_id)
		var suppression := unit.suppression
		if suppression.value < 0.0 or suppression.value > 1.0:
			_violation("%s con supresión fuera de rango (%.2f)" % [unit.entity_id, suppression.value])
		if suppression.value >= SuppressionService.PINNED_ENTER and not suppression.is_pinned() \
				or suppression.value < SuppressionService.SUPPRESSED_EXIT and suppression.is_suppressed():
			_violation("%s con supresión %.2f y nivel %d" % [unit.entity_id, suppression.value, suppression.level])
		if unit.is_capable() and unit.locomotion.is_moving and not unit.locomotion.held and unit.posture.is_crouched():
			_violation("%s se mueve agachado" % unit.entity_id)
		if unit.is_capable() and _lab.peek.phase_of(unit.entity_id) == PeekController.Phase.AIMING \
				and _lab.cover.held_by(unit.entity_id) == null:
			_violation("%s asomado sin reserva" % unit.entity_id)
		# Salud (D100, D104): nadie vuelve a poder actuar salvo tratado (de abatido o estabilizado
		# a herido); muerto es terminal; abatido o crítico siempre con un plazo pendiente.
		var previous: int = _last_health.get(unit.entity_id, health.state)
		var revived := previous == HealthComponent.State.DEAD and health.state != HealthComponent.State.DEAD
		var treated_up := previous in [HealthComponent.State.DOWNED, HealthComponent.State.STABILIZED] \
				and health.state == HealthComponent.State.WOUNDED_MOBILE and health.last_reason.begins_with("tratado por")
		var recovered := previous in [HealthComponent.State.DOWNED, HealthComponent.State.CRITICAL, HealthComponent.State.STABILIZED] \
				and unit.is_capable() and not treated_up
		if revived or recovered:
			_violation("%s pasa de %d a %d" % [unit.entity_id, previous, health.state])
		if health.state in [HealthComponent.State.DOWNED, HealthComponent.State.CRITICAL] and health.seconds_left() < 0.0:
			_violation("%s %s sin plazo" % [unit.entity_id, health.describe()])
		# RCP (D101).
		if health.state == HealthComponent.State.STABILIZED and previous not in [HealthComponent.State.DOWNED, HealthComponent.State.CRITICAL, HealthComponent.State.STABILIZED]:
			_violation("%s estabilizado desde %d" % [unit.entity_id, previous])
		if health.is_cpr_active():
			var rescuer := _lab.registry.get_entity(health.cpr_rescuer_id) as Soldier
			if health.state != HealthComponent.State.CRITICAL or _lab.care.rescuer_of(unit.entity_id) != health.cpr_rescuer_id:
				_violation("%s en RCP sin estar crítico o sin reserva de %s" % [unit.entity_id, health.cpr_rescuer_id])
			elif rescuer == null or not rescuer.is_capable() \
					or GroundMath.flat_distance(rescuer.global_position, unit.global_position) > CPR_MAX_DISTANCE:
				_violation("%s en RCP con %s abatido o lejos" % [unit.entity_id, health.cpr_rescuer_id])
		if health.is_treatment_active():
			var helper := _lab.registry.get_entity(health.treatment_helper_id) as Soldier
			if health.state not in [HealthComponent.State.DOWNED, HealthComponent.State.STABILIZED] or _lab.care.rescuer_of(unit.entity_id) != health.treatment_helper_id:
				_violation("%s en tratamiento sin estar abatido o estabilizado o sin reserva de %s" % [unit.entity_id, health.treatment_helper_id])
			elif helper == null or not helper.is_capable() \
					or GroundMath.flat_distance(helper.global_position, unit.global_position) > CPR_MAX_DISTANCE:
				_violation("%s en tratamiento con %s abatido o lejos" % [unit.entity_id, health.treatment_helper_id])
				# Diagnóstico de una violación intermitente vista una vez (RTS-032, sin reproducir).
				if helper != null:
					print("[DIAG] tick %d %s: capaz %s, a %.2f m, se mueve %s, orden de «%s», avance «%s»" % [
						_lab.clock.tick, helper.entity_id, helper.is_capable(),
						GroundMath.flat_distance(helper.global_position, unit.global_position), helper.locomotion.is_moving,
						_lab.dispatcher.order_issuer(helper.entity_id), _lab.bounds.describe(helper.entity_id)])
		if unit.supplies.available() < 0 or unit.supplies.charges < 0 or unit.supplies.consumed.size() + unit.supplies.charges != MedicalSupplies.DEFAULT_CHARGES:
			_violation("%s con el botiquín incoherente (%d cargas, %d libres, %d gastadas)" % [unit.entity_id,
				unit.supplies.charges, unit.supplies.available(), unit.supplies.consumed.size()])
		if _lab.care.is_caring(unit.entity_id) and not unit.is_capable():
			_violation("%s atiende a un compañero estando abatido" % unit.entity_id)
		_check_body(unit, dragged)
		# Cobertura (D104): quien cubre lo hace con un rescate en curso y pudiendo actuar.
		if _lab.care.is_covering(unit.entity_id) and (not unit.is_capable() or not _lab.care.is_caring(_lab.care.rescuer_covered_by(unit.entity_id))):
			_violation("%s cubre a %s sin un rescate en curso o sin poder actuar" % [unit.entity_id, _lab.care.rescuer_covered_by(unit.entity_id)])
		_last_health[unit.entity_id] = health.state
		# El avance cauteloso (D099) nunca sigue con una orden del jugador ni muerto.
		if _lab.contact_search.is_stepping(unit.entity_id) and (not unit.is_capable() or _lab.dispatcher.has_player_order(unit.entity_id)):
			_violation("%s avanza con cautela con una orden del jugador o abatido" % unit.entity_id)
		# Una zona oída o señalada (D093, D094) nunca identifica ni sitúa exactamente a nadie.
		for record in unit.memory.records():
			if record.source == "vision":
				continue
			if not record.entity_id.is_empty() or record.is_visible:
				_violation("%s tiene una zona con entidad o visible" % unit.entity_id)
			# Al escribirla (este tick o el anterior): un enemigo puede pasar después por ese punto.
			if record.observed_tick < _lab.clock.tick - 1:
				continue
			for other in _lab.units:
				if other.faction_id != unit.faction_id and other.is_capable() \
						and GroundMath.flat_distance(other.global_position, record.last_position) < 0.01:
					_violation("%s tiene una zona justo sobre %s" % [unit.entity_id, other.entity_id])
	var holders: Dictionary = {}
	for candidate in _lab.cover.candidates():
		var holder_id := _lab.cover.holder_of(candidate.candidate_id)
		if holder_id.is_empty():
			continue
		var holder := _lab.registry.get_entity(holder_id) as Soldier
		if holder == null or not holder.is_capable():
			_violation("%s reservada por %s, que está abatido" % [candidate.candidate_id, holder_id])
		if holders.has(holder_id):
			_violation("%s tiene dos reservas: %s y %s" % [holder_id, holders[holder_id], candidate.candidate_id])
		holders[holder_id] = candidate.candidate_id
	_dragged_before = dragged


## Arrastre (D103): quien no puede actuar solo se mueve si lo arrastran; el arrastrado está
## abatido, junto a su rescatista y sin solaparse con el mundo.
func _check_body(unit: Soldier, dragged: Dictionary) -> void:
	if unit.is_capable():
		_last_body_position.erase(unit.entity_id)
		return
	var previous: Variant = _last_body_position.get(unit.entity_id)
	_last_body_position[unit.entity_id] = unit.global_position
	# Abatido a mitad de un salto (D249): el cuerpo acaba el salto y cae al otro lado.
	var vaulting := unit.locomotion.is_vaulting() or _vaulting_before.has(unit.entity_id)
	if unit.locomotion.is_vaulting():
		_vaulting_before[unit.entity_id] = true
	else:
		_vaulting_before.erase(unit.entity_id)
	if not dragged.has(unit.entity_id):
		if previous != null and not vaulting and not _dragged_before.has(unit.entity_id) and (previous as Vector3).distance_to(unit.global_position) > 0.001:
			_violation("%s (%s) se mueve %.3f m sin que lo arrastren" % [unit.entity_id, unit.health.describe(), (previous as Vector3).distance_to(unit.global_position)])
		return
	var drag: DragRelation = dragged[unit.entity_id]
	var rescuer := _lab.registry.get_entity(drag.rescuer_id) as Soldier
	if unit.health.state not in [HealthComponent.State.DOWNED, HealthComponent.State.STABILIZED] or rescuer == null or not rescuer.is_capable():
		_violation("%s arrastrado sin estar abatido o estabilizado o por %s, que no puede" % [unit.entity_id, drag.rescuer_id])
	elif GroundMath.flat_distance(rescuer.global_position, unit.global_position) > DRAG_MAX_DISTANCE:
		_violation("%s arrastrado a %.2f m de %s" % [unit.entity_id, GroundMath.flat_distance(rescuer.global_position, unit.global_position), drag.rescuer_id])
	var sphere := SphereShape3D.new()
	sphere.radius = DRAG_OVERLAP_RADIUS
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.transform = Transform3D(Basis.IDENTITY, unit.global_position + Vector3.UP * DragRelation.SWEEP_HEIGHT)
	query.collision_mask = 1
	if not _lab.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
		_violation("%s arrastrado dentro del escenario en %s" % [unit.entity_id, unit.global_position])


func _alive_count(faction_id: String) -> int:
	var alive := 0
	for unit in _lab.units:
		if unit.faction_id == faction_id and unit.is_capable():
			alive += 1
	return alive


func _violation(text: String) -> void:
	violation_count += 1
	if violations.size() < MAX_VIOLATIONS_KEPT:
		violations.append("ronda %d: %s" % [rounds, text])
