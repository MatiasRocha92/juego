class_name EntrySupport
extends RefCounted

## JUG-061 (D245): apoyo exterior de una entrada (RoomClearing). El usuario: «Necesito que
## determinen cuantos van a ingresar a la vivienda o edificio y cuantos van a ayudar a limpiar desde
## fuera, lo que haran es tirar granadas por las ventanas, tanto explosivas como granadas de humo
## [...] o disparar para que el enemigo se suprima [...] si no tienen granadas haran supresion».
## - REPARTO (`split`): entran tantos como puntos de dominio tiene la habitación más grande del
##   camino (de 2 a MAX_ENTRANTS); entran los más cercanos a la primera entrada y el resto apoya
##   desde fuera. Antes, quien no cabía esperaba fuera en una fila que ya no servía y acababa
##   rodeando la casa.
## - EN CADA HABITACIÓN con ventana al exterior, mientras el equipo de entrada forma la fila, el
##   apoyo va a la ventana más cercana y, según el botón del escuadrón (`Squad.entry_support`):
##   - granadas: uno se pega a la pared junto a la ventana y, con la fila formada, asoma el brazo
##     por el canto y lanza una granada dentro (JUG-062, CornerThrow: sin ponerse ante el hueco; solo
##     a un punto con vuelo limpio y cuya explosión, simulada, no alcance a nadie del bando) y se
##     aparta junto a la pared; entran cuando explota (sin la granada de la puerta);
##   - humo: igual con una de humo; entran cuando la habitación ya está llena de humo;
##   - supresión, o sin granadas de esa clase: disparan por la ventana a la habitación; entran
##     tras SUPPRESS_LEAD_SECONDS de fuego y el apoyo deja de disparar al salir el primero.
##     JUG-064 (D248): sin despegarse de la pared ni ponerse ante la ventana (antes, a 3,5 m
##     delante de ella): cada uno junto al canto de su lado (`peek_spot`, el primero a un lado y el
##     segundo al otro; los demás esperan detrás de ellos), se asoma inclinado por el canto (Lean:
##     solo la cabeza, un hombro y el fusil) y suprime el punto más hondo de la habitación al que
##     llega su línea desde ahí (`peek_aim`), en diagonal. Al recargar se endereza y vuelve a
##     asomarse.
##   Después esperan junto a la ventana, apartados del hueco.
## - En una habitación sin ventanas al exterior, el apoyo se adelanta a la ventana de la siguiente
##   que la tenga, o se queda donde está.
## - Al terminar el edificio, entran con los demás (la orden original).
## Si el apoyo no llega o no puede, la entrada sigue igual pasados SUPPORT_TIMEOUT_SECONDS.

enum Action { NONE, HOLD, FRAG, SMOKE, SUPPRESS }
## JUG-062 (D246): REACH: el brazo asoma por el canto de la ventana y la suelta (CornerThrow).
enum Stage { MOVING, READY, WINDUP, THROWN, DONE, REACH }

