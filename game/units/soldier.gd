class_name Soldier
extends CharacterBody3D

## Soldado provisional (cápsula): identidad, selección, salud, postura y una orden en curso cada vez,
## de movimiento (Locomotion) o de fuego (FireControl: atacar o suprimir). Empezar una
## cierra la otra.

signal order_finished(entity_id: String, outcome: OrderOutcome.Kind)
signal shot_fired(from: Vector3, to: Vector3)
## Queda fuera de combate (abatido, crítico o muerto): ya no se mueve ni dispara (D100).
signal went_down(entity_id: String, killer_id: String)
## Muerte real (el plazo venció o una herida fatal); `cause` lo explica.
signal died(entity_id: String, cause: String)
## Vuelve a poder actuar tras el tratamiento (D104): de pie, herido.
signal got_up(entity_id: String)

## Alturas de pie. Las del momento dependen de la postura: `get_*_point()` (D087).
## JUG-072 (D257): caída del cuerpo cuando no pisa suelo (m/s², y tope en m/s). La marcha es
## horizontal y sólo baja pegándose al suelo; al dejar por un costado la rampa de una escalera el
## suelo queda más abajo y se quedaba flotando.
const FALL_ACCELERATION: float = 9.8
const MAX_FALL_SPEED: float = 8.0
## Con suelo a menos de esto (m) debajo ya cuenta como apoyado.
const GROUNDED_GAP: float = 0.05
const BODY_HEIGHT: float = 1.8
const BODY_RADIUS: float = 0.35
const MUZZLE_HEIGHT: float = 1.5
## Altura del pecho: a donde se apunta y desde donde se comprueba la línea de tiro.
const AIM_HEIGHT: float = 1.1
const EYE_HEIGHT: float = 1.6
const HEAD_HEIGHT: float = 1.7
const FACTION_COLORS: Dictionary = {
	"A": Color(0.3, 0.45, 0.75),
	"B": Color(0.75, 0.3, 0.28),
}
## Con alto el fuego no dispara ni se asoma por su cuenta; sí cumple un ataque ordenado.
enum FireStance { FIRE_AT_WILL, HOLD_FIRE }
## Atención en curso (D107): el rescatista agarra, arrastra, hace RCP o trata; el herido es
## arrastrado. Acercarse corriendo es NONE (se ve como correr).
## BANDAGE (JUG-054): se venda él mismo una pierna (SelfAid).
enum CareActivity { NONE, GRIP, DRAG, CPR, TREAT, DRAGGED, BANDAGE }

const DEAD_COLOR: Color = Color(0.25, 0.25, 0.25)
## Indicador bajo el cuerpo de quien está abatido, crítico o estabilizado (doc 09: postura e indicador).
const DOWNED_MARKER_COLOR: Color = Color(1.0, 0.55, 0.1)
const CRITICAL_MARKER_COLOR: Color = Color(0.9, 0.1, 0.1)
const STABILIZED_MARKER_COLOR: Color = Color(0.2, 0.75, 0.35)
const MARKER_RADIUS: float = 0.9
## Ancho del anillo (D109: solo el contorno).
const MARKER_WIDTH: float = 0.12
## D114: lo que tarda en pasar el fusil de la espalda a las manos (la animación `sling` al revés).
const UNSLING_SECONDS: float = 23.0 / 24.0
## D115: lo que tarda en colgárselo (la animación `sling`); antes de arrastrar lo espera CasualtyCare.
const SLING_SECONDS: float = 23.0 / 24.0
## Lo que hace con el fusil a la espalda (D114).
const SLUNG_ACTIVITIES: Array[CareActivity] = [CareActivity.GRIP, CareActivity.DRAG, CareActivity.CPR,
	CareActivity.TREAT]
## JUG-052 (D236): hacia dónde cae el tronco al quedar fuera de combate, según el soldado
## (repetible por su ID): (costado derecho, frente). Antes en SoldierVisual (D233).
const COLLAPSE_DIRECTIONS: Array[Vector2] = [Vector2(0, 1), Vector2(0, 1), Vector2(0, -1), Vector2(1, 0.3), Vector2(-1, 0.3)]
const FIRE_STANCE_TEXT: Dictionary = {
	FireStance.FIRE_AT_WILL: "fuego a discreción",
	FireStance.HOLD_FIRE: "alto el fuego",
}

