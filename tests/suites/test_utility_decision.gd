extends TestSuite

## F6-1 (D273): capa de utilidad con depuración visible, empezando por cambiar de cobertura.
## Laboratorio de cobertura: B-SOL-03 avanza; los cuatro de A deciden dónde cubrirse.
## - UD-01: cada uno de A toma al menos una decisión de moverse, con varias opciones, un motivo, y
##   va a la de mayor puntuación.
## - UD-02: todas las decisiones son coherentes con su margen: si se queda pudiendo ir a otra, la
##   mejora no supera la histéresis (o está recién llegado o inmovilizado y solo miró quedarse); si
##   se va, la mejora la supera.
## - UD-03: con un soldado seleccionado, F10 dibuja líneas a sus opciones y rótulos con su
##   puntuación; el HUD muestra la decisión y el motivo.

const LAB_COVER_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_cover.tscn")
const THREAT_ID: String = "B-SOL-03"
const WATCH_FRAMES: int = 60 * 25
const EPSILON: float = 0.0001

var _h: LabHarness


func run() -> void:
	_h = LabHarness.new(tree, LAB_COVER_SCENE)
	var lab := await _h.open()
	lab.autonomous_fire.enabled = false
	lab.autonomous_cover.enabled = true
	lab.postures.enabled = false
	lab.autonomous_cover.disabled_factions.append(LabCover.HOSTILE_FACTION_ID)
	for entity_id in ["B-SOL-01", "B-SOL-02"]:
		var unit := lab.registry.get_entity(entity_id) as Soldier
		lab.damage.apply(lab.damage.new_event("test", entity_id, unit.get_center(), "test_fatal", unit.health.max_health, lab.clock.tick))
	var seen: Dictionary = {}
	var moves: Dictionary = {}
	var incoherent: Array[String] = []
	var count := 0
	for frame in WATCH_FRAMES:
		await tree.physics_frame
		for unit in lab.player_units:
			var decision := lab.autonomous_cover.decisions.get(unit.entity_id) as UtilityDecision
			if decision == null or seen.get(unit.entity_id) == decision:
				continue
			seen[unit.entity_id] = decision
			count += 1
			var problem := _incoherence(decision)
			if not problem.is_empty():
				incoherent.append("%s: %s (%s)" % [unit.entity_id, problem, decision.describe()])
			if decision.chosen > 0 and not moves.has(unit.entity_id):
				moves[unit.entity_id] = decision
	var good_moves := 0
	var details: Array[String] = []
	for entity_id: String in moves:
		var decision := moves[entity_id] as UtilityDecision
		details.append("%s: %s" % [entity_id, decision.describe()])
		good_moves += 1 if decision.options.size() >= 2 and not decision.reason.is_empty() \
			and decision.chosen == decision.best_index() else 0
	check(good_moves == lab.player_units.size(),
		"UD-01: los %d de A deciden moverse a la mejor opción con un motivo (%d: %s)" % [lab.player_units.size(), good_moves, details])
	check(count > 0 and incoherent.is_empty(), "UD-02: %d decisiones coherentes con su margen %s" % [count, incoherent])
	# UD-03: la vista de depuración y el HUD.
	var unit := lab.player_units[0]
	lab.selection.select_squad(lab.squads.squad_of(unit.entity_id), false)
	for other in lab.player_units.slice(1):
		lab.selection.deselect_unit(other)
	lab.decision_debug.visible = true
	lab.decision_debug.setup(lab.units, lab.autonomous_cover, lab.clock)
	# La decisión debe ser reciente (la vista no dibuja las de hace más de 10 s): espera a la siguiente.
	var before: UtilityDecision = lab.autonomous_cover.decisions.get(unit.entity_id)
	for frame in 60 * 5:
		await tree.physics_frame
		if lab.autonomous_cover.decisions.get(unit.entity_id) != before:
			break
	await tree.process_frame
	await tree.process_frame
	var card := Hud.describe(unit, lab.cover, lab.autonomous_cover)
	check(lab.decision_debug.line_count > 0 and lab.decision_debug.label_count > 1 and card.contains("decide cobertura:"),
		"UD-03: F10 dibuja %d líneas y %d rótulos; HUD: %s" % [lab.decision_debug.line_count, lab.decision_debug.label_count,
			card.substr(card.find("decide"))])
	await _h.dispose()


## "" si la decisión es coherente con su margen; si no, por qué.
func _incoherence(decision: UtilityDecision) -> String:
	if decision.reason.is_empty() or decision.options.is_empty() or decision.chosen < 0:
		return "sin motivo u opciones"
	var stay := decision.options[0].score
	if decision.chosen == 0:
		var best := decision.options[decision.best_index()].score
		if decision.options.size() > 1 and best > stay + decision.margin + EPSILON:
			return "se queda aunque otra supera el margen"
		return ""
	var picked := decision.chosen_option().score
	if picked <= stay + decision.margin - EPSILON:
		return "se va sin superar el margen"
	return ""
