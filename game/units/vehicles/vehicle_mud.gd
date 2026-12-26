class_name VehicleMud
extends Node

## JUG-273 (D534): el vehículo se ensucia de barro. VehicleTrackMarker avisa lo que avanzó cada oruga y cuánto barro
## hay (`travelled`); una explosión en el barro lo salpica (`splash`). Por vehículo:
## - rodaje: orugas y ruedas, se embarran en pocos metros y en suelo limpio van soltando el barro (queda una costra);
## - casco: de abajo hacia arriba y más atrás, de a poco (más rápido si va rápido); no se limpia solo;
## - mojado: recién salpicado brilla y es oscuro; se seca y se aclara.
## Se dibuja en la misma capa del casco quemado (vehicle_burnt.gdshader: el hollín va encima), con la cantidad por
## instancia: no toca el material del vehículo. Solo dibujo: no cambia peso, marcha ni detección.

const GEAR_FULL_M: float = 14.0
const HULL_FULL_M: float = 55.0
## Rapidez (m/s) con la que el casco se ensucia al ritmo de HULL_FULL_M; más despacio, menos.
const HULL_SPEED: float = 4.0
## En suelo limpio: metros en que el rodaje suelta el barro y lo que le queda pegado (parte de lo máximo que tuvo).
const SHED_M: float = 160.0
const GEAR_CRUST: float = 0.35
const DRY_SECONDS: float = 480.0
## Húmedo siempre queda algo.
const DAMP: float = 0.25
## Cambio mínimo para volver a mandar los valores a las mallas.
const STEP: float = 0.02
const MIN_MUD: float = 0.05
## Salpicadura de una explosión: alcance en radios del cráter y parte del casco que ensucia al lado.
const SPLASH_REACH: float = 4.0
const SPLASH_HULL: float = 0.35
## Tono del barro pegado respecto al del suelo (GroundDust); mojado se oscurece en el shader.
const SHADE: float = 1.05

## La capa compartida (VehicleDamageEffects.burnt_material()).
var material: ShaderMaterial
var map: MapData
var _coats: Dictionary = {}


class Coat:
	var gear: float = 0.0
	var gear_peak: float = 0.0
	var hull: float = 0.0
	var wet: float = 0.0
	var color := Color(0.26, 0.21, 0.16)
	var shown := Vector3(-1.0, -1.0, -1.0)
	var parts: Array[GeometryInstance3D] = []


## Cuánto barro tiene `v`: x rodaje, y casco, z mojado (0 a 1).
func amounts(v: TrackedVehicle) -> Vector3:
	var coat: Coat = _coats.get(v)
	return Vector3(coat.gear, coat.hull, coat.wet) if coat != null else Vector3.ZERO


## Una oruga de `v` avanzó (o raspó) `moved` m en `point`, con `mud` (0 a 1) de barro, a `speed` m/s.
func travelled(v: TrackedVehicle, moved: float, mud: float, speed: float, point: Vector3) -> void:
	var coat: Coat = _coats.get(v)
	if mud < MIN_MUD:
		if coat != null:
			coat.gear = maxf(coat.gear - moved * 0.5 / SHED_M, minf(coat.gear, coat.gear_peak * GEAR_CRUST))
		return
	coat = _coat_of(v)
	# Cada oruga aporta la mitad.
	var share := moved * 0.5 * mud
	coat.gear = minf(coat.gear + share / GEAR_FULL_M, 1.0)
	coat.gear_peak = maxf(coat.gear_peak, coat.gear)
	coat.hull = minf(coat.hull + share / HULL_FULL_M * clampf(speed / HULL_SPEED, 0.25, 2.0), 1.0)
	coat.wet = minf(coat.wet + share / 4.0, 1.0)
	_tint(coat, point, clampf(share / 6.0, 0.0, 1.0))


## Una explosión en el barro (`mud` 0 a 1) con un cráter de `radius` m salpica los vehículos cercanos.
func splash(point: Vector3, radius: float, mud: float, vehicles: Array[TrackedVehicle]) -> void:
	var reach := radius * SPLASH_REACH + 1.5
	for v in vehicles:
		if not is_instance_valid(v):
			continue
		var near := 1.0 - clampf(v.global_position.distance_to(point) / reach, 0.0, 1.0)
		if near <= 0.0 or mud < MIN_MUD:
			continue
		var coat := _coat_of(v)
		coat.hull = minf(coat.hull + SPLASH_HULL * mud * near * clampf(radius, 0.3, 1.5), 1.0)
		coat.gear = maxf(coat.gear, coat.hull * 0.5)
		coat.gear_peak = maxf(coat.gear_peak, coat.gear)
		coat.wet = 1.0
		_tint(coat, point, 0.5)


