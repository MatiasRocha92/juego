class_name NativeCode
extends RefCounted

## JUG-330 (D643): puerta a las piezas en C++ (native/, game/native/juego_native.dll). Sin la biblioteca, o con `enabled` en
## false, `make` devuelve null y cada nodo usa su cálculo en GDScript.

static var enabled: bool = true


static func make(type: StringName) -> RefCounted:
	if not enabled or not ClassDB.class_exists(type):
		return null
	return ClassDB.instantiate(type)


## El espacio físico de `solids` para el C++ (null: todavía sin mundo).
static func space_of(solids: SolidField) -> PhysicsDirectSpaceState3D:
	return solids.space() if solids != null and solids.is_ready() else null
