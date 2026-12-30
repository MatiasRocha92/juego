class_name CommandInput
extends Node

## Traduce la entrada del jugador en comandos: clic derecho sobre un enemigo = atacarlo,
## sobre un compañero crítico = RCP (D101) o abatido = tratarlo (D102), en otro punto = mover allí; Ctrl + clic derecho
## en el suelo = ocupar la línea de cobertura junto a ese punto, un puesto por soldado (sin
## teclas, también si el punto está junto a una cobertura, D124);
## Alt + clic derecho = fuego de
## supresión sobre ese punto (o sobre el enemigo señalado); en el suelo, los escuadrones con
## avance táctico (D126, botón del panel) avanzan por saltos hasta ese punto en vez de ir
## directo; doble clic derecho en el suelo = ir corriendo (D133); con Mayús, clic o doble clic =
## trote apuntando (D170, D211), también directo; Espacio = detener; H = alto el
## fuego, o fuego a discreción si toda la selección ya estaba en alto el fuego. El clic se
## resuelve en el siguiente frame de física, que es donde las consultas al espacio físico
## son seguras.
## JUG-217: con `vehicles` (VehicleForce), los vehículos seleccionados reciben los mismos gestos:
## clic derecho en el suelo = ir allí (varios en formación), Mayús + clic derecho = punto de paso,
## Alt + clic derecho (o clic sobre un enemigo) = disparar a ese punto (la convención del fuego sobre un
## punto de los soldados), Ctrl + clic derecho = ir allí, Espacio = detener; JUG-216: G = salva de humo,
## V = humo de motor; JUG-286: M = misil TOW (después, clic derecho sobre el blanco); JUG-225: B = bajar o subir la rampa trasera; JUG-298: X = evacuación médica. El doble clic no repite la
## orden. Con solo vehículos seleccionados no se manda nada a los soldados (ni el rechazo por selección
## vacía). Los soldados no montan todavía: sus órdenes siguen iguales.

const ISSUER_ID: String = "player"
const RAY_LENGTH: float = 2000.0
const WORLD_LAYER_MASK: int = 1
## Radio en pantalla alrededor de un cuerpo en el suelo que cuenta como clic sobre él: al
## menos esto, o lo que mide en pantalla LYING_PICK_RADIUS_M (de cerca, el cuerpo entero).
const LYING_PICK_RADIUS_PX: float = 24.0
const LYING_PICK_RADIUS_M: float = 1.1
## JUG-055: de pie, el cuerpo es más estrecho: un clic a su lado sigue siendo moverse.
const STANDING_PICK_RADIUS_M: float = 0.45
## Heridos a los que se puede mandar ayuda con un clic (D123: también el estabilizado).
const AID_STATES: Array[HealthComponent.State] = [HealthComponent.State.DOWNED,
	HealthComponent.State.CRITICAL, HealthComponent.State.STABILIZED]

var _camera: Camera3D
var _selection: SelectionController
var _dispatcher: CommandDispatcher
var _marker_root: Node3D
var _faction_id: String = ""
var _enemies: Array[Soldier] = []
var _allies: Array[Soldier] = []
var _pending_click: Variant = null
var _pending_line: bool = false
var _pending_suppress: bool = false
## D133: el clic pendiente es el segundo de un doble clic (D134: se da al pulsarlo).
var _pending_sprint: bool = false
## D170, D211: Mayús en el clic pendiente: trote apuntando ("" sin Mayús).
var _pending_gait: String = ""
var _double_pressed: bool = false
## JUG-217: el clic pendiente es el segundo de un doble clic, o lleva Mayús (para los vehículos).
var _pending_double: bool = false
var _pending_shift: bool = false
## JUG-217: vehículos que reciben las órdenes de la selección (null: solo soldados).
var vehicles: VehicleForce
## Si está, un clic derecho junto a una cobertura (sin teclas) es ocuparla (D124).
var squad_controller: SquadController
## Si está, decide qué soldados avanzan por saltos (escuadrones con avance táctico, D126).
var squads: SquadRoster
## JUG-302: atajos de infantería (G, C, F, X, B). Null: sin ellos.
var orders: InfantryOrders

