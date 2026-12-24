class_name PostureController
extends Node

## Postura autónoma (D088, D089): tras cada barrido de percepción decide la postura de quien
## lo hizo y se la pide a su `Posture`. No emite órdenes ni mueve a nadie; moverse ya pone de
## pie (Posture). En orden:
## 1. En marcha, nada. Fuera de su puesto reservado (al descubierto, D117): disparando bajo
##    fuego, tendido si desde el suelo tiene línea; disparando sin presión, de rodillas si
##    tiene línea; inmovilizado sin disparar, tendido; si no, de pie.
## 2. Con una acción de fuego ordenada (jugador o escuadrón), la postura más baja con línea.
## 3. Inmovilizado en su puesto, agachado.
## 4. Con una acción de fuego propia, la postura más baja con línea.
## 5. Sin fuego, según lo que tape su cobertura vista desde el puesto (se mide una vez por
##    puesto y revisión):
##    - baja (agachado se ve por encima): agachado, observa y dispara así; si agachado no ve a
##      nadie (otra pared más adelante puede tapar), se incorpora con el ciclo de la media (D092);
##    - de media altura (agachado no se ve, de pie sí): agachado, y cada 3–6 s (× 2 suprimido)
##      se incorpora a observar hasta OBSERVE_SECONDS; si en ese tiempo empieza a disparar,
##      sigue la regla 4;
##    - alta (no se ve ni de pie): la pared ya lo tapa entero (D222), así que la postura la elige
##      cada uno (JUG-046, D230, P-4 según el usuario): de rodillas o de pie, sorteado al llegar al
##      puesto y otra vez cada STANCE_HOLD_MIN…MAX s. De rodillas es más probable recordando
##      amenazas o suprimido, y menos si los compañeros de al lado ya están de rodillas (y al
##      revés): cada uno, una pose distinta. Con el mismo ciclo se asoma a mirar
##      (PeekController.try_observe), aunque no recuerde a nadie, en la postura que eligió.
##      P-5 (D242): también fuera de su ciclo si el hueco de su puesto lleva demasiado sin nadie
##      asomado (`PeekController.watch_due`).
##    Quien recuerda alguna amenaza observa mucho más a menudo, cada 1–2 s (× 2 suprimido;
##    D091): sabe que hay alguien y lo busca. Sin el ritmo de alerta, dos soldados tras
##    paredes medias solo se encontraban si coincidían de pie, se olvidaban y el duelo no
##    terminaba.
## Mientras se asoma (PeekController) no decide: la postura del asomo la elige aquel (D134).
## Se conecta después de AutonomousFire, para ver el ataque que este acaba de empezar.

enum CoverHeight { LOW, MID, HIGH }

const OBSERVE_SECONDS: float = 2.0
const OBSERVE_INTERVAL_MIN_SECONDS: float = 3.0
const OBSERVE_INTERVAL_MAX_SECONDS: float = 6.0
## Con alguna amenaza recordada (D091).
const ALERT_INTERVAL_MIN_SECONDS: float = 1.0
const ALERT_INTERVAL_MAX_SECONDS: float = 2.0
const SUPPRESSED_INTERVAL_FACTOR: float = 2.0
## Hasta dónde se mira por encima de la cobertura desde el puesto, en la dirección de su
## normal (hacia el objeto): más que el apartamiento y el grosor de una pared.
const PROBE_DISTANCE: float = 2.5
const WORLD_LAYER_MASK: int = 1
## JUG-046 (D230): tras una cobertura alta, cuánto mantiene la postura que eligió (s), la
## probabilidad base de estar de rodillas y cuánto la cambian las amenazas recordadas, la
## supresión y lo que eligieron los compañeros a menos de VARIETY_RADIUS (m).
const STANCE_HOLD_MIN_SECONDS: float = 25.0
const STANCE_HOLD_MAX_SECONDS: float = 50.0
const KNEEL_CHANCE: float = 0.5
const KNEEL_THREAT_BONUS: float = 0.2
const KNEEL_SUPPRESSED_BONUS: float = 0.15
const VARIETY_RADIUS: float = 5.0
const VARIETY_BIAS: float = 0.35

