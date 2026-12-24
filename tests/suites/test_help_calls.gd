extends TestSuite

## RTS-016 (M4-E, D110): el abatido consciente pide ayuda agitando el brazo (HelpCalls), con
## intervalos variables y sembrados; no lo hace inconsciente ni mientras lo tratan (SIG-04); y
## cada llamada avisa solo a quien la oye (≤ 20 m) o ve la mano (≤ 60 m, sin escenario en medio).
## Laboratorio de heridos: cuatro azules en z = 4, una pared de 1,3 m en (-8, -6) y sacos
## terreros de 1 m en (4, -10).

const LAB_MEDICAL_SCENE: PackedScene = preload("res://content/maps/labs/lab_medical.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
## Detrás de la pared y de los sacos, vistos desde los azules (a 12–16 m: lo oyen).
const BEHIND_WALL: Vector3 = Vector3(-8, 0, -7.5)
const BEHIND_SANDBAGS: Vector3 = Vector3(4, 0, -11.2)
## Observadores lejanos (más de 20 m: no lo oyen), al sur.
const FAR_OF_WALL: Vector3 = Vector3(-8, 0, 25)
const FAR_OF_SANDBAGS: Vector3 = Vector3(4, 0, 25)
## Margen de ticks entre la caída o el cambio de estado y que HelpCalls lo vea.
const TICK_SLACK: int = 2
## D147: cuánto por debajo de HAND_HEIGHT puede quedar la muñeca en el gesto (puño y antebrazo).
const WRIST_BELOW_HAND: float = 0.3

var _h: LabHarness
var _lab: Lab
var _messages: Array[String] = []


func run() -> void:
	_h = LabHarness.new(tree, LAB_MEDICAL_SCENE)
	await _open(false)
	var first := await _check_timing()
	await _check_inhibited()
	await _h.close_lab()

	await _open(false)
	var again := await _record_calls()
	check(again == first, "HELP-02: con la misma semilla, los mismos ticks de llamada (%s / %s)" % [first, again])
	await _h.close_lab()

	await _open(true)
	await _check_heard()
	await _h.close_lab()

	await _open(true)
	await _check_seen(BEHIND_SANDBAGS, FAR_OF_SANDBAGS, true)
	await _h.close_lab()

	await _open(true)
	await _check_seen(BEHIND_WALL, FAR_OF_WALL, false)
	await _h.close_lab()
	await _h.dispose()


## `care`: con la respuesta propia (los azules acuden) o sin ella (nadie lo atiende).
func _open(care: bool) -> void:
	_lab = await _h.open()
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)
	_lab.care.enabled = care
	_messages.clear()
	_lab.dispatcher.message.connect(func(text: String) -> void: _messages.append(text))


func _casualty(point: Vector3, kind: Lab.Casualty = Lab.Casualty.DOWNED) -> Soldier:
	var soldier := _lab.spawn_soldier(Lab.FACTION_ID, point, Vector3.FORWARD)
	_lab.wound_soldier(soldier, kind)
	return soldier


func _animation_of(unit: Soldier) -> StringName:
	var player := unit.get_node("SoldierVisual").find_child("AnimationPlayer", true, false) as AnimationPlayer
	return player.assigned_animation if player != null else &""


## Altura sobre el nodo del soldado de la mano izquierda (la del gesto).
func _hand_height(unit: Soldier) -> float:
	var skeleton := unit.get_node("SoldierVisual").find_child("Skeleton3D", true, false) as Skeleton3D
	var bone := skeleton.find_bone("Hand.L")
	return (skeleton.global_transform * skeleton.get_bone_global_pose(bone)).origin.y - unit.global_position.y