## JUG-072: velocidad de caída y si ya se posó (ver `_fall`).
var _fall_speed: float = 0.0
var _landed: bool = false
var entity_id: String = ""
var definition_id: String = "infantry_provisional"
var faction_id: String = ""
## JUG-301: nombre y jerarquía (IdentityService); null si su bando no tiene datos.
var identity: SoldierIdentity
## JUG-037 (D220): parado ante una puerta cerrada de su ruta, dándole la patada o esperando a
## que la tumbe un compañero. Lo pone y lo quita DoorBreaching; conserva la orden (como `held`).
var door_hold: bool = false
## JUG-074 (D263): esperando a que explote la granada de otro equipo de la orden, para no cruzar
## su alcance al descubierto. Lo pone y lo quita RoomClearing; conserva la orden (como `held`).
var blast_hold: bool = false
## JUG-077 (F6-7): hacia dónde vigila parado mientras no sabe de ningún enemigo (INF: a ningún
## sitio). Lo pone el dispatcher al defender un edificio (la entrada que cubre su puesto) y lo
## borra con cualquier otra orden que no se dé a sí mismo; lo aplica AutonomousCover.
var watch_point: Vector3 = Vector3.INF
## Lo que el soldado sabe de los enemigos. Solo lo escribe PerceptionService.
var memory := ThreatMemory.new()
## Presión de los disparos que le pasan cerca. Solo la escribe SuppressionService.
var suppression := SuppressionState.new()
## Solo la escribe CommandDispatcher (orden SET_FIRE_STANCE).
var fire_stance: FireStance = FireStance.FIRE_AT_WILL
## Compañero al que va a reanimar o reanima, o "". Solo lo escribe CasualtyCare (D101).
var care_victim_id: String = ""
## Qué hace en una atención, para la presentación (D107). Solo lo escribe CasualtyCare.
var care_activity: CareActivity = CareActivity.NONE
## JUG-054 (D238): la pierna que se está vendando él mismo («leg_left» o «leg_right»), o "". Solo
## lo escribe SelfAid.
var bandaging_zone: String = ""
## JUG-056 (D240): en qué va el vendaje propio, para la presentación (la lógica no lo lee). Solo
## lo escribe SelfAid. DOWN: tendiéndose (la postura va hacia PRONE); SETTLE: de costado, sube la
## rodilla y deja el fusil; WRAP: la venda. `bandage_progress`: parte hecha de SETTLE o WRAP (0–1).
enum BandageStage { NONE, DOWN, SETTLE, WRAP }
var bandage_stage: BandageStage = BandageStage.NONE
var bandage_progress: float = 0.0
## Empezó ya tendido (SETTLE sale de `prone_idle`; si no, sigue al tenderse).
var bandage_from_prone: bool = false
## JUG-055 (D239): curación de un compañero. En quien cura, el herido (`aid_patient_id`); en el
## herido, quién lo cura (`aid_helper_id`). Solo los escribe BuddyAid.
var aid_patient_id: String = ""
var aid_helper_id: String = ""
## Presentación (la lógica no los lee; solo BuddyAid): qué hace quien cura (TREAT mientras cura) y,
## en el herido, la parte hecha de la curación (0–1).
var aid_activity: CareActivity = CareActivity.NONE
var aid_progress: float = 0.0
## JUG-052 (D236): arrastrado por las piernas (si no, por el chaleco), para la presentación. Solo
## lo escribe CasualtyCare.
var dragged_by_legs: bool = false
## Abatido que agita el brazo pidiendo ayuda (D110). Solo lo escribe HelpCalls.
var help_gesture: bool = false
## JUG-052 (D236): tendido, hacia dónde tiene la cabeza (de la cadera a la cabeza, en el plano,
## unitario). Lo pone Soldier al caer (hacia donde cae el tronco) y lo cambia DragRelation al
## arrastrarlo. La presentación hace que el cuerpo lo siga; la lógica no lee el cuerpo.
var lying_head: Vector3 = Vector3.FORWARD
## Botiquín (D102). Solo lo usa CasualtyCare.
var supplies := MedicalSupplies.new()
## JUG-042 (D226): granadas de mano que lleva (las lanza `RoomClearing` en la entrada agresiva).
var grenades: int = GrenadeService.CARRIED
## JUG-061 (D245): granadas de humo (las lanza el apoyo exterior de una entrada, EntrySupport).
var smoke_grenades: int = SmokeService.CARRIED
## JUG-062 (D246): dónde asoma la mano al lanzar una granada por el canto de una abertura
## (CornerThrow); INF si no lanza. La escriben RoomClearing y EntrySupport; la presentación lleva
## ahí el brazo izquierdo.
var throw_hand: Vector3 = Vector3.INF
## Tras el tratamiento: levantarse, ir hasta el fusil y recogerlo (D111, D112). Solo la
## avanza Soldier.
var recovery := SoldierRecovery.new()
## JUG-066 (D250, M4-H): derribo y aturdimiento por la onda de una explosión. Lo decide
## ExplosionService (`knock_down`, `stagger`) y solo lo avanza Soldier.
var concussion := Concussion.new()
## JUG-067: al reincorporarse tras un derribo, se mueve como mucho esto hasta donde quedó el cuerpo (m).
const KNOCK_REST_REACH: float = 1.5
## D114: lleva el fusil colgado a la espalda. Se lo cuelga al empezar a agarrar, arrastrar,
## reanimar o tratar y lo descuelga cuando acaba la atención (`care_victim_id` vacío); desde
## entonces tarda UNSLING_SECONDS en tenerlo en las manos, sin moverse ni disparar. Solo lo
## escribe Soldier, a partir de lo que escribe CasualtyCare.
var weapon_slung: bool = false
var _weapon_ready_tick: int = -1
## Barrida con el arma al avanzar (D131): desvío de la mirada respecto al cuerpo.
var scan: ScanSweep
## Asomarse inclinado por el canto de una cobertura (D134). Solo lo escribe Lean.
var lean: Lean
## D139: toca el hombro de `tap_target_id` (quien sale primero de la fila en una pared) hasta
## `tap_until_tick`: la señal de que puede salir. Lo escribe BoundingAdvance (`tap_shoulder`).
var tap_target_id: String = ""
var tap_until_tick: int = -1
## JUG-082 (D269): le dispararon y se gira hacia donde oyó los tiros (FireReaction, único escritor):
## hasta qué tick y hacia dónde (plano). Mientras dura, nadie más lo gira salvo el fuego.
var alert_until_tick: int = -1
## F6-5 (D277): moral, de 0 a 1. Solo la escribe MoraleService.
var morale: float = 1.0
## F6-6 (D278): se ha rendido: no dispara, no acepta órdenes y nadie le ataca. Solo lo escribe
## BreakResponse; no se deshace.
var surrendered: bool = false
## JUG-084 (D271): se ha apartado para dejar pasar y volverá a su sitio (GiveWayService, único
## escritor). Mientras, CoverService le guarda el puesto reservado.
var giving_way: bool = false
var alert_direction: Vector3 = Vector3.ZERO
var _clock: SimulationClock
var _body_material := StandardMaterial3D.new()
var _visual: SoldierVisual
var _marker: MeshInstance3D
var _marker_material := StandardMaterial3D.new()
## Capa de colisión con la que se crea: la recupera al levantarse (D104).
var _default_collision_layer: int = 0
## D134: el tronco inclinado (solo con la inclinación) y la inclinación con la que se ajustó
## el cuerpo físico la última vez (-1: derecho, con la cápsula entera).
var _torso_collision: CollisionShape3D
var _lean_body_amount: float = -1.0