## Desde la línea media de la pared, hacia fuera (m): dónde se lanza, dónde se aparta (junto a la
## pared, más allá de la jamba) y desde dónde se dispara.
## JUG-062: lado de la ventana desde el que se lanza (±1 a lo largo).
const THROW_SIDE: float = 1.0
## JUG-063: el apoyo mira a esto fuera del centro de su ventana (m).
const LOOK_OUT: float = 0.6
const HOLD_DISTANCE: float = 0.7
const HOLD_ALONG: float = 0.8
## JUG-064 (D248): supresión por el canto. Del canto al centro del cuerpo, a lo largo de la pared
## (m): inclinado, la boca del fusil (Lean, 0,42 m de lado) pasa ~0,1 m dentro del hueco. Disparan
## a la vez como mucho MAX_SHOOTERS (uno por lado); los demás esperan WAIT_BEHIND más allá, en
## la pared. Puntos a los que se suprime: rejilla de AIM_GRID × AIM_GRID en la habitación, a
## AIM_INSET de las paredes. Sin poder asomarse o sin línea, lo reintenta a los RETRY_SECONDS.
const PEEK_BEYOND: float = 0.3
const PEEK_ARRIVED: float = 0.3
const MAX_SHOOTERS: int = 2
const WAIT_BEHIND: float = 0.9
const AIM_GRID: int = 5
const AIM_INSET: float = 0.6
const RETRY_SECONDS: float = 1.0
const ARRIVED: float = 0.6
const APPROACH_SECONDS: float = 10.0
## JUG-062: quitar la anilla tapado por la pared.
const WINDUP_SECONDS: float = 0.3
const SUPPRESS_LEAD_SECONDS: float = 3.0
const SUPPRESS_SECONDS: float = 30.0
const AFTER_BLAST_SECONDS: float = 0.3
const AFTER_SMOKE_SECONDS: float = 1.0
const SUPPORT_TIMEOUT_SECONDS: float = 20.0
## Puntos de caída, desde la ventana hacia dentro (m) y a lo largo de ella.
const TARGET_DEPTHS: Array[float] = [2.0, 2.8, 1.5, 3.5]
const TARGET_ALONG: Array[float] = [0.0, 1.0, -1.0]
## Lo que se comprueba del cuerpo de cada uno ante la explosión (como en la granada de la puerta).
const BLAST_HEIGHTS: Array[float] = [Soldier.AIM_HEIGHT, 1.6]
const BLAST_SHOULDER: float = 0.35
const BLAST_CHECK_RANGE: float = 20.0
const SPLIT_TEXT: String = "[CQB] %s: entran %d; %d apoyan desde fuera"
## JUG-073: desde cuántas habitaciones por despejar entran MAX_ENTRANTS.
const SPLIT_MIN_ROOMS: int = 3
const THROW_TEXT: String = "[CQB] %s: %s lanza %s por la ventana de %s"
const NO_THROW_TEXT: String = "[CQB] %s: %s no tiene tiro seguro por la ventana; el apoyo suprime"

var _rc: RoomClearing
var _rng := RandomNumberGenerator.new()


func _init(rc: RoomClearing) -> void:
	_rc = rc


# --- Reparto ----------------------------------------------------------------------------------

## Cuántos entran: los puntos de dominio de la habitación más grande del camino, de 2 a
## MAX_ENTRANTS.
## JUG-073 (D258): con SPLIT_MIN_ROOMS o más habitaciones, MAX_ENTRANTS: dentro se reparten en dos
## equipos (antes, con cuatro entraban tres y el cuarto se quedaba fuera).
func entry_team_size(clearing: RoomClearing.Clearing) -> int:
	if clearing.steps.size() >= SPLIT_MIN_ROOMS:
		return RoomClearing.MAX_ENTRANTS
	var best := 2
	for step: RoomClearing.Step in clearing.steps:
		best = maxi(best, _rc.dominion_points(step.building, step.portal_id, step.room_id, 1.0).size())
	return mini(best, RoomClearing.MAX_ENTRANTS)


## Los más cercanos a la primera entrada entran; los demás apoyan desde fuera. JUG-075 (D259): si
## ya están dentro (la primera es una habitación interior o la escalera), no hay apoyo de fuera.
func split(clearing: RoomClearing.Clearing) -> void:
	var units := _rc._alive(clearing)
	var size := entry_team_size(clearing)
	if units.size() <= size or clearing.steps.is_empty():
		return
	var first: RoomClearing.Step = clearing.steps[0]
	if first.from_room != Building.OUTSIDE:
		return
	var center := first.building.portal_center(first.portal_id)
	units.sort_custom(func(a: Soldier, b: Soldier) -> bool:
		var da := GroundMath.flat_distance(a.global_position, center)
		var db := GroundMath.flat_distance(b.global_position, center)
		return da < db if not is_equal_approx(da, db) else a.entity_id < b.entity_id)
	for i in range(size, units.size()):
		clearing.supporters.append(units[i].entity_id)
	_rc._dispatcher.notify(SPLIT_TEXT % [clearing.command_id, size, clearing.supporters.size()])


# --- Cada habitación --------------------------------------------------------------------------