## JUG-299: V con un vehículo elegido.
signal gunner_view_requested


func setup(camera: Camera3D, selection: SelectionController, dispatcher: CommandDispatcher,
		marker_root: Node3D, faction_id: String, enemies: Array[Soldier] = [], allies: Array[Soldier] = []) -> void:
	_camera = camera
	_selection = selection
	_dispatcher = dispatcher
	_marker_root = marker_root
	_faction_id = faction_id
	_enemies.assign(enemies)
	_allies.assign(allies)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			_double_pressed = event.double_click
			# D134: el doble clic da la carrera al pulsar, sin esperar a soltar.
			if _double_pressed and not event.ctrl_pressed and not event.alt_pressed:
				_pending_click = event.position
				# D170, D211: con Mayús el doble clic es el trote apuntando, no correr.
				_pending_gait = Command.GAIT_TACTICAL if event.shift_pressed else ""
				_pending_sprint = not event.shift_pressed
				_pending_line = false
				_pending_suppress = false
				_pending_double = true
				_pending_shift = event.shift_pressed
		elif _double_pressed and (_pending_sprint or not _pending_gait.is_empty()):
			_double_pressed = false
		else:
			_pending_click = event.position
			var plain: bool = not event.ctrl_pressed and not event.alt_pressed
			# JUG-082 (D269): Ctrl + Mayús, paso sigiloso (no se oyen los pasos).
			var stealth: bool = event.ctrl_pressed and event.shift_pressed and not event.alt_pressed
			_pending_sprint = _double_pressed and plain and not event.shift_pressed
			_pending_gait = Command.GAIT_STEALTH if stealth else ("" if not (plain and event.shift_pressed) \
				else Command.GAIT_TACTICAL)
			_double_pressed = false
			_pending_line = event.ctrl_pressed and not event.alt_pressed and not stealth
			_pending_suppress = event.alt_pressed and not event.ctrl_pressed
			_pending_double = false
			_pending_shift = event.shift_pressed
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		var picked := _selected_vehicles()
		if not picked.is_empty():
			vehicles.order_stop(picked)
		if picked.is_empty() or not _selection.selected_ids().is_empty():
			_issue(Command.Kind.STOP)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_G \
			and not _selected_vehicles().is_empty():
		# JUG-216: G = salva de granadas de humo de los vehículos seleccionados; con Mayús, el humo de motor.
		if event.shift_pressed:
			vehicles.order_engine_smoke(_selected_vehicles())
		else:
			vehicles.order_smoke(_selected_vehicles())
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_V \
			and not _selected_vehicles().is_empty():
		# JUG-299: V = la vista del artillero (la abre el HUD).
		gunner_view_requested.emit()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_B \
			and not _selected_vehicles().is_empty():
		# JUG-225: B = bajar o subir la rampa trasera (o abrir las puertas laterales) de los vehículos seleccionados.
		vehicles.order_ramp(_selected_vehicles())
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_P 			and not _selected_vehicles().is_empty():
		# JUG-226: P = evacuar los vehículos seleccionados (otra vez: cancelar).
		vehicles.order_evacuate(_selected_vehicles())
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M \
			and not _selected_vehicles().is_empty():
		# JUG-286: M = levantar el lanzador TOW y marcar el blanco con clic derecho (otra vez: cancelar).
		vehicles.toggle_missile_aim(_selected_vehicles())
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_U \
			and not _selected_vehicles().is_empty():
		# JUG-258: U = desembarcar los pasajeros (o embarcar a los que bajaron).
		vehicles.order_dismount(_selected_vehicles())
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_X \
			and not _selected_vehicles().is_empty():
		# JUG-298: X = evacuación médica (otra vez: cortarla).
		vehicles.order_medevac(_selected_vehicles())
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and _infantry_key(event):
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_Z:
		_issue(Command.Kind.DIVE)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_H:
		_toggle_fire_stance()
		get_viewport().set_input_as_handled()


