class_name MapEditHistory
extends RefCounted

## WB-1 (JUG-094): deshacer y rehacer del creador de mapas. Cada operación guarda lo justo para
## ir y volver:
## - trazo de pincel: las alturas de la zona tocada antes y después (`begin_stroke` /
##   `end_stroke`; mientras se arrastra, `extend_stroke` amplía la zona y guarda las alturas
##   previas de los vértices nuevos);
## - aparición añadida o borrada: su diccionario;
## - objeto añadido o borrado (su diccionario) o modificado (antes y después; WB-2, JUG-095);
## - varios objetos añadidos de una vez (valla en línea; JUG-101).
## - camino añadido, borrado o cambiado (JUG-145), con el pasto alto que quitó.
## Una operación nueva borra lo que se podía rehacer. Como mucho MAX_STEPS en la pila.

signal changed

const MAX_STEPS: int = 200

class Step:
	extends RefCounted
	var kind: String = ""
	## Trazo: índice de vértice -> altura antes / después.
	var before: Dictionary = {}
	var after: Dictionary = {}
	## Aparición u objeto (al añadir o borrar).
	var spawn: Dictionary = {}
	## WB-4: pintura de suelo: índice de vértice -> pesos (entero de 4 bytes) antes / después, y
	## las capas antes / después (pintar puede añadir una).
	var weights_before: Dictionary = {}
	var weights_after: Dictionary = {}
	var layers_before: Array[String] = []
	## JUG-157: marca de pintado a mano: índice -> 0/1 antes / después.
	var manual_before: Dictionary = {}
	var manual_after: Dictionary = {}
	## JUG-158: pasto alto tocado por el pintado automático: índice -> densidad antes / después.
	var grass_before: Dictionary = {}
	var grass_after: Dictionary = {}
	var layers_after: Array[String] = []
	## Objeto modificado: su diccionario antes y después.
	var item_before: Dictionary = {}
	var item_after: Dictionary = {}
	## JUG-101: varios objetos añadidos juntos (valla en línea): sus diccionarios.
	var items: Array[Dictionary] = []
	## JUG-147: terreno aplanado por un camino: índice de vértice -> Vector2(antes, después).
	var heights: Dictionary = {}
	## JUG-162: terreno original guardado de la obra de tierra: índice -> Vector2(antes, después); NAN:
	## sin guardar.
	var earth_base: Dictionary = {}

var _done: Array[Step] = []
var _undone: Array[Step] = []
var _stroke: Step = null
var _ground_had_weights: bool = false


func can_undo() -> bool:
	return not _done.is_empty()


func can_redo() -> bool:
	return not _undone.is_empty()


func begin_stroke() -> void:
	_stroke = Step.new()
	_stroke.kind = "stroke"


## Antes de aplicar el pincel a la zona `area`: guarda la altura previa de los vértices que aún no
## tenía el trazo.
func extend_stroke(data: MapData, area: Rect2i) -> void:
	if _stroke == null:
		begin_stroke()
	for iz in range(area.position.y, area.end.y):
		for ix in range(area.position.x, area.end.x):
			var index := data.index_of(ix, iz)
			if not _stroke.before.has(index):
				_stroke.before[index] = data.heights[index]


## WB-4: empieza un trazo de pintura de suelo (guarda las capas y los pesos de antes, que pueden no
## existir todavía).
func begin_ground_stroke(data: MapData) -> void:
	_stroke = Step.new()
	_stroke.kind = "ground"
	_stroke.layers_before = data.ground_layers.duplicate()
	_ground_had_weights = not data.ground_weights.is_empty()


func extend_ground_stroke(data: MapData, area: Rect2i) -> void:
	if _stroke == null or _stroke.kind != "ground":
		begin_ground_stroke(data)
	for iz in range(area.position.y, area.end.y):
		for ix in range(area.position.x, area.end.x):
			var index := data.index_of(ix, iz)
			if not _stroke.weights_before.has(index):
				_stroke.weights_before[index] = data.ground_word(index)
				_stroke.manual_before[index] = 1 if data.is_ground_manual(index) else 0