func begin_step(clearing: RoomClearing.Clearing) -> void:
	clearing.support_action = Action.NONE
	clearing.support_stage = Stage.MOVING
	clearing.support_tick = _rc._clock.tick
	clearing.support_actor = ""
	clearing.support_grenade = ""
	clearing.support_spots.clear()
	clearing.support_ordered.clear()
	clearing.support_peek.clear()
	clearing.support_fire_tick = -1
	clearing.support_wait_tick = -1
	clearing.support_window = ""
	clearing.support_look = Vector3.INF
	var supporters := _rc._alive_supporters(clearing)
	if supporters.is_empty():
		return
	var step := clearing.current()
	var windows := outside_windows(step.building, step.room_id)
	if windows.is_empty():
		clearing.support_action = Action.HOLD
		# JUG-073: las que aún no ha cogido ningún equipo.
		for later: RoomClearing.Step in _rc.upcoming_steps(clearing):
			var ahead := outside_windows(later.building, later.room_id)
			if not ahead.is_empty():
				_hold_at(clearing, supporters, later.building, later.room_id, _nearest_window(later.building, later.room_id, ahead, supporters))
				return
		return
	var window_id := _nearest_window(step.building, step.room_id, windows, supporters)
	clearing.support_window = window_id
	_watch(clearing, step.building, step.room_id, window_id)
	var squad := _rc._squads.squad_of(supporters[0].entity_id) if _rc._squads != null else null
	var mode := squad.entry_support if squad != null else Squad.SUPPORT_SUPPRESS
	var actor: Soldier = null
	if mode != Squad.SUPPORT_SUPPRESS and _rc._grenades != null:
		var throw_at := throw_spot(step.building, step.room_id, window_id)
		for unit in _by_distance(supporters, throw_at):
			var count := unit.grenades if mode == Squad.SUPPORT_FRAG else unit.smoke_grenades
			if actor == null and count > 0:
				actor = unit
	if actor != null:
		clearing.support_action = Action.FRAG if mode == Squad.SUPPORT_FRAG else Action.SMOKE
		clearing.support_actor = actor.entity_id
		clearing.support_spots[actor.entity_id] = throw_spot(step.building, step.room_id, window_id)
		_rc._submit(clearing, Command.Kind.MOVE, [actor.entity_id] as Array[String],
			{Command.GAIT_PARAMETER: Command.GAIT_TACTICAL, Command.PRECISE_PARAMETER: true}, clearing.support_spots[actor.entity_id])
		var others: Array[Soldier] = []
		for unit in supporters:
			if unit != actor:
				others.append(unit)
		_hold_at(clearing, others, step.building, step.room_id, window_id, 1)
		return
	_begin_suppress(clearing, supporters, step.building, step.room_id, window_id)


## A los sitios de disparo ante `window_id` (los que tienen línea a la habitación).
func _begin_suppress(clearing: RoomClearing.Clearing, supporters: Array[Soldier], building: Building, room_id: String,
		window_id: String) -> void:
	clearing.support_action = Action.SUPPRESS
	clearing.support_window = window_id
	clearing.support_stage = Stage.MOVING
	clearing.support_ordered.clear()
	clearing.support_peek.clear()
	_watch(clearing, building, room_id, window_id)
	# JUG-064 (D248): pegados a la pared, uno a cada lado de la ventana; los demás, detrás.
	for i in supporters.size():
		var unit := supporters[i]
		var side := 1.0 if i % 2 == 0 else -1.0
		var behind := floori(i / 2.0) * WAIT_BEHIND if i >= MAX_SHOOTERS else 0.0
		var spot := peek_spot(building, room_id, window_id, side, behind)
		clearing.support_spots[unit.entity_id] = spot
		if i < MAX_SHOOTERS:
			clearing.support_peek[unit.entity_id] = {"side": side, "retry": 0}
		_rc._submit(clearing, Command.Kind.MOVE, [unit.entity_id] as Array[String],
			{Command.GAIT_PARAMETER: Command.GAIT_TACTICAL, Command.PRECISE_PARAMETER: true}, spot)


