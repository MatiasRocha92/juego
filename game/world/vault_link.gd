class_name VaultLink
extends NavigationLink3D

## JUG-065 (D249): enlace de navegación sobre un obstáculo saltable. Lo crea VaultVolume; une los
## dos lados del obstáculo (en los dos sentidos) y guarda lo que Locomotion necesita para el
## salto: la línea media del obstáculo, su normal, su altura y su fondo.

## Capa de navegación de los enlaces de salto (bit 2). El agente la incluye sólo cuando saltar le
## ahorra camino de verdad (Locomotion.VAULT_MIN_SAVING): con polígonos grandes, el A* de Godot
## elegía un enlace aunque fuera un desvío de varios metros.
const NAV_LAYER: int = 2

## Altura del obstáculo sobre el suelo (m).
var obstacle_height: float = 0.0
## Fondo del obstáculo (m), a lo largo de `normal`.
var obstacle_depth: float = 0.0
## Punto de la línea media del obstáculo, en el suelo, por donde cruza el enlace (global).
var crossing: Vector3 = Vector3.ZERO
## Normal horizontal del obstáculo (global), de un lado al otro.
var normal: Vector3 = Vector3.FORWARD
## Centro del obstáculo en el suelo (global) y cuánto se puede apartar de él a lo largo del
## obstáculo quien salta (medio largo menos un cuerpo de margen en cada punta).
var span_center: Vector3 = Vector3.ZERO
var half_span: float = 0.0
## JUG-174 (D380): más de 0: no se salta, se cruza despacio a paso constante en estos segundos (alambrada).
var crossing_seconds: float = 0.0
## Metros de ruta que tiene que ahorrar para usarlo (Locomotion): saltar, VAULT_MIN_SAVING; una alambrada, más.
var min_saving: float = 0.0
## JUG-176 (D391): trepar fuera de una trinchera (0 o más): distancia de `crossing` al borde de arriba, hacia el
## lado del fondo. Locomotion sube pegado a la pared y cruza el borde ya arriba (al bajar, baja pasado el borde).
var rim_back: float = -1.0


## Metros desde `point` hasta la línea media del obstáculo, medidos a lo largo de `direction`
## (positivo: el obstáculo está delante).
func ahead_of(point: Vector3, direction: Vector3) -> float:
	return GroundMath.flat(crossing - point).dot(direction)


## Distancia horizontal de `point` a la recta del enlace (de un lado al otro por `crossing`).
func lateral_of(point: Vector3) -> float:
	var offset := GroundMath.flat(point - crossing)
	return (offset - normal * offset.dot(normal)).length()


## Lo que hay que correr `point` a lo largo del obstáculo para que, saltando recto (a lo largo de
## `normal`), pase por encima y no por su punta: cero si se aparta del centro `half_span` o menos.
func span_shift(point: Vector3) -> Vector3:
	var offset := GroundMath.flat(point - span_center)
	var side := offset - normal * offset.dot(normal)
	var off := side.length()
	if off <= half_span:
		return Vector3.ZERO
	return -side / off * (off - half_span)
