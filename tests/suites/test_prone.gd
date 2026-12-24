extends TestSuite

## ART-008 / D117: posiciones de tiro. Tendido como postura propia (alturas, cápsula, zona de
## la cabeza, transición de 1,2 s, levantarse antes de caminar) y elección autónoma al
## descubierto: rodilla en tierra disparando sin presión, tendido disparando suprimido.
## Laboratorio de posturas: el rojo B-SOL-01 al descubierto en (0, 0, 20); un azul nuevo en
## campo abierto, al este de las paredes.

const LAB_POSTURE_SCENE: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const PRONE_TICKS: int = roundi(Posture.PRONE_TRANSITION_SECONDS * SimulationClock.TICKS_PER_SECOND)
const TOUGH_HEALTH: float = 100000.0
const OPEN_GROUND: Vector3 = Vector3(14, 0, -5)

var _h: LabHarness
var _lab: Lab
var _enemy: Soldier


func run() -> void:
	_h = LabHarness.new(tree, LAB_POSTURE_SCENE)
	await _open(false)
	await _check_heights()
	await _h.close_lab()

	await _open(false)
	await _check_rise_to_move()
	await _h.close_lab()

	await _open(false)
	await _check_ordered_attack_stands_up()
	await _h.close_lab()

	await _open(true)
	await _check_kneel_when_firing()
	await _h.close_lab()

	await _open(true)
	await _check_prone_when_suppressed()
	await _h.close_lab()
	await _h.dispose()


func _open(ai: bool) -> void:
	_lab = await _h.open()
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.autonomous_fire.enabled = ai
	_lab.postures.enabled = ai
	_lab.autonomous_cover.enabled = false
	_lab.peek.enabled = false
	_lab.contact_search.enabled = false
	_lab.care.enabled = false
	_enemy = _lab.registry.get_entity("B-SOL-01") as Soldier
	_tough(_enemy)
	_hold_fire(["A-SOL-01", "A-SOL-02"], Lab.FACTION_ID)
	_hold_fire([_enemy.entity_id], LabField.HOSTILE_FACTION_ID)


## JUG-053 (D237): además de prueba (invulnerable): un tiro en la cabeza mata con cualquier salud.
func _tough(unit: Soldier) -> void:
	unit.health.max_health = TOUGH_HEALTH
	unit.health.current = TOUGH_HEALTH
	unit.health.invulnerable = true


func _hold_fire(ids: Array[String], faction_id: String) -> void:
	var command := _h.command(Command.Kind.SET_FIRE_STANCE, ids, Vector3.ZERO, "", faction_id)
	command.parameters = {Command.STANCE_PARAMETER: Soldier.FireStance.HOLD_FIRE}
	_lab.dispatcher.submit(command)


func _rifleman() -> Soldier:
	var unit := _lab.spawn_soldier(Lab.FACTION_ID, OPEN_GROUND, Vector3.BACK)
	_tough(unit)
	await _h.wait_physics(10)
	return unit


func _animation_of(unit: Soldier) -> StringName:
	var player := unit.visual().find_child("AnimationPlayer", true, false) as AnimationPlayer
	return player.current_animation if player != null else &""


# --- PR-01: alturas, cápsula, zona de la cabeza y dispersión tendido -------------------------

func _check_heights() -> void:
	var unit := await _rifleman()
	unit.posture.request(Posture.Stance.PRONE)
	var start := _lab.clock.tick
	var applied := -1
	var down_animation := false
	for i in PRONE_TICKS + 10:
		await tree.physics_frame
		down_animation = down_animation or _animation_of(unit) == SoldierVisual.PRONE_TRANSITION_ANIMATION
		if applied < 0 and unit.posture.is_prone():
			applied = _lab.clock.tick - start
	check(applied == PRONE_TICKS, "PR-01: tenderse tarda %d ticks (esperado %d)" % [applied, PRONE_TICKS])
	check(down_animation and unit.posture.describe() == "tendido", "PR-01: se ve «prone_transition» y la ficha dice «tendido»")
	var base := unit.global_position.y
	check(is_equal_approx(unit.get_eye_point().y - base, 0.5) and is_equal_approx(unit.get_head_point().y - base, 0.55)
		and is_equal_approx(unit.get_aim_point().y - base, 0.35) and is_equal_approx(unit.get_muzzle_point().y - base, 0.45),
		"PR-01: tendido, ojos 0,5, cabeza 0,55, pecho 0,35 y boca 0,45 m")
	var capsule := (unit.get_node("CollisionShape3D") as CollisionShape3D).shape as CapsuleShape3D
	check(is_equal_approx(capsule.height, 0.7), "PR-01: cápsula de 0,7 m (%.2f)" % capsule.height)
	var head := unit.get_head_point()
	check(FireControl.hit_zone_of(unit, head + Vector3.DOWN * 0.05) == "head"
		and FireControl.hit_zone_of(unit, head + Vector3.DOWN * 0.15) == "body",
		"PR-01: tendido, la cabeza son los 10 cm de arriba")
	var standing_spread := unit.fire_control.weapon.definition.spread_degrees
	check(is_equal_approx(unit.fire_control.spread_degrees(), standing_spread * Posture.SPREAD_FACTORS[Posture.Stance.PRONE]),
		"PR-01: tendido dispersa el 70 %% (%.2f° de %.2f°)" % [unit.fire_control.spread_degrees(), standing_spread])
	await _h.wait_physics(20)
	check(_animation_of(unit) == SoldierVisual.PRONE_IDLE_ANIMATION, "PR-01: quieto tendido, «prone_idle» (%s)" % _animation_of(unit))