## Apagado en las pruebas que piden las posturas a mano.
var enabled: bool = true
## Veces que alguien se incorporó a observar (pruebas y medidas).
var observe_count: int = 0
var _dispatcher: CommandDispatcher
var _cover: CoverService
var _peek: PeekController
var _clock: SimulationClock
var _rng := RandomNumberGenerator.new()
## entity_id → tick hasta el que observa de pie / tick de la próxima observación.
var _observe_until: Dictionary = {}
var _next_observe: Dictionary = {}
## "candidate_id:revision" → CoverHeight.
var _height_cache: Dictionary = {}
## D127: entity_id de quien, al ponerse a cubierto en un avance, no encontró cobertura: al
## descubierto y quieto se tiende. Se olvida al moverse o al estar en un puesto.
var _low_profile: Dictionary = {}
## JUG-046: entity_id → {candidate_id, faction_id, position, stance, until} de la postura que
## eligió tras una cobertura alta.
var _stance_picks: Dictionary = {}


func setup(dispatcher: CommandDispatcher, perception: PerceptionService, cover: CoverService,
		clock: SimulationClock, peek: PeekController = null) -> void:
	_dispatcher = dispatcher
	_cover = cover
	_peek = peek
	_clock = clock
	perception.scanned.connect(_on_scanned)


## Siembra los intervalos de observación (Lab.reseed, D086).
func reseed(rng_seed: int) -> void:
	_rng.seed = rng_seed
	_next_observe.clear()
	_observe_until.clear()
	_stance_picks.clear()


## «observando» mientras se incorpora a mirar por encima de su cobertura, o "".
func describe(entity_id: String) -> String:
	return "observando" if _clock != null and _clock.tick < _observe_until.get(entity_id, -1) else ""


## Qué tapa la cobertura del puesto `candidate` (ver la regla 5).
func cover_height(candidate: CoverCandidate, space: PhysicsDirectSpaceState3D) -> CoverHeight:
	var key := "%s:%d" % [candidate.candidate_id, candidate.revision]
	if not _height_cache.has(key):
		var crouched_clear := _probe_clear(space, candidate, Posture.EYE_HEIGHTS[Posture.Stance.CROUCHED])
		var standing_clear := _probe_clear(space, candidate, Posture.EYE_HEIGHTS[Posture.Stance.STANDING])
		_height_cache[key] = CoverHeight.LOW if crouched_clear else (CoverHeight.MID if standing_clear else CoverHeight.HIGH)
	return _height_cache[key]


## JUG-046: la postura que eligió `entity_id` tras su cobertura alta (para asomarse en ella), o
## STANDING si no está en una.
func chosen_stance(entity_id: String) -> Posture.Stance:
	var pick: Dictionary = _stance_picks.get(entity_id, {})
	return pick.get("stance", Posture.Stance.STANDING)


## Pide que `entity_id`, al descubierto y quieto, se tienda hasta que se mueva o se cubra (D127).
func set_low_profile(entity_id: String) -> void:
	_low_profile[entity_id] = true


func _on_scanned(soldier: Soldier) -> void:
	if soldier.locomotion.is_moving and _low_profile.has(soldier.entity_id):
		_low_profile.erase(soldier.entity_id)
	# Quien hace RCP se queda agachado (CasualtyCare, D101).
	if not enabled or not soldier.is_capable() or soldier.locomotion.is_moving \
			or soldier.locomotion.is_braking() or soldier.posture.is_prone_committed() or soldier.is_tending() \
			or soldier.weapon.is_reloading():
		return
	# D134: al asomarse, la postura la elige PeekController (de rodillas si está suprimido).
	if _peek != null and _peek.is_peeking(soldier.entity_id):
		return
	soldier.posture.request(_decide(soldier))


