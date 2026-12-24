class_name SoundEventDefinition
extends Resource

## Ficha de un evento de sonido (doc 20 §8). Vive junto a su carpeta: `assets/sound/<grupo>/<id>/<id>.tres`
## con subcarpetas de grabaciones por capa (`main/` o `shot/`, `tail/`, `far/`, `mech/`, `debris/`, `whistle/`, `launch/`). SoundLibrary
## la carga y llena las grabaciones; no hay rutas que escribir. Datos inmutables: el estado de cada
## sonido va en SoundService.

enum Category { WEAPONS, EXPLOSIONS, IMPACTS, VOICES, AMBIENCE, UI }

## Casillas de capas (`layers`).
const LAYER_MAIN: int = 1
const LAYER_TAIL: int = 2
const LAYER_FAR: int = 4
const LAYER_MECH: int = 8
## S-3 (JUG-195): tierra y escombros que caen después de la explosión, silbido del proyectil que llega
## y disparo lejano de la pieza (mortero, cañón, lanzacohetes).
const LAYER_DEBRIS: int = 16
const LAYER_WHISTLE: int = 32
const LAYER_LAUNCH: int = 64
const ALL_LAYERS: int = 127
## Subcarpeta de cada capa (la principal acepta `main/` o, en las armas, `shot/`).
const LAYER_FOLDERS: Dictionary = {
	LAYER_MAIN: ["main", "shot"],
	LAYER_TAIL: ["tail"],
	LAYER_FAR: ["far"],
	LAYER_MECH: ["mech"],
	LAYER_DEBRIS: ["debris"],
	LAYER_WHISTLE: ["whistle"],
	LAYER_LAUNCH: ["launch"],
}
const LAYER_TEXT: Dictionary = {
	LAYER_MAIN: "principal",
	LAYER_TAIL: "cola",
	LAYER_FAR: "lejana",
	LAYER_MECH: "mecánica",
	LAYER_DEBRIS: "escombros",
	LAYER_WHISTLE: "silbido",
	LAYER_LAUNCH: "disparo lejano",
}

@export var event_id: String = ""
@export var display_name: String = ""
@export var category: Category = Category.EXPLOSIONS
## Volumen a la distancia de referencia (dB).
@export var volume_db: float = 0.0
## Hasta dónde se oye (m). Más lejos no se encola.
@export var audible_range_m: float = 3000.0
## Capas activas. Una capa solo suena si su subcarpeta tiene grabaciones.
@export_flags("Principal", "Cola", "Lejana", "Mecánica", "Escombros", "Silbido", "Disparo lejano") var layers: int = ALL_LAYERS
## Tono al azar (± semitonos): cada vez suena un poco distinto.
@export_range(0.0, 12.0, 0.1) var pitch_random_semitones: float = 0.5
## Variación de volumen al azar (± dB): cada disparo suena un poco más fuerte o más suave (JUG-200).
## 0 = siempre igual.
@export_range(0.0, 12.0, 0.1) var volume_variation_db: float = 0.0
## JUG-202: cuánto eco del entorno se le suma (0 = sin eco, 1 = el normal, 2 = el doble). Sin la capa
## «Cola» en `layers` tampoco lleva eco.
@export_range(0.0, 2.0, 0.05) var echo_amount: float = 1.0
## JUG-203: volumen de la cola grabada (`tail/`) respecto del sonido principal (dB). La cola grabada
## suena tal cual (sin pasar por el eco del entorno), empezando junto con el disparo.
@export_range(-30.0, 12.0, 0.5) var tail_volume_db: float = 0.0
## JUG-209: «Firma por tirador». Cada soldado suena un poco distinto con la misma ficha y siempre igual
## él mismo: tono (± 0,5 semitono con 1), volumen (± 1 dB con 1) y su propio grupo de grabaciones
## preferidas (con 3 o más). Sale del id del soldado, sin azar. 0 = apagado, 2 = el doble.
## JUG-212: también el «color»: cada soldado tiene uno de 4 (el original, más oscuro, más brillante o
## más hueco), una copia de la grabación con un ecualizador suave (SoundColorCache). Solo WAV.
@export_range(0.0, 2.0, 0.05) var shooter_signature: float = 1.0
## JUG-209: ráfagas. Si el mismo tirador vuelve a disparar antes de esto (s, medido cuando llega al
## oído), la cola (grabada y eco) del disparo anterior se apaga rápido: solo la última suena entera.
## 0 = nunca se corta.
@export_range(0.0, 1.0, 0.01) var burst_tail_window_s: float = 0.3
## JUG-209: cuánto tarda en apagarse esa cola (ms).
@export_range(10.0, 200.0, 5.0) var burst_tail_fade_ms: float = 45.0
## Prioridad (0–100): con todas las voces ocupadas, lo más importante le quita la voz a lo menos.
@export_range(0, 100) var priority: int = 50
## Qué explosiones del juego usan esta ficha (`ExplosiveDefinition.explosive_id`).
@export var explosive_ids: PackedStringArray = PackedStringArray()
## Qué armas del juego usan esta ficha (`WeaponDefinition.weapon_id`), para los disparos (S-2).
@export var weapon_ids: PackedStringArray = PackedStringArray()
## Qué materiales usan esta ficha de impacto (dirt, brick, concrete, metal, wood, body), S-2.
@export var material_ids: PackedStringArray = PackedStringArray()
## JUG-251: unión genérica con cualquier fuente del juego por su clave (SoundSource.key), por ejemplo
## `vehicle:bradley_m3a3:engine`, `smoke_launcher:m257_wp`, `rocket:rpg7_pg7v`, `armor_hit:25_apds`. Las listas
## de arriba equivalen a `explosive:<id>`, `weapon:<id>` y `material:<id>`. La lista completa de claves está en
## la página Revisar del laboratorio («Falta sonido») y en `tools/validate_sound.gd`.
@export var source_ids: PackedStringArray = PackedStringArray()
@export_group("Avanzado")
## Distancia a la que suena con `volume_db` (m).
@export var reference_distance_m: float = 10.0
## Enfriamiento (s): el mismo evento en el mismo lugar dentro de este tiempo se descarta.
@export var cooldown_s: float = 0.05
## Cuántas veces puede sonar esta ficha a la vez.
@export_range(1, 64) var max_instances: int = 8
## Tramo (desde, hasta; m de distancia de tono) en que la grabación lejana real (`far/`) reemplaza a la
## sintetizada: antes de «desde» solo la de cerca, después de «hasta» solo la lejana.
@export var far_blend_m: Vector2 = Vector2(300.0, 600.0)
## JUG-203: hasta dónde se oye la grabación lejana (m). Con grabaciones en `far/`, la ficha se oye hasta
## el mayor entre `audible_range_m` y este valor: la de cerca hasta su alcance, la lejana después.
@export var far_range_m: float = 2000.0
## Armas: la mecánica (cerrojo, eslabones) solo se oye hasta esta distancia de tono (m).
@export var mech_range_m: float = 30.0
## Armas: velocidad de la bala (m/s). Más de 343 = supersónica: hace crack al pasar cerca.
@export var bullet_speed_mps: float = 900.0
## Armas: ficha del crack que usa (su `event_id`, en `assets/sound/cracks/`). Vacío = el crack de prueba.
@export var crack_event_id: String = ""
## Explosiones (S-3): tierra y escombros (`debris/`) solo hasta esta distancia de tono (m).
@export var debris_range_m: float = 250.0
## Mortero, artillería y cohetes (S-3): el silbido de llegada (`whistle/`) solo se oye hasta esta
## distancia de tono del lugar del impacto (m).
@export var whistle_range_m: float = 300.0
## Disparo lejano de la pieza (`launch/`): hasta dónde se oye (m; D411: en todo el mapa) y su volumen
## a 100 m (dB).
@export var launch_range_m: float = 20000.0
@export var launch_volume_db: float = 0.0