## JUG-302: G granada (Mayús: de humo), C cubrirse, F apoyo, X atender al más urgente, B repliegue.
func _infantry_key(event: InputEventKey) -> bool:
	if orders == null or _selection.selected_ids().is_empty() or event.ctrl_pressed or event.alt_pressed:
		return false
	match event.keycode:
		KEY_G:
			orders.arm_grenade(GrenadeOrders.SMOKE if event.shift_pressed else GrenadeOrders.FRAG)
		KEY_C:
			orders.take_cover()
		KEY_F:
			orders.toggle_support()
		KEY_X:
			orders.heal_nearest()
		KEY_B:
			orders.retreat()
		_:
			return false
	return true


func _physics_process(_delta: float) -> void:
	if _pending_click == null:
		return
	var screen_pos: Vector2 = _pending_click
	_pending_click = null
	# JUG-217: los vehículos seleccionados; con solo vehículos, los soldados no reciben nada.
	var picked := _selected_vehicles()
	if not picked.is_empty() and vehicles.missile_aiming:
		_issue_missile(picked, screen_pos)
		return
	if not picked.is_empty():
		_issue_vehicles(picked, screen_pos)
		if _selection.selected_ids().is_empty():
			return
	if _pending_line:
		_issue_cover_line(screen_pos)
		return
	if _pending_suppress:
		_issue_suppress(screen_pos)
		return

	# JUG-258: soldados seleccionados y clic derecho sobre un vehículo propio: suben.
	if vehicles != null:
		var ride := VehicleForce.pick(_camera, vehicles.selectable(), screen_pos)
		if ride != null:
			vehicles.order_embark(ride, _selection.selected_units())
			OrderMarker.spawn(_marker_root, ride.global_position, true)
			return

	var enemy := SelectionController.pick_unit(_camera, _enemies, screen_pos)
	if enemy != null:
		var attack := _issue(Command.Kind.ATTACK, enemy.global_position, enemy.entity_id)
		OrderMarker.spawn(_marker_root, enemy.global_position, attack.rejected_actor_ids.is_empty()
			and not attack.accepted_actor_ids.is_empty())
		return

	var casualty := _pick_casualty(screen_pos)
	if casualty != null:
		issue_aid(casualty)
		return

	var hit := _raycast(screen_pos)
	if hit.is_empty():
		_dispatcher.notify("[CMD] MOVE no emitido: el cursor no apunta al terreno")
		return
	# JUG-309: la entrada de una bodega manda adentro.
	var point := Building.order_point(_dispatcher.buildings, hit["position"])
	if _pending_sprint:
		_issue_run(point)
	elif not _pending_gait.is_empty():
		_issue_run(point, {Command.GAIT_PARAMETER: _pending_gait})
	else:
		_issue_march(point)


func _selected_vehicles() -> Array[TrackedVehicle]:
	var picked: Array[TrackedVehicle] = []
	if vehicles != null and _selection != null:
		picked = _selection.selected_vehicles()
	return picked


## JUG-286: el misil va al vehículo bajo el cursor (de cualquier bando, menos los elegidos), al enemigo o al suelo.
func _issue_missile(picked: Array[TrackedVehicle], screen_pos: Vector2) -> void:
	var others: Array[TrackedVehicle] = []
	for v in vehicles.vehicles:
		if is_instance_valid(v) and not picked.has(v):
			others.append(v)
	var target := VehicleForce.pick(_camera, others, screen_pos)
	var enemy := SelectionController.pick_unit(_camera, _enemies, screen_pos)
	var point: Vector3
	if target != null:
		point = target.global_position + Vector3.UP * MissileProjectiles.TARGET_HEIGHT
	elif enemy != null:
		point = enemy.get_center()
	else:
		var hit := _raycast(screen_pos)
		if hit.is_empty():
			return
		point = hit["position"]
	var accepted := vehicles.order_missile(picked, point, target)
	OrderMarker.spawn(_marker_root, point, accepted, vehicles.last_missile_refusal)