func _decide(soldier: Soldier) -> Posture.Stance:
	var held := _cover.held_by(soldier.entity_id)
	if held == null or not _cover.is_in_cover(soldier):
		_observe_until.erase(soldier.entity_id)
		_stance_picks.erase(soldier.entity_id)
		return _decide_in_open(soldier)
	_low_profile.erase(soldier.entity_id)
	var fire := soldier.fire_control
	var ordered := fire.is_busy() and _dispatcher.order_issuer(soldier.entity_id) != Command.AUTONOMOUS_ISSUER_ID
	if ordered or (fire.is_busy() and not soldier.suppression.is_pinned()):
		return _lowest_with_line(soldier)
	if soldier.suppression.is_pinned():
		_observe_until.erase(soldier.entity_id)
		return Posture.Stance.CROUCHED
	match cover_height(held, soldier.get_world_3d().direct_space_state):
		CoverHeight.LOW:
			# La medida solo mira la pared del puesto: si más adelante otra tapa la vista,
			# agachado no ve a nadie. Sin nadie a la vista, observa como tras una media (D092).
			if soldier.memory.visible_records().is_empty() and (_observing(soldier) or _observe_due(soldier)):
				return Posture.Stance.STANDING
			return Posture.Stance.CROUCHED
		CoverHeight.HIGH:
			var stance := _high_cover_stance(soldier, held)
			# P-5 (D242): además, si el hueco de su puesto lleva demasiado sin nadie asomado.
			var due := _observe_due(soldier)
			if _peek != null and (due or _peek.watch_due(soldier, held)):
				_peek.try_observe(soldier, held, stance)
			return stance
	return Posture.Stance.STANDING if _observe_due(soldier) or _observing(soldier) else Posture.Stance.CROUCHED


## JUG-046 (D230): de rodillas o de pie tras la cobertura alta `held`: la que eligió, mientras
## dure; si no, otra vez a sorteo (ver la cabecera).
func _high_cover_stance(soldier: Soldier, held: CoverCandidate) -> Posture.Stance:
	var pick: Dictionary = _stance_picks.get(soldier.entity_id, {})
	if pick.get("candidate_id", "") == held.candidate_id and _clock.tick < pick.get("until", 0):
		return pick["stance"]
	var chance := KNEEL_CHANCE
	if not soldier.memory.strongest(1).is_empty():
		chance += KNEEL_THREAT_BONUS
	if soldier.suppression.is_suppressed():
		chance += KNEEL_SUPPRESSED_BONUS
	# Lo contrario de lo que hacen los de al lado es más probable.
	var kneeling := 0
	var standing := 0
	for other_id: String in _stance_picks:
		var other: Dictionary = _stance_picks[other_id]
		if other_id == soldier.entity_id or other["faction_id"] != soldier.faction_id \
				or GroundMath.flat_distance(other["position"], held.position) > VARIETY_RADIUS:
			continue
		kneeling += 1 if other["stance"] == Posture.Stance.CROUCHED else 0
		standing += 1 if other["stance"] == Posture.Stance.STANDING else 0
	if kneeling > standing:
		chance -= VARIETY_BIAS
	elif standing > kneeling:
		chance += VARIETY_BIAS
	var stance := Posture.Stance.CROUCHED if _rng.randf() < clampf(chance, 0.05, 0.95) else Posture.Stance.STANDING
	var hold := _rng.randf_range(STANCE_HOLD_MIN_SECONDS, STANCE_HOLD_MAX_SECONDS)
	_stance_picks[soldier.entity_id] = {"candidate_id": held.candidate_id, "faction_id": soldier.faction_id,
		"position": held.position, "stance": stance, "until": _clock.tick + roundi(hold * SimulationClock.TICKS_PER_SECOND)}
	return stance


