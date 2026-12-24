extends TestSuite

## RTS-002 etapa 3 y RTS-003 etapa 1: versión corta de la prueba de resistencia (1 minuto
## simulado en cada laboratorio) para el runner habitual. La de 10 minutos (M2-8) se lanza
## con `tests/soak_combat.gd`.

const MINUTES: float = 1.0
const RNG_SEED: int = 20261020


func run() -> void:
	await _soak("combate", CombatSoak.LAB_COMBAT_SCENE)
	await _soak("cobertura", CombatSoak.LAB_COVER_SCENE)


func _soak(label: String, scene: PackedScene) -> void:
	var soak := CombatSoak.new(tree, RNG_SEED, scene)
	await soak.run(MINUTES)
	print("  %s: %s" % [label, soak.summary()])
	check(soak.ticks >= int(MINUTES * 3600.0), "%s: se simula al menos %.0f minuto de combate" % [label, MINUTES])
	check(soak.shots > 0 and soak.deaths > 0, "%s: hay combate: %d disparos y %d bajas" % [label, soak.shots, soak.deaths])
	check(soak.violation_count == 0, "%s: sin violaciones de invariantes %s" % [label, soak.violations])
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	check(tree.root.get_child_count() == 0 and orphans == 0,
		"%s: tras %d rondas no quedan nodos ni huérfanos (%d)" % [label, soak.rounds, orphans])
