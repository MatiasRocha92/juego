class_name ArmorPenetration
extends Resource

## JUG-226: ficha inmutable de lo que hace una munición contra un blindaje (no contra un soldado: eso sigue en
## WeaponDefinition y ExplosiveDefinition). Penetración en mm de acero de blindaje (RHA) a dos distancias, con
## interpolación lineal entre ellas; ángulos de rebote (grados desde la normal de la chapa); daño a las piezas
## internas del núcleo que sigue adentro y de las esquirlas que arranca (behind-armor debris). Valores de fuentes
## abiertas, aproximados (ver docs/tareas/JUG-226.md). Las fichas se buscan por el `weapon_id` del arma
## (`for_weapon`) o por el explosivo (`for_fragments`).

## JUG-230: HEAT (carga hueca, RPG): la penetración no depende de la velocidad ni de la distancia (el chorro la hace);
## `ricochet_start_deg`/`ricochet_full_deg` son ahí los ángulos en que la espoleta de la nariz deja de iniciar la
## carga (rasante: patina sin detonar).
enum Kind { BALL, AP, APDS, HEI, FRAGMENT, HEAT }

const KIND_NAMES: Dictionary = {Kind.BALL: "bala común", Kind.AP: "perforante", Kind.APDS: "subcalibre (APDS)",
	Kind.HEI: "explosivo (HEI)", Kind.FRAGMENT: "esquirla", Kind.HEAT: "carga hueca (HEAT)"}
## Fichas por weapon_id (las armas de soldado y de vehículo del juego).
## (Rutas y carga perezosa: las fichas usan este mismo script y un preload haría una referencia cíclica.)
const BY_WEAPON: Dictionary = {
	"rifle_provisional": "res://content/definitions/vehicles/armor/ammo_rifle_ball.tres",
	"mg_12_7_provisional": "res://content/definitions/vehicles/armor/ammo_12_7_ap.tres",
	"m242_25mm": "res://content/definitions/vehicles/armor/ammo_25_hei.tres",
	"autocannon_30_provisional": "res://content/definitions/vehicles/armor/ammo_30_ap.tres",
	"kpvt_14_5": "res://content/definitions/vehicles/armor/ammo_14_5_ap.tres",
	"pkt_7_62": "res://content/definitions/vehicles/armor/ammo_7_62_pkt.tres",
	"rpg7_pg7vl": "res://content/definitions/vehicles/armor/ammo_pg7vl_heat.tres",
	"rpg7_pg7v": "res://content/definitions/vehicles/armor/ammo_pg7v_heat.tres",
}
const APDS_25: String = "res://content/definitions/vehicles/armor/ammo_25_apds.tres"
## Esquirla de explosión genérica (se ajusta con la carga en `for_fragments`).
const FRAGMENT_BASE: String = "res://content/definitions/vehicles/armor/ammo_fragment.tres"

static var _cache: Dictionary = {}

