class_name CornerThrow
extends RefCounted

## JUG-062 (D246): lanzar una granada por una abertura (puerta, hueco o ventana) sin asomarse. El
## usuario: «tiene que arrojarla sin mostrarse y de forma rapida, osea asomando un brazo y
## arrojandola rapidamente sin mostrarse dado a que puede terminar herido. Esto modificalo para
## todas las aberturas [...] ya sea agachado, de lado, en una posicion tactica a cubierto».
## - Quien la lanza espera pegado a la pared, a un lado del marco (`spot`): el cuerpo, tapado por la
##   pared, fuera de la vista de la abertura.
## - La suelta desde la mano (`hand`), que asoma por el canto apenas dentro del hueco, a la altura de
##   su postura (de rodillas más baja; en una ventana, por encima del alféizar).
## - Brazo fuera REACH_SECONDS, la suelta y lo recoge en RETURN_SECONDS (`Soldier.throw_hand`, que
##   la presentación sigue con el brazo izquierdo: el fusil sigue en la derecha). No se gira hacia
##   dentro ni se pone delante del hueco.

## Del centro del cuerpo a la línea media de la pared (m): radio del cuerpo, media pared y margen.
## No puede bajar mucho: el navmesh deja 0,4 m (su radio) desde la cara de la pared.
const WALL_OFFSET: float = 0.55
## Del canto del marco al centro del cuerpo, a lo largo de la pared (m). Con 0,45 y 0,6 se le veía
## el pecho desde la esquina opuesta de dentro, en diagonal por el hueco: el navmesh deja los pies a
## ~0,68 m del eje de la pared (radio 0,4 y su rasterizado), no a WALL_OFFSET. Con 0,75 el brazo,
## estirado, llega casi al canto (CT-01).
const BESIDE: float = 0.75
## La mano asoma esto dentro del hueco desde el canto (m) y esto por delante de la pared, de su lado.
const HAND_INSIDE: float = 0.12
const HAND_OUT: float = 0.1
const STANDING_HAND: float = 1.35
const CROUCHED_HAND: float = 0.95
## En una ventana, la mano pasa al menos esto por encima del alféizar y por debajo del dintel (m).
const SILL_CLEARANCE: float = 0.3
const LINTEL_CLEARANCE: float = 0.2
const REACH_SECONDS: float = 0.25
const RETURN_SECONDS: float = 0.25


## Sitio del cuerpo, en coordenadas del edificio, junto al canto `side` (±1 a lo largo) de la
## abertura de centro `center` (al pie), ancho `width`, del lado `outward` (hacia quien la lanza).
static func local_spot(center: Vector3, along: Vector3, outward: Vector3, width: float, side: float) -> Vector3:
	return center + along * side * (width * 0.5 + BESIDE) + outward * WALL_OFFSET


## Punto de la mano al soltarla (global), con la postura `stance`; `sill`/`top`: alturas del hueco
## (0 e INF en una puerta).
static func hand(building: Building, center: Vector3, along: Vector3, outward: Vector3, width: float, side: float,
		stance: Posture.Stance, sill: float = 0.0, top: float = INF) -> Vector3:
	var height := CROUCHED_HAND if stance == Posture.Stance.CROUCHED else STANDING_HAND
	height = clampf(maxf(height, sill + SILL_CLEARANCE), 0.0, top - LINTEL_CLEARANCE)
	var local := center + along * side * (width * 0.5 - HAND_INSIDE) + outward * HAND_OUT + Vector3.UP * height
	return building.to_global(local)


static func portal_hand(building: Building, portal_id: String, from_room: String, side: float, stance: Posture.Stance) -> Vector3:
	var portal := building.portal(portal_id)
	var outward := -portal.normal if portal.sides[1] != from_room else portal.normal
	return hand(building, portal.center, portal.along(), outward, portal.width, side, stance)


static func window_hand(building: Building, window_id: String, room_id: String, side: float, stance: Posture.Stance) -> Vector3:
	var window := building.window(window_id)
	return hand(building, window.center, window.along(), window.outward_from(room_id), window.width, side, stance,
		window.sill_height, window.top_height)
