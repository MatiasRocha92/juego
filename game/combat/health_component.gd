class_name HealthComponent
extends Node

## Única autoridad sobre la salud de su soldado (doc 09, D100). Es un eje propio: no decide
## acciones ni supresión; los demás leen su estado.
## - Con salud: operativo, o herido tras el primer impacto (se mueve más lento).
## - Sin salud, según el perfil del tipo de daño (SeverityProfile): abatido (sangra con
##   plazo), crítico (inconsciente, plazo de 20 s, D109) o, con un perfil explícitamente fatal,
##   muerto. Cada caída abre un episodio con ID.
## - Al vencer el plazo, muerto. Los plazos se miden con el reloj de simulación: si se para,
##   no avanzan. Un daño nuevo nunca mejora el estado ni regala tiempo.
## - RCP (D101): un crítico admite un intento por episodio, que hay que empezar antes del
##   límite (en el límite es tarde). Dura CPR_SECONDS aunque acabe después del límite, y al
##   completarse queda STABILIZED: fuera de combate, sin plazo. Cancelada antes del límite,
##   el crítico muere en el límite original; en el límite o después, en el acto. Quien
##   empieza, completa y cancela es CasualtyCare; aquí solo se validan el estado y los ticks.
## - Tratamiento (D102): un abatido se trata en TREATMENT_SECONDS, que deben acabar
##   estrictamente antes del sangrado (si no da tiempo, no empieza). El sangrado sigue
##   mientras dura: si vence, muere. Completado, STABILIZED. Cancelado, no cura nada. Un daño
##   nuevo lo pasa a crítico y el tratamiento se pierde. El botiquín lo gestiona CasualtyCare.
## - Tratado se levanta (D104): completar el tratamiento de un abatido, o de un estabilizado
##   (tras la RCP), lo deja herido (WOUNDED_MOBILE) con RECOVERED_HEALTH: vuelve a moverse,
##   más lento, y a actuar. La RCP sola sigue dejando STABILIZED (inconsciente, en el suelo).
## - Zonas (JUG-053, D237): un impacto en la cabeza con un perfil `head_is_fatal` (la bala) mata en
##   el acto. En un brazo o una pierna, al capaz le deja una herida (`wounds`) y le quita salud sin
##   bajarla de LIMB_MIN_HEALTH: sola no lo deja fuera de combate. Pierna sin vendar: más lento
##   (LEG_SPEED_FACTOR); vendada, algo (BANDAGED_LEG_SPEED_FACTOR) hasta que lo trate un compañero.
##   Brazo sin vendar: dispara peor (ARM_SPREAD_FACTOR) y recarga más lento (ARM_RELOAD_FACTOR). El
##   tratamiento completo (D104) cura también las heridas.
## - Amputación (JUG-066, D250): la decide ExplosionService y la guarda `amputate`. Un miembro
##   arrancado no vuelve (ni con el tratamiento). Si seguía capaz, queda crítico (perfil «blast»).
## - Curación de un compañero (JUG-055, D239): `dress_wounds` deja todas las heridas curadas
##   (Wound.DRESSED: sin penalización; la venda se sigue viendo). Si solo lo habían herido en los
##   miembros, vuelve a OPERATIONAL (anda y dispara como sano; la salud no sube).

enum State { OPERATIONAL, WOUNDED_MOBILE, DOWNED, CRITICAL, STABILIZED, DEAD }
## JUG-053: una herida en un miembro, abierta o vendada. JUG-055 (D239): DRESSED, curada por un
## compañero (sin penalización).
enum Wound { OPEN, BANDAGED, DRESSED }