## JUG-158: anota un solo vértice del trazo de suelo antes de cambiarlo (pesos, marca y pasto): así un
## pintado de todo el mapa guarda solo lo que cambia.
func note_ground(data: MapData, index: int) -> void:
	if _stroke == null or _stroke.kind != "ground":
		begin_ground_stroke(data)
	if not _stroke.weights_before.has(index):
		_stroke.weights_before[index] = data.ground_word(index)
		_stroke.manual_before[index] = 1 if data.is_ground_manual(index) else 0
	if not _stroke.grass_before.has(index):
		_stroke.grass_before[index] = data.grass_density[index] if index < data.grass_density.size() else 0


## WB-4 (JUG-098): trazo de pasto alto (densidad por vértice antes / después en `before` / `after`).
func begin_grass_stroke(data: MapData) -> void:
	_stroke = Step.new()
	_stroke.kind = "grass"
	_stroke.spawn = {"had_grass": not data.grass_density.is_empty()}


func extend_grass_stroke(data: MapData, area: Rect2i) -> void:
	if _stroke == null or _stroke.kind != "grass":
		begin_grass_stroke(data)
	for iz in range(area.position.y, area.end.y):
		for ix in range(area.position.x, area.end.x):
			var index := data.index_of(ix, iz)
			if not _stroke.before.has(index):
				_stroke.before[index] = data.grass_density[index] if not data.grass_density.is_empty() else 0


func end_grass_stroke(data: MapData) -> bool:
	if _stroke == null or _stroke.kind != "grass":
		return false
	var step := _stroke
	_stroke = null
	for index: int in step.before.keys():
		var now := data.grass_density[index] if not data.grass_density.is_empty() else 0
		if now == int(step.before[index]):
			step.before.erase(index)
		else:
			step.after[index] = now
	if step.before.is_empty():
		return false
	_push(step)
	return true


## Cierra el trazo de suelo; false si no cambió nada.
## JUG-157: `label` (opcional) es el nombre del paso en el historial.
func end_ground_stroke(data: MapData, label: String = "") -> bool:
	if _stroke == null or _stroke.kind != "ground":
		return false
	var step := _stroke
	_stroke = null
	step.layers_after = data.ground_layers.duplicate()
	for index: int in step.weights_before.keys():
		var now := data.ground_word(index)
		if now == int(step.weights_before[index]):
			step.weights_before.erase(index)
		else:
			step.weights_after[index] = now
	for index: int in step.manual_before.keys():
		var mark := 1 if data.is_ground_manual(index) else 0
		if mark == int(step.manual_before[index]):
			step.manual_before.erase(index)
		else:
			step.manual_after[index] = mark
	for index: int in step.grass_before.keys():
		var density := data.grass_density[index] if index < data.grass_density.size() else 0
		if density == int(step.grass_before[index]):
			step.grass_before.erase(index)
		else:
			step.grass_after[index] = density
	if step.weights_before.is_empty() and step.manual_before.is_empty() and step.grass_before.is_empty() \
			and step.layers_before == step.layers_after:
		return false
	step.spawn = {"had_weights": _ground_had_weights}
	if not label.is_empty():
		step.spawn["label"] = label
	_push(step)
	return true


## Cierra el trazo. Devuelve false si no cambió nada (no se apila).
## JUG-161: `label` (opcional) es el nombre del paso en el historial.
func end_stroke(data: MapData, label: String = "") -> bool:
	if _stroke == null:
		return false
	var step := _stroke
	_stroke = null
	for index: int in step.before.keys():
		if is_equal_approx(float(step.before[index]), data.heights[index]):
			step.before.erase(index)
		else:
			step.after[index] = data.heights[index]
	if step.before.is_empty():
		return false
	# JUG-163: lo que se movió encima de una obra de tierra queda como retoque (se suma al rehacerla).
	for index: int in step.before:
		if not data.earth_base.has(index):
			continue
		var key := Earthwork.offset_key(index)
		var old: float = data.earth_base.get(key, 0.0)
		var touch := old + float(step.after[index]) - float(step.before[index])
		var had := data.earth_base.has(key)
		if absf(touch) < Earthwork.EPSILON:
			if had:
				data.earth_base.erase(key)
				step.earth_base[key] = Vector2(old, NAN)
		else:
			data.earth_base[key] = touch
			step.earth_base[key] = Vector2(old if had else NAN, touch)
	if not label.is_empty():
		step.spawn["label"] = label
	_push(step)
	return true