# --- PR-02: para moverse, primero se levanta ---------------------------------------------------

func _check_rise_to_move() -> void:
	var unit := await _rifleman()
	unit.posture.request(Posture.Stance.PRONE)
	await _h.wait_physics(PRONE_TICKS + 5)
	var start_position := unit.global_position
	var ids: Array[String] = [unit.entity_id]
	var result := _lab.dispatcher.submit(_h.command(Command.Kind.MOVE, ids, OPEN_GROUND + Vector3(0, 0, -8)))
	check(result.accepted_actor_ids == ids, "PR-02: orden de moverse aceptada tendido")
	var rising_ticks := 0
	var moved_while_prone := false
	var up_animation := false
	for i in PRONE_TICKS + 30:
		await tree.physics_frame
		if unit.posture.is_prone():
			rising_ticks += 1
			moved_while_prone = moved_while_prone or GroundMath.flat_distance(unit.global_position, start_position) > 0.02
			up_animation = up_animation or _animation_of(unit) == SoldierVisual.PRONE_TRANSITION_ANIMATION
	check(absi(rising_ticks - PRONE_TICKS) <= 2 and not moved_while_prone,
		"PR-02: se levanta %d ticks sin desplazarse (esperado %d)" % [rising_ticks, PRONE_TICKS])
	check(up_animation, "PR-02: se ve «prone_transition» al revés")
	check(unit.posture.stance == Posture.Stance.STANDING and unit.locomotion.is_moving
		and GroundMath.flat_distance(unit.global_position, start_position) > 0.5,
		"PR-02: de pie, ya camina")


# --- PR-05: agachado tras una pared que de pie no tapa, la orden de atacar lo levanta ----------

func _check_ordered_attack_stands_up() -> void:
	var behind_mid := _lab.registry.get_entity("A-SOL-01") as Soldier
	behind_mid.posture.request(Posture.Stance.CROUCHED)
	await _h.wait_physics(roundi(Posture.TRANSITION_SECONDS * TICKS) + 2)
	check(behind_mid.posture.is_crouched() and not behind_mid.fire_control.attack_blocker(_enemy).is_empty(),
		"PR-05: agachado tras 1,3 m no tiene línea al rojo")
	var ids: Array[String] = [behind_mid.entity_id]
	var result := _lab.dispatcher.submit(_h.command(Command.Kind.ATTACK, ids, _enemy.global_position, _enemy.entity_id))
	var shots := [0]
	behind_mid.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void: shots[0] += 1)
	await _h.wait_physics(TICKS)
	check(result.accepted_actor_ids == ids and behind_mid.posture.stance == Posture.Stance.STANDING
		and behind_mid.fire_control.is_attacking and shots[0] > 0,
		"PR-05: acepta, se levanta y dispara (%s; %d disparos)" % [result.reason_by_actor, shots[0]])


# --- PR-03: disparando sin presión, rodilla en tierra ------------------------------------------

func _check_kneel_when_firing() -> void:
	var unit := await _rifleman()
	var kneeled := false
	for i in 6 * TICKS:
		await tree.physics_frame
		if unit.fire_control.is_attacking and unit.posture.is_crouched():
			kneeled = true
			break
	check(kneeled and not unit.suppression.is_suppressed(),
		"PR-03: al descubierto, disparando sin presión, rodilla en tierra (%s)" % unit.posture.describe())


# --- PR-04: disparando bajo fuego, tendido ------------------------------------------------------

func _check_prone_when_suppressed() -> void:
	var unit := await _rifleman()
	var enemy_ids: Array[String] = [_enemy.entity_id]
	var suppress := _h.command(Command.Kind.SUPPRESS, enemy_ids, unit.global_position, "", LabField.HOSTILE_FACTION_ID)
	suppress.parameters = {Command.SECONDS_PARAMETER: 15.0}
	var result := _lab.dispatcher.submit(suppress)
	check(result.accepted_actor_ids == enemy_ids, "PR-04: el rojo suprime la zona del azul (%s)" % [result.reason_by_actor])
	var prone_shots := [0]
	unit.shot_fired.connect(func(_from: Vector3, _to: Vector3) -> void:
		if unit.posture.is_prone():
			prone_shots[0] += 1)
	var proned := false
	var aim_seen := false
	for i in 12 * TICKS:
		await tree.physics_frame
		proned = proned or unit.posture.is_prone() and unit.suppression.is_suppressed()
		aim_seen = aim_seen or _animation_of(unit) in [SoldierVisual.PRONE_AIM_ANIMATION, SoldierVisual.PRONE_FIRE_ANIMATION]
		if proned and prone_shots[0] >= 3 and aim_seen:
			break
	check(proned, "PR-04: suprimido y disparando al descubierto, se tiende (%s, %s)" % [unit.posture.describe(),
		unit.suppression.describe()])
	check(prone_shots[0] >= 3 and aim_seen, "PR-04: y dispara tendido (%d disparos; «prone_aim»/«prone_fire»: %s)" % [
		prone_shots[0], aim_seen])