const STATE_TEXT: Dictionary = {
	State.OPERATIONAL: "",
	State.WOUNDED_MOBILE: "herido",
	State.DOWNED: "abatido",
	State.CRITICAL: "crítico, inconsciente",
	State.STABILIZED: "estabilizado",
	State.DEAD: "muerto",
}
const WOUNDED_SPEED_FACTOR: float = 0.75
## Duración de la RCP (doc 09: valor de laboratorio; D115: 8 s, antes 3, para que se aprecie).
const CPR_SECONDS: float = 8.0
const TOO_LATE: String = "demasiado tarde: venció el plazo de reanimación"
## Duración del tratamiento del abatido (doc 09: valor de laboratorio).
const TREATMENT_SECONDS: float = 4.0
## Salud con la que se levanta el tratado (D104).
const RECOVERED_HEALTH: float = 30.0
## JUG-053 (D237): las zonas de los miembros y su nombre en el registro.
const LIMB_ZONES: Array[String] = ["arm_left", "arm_right", "leg_left", "leg_right"]
const ZONE_TEXT: Dictionary = {
	"head": "cabeza", "body": "cuerpo", "arm_left": "brazo izquierdo", "arm_right": "brazo derecho",
	"leg_left": "pierna izquierda", "leg_right": "pierna derecha",
}
## Una herida en un miembro no baja la salud de esto.
const LIMB_MIN_HEALTH: float = 1.0
const LEG_SPEED_FACTOR: float = 0.5
const BANDAGED_LEG_SPEED_FACTOR: float = 0.8
const ARM_SPREAD_FACTOR: float = 2.0
const ARM_RELOAD_FACTOR: float = 1.5
const DEFAULT_PROFILE: SeverityProfile = preload("res://content/definitions/combat/severity_bullet.tres")
const PROFILES: Array[SeverityProfile] = [
	preload("res://content/definitions/combat/severity_bullet.tres"),
	# RTS-025: metralla como la bala; la onda dentro del radio letal mata.
	preload("res://content/definitions/combat/severity_fragment.tres"),
	preload("res://content/definitions/combat/severity_blast.tres"),
	# F8-3 (JUG-114, D306): escombro que cae encima; un aplastamiento muy grande mata.
	preload("res://content/definitions/combat/severity_crush.tres"),
	preload("res://content/definitions/combat/severity_test_fatal.tres"),
	# Solo pruebas: la ventana de 5 s de RTS-010, con la que se diseñaron las distancias de test_cpr (D109).
	preload("res://content/definitions/combat/severity_test_short_critical.tres"),
]

signal health_changed(current: float, maximum: float)
signal state_changed(state: State)
## Deja de poder actuar (abatido, crítico o muerto directamente). Una vez por episodio.
signal incapacitated(event: DamageEvent)
## Muerte real; `cause` explica por qué («se desangró», «no fue reanimado», «herida fatal»).
signal died(cause: String)
## JUG-053: cambió alguna herida de un miembro (nueva, vendada o curada).
signal wounds_changed()
## JUG-066 (D250): le arrancaron `zone` (ExplosionService.AMPUTATION_ZONES) por una explosión en
## `origin` (la presentación lanza el trozo desde ahí).
signal amputated(zone: String, origin: Vector3)
## JUG-068 (D252): le llegó un impacto (antes de aplicarlo; también con vida infinita). Solo para
## la presentación (las heridas que se ven).
signal hit_taken(event: DamageEvent)

@export var max_health: float = 100.0

var current: float = 0.0
## Solo laboratorio (JUG-012): evita pérdida de salud; no desactiva impactos ni supresión.
var invulnerable: bool = false
var state: State = State.OPERATIONAL
## "" fuera de un episodio de caída.
var episode_id: String = ""
var bleed_deadline_tick: int = -1
var critical_started_tick: int = -1
var critical_deadline_tick: int = -1
## Por qué se clasificó así el último daño que cambió el estado (registro y depuración).
var last_reason: String = ""
var death_cause: String = ""
## RCP en curso: quién la hace y cuándo acaba (-1 sin RCP). El intento es uno por episodio.
var cpr_rescuer_id: String = ""
var cpr_started_tick: int = -1
var cpr_end_tick: int = -1
var cpr_attempt_used: bool = false
## Tratamiento en curso: quién lo hace y cuándo acaba (-1 sin tratamiento).
var treatment_helper_id: String = ""
var treatment_end_tick: int = -1
## JUG-053 (D237): heridas de los miembros, zona (LIMB_ZONES) → Wound. Solo las escribe este
## componente.
var wounds: Dictionary = {}
## JUG-066 (D250): miembros arrancados, zona → true. Solo los escribe `amputate`.
var amputations: Dictionary = {}
## JUG-055 (D239): lo dejó herido algo más que los miembros (el tronco, o el tratamiento de un
## abatido). Si no, la curación de un compañero lo devuelve a OPERATIONAL.
var _wounded_beyond_limbs: bool = false
var _clock: SimulationClock
var _episode_count: int = 0


