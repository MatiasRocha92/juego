extends SceneTree

## JUG-295: mide en la malla dónde está de verdad la cara de afuera de cada chapa del rig (m a lo largo de su normal,
## «outer»), para que las marcas y chispas queden sobre la chapa inclinada y no en la esquina de su caja. Uso:
##   Godot --headless --path . --script res://tools/measure_armor_outer.gd -- <definición .tres> <salida .json>

## Solo triángulos que miran como la chapa; el valor deja debajo a este tanto de su área (los detalles sobresalen).
const MIN_COS: float = 0.93
const SHARE: float = 0.7


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var definition: VehicleDefinition = load(args[0])
	var model: Node3D = (load(definition.model_path) as PackedScene).instantiate()
	var rig := VehicleRig.build(definition, model)
	var shape := VehicleHullShape.for_model(definition, rig, model)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(definition.rig_path))
	var result := {}
	for e: Dictionary in (data["armor"] as Dictionary)["regions"]:
		var lo := _v(e["box_min"])
		var box := AABB(lo, _v(e["box_max"]) - lo).grow(0.06)
		var face := _v(e["face"]).normalized()
		var on_turret := String(e.get("frame", "hull")) == "turret"
		var faces := shape.turret_faces if on_turret else shape.hull_faces
		if e.has("door"):
			var leaf := TrackedVehicle._model_node(model, "Hull/Door_%s" % ("L" if e["door"] == "left" else "R"))
			if leaf != null:
				faces = VehicleHullShape._faces(model, leaf, [], Transform3D.IDENTITY)
		var shift := rig.turret_pivot if on_turret else Vector3.ZERO
		var found: Array[Vector2] = []
		var total := 0.0
		for t in range(0, faces.size(), 3):
			var a := faces[t] + shift
			var b := faces[t + 1] + shift
			var c := faces[t + 2] + shift
			var middle := (a + b + c) / 3.0
			# Godot: caras en el sentido de las agujas del reloj.
			var normal := (c - a).cross(b - a)
			var area := normal.length() * 0.5
			if area < 1e-6 or not box.has_point(middle) or normal.normalized().dot(face) < MIN_COS:
				continue
			found.append(Vector2(middle.dot(face), area))
			total += area
		if total < 0.15:
			print("[BLINDAJE] %s: sin chapa que mida (%.3f m²)" % [e["name"], total])
			continue
		found.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.x < q.x)
		var sum := 0.0
		for f in found:
			sum += f.y
			if sum >= total * SHARE:
				result[e["name"]] = snappedf(f.x, 0.001)
				break
		print("[BLINDAJE] %s: %.3f (%.2f m²)" % [e["name"], result[e["name"]], total])
	var file := FileAccess.open(args[1], FileAccess.WRITE)
	file.store_string(JSON.stringify(result, " ") + "\n")
	model.free()
	quit()


func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])