@export var ammo_id: String = ""
@export var display_name: String = ""
@export var kind: Kind = Kind.BALL
@export var caliber_mm: float = 7.62
## Penetración (mm RHA, impacto normal) a `near_range_m` y a `far_range_m`.
@export var penetration_near_mm: float = 6.0
@export var near_range_m: float = 10.0
@export var penetration_far_mm: float = 3.0
@export var far_range_m: float = 500.0
## Rebote: desde `ricochet_start_deg` (respecto de la normal) empieza a rebotar; desde `ricochet_full_deg` siempre.
@export var ricochet_start_deg: float = 60.0
@export var ricochet_full_deg: float = 75.0
## Daño del núcleo a cada pieza que atraviesa adentro y a cada persona (DamageService, «bullet»).
@export var core_damage: float = 60.0
@export var core_person_damage: float = 120.0
## Esquirlas por perforación (tope; VehicleDamageModel usa ≤ 16) y su daño a piezas y personas («fragment»).
@export var spall_fragments: int = 6
@export var spall_damage: float = 15.0
@export var spall_person_damage: float = 35.0
## Daño a una pieza externa (placa, rueda, antena…) que toca de lleno, perfore o no.
@export var external_damage: float = 10.0
## Daño a la oruga si pega en un eslabón (integridad sobre 100).
@export var track_damage: float = 3.0
## JUG-230: semiángulo del cono de esquirlas detrás del blindaje (grados; 0: el del modelo, SPALL_HALF_ANGLE). El chorro
## de una carga hueca arranca un cono más estrecho y más denso.
@export var spall_half_angle_deg: float = 0.0
## JUG-230: multiplica la probabilidad de incendio de combustible y de ignición de munición que toca el núcleo o el chorro.
@export var incendiary_factor: float = 1.0
## JUG-230: sobrepresión dentro del compartimento al perforar (daño «blast» a quien esté a menos de OVERPRESSURE_REACH m
## de la entrada); 0 nada (balas y cañones).
@export var overpressure_damage: float = 0.0
## JUG-230: largo máximo (m) que sigue el núcleo o el chorro adentro (hasta la otra cara, si le sobra penetración).
@export var core_length_m: float = 4.5
## JUG-339: carga hueca en tándem: la primera carga gasta el ladrillo reactivo y la segunda entra casi entera.
@export var tandem: bool = false
## JUG-339: a cuántos metros de la chapa detonó de más (en una reja); solo para el dibujo.
@export var standoff_m: float = 0.0
## JUG-289 (D551): si perfora, probabilidad de que el vehículo estalle enseguida y de que se le encienda la munición y
## estalle unos segundos después (el resto: solo el daño normal). 0 y 0 en las armas que no matan de un tiro.
@export_range(0.0, 1.0) var kill_explode_chance: float = 0.0
@export_range(0.0, 1.0) var kill_cookoff_chance: float = 0.0


## Penetración a `distance` m (mm RHA). HEAT: siempre la misma (no depende de la velocidad).
func penetration_at(distance: float) -> float:
	if kind == Kind.HEAT:
		return penetration_near_mm
	if far_range_m <= near_range_m:
		return penetration_near_mm
	var t := clampf((distance - near_range_m) / (far_range_m - near_range_m), 0.0, 1.5)
	return maxf(0.0, lerpf(penetration_near_mm, penetration_far_mm, t))


## Probabilidad de rebote con un ángulo de `angle_deg` desde la normal.
func ricochet_chance(angle_deg: float) -> float:
	if ricochet_full_deg <= ricochet_start_deg:
		return 1.0 if angle_deg >= ricochet_start_deg else 0.0
	return smoothstep(ricochet_start_deg, ricochet_full_deg, angle_deg)


## JUG-230: si la espoleta de la nariz de una carga hueca NO inicia la carga con un impacto a `angle_deg` de la
## normal (rasante: patina). Sin `rng`, solo la certeza (ángulo ≥ ricochet_full_deg).
func fuze_fails(angle_deg: float, rng: RandomNumberGenerator = null) -> bool:
	var chance := ricochet_chance(angle_deg)
	if rng == null:
		return chance >= 1.0
	return rng.randf() < chance


## Ficha de un arma por su weapon_id (null si no tiene: no daña blindaje).
static func for_weapon(weapon_id: String) -> ArmorPenetration:
	return by_path(String(BY_WEAPON.get(weapon_id, "")))


## Ficha por ruta (cacheada; null si no existe).
static func by_path(path: String) -> ArmorPenetration:
	if path.is_empty():
		return null
	if not _cache.has(path):
		_cache[path] = load(path) as ArmorPenetration if ResourceLoader.exists(path) else null
	return _cache[path] as ArmorPenetration


## Esquirla de una explosión de `charge_kg` (kg de TNT) a `distance` m de su origen con alcance `fragment_range`:
## penetración ~6 mm × W^(1/3) cerca, que baja con la distancia (pierde velocidad). Nueva instancia (no compartida).
static func for_fragments(charge_kg: float, distance: float, fragment_range: float, person_damage: float) -> ArmorPenetration:
	var profile := by_path(FRAGMENT_BASE).duplicate() as ArmorPenetration
	var near := 6.0 * pow(maxf(charge_kg, 0.001), 1.0 / 3.0)
	var falloff := sqrt(clampf(1.0 - distance / maxf(fragment_range, 0.1), 0.0, 1.0))
	profile.penetration_near_mm = near * falloff
	profile.penetration_far_mm = near * falloff
	profile.spall_person_damage = person_damage * 0.6
	profile.core_person_damage = person_damage
	return profile
