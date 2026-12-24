class_name TestSuite
extends RefCounted

## Base de las suites. Cada suite sobrescribe `run()`, que puede usar `await`.

var tree: SceneTree
var checks: int = 0
var failures: int = 0
## D194: las suites que miden la animación cuadro a cuadro (pie apoyado, fusil sin saltos) la
## quieren a cada cuadro, sin el nivel de detalle por tamaño en pantalla.
var full_rate_animation: bool = false


func run() -> void:
	pass


func check(condition: bool, label: String) -> void:
	checks += 1
	print("  %s: %s" % ["PASS" if condition else "FAIL", label])
	if not condition:
		failures += 1