@onready var selection_ring: MeshInstance3D = $SelectionRing
@onready var body_mesh: MeshInstance3D = $Body
@onready var visor: MeshInstance3D = $Visor
@onready var locomotion: Locomotion = $Locomotion
@onready var agent: NavigationAgent3D = $NavigationAgent3D
@onready var health: HealthComponent = $Health
@onready var weapon: WeaponComponent = $Weapon
@onready var fire_control: FireControl = $FireControl
@onready var posture: Posture = $Posture
@onready var _collision: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	_body_material.albedo_color = FACTION_COLORS.get(faction_id, Color.WHITE)
	body_mesh.material_override = _body_material
	# La forma es un subrecurso de la escena, compartido entre instancias: cada soldado
	# necesita la suya para cambiar de altura con la postura.
	_collision.shape = _collision.shape.duplicate()
	_default_collision_layer = collision_layer
	posture.stance_changed.connect(_on_stance_changed)
	locomotion.move_finished.connect(_emit_order_finished)
	fire_control.attack_finished.connect(_emit_order_finished)
	fire_control.shot_fired.connect(shot_fired.emit)
	health.incapacitated.connect(_on_incapacitated)
	health.state_changed.connect(_on_health_state_changed)
	health.died.connect(_on_dead)
	scan = ScanSweep.new()
	scan.name = "ScanSweep"
	add_child(scan)
	scan.setup(self)
	lean = Lean.new()
	lean.name = "Lean"
	add_child(lean)
	_torso_collision = CollisionShape3D.new()
	_torso_collision.name = "TorsoCollision"
	var torso := CapsuleShape3D.new()
	torso.radius = Lean.TORSO_RADIUS
	_torso_collision.shape = torso
	_torso_collision.disabled = true
	add_child(_torso_collision)
	_visual = SoldierVisual.new()
	_visual.name = "SoldierVisual"
	add_child(_visual)
	if _visual.setup(self):
		body_mesh.visible = false
		visor.visible = false