## JUG-217: la orden de los vehículos para el clic en `screen_pos`: Alt o un enemigo debajo = disparar
## ahí; si no, ir al punto del suelo (Mayús: punto de paso). El segundo clic de un doble clic no repite.
func _issue_vehicles(picked: Array[TrackedVehicle], screen_pos: Vector2) -> void:
	if _pending_double:
		return
	var enemy := SelectionController.pick_unit(_camera, _enemies, screen_pos)
	if _pending_suppress or enemy != null:
		var aim: Vector3
		if enemy != null:
			aim = enemy.get_center()
		else:
			var hit := _raycast(screen_pos)
			if hit.is_empty():
				return
			aim = hit["position"]
		vehicles.order_fire(picked, aim)
		OrderMarker.spawn(_marker_root, aim, true)
		return
	var ground := _raycast(screen_pos)
	if ground.is_empty():
		_dispatcher.notify("[CMD] vehículos: el cursor no apunta al terreno")
		return
	var queue := _pending_shift and not _pending_line
	for spot in vehicles.order_move(picked, ground["position"], queue):
		OrderMarker.spawn(_marker_root, spot, true)


## JUG-302: el clic simple va con el paso que tenga puesto cada escuadrón (tecla MARCHA del HUD).
func _issue_march(point: Vector3) -> void:
	var by_march: Dictionary = {}
	for entity_id in _selection.selected_ids():
		var squad := squads.squad_of(entity_id) if squads != null else null
		var march := squad.march if squad != null else Squad.MARCH_NORMAL
		(by_march.get_or_add(march, [] as Array[String]) as Array[String]).append(entity_id)
	# Sin selección, el MOVE vacío lo rechaza el dispatcher con su motivo.
	if by_march.is_empty():
		_issue_move(point, [])
	for march: String in by_march:
		if march == Squad.MARCH_NORMAL:
			_issue_move(point, by_march[march])
		elif march == Squad.MARCH_RUN:
			_issue_run(point, {Command.SPRINT_PARAMETER: true}, by_march[march])
		else:
			_issue_run(point, {Command.GAIT_PARAMETER: march}, by_march[march])


## JUG-302: manda a atender a `casualty` (RCP o tratamiento). Va uno solo (D123); devuelve si alguien va.
func issue_aid(casualty: Soldier) -> bool:
	var kind := Command.Kind.CPR if CasualtyCare.kind_for(casualty) == CasualtyCare.Kind.CPR else Command.Kind.TREAT
	var aid := _issue(kind, casualty.global_position, casualty.entity_id)
	OrderMarker.spawn(_marker_root, casualty.global_position, not aid.accepted_actor_ids.is_empty())
	return not aid.accepted_actor_ids.is_empty()


## JUG-302: una granada (GrenadeOrders.FRAG o SMOKE) a `point`; la lanza uno.
func issue_throw(point: Vector3, which: String) -> CommandResult:
	var result := _issue(Command.Kind.THROW, point, "", {Command.GRENADE_PARAMETER: which})
	OrderMarker.spawn(_marker_root, point, not result.accepted_actor_ids.is_empty())
	return result


func issue_suppress_at(screen_pos: Vector2) -> void:
	_issue_suppress(screen_pos)


## JUG-302: todos corriendo a `point` (el repliegue).
func issue_run_to(point: Vector3) -> void:
	# Si el sitio es una casa, entran corriendo: no es momento de despejarla.
	_issue_run(point, {Command.SPRINT_PARAMETER: true, Command.CLEAR_PARAMETER: Command.CLEAR_NONE,
		Command.URGENT_PARAMETER: true})


