class_name SharedMeshes
extends RefCounted

## JUG-189: mallas y materiales compartidos de las cajas del mundo (casas, objetos del mapa, puertas).
## Godot 4.7 (Forward+) dibuja en una sola llamada (instanciado automático) todas las instancias seguidas
## que usan el mismo recurso de malla y el mismo material: mil cajas iguales con un material compartido
## son 5 llamadas en vez de 1920 (tools/probe_instancing_jug189.gd). Antes cada caja creaba su BoxMesh y su
## material, y nada se juntaba.
## Reglas:
## - Lo que se pide aquí no se modifica nunca (es de todos): quien necesite cambiar un material (hacerlo
##   transparente, teñirlo) se hace su copia.
## - La caja conserva su tamaño en el BoxMesh (no se escala el nodo): DestructibleStructure, StructureService,
##   HouseProps y SplinterField leen el tamaño de la malla.

static var _boxes: Dictionary = {}
static var _materials: Dictionary = {}


## BoxMesh de `size` (uno por tamaño).
static func box(size: Vector3) -> BoxMesh:
	var mesh: BoxMesh = _boxes.get(size)
	if mesh == null:
		mesh = BoxMesh.new()
		mesh.size = size
		_boxes[size] = mesh
	return mesh


## Material liso de `color` y `roughness` (uno por par).
static func color_material(color: Color, roughness: float = 1.0) -> StandardMaterial3D:
	var by_color: Dictionary = _materials.get(roughness, {})
	if by_color.is_empty():
		_materials[roughness] = by_color
	var material: StandardMaterial3D = by_color.get(color)
	if material == null:
		material = StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = roughness
		by_color[color] = material
	return material
