class_name TerrainCrater
extends RefCounted

## JUG-105 (D295, F8-7, doc 12): cráter de una explosión en las alturas de un mapa (MapData). Solo
## datos: cambia `heights` y devuelve la zona de vértices tocada; colisión, malla, pasto y
## navegación los rehace quien llama (CraterService).
## Perfil, alrededor del punto de impacto:
## - cuenco en coseno de `radius` m que baja `depth` m en el centro (la pendiente más fuerte,
##   depth·π/(2·radius), a medio radio: con las medidas de los proyectiles, 30–35°, por debajo de
##   los 45° del navmesh, para que los soldados puedan bajar a cubrirse);
## - borde de tierra levantada alrededor (RIM_FACTOR · depth, a `radius` del centro, con caída
##   gaussiana de RIM_WIDTH · radius).
## Los cráteres se suman (varios impactos seguidos hacen un hoyo mayor), pero nunca bajan más de
## MAX_TOTAL_DEPTH ni suben más de MAX_RIM_RISE respecto de las alturas originales del mapa (`base`):
## repetir el mismo impacto no excava sin fin. El mismo impacto dos veces lo evita CraterService.
## JUG-143 (D337): `base` es el suelo de antes de cualquier cráter, también de los guardados con el
## campo (CraterService.ground_heights); antes, guardar el campo corría el límite y se podía cavar un
## pozo sin fondo.
## Rejilla de 1 m: un cráter de menos de 1 m de radio apenas toca un vértice (limitación del doc 12).
## JUG-142 (D336): ningún cráter es perfecto. Con una semilla del punto de impacto (el mismo impacto da
## siempre el mismo cráter):
## - el radio cambia con el ángulo (±IRREGULAR_RADIUS, tres armónicos): el contorno no es un círculo;
## - el labio sube y baja según el ángulo (de RIM_MIN a 1 + RIM_EXTRA veces), y en algunos tramos casi
##   desaparece (tierra que voló para un lado);
## - bultos de tierra dentro del cuenco (±INNER_LUMPS de la profundidad) y sobre el labio (terrones).

const RIM_FACTOR: float = 0.25
const RIM_WIDTH: float = 0.35
## Hasta dónde llega el borde, en radios.
const REACH: float = 1.8
const MAX_TOTAL_DEPTH: float = 2.5
const MAX_RIM_RISE: float = 0.6
const IRREGULAR_RADIUS: float = 0.24
const RIM_MIN: float = 0.25
const RIM_EXTRA: float = 0.8
const INNER_LUMPS: float = 0.2
const RIM_LUMPS: float = 0.35


## JUG-142: forma propia de un cráter (fases al azar de los armónicos y del ruido).
class Shape:
	extends RefCounted
	var phases := PackedFloat32Array()
	var noise := FastNoiseLite.new()


static func shape_for(center: Vector3) -> Shape:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(roundi(center.x * 10.0), roundi(center.z * 10.0)))
	var shape := Shape.new()
	for k in 6:
		shape.phases.append(rng.randf() * TAU)
	shape.noise.seed = rng.randi()
	shape.noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	shape.noise.frequency = 1.0
	return shape


## JUG-142: radio del cuenco en la dirección `angle` (radianes): tres armónicos (óvalo, lóbulos, mellas).
## JUG-146: también lo usa el hueco de la carpeta de asfalto (RoadBuilder).
static func local_radius_at(angle: float, radius: float, shape: Shape) -> float:
	var p := shape.phases
	var wobble := 0.55 * sin(2.0 * angle + p[0]) + 0.3 * sin(3.0 * angle + p[1]) + 0.15 * sin(5.0 * angle + p[2])
	return radius * (1.0 + IRREGULAR_RADIUS * wobble)


## JUG-142: cambio de altura en `offset` (x, z desde el centro) con la forma `shape`.
static func profile_at(offset: Vector2, radius: float, depth: float, shape: Shape) -> float:
	if radius <= 0.0 or depth <= 0.0:
		return 0.0
	var angle := offset.angle()
	var p := shape.phases
	var local_radius := local_radius_at(angle, radius, shape)
	var distance := offset.length()
	var change := 0.0
	if distance < local_radius:
		change -= depth * 0.5 * (1.0 + cos(PI * distance / local_radius))
		# Bultos en el cuenco (escala de medio radio), más suaves en el fondo.
		var n := shape.noise.get_noise_2d(offset.x * 2.0 / radius, offset.y * 2.0 / radius)
		change += n * INNER_LUMPS * depth * smoothstep(0.0, 0.6, distance / local_radius)
	# Labio: alto en unos tramos, casi nada en otros.
	var rim_wave := 0.5 + 0.5 * sin(angle * 2.0 + p[3]) * cos(angle + p[4]) + 0.25 * sin(4.0 * angle + p[5])
	var rim_scale := lerpf(RIM_MIN, 1.0 + RIM_EXTRA, clampf(rim_wave, 0.0, 1.0))
	var rim := (distance - local_radius) / (RIM_WIDTH * radius)
	var rim_height := RIM_FACTOR * depth * rim_scale * exp(-rim * rim)
	# Terrones sobre el labio.
	var clods := shape.noise.get_noise_2d(offset.x * 3.0 / radius + 31.0, offset.y * 3.0 / radius - 17.0)
	change += rim_height * (1.0 + RIM_LUMPS * clods)
	return change


## Cuánto cambia la altura a `distance` m del centro (negativo: baja).
static func profile(distance: float, radius: float, depth: float) -> float:
	if radius <= 0.0 or depth <= 0.0:
		return 0.0
	var change := 0.0
	if distance < radius:
		change -= depth * 0.5 * (1.0 + cos(PI * distance / radius))
	var rim := (distance - radius) / (RIM_WIDTH * radius)
	change += RIM_FACTOR * depth * exp(-rim * rim)
	return change


## Aplica el cráter en `center` (x, z). `base`: alturas originales del mapa (mismo tamaño que
## `data.heights`) para los límites. Devuelve la zona de vértices cambiada (vacía si nada).
static func apply(data: MapData, base: PackedFloat32Array, center: Vector3, radius: float, depth: float) -> Rect2i:
	if radius <= 0.0 or depth <= 0.0 or base.size() != data.heights.size():
		return Rect2i()
	var reach := radius * REACH
	var grid := data.grid_of(center)
	var cells := reach / MapData.CELL_M
	var x0 := maxi(0, floori(grid.x - cells))
	var x1 := mini(data.size_m, ceili(grid.x + cells))
	var z0 := maxi(0, floori(grid.y - cells))
	var z1 := mini(data.size_m, ceili(grid.y + cells))
	if x0 > x1 or z0 > z1:
		return Rect2i()
	var changed := false
	var shape := shape_for(center)
	for iz in range(z0, z1 + 1):
		for ix in range(x0, x1 + 1):
			var point := data.vertex_position(ix, iz)
			var offset := Vector2(point.x - center.x, point.z - center.z)
			if offset.length() > reach:
				continue
			var index := data.index_of(ix, iz)
			var current := data.heights[index]
			var value := clampf(current + profile_at(offset, radius, depth, shape), base[index] - MAX_TOTAL_DEPTH,
				base[index] + MAX_RIM_RISE)
			value = clampf(value, TerrainBrush.MIN_HEIGHT, TerrainBrush.MAX_HEIGHT)
			if absf(value - current) > 0.0005:
				data.set_height(ix, iz, value)
				changed = true
	return Rect2i(x0, z0, x1 - x0 + 1, z1 - z0 + 1) if changed else Rect2i()