## Conecta el soldado a los servicios de combate de su batalla.
func setup_combat(clock: SimulationClock, damage: DamageService, rng_seed: int) -> void:
	_clock = clock
	locomotion.weapon = weapon
	health.setup(clock)
	weapon.setup(clock)
	posture.setup(clock)
	lean.setup(clock)
	scan.setup(self, clock)
	fire_control.setup(clock, damage, rng_seed)


## Puede actuar: operativo o herido (D100). Abatido, crítico y muerto, no.
func is_capable() -> bool:
	return health.is_capable()


func is_dead() -> bool:
	return health.is_dead()


## JUG-258: el vehículo en el que va sentado (null afuera; lo escribe VehicleCrew) y el grupo de desembarco que lo
## conduce afuera (null si no; lo escribe VehicleDismountGroup). Adentro, los servicios lo ignoran (no ve ni lo ven, no
## oye, no lo suprimen, no rescata ni lo rescatan desde afuera) y no acepta órdenes.
var aboard_vehicle: Node3D = null
var vehicle_group: Node = null


func is_aboard() -> bool:
	return aboard_vehicle != null and is_instance_valid(aboard_vehicle)


## JUG-298: tratado dentro de un vehículo: se pone de pie recién al bajar (`leave_vehicle`).
var _rises_on_exit: bool = false


## Lo suben tendido a un vehículo: el cuerpo deja de ser un muñeco suelto y su fusil va con él.
func board_lying() -> void:
	if _visual != null and _visual.is_inside_tree():
		_visual.settle_aboard()


## Ya afuera (lo llama VehicleCrew): el que subió tendido y fue tratado adentro se levanta.
func leave_vehicle() -> void:
	if _rises_on_exit:
		_rises_on_exit = false
		_get_up()


## Tic del reloj de simulación (−1 sin combate preparado). JUG-257: el grupo de desembarco compara contra él lo que
## recuerda el soldado del enemigo.
func sim_tick() -> int:
	return _clock.tick if _clock != null else -1


## JUG-082 (D269): se está girando hacia unos disparos que oyó (FireReaction).
func is_alerted() -> bool:
	return _clock != null and _clock.tick < alert_until_tick


## Se está levantando, va a por su fusil o lo recoge tras el tratamiento (D111, D112) o tras
## un derribo (JUG-066), o está en el suelo por la onda.
func is_recovering() -> bool:
	return is_capable() and (recovery.is_active() or concussion.holds())


## JUG-066 (D250): la onda lo derriba: lo empuja `push` (m, en el plano) sin atravesar nada, cae,
## suelta el fusil si `drops_weapon` y queda aturdido `seconds`. Mientras está en el suelo la orden
## espera y no dispara (`is_recovering`). Saltando un obstáculo, atendiendo a alguien o atendido
## (el trabajo no se corta) solo se tambalea.
## JUG-067 (D251): pierde la orden de moverse y queda tendido «a propósito» (Posture.knocked_prone):
## se reincorpora cuerpo a tierra y sólo se levanta con una orden nueva.
func knock_down(push: Vector3, seconds: float, drops_weapon: bool) -> void:
	if not is_capable() or _clock == null:
		return
	if locomotion.is_traversing() or is_tending() or care_activity != CareActivity.NONE:
		stagger(seconds)
		return
	recovery.cancel()
	posture.cancel_dive()
	lean.cancel_now()
	weapon.clear_readiness()
	weapon.cancel_reload()
	locomotion.stop(OrderOutcome.Kind.CANCELLED)
	concussion.knock_down(_clock.tick, push, seconds, drops_weapon)
	posture.knocked_prone()
	_update_lean_body()
	if _visual != null and _visual.is_inside_tree():
		_visual.play_knockdown(push, drops_weapon)


## JUG-066 (D250): la onda lo aturde sin tirarlo durante `seconds`.
func stagger(seconds: float) -> void:
	if is_capable() and _clock != null:
		concussion.stagger(_clock.tick, seconds)


