extends TestSuite

## F6-2 (D274): mapa de amenaza conocido. Laboratorio de cobertura: B-SOL-03 avanza y los de A lo
## ven y se cubren.
## - TM-01: para un soldado de A que ve a B-SOL-03, el campo abierto donde apareció es peligroso
##   (> 0,6) y al menos una cobertura de las que ocupan los de A, tras la pared alta, es segura
##   (< 0,3).
## - TM-02: sin conocimiento global: antes del primer barrido (memoria vacía), el peligro es 0
##   donde B-SOL-03 de verdad lo vería.
## - TM-03: caché: repetir la misma rejilla de consultas no lanza rayos nuevos.
## - TM-04: F11 dibuja la rejilla del seleccionado, con celdas peligrosas y seguras.

const LAB_COVER_SCENE: PackedScene = preload("res://tests/fixtures/labs/lab_cover.tscn")
const THREAT_ID: String = "B-SOL-03"
const WATCH_FRAMES: int = 60 * 20

var _h: LabHarness


func run() -> void:
	_h = LabHarness.new(tree, LAB_COVER_SCENE)
	var lab := await _h.open()
	lab.autonomous_fire.enabled = false
	lab.autonomous_cover.enabled = true
	lab.postures.enabled = false
	lab.autonomous_cover.disabled_factions.append(LabCover.HOSTILE_FACTION_ID)
	var unit := lab.player_units[0]
	var open_field := unit.global_position
	var space := unit.get_world_3d().direct_space_state
	# TM-02: aún sin barrido de percepción, nada recordado.
	var blind := lab.threat_map.danger(unit, open_field)
	var remembered := unit.memory.records().size()
	check(blind == 0.0 and remembered == 0, "TM-02: con la memoria vacía (%d), peligro %.2f donde B lo vería" % [remembered, blind])
	for entity_id in ["B-SOL-01", "B-SOL-02"]:
		var other := lab.registry.get_entity(entity_id) as Soldier
		lab.damage.apply(lab.damage.new_event("test", entity_id, other.get_center(), "test_fatal", other.health.max_health, lab.clock.tick))
	for frame in WATCH_FRAMES:
		await tree.physics_frame
	var knows := false
	for record in unit.memory.records():
		knows = knows or record.entity_id == THREAT_ID
	var exposed := lab.threat_map.danger(unit, open_field)
	var safest := 1.0
	var posts: Array[String] = []
	for ally in lab.player_units:
		var held := lab.cover.held_by(ally.entity_id)
		if held != null:
			var value := lab.threat_map.danger(unit, held.position)
			safest = minf(safest, value)
			posts.append("%s %.2f" % [held.candidate_id, value])
	check(knows and exposed > 0.6 and safest < 0.3,
		"TM-01: conoce a B-SOL-03 (%s): campo abierto %.2f (> 0,6), coberturas %s (alguna < 0,3)" % [knows, exposed, posts])
	# TM-03: la misma rejilla dos veces.
	var threats := unit.memory.strongest(ThreatMap.MAX_THREATS)
	for pass_index in 2:
		var before := lab.threat_map.rays
		for ix in range(-8, 9):
			for iz in range(-8, 9):
				lab.threat_map.danger_from(threats, space, unit.global_position + Vector3(ix * 2.0, 0, iz * 2.0))
		if pass_index == 1:
			check(lab.threat_map.rays == before, "TM-03: la segunda vuelta de 289 puntos no lanza rayos (%d)" % [lab.threat_map.rays - before])
	# TM-04: la vista.
	lab.selection.select_squad(lab.squads.squad_of(unit.entity_id), false)
	for other in lab.player_units.slice(1):
		lab.selection.deselect_unit(other)
	lab.threat_map_view.visible = true
	lab.threat_map_view.refresh()
	var view := lab.threat_map_view
	check(view.cell_count == 289 and view.hot_count > 0 and view.hot_count < view.cell_count,
		"TM-04: F11 dibuja %d celdas, %d peligrosas" % [view.cell_count, view.hot_count])
	await _h.dispose()