## JUG-302: a cubierto donde están: una orden por escuadrón, alrededor de su primer elegido.
func issue_cover_here(units: Array[Soldier]) -> void:
	var groups: Dictionary = {}
	for unit in units:
		var squad := squads.squad_of(unit.entity_id) if squads != null else null
		(groups.get_or_add(squad.squad_id if squad != null else "", [] as Array[Soldier]) as Array[Soldier]).append(unit)
	for group: Array[Soldier] in groups.values():
		var ids: Array[String] = []
		for unit in group:
			ids.append(unit.entity_id)
		var point := group[0].global_position
		var result := _issue_for(ids, Command.Kind.OCCUPY_COVER_LINE, point)
		for actor_id: String in result.destination_by_actor:
			OrderMarker.spawn(_marker_root, result.destination_by_actor[actor_id], true)
		if result.accepted_actor_ids.is_empty():
			OrderMarker.spawn(_marker_root, point, false, "no hay cobertura cerca")


## Clic derecho en el suelo (D126, D127): cada escuadrón con avance táctico avanza por saltos
## hasta `point` (una orden por escuadrón), también si el punto está junto a una cobertura: el
## avance acaba en ella, del lado del clic. El resto, y quien no pueda avanzar así (solo, o la
## orden rechazada), va directo con MOVE. JUG-038 (D221): junto a una cobertura o dentro de un
## edificio se agrupa a cubierto sin tomar posiciones (`_gather`); tomarlas es Ctrl + clic
## derecho (OCCUPY_COVER_LINE). Antes (D124) el clic junto a una cobertura la ocupaba siempre.
func _issue_move(point: Vector3, ids_to_move: Array[String]) -> void:
	var direct: Array[String] = []
	var tactical: Dictionary = {}
	for entity_id in ids_to_move:
		var squad := squads.squad_of(entity_id) if squads != null else null
		if squad != null and squad.tactical_advance:
			(tactical.get_or_add(squad.squad_id, []) as Array).append(entity_id)
		else:
			direct.append(entity_id)
	var advancing := false
	for squad_id: String in tactical:
		var ids: Array[String] = []
		ids.assign(tactical[squad_id])
		if ids.size() < BoundingAdvance.MIN_MEMBERS:
			direct.append_array(ids)
			continue
		var advance := _issue_for(ids, Command.Kind.ADVANCE_BY_BOUNDS, point)
		direct.append_array(advance.rejected_actor_ids)
		advancing = advancing or not advance.accepted_actor_ids.is_empty()
	if advancing:
		OrderMarker.spawn(_marker_root, point, true)
	# Sin selección, el MOVE vacío lo rechaza el dispatcher con su motivo.
	if direct.is_empty() and not tactical.is_empty():
		return
	var result := _issue_for(direct, Command.Kind.MOVE, point, "", _gather({}, point))
	for actor_id: String in result.destination_by_actor:
		OrderMarker.spawn(_marker_root, result.destination_by_actor[actor_id], true)
	if not result.rejected_actor_ids.is_empty() or result.accepted_actor_ids.is_empty():
		OrderMarker.spawn(_marker_root, point, false)


## Doble clic derecho en el suelo (D133): toda la selección va corriendo, directo, también los
## escuadrones con avance táctico (correr es la orden). Junto a una cobertura o dentro de un
## edificio se agrupa corriendo (JUG-038); si no, MOVE corriendo. El primer clic ya dio la orden al paso: esta la
## sustituye. D170, D211: con `run` = {gait: …}, igual pero trotando apuntando (Mayús).
func _issue_run(point: Vector3, run: Dictionary = {Command.SPRINT_PARAMETER: true}, ids: Array[String] = []) -> void:
	var direct := ids if not ids.is_empty() else _selection.selected_ids()
	var result := _issue_for(direct, Command.Kind.MOVE, point, "", _gather(run.duplicate(), point))
	for actor_id: String in result.destination_by_actor:
		OrderMarker.spawn(_marker_root, result.destination_by_actor[actor_id], true)
	if not result.rejected_actor_ids.is_empty() or result.accepted_actor_ids.is_empty():
		OrderMarker.spawn(_marker_root, point, false)


## JUG-038: los parámetros de un MOVE a `point`, con agruparse si cae junto a una cobertura o
## dentro de un edificio.
func _gather(parameters: Dictionary, point: Vector3) -> Dictionary:
	var near_cover := squad_controller != null and squad_controller.is_near_cover(point)
	var inside := false
	for building in _dispatcher.buildings:
		inside = inside or building.contains(point)
	if near_cover or inside:
		parameters[Command.GATHER_PARAMETER] = true
	return parameters


