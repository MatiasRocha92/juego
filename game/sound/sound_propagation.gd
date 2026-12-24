class_name SoundPropagation
extends RefCounted

## Cómo viaja el sonido hasta el punto de escucha (doc 20 §2–3, D407 y D409). Solo funciones puras:
## no guarda nada y se prueba sin audio.

## Velocidad del sonido en el aire (m/s).
const SPEED_OF_SOUND: float = 343.0
## Volumen que se considera silencio (dB).
const SILENCE_DB: float = -80.0
## A partir de esta parte del alcance el volumen baja hasta silencio en el borde.
const RANGE_FADE_START: float = 0.8
## Logaritmo natural de 10 (GDScript no tiene log10).
const LN10: float = 2.302585092994046


## Distancia en el plano del suelo, sin la altura (D407: la altura no suma demora).
static func ground_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Segundos que tarda el sonido en recorrer `ground_m` metros.
static func arrival_delay(ground_m: float) -> float:
	return maxf(ground_m, 0.0) / SPEED_OF_SOUND


## Distancia «de tono» (D409): la del suelo más el alto de la cámara por `zoom_factor`. Al alejar el
## zoom todo suena un poco más lejos, sin cambiar la demora.
static func tone_distance(ground_m: float, camera_height: float, zoom_factor: float = 1.0) -> float:
	return ground_m + zoom_factor * maxf(camera_height, 0.0)


## Volumen por distancia: −6 dB cada vez que se duplica la distancia desde `reference_m`; desde el 80 %
## de `range_m` baja hasta silencio en el 100 %.
static func distance_gain_db(tone_m: float, reference_m: float, range_m: float) -> float:
	var reference := maxf(reference_m, 0.01)
	var gain := -20.0 * log(maxf(tone_m, reference) / reference) / LN10
	if range_m <= 0.0:
		return gain
	var share := tone_m / range_m
	if share >= 1.0:
		return SILENCE_DB
	if share > RANGE_FADE_START:
		gain += linear_to_db(1.0 - (share - RANGE_FADE_START) / (1.0 - RANGE_FADE_START))
	return maxf(gain, SILENCE_DB)


## JUG-203: volumen por distancia de una cola grabada (reverberación): baja la mitad que el sonido
## directo (−3 dB cada vez que se duplica la distancia, porque la reverberación llena el lugar) y se
## desvanece igual en el borde del alcance.
static func tail_gain_db(tone_m: float, reference_m: float, range_m: float) -> float:
	var reference := maxf(reference_m, 0.01)
	var gain := -10.0 * log(maxf(tone_m, reference) / reference) / LN10
	var fade := range_fade(tone_m, range_m)
	if fade <= 0.0:
		return SILENCE_DB
	return maxf(gain + linear_to_db(fade), SILENCE_DB)


## JUG-203: cuánto queda (1 a 0) del desvanecimiento del borde del alcance: 1 hasta el 80 %, 0 en el
## 100 % (lo mismo que hace `distance_gain_db`, como factor).
static func range_fade(tone_m: float, range_m: float) -> float:
	if range_m <= 0.0:
		return 1.0
	var share := tone_m / range_m
	if share >= 1.0:
		return 0.0
	if share <= RANGE_FADE_START:
		return 1.0
	return 1.0 - (share - RANGE_FADE_START) / (1.0 - RANGE_FADE_START)


## Banda de lejanía (0 = cerca … edges.size() = muy lejos) para una distancia de tono (S-1c).
static func band_for(tone_m: float, edges: PackedFloat32Array) -> int:
	for i in edges.size():
		if tone_m < edges[i]:
			return i
	return edges.size()


## Distancia de tono desde la que el eco empieza a crecer (m).
const TAIL_NEAR_M: float = 20.0


## Parte del sonido que va al eco (0–1): de `near_share` a 20 m a `far_share` en `far_m`, creciendo con
## el logaritmo de la distancia (nunca baja al alejarse). De lejos se oye más el eco que el golpe.
static func tail_share(tone_m: float, near_share: float, far_share: float, far_m: float) -> float:
	if far_m <= TAIL_NEAR_M:
		return far_share
	var t := clampf(log(maxf(tone_m, TAIL_NEAR_M) / TAIL_NEAR_M) / log(far_m / TAIL_NEAR_M), 0.0, 1.0)
	return lerpf(near_share, far_share, t)


## Peso de la grabación lejana real (0–1) en el tramo `blend` (desde, hasta) en metros de tono.
static func far_weight(tone_m: float, blend: Vector2) -> float:
	if blend.y <= blend.x:
		return 1.0 if tone_m >= blend.x else 0.0
	return clampf((tone_m - blend.x) / (blend.y - blend.x), 0.0, 1.0)


## Si un sonido que llega desde `ground_m` metros entra en su alcance.
static func in_range(ground_m: float, range_m: float) -> bool:
	return range_m <= 0.0 or ground_m < range_m
