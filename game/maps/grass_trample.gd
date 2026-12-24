class_name GrassTrample
extends Node

## JUG-267 (D527): pasto que doblan los soldados y se levanta solo. Cada cuadro arma la lista de puntos (x, z, radio,
## fuerza) que lee grass.gdshader: dónde está cada soldado (de pie, agachado o tendido: más ancho tendido; caído o
## muerto, también) y su estela, que pierde fuerza en RECOVER_SECONDS (la mata se vuelve a parar). Solo dibujo: no
## cambia GroundMarks ni da ocultación. Los más cercanos a la cámara primero (hasta MapGrass.TRAIL_MAX).

const RADIUS_STANDING: float = 0.45
const RADIUS_PRONE: float = 0.85
## Cada cuánto deja un punto de estela (m) y cuánto tarda en levantarse.
const TRAIL_STEP_M: float = 0.45
const RECOVER_SECONDS: float = 4.0
const MAX_TRAIL_PER_SOLDIER: int = 6

var registry: EntityRegistry
## JUG-270: senderos: cada paso de soldado gasta el pasto en GroundMarks (puede faltar).
var marks: GroundMarks
var grass: MapGrass
var camera_source: Callable = Callable()
## Soldado -> estela: [Vector3 punto, float segundos de simulación, float radio].
var _trails: Dictionary = {}
var _time: float = 0.0


func _process(delta: float) -> void:
	if registry == null or grass == null:
		return
	_time += delta
	var points: Array[Vector4] = []
	var alive := {}
	for soldier in registry.soldiers():
		# Arriba de un vehículo no pisa el pasto (ni gasta sendero).
		if not is_instance_valid(soldier) or not soldier.is_inside_tree() or soldier.is_aboard():
			continue
		alive[soldier] = true
		var p := soldier.global_position
		var lying := soldier.is_dead() or (soldier.posture != null and soldier.posture.stance == Posture.Stance.PRONE)
		var radius := RADIUS_PRONE if lying else RADIUS_STANDING
		var trail: Array = _trails.get(soldier, [])
		if trail.is_empty() or (trail[-1][0] as Vector3).distance_to(p) > TRAIL_STEP_M:
			if marks != null and not trail.is_empty() and not lying:
				var step := p - (trail[-1][0] as Vector3)
				marks.wear(p, Vector2(step.x, step.z), marks.softness_at(p))
			trail.append([p, _time, radius])
			if trail.size() > MAX_TRAIL_PER_SOLDIER:
				trail.pop_front()
		_trails[soldier] = trail
		points.append(Vector4(p.x, p.z, radius, 1.0))
		for entry: Array in trail:
			var strength := 1.0 - (_time - float(entry[1])) / RECOVER_SECONDS
			if strength > 0.02 and (entry[0] as Vector3).distance_to(p) > 0.2:
				var q: Vector3 = entry[0]
				points.append(Vector4(q.x, q.z, float(entry[2]), strength))
	for soldier: Object in _trails.keys():
		if not alive.has(soldier):
			_trails.erase(soldier)
	var eye := Vector3.INF
	if camera_source.is_valid():
		eye = camera_source.call()
	elif get_viewport() != null and get_viewport().get_camera_3d() != null:
		eye = get_viewport().get_camera_3d().global_position
	if eye != Vector3.INF and points.size() > MapGrass.TRAIL_MAX:
		points.sort_custom(func(a: Vector4, b: Vector4) -> bool:
			return Vector2(a.x - eye.x, a.y - eye.z).length_squared() < Vector2(b.x - eye.x, b.y - eye.z).length_squared())
	grass.set_trail(PackedVector4Array(points))


## Puntos que se mandaron en el último cuadro (para las pruebas).
func trail_size() -> int:
	var total := 0
	for trail: Array in _trails.values():
		total += trail.size()
	return total
