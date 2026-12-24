class_name SoundSegmentClassifier
extends RefCounted

## JUG-251: lo que el analizador de grabaciones aprende de las correcciones del usuario. Guarda cada trozo
## revisado como ejemplo (sus rasgos y la etiqueta que eligió el usuario) en un archivo del proyecto y, al
## proponer, busca los K ejemplos más parecidos (vecinos más cercanos, con los rasgos llevados a la misma escala).
## Su voto se mezcla con las reglas: con pocos ejemplos pesan las reglas; con muchos, lo aprendido
## (peso = ejemplos / (ejemplos + BLEND_HALF)). Necesita ejemplos de al menos dos clases para opinar.
## No es una red neuronal ni usa nada externo: es estadística chica que se puede leer y borrar.

const DEFAULT_PATH: String = "res://assets/sound/_analizador/ejemplos.json"
const VERSION: int = 1
const K: int = 5
## Con esta cantidad de ejemplos lo aprendido pesa la mitad.
const BLEND_HALF: float = 12.0
## Tope de ejemplos guardados (se olvidan los más viejos).
const MAX_EXAMPLES: int = 3000
## Desvío mínimo por rasgo al llevarlos a la misma escala (evita dividir por casi cero).
const MIN_STD: float = 0.05

var path: String = DEFAULT_PATH
## Ejemplos: {"f": PackedFloat32Array, "label": int, "from": String}.
var examples: Array[Dictionary] = []
var _mean := PackedFloat32Array()
var _std := PackedFloat32Array()
var _dirty_stats: bool = true


## Lee los ejemplos de `file_path` (sin archivo: vacío, sin error).
static func load_from(file_path: String = DEFAULT_PATH) -> SoundSegmentClassifier:
	var classifier := SoundSegmentClassifier.new()
	classifier.path = file_path
	if not FileAccess.file_exists(file_path):
		return classifier
	var text := FileAccess.get_file_as_string(file_path)
	var data: Variant = JSON.parse_string(text)
	if not data is Dictionary:
		return classifier
	for item: Variant in (data as Dictionary).get("examples", []):
		if not item is Dictionary:
			continue
		var raw: Array = (item as Dictionary).get("f", [])
		var label := SoundRecordingAnalyzer.KIND_KEYS.find(str((item as Dictionary).get("label", "")))
		if raw.size() != SoundRecordingAnalyzer.FEATURE_NAMES.size() or label < 0:
			continue
		var features := PackedFloat32Array()
		for v: Variant in raw:
			features.append(float(v))
		classifier.examples.append({"f": features, "label": label, "from": str((item as Dictionary).get("from", ""))})
	return classifier


## Guarda los ejemplos (crea la carpeta y un `.gdignore`: no es un recurso del juego).
func save() -> Error:
	var dir := path.get_base_dir()
	if not DirAccess.dir_exists_absolute(dir):
		var error := DirAccess.make_dir_recursive_absolute(dir)
		if error != OK:
			return error
	var ignore := dir.path_join(".gdignore")
	if not FileAccess.file_exists(ignore):
		var marker := FileAccess.open(ignore, FileAccess.WRITE)
		if marker != null:
			marker.close()
	var items: Array = []
	for example in examples:
		items.append({"f": Array(example["f"] as PackedFloat32Array), "label": SoundRecordingAnalyzer.KIND_KEYS[int(example["label"])],
			"from": example.get("from", "")})
	var data := {"version": VERSION, "features": Array(SoundRecordingAnalyzer.FEATURE_NAMES), "examples": items}
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return OK


## Agrega un ejemplo (un trozo revisado por el usuario).
func learn(features: PackedFloat32Array, label: int, from: String = "") -> void:
	if features.size() != SoundRecordingAnalyzer.FEATURE_NAMES.size() or label < 0 or label >= SoundRecordingAnalyzer.KIND_KEYS.size():
		return
	examples.append({"f": features.duplicate(), "label": label, "from": from})
	while examples.size() > MAX_EXAMPLES:
		examples.remove_at(0)
	_dirty_stats = true


## Olvida todo lo aprendido (el archivo se reescribe al guardar).
func forget() -> void:
	examples.clear()
	_dirty_stats = true


## Ejemplos por clase.
func counts() -> PackedInt32Array:
	var out := PackedInt32Array([0, 0, 0, 0])
	for example in examples:
		out[int(example["label"])] += 1
	return out


## Cuánto pesa lo aprendido (0 si no puede opinar).
func weight() -> float:
	var classes := 0
	for n in counts():
		if n > 0:
			classes += 1
	if classes < 2:
		return 0.0
	return examples.size() / (examples.size() + BLEND_HALF)


## Voto de los vecinos más cercanos (probabilidades por clase; todo 0 si no hay ejemplos).
func vote(features: PackedFloat32Array) -> PackedFloat32Array:
	var out := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	if examples.is_empty():
		return out
	_update_stats()
	var best: Array = []
	for example in examples:
		var d := _distance(features, example["f"])
		best.append([d, int(example["label"])])
	best.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var total := 0.0
	for i in mini(K, best.size()):
		var w := 1.0 / (0.05 + float(best[i][0]))
		out[int(best[i][1])] += w
		total += w
	for k in out.size():
		out[k] /= maxf(total, 1e-9)
	return out


## Mezcla las reglas con lo aprendido.
func blend(features: PackedFloat32Array, rules: PackedFloat32Array) -> PackedFloat32Array:
	var w := weight()
	if w <= 0.0:
		return rules
	var learned := vote(features)
	var out := PackedFloat32Array()
	for k in rules.size():
		out.append(rules[k] * (1.0 - w) + learned[k] * w)
	return out


func _distance(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	var sum := 0.0
	for i in a.size():
		var z := (a[i] - b[i]) / _std[i]
		sum += z * z
	return sqrt(sum)


func _update_stats() -> void:
	if not _dirty_stats:
		return
	var n := SoundRecordingAnalyzer.FEATURE_NAMES.size()
	_mean.resize(n)
	_std.resize(n)
	for i in n:
		var s := 0.0
		for example in examples:
			s += (example["f"] as PackedFloat32Array)[i]
		var mean := s / examples.size()
		var v := 0.0
		for example in examples:
			var dv := (example["f"] as PackedFloat32Array)[i] - mean
			v += dv * dv
		_mean[i] = mean
		_std[i] = maxf(sqrt(v / examples.size()), MIN_STD)
	_dirty_stats = false
