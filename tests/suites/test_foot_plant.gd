extends TestSuite

## JUG-022 (F2-5): en la rampa de 12° del laboratorio de heridos, los pies se apoyan en el suelo
## real (FootPlant) y no en el llano a la altura del nodo, como están hechos los clips.
## - FP-01: quieto de través en la rampa, los dos pies sobre el suelo.
## - FP-02: subiendo la rampa, el pie apoyado ni se hunde ni flota.
## - FP-03: en suelo llano no corrige la altura del pie ni baja la cadera.
## - FP-06: la rodilla se dobla hacia delante, como en la animación, y no hacia el costado.
## - FP-07: en la rampa puede agacharse y tumbarse (la sonda del cuerpo no choca con su suelo).
## - FP-08: en llano, la suela no se mete en el suelo (JUG-025). D207: los clips de paso ya no la
##   hunden; se mide en todos los cuadros de marcha, no solo en los clips que la hundían.
## - FP-09: subiendo la rampa, con todo encendido, ni talón ni punta se meten en ella.
## - FP-10: cruzando un bordillo de 4 cm (una losa que pone la prueba), la suela no se mete en él.
##   Se cruza con varias sincronías (CURB_SHIFTS): el resultado dependía de en qué paso físico
##   le tocaba mirar el suelo, y eso del orden de las suites (punto 4, 13/11/2026).
## - FP-11: tendido a propósito en la rampa, el cuerpo se inclina con ella, de través y a lo largo (JUG-029).
## FP-01/02/06 miden la corrección de la pendiente sola (la de la suela, apagada).
## Se compara siempre con FootPlant apagado.