## JUG-186: IDs de los objetos que tocó el último paso deshecho o rehecho, si es un paso de objetos sueltos
## (poner, borrar, cambiar, varios puestos juntos); vacío si es otro tipo (quien deshace lo pone todo al día).
func last_object_ids() -> Array[String]:
	var ids: Array[String] = []
	if _last_step == null:
		return ids
	match _last_step.kind:
		"add_object", "remove_object":
			ids.append(str(_last_step.spawn.get("object_id", "")))
		"modify_object":
			ids.append(str(_last_step.item_after.get("object_id", "")))
		"add_objects":
			for values in _last_step.items:
				ids.append(str(values.get("object_id", "")))
	return ids


## JUG-325 (D639): lo que cambió el terreno el último paso deshecho o rehecho si fue de un camino, una zona por trozo de
## MapTerrain (la caja de un camino largo es casi todo el mapa). Vacío: otro tipo de paso o sin terreno.
func last_road_areas(data: MapData) -> Array[Rect2i]:
	var by_chunk := {}
	if _last_step != null and _last_step.kind in ["add_road", "remove_road", "modify_road"]:
		var side := data.side()
		for values: Dictionary in [_last_step.heights, _last_step.before]:
			for index: int in values:
				var at := Vector2i(index % side, index / side)
				var key := at / MapTerrain.CHUNK_CELLS
				var cell := Rect2i(at, Vector2i.ONE)
				by_chunk[key] = (by_chunk[key] as Rect2i).merge(cell) if by_chunk.has(key) else cell
	var areas: Array[Rect2i] = []
	areas.assign(by_chunk.values())
	return areas


## JUG-186: zona de vértices del último trazo de terreno apilado (vacía si el último paso no lo es).
func last_area(data: MapData) -> Rect2i:
	if _done.is_empty() or _done.back().kind != "stroke":
		return Rect2i()
	var step: Step = _done.back()
	var area := Rect2i()
	for index: int in step.before:
		var cell := Rect2i(index % data.side(), index / data.side(), 1, 1)
		area = cell if area.size == Vector2i.ZERO else area.merge(cell)
	return area


func record_spawn(kind: String, spawn: MapData.Spawn) -> void:
	var step := Step.new()
	step.kind = kind
	step.spawn = spawn.to_dict()
	_push(step)


## JUG-101: varios objetos añadidos de una vez (una valla en línea): se deshacen juntos.
func record_objects(added: Array[MapData.MapObject], label: String = "") -> void:
	var step := Step.new()
	step.kind = "add_objects"
	if not label.is_empty():
		step.spawn["label"] = label
	for item in added:
		step.items.append(item.to_dict())
	_push(step)


## WB-2: `kind` es "add_object" o "remove_object".
func record_object(kind: String, item: MapData.MapObject) -> void:
	var step := Step.new()
	step.kind = kind
	step.spawn = item.to_dict()
	_push(step)


## WB-2: objeto movido o girado; no se apila si no cambió.
func record_object_change(before: Dictionary, after: Dictionary) -> void:
	if before == after:
		return
	var step := Step.new()
	step.kind = "modify_object"
	step.item_before = before.duplicate()
	step.item_after = after.duplicate()
	_push(step)


## JUG-145: `kind` es "add_road" o "remove_road"; `grass`: pasto quitado (índice -> densidad de antes).
func record_road(kind: String, road: MapData.Road, grass: Dictionary, heights: Dictionary = {}, earth_base: Dictionary = {}) -> void:
	var step := Step.new()
	step.kind = kind
	step.spawn = road.to_dict()
	step.before = grass.duplicate()
	step.heights = heights.duplicate()
	step.earth_base = earth_base.duplicate()
	_push(step)


