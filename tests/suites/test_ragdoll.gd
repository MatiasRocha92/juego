extends TestSuite

## JUG-049 (D233): el ragdoll del caído (abatido o muerto) con giros reales. Seis soldados en el
## campo, tres abatidos y tres muertos de golpe (la mitad sin seña de ayuda, para medir el
## cuerpo entero):
## - RAG-01: al empezar, cada cuerpo físico está junto a su hueso (antes, la izquierda y la
##   derecha iban cambiadas y las articulaciones los cruzaban por el tronco);
## - RAG-02: las rodillas solo se doblan hacia atrás y los codos no pasan de 155° (150° de límite;
##   desde el medio segundo: en la pose de partida el codo derecho del fusil ya va muy doblado);
## - RAG-03: a los 6 s están tendidos (cadera y pecho bajos) y quietos.

const LAB_SCENE: PackedScene = preload("res://content/maps/labs/lab_field.tscn")
const TICKS: int = SimulationClock.TICKS_PER_SECOND
const LIMBS: Array[String] = ["LegUpper.L", "LegLower.L", "LegUpper.R", "LegLower.R", "ArmUpper.L", "ArmLower.L",
	"ArmUpper.R", "ArmLower.R"]

var _h: LabHarness


func run() -> void:
	_h = LabHarness.new(tree, LAB_SCENE)
	var lab := await _h.open()
	lab.autonomous_fire.enabled = false
	lab.autonomous_cover.enabled = false
	lab.postures.enabled = false
	lab.peek.enabled = false
	lab.help_calls.enabled = false
	var units: Array[Soldier] = []
	for unit in lab.player_units.slice(0, 6):
		units.append(unit as Soldier)
	for i in units.size():
		units[i].global_position = Vector3(i * 3.0 - 8.0, 0, 30)
	await tree.physics_frame
	var worst_start := 0.0
	var worst_name := ""
	for i in units.size():
		var unit := units[i]
		var kind := "test_fatal" if i % 2 == 1 else "test"
		lab.damage.apply(lab.damage.new_event("test", unit.entity_id, unit.get_center(), kind, unit.health.max_health, lab.clock.tick))
		var skeleton := unit.visual().find_child("Skeleton3D", true, false) as Skeleton3D
		for bone in LIMBS:
			var body := _body(unit, bone)
			if body == null:
				continue
			var at := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone)).origin
			var gap := body.global_position.distance_to(at)
			if gap > worst_start:
				worst_start = gap
				worst_name = "%s %s" % [unit.entity_id, bone]
	check(worst_start < 0.3, "RAG-01: al caer, cada miembro junto a su hueso (lo más lejos: %s, %.2f m)" % [worst_name, worst_start])
	var knee_forward := 0.0
	var elbow_max := 0.0
	for frame in 6 * TICKS:
		await tree.physics_frame
		if frame < TICKS / 2:
			continue
		for unit in units:
			var hips := _body(unit, "Hips")
			if hips == null:
				continue
			var front := hips.global_basis * (hips.body_offset.basis.inverse() * Vector3.BACK)
			for side in ["L", "R"]:
				var thigh := _body(unit, "LegUpper." + side)
				var shin := _body(unit, "LegLower." + side)
				if thigh != null and shin != null:
					var t := thigh.global_basis.y
					var s := shin.global_basis.y
					var bend := s - t * s.dot(t)
					if bend.dot(front) > 0.0:
						knee_forward = maxf(knee_forward, rad_to_deg(t.angle_to(s)))
				var upper := _body(unit, "ArmUpper." + side)
				var lower := _body(unit, "ArmLower." + side)
				if upper != null and lower != null:
					elbow_max = maxf(elbow_max, rad_to_deg(upper.global_basis.y.angle_to(lower.global_basis.y)))
	check(knee_forward < 15.0 and elbow_max < 155.0,
		"RAG-02: rodillas hacia delante como mucho %.0f° y codos hasta %.0f°" % [knee_forward, elbow_max])
	var high := ""
	var moving := 0.0
	for unit in units:
		var hips := _body(unit, "Hips")
		var chest := _body(unit, "Chest")
		if hips == null or chest == null:
			high += " %s sin ragdoll" % unit.entity_id
			continue
		if hips.global_position.y > 0.45 or chest.global_position.y > 0.45:
			high += " %s (cadera %.2f, pecho %.2f)" % [unit.entity_id, hips.global_position.y, chest.global_position.y]
		for node in hips.get_parent().get_children():
			moving = maxf(moving, (node as PhysicalBone3D).linear_velocity.length())
	check(high.is_empty() and moving < 0.3,
		"RAG-03: a los 6 s, tendidos%s y quietos (%.2f m/s como mucho)" % [high if not high.is_empty() else "", moving])
	await _h.close_lab()
	await _h.dispose()


func _body(unit: Soldier, bone: String) -> PhysicalBone3D:
	var simulator := unit.visual().find_child("DeathRagdoll", true, false)
	return simulator.get_node_or_null(("Physical_" + bone).replace(".", "_")) as PhysicalBone3D if simulator != null else null