func _ready() -> void:
	current = max_health


func setup(clock: SimulationClock) -> void:
	_clock = clock


func is_capable() -> bool:
	return state == State.OPERATIONAL or state == State.WOUNDED_MOBILE


func is_dead() -> bool:
	return state == State.DEAD


func speed_factor() -> float:
	var factor := WOUNDED_SPEED_FACTOR if state == State.WOUNDED_MOBILE else 1.0
	for zone in ["leg_left", "leg_right"]:
		if wounds.has(zone):
			if wounds[zone] == Wound.OPEN:
				factor = minf(factor, LEG_SPEED_FACTOR)
			elif wounds[zone] == Wound.BANDAGED:
				factor = minf(factor, BANDAGED_LEG_SPEED_FACTOR)
	return factor


## JUG-053: dispersión relativa por un brazo herido sin vendar (FireControl).
func aim_factor() -> float:
	return ARM_SPREAD_FACTOR if has_open_arm_wound() else 1.0


## JUG-053: duración relativa de la recarga por un brazo herido sin vendar (WeaponComponent).
func reload_factor() -> float:
	return ARM_RELOAD_FACTOR if has_open_arm_wound() else 1.0


func has_open_arm_wound() -> bool:
	return wounds.get("arm_left", -1) == Wound.OPEN or wounds.get("arm_right", -1) == Wound.OPEN


## JUG-053: la pierna con una herida sin vendar ("leg_left" o "leg_right"), o "".
func open_leg_wound() -> String:
	for zone in ["leg_left", "leg_right"]:
		if wounds.get(zone, -1) == Wound.OPEN:
			return zone
	return ""


## JUG-053: alguna herida (abierta o vendada) que todavía debe tratar un compañero.
func needs_dressing() -> bool:
	for zone: String in wounds:
		if wounds[zone] != Wound.DRESSED:
			return true
	return false


## JUG-055 (D239): necesita que lo cure un compañero: un brazo sin vendar (solo no puede) o una
## pierna ya vendada. Una pierna abierta sola se la venda él mismo antes (SelfAid).
func needs_aid() -> bool:
	if not is_capable():
		return false
	for zone: String in wounds:
		if wounds[zone] == Wound.BANDAGED or (wounds[zone] == Wound.OPEN and zone.begins_with("arm")):
			return true
	return false


## JUG-055 (D239): un compañero cura todas sus heridas (DRESSED). Si solo eran de los miembros,
## vuelve a OPERATIONAL. Devuelve si curó alguna.
func dress_wounds(helper_id: String) -> bool:
	if not is_capable() or not needs_dressing():
		return false
	for zone: String in wounds:
		wounds[zone] = Wound.DRESSED
	wounds_changed.emit()
	if state == State.WOUNDED_MOBILE and not _wounded_beyond_limbs:
		_set_state(State.OPERATIONAL, "curado por %s" % helper_id)
	return true


## JUG-053: venda la herida de `zone` (abierta) si la hay. Devuelve si la vendó.
func bandage(zone: String) -> bool:
	if wounds.get(zone, -1) != Wound.OPEN or state == State.DEAD:
		return false
	wounds[zone] = Wound.BANDAGED
	wounds_changed.emit()
	return true


## JUG-053: cura todas las heridas de los miembros (tratamiento de un compañero).
func heal_wounds() -> void:
	if wounds.is_empty():
		return
	wounds.clear()
	wounds_changed.emit()