const LAB_MEDICAL_SCENE: PackedScene = preload("res://content/maps/labs/lab_medical.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
## De través en la rampa (mirando al oeste, cuesta abajo a su izquierda) y a media altura.
const ACROSS: Vector3 = Vector3(14, 0, 1)
const UP_FROM: Vector3 = Vector3(14, 0, 9)
const UP_TO: Vector3 = Vector3(14, 0, -4)
## Donde empieza la rampa (z) viniendo del sur.
const RAMP_FOOT_Z: float = 3.6
const FLAT: Vector3 = Vector3(-4, 0, 10)
## Bordillo de FP-10: centro y medidas (m), atravesado en la marcha desde FLAT hacia el norte.
const CURB_CENTER: Vector3 = Vector3(-4, 0.02, 4)
const CURB_SIZE: Vector3 = Vector3(4, 0.04, 2)
## Pasos físicos de más antes de echar a andar (y en la fase de FootPlant): 4 y 7 hundían la
## suela 2–2,5 cm al bajar del bordillo antes del arreglo.
const CURB_SHIFTS: Array[int] = [0, 4, 7]
const FRAMES: int = 90

var _h: LabHarness
var _lab: Lab
var _lod: bool


func _init() -> void:
	full_rate_animation = true


func run() -> void:
	_lod = SoldierVisual.animation_lod_enabled
	SoldierVisual.animation_lod_enabled = false
	_h = LabHarness.new(tree, LAB_MEDICAL_SCENE)
	var still_on := await _stand_across(true)
	var still_off := await _stand_across(false)
	check(still_on["error"] <= 0.01 and still_on["error"] <= still_off["error"] * 0.5,
		"FP-01: quieto de través en la rampa, los pies a %.3f m de como quedan en llano (sin IK, %.3f m; cadera baja %.3f m)" % [
			still_on["error"], still_off["error"], still_on["hips"]])
	var up_on := await _walk_up(true)
	var up_off := await _walk_up(false)
	FootPlant.soles_enabled = true
	var up_soles := await _walk_up(true)
	var up_bare := await _walk_up(false)
	check(up_soles["frames"] >= 40 and up_soles["sole_depth"] <= 0.01 and up_bare["sole_depth"] >= 0.03,
		"FP-09: subiendo la rampa, la suela se mete %.3f m como mucho (sin FootPlant, %.3f m)" % [
			up_soles["sole_depth"], up_bare["sole_depth"]])
	check(up_on["frames"] >= 40 and up_off["frames"] >= 40 and up_on["flat"] >= 20,
		"FP-02: sube la rampa (%d y %d cuadros medidos; %d en llano)" % [up_on["frames"], up_off["frames"], up_on["flat"]])
	check(up_on["sink"] <= 0.02 and up_on["planted"] <= 0.015 and up_on["planted"] <= up_off["planted"] * 0.5,
		"FP-02: el apoyo queda a %.3f m del de llano y se hunde %.3f m más (sin IK, %.3f y %.3f m; cadera baja hasta %.3f m)" % [
			up_on["planted"], up_on["sink"], up_off["planted"], up_off["sink"], up_on["hips"]])
	for case: Array in [["quieto de través", still_on, still_off], ["subiendo", up_on, up_off]]:
		var on: Dictionary = case[1]
		var off: Dictionary = case[2]
		check(on["backward"] <= off["backward"] and on["knee"] <= off["knee"] + 5.0 and on["knee_max"] <= maxf(off["knee_max"] + 8.0, 25.0),
			"FP-06: %s, la rodilla se dobla hacia delante (%d veces hacia atrás; sin IK, %d) y se desvía hacia el costado %.1f° de media, %.1f° como mucho (sin IK, %.1f° y %.1f°)" % [
				case[0], on["backward"], off["backward"], on["knee"], on["knee_max"], off["knee"], off["knee_max"]])
	FootPlant.soles_enabled = true
	await _check_flat()
	await _check_ramp_stances()
	var curb_on := {}
	for shift in CURB_SHIFTS:
		var crossing := await _cross_curb(true, shift)
		if curb_on.is_empty() or crossing["depth"] > curb_on["depth"] or crossing["frames"] < 20 or not crossing["climbed"]:
			crossing["frames"] = mini(crossing["frames"], curb_on.get("frames", crossing["frames"]))
			crossing["climbed"] = crossing["climbed"] and curb_on.get("climbed", true)
			curb_on = crossing
	var curb_off := await _cross_curb(false)
	check(curb_on["frames"] >= 20 and curb_on["climbed"] and curb_on["depth"] <= 0.01 and curb_off["depth"] >= 0.02,
		"FP-10: cruzando un bordillo de 4 cm (%d veces) la suela se mete %.3f m como mucho (%s; sin FootPlant, %.3f m; %d cuadros cerca; subió: %s)" % [
			CURB_SHIFTS.size(), curb_on["depth"], curb_on["worst"], curb_off["depth"], curb_on["frames"], curb_on["climbed"]])
	var soles_on := await _walk_flat_soles(true)
	var soles_off := await _walk_flat_soles(false)
	check(soles_on["frames"] >= 60 and soles_on["sink"] <= 0.004,
		"FP-08: andando en llano la suela se mete %.3f m como mucho (%s; sin la corrección, %.3f m; %d cuadros; clips %s)" % [
			soles_on["sink"], soles_on["worst"], soles_off["sink"], soles_on["frames"], soles_on["clips"]])
	FootPlant.enabled = true
	SoldierVisual.animation_lod_enabled = _lod
	await _h.dispose()


func _open() -> void:
	_lab = await _h.open()
	_lab.reseed(Lab.DEFAULT_BATTLE_SEED)


## Quieto de través: media de |altura del tobillo sobre el suelo − la del reposo| de los dos pies.
func _stand_across(plant: bool) -> Dictionary:
	FootPlant.enabled = plant
	FootPlant.soles_enabled = false
	await _open()
	var soldier := _lab.spawn_soldier(Lab.FACTION_ID, _on_ramp(ACROSS), Vector3.LEFT)
	# El mismo clip en llano: lo que el clip deja el tobillo sobre el suelo.
	var level := _lab.spawn_soldier(Lab.FACTION_ID, FLAT, Vector3.LEFT)
	await _h.wait_physics(TICKS * 2)
	var probe := FeetProbe.new(soldier)
	var level_probe := FeetProbe.new(level)
	var error := 0.0
	var hips := 0.0
	for i in FRAMES:
		await tree.process_frame
		for side in 2:
			error += absf(probe.clearance(side) - level_probe.clearance(side))
		hips -= soldier.visual().foot_plant().hips_shift()
		probe.sample_knees()
	await _h.close_lab()
	return {"error": error / (FRAMES * 2), "hips": hips / FRAMES, "knee": probe.knee_mean(), "knee_max": probe.knee_max,
		"backward": probe.knees_backward}


## Sube la rampa: por cuadro, el pie más cerca del suelo es el apoyado. En el tramo llano antes
## de la rampa y en la rampa, la altura del apoyo: la media del cuarto de cuadros con el pie más
## bajo (en carrera hay cuadros con los dos pies en el aire). Se compara el apoyo de la rampa
## con el del llano, y lo más bajo de cada tramo (cuánto más se hunde en la rampa).
## Con la corrección de la suela como esté `FootPlant.soles_enabled` (FP-02 la apaga).
func _walk_up(plant: bool) -> Dictionary:
	FootPlant.enabled = plant
	await _open()
	var soldier := _lab.spawn_soldier(Lab.FACTION_ID, UP_FROM, Vector3.FORWARD)
	await _h.wait_physics(30)
	soldier.move_to(_on_ramp(UP_TO))
	var probe := FeetProbe.new(soldier)
	var sole_probe := SoleProbe.new(soldier)
	var sole_depth := 0.0
	var flat_lows: Array[float] = []
	var ramp_lows: Array[float] = []
	var hips := 0.0
	for i in TICKS * 8:
		await tree.process_frame
		if not soldier.locomotion.is_moving:
			break
		var low := minf(probe.clearance(0), probe.clearance(1))
		var z := soldier.global_position.z
		if z > RAMP_FOOT_Z + 1.0 and z < UP_FROM.z - 2.0:
			flat_lows.append(low)
		elif probe.ground_under(soldier.global_position).y >= 0.15 and z > UP_TO.z + 1.5:
			ramp_lows.append(low)
			hips = minf(hips, soldier.visual().foot_plant().hips_shift())
			probe.sample_knees()
			sole_depth = maxf(sole_depth, sole_probe.depth(probe))
	await _h.close_lab()
	flat_lows.sort()
	ramp_lows.sort()
	var planted := absf(_low_quarter(ramp_lows) - _low_quarter(flat_lows))
	var sink := maxf(flat_lows[0] - ramp_lows[0], 0.0) if not flat_lows.is_empty() and not ramp_lows.is_empty() else INF
	return {"frames": ramp_lows.size(), "flat": flat_lows.size(), "planted": planted, "sink": sink, "hips": -hips,
		"sole_depth": sole_depth,
		"knee": probe.knee_mean(), "knee_max": probe.knee_max, "backward": probe.knees_backward}


## Media del cuarto más bajo de `sorted` (ordenado).
static func _low_quarter(sorted: Array[float]) -> float:
	var count := maxi(sorted.size() / 4, 1)
	var total := 0.0
	for i in mini(count, sorted.size()):
		total += sorted[i]
	return total / count if not sorted.is_empty() else INF


func _on_ramp(at: Vector3) -> Vector3:
	var space := _lab.get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 5.0, at + Vector3.DOWN * 1.0, 1))
	return hit["position"] if not hit.is_empty() else at