## JUG-067 (D251): termina de estar quieto en el suelo y se reincorpora cuerpo a tierra. Pasa a
## donde quedó el cuerpo (lo mide la presentación, como el sitio para recoger el fusil, D112), sin
## atravesar nada y mirando hacia donde tiene la cabeza; así la pose tendida empieza sobre el
## cuerpo caído y no se desliza.
func _knock_to_prone(delta: float) -> void:
	if _visual == null or not _visual.is_inside_tree():
		return
	var rest := _visual.knockdown_rest()
	if rest.is_empty():
		return
	var offset := GroundMath.flat(rest["position"] - global_position).limit_length(KNOCK_REST_REACH)
	if offset.length() > 0.01:
		velocity = offset / delta
		move_and_slide()
		velocity = Vector3.ZERO
	face(rest["facing"])
	_visual.play_knock_rise(rest["face_up"])


## D139: toca el hombro de `target` durante `seconds` (lo pide BoundingAdvance).
func tap_shoulder(target: Soldier, seconds: float) -> void:
	tap_target_id = target.entity_id
	tap_until_tick = _clock.tick + roundi(seconds * SimulationClock.TICKS_PER_SECOND) if _clock != null else -1


func is_tapping() -> bool:
	return is_capable() and _clock != null and _clock.tick < tap_until_tick and not locomotion.is_moving


## Pasando el fusil de la espalda a las manos tras una atención (D114).
func is_readying_weapon() -> bool:
	return is_capable() and _clock != null and _clock.tick < _weapon_ready_tick


## Antes que sus hijos (Locomotion, FireControl): mientras se recupera o empuña el fusil que
## llevaba a la espalda, o se levanta del suelo para moverse (D117), la orden espera. D134:
## con una orden de moverse, primero deja de asomarse (y la orden espera a que esté derecho).
func _physics_process(delta: float) -> void:
	if _clock != null and is_capable() and concussion.is_active():
		# JUG-067: el fusil lo recoge sin supresión, o antes si le ordenan moverse.
		var stood := global_position
		var event := concussion.step(self, _clock.tick, delta, not suppression.is_suppressed() or locomotion.is_moving)
		if event == Concussion.Event.TO_PRONE:
			_knock_to_prone(delta)
		elif event == Concussion.Event.PICKUP and _visual != null and _visual.is_inside_tree():
			_visual.play_prone_pickup()
		# JUG-319: la onda lo sacó de donde pisaba (al borde de una trinchera): cae hasta el fondo, no queda en el aire.
		if not _ground_dirty and not global_position.is_equal_approx(stood):
			ground_changed()
	locomotion.concussion_factor = concussion.speed_factor()
	if _clock != null and is_capable() and recovery.is_active():
		recovery.step(self, _clock.tick, delta)
	_update_weapon_sling()
	if locomotion.is_moving and lean.is_active():
		lean.stop()
	elif locomotion.is_moving and posture.stance != Posture.Stance.STANDING and not posture.is_rising_to_move() \
			and not concussion.holds():
		# Acaba de enderezarse con una orden de moverse pendiente (Posture no cambia mientras se
		# inclina): se levanta antes de soltar la marcha, no da un paso de rodillas.
		posture.stand_for_move()
	locomotion.held = is_recovering() or is_readying_weapon() or posture.is_rising_to_move() or lean.is_active() \
			or door_hold or blast_hold
	_update_lean_body()
	_fall(delta)


## JUG-072: si el último movimiento lo dejó sin suelo (en pie, sin saltar), baja hasta tocarlo.
## `is_on_floor` lo pone `move_and_slide`; tras posarse con `move_and_collide` no se vuelve a
## mirar hasta que se mueva otra vez. JUG-117: mientras anda se sigue mirando (bajando una rampa
## tras un escalón, `move_and_slide` ya no lo pegaba al suelo y se quedaba flotando), y al posarse
## se pega al suelo (`apply_floor_snap`) para que el paso siguiente lo siga.
## JUG-119: el suelo bajo sus pies cambió; hasta posarse otra vez no vale is_on_floor().
var _ground_dirty: bool = false