## Segundos hasta el plazo en curso (sangrado o ventana crítica), o -1 sin plazo.
func seconds_left() -> float:
	var deadline := _deadline()
	if deadline < 0 or _clock == null:
		return -1.0
	return maxf(0.0, float(deadline - _clock.tick) / SimulationClock.TICKS_PER_SECOND)


## «herido», «abatido (sangra 23 s)», «crítico, inconsciente (4,2 s)», «crítico, en RCP
## (1,2 s)», «estabilizado», «muerto» o "".
func describe() -> String:
	var text: String = STATE_TEXT[state]
	match state:
		State.DOWNED:
			if is_treatment_active():
				text = "abatido, en tratamiento (%.1f s; sangra %d s)" % [treatment_seconds_left(), ceili(seconds_left())]
			else:
				text += " (sangra %d s)" % ceili(seconds_left())
		State.CRITICAL:
			if is_cpr_active():
				text = "crítico, en RCP (%.1f s)" % cpr_seconds_left()
			else:
				text += " (%.1f s)" % seconds_left()
		State.STABILIZED:
			if is_treatment_active():
				text = "estabilizado, en tratamiento (%.1f s)" % treatment_seconds_left()
	return text


func is_cpr_active() -> bool:
	return cpr_end_tick >= 0


## Segundos hasta que termine la RCP en curso, o -1 sin RCP.
func cpr_seconds_left() -> float:
	if not is_cpr_active():
		return -1.0
	return maxf(0.0, float(cpr_end_tick - _now()) / SimulationClock.TICKS_PER_SECOND)


## Por qué no se puede empezar una RCP ahora, o "" si se puede.
func cpr_blocker() -> String:
	if state != State.CRITICAL:
		return "no está en estado crítico"
	if is_cpr_active():
		return "ya recibe RCP de %s" % cpr_rescuer_id
	if cpr_attempt_used:
		return "ya se intentó la RCP en este episodio"
	if _now() >= critical_deadline_tick:
		return TOO_LATE
	return ""


## Empieza la RCP de `rescuer_id` si es válida (`cpr_blocker`); devuelve "" o el motivo.
## Consume el intento del episodio. El límite original no cambia.
func start_cpr(rescuer_id: String) -> String:
	var blocker := cpr_blocker()
	if not blocker.is_empty():
		return blocker
	cpr_attempt_used = true
	cpr_rescuer_id = rescuer_id
	cpr_started_tick = _now()
	cpr_end_tick = cpr_started_tick + roundi(CPR_SECONDS * SimulationClock.TICKS_PER_SECOND)
	return ""


## Si la RCP en curso ya cumplió su duración, estabiliza. Devuelve si lo hizo.
func complete_cpr() -> bool:
	if state != State.CRITICAL or not is_cpr_active() or _now() < cpr_end_tick:
		return false
	var rescuer_id := cpr_rescuer_id
	_clear_cpr()
	bleed_deadline_tick = -1
	critical_deadline_tick = -1
	_set_state(State.STABILIZED, "RCP completada por %s" % rescuer_id)
	return true


func is_treatment_active() -> bool:
	return treatment_end_tick >= 0


## Segundos hasta que termine el tratamiento en curso, o -1 sin tratamiento.
func treatment_seconds_left() -> float:
	if not is_treatment_active():
		return -1.0
	return maxf(0.0, float(treatment_end_tick - _now()) / SimulationClock.TICKS_PER_SECOND)


## Por qué no se puede empezar a tratarlo ahora, o "" si se puede.
func treatment_blocker() -> String:
	if state == State.CRITICAL:
		return "está crítico: necesita RCP"
	if state != State.DOWNED and state != State.STABILIZED:
		return "no está abatido"
	if is_treatment_active():
		return "ya lo trata %s" % treatment_helper_id
	if state == State.DOWNED and _now() + _treatment_ticks() >= bleed_deadline_tick:
		return "no da tiempo a tratarlo antes de que se desangre"
	return ""


## Empieza el tratamiento de `helper_id` si es válido (`treatment_blocker`); "" o el motivo.
func start_treatment(helper_id: String) -> String:
	var blocker := treatment_blocker()
	if not blocker.is_empty():
		return blocker
	treatment_helper_id = helper_id
	treatment_end_tick = _now() + _treatment_ticks()
	return ""