## Tobillos con la pose ya modificada (Godot solo la deja leer al emitir `skeleton_updated`) y su
## altura sobre el suelo real menos la del reposo (lo que el clip lo levanta en llano).
class FeetProbe:
	var _unit: Soldier
	var _skeleton: Skeleton3D
	var _bones: Array[int] = []
	var _rest_ankle: float
	var _ankles: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var _legs: Array[int] = []
	var _hips_points: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var _knees: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var _knee_total: float = 0.0
	var _knee_count: int = 0
	var knee_max: float = 0.0
	## Rodillas dobladas hacia atrás (contra el frente del cuerpo).
	var knees_backward: int = 0

	func _init(unit: Soldier) -> void:
		_unit = unit
		_skeleton = unit.visual().find_child("Skeleton3D", true, false) as Skeleton3D
		for bone_name in ["Foot.L", "Foot.R"]:
			_bones.append(_skeleton.find_bone(bone_name))
		for bone_name in ["LegUpper.L", "LegLower.L", "LegUpper.R", "LegLower.R"]:
			_legs.append(_skeleton.find_bone(bone_name))
		_rest_ankle = _skeleton.get_bone_global_rest(_bones[0]).origin.y
		_skeleton.skeleton_updated.connect(_read)

	func _read() -> void:
		for i in 2:
			_ankles[i] = _skeleton.global_transform * _skeleton.get_bone_global_pose(_bones[i]).origin
			_hips_points[i] = _skeleton.global_transform * _skeleton.get_bone_global_pose(_legs[i * 2]).origin
			_knees[i] = _skeleton.global_transform * _skeleton.get_bone_global_pose(_legs[i * 2 + 1]).origin

	## Hacia dónde sale la rodilla de la recta cadera–tobillo: ángulo con el plano que contiene
	## el frente del cuerpo (0°: hacia delante o atrás; 90°: hacia el costado). Solo con la pierna
	## bien doblada (rodilla a más de 4 cm de la recta: menos, la dirección es ruido del clip).
	func sample_knees() -> void:
		var right := _unit.global_basis.x.normalized()
		var forward := -_unit.global_basis.z.normalized()
		for i in 2:
			var line := (_ankles[i] - _hips_points[i]).normalized()
			var out := _knees[i] - _hips_points[i]
			out -= line * out.dot(line)
			if out.length() < 0.04:
				continue
			var sideways := rad_to_deg(asin(clampf(absf(out.normalized().dot(right)), 0.0, 1.0)))
			if out.dot(forward) < 0.0:
				knees_backward += 1
			_knee_total += sideways
			_knee_count += 1
			knee_max = maxf(knee_max, sideways)

	func knee_mean() -> float:
		return _knee_total / maxf(_knee_count, 1)

	func ground_under(at: Vector3) -> Vector3:
		var space := _unit.get_world_3d().direct_space_state
		var query := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.0, at + Vector3.DOWN * 1.0, 1, [_unit.get_rid()])
		var hit := space.intersect_ray(query)
		return hit["position"] if not hit.is_empty() else at

	func clearance(side: int) -> float:
		return _ankles[side].y - ground_under(_ankles[side]).y - _rest_ankle