## D117: al descubierto y quieto. Disparando bajo fuego (suprimido), lo más bajo con línea:
## tendido si se ve desde el suelo. Disparando sin presión, rodilla en tierra si tiene línea
## (más firme que de pie). Inmovilizado sin disparar, tendido: pegado al suelo. Si no, de pie.
func _decide_in_open(soldier: Soldier) -> Posture.Stance:
	var fire := soldier.fire_control
	# D127: sin cobertura que lo tape, tendido (y dispara así si desde el suelo tiene línea).
	if _low_profile.has(soldier.entity_id):
		if not fire.is_busy() or fire.line_clear_at(Posture.MUZZLE_HEIGHTS[Posture.Stance.PRONE]):
			return Posture.Stance.PRONE
	if fire.is_busy():
		if soldier.suppression.is_suppressed() and fire.line_clear_at(Posture.MUZZLE_HEIGHTS[Posture.Stance.PRONE]):
			return Posture.Stance.PRONE
		return _lowest_with_line(soldier)
	if soldier.suppression.is_pinned():
		return Posture.Stance.PRONE
	return Posture.Stance.STANDING


func _lowest_with_line(soldier: Soldier) -> Posture.Stance:
	var crouched_muzzle: float = Posture.MUZZLE_HEIGHTS[Posture.Stance.CROUCHED]
	return Posture.Stance.CROUCHED if soldier.fire_control.line_clear_at(crouched_muzzle) else Posture.Stance.STANDING


## Si está en una observación (incorporado a mirar, o levantándose para ello).
func is_observing(soldier: Soldier) -> bool:
	return _observing(soldier)


func _observing(soldier: Soldier) -> bool:
	return _clock.tick < _observe_until.get(soldier.entity_id, -1)


## Si toca empezar una observación; si toca, la empieza (abre la ventana y sortea la próxima).
func _observe_due(soldier: Soldier) -> bool:
	var id := soldier.entity_id
	var now := _clock.tick
	if _observing(soldier):
		return false
	if not _next_observe.has(id):
		_next_observe[id] = now + _interval_ticks(soldier)
	# Quien acaba de recordar a alguien no espera el intervalo tranquilo ya sorteado. El
	# límite es el máximo de alerta en su estado (× 2 suprimido): con el de sin supresión, cada
	# barrido volvía a sortear y aplazaba la observación sin fin.
	var alert_max := roundi(ALERT_INTERVAL_MAX_SECONDS * _suppression_factor(soldier) * SimulationClock.TICKS_PER_SECOND)
	if _alert(soldier) and _next_observe[id] > now + alert_max:
		_next_observe[id] = now + _interval_ticks(soldier)
	if now < _next_observe[id]:
		return false
	_observe_until[id] = now + roundi(OBSERVE_SECONDS * SimulationClock.TICKS_PER_SECOND)
	_next_observe[id] = _observe_until[id] + _interval_ticks(soldier)
	observe_count += 1
	return true


func _alert(soldier: Soldier) -> bool:
	return not soldier.memory.records().is_empty()


func _interval_ticks(soldier: Soldier) -> int:
	var seconds := _rng.randf_range(ALERT_INTERVAL_MIN_SECONDS, ALERT_INTERVAL_MAX_SECONDS) if _alert(soldier) \
		else _rng.randf_range(OBSERVE_INTERVAL_MIN_SECONDS, OBSERVE_INTERVAL_MAX_SECONDS)
	return roundi(seconds * _suppression_factor(soldier) * SimulationClock.TICKS_PER_SECOND)


func _suppression_factor(soldier: Soldier) -> float:
	return SUPPRESSED_INTERVAL_FACTOR if soldier.suppression.is_suppressed() else 1.0


func _probe_clear(space: PhysicsDirectSpaceState3D, candidate: CoverCandidate, eye_height: float) -> bool:
	var from := candidate.position + Vector3.UP * eye_height
	var query := PhysicsRayQueryParameters3D.create(from, from - candidate.normal * PROBE_DISTANCE, WORLD_LAYER_MASK)
	return space.intersect_ray(query).is_empty()