## Ctrl + clic derecho: tomar posiciones. JUG-039 (D222): dentro de un edificio, en las aberturas
## de esa habitación; quien no recibe puesto se agrupa dentro, apartado de la vista.
func _issue_cover_line(screen_pos: Vector2) -> void:
	var hit := _raycast(screen_pos)
	var inside := false
	if not hit.is_empty():
		for building in _dispatcher.buildings:
			inside = inside or building.contains(hit["position"])
	if not inside:
		_issue_ground_order(Command.Kind.OCCUPY_COVER_LINE, screen_pos)
		return
	var point: Vector3 = hit["position"]
	var result := _issue(Command.Kind.OCCUPY_COVER_LINE, point)
	for actor_id: String in result.destination_by_actor:
		OrderMarker.spawn(_marker_root, result.destination_by_actor[actor_id], true)
	if result.rejected_actor_ids.is_empty():
		return
	var rest := _issue_for(result.rejected_actor_ids.duplicate(), Command.Kind.MOVE, point, "", {Command.GATHER_PARAMETER: true})
	for actor_id: String in rest.destination_by_actor:
		OrderMarker.spawn(_marker_root, rest.destination_by_actor[actor_id], true)


## Orden sobre el punto del suelo bajo el cursor; marca los destinos asignados y, si alguien
## la rechaza, el punto en rojo. Un avance no tiene destinos al empezar: se marca el punto.
func _issue_ground_order(kind: Command.Kind, screen_pos: Vector2) -> void:
	var hit := _raycast(screen_pos)
	if hit.is_empty():
		_dispatcher.notify("[CMD] %s no emitido: el cursor no apunta al terreno" % Command.Kind.keys()[kind])
		return
	var point: Vector3 = hit["position"]
	var result := _issue(kind, point)
	for actor_id: String in result.destination_by_actor:
		OrderMarker.spawn(_marker_root, result.destination_by_actor[actor_id], true)
	var ok := result.rejected_actor_ids.is_empty() and not result.accepted_actor_ids.is_empty()
	if not ok or kind == Command.Kind.ADVANCE_BY_BOUNDS:
		OrderMarker.spawn(_marker_root, point, ok)


## La zona es el punto del suelo bajo el cursor, o los pies del enemigo señalado.
func _issue_suppress(screen_pos: Vector2) -> void:
	var point: Vector3
	var enemy := SelectionController.pick_unit(_camera, _enemies, screen_pos)
	if enemy != null:
		point = enemy.global_position
	else:
		var hit := _raycast(screen_pos)
		if hit.is_empty():
			_dispatcher.notify("[CMD] SUPPRESS no emitido: el cursor no apunta al terreno")
			return
		point = hit["position"]
	var result := _issue(Command.Kind.SUPPRESS, point)
	OrderMarker.spawn(_marker_root, point, result.rejected_actor_ids.is_empty() and not result.accepted_actor_ids.is_empty())


## JUG-042 (D226): menú de la casa. Toda la selección va a `building` (a la habitación de `point`,
## o a la más cercana si el clic cayó en una pared de fuera) y se agrupa dentro; `mode`
## (Command.CLEAR_*) dice si entra sin más, con la entrada táctica o con la agresiva.
func issue_building_entry(mode: String, building: Building, point: Vector3) -> CommandResult:
	var target := entry_target(building, point)
	var result := _issue(Command.Kind.MOVE, target, "", {Command.GATHER_PARAMETER: true, Command.CLEAR_PARAMETER: mode})
	OrderMarker.spawn(_marker_root, target, result.rejected_actor_ids.is_empty() and not result.accepted_actor_ids.is_empty())
	return result


