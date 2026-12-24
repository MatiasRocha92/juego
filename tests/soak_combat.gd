extends SceneTree

## Prueba de resistencia del combate, M2-8. Uso:
##   Godot --headless --fixed-fps 60 --path . --script res://tests/soak_combat.gd -- [--minutes 10] [--seed N] [--lab cover|bounds|field] [--no-inertia] [--dives]
## Devuelve 0 si no hubo errores del motor ni violaciones de invariantes y 1 en otro caso.

const DEFAULT_MINUTES: float = 10.0
const DEFAULT_SEED: int = 20261020


func _initialize() -> void:
	_run()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var minutes := float(_arg(args, "--minutes", str(DEFAULT_MINUTES)))
	var rng_seed := int(_arg(args, "--seed", str(DEFAULT_SEED)))
	# `--no-inertia`: con el movimiento de antes (D169, JUG-003).
	Locomotion.inertia_enabled = args.has("--inertia") or not args.has("--no-inertia")
	var catcher := ErrorCatcher.new()
	OS.add_logger(catcher)
	var started := Time.get_ticks_msec()
	print("[SOAK] %.1f min simulados, semilla %d, inercia %s" % [minutes, rng_seed, "encendida" if Locomotion.inertia_enabled else "apagada"])

	var scenes := {"weapon_space": preload("res://content/maps/labs/lab_weapon_space.tscn"),
		"combat": CombatSoak.LAB_COMBAT_SCENE, "cover": CombatSoak.LAB_COVER_SCENE,
		"bounds": CombatSoak.LAB_BOUNDS_SCENE, "field": CombatSoak.LAB_FIELD_SCENE}
	var scene: PackedScene = scenes.get(_arg(args, "--lab", "combat"), CombatSoak.LAB_COMBAT_SCENE)
	print("[SOAK] laboratorio: %s" % scene.resource_path)
	var soak := CombatSoak.new(self, rng_seed, scene)
	soak.include_dives = args.has("--dives")
	await soak.run(minutes)

	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	OS.remove_logger(catcher)
	print("[SOAK] %s" % soak.summary())
	if soak.include_dives:
		print("[SOAK] DIVE aceptados: %d" % soak.dives)
	print("[SOAK] errores del motor: %d · huérfanos: %d · tiempo real: %.1f s" % [
		catcher.count, orphans, (Time.get_ticks_msec() - started) / 1000.0])
	for line in soak.violations + catcher.samples:
		print("[SOAK]   %s" % line)
	var ok := catcher.count == 0 and soak.violation_count == 0 and orphans == 0 and soak.shots > 0
	if soak.include_dives and soak.dives == 0:
		ok = false
	print("[SOAK] RESULTADO: %s" % ("OK" if ok else "FALLÓ"))
	quit(0 if ok else 1)


func _arg(args: PackedStringArray, name: String, fallback: String) -> String:
	var index := args.find(name)
	return args[index + 1] if index >= 0 and index + 1 < args.size() else fallback