## A esperar junto a `window_id`, apartados del hueco, a los dos lados (desde `first_side`).
func _hold_at(clearing: RoomClearing.Clearing, units: Array[Soldier], building: Building, room_id: String,
		window_id: String, first_index: int = 0) -> void:
	_watch(clearing, building, room_id, window_id)
	for i in units.size():
		var side := 1.0 if (i + first_index) % 2 == 0 else -1.0
		var spot := hold_spot(building, room_id, window_id, side)
		clearing.support_spots[units[i].entity_id] = spot
		_rc._submit(clearing, Command.Kind.MOVE, [units[i].entity_id] as Array[String],
			{Command.GAIT_PARAMETER: Command.GAIT_TACTICAL, Command.PRECISE_PARAMETER: true}, spot)


## JUG-063 (D247): el apoyo vigila la ventana que le toca: justo fuera de su hueco.
func _watch(clearing: RoomClearing.Clearing, building: Building, room_id: String, window_id: String) -> void:
	var window := building.window(window_id)
	clearing.support_look = building.to_global(window.center + window.outward_from(room_id) * LOOK_OUT)


## JUG-063 (D247): quieto junto a la pared, cada uno del apoyo mira a lo largo de ella, hacia la
## ventana que cubre (antes se quedaba mirando a la pared, como llegaba). No toca al que dispara,
## ni al que lanza mientras saca el brazo.
func _face_window(clearing: RoomClearing.Clearing) -> void:
	if not clearing.support_look.is_finite():
		return
	for unit in _rc._alive_supporters(clearing):
		if unit.locomotion.is_moving or unit.locomotion.is_braking() or unit.fire_control.is_busy() or unit.lean.is_active():
			continue
		# JUG-064: el que se va a asomar se orienta él (hacia dentro) al inclinarse.
		if clearing.support_action == Action.SUPPRESS and clearing.support_peek.has(unit.entity_id):
			continue
		if unit.entity_id == clearing.support_actor and clearing.support_stage in [Stage.WINDUP, Stage.REACH]:
			continue
		_rc._turn_to(unit, clearing.support_look)


func tick(clearing: RoomClearing.Clearing) -> void:
	var ticks := SimulationClock.TICKS_PER_SECOND
	_face_window(clearing)
	match clearing.support_action:
		Action.SUPPRESS:
			if clearing.support_stage != Stage.MOVING:
				return
			for unit in _rc._alive_supporters(clearing):
				if clearing.support_peek.has(unit.entity_id):
					_tick_peek(clearing, unit)
		Action.FRAG, Action.SMOKE:
			_tick_throw(clearing)