## Deja el vehículo limpio.
func clean(v: TrackedVehicle) -> void:
	var coat: Coat = _coats.get(v)
	if coat == null:
		return
	for g in coat.parts:
		if is_instance_valid(g):
			g.set_instance_shader_parameter("mud", Vector3.ZERO)
			if g.material_overlay == material and float(v.get_meta("jug227_burnt", 0.0)) <= 0.0:
				g.material_overlay = null
	_coats.erase(v)
	v.remove_meta(VehicleDamageEffects.MUD_META)


func _process(delta: float) -> void:
	for v: Variant in _coats.keys():
		if not is_instance_valid(v):
			_coats.erase(v)
			continue
		var coat: Coat = _coats[v]
		coat.wet = maxf(coat.wet - delta / DRY_SECONDS, minf(coat.wet, DAMP))
		var now := Vector3(coat.gear, coat.hull, coat.wet)
		if (now - coat.shown).abs()[(now - coat.shown).abs().max_axis_index()] >= STEP:
			_show(coat, now)


func _coat_of(v: TrackedVehicle) -> Coat:
	var coat: Coat = _coats.get(v)
	if coat == null:
		coat = Coat.new()
		_coats[v] = coat
		_dress(v, coat)
	return coat


func _tint(coat: Coat, point: Vector3, share: float) -> void:
	if map != null:
		coat.color = coat.color.lerp(GroundDust.at(map, map.on_ground(point)), share)


## Pone la capa en las mallas de `v` y les dice a qué altura del suelo está cada punto (en reposo) y qué tan atrás.
func _dress(v: TrackedVehicle, coat: Coat) -> void:
	if material == null:
		return
	v.set_meta(VehicleDamageEffects.MUD_META, true)
	var inside: Node = v.find_child(v.rig.interior_node, true, false) if v.rig != null and not v.rig.interior_node.is_empty() else null
	var to_vehicle := v.global_transform.affine_inverse()
	# El suelo, en el sistema del vehículo.
	var ground := 0.0
	var length := 6.0
	if v.rig != null:
		ground = -v.rig.ground_offset
		if not v.rig.hull_boxes.is_empty():
			length = v.rig.hull_boxes[0].size.z
	for node in v.find_children("*", "GeometryInstance3D", true, false):
		var g := node as GeometryInstance3D
		if not VehicleDamageEffects.is_body_part(g, v) or (inside != null and (g == inside or inside.is_ancestor_of(g))):
			continue
		if g.material_overlay != null and g.material_overlay != material:
			continue
		var local := to_vehicle * g.global_transform
		# altura = y del punto en el vehículo − suelo; atrás = z / largo + 0,5 (el frente mira a −z).
		var up := Vector4(local.basis.x.y, local.basis.y.y, local.basis.z.y, local.origin.y - ground)
		var back := Vector4(local.basis.x.z, local.basis.y.z, local.basis.z.z, local.origin.z) / maxf(length, 1.0)
		back.w += 0.5
		if g is MultiMeshInstance3D or _is_wheel(v, g):
			# Giran con la marcha: se embarran parejo. −1: es del rodaje.
			up = Vector4(0.0, 0.0, 0.0, -1.0)
			back = Vector4.ZERO
		g.material_overlay = material
		g.set_instance_shader_parameter("mud_up", up)
		g.set_instance_shader_parameter("mud_back", back)
		coat.parts.append(g)


static func _is_wheel(v: TrackedVehicle, g: Node) -> bool:
	var n := g
	while n != null and n != v:
		for wheel in v.wheel_nodes():
			if n == wheel:
				return true
		n = n.get_parent()
	return false


func _show(coat: Coat, now: Vector3) -> void:
	coat.shown = now
	# El barro de los mapas es más gris que su polvo.
	var gray := coat.color.get_luminance()
	var c := Color(gray, gray, gray).lerp(coat.color, 0.65) * SHADE
	c = c.srgb_to_linear()
	for g in coat.parts:
		if is_instance_valid(g):
			# La raíz: lo primero que salpica se nota enseguida.
			g.set_instance_shader_parameter("mud", Vector3(now.x, pow(now.y, 0.5), now.z))
			g.set_instance_shader_parameter("mud_tint", Vector3(c.r, c.g, c.b))
