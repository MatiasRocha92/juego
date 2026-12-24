class_name SoundCueReport
extends RefCounted

## Lo que pasó con un evento de sonido (para el laboratorio y las pruebas).

enum Outcome {
	PENDING, PLAYED, OUT_OF_RANGE, NO_VOICE, NO_STREAM, DROPPED_QUEUE_FULL, CLEARED,
	NO_VOICE_CATEGORY, NO_VOICE_EVENT, MASKED, COOLDOWN,
}

const OUTCOME_TEXT: Dictionary = {
	Outcome.PENDING: "en camino",
	Outcome.PLAYED: "sonó",
	Outcome.OUT_OF_RANGE: "fuera de alcance",
	Outcome.NO_VOICE: "sin voz libre (límite total)",
	Outcome.NO_STREAM: "la ficha no tiene grabaciones",
	Outcome.DROPPED_QUEUE_FULL: "descartado: cola llena",
	Outcome.CLEARED: "descartado: se vació la cola",
	Outcome.NO_VOICE_CATEGORY: "sin voz libre (límite de la categoría)",
	Outcome.NO_VOICE_EVENT: "sin voz libre (límite de la ficha)",
	Outcome.MASKED: "tapado por un sonido más fuerte",
	Outcome.COOLDOWN: "enfriamiento: se repite en el mismo lugar",
}

var event_id: String = ""
var position: Vector3 = Vector3.ZERO
## Punto de escucha en el momento del evento.
var listener_point: Vector3 = Vector3.ZERO
var ground_distance: float = 0.0
var tone_distance: float = 0.0
## Demora calculada (s).
var delay: float = 0.0
## Hora del reloj de sonido en que se encoló y en que salió de la cola (s).
var scheduled_at: float = 0.0
var played_at: float = -1.0
var gain_db: float = 0.0
var bus: StringName = &""
var voice: int = -1
var outcome: Outcome = Outcome.PENDING
## Puntaje con el que pidió voz (prioridad + categoría − distancia).
var score: float = 0.0
## Grabación elegida (índice en las variantes) y tono (factor de velocidad y semitonos).
var variant: int = -1
var pitch_scale: float = 1.0
var semitones: float = 0.0
## Si para sonar le quitó la voz a otro sonido: el evento cortado.
var stole_from: String = ""
## JUG-209: si ese robo fue por la regla de las colas (la voz ya había pasado su golpe) y cuánto llevaba
## sonando la voz robada (s).
var stole_tail: bool = false
var stolen_age_s: float = 0.0
## Si otro sonido más importante le quitó la voz mientras sonaba.
var cut_short: bool = false
## Marca HDR (el más fuerte reciente) al llegar, en dB.
var hdr_mark_db: float = 0.0
## Lejanía (S-1c): banda (0 cerca … 4 muy lejos), parte que va al eco y peso de la grabación lejana.
var band: int = 0
var tail_share: float = 0.0
var far_weight: float = 0.0
## Entorno del lugar del disparo (SoundMixer.EchoSpace) y su bus de eco.
var environment: int = 0
var echo_bus: StringName = &""
## Capas que sonaron: "main" (principal), "tail_rec" (cola grabada, JUG-203), "tail" (eco del entorno),
## "far" (grabación lejana) y "mech" (mecánica).
var layers := PackedStringArray()
## JUG-203, solo con `SoundService.explain_layers` (el laboratorio): por qué no sonó cada capa que la
## ficha podría tener (capa → motivo en español).
var missing: Dictionary = {}
var tail_voice: int = -1
## JUG-203: cola grabada: su voz y su volumen antes de la variación al azar (dB).
var tail_rec_voice: int = -1
var tail_rec_db: float = SoundPropagation.SILENCE_DB
var mech_voice: int = -1
## Impactos (S-2): material tocado.
var material: String = ""
var far_voice: int = -1
## Edificios (S-4): la fuente está dentro de un edificio; paredes contadas hasta el punto de escucha
## (D269, como mucho 3); por dónde sale (SoundOcclusion.Opening); paredes que quedan tras la abertura
## (cada una cuenta como el doble de distancia); y si suena apagado (bus «_Muffled»).
var inside: bool = false
var walls: int = 0
var opening: int = 0
var effective_walls: int = 0
var muffled: bool = false
## Casas en el medio (S-4b, JUG-198): paredes de otros edificios que corta la línea hasta el punto de
## escucha (contadas hasta el tope), cuántos edificios son, cuántos se saltaron porque la línea pasa por
## encima del techo, cuánto cuentan por la distancia (1 cerca, 0 desde 300 m: el sonido lejano llega
## por encima de los techos) y las paredes que de verdad alargan la distancia (las de adentro que
## quedan más estas por su parte; cada una cuenta como el doble de distancia).
var blocked_walls: int = 0
var blocked_buildings: int = 0
var over_roofs: int = 0
var blocked_share: float = 0.0
var occlusion_walls: float = 0.0
## S-4c (JUG-200): llega rodeando las casas por la calle (cuesta menos que atravesarlas): su costo en
## paredes equivalentes (antes de la parte por la distancia), metros de más del camino (suman demora) y
## esquinas que dobla (cada una, una banda menos de agudos).
var detour: bool = false
var detour_walls: float = 0.0
var detour_extra_m: float = 0.0
var detour_bends: int = 0
## Variación de volumen al azar que tocó en esta reproducción (dB, JUG-200).
var volume_variation_db: float = 0.0
## JUG-209: tirador (id del soldado, "" = sin tirador) y su clave; la firma que le tocó (semitonos y
## dB, ya incluidos en `semitones` y `gain_db`); y cuántas colas de su disparo anterior cortó (ráfaga).
var shooter: String = ""
var shooter_key: int = 0
var signature_semitones: float = 0.0
var signature_db: float = 0.0
var cut_tails: int = 0
## JUG-212: color del tirador (SoundColorCache: 0 = el original) y si sonó ya con la copia coloreada
## (la primera vez suena la original mientras se calcula).
var signature_color: int = 0
var colored: bool = false