## JUG-145: camino cambiado (puntos movidos o agregados).
## `merge`: si el último paso tiene la misma clave (el mismo control del mismo camino), se junta con él.
func record_road_change(before: Dictionary, after: Dictionary, grass: Dictionary, heights: Dictionary = {}, merge: String = "",
		earth_base: Dictionary = {}) -> void:
	if before == after:
		return
	if not merge.is_empty() and not _done.is_empty() and _undone.is_empty():
		var last: Step = _done[_done.size() - 1]
		if last.kind == "modify_road" and str(last.spawn.get("merge", "")) == merge:
			last.item_after = after.duplicate(true)
			# JUG-162: la obra de tierra también se junta (lo de antes del primero, lo de después del último).
			_merge_pairs(last.heights, heights)
			_merge_pairs(last.earth_base, earth_base)
			for index: int in grass:
				if not last.before.has(index):
					last.before[index] = grass[index]
			changed.emit()
			return
	var step := Step.new()
	step.spawn = {"merge": merge}
	step.kind = "modify_road"
	step.item_before = before.duplicate(true)
	step.item_after = after.duplicate(true)
	step.before = grass.duplicate()
	step.heights = heights.duplicate()
	step.earth_base = earth_base.duplicate()
	_push(step)


## JUG-162: suma al último paso la obra de tierra que se rehízo después (deslizadores y RePág/AvPág del
## camino elegido: la tierra se rehace una vez por paso de física, no por cada evento).
func attach_earth(heights: Dictionary, earth_base: Dictionary) -> void:
	if _done.is_empty() or (heights.is_empty() and earth_base.is_empty()):
		return
	var last: Step = _done[_done.size() - 1]
	_merge_pairs(last.heights, heights)
	_merge_pairs(last.earth_base, earth_base)


## JUG-162: junta cambios índice -> Vector2(antes, después): queda el antes más viejo y el después nuevo.
static func _merge_pairs(into: Dictionary, more: Dictionary) -> void:
	for index: int in more:
		var pair: Vector2 = more[index]
		if into.has(index):
			into[index] = Vector2((into[index] as Vector2).x, pair.y)
		else:
			into[index] = pair


## Deshace la última operación. Devuelve la zona de vértices cambiada (vacía si no hubo alturas).
## JUG-159: tipo del último paso deshecho o rehecho ("ground" y "grass" no tocan las alturas).
var last_kind: String = ""
var _last_step: Step = null


func undo(data: MapData) -> Rect2i:
	if _done.is_empty():
		return Rect2i()
	var step: Step = _done.pop_back()
	last_kind = step.kind
	_last_step = step
	_undone.append(step)
	var area := _apply(data, step, true)
	changed.emit()
	return area


func redo(data: MapData) -> Rect2i:
	if _undone.is_empty():
		return Rect2i()
	var step: Step = _undone.pop_back()
	last_kind = step.kind
	_last_step = step
	_done.append(step)
	var area := _apply(data, step, false)
	changed.emit()
	return area


## JUG-151 (D345): operación de capas o del borrador: las capas y las cosas antes y después
## (MapData.capture_sections). `label`: el nombre en el Historial.
func record_snapshot(label: String, before: Dictionary, after: Dictionary) -> void:
	if before == after:
		return
	var step := Step.new()
	step.kind = "snapshot"
	step.spawn = {"label": label}
	step.item_before = before
	step.item_after = after
	_push(step)


## JUG-185: cambio de la imagen de fondo (MapData.backdrop antes y después). Los cambios seguidos con el
## mismo `label` en menos de BACKDROP_MERGE_MS (un deslizador, un arrastre) quedan en un solo paso.
const BACKDROP_MERGE_MS: int = 800


func record_backdrop(label: String, before: Dictionary, after: Dictionary) -> void:
	if before == after:
		return
	var now := Time.get_ticks_msec()
	if not _done.is_empty() and _undone.is_empty():
		var last: Step = _done.back()
		if last.kind == "backdrop" and str(last.spawn.get("label", "")) == label and now - int(last.spawn.get("time", 0)) < BACKDROP_MERGE_MS:
			last.item_after = after.duplicate()
			last.spawn["time"] = now
			changed.emit()
			return
	var step := Step.new()
	step.kind = "backdrop"
	step.spawn = {"label": label, "time": now}
	step.item_before = before.duplicate()
	step.item_after = after.duplicate()
	_push(step)