func _tick_throw(clearing: RoomClearing.Clearing) -> void:
	var ticks := SimulationClock.TICKS_PER_SECOND
	var actor := _rc._registry.get_entity(clearing.support_actor) as Soldier
	var up := actor != null and actor.is_capable() and clearing.supporters.has(clearing.support_actor)
	var step := clearing.current()
	match clearing.support_stage:
		Stage.MOVING:
			if not up:
				clearing.support_stage = Stage.DONE
				return
			var spot: Vector3 = clearing.support_spots[actor.entity_id]
			var there := GroundMath.flat_distance(actor.global_position, spot) <= ARRIVED and not actor.locomotion.is_moving
			if there or _rc._clock.tick - clearing.support_tick >= roundi(APPROACH_SECONDS * ticks):
				clearing.support_stage = Stage.READY
		Stage.READY:
			if not up:
				clearing.support_stage = Stage.DONE
				return
			# Con la fila formada: así la explosión se comprueba donde están de verdad.
			if not clearing.support_wanted:
				return
			var target := _pick_target(clearing, actor)
			if not target.is_finite():
				_rc._dispatcher.notify(NO_THROW_TEXT % [clearing.command_id, actor.entity_id])
				_begin_suppress(clearing, _rc._alive_supporters(clearing), step.building, step.room_id, clearing.support_window)
				clearing.support_tick = _rc._clock.tick
				return
			clearing.support_target = target
			# JUG-062: mira a lo largo de la pared, hacia la ventana; no se gira hacia dentro.
			actor.face(step.building.to_global(step.building.window(clearing.support_window).center) - actor.global_position)
			clearing.support_stage = Stage.WINDUP
			clearing.support_tick = _rc._clock.tick
		Stage.WINDUP:
			if not up:
				clearing.support_stage = Stage.DONE
				return
			if _rc._clock.tick - clearing.support_tick < roundi(WINDUP_SECONDS * ticks):
				return
			actor.throw_hand = _hand(clearing, actor)
			clearing.support_stage = Stage.REACH
			clearing.support_tick = _rc._clock.tick
		Stage.REACH:
			if not up:
				# JUG-062: si cae con el brazo fuera, ya no lo tiene fuera.
				if actor != null:
					actor.throw_hand = Vector3.INF
				clearing.support_stage = Stage.DONE
				return
			if _rc._clock.tick - clearing.support_tick < roundi(CornerThrow.REACH_SECONDS * ticks):
				return
			var kind := GrenadeService.Kind.SMOKE if clearing.support_action == Action.SMOKE else GrenadeService.Kind.FRAG
			clearing.support_grenade = _rc._grenades.throw(actor, clearing.support_target, kind, actor.throw_hand)
			if clearing.support_grenade.is_empty():
				actor.throw_hand = Vector3.INF
				clearing.support_stage = Stage.DONE
				return
			_rc._dispatcher.notify(THROW_TEXT % [clearing.command_id, actor.entity_id,
				"humo" if kind == GrenadeService.Kind.SMOKE else "una granada", step.building.display_name_of(step.room_id)])
			clearing.support_stage = Stage.THROWN
			clearing.support_tick = _rc._clock.tick
			clearing.support_thrown_tick = _rc._clock.tick
		Stage.THROWN:
			# JUG-062: recoge el brazo; se queda pegado a la pared junto a la ventana.
			var thrown_for := _rc._clock.tick - clearing.support_thrown_tick
			if actor != null and actor.throw_hand.is_finite() and thrown_for >= roundi(CornerThrow.RETURN_SECONDS * ticks):
				actor.throw_hand = Vector3.INF
			if _rc._grenades.is_live(clearing.support_grenade):
				clearing.support_tick = _rc._clock.tick
				return
			var after := AFTER_SMOKE_SECONDS if clearing.support_action == Action.SMOKE else AFTER_BLAST_SECONDS
			if _rc._clock.tick - clearing.support_tick >= roundi(after * ticks):
				clearing.support_stage = Stage.DONE


## Ya pueden entrar: el apoyo hizo lo suyo (o no hay, o pasó SUPPORT_TIMEOUT_SECONDS).
func ready_to_enter(clearing: RoomClearing.Clearing) -> bool:
	if clearing.support_wait_tick < 0:
		clearing.support_wait_tick = _rc._clock.tick
	if _rc._clock.tick - clearing.support_wait_tick >= roundi(SUPPORT_TIMEOUT_SECONDS * SimulationClock.TICKS_PER_SECOND):
		return true
	if _rc._alive_supporters(clearing).is_empty():
		return true
	match clearing.support_action:
		Action.SUPPRESS:
			return clearing.support_fire_tick >= 0 \
				and _rc._clock.tick - clearing.support_fire_tick >= roundi(SUPPRESS_LEAD_SECONDS * SimulationClock.TICKS_PER_SECOND)
		Action.FRAG, Action.SMOKE:
			return clearing.support_stage == Stage.DONE
	return true


## La habitación ya recibió una granada por la ventana (la de la puerta sobra).
func fragged(clearing: RoomClearing.Clearing) -> bool:
	return clearing.support_action == Action.FRAG and not clearing.support_grenade.is_empty()


## Sale el primero del equipo de entrada: el apoyo deja de disparar y espera junto a la ventana.
func on_entry(clearing: RoomClearing.Clearing) -> void:
	if clearing.support_action != Action.SUPPRESS:
		return
	var step := clearing.current()
	var supporters := _rc._alive_supporters(clearing)
	var ids: Array[String] = []
	for unit in supporters:
		ids.append(unit.entity_id)
	if not ids.is_empty():
		_rc._submit(clearing, Command.Kind.STOP, ids, {})
	# JUG-064: se enderezan y se quedan pegados a la pared donde están (antes iban a otro sitio).
	for unit in supporters:
		unit.lean.stop()
	clearing.support_action = Action.HOLD