## JUG-203: nombre en español de cada capa de `layers` y `missing`.
const LAYER_TEXT: Dictionary = {
	"main": "principal",
	"tail_rec": "cola grabada",
	"tail": "eco",
	"far": "lejana",
	"mech": "mecánica",
}
const LAYER_ORDER: PackedStringArray = ["main", "tail_rec", "tail", "far", "mech"]


func outcome_text() -> String:
	return OUTCOME_TEXT[outcome]


## JUG-203: anota por qué no sonó la capa `layer` (solo si se pide explicar las capas).
func miss(layer: String, reason: String) -> void:
	missing[layer] = reason


## JUG-203: capas que sonaron, en español y en orden («principal, cola grabada, eco»).
func layers_text() -> String:
	var names := PackedStringArray()
	for layer in LAYER_ORDER:
		if layers.has(layer):
			names.append(LAYER_TEXT[layer])
	return ", ".join(names)


## Por qué suena apagado o claro, en español: dentro de un edificio y casas en el medio («» si la fuente
## está afuera y nada la tapa).
func occlusion_text() -> String:
	var parts := PackedStringArray()
	if inside:
		var through := ""
		if opening != SoundOcclusion.Opening.NONE:
			through = ", sale por %s" % SoundOcclusion.OPENING_TEXT[opening]
		parts.append("dentro de un edificio: %s%s" % [_walls_text(walls), through])
	if blocked_walls > 0:
		var houses := "1 casa" if blocked_buildings == 1 else "%d casas" % blocked_buildings
		var text := "detrás de %s%s: %s" % [houses, " más" if inside else "", _walls_text(blocked_walls)]
		if detour:
			text = "rodea %s%s por la calle: %s, %d m más" % [houses, " más" if inside else "",
				"1 esquina" if detour_bends == 1 else "%d esquinas" % detour_bends, roundi(detour_extra_m)]
		if blocked_share < 0.999:
			text += " (de lejos cuentan %d %%)" % roundi(blocked_share * 100.0)
		parts.append(text)
	elif over_roofs > 0:
		parts.append("pasa por encima de los techos")
	if parts.is_empty():
		return ""
	var how := "apagado" if muffled else ("claro, con menos agudos" if detour else "claro")
	return "%s; %s" % ["; ".join(parts), how]


static func _walls_text(count: int) -> String:
	return "1 pared" if count == 1 else "%d paredes" % count
