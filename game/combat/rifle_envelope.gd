class_name RifleEnvelope
extends RefCounted

## Datos exportados por build_compressed_pose.py, en metros respecto al Soldier.
## No se modifican ni dependen del procesamiento de SoldierVisual.
const DATA: Dictionary = preload("res://content/definitions/weapons/rifle_envelopes.json").data
const SKIN: float = 0.005
const PART_DATA: Dictionary = preload("res://content/definitions/weapons/rifle_clearance.json").data
static var _parts: Dictionary = {}
static var _connected: bool = false


static func bind_tree(tree: SceneTree) -> void:
	if not _connected:
		tree.root.tree_exiting.connect(_clear_parts, CONNECT_ONE_SHOT)
		_connected = true


static func _clear_parts() -> void:
	_parts.clear()
	_connected = false


## Cajas preparadas compartidas, nunca modificadas por las consultas por instancia.
static func parts(faction: String, clip: StringName, progress: float = 0.0) -> Dictionary:
	var samples: Array = model(faction)[clip]
	return samples[clampi(floori(clampf(progress, 0.0, 1.0) * float(samples.size() - 1)), 0, samples.size() - 1)]


static func model(faction: String) -> Dictionary:
	var side := "blue" if faction == "A" else "red"
	if _parts.has(side):
		return _parts[side]
	var profiles: Dictionary = {}
	for clip: String in PART_DATA[side]:
		var key := side + ":" + clip
		var prepared: Array[Dictionary] = []
		var source: Array = PART_DATA[side][clip]
		for frame in source.size():
			var boxes: Array[AABB] = []
			var shapes: Array[BoxShape3D] = []
			var broad := AABB()
			for row: Array in source[frame]:
				var box := AABB(Vector3(row[0], row[1], row[2]), Vector3(row[3], row[4], row[5])).grow(SKIN)
				broad = box if boxes.is_empty() else broad.merge(box)
				boxes.append(box)
				var shape := BoxShape3D.new()
				shape.size = box.size
				shapes.append(shape)
			# La envolvente convexa contiene todas las cajas. Si no toca mundo,
			# ninguna pieza puede tocarlo: evita seis consultas sobre cobertura baja.
			var points := PackedVector3Array()
			for box in boxes:
				for corner in 8:
					points.append(box.get_endpoint(corner) - broad.get_center())
			var convex := ConvexPolygonShape3D.new()
			convex.points = points
			prepared.append({"key": key + ":" + str(frame), "boxes": boxes, "bounds": broad,
				"shapes": shapes, "convex_shape": convex, "sweeps": {}, "paths": {}})
		profiles[StringName(clip)] = prepared
	_parts[side] = profiles
	return profiles


## Prefiltro conservador compartido para anticipación. Redondear aquí no cambia las
## seis consultas finales: siempre usan la distancia exacta y se evalúan en cada tick.
static func swept_filter(profile: Dictionary, extra: float) -> Dictionary:
	var bucket := ceili(maxf(0.0, extra) * 10.0)
	var cache: Dictionary = profile["sweeps"]
	if not cache.has(bucket):
		var reach := float(bucket) / 10.0
		var broad: AABB = profile["bounds"]
		broad.position.z -= reach
		broad.size.z += reach
		var points := PackedVector3Array()
		for box: AABB in profile["boxes"]:
			for corner in 8:
				var point := box.get_endpoint(corner) - broad.get_center()
				points.append(point)
				points.append(point + Vector3.FORWARD * reach)
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		cache[bucket] = {"bounds": broad, "shape": shape}
	return cache[bucket]


## Prefiltro compartido de un intervalo de apoyo. Solo rechaza espacio vacío;
## si toca mundo, WeaponComponent comprueba cada fase/pieza del recorrido.
static func path_filter(samples: Array, first: int, last: int) -> Dictionary:
	var cache: Dictionary = samples[first]["paths"]
	if not cache.has(last):
		var box: AABB = samples[first]["bounds"]
		for index in range(first + 1, last + 1):
			box = box.merge(samples[index]["bounds"])
		var shape := BoxShape3D.new()
		shape.size = box.size
		cache[last] = {"bounds": box, "shape": shape}
	return cache[last]

static func bounds(faction: String, stance: Posture.Stance, compressed: bool = false) -> AABB:
	var model: Dictionary = DATA["blue" if faction == "A" else "red"]
	var key := "standing"
	if stance == Posture.Stance.PRONE:
		key = "prone"
	elif stance == Posture.Stance.CROUCHED:
		key = "crouch_compressed" if compressed else "crouched"
	elif compressed:
		key = "compressed"
	var item: Dictionary = model[key]
	var low: Array = item["min"]
	var high: Array = item["max"]
	var start := Vector3(low[0], low[1], low[2])
	return AABB(start, Vector3(high[0], high[1], high[2]) - start).grow(SKIN)