## Edificio despejado: vuelven al grupo (entran con la orden original).
func rejoin(clearing: RoomClearing.Clearing) -> void:
	if clearing.support_action == Action.SUPPRESS:
		var ids: Array[String] = []
		for unit in _rc._alive_supporters(clearing):
			ids.append(unit.entity_id)
		if not ids.is_empty():
			_rc._submit(clearing, Command.Kind.STOP, ids, {})
	for unit in _rc._alive_supporters(clearing):
		unit.lean.stop()
	clearing.support_action = Action.NONE
	clearing.supporters.clear()


func describe(clearing: RoomClearing.Clearing, entity_id: String) -> String:
	match clearing.support_action:
		Action.FRAG:
			return "apoyo desde fuera: lanza una granada por la ventana" if entity_id == clearing.support_actor \
				else "apoyo desde fuera: espera junto a la ventana"
		Action.SMOKE:
			return "apoyo desde fuera: lanza humo por la ventana" if entity_id == clearing.support_actor \
				else "apoyo desde fuera: espera junto a la ventana"
		Action.SUPPRESS:
			return "apoyo desde fuera: suprime por la ventana"
	return "apoyo desde fuera: cubre la casa"


# --- Geometría --------------------------------------------------------------------------------

## Ventanas de `room_id` al exterior. JUG-075 (D259): solo las de la planta baja (desde la calle
## no se lanza ni se suprime por una ventana de arriba).
static func outside_windows(building: Building, room_id: String) -> Array[String]:
	var result: Array[String] = []
	if building.room(room_id).level > 0:
		return result
	for window_id in building.windows_of(room_id):
		if building.window(window_id).sides.has(Building.OUTSIDE):
			result.append(window_id)
	return result


func _outside_point(building: Building, room_id: String, window_id: String, distance: float, along: float) -> Vector3:
	var window := building.window(window_id)
	var local := window.center + window.outward_from(room_id) * distance + window.along() * along
	return NavigationServer3D.map_get_closest_point(_rc._map, building.to_global(local))


## JUG-062 (D246): pegado a la pared junto al canto de la ventana (THROW_SIDE), no ante el hueco.
func throw_spot(building: Building, room_id: String, window_id: String) -> Vector3:
	var window := building.window(window_id)
	var local := CornerThrow.local_spot(window.center, window.along(), window.outward_from(room_id), window.width, THROW_SIDE)
	return NavigationServer3D.map_get_closest_point(_rc._map, building.to_global(local))


## JUG-062: dónde asoma la mano de `actor` por el canto de la ventana.
func _hand(clearing: RoomClearing.Clearing, actor: Soldier) -> Vector3:
	var step := clearing.current()
	return CornerThrow.window_hand(step.building, clearing.support_window, step.room_id, THROW_SIDE, actor.posture.stance)


func hold_spot(building: Building, room_id: String, window_id: String, side: float) -> Vector3:
	var window := building.window(window_id)
	return _outside_point(building, room_id, window_id, HOLD_DISTANCE, side * (window.width * 0.5 + HOLD_ALONG))


