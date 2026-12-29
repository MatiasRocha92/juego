class_name FireGlow
extends RefCounted

## JUG-317 (D631): fuegos que alumbran por dentro el humo de las explosiones. Quien arde anota acá dónde está y con cuánta
## fuerza; cada volumen de humo (SmokeFluid) toma los más fuertes de los suyos y calcula en la GPU cuánta de esa luz atraviesa el
## humo hasta cada celda. Solo dibujo.

const MAX_FIRES: int = 6

## Apagado, el humo no recibe la luz del fuego (para medir).
static var enabled: bool = true

## Dueño (id de instancia) → sus fuegos: [punto, alcance (m), fuerza, distancia a la que baja a la mitad (m)].
static var _fires: Dictionary[int, Array] = {}


static func put(owner_id: int, fires: Array) -> void:
	_fires[owner_id] = fires


static func remove(owner_id: int) -> void:
	_fires.erase(owner_id)


static func count() -> int:
	return _fires.size()


## Los que llegan a la caja `box`, los más fuertes primero, seguidos: x, y, z, alcance, fuerza, media distancia.
static func reaching(box: AABB) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	if _fires.is_empty() or not enabled:
		return out
	var found: Array[Array] = []
	for owner_id in _fires:
		for fire: Array in _fires[owner_id]:
			if fire[2] > 0.01 and box.grow(fire[1]).has_point(fire[0]):
				found.append(fire)
	if found.size() > MAX_FIRES:
		found.sort_custom(func(a: Array, b: Array) -> bool: return a[2] > b[2])
		found.resize(MAX_FIRES)
	for fire in found:
		var at: Vector3 = fire[0]
		out.append_array([at.x, at.y, at.z, fire[1], fire[2], fire[3]])
	return out
