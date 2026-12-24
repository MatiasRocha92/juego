class_name UtilityDecision
extends RefCounted

## F6-1 (D273): una decisión de utilidad, tal como la tomó un soldado. Común a toda conducta que
## elige entre opciones puntuadas (empezando por cambiar de cobertura): qué opciones miró, cuánto
## valía cada una y por qué términos, cuál eligió y el motivo. Solo datos copiados (sin
## referencias a estado mutable de los servicios): lo leen el HUD, la vista de depuración (F10) y
## las pruebas. Quien decide la crea entera y no la vuelve a tocar.

## Qué se decidía («cobertura», …).
var kind: String = ""
var tick: int = 0
## Opciones miradas: la primera es seguir como está (si la había).
var options: Array[UtilityOption] = []
## Índice en `options` de la elegida, o -1.
var chosen: int = -1
## Por qué: el motivo en palabras para el jugador.
var reason: String = ""
## Margen que tenía que superar una opción para cambiar (histéresis), o 0.
var margin: float = 0.0


func add(label: String, score: float, terms: Dictionary, position: Vector3 = Vector3.INF) -> UtilityOption:
	var option := UtilityOption.new()
	option.label = label
	option.score = score
	option.terms = terms.duplicate()
	option.position = position
	options.append(option)
	return option


func chosen_option() -> UtilityOption:
	return options[chosen] if chosen >= 0 and chosen < options.size() else null


## Opción de mayor puntuación (sin contar el margen).
func best_index() -> int:
	var best := -1
	for i in options.size():
		if best < 0 or options[i].score > options[best].score:
			best = i
	return best


## Una línea para el HUD: «cobertura: quedarse 0,62 (histéresis no superada: mejor C-12 0,70)».
func describe() -> String:
	var picked := chosen_option()
	var text := "%s: %s" % [kind, picked.short() if picked != null else "—"]
	if not reason.is_empty():
		text += " · %s" % reason
	var best := best_index()
	if best >= 0 and best != chosen:
		text += " (mejor sin margen: %s)" % options[best].short()
	return text


class UtilityOption:
	extends RefCounted
	var label: String = ""
	var score: float = 0.0
	## Término -> contribución ya ponderada (positiva suma, negativa resta).
	var terms: Dictionary = {}
	var position: Vector3 = Vector3.INF

	func short() -> String:
		return "%s %.2f" % [label, score]

	## Los términos de mayor peso, «prot +0,80 · ruta −0,12».
	func breakdown(limit: int = 4, separator: String = " · ") -> String:
		var keys := terms.keys()
		keys.sort_custom(func(a: String, b: String) -> bool: return absf(float(terms[a])) > absf(float(terms[b])))
		var parts := PackedStringArray()
		for key: String in keys.slice(0, limit):
			parts.append("%s %+.2f" % [key, float(terms[key])])
		return separator.join(parts)