func _fall(delta: float) -> void:
	if _ground_dirty and is_capable() and not locomotion.is_traversing():
		# JUG-119: el suelo cambió bajo sus pies: is_on_floor() es del último movimiento y no vale.
		if test_move(global_transform, Vector3.DOWN * GROUNDED_GAP):
			_ground_dirty = false
			_landed = true
			return
	elif is_on_floor() or locomotion.is_traversing() or not is_capable():
		_fall_speed = 0.0
		_landed = false
		return
	if _landed and not locomotion.is_moving and not _ground_dirty:
		return
	# Ya apoyado (recién aparecido o quieto desde siempre): no se toca su altura.
	if _fall_speed == 0.0 and not _ground_dirty and test_move(global_transform, Vector3.DOWN * GROUNDED_GAP):
		_landed = true
		return
	_fall_speed = minf(_fall_speed + FALL_ACCELERATION * delta, MAX_FALL_SPEED)
	var hit := move_and_collide(Vector3.DOWN * _fall_speed * delta)
	if hit != null and hit.get_normal().dot(Vector3.UP) > 0.7:
		_fall_speed = 0.0
		_landed = true
		_ground_dirty = false
		apply_floor_snap()


## JUG-119: el suelo bajo sus pies cambió (se cavó una etapa de la trinchera en la que está, o desapareció):
## vuelve a buscarlo aunque esté quieto (`_fall` no mira mientras está posado y parado).
func ground_changed() -> void:
	_landed = false
	_fall_speed = 0.0
	_ground_dirty = true


func _update_weapon_sling() -> void:
	if SLUNG_ACTIVITIES.has(care_activity):
		weapon_slung = true
	elif weapon_slung and care_victim_id.is_empty():
		weapon_slung = false
		if _clock != null:
			_weapon_ready_tick = _clock.tick + roundi(UNSLING_SECONDS * SimulationClock.TICKS_PER_SECOND)


## Boca del fusil tal como se ve, si lo tiene en la mano; si no, INF (D112: de ahí sale la
## trazadora del disparo).
func visual_muzzle_point() -> Vector3:
	return _visual.muzzle_point() if _visual != null and _visual.is_inside_tree() else Vector3.INF


## Su presentación (otros SoldierVisual: el fusil del herido que arrastra), o null.
func visual() -> SoldierVisual:
	return _visual


## Pecho del modelo tal como se ve (presentación; el arrastre lo usa para dibujar la cinta),
## o INF sin modelo.
func visual_handle_point() -> Vector3:
	return _visual.handle_point() if _visual != null and _visual.is_inside_tree() else Vector3.INF


func set_selected(value: bool) -> void:
	selection_ring.visible = value


func is_selected() -> bool:
	return selection_ring.visible


## D134: asomado, los puntos del tronco se desplazan con la inclinación (`Lean.displacement`).
func get_center() -> Vector3:
	return global_position + Vector3.UP * posture.body_height() * 0.5 + lean.displacement(&"hips")


func get_muzzle_point() -> Vector3:
	return global_position + Vector3.UP * posture.muzzle_height() + lean.displacement(&"muzzle")


func get_aim_point() -> Vector3:
	return global_position + Vector3.UP * posture.aim_height() + lean.displacement(&"aim")


func get_eye_point() -> Vector3:
	return global_position + Vector3.UP * posture.eye_height() + lean.displacement(&"eye")


func get_head_point() -> Vector3:
	return global_position + Vector3.UP * posture.head_height() + lean.displacement(&"head")


## Dirección horizontal a la que mira (el visor oscuro marca el frente).
func get_facing() -> Vector3:
	return GroundMath.flat(-global_basis.z).normalized()


## Hacia dónde mira (D131): el frente del cuerpo desviado por la barrida al avanzar. Es lo
## que usan la percepción y las señales; el cuerpo (y el fuego) siguen en `get_facing`.
func get_look_direction() -> Vector3:
	var facing := get_facing()
	return facing.rotated(Vector3.UP, scan.yaw) if scan != null else facing


## Gira el cuerpo hacia `direction`. Lo llaman Locomotion al moverse y FireControl al
## apuntar, que nunca están activos a la vez (D035), AutonomousCover al vigilar sin orden
## en curso (D052) y el laboratorio al colocarlo.
func face(direction: Vector3) -> void:
	var flat := GroundMath.flat(direction)
	if flat.length() > 0.01:
		rotation.y = GroundMath.yaw_toward(flat)


func move_to(destination: Vector3, arrive_distance: float = Locomotion.ARRIVE_DISTANCE,
		speed: float = Locomotion.MOVE_SPEED, approach: Vector3 = Vector3.INF, depart: Vector3 = Vector3.INF) -> void:
	fire_control.cancel(OrderOutcome.Kind.SUPERSEDED)
	lean.stop()
	posture.stand_for_move()
	locomotion.move_to(destination, arrive_distance, speed * health.speed_factor(), approach, depart)
	locomotion.gait = Locomotion.gait_for(speed)
	# Si la orden llega después de _physics_process en este tick, que no dé ya un paso.
	locomotion.held = locomotion.held or posture.is_rising_to_move() or lean.is_active() or door_hold or blast_hold
	# Publicar la guardia después de resolver si el cuerpo puede salir, antes de otra orden.
	weapon.begin_march()