## Grabaciones de cada capa: las llena SoundLibrary desde las subcarpetas (o el código, para los
## sonidos de prueba).
var variants: Array[AudioStream] = []
## Cola grabada (`tail/`, opcional): la reverberación del disparo. JUG-203: suena como capa propia,
## seca, empezando junto con el principal; el eco del entorno (`echo_amount`) va aparte.
var tail_variants: Array[AudioStream] = []
## Grabación real lejana (`far/`, opcional).
var far_variants: Array[AudioStream] = []
## Mecánica del arma, solo muy cerca (`mech/`, opcional).
var mech_variants: Array[AudioStream] = []
## Escombros, silbido y disparo lejano (S-3, opcionales).
var debris_variants: Array[AudioStream] = []
var whistle_variants: Array[AudioStream] = []
var launch_variants: Array[AudioStream] = []
## Carpeta de la ficha (la de su `.tres`); la fija SoundLibrary.
var folder: String = ""
## JUG-203: los dos extremos de `far_blend_m` por separado, para las perillas del laboratorio
## («Lejana: desde» y «Lejana: hasta»). No se guardan aparte: se guarda `far_blend_m`.
var far_blend_from_m: float:
	get:
		return far_blend_m.x
	set(value):
		far_blend_m = Vector2(value, maxf(value, far_blend_m.y))
var far_blend_to_m: float:
	get:
		return far_blend_m.y
	set(value):
		far_blend_m = Vector2(minf(value, far_blend_m.x), value)


## JUG-203: si la ficha tiene grabación lejana que puede sonar (capa marcada y archivos en `far/`).
func has_far() -> bool:
	return has_layer(LAYER_FAR) and not far_variants.is_empty()


## JUG-203: si la ficha tiene cola grabada que puede sonar (capa «Cola» marcada y archivos en `tail/`).
func has_recorded_tail() -> bool:
	return has_layer(LAYER_TAIL) and not tail_variants.is_empty()


## JUG-203: hasta dónde se oye la ficha: su alcance, o el de la grabación lejana si tiene y es mayor.
func effective_range_m() -> float:
	if has_far() and audible_range_m > 0.0:
		return maxf(audible_range_m, far_range_m)
	return audible_range_m


func has_layer(layer: int) -> bool:
	return layers & layer != 0


## Grabaciones de una capa (`LAYER_*`), o vacío si la capa está desmarcada.
func streams_for(layer: int) -> Array[AudioStream]:
	if not has_layer(layer):
		return []
	match layer:
		LAYER_TAIL:
			return tail_variants
		LAYER_FAR:
			return far_variants
		LAYER_MECH:
			return mech_variants
		LAYER_DEBRIS:
			return debris_variants
		LAYER_WHISTLE:
			return whistle_variants
		LAYER_LAUNCH:
			return launch_variants
	return variants


func set_streams(layer: int, streams: Array[AudioStream]) -> void:
	match layer:
		LAYER_MAIN:
			variants = streams
		LAYER_TAIL:
			tail_variants = streams
		LAYER_FAR:
			far_variants = streams
		LAYER_MECH:
			mech_variants = streams
		LAYER_DEBRIS:
			debris_variants = streams
		LAYER_WHISTLE:
			whistle_variants = streams
		LAYER_LAUNCH:
			launch_variants = streams