# --- FP-03: en llano, nada ------------------------------------------------------------------------

func _check_flat() -> void:
	FootPlant.enabled = true
	await _open()
	var soldier := _lab.spawn_soldier(Lab.FACTION_ID, FLAT, Vector3.FORWARD)
	await _h.wait_physics(30)
	soldier.move_to(FLAT + Vector3(0, 0, -12))
	var worst := 0.0
	var hips := 0.0
	var moving := 0
	for i in TICKS * 3:
		await tree.process_frame
		var plant := soldier.visual().foot_plant()
		if soldier.locomotion.is_moving:
			moving += 1
		worst = maxf(worst, maxf(absf(plant.offset(0)), absf(plant.offset(1))))
		hips = maxf(hips, absf(plant.hips_shift()))
	check(moving >= 60 and worst == 0.0 and hips == 0.0 and not soldier.visual().foot_plant().uneven,
		"FP-03: en suelo llano no corrige la altura (%d cuadros andando; corrección máx. %.3f m, cadera %.3f m)" % [
			moving, worst, hips])
	await _h.close_lab()


# --- FP-07: cambiar de apoyo en la rampa --------------------------------------------------------

func _check_ramp_stances() -> void:
	FootPlant.enabled = true
	await _open()
	_lab.postures.enabled = false
	var soldier := _lab.spawn_soldier(Lab.FACTION_ID, _on_ramp(ACROSS), Vector3.LEFT)
	await _h.wait_physics(TICKS)
	for stance: Posture.Stance in [Posture.Stance.CROUCHED, Posture.Stance.PRONE]:
		soldier.posture.request(stance)
		await _h.wait_physics(TICKS * 4)
		check(soldier.posture.stance == stance and not soldier.posture.is_transitioning(),
			"FP-07: en la rampa pasa a %s (queda en %s; bloqueo: «%s»)" % [
				Posture.Stance.keys()[stance], Posture.Stance.keys()[soldier.posture.stance], soldier.posture.blocked_reason])
		var tilt := soldier.visual().tilt_degrees()
		var wanted := 12.0 if stance == Posture.Stance.PRONE else 0.0
		check(absf(tilt - wanted) <= 3.0,
			"FP-11: %s de través en la rampa de 12°, el cuerpo se inclina %.1f° (%.0f ± 3)" % [
				Posture.Stance.keys()[stance], tilt, wanted])
	# Mirando cuesta abajo: la inclinación es a lo largo del cuerpo. (Cuesta arriba, la simulación
	# no deja tenderse: las cajas del fusil, verticales, tocan la rampa; ver JUG-029.)
	var climbing := _lab.spawn_soldier(Lab.FACTION_ID, _on_ramp(ACROSS + Vector3(0, 0, -2.5)), Vector3.BACK)
	await _h.wait_physics(TICKS)
	climbing.posture.request(Posture.Stance.PRONE)
	await _h.wait_physics(TICKS * 4)
	var pitch := climbing.visual().tilt_degrees()
	check(climbing.posture.is_prone() and absf(pitch - 12.0) <= 3.0,
		"FP-11: tendido cuesta abajo en la rampa, el cuerpo se inclina %.1f° (12 ± 3; postura %s, bloqueo «%s»)" % [
			pitch, Posture.Stance.keys()[climbing.posture.stance], climbing.posture.blocked_reason])
	climbing.move_to(climbing.global_position + Vector3(4, 0, 0))
	await _h.wait_physics(TICKS * 3)
	check(climbing.visual().tilt_degrees() < 0.5,
		"FP-11: al levantarse vuelve a la vertical (%.1f°)" % climbing.visual().tilt_degrees())
	await _h.close_lab()