## JUG-077 (F6-7): «Defender la casa»: la selección se reparte por las habitaciones de `building`
## y toma en cada una el mejor sitio para cubrir por dónde entraría el enemigo.
func issue_building_defense(building: Building, point: Vector3) -> CommandResult:
	var target := entry_target(building, point)
	var result := _issue(Command.Kind.OCCUPY_COVER_LINE, target, "", {Command.DEFEND_PARAMETER: true})
	for actor_id: String in result.destination_by_actor:
		OrderMarker.spawn(_marker_root, result.destination_by_actor[actor_id], true)
	if result.accepted_actor_ids.is_empty():
		OrderMarker.spawn(_marker_root, target, false)
	return result


## Centro (en el suelo) de la habitación de `building` en `point` o, fuera, de la más cercana.
static func entry_target(building: Building, point: Vector3) -> Vector3:
	var entrance := building.entrance_at(point)
	if entrance != Building.OUTSIDE:
		return building.room_floor(entrance)
	var best := Vector3.INF
	for room_id in building.room_ids():
		var bounds := building.room(room_id).bounds
		var center := building.to_global(Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z))
		if room_id == building.room_at(point):
			return center
		if not best.is_finite() or GroundMath.flat_distance(center, point) < GroundMath.flat_distance(best, point):
			best = center
	return best


## Compañero herido (AID_STATES) cuyo cuerpo, en el suelo, queda bajo el cursor (el más
## cercano), o null.
func _pick_casualty(screen_pos: Vector2) -> Soldier:
	var best: Soldier = null
	var best_distance := INF
	for unit in _allies:
		# JUG-055 (D239): también el herido en pie que necesita que lo curen (brazo sin vendar o
		# pierna vendada): clic sobre su cuerpo.
		var standing_patient := unit.health.needs_aid()
		if (unit.health.state not in AID_STATES and not standing_patient) or not _camera.is_position_in_frustum(unit.global_position):
			continue
		var anchor := unit.get_center() if standing_patient else unit.global_position
		var center := _camera.unproject_position(anchor)
		var reach := STANDING_PICK_RADIUS_M if standing_patient else LYING_PICK_RADIUS_M
		var radius := maxf(LYING_PICK_RADIUS_PX, center.distance_to(_camera.unproject_position(
			anchor + _camera.global_basis.x * reach)))
		var distance := screen_pos.distance_to(center)
		if distance <= radius and distance < best_distance:
			best = unit
			best_distance = distance
	return best


func _toggle_fire_stance() -> void:
	var units := _selection.selected_units()
	var all_holding := not units.is_empty()
	for unit in units:
		all_holding = all_holding and unit.fire_stance == Soldier.FireStance.HOLD_FIRE
	var stance := Soldier.FireStance.FIRE_AT_WILL if all_holding else Soldier.FireStance.HOLD_FIRE
	set_fire_stance(stance)


## JUG-297: la postura de fuego de los seleccionados (también las teclas de la matriz del HUD).
func set_fire_stance(stance: Soldier.FireStance) -> CommandResult:
	return _issue(Command.Kind.SET_FIRE_STANCE, Vector3.ZERO, "", {Command.STANCE_PARAMETER: stance})


func _issue(kind: Command.Kind, target: Vector3 = Vector3.ZERO, target_entity_id: String = "",
		parameters: Dictionary = {}) -> CommandResult:
	return _issue_for(_selection.selected_ids(), kind, target, target_entity_id, parameters)


func _issue_for(actor_ids: Array[String], kind: Command.Kind, target: Vector3 = Vector3.ZERO,
		target_entity_id: String = "", parameters: Dictionary = {}) -> CommandResult:
	var command := _dispatcher.create_command(kind, ISSUER_ID, _faction_id, actor_ids,
		target, target_entity_id)
	command.parameters = parameters
	return _dispatcher.submit(command)


func _raycast(screen_pos: Vector2) -> Dictionary:
	var from := _camera.project_ray_origin(screen_pos)
	var to := from + _camera.project_ray_normal(screen_pos) * RAY_LENGTH
	var query := PhysicsRayQueryParameters3D.create(from, to, WORLD_LAYER_MASK, Building.hidden_roof_rids(_dispatcher.buildings))
	return _camera.get_world_3d().direct_space_state.intersect_ray(query)