## D171: si iba en marcha, frena en unos pasos (aquí y en `suppress` y `stop`).
func attack(target: Soldier) -> void:
	locomotion.stop(OrderOutcome.Kind.SUPERSEDED, true)
	fire_control.attack(target)


## Fuego de supresión sobre la zona de `ground_point` hasta `until_tick`.
func suppress(ground_point: Vector3, until_tick: int, through_walls: bool = false) -> void:
	locomotion.stop(OrderOutcome.Kind.SUPERSEDED, true)
	fire_control.suppress(ground_point, until_tick, through_walls)


func stop() -> void:
	locomotion.stop(OrderOutcome.Kind.CANCELLED, true)
	fire_control.cancel(OrderOutcome.Kind.CANCELLED)
	fire_control.stop_fire_on_move()


## D174: movimiento residual con colisiones, postura rápida y estabilidad por separado.
func dive() -> void:
	fire_control.cancel(OrderOutcome.Kind.SUPERSEDED)
	fire_control.stop_fire_on_move()
	locomotion.stop(OrderOutcome.Kind.SUPERSEDED, true)
	posture.begin_dive()


## JUG-029 (D210): «al suelo» sin correr: deja la marcha, frena y se tiende al pararse.
## "" o el motivo por el que no puede.
func get_down() -> String:
	fire_control.cancel(OrderOutcome.Kind.SUPERSEDED)
	fire_control.stop_fire_on_move()
	locomotion.stop(OrderOutcome.Kind.SUPERSEDED, true)
	return posture.get_down()


## Atendiendo a un compañero (D101), vendándose él mismo (JUG-054) o en una curación de un
## compañero, como quien cura o como herido (JUG-055): el cuerpo está ocupado y la IA no lo mueve,
## no dispara ni cambia su postura.
func is_tending() -> bool:
	return not care_victim_id.is_empty() or not bandaging_zone.is_empty() \
		or not aid_patient_id.is_empty() or not aid_helper_id.is_empty()


## Ocupado por movimiento, frenada residual, fuego, atención o recuperación.
## Aunque MOVE ya termine al dar STOP, la IA espera al cuerpo antes de tomar otra iniciativa.
func has_active_order() -> bool:
	return locomotion.is_moving or locomotion.is_braking() or posture.is_diving() or fire_control.is_busy() or is_tending() or is_recovering()


func _emit_order_finished(outcome: OrderOutcome.Kind) -> void:
	order_finished.emit(entity_id, outcome)


## Fuera de combate: el cuerpo queda en el suelo, sin colisión; no bloquea balas, clics ni
## el paso. Abatido o crítico sigue vivo hasta que vence su plazo (`_on_dead`).
func _on_incapacitated(event: DamageEvent) -> void:
	recovery.cancel()
	concussion.cancel()
	posture.cancel_dive()
	weapon.clear_readiness()
	lean.cancel_now()
	_update_lean_body()
	# El fusil cae, también si lo llevaba a la espalda (D114).
	weapon_slung = false
	_weapon_ready_tick = -1
	locomotion.stop(OrderOutcome.Kind.ACTOR_DOWN)
	fire_control.cancel(OrderOutcome.Kind.ACTOR_DOWN)
	fire_control.stop_fire_on_move()
	weapon.cancel_reload()
	collision_layer = 0
	agent.avoidance_enabled = false
	set_selected(false)
	visor.visible = false
	_body_material.albedo_color = DEAD_COLOR
	lying_head = collapse_direction()
	if _visual != null and _visual.is_inside_tree():
		if health.is_dead():
			_visual.play_death(event)
		else:
			_visual.play_down()
	else:
		body_mesh.visible = true
	body_mesh.scale = Vector3.ONE
	body_mesh.rotation_degrees.z = 90.0
	body_mesh.position.y = BODY_RADIUS
	went_down.emit(entity_id, event.source_id)


## JUG-052 (D236): hacia dónde cae el tronco desde la orientación actual (COLLAPSE_DIRECTIONS,
## por su ID), en el plano y unitario.
func collapse_direction() -> Vector3:
	var facing := get_facing()
	var pick: Vector2 = COLLAPSE_DIRECTIONS[absi(entity_id.hash()) % COLLAPSE_DIRECTIONS.size()]
	return (facing.cross(Vector3.UP) * pick.x + facing * pick.y).normalized()