## Dos abatidos durante 20 s: ticks de inicio y fin de cada gesto, relativos a la caída.
## Devuelve {entity_id: [[inicio, fin], ...]}. Mide también la mano y las animaciones de A.
func _record_calls(watch: Dictionary = {}) -> Dictionary:
	var a := _casualty(Vector3(-4, 0, -2))
	var b := _casualty(Vector3(4, 0, -2))
	var critical := _casualty(Vector3(0, 0, -4), Lab.Casualty.CRITICAL)
	var down_tick := _lab.clock.tick
	var calls := {a.entity_id: [], b.entity_id: []}
	var critical_gestures := 0
	while _lab.clock.tick < down_tick + 20 * TICKS:
		await tree.physics_frame
		var now := _lab.clock.tick - down_tick
		for unit: Soldier in [a, b]:
			var list: Array = calls[unit.entity_id]
			var open: bool = not list.is_empty() and list.back()[1] < 0
			if unit.help_gesture and not open:
				list.append([now, -1])
			elif not unit.help_gesture and open:
				list.back()[1] = now
		critical_gestures += 1 if critical.help_gesture else 0
		if watch.is_empty():
			continue
		var gesturing: Array = calls[a.entity_id]
		if a.help_gesture and now - gesturing.back()[0] >= TICKS / 2:
			watch["hand"] = minf(watch.get("hand", INF), _hand_height(a))
			watch["call_animation"] = watch.get("call_animation", 0) + (1 if _animation_of(a) == SoldierVisual.CALL_HELP_ANIMATION else 0)
			watch["gesture_frames"] = watch.get("gesture_frames", 0) + 1
		elif not a.help_gesture and not gesturing.is_empty() and gesturing.back()[1] >= 0 and now - gesturing.back()[1] >= TICKS / 2:
			watch["lying_animation"] = watch.get("lying_animation", 0) + (1 if _animation_of(a) == SoldierVisual.LYING_ANIMATION else 0)
		watch["critical_gestures"] = critical_gestures
		watch["hud"] = watch.get("hud", false) or a.help_gesture and Hud.describe(a).ends_with(", pide ayuda")
		# D115: el rótulo se ve justo mientras gesticula.
		watch["label_ok"] = watch.get("label_ok", true) and _lab.help_view.is_shown(a.entity_id) == a.help_gesture
		watch["label_seen"] = watch.get("label_seen", false) or _lab.help_view.is_shown(a.entity_id)
	return calls


# --- HELP-01, HELP-02, SIG-04a, ART4-01 ---------------------------------------------------------

func _check_timing() -> Dictionary:
	var watch := {"critical_gestures": 0}
	var calls := await _record_calls(watch)
	var first_ticks := roundi(HelpCalls.FIRST_CALL_SECONDS * TICKS)
	var jitter_ticks := roundi(HelpCalls.FIRST_CALL_JITTER_SECONDS * TICKS)
	var gesture_ticks := roundi(HelpCalls.GESTURE_SECONDS * TICKS)
	var min_gap := roundi(HelpCalls.CALL_INTERVAL_MIN * TICKS)
	var max_gap := roundi(HelpCalls.CALL_INTERVAL_MAX * TICKS)
	for entity_id: String in calls:
		var list: Array = calls[entity_id]
		check(list.size() >= 3 and list[0][0] >= first_ticks and list[0][0] <= first_ticks + jitter_ticks + TICK_SLACK,
			"HELP-01: %s llama por primera vez a los %d ticks de caer (%s)" % [entity_id, list[0][0] if not list.is_empty() else -1, list])
		var durations_ok := true
		var gaps_ok := true
		for i in list.size():
			var call: Array = list[i]
			if call[1] >= 0:
				durations_ok = durations_ok and call[1] - call[0] == gesture_ticks
			if i > 0:
				var gap: int = call[0] - list[i - 1][1]
				gaps_ok = gaps_ok and gap >= min_gap and gap <= max_gap
		check(durations_ok and gaps_ok, "HELP-01: %s, gestos de %d ticks separados %d–%d ticks (%s)" % [entity_id,
			gesture_ticks, min_gap, max_gap, list])
	var ids := calls.keys()
	var starts_a: Array = calls[ids[0]].map(func(call: Array) -> int: return call[0])
	var starts_b: Array = calls[ids[1]].map(func(call: Array) -> int: return call[0])
	check(not starts_a.any(func(start: int) -> bool: return start in starts_b),
		"HELP-02: dos abatidos que caen a la vez no empiezan nunca en el mismo tick (%s / %s)" % [starts_a, starts_b])
	check(watch["critical_gestures"] == 0, "SIG-04a: el crítico (inconsciente) no gesticula (%d ticks)" % watch["critical_gestures"])
	# D147: se mide la muñeca (`Hand.L`). Con los modelos importados (ART-010, brazos de
	# proporción real), el puño y el antebrazo que se agita quedan hasta WRIST_BELOW_HAND por
	# debajo del punto que ven los compañeros (HAND_HEIGHT).
	check(watch.get("hand", 0.0) >= CasualtyCare.HAND_HEIGHT - WRIST_BELOW_HAND,
		"ART4-01: en el gesto, la muñeca sube al menos a %.2f m (mínimo %.2f m)" % [CasualtyCare.HAND_HEIGHT - WRIST_BELOW_HAND,
			watch.get("hand", 0.0)])
	check(watch.get("call_animation", 0) == watch.get("gesture_frames", -1) and watch.get("gesture_frames", 0) > 0
			and watch.get("lying_animation", 0) > 0,
		"ART4-01: con el gesto, «call_help» (%d de %d fotogramas); después, «lying» (%d)" % [watch.get("call_animation", 0),
			watch.get("gesture_frames", 0), watch.get("lying_animation", 0)])
	check(watch.get("hud", false), "HELP-05: la ficha dice «pide ayuda» mientras gesticula")
	check(watch.get("label_seen", false) and watch.get("label_ok", false),
		"D115: el rótulo «¡AYUDA!» se ve sobre el abatido mientras gesticula, y solo entonces")
	return calls