## JUG-064 (D248): un asomado del apoyo. Quieto en su sitio y sin disparar: si está derecho, mira
## hacia dentro (al punto que tendrá a tiro) y se inclina hacia la ventana; ya inclinado, suprime
## el punto más hondo al que llega su fusil. Si lo enderezan (recarga, fusil contra la pared), la
## supresión se corta al perder la línea y vuelve a empezar.
func _tick_peek(clearing: RoomClearing.Clearing, unit: Soldier) -> void:
	var ticks := SimulationClock.TICKS_PER_SECOND
	var peek: Dictionary = clearing.support_peek[unit.entity_id]
	if unit.fire_control.is_busy() or unit.lean.is_transitioning() or _rc._clock.tick < int(peek["retry"]):
		return
	if unit.locomotion.is_moving or unit.locomotion.is_braking() or unit.weapon.is_reloading():
		return
	var spot: Vector3 = clearing.support_spots.get(unit.entity_id, unit.global_position)
	if GroundMath.flat_distance(unit.global_position, spot) > PEEK_ARRIVED \
			and _rc._clock.tick - clearing.support_tick < roundi(APPROACH_SECONDS * ticks):
		return
	var step := clearing.current()
	var toward := _toward_window(step.building, clearing.support_window, float(peek["side"]))
	if not unit.lean.is_leaned():
		var offset: Vector2 = Lean.OFFSETS[unit.posture.stance][&"muzzle"]
		var muzzle := unit.global_position + Vector3.UP * (unit.posture.muzzle_height() + offset.y) + toward * offset.x
		var planned := peek_aim(step.building, step.room_id, clearing.support_window, muzzle)
		if not planned.is_finite():
			peek["retry"] = _rc._clock.tick + roundi(RETRY_SECONDS * ticks)
			return
		unit.face(planned - unit.global_position)
		var lean_side := 1 if GroundMath.flat(unit.global_basis.x).dot(toward) >= 0.0 else -1
		if not unit.lean.start(lean_side):
			peek["retry"] = _rc._clock.tick + roundi(RETRY_SECONDS * ticks)
		return
	var aim := peek_aim(step.building, step.room_id, clearing.support_window, unit.get_muzzle_point())
	var result: CommandResult = null
	if aim.is_finite():
		result = _rc._submit(clearing, Command.Kind.SUPPRESS, [unit.entity_id] as Array[String],
			{Command.SECONDS_PARAMETER: SUPPRESS_SECONDS}, aim)
	if result == null or result.accepted_actor_ids.is_empty():
		unit.lean.stop()
		peek["retry"] = _rc._clock.tick + roundi(RETRY_SECONDS * ticks)
		return
	clearing.support_ordered[unit.entity_id] = true
	if clearing.support_fire_tick < 0:
		clearing.support_fire_tick = _rc._clock.tick


## Hacia la ventana a lo largo de la pared (global) desde el lado `side`.
static func _toward_window(building: Building, window_id: String, side: float) -> Vector3:
	return GroundMath.flat(building.global_basis * (building.window(window_id).along() * -side)).normalized()


## JUG-064 (D248): dónde se pone para suprimir por `window_id` desde su lado `side`: pegado a la
## pared (CornerThrow.WALL_OFFSET), PEEK_BEYOND más allá del canto y `behind` más allá aún (los
## que esperan).
func peek_spot(building: Building, room_id: String, window_id: String, side: float, behind: float = 0.0) -> Vector3:
	var window := building.window(window_id)
	var local := window.center + window.along() * side * (window.width * 0.5 + PEEK_BEYOND + behind) \
		+ window.outward_from(room_id) * CornerThrow.WALL_OFFSET
	return NavigationServer3D.map_get_closest_point(_rc._map, building.to_global(local))


## JUG-064 (D248): el punto del suelo de `room_id` más hondo (más lejos de la ventana) al que
## llega una línea desde `muzzle` por `window_id`; INF si a ninguno.
func peek_aim(building: Building, room_id: String, window_id: String, muzzle: Vector3) -> Vector3:
	var bounds := building.room(room_id).bounds
	var window_center := building.to_global(building.window(window_id).center)
	var space := building.get_world_3d().direct_space_state
	var best := Vector3.INF
	var best_depth := -1.0
	for ix in AIM_GRID:
		for iz in AIM_GRID:
			var local := Vector3(lerpf(bounds.position.x + AIM_INSET, bounds.end.x - AIM_INSET, ix / float(AIM_GRID - 1)),
				bounds.position.y, lerpf(bounds.position.z + AIM_INSET, bounds.end.z - AIM_INSET, iz / float(AIM_GRID - 1)))
			var point := building.to_global(local)
			var depth := GroundMath.flat_distance(point, window_center)
			if depth <= best_depth:
				continue
			var aim := FireControl.zone_aim_point(point)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(muzzle, aim, GrenadeService.WORLD_LAYER_MASK))
			# Solo vale si la línea entra en la habitación (lo que toque, dentro): con el radio de la
			# zona de FireControl, un punto junto a la pared «se vería» a través de ella.
			if hit.is_empty() or step_room(building, hit["position"]) == room_id:
				best = point
				best_depth = depth
	return best


