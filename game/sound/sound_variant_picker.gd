class_name SoundVariantPicker
extends RefCounted

## Elige qué grabación suena y con qué tono (doc 20 §7, JUG-182 S-1b):
## - nunca la misma grabación dos veces seguidas en una ficha (si tiene más de una);
## - con 3 o más, evita además las que sonaron hace menos de `variant_cooldown_s`, si queda alguna;
## - tono al azar dentro de ± `pitch_random_semitones` de la ficha.
## Tiene su propio generador al azar con semilla fija: nunca usa la semilla de la batalla, y la misma
## semilla da siempre la misma secuencia (pruebas y laboratorio).
## JUG-209 (firma por tirador): con un tirador (`shooter_key` ≠ 0) y `shooter_signature` > 0 se suma un
## corrimiento fijo de tono y de volumen, y con 3 o más grabaciones elige solo dentro de su grupo
## preferido. Todo sale de una cuenta fija sobre el id del tirador: no gasta números al azar (la
## secuencia del generador es la misma con o sin firma).

const DEFAULT_SEED: int = 20261201
## Una grabación usada hace menos de esto se evita si hay otra disponible (s del reloj de sonido).
const VARIANT_COOLDOWN_S: float = 0.25
## JUG-209: firma con `shooter_signature` = 1: hasta ± estos semitonos y dB.
const SIGNATURE_SEMITONES: float = 0.5
const SIGNATURE_DB: float = 1.0
## JUG-209: parte de las grabaciones que forma el grupo preferido de cada tirador (como mínimo 2).
const SIGNATURE_SUBSET_SHARE: float = 0.6
const _MASK32: int = 0xFFFFFFFF


## Estado de una ficha: última variante y hora de uso de cada una.
class VariantState:
	extends RefCounted
	var last: int = -1
	var used_at := PackedFloat64Array()


var variant_cooldown_s: float = VARIANT_COOLDOWN_S
## Resultado de la última elección.
var last_pitch_scale: float = 1.0
var last_semitones: float = 0.0
## JUG-209: firma de la última elección (ya incluida en `last_semitones` y `last_pitch_scale`).
var last_signature_semitones: float = 0.0
var last_signature_db: float = 0.0
var _rng := RandomNumberGenerator.new()
## Por ficha (id de instancia): VariantState.
var _states: Dictionary = {}
var _candidates := PackedInt32Array()


func _init(seed_value: int = DEFAULT_SEED) -> void:
	reseed(seed_value)


func reseed(seed_value: int) -> void:
	_rng.seed = seed_value
	_states.clear()


func rng_seed() -> int:
	return _rng.seed


## Estado del generador (pruebas: la firma no gasta números al azar).
func rng_state() -> int:
	return _rng.state


## JUG-209: clave de un tirador a partir de su id persistente (siempre la misma; 0 = sin tirador).
static func shooter_key(shooter_id: String) -> int:
	if shooter_id.is_empty():
		return 0
	var key := shooter_id.hash() & _MASK32
	return key if key != 0 else 1


## JUG-209: número fijo entre −1 y 1 que sale de `key` y `salt` (mezcla de enteros de 32 bits).
static func signature_unit(key: int, salt: int) -> float:
	var x := (key ^ (salt * 0x9E3779B1)) & _MASK32
	x = (((x >> 16) ^ x) * 0x45D9F3B) & _MASK32
	x = (((x >> 16) ^ x) * 0x45D9F3B) & _MASK32
	x = (x >> 16) ^ x
	return float(x) / float(_MASK32) * 2.0 - 1.0


## JUG-209: firma (semitonos, dB) de un tirador con la perilla `amount` (0 = ninguna).
static func signature_of(key: int, amount: float) -> Vector2:
	if key == 0 or amount <= 0.0:
		return Vector2.ZERO
	return Vector2(amount * SIGNATURE_SEMITONES * signature_unit(key, 1), amount * SIGNATURE_DB * signature_unit(key, 2))


## JUG-209: grupo preferido de un tirador entre `count` grabaciones: (primera, cuántas). Las grabaciones
## del grupo son seguidas (dando la vuelta). Con menos de 3 grabaciones, todas.
static func signature_subset(key: int, count: int) -> Vector2i:
	if key == 0 or count < 3:
		return Vector2i(0, count)
	var size := clampi(ceili(count * SIGNATURE_SUBSET_SHARE), 2, count)
	var first := clampi(floori((signature_unit(key, 3) * 0.5 + 0.5) * count), 0, count - 1)
	return Vector2i(first, size)


## Índice de la variante elegida para `definition` a la hora `now`, o −1 si no tiene grabaciones.
## También fija `last_pitch_scale` y `last_semitones`. `shooter` (JUG-209): clave del tirador
## (`shooter_key`); 0 = sin firma.
func pick(definition: SoundEventDefinition, now: float, shooter: int = 0) -> int:
	var count := definition.variants.size()
	if count == 0:
		return -1
	var amount := definition.shooter_signature if shooter != 0 else 0.0
	var choice := 0
	if amount > 0.0:
		var subset := signature_subset(shooter, count)
		# Cada tirador lleva su propia cuenta de «no repetir» dentro de su grupo.
		choice = choose(definition.get_instance_id() ^ (shooter << 21), count, now, subset.x, subset.y)
	else:
		choice = choose(definition.get_instance_id(), count, now)
	var spread := definition.pitch_random_semitones
	if spread > 0.0:
		last_semitones = _rng.randf_range(-spread, spread)
	else:
		last_semitones = 0.0
	var signature := signature_of(shooter, amount)
	last_signature_semitones = signature.x
	last_signature_db = signature.y
	last_semitones += signature.x
	last_pitch_scale = pow(2.0, last_semitones / 12.0) if last_semitones != 0.0 else 1.0
	return choice


## JUG-200: desvío de volumen al azar (dB) dentro de ± `volume_variation_db` de la ficha, con el mismo
## generador (la misma semilla da la misma secuencia). Con 0 no gasta números al azar: las secuencias de
## variantes y tonos de las fichas sin variación no cambian.
func volume_offset(definition: SoundEventDefinition) -> float:
	var spread := definition.volume_variation_db
	if spread <= 0.0:
		return 0.0
	return _rng.randf_range(-spread, spread)


## Elige entre `count` grabaciones de una capa identificada por `key` (sin tono): sin repetir la
## última y evitando las usadas hace poco. JUG-209: solo entre las `size` seguidas desde `first` (dando
## la vuelta); `size` 0 = todas.
func choose(key: int, count: int, now: float, first: int = 0, size: int = 0) -> int:
	var choice := first % maxi(count, 1)
	if size <= 0 or size > count:
		size = count
	if size > 1:
		var state: VariantState = _states.get(key)
		if state == null:
			state = VariantState.new()
			_states[key] = state
		# Se modifica una copia local y se devuelve (las listas empaquetadas son valores).
		var used := state.used_at
		state.used_at = PackedFloat64Array()
		if used.size() != count:
			used.resize(count)
			used.fill(-INF)
		# Candidatas: todas menos la última; con 3 o más, sin las que están en enfriamiento.
		var candidates := _candidates
		_candidates = PackedInt32Array()
		candidates.clear()
		for j in size:
			var i := (first + j) % count
			if i != state.last and now - used[i] >= variant_cooldown_s:
				candidates.append(i)
		if candidates.is_empty():
			for j in size:
				var i := (first + j) % count
				if i != state.last:
					candidates.append(i)
		choice = candidates[_rng.randi_range(0, candidates.size() - 1)]
		_candidates = candidates
		used[choice] = now
		state.used_at = used
		state.last = choice
	return choice