## JUG-151: el historial de otro editor (al volver de probar el mismo mapa).
func adopt(other: MapEditHistory) -> void:
	_done = other._done.duplicate()
	_undone = other._undone.duplicate()
	_stroke = null
	changed.emit()


## JUG-150: nombres de las operaciones para el panel Historial (de la más vieja a la más nueva):
## [{text, done}]; las deshechas (que se pueden rehacer) van al final con done = false.
const KIND_NAMES: Dictionary = {"stroke": "Terreno", "ground": "Pintar suelo", "grass": "Pasto alto", "add_spawn": "Poner aparición",
	"remove_spawn": "Borrar aparición", "add_object": "Poner objeto", "add_objects": "Valla en línea", "remove_object": "Borrar objeto",
	"modify_object": "Cambiar objeto", "add_road": "Trazar camino", "remove_road": "Borrar camino", "modify_road": "Cambiar camino"}


func entries() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for step in _done:
		list.append({"text": _describe(step), "done": true})
	for i in range(_undone.size() - 1, -1, -1):
		list.append({"text": _describe(_undone[i]), "done": false})
	return list


func done_count() -> int:
	return _done.size()


func _describe(step: Step) -> String:
	if step.kind == "snapshot" or step.spawn.has("label"):
		return str(step.spawn.get("label", "Capas"))
	var text := str(KIND_NAMES.get(step.kind, step.kind))
	var id := str(step.spawn.get("object_id", step.spawn.get("spawn_id", step.spawn.get("road_id", ""))))
	if id.is_empty():
		id = str(step.item_after.get("object_id", step.item_after.get("road_id", "")))
	return text if id.is_empty() else "%s · %s" % [text, id]


func clear() -> void:
	_last_step = null
	_done.clear()
	_undone.clear()
	_stroke = null
	changed.emit()


func _push(step: Step) -> void:
	_done.append(step)
	if _done.size() > MAX_STEPS:
		_done.pop_front()
	_undone.clear()
	changed.emit()