# --- FP-08: la suela, sobre el suelo en llano ----------------------------------------------------

## Andando en llano: lo más que la suela (talón o punta) queda bajo el suelo, en marcha.
func _walk_flat_soles(plant: bool) -> Dictionary:
	FootPlant.enabled = plant
	await _open()
	var soldier := _lab.spawn_soldier(Lab.FACTION_ID, FLAT, Vector3.FORWARD)
	await _h.wait_physics(30)
	soldier.move_to(FLAT + Vector3(0, 0, -12))
	var probe := SoleProbe.new(soldier)
	var sink := 0.0
	var worst := ""
	var frames := 0
	var clips := {}
	for i in TICKS * 3:
		await tree.process_frame
		if not soldier.locomotion.is_moving:
			continue
		# Pasado el fundido de entrada (1/8 s).
		if i < 20:
			continue
		var depth := soldier.global_position.y - probe.lowest
		if depth > sink:
			sink = depth
			worst = "%s a %.1f m/s" % [soldier.visual().active_animation(), soldier.visual().measured_speed()]
		frames += 1
		clips[soldier.visual().active_animation()] = true
	await _h.close_lab()
	return {"sink": sink, "frames": frames, "clips": clips.keys(), "worst": worst}


## Talón y punta de las dos suelas en la pose ya modificada (`skeleton_updated`).
class SoleProbe:
	var lowest: float = INF
	var _points: Array[Vector3] = []
	var _skeleton: Skeleton3D
	var _feet: Array[int] = []
	var _soles: Array = []

	func _init(unit: Soldier) -> void:
		_skeleton = unit.visual().find_child("Skeleton3D", true, false) as Skeleton3D
		var data: Dictionary = FootPlant.SOLES_DATA[unit.faction_id]["soles"]
		for bone_name in ["Foot.L", "Foot.R"]:
			_feet.append(_skeleton.find_bone(bone_name))
			var points: Array[Vector3] = []
			for point: Array in data[bone_name]:
				points.append(Vector3(point[0], point[1], point[2]))
			_soles.append(points)
		_skeleton.skeleton_updated.connect(_read)

	func _read() -> void:
		lowest = INF
		_points.clear()
		for i in 2:
			var pose := _skeleton.global_transform * _skeleton.get_bone_global_pose(_feet[i])
			for point: Vector3 in _soles[i]:
				_points.append(pose * point)
				lowest = minf(lowest, (pose * point).y)

	## Lo más que talón o punta quedan bajo el suelo real (m).
	func depth(feet: FeetProbe) -> float:
		var worst := 0.0
		for point in _points:
			worst = maxf(worst, feet.ground_under(point).y - point.y)
		return worst


# --- FP-10: bordillo --------------------------------------------------------------------------------

func _cross_curb(plant: bool, shift: int = 0) -> Dictionary:
	FootPlant.enabled = plant
	await _open()
	var curb := StaticBody3D.new()
	curb.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = CURB_SIZE
	shape.shape = box
	curb.add_child(shape)
	_lab.add_child(curb)
	curb.global_position = CURB_CENTER
	await _h.wait_physics(2)
	var soldier := _lab.spawn_soldier(Lab.FACTION_ID, FLAT, Vector3.FORWARD)
	soldier.visual().foot_plant()._phase += shift
	await _h.wait_physics(30 + shift)
	soldier.move_to(FLAT + Vector3(0, 0, -12))
	var feet := FeetProbe.new(soldier)
	var probe := SoleProbe.new(soldier)
	var depth := 0.0
	var worst := ""
	var frames := 0
	var climbed := false
	for i in TICKS * 4:
		await tree.process_frame
		if not soldier.locomotion.is_moving:
			break
		climbed = climbed or soldier.global_position.y > 0.03
		if absf(soldier.global_position.z - CURB_CENTER.z) < CURB_SIZE.z * 0.5 + 0.8:
			var now := probe.depth(feet)
			if now > depth:
				depth = now
				worst = "%s, a %+.2f m del centro del bordillo, nodo a %.3f m, desigual: %s" % [soldier.visual().active_animation(),
					soldier.global_position.z - CURB_CENTER.z, soldier.global_position.y, soldier.visual().foot_plant().uneven]
			frames += 1
	await _h.close_lab()
	return {"depth": depth, "frames": frames, "climbed": climbed, "worst": worst}