## Si el tratamiento en curso ya cumplió su duración, lo levanta herido con RECOVERED_HEALTH
## (D104). Devuelve si lo hizo. El sangrado se resuelve antes en el mismo tick
## (`_physics_process` corre antes que CasualtyCare): si venció, ya está muerto y no se levanta.
func complete_treatment() -> bool:
	if state != State.DOWNED and state != State.STABILIZED or not is_treatment_active() or _now() < treatment_end_tick:
		return false
	var helper_id := treatment_helper_id
	_clear_treatment()
	bleed_deadline_tick = -1
	heal_wounds()
	_wounded_beyond_limbs = true
	current = minf(RECOVERED_HEALTH, max_health)
	health_changed.emit(current, max_health)
	_set_state(State.WOUNDED_MOBILE, "tratado por %s" % helper_id)
	return true


## Termina el tratamiento sin curar nada.
func cancel_treatment() -> void:
	_clear_treatment()


func _treatment_ticks() -> int:
	return roundi(TREATMENT_SECONDS * SimulationClock.TICKS_PER_SECOND)


## Termina la RCP sin curar; el intento queda gastado. En el límite o después, muere ya.
func cancel_cpr(reason: String) -> void:
	if not is_cpr_active():
		return
	_clear_cpr()
	if state == State.CRITICAL and _now() >= critical_deadline_tick:
		death_cause = "no fue reanimado (RCP interrumpida: %s)" % reason
		_set_state(State.DEAD, death_cause)
		died.emit(death_cause)


## JUG-066 (D250): le arranca `zone` por una explosión en `origin`. Con vida infinita (laboratorio)
## también: lo que se prueba es el efecto. Si seguía capaz, queda crítico. Devuelve si era nueva.
func amputate(zone: String, origin: Vector3) -> bool:
	if amputations.has(zone):
		return false
	amputations[zone] = true
	if is_capable() and not invulnerable:
		var profile := profile_for("blast")
		_clear_treatment()
		_episode_count += 1
		cpr_attempt_used = false
		episode_id = "%s-EP%d" % [get_parent().name, _episode_count]
		current = 0.0
		health_changed.emit(current, max_health)
		_enter_critical(profile, -1, "amputación (%s): crítico, %d s" % [zone, roundi(profile.critical_window_seconds)])
		var event := DamageEvent.new()
		event.target_id = get_parent().name
		event.damage_type = "blast"
		event.impact_position = origin
		event.severity_reason = last_reason
		incapacitated.emit(event)
	amputated.emit(zone, origin)
	return true


static func profile_for(damage_type: String) -> SeverityProfile:
	for profile in PROFILES:
		if profile.damage_type == damage_type:
			return profile
	return DEFAULT_PROFILE