## D134: asomado, el cuerpo físico sigue a la inclinación: la cápsula queda en las piernas, más
## estrecha y con la cadera desplazada, y la del tronco va de la cadera a la coronilla
## inclinada. Derecho, la cápsula entera de la postura. Solo cambia cuando cambia la inclinación.
func _update_lean_body() -> void:
	var amount := lean.amount() if is_capable() else 0.0
	if amount <= 0.0:
		if _lean_body_amount >= 0.0:
			_lean_body_amount = -1.0
			_torso_collision.disabled = true
			(_collision.shape as CapsuleShape3D).radius = BODY_RADIUS
			_on_stance_changed(posture.stance)
		return
	if is_equal_approx(amount, _lean_body_amount):
		return
	_lean_body_amount = amount
	var segment := lean.torso_segment()
	var legs := _collision.shape as CapsuleShape3D
	legs.radius = Lean.LEGS_RADIUS
	legs.height = segment[0].y + Lean.LEGS_RADIUS
	_collision.position = Vector3(segment[0].x, legs.height * 0.5, 0.0)
	_torso_collision.transform = Lean.capsule_transform(segment[0], segment[1], _torso_collision.shape as CapsuleShape3D)
	_torso_collision.disabled = false


## El tronco inclinado (D134; pruebas), o null si no se asoma.
func torso_collision() -> CollisionShape3D:
	return null if _torso_collision.disabled else _torso_collision


## La cápsula que reciben las balas y la que se ve cambian de altura con la postura; los
## pies siguen en el suelo.
func _on_stance_changed(_stance: Posture.Stance) -> void:
	var height := posture.body_height()
	var capsule := _collision.shape as CapsuleShape3D
	capsule.height = height
	_collision.position = Vector3(0.0, height * 0.5, 0.0)
	body_mesh.scale.y = height / BODY_HEIGHT
	body_mesh.position.y = height * 0.5
	visor.position.y = posture.eye_height() - 0.05


func _on_health_state_changed(state: HealthComponent.State) -> void:
	if state == HealthComponent.State.WOUNDED_MOBILE and is_aboard():
		_rises_on_exit = _visual != null and _visual.is_lying()
	elif state == HealthComponent.State.WOUNDED_MOBILE and collision_layer == 0:
		_get_up()
	match state:
		HealthComponent.State.DOWNED:
			_show_marker(DOWNED_MARKER_COLOR)
		HealthComponent.State.CRITICAL:
			_show_marker(CRITICAL_MARKER_COLOR)
		HealthComponent.State.STABILIZED:
			_show_marker(STABILIZED_MARKER_COLOR)
		_:
			if _marker != null:
				_marker.visible = false


## Tratado (D104): vuelve a ser un cuerpo en pie que bloquea balas, clics y el paso, y se
## levanta en la presentación. Lo que ya no le correspondía (orden, reservas) se soltó al caer.
func _get_up() -> void:
	if _clock != null:
		recovery.start(_clock.tick)
	collision_layer = _default_collision_layer
	agent.avoidance_enabled = true
	_body_material.albedo_color = FACTION_COLORS.get(faction_id, Color.WHITE)
	body_mesh.rotation_degrees.z = 0.0
	_on_stance_changed(posture.stance)
	if _visual != null and _visual.is_inside_tree():
		_visual.play_get_up()
	else:
		body_mesh.visible = true
		visor.visible = true
	got_up.emit(entity_id)


func _show_marker(color: Color) -> void:
	if _marker == null:
		_marker = MeshInstance3D.new()
		_marker.name = "HealthMarker"
		# D109: solo el contorno, aplanado; sigue la inclinación del suelo bajo el tendido.
		var ring := TorusMesh.new()
		ring.inner_radius = MARKER_RADIUS - MARKER_WIDTH
		ring.outer_radius = MARKER_RADIUS
		ring.rings = 48
		ring.ring_segments = 6
		_marker.mesh = ring
		_marker_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_marker.material_override = _marker_material
		_marker.position.y = 0.03
		_marker.scale = Vector3(1.0, 0.3, 1.0)
		if _visual != null and _visual.is_inside_tree():
			_visual.ground_node().add_child(_marker)
		else:
			add_child(_marker)
	_marker_material.albedo_color = color
	_marker.visible = true


func _on_dead(cause: String) -> void:
	died.emit(entity_id, cause)