# --- SIG-04b: el tratamiento corta el gesto; el estabilizado no gesticula ------------------------

func _check_inhibited() -> void:
	var victim := _casualty(Vector3(0, 0, 8))
	while not victim.help_gesture and victim.health.state == HealthComponent.State.DOWNED:
		await tree.physics_frame
	check(victim.help_gesture and victim.health.start_treatment("test").is_empty(), "SIG-04b: empieza el tratamiento con el gesto en curso")
	var tick := _lab.clock.tick
	var lag := -1
	var during := 0
	for i in roundi((HealthComponent.TREATMENT_SECONDS - 0.5) * TICKS):
		await tree.physics_frame
		if lag < 0 and not victim.help_gesture:
			lag = _lab.clock.tick - tick
		during += 1 if victim.help_gesture and lag >= 0 else 0
	check(lag >= 0 and lag <= 1 and during == 0, "SIG-04b: el gesto se corta al tick siguiente (%d) y no vuelve en el tratamiento (%d)" % [lag, during])
	# Un estabilizado tras la RCP sigue inconsciente: no gesticula.
	var revived := _casualty(Vector3(-2, 0, 8), Lab.Casualty.CRITICAL)
	check(revived.health.start_cpr("test").is_empty(), "SIG-04a: empieza la RCP")
	await _h.wait_physics(roundi(HealthComponent.CPR_SECONDS * TICKS) + 2)
	check(revived.health.complete_cpr() and revived.health.state == HealthComponent.State.STABILIZED, "SIG-04a: estabilizado")
	var stabilized_gestures := 0
	for i in 8 * TICKS:
		await tree.physics_frame
		stabilized_gestures += 1 if revived.help_gesture else 0
	check(stabilized_gestures == 0, "SIG-04a: el estabilizado no gesticula (%d ticks)" % stabilized_gestures)


# --- HELP-03: tras una pared, se entera al oír la llamada ---------------------------------------

func _check_heard() -> void:
	var victim := _casualty(BEHIND_WALL)
	var medics := _lab.player_units.slice(0, LabMedical.MEDIC_SPAWNS.size())
	await _h.wait_physics(5)
	var known_before := medics.filter(func(unit: Soldier) -> bool: return _lab.care.knows_of(unit, victim))
	check(known_before.is_empty() and _lab.care.rescuer_of(victim.entity_id).is_empty(),
		"HELP-03: tras la pared, nadie sabe de la caída antes de la llamada (%d)" % known_before.size())
	while not victim.help_gesture and victim.health.state == HealthComponent.State.DOWNED:
		await tree.physics_frame
	await _h.wait_physics(1)
	var known := medics.filter(func(unit: Soldier) -> bool: return _lab.care.knows_of(unit, victim))
	var line := _messages.filter(func(text: String) -> bool: return text.begins_with("[MED] %s pide ayuda: lo oyen" % victim.entity_id))
	check(known.size() == medics.size() and line.size() == 1 and _lab.care.help_heard_count == medics.size(),
		"HELP-03: al llamar, lo oyen los %d azules a menos de 20 m (%s)" % [known.size(), line])
	await _h.wait_physics(TICKS)
	check(not _lab.care.rescuer_of(victim.entity_id).is_empty(), "HELP-03: y uno va a atenderlo («%s»)" % _lab.care.rescuer_of(victim.entity_id))


# --- HELP-04: la mano se ve por encima de los sacos, no de la pared -----------------------------

func _check_seen(victim_point: Vector3, observer_point: Vector3, visible: bool) -> void:
	var victim := _casualty(victim_point)
	# Llega después de la caída: no la vio.
	await _h.wait_physics(5)
	var observer := _lab.spawn_soldier(Lab.FACTION_ID, observer_point, Vector3.FORWARD)
	await _h.wait_physics(5)
	check(not _lab.care.knows_of(observer, victim), "HELP-04: a %.0f m, con el cuerpo tapado, no sabe de la caída" %
		GroundMath.flat_distance(observer.global_position, victim.global_position))
	while not victim.help_gesture and victim.health.state == HealthComponent.State.DOWNED:
		await tree.physics_frame
	await _h.wait_physics(1)
	var seen_line := _messages.any(func(text: String) -> bool:
		return text.begins_with("[MED] %s pide ayuda" % victim.entity_id) and text.contains("lo ven %s" % observer.entity_id))
	if visible:
		check(_lab.care.knows_of(observer, victim) and seen_line and _lab.care.help_seen_count == 1,
			"HELP-04: ve la mano por encima de los sacos y se entera")
	else:
		check(not _lab.care.knows_of(observer, victim) and not seen_line and _lab.care.help_seen_count == 0,
			"HELP-04: la pared tapa también la mano: sigue sin saberlo")