## La habitación de un punto que toca la línea (un poco por debajo, por si da en el suelo).
static func step_room(building: Building, point: Vector3) -> String:
	return building.room_at(point - Vector3.UP * 0.05)


func _nearest_window(building: Building, room_id: String, windows: Array[String], units: Array[Soldier]) -> String:
	var centroid := Vector3.ZERO
	for unit in units:
		centroid += unit.global_position / units.size()
	var best := windows[0]
	for window_id in windows:
		if GroundMath.flat_distance(throw_spot(building, room_id, window_id), centroid) \
				< GroundMath.flat_distance(throw_spot(building, room_id, best), centroid):
			best = window_id
	return best


static func _by_distance(units: Array[Soldier], point: Vector3) -> Array[Soldier]:
	var sorted := units.duplicate()
	sorted.sort_custom(func(a: Soldier, b: Soldier) -> bool:
		var da := GroundMath.flat_distance(a.global_position, point)
		var db := GroundMath.flat_distance(b.global_position, point)
		return da < db if not is_equal_approx(da, db) else a.entity_id < b.entity_id)
	return sorted


## Punto de la habitación al que llega la granada desde la mano de `actor` sin tocar el marco y,
## si es de mano, cuya explosión (también tras rodar) no alcanza a nadie del bando; INF si no hay.
func _pick_target(clearing: RoomClearing.Clearing, actor: Soldier) -> Vector3:
	var step := clearing.current()
	var building := step.building
	var window := building.window(clearing.support_window)
	var inward := -window.outward_from(step.room_id)
	var space := actor.get_world_3d().direct_space_state
	var frag := clearing.support_action == Action.FRAG
	for depth in TARGET_DEPTHS:
		for along in TARGET_ALONG:
			var wanted := building.to_global(window.center + inward * depth + window.along() * along)
			var point := NavigationServer3D.map_get_closest_point(_rc._map, wanted)
			if GroundMath.flat_distance(point, wanted) > 0.5 or building.room_at(point) != step.room_id:
				continue
			if not GrenadeService.trajectory_clear(space, _hand(clearing, actor), point):
				continue
			if frag and not _blast_safe(clearing, actor, point, space):
				continue
			return point
	return Vector3.INF


func _blast_safe(clearing: RoomClearing.Clearing, actor: Soldier, point: Vector3, space: PhysicsDirectSpaceState3D) -> bool:
	var origins: Array[Vector3] = [point + Vector3.UP * ExplosionService.ORIGIN_LIFT]
	_rng.seed = hash(clearing.command_id) + clearing.step_index
	var report := _rc._grenades.simulate(point, _rng, clearing.faction_id)
	if report != null:
		origins.append(report.origin)
	var spots: Array[Vector3] = []
	for unit in _rc._alive(clearing):
		spots.append(clearing.stack.get(unit.entity_id, unit.global_position))
		spots.append(unit.global_position)
	# JUG-073 (D258): y los otros equipos de la orden.
	for unit in _rc.sibling_units(clearing):
		spots.append(unit.global_position)
	for unit in _rc._alive_supporters(clearing):
		if unit == actor:
			spots.append(throw_spot(clearing.current().building, clearing.current().room_id, clearing.support_window))
		else:
			spots.append(clearing.support_spots.get(unit.entity_id, unit.global_position))
		if unit != actor:
			spots.append(unit.global_position)
	for origin in origins:
		for spot in spots:
			if spot.distance_to(origin) > BLAST_CHECK_RANGE:
				continue
			var across := GroundMath.flat(spot - origin).cross(Vector3.UP).normalized()
			for height in BLAST_HEIGHTS:
				for side in [0.0, -BLAST_SHOULDER, BLAST_SHOULDER]:
					var part: Vector3 = spot + Vector3.UP * height + across * side
					if space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, part, GrenadeService.WORLD_LAYER_MASK)).is_empty():
						return false
	return true
