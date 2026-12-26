class_name ImpactSurface
extends RefCounted

## Qué tocó una bala, para elegir el sonido del impacto (JUG-194 S-2). Solo lee la física (un rayo corto
## en el punto final de la bala): nunca cambia nada. Reglas, en orden:
## 1. un soldado → «body»;
## 2. un nodo (el cuerpo tocado o hasta 7 padres) con el metadato `sound_material` → ese material
##    (así un mapa o un addon puede marcar chapas, vehículos o maderas sin tocar código);
## 3. dentro de un `Building` → «brick»;
## 4. cualquier otra cosa (terreno, tierra) → «dirt».

const MATERIALS: PackedStringArray = ["dirt", "brick", "concrete", "metal", "wood", "body"]
const META: StringName = &"sound_material"
## Largo del rayo a cada lado del punto final (m).
const PROBE_M: float = 0.3


## Material en el punto `end` de una bala que venía de `origin`.
static func classify(space: PhysicsDirectSpaceState3D, origin: Vector3, end: Vector3) -> String:
	if space == null:
		return "dirt"
	var direction := (end - origin).normalized()
	var query := PhysicsRayQueryParameters3D.create(end - direction * PROBE_M, end + direction * PROBE_M)
	query.collide_with_areas = false
	query.collision_mask &= ~StructureService.TREE_TRUNK_LAYER
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return "dirt"
	return material_of(hit["collider"] as Node)


static func material_of(node: Node) -> String:
	var current := node
	for depth in 8:
		if current == null:
			break
		if current is Soldier:
			return "body"
		if current.has_meta(META):
			return str(current.get_meta(META))
		if current is Building:
			return "brick"
		current = current.get_parent()
	return "dirt"