## Aplica el daño del evento, clasifica y devuelve el daño efectivo. Llamar solo desde
## DamageService, que ya descarta los eventos repetidos.
func apply_damage(event: DamageEvent) -> float:
	if state != State.DEAD:
		hit_taken.emit(event)
	if invulnerable:
		event.severity_profile_id = profile_for(event.damage_type).profile_id
		event.severity_reason = "soldado de prueba: vida infinita"
		return 0.0
	if state == State.DEAD:
		return 0.0
	var profile := profile_for(event.damage_type)
	event.severity_profile_id = profile.profile_id
	var zone: String = ZONE_TEXT.get(event.hit_zone, "cuerpo")
	# JUG-053 (D237): en un miembro, al capaz, una herida que sola no lo deja fuera de combate.
	if event.hit_zone in LIMB_ZONES and is_capable():
		var limb := maxf(0.0, minf(event.amount, current - LIMB_MIN_HEALTH))
		current -= limb
		health_changed.emit(current, max_health)
		wounds[event.hit_zone] = Wound.OPEN
		wounds_changed.emit()
		event.severity_reason = "%s: herido" % zone
		if state == State.OPERATIONAL:
			_set_state(State.WOUNDED_MOBILE, event.severity_reason)
		return limb
	var head_fatal := event.hit_zone == "head" and profile.head_is_fatal
	var effective := minf(event.amount, current)
	var overkill := event.amount - current
	current -= effective
	if head_fatal:
		effective += current
		current = 0.0
	health_changed.emit(current, max_health)
	if current > 0.0:
		_wounded_beyond_limbs = true
		if state == State.OPERATIONAL:
			event.severity_reason = "%s: herido" % zone
			_set_state(State.WOUNDED_MOBILE, event.severity_reason)
		return effective
	if head_fatal or profile.fatal_overkill >= 0.0 and overkill >= profile.fatal_overkill:
		event.severity_reason = "%s: herida fatal (perfil %s)" % [zone, profile.profile_id]
		var was_capable := is_capable()
		# Un perfil fatal durante la RCP la cancela (doc 09).
		_clear_cpr()
		_clear_treatment()
		_set_state(State.DEAD, event.severity_reason)
		if was_capable:
			incapacitated.emit(event)
		death_cause = "herida fatal"
		died.emit(death_cause)
		return effective
	match state:
		State.OPERATIONAL, State.WOUNDED_MOBILE, State.STABILIZED:
			# El tratamiento de un estabilizado se pierde con el daño nuevo (D104).
			_clear_treatment()
			var critical := (event.hit_zone == "head" and profile.head_is_critical) or overkill >= profile.critical_overkill
			_episode_count += 1
			cpr_attempt_used = false
			episode_id = "%s-EP%d" % [get_parent().name, _episode_count]
			if critical:
				event.severity_reason = "%s: crítico, %d s" % [zone, roundi(profile.critical_window_seconds)]
				_enter_critical(profile, -1, event.severity_reason)
			else:
				bleed_deadline_tick = _now() + roundi(profile.downed_bleed_seconds * SimulationClock.TICKS_PER_SECOND)
				event.severity_reason = "%s: abatido, sangra %d s" % [zone, roundi(profile.downed_bleed_seconds)]
				_set_state(State.DOWNED, event.severity_reason)
			incapacitated.emit(event)
		State.DOWNED:
			# Empeora sin regalar tiempo: el límite crítico no pasa del de sangrado.
			# El tratamiento en curso se pierde (D102).
			_clear_treatment()
			event.severity_reason = "%s: de abatido a crítico" % zone
			_enter_critical(profile, bleed_deadline_tick, event.severity_reason)
		State.CRITICAL:
			event.severity_reason = "%s: sigue crítico" % zone
	return effective


func _enter_critical(profile: SeverityProfile, cap_tick: int, reason: String) -> void:
	critical_started_tick = _now()
	critical_deadline_tick = critical_started_tick + roundi(profile.critical_window_seconds * SimulationClock.TICKS_PER_SECOND)
	if cap_tick >= 0:
		critical_deadline_tick = mini(critical_deadline_tick, cap_tick)
	_set_state(State.CRITICAL, reason)


func _physics_process(_delta: float) -> void:
	var deadline := _deadline()
	# Una RCP empezada a tiempo puede acabar después del límite (doc 09).
	if deadline < 0 or _clock == null or _clock.tick < deadline or is_cpr_active():
		return
	death_cause = "se desangró" if state == State.DOWNED else "no fue reanimado"
	_set_state(State.DEAD, death_cause)
	died.emit(death_cause)


func _deadline() -> int:
	match state:
		State.DOWNED:
			return bleed_deadline_tick
		State.CRITICAL:
			return critical_deadline_tick
	return -1


func _clear_treatment() -> void:
	treatment_helper_id = ""
	treatment_end_tick = -1


func _clear_cpr() -> void:
	cpr_rescuer_id = ""
	cpr_started_tick = -1
	cpr_end_tick = -1


func _set_state(new_state: State, reason: String) -> void:
	state = new_state
	last_reason = reason
	state_changed.emit(state)


func _now() -> int:
	return _clock.tick if _clock != null else 0