func _apply(data: MapData, step: Step, backwards: bool) -> Rect2i:
	match step.kind:
		"stroke":
			var values: Dictionary = step.before if backwards else step.after
			var area := Rect2i()
			for index: int in values:
				data.heights[index] = float(values[index])
				var cell := Rect2i(index % data.side(), index / data.side(), 1, 1)
				area = cell if area.size == Vector2i.ZERO else area.merge(cell)
			_apply_earth_base(data, step, backwards)
			return area
		"add_spawn", "remove_spawn":
			var adding := (step.kind == "add_spawn") != backwards
			var spawn_id := str(step.spawn.get("spawn_id", ""))
			var existing := data.find_spawn(spawn_id)
			if adding and existing == null:
				data.spawns.append(MapData.Spawn.from_dict(step.spawn))
			elif not adding and existing != null:
				data.spawns.erase(existing)
		"add_object", "remove_object":
			var adding := (step.kind == "add_object") != backwards
			var existing := data.find_object(str(step.spawn.get("object_id", "")))
			if adding and existing == null:
				data.objects.append(MapData.MapObject.from_dict(step.spawn))
			elif not adding and existing != null:
				data.objects.erase(existing)
		"ground":
			var words: Dictionary = step.weights_before if backwards else step.weights_after
			# Rehacer el primer trazo de un mapa sin capas: los pesos vuelven a existir, todo en la base.
			if not backwards and data.ground_weights.is_empty() and not step.layers_after.is_empty():
				data.ground_weights.resize(data.side() * data.side() * 4)
				for i in data.side() * data.side():
					data.set_ground_word(i, MapData.FULL_WEIGHT)
			var area := Rect2i()
			for index: int in words:
				data.set_ground_word(index, int(words[index]))
				var cell := Rect2i(index % data.side(), index / data.side(), 1, 1)
				area = cell if area.size == Vector2i.ZERO else area.merge(cell)
			var grass_values: Dictionary = step.grass_before if backwards else step.grass_after
			if not grass_values.is_empty() and data.grass_density.size() != data.side() * data.side():
				data.grass_density.resize(data.side() * data.side())
				data.grass_density.fill(0)
			for index: int in grass_values:
				data.grass_density[index] = int(grass_values[index])
				var cell := Rect2i(index % data.side(), index / data.side(), 1, 1)
				area = cell if area.size == Vector2i.ZERO else area.merge(cell)
			for index: int in (step.manual_before if backwards else step.manual_after):
				data.set_ground_manual(index, int((step.manual_before if backwards else step.manual_after)[index]) != 0)
			data.ground_layers = (step.layers_before if backwards else step.layers_after).duplicate()
			if backwards and not bool(step.spawn.get("had_weights", true)):
				data.ground_weights = PackedByteArray()
			# Toda la malla: cambian los materiales si cambian las capas.
			return Rect2i(0, 0, data.side(), data.side()) if step.layers_before != step.layers_after else area
		"grass":
			var values: Dictionary = step.before if backwards else step.after
			if data.grass_density.is_empty():
				data.grass_density.resize(data.side() * data.side())
				data.grass_density.fill(0)
			var area := Rect2i()
			for index: int in values:
				data.grass_density[index] = int(values[index])
				var cell := Rect2i(index % data.side(), index / data.side(), 1, 1)
				area = cell if area.size == Vector2i.ZERO else area.merge(cell)
			if backwards and not bool(step.spawn.get("had_grass", true)):
				data.grass_density = PackedByteArray()
			return area
		"backdrop":
			data.backdrop = (step.item_before if backwards else step.item_after).duplicate()
			return Rect2i()
		"snapshot":
			var values: Dictionary = step.item_before if backwards else step.item_after
			data.restore_sections(values)
			# JUG-165: la parcela dice qué zona cambió.
			if values.has("area"):
				return values["area"]
			var earth := not (values.get("earth_heights", {}) as Dictionary).is_empty()
			return Rect2i(0, 0, data.side(), data.side()) if values.has("grass") or earth else Rect2i()
		"add_objects":
			for values in step.items:
				var existing := data.find_object(str(values.get("object_id", "")))
				if not backwards and existing == null:
					data.objects.append(MapData.MapObject.from_dict(values))
				elif backwards and existing != null:
					data.objects.erase(existing)
		"modify_object":
			var values: Dictionary = step.item_before if backwards else step.item_after
			var item := data.find_object(str(values.get("object_id", "")))
			if item != null:
				item.assign(values)
		"add_road", "remove_road", "modify_road":
			if step.kind == "modify_road":
				var values: Dictionary = step.item_before if backwards else step.item_after
				var road := data.find_road(str(values.get("road_id", "")))
				if road != null:
					road.assign(MapData.Road.from_dict(values))
			else:
				var adding := (step.kind == "add_road") != backwards
				var existing := data.find_road(str(step.spawn.get("road_id", "")))
				if adding and existing == null:
					data.roads.append(MapData.Road.from_dict(step.spawn))
				elif not adding and existing != null:
					data.roads.erase(existing)
			# Pasto: al deshacer vuelve; al rehacer se quita otra vez. Terreno aplanado: igual.
			var area := Rect2i()
			for index: int in step.heights:
				var pair: Vector2 = step.heights[index]
				data.heights[index] = pair.x if backwards else pair.y
				var cell := Rect2i(index % data.side(), index / data.side(), 1, 1)
				area = cell if area.size == Vector2i.ZERO else area.merge(cell)
			_apply_earth_base(data, step, backwards)
			if not data.grass_density.is_empty():
				for index: int in step.before:
					data.grass_density[index] = int(step.before[index]) if backwards else 0
					var cell := Rect2i(index % data.side(), index / data.side(), 1, 1)
					area = cell if area.size == Vector2i.ZERO else area.merge(cell)
			return area
	return Rect2i()


## JUG-162/163: repone el original guardado de la obra de tierra (y los retoques) de `step`.
static func _apply_earth_base(data: MapData, step: Step, backwards: bool) -> void:
	for index: int in step.earth_base:
		var value: float = (step.earth_base[index] as Vector2).x if backwards else (step.earth_base[index] as Vector2).y
		if is_nan(value):
			data.earth_base.erase(index)
		else:
			data.earth_base[index] = value
