class_name BandageVisual
extends Node3D

## JUG-056 (D240): la venda que se ve. Solo presentación: lee `Soldier.bandage_stage`,
## `bandage_progress`, `bandaging_zone` y las heridas (`HealthComponent.wounds`); no escribe nada
## de la simulación.
## - Mientras se venda (WRAP): el rollo en la mano que lo lleva, la tira desde la pierna hasta el
##   rollo y las vueltas que ya dio, una a una.
## - Con la herida vendada (Wound.BANDAGED): todas las vueltas, hasta que lo trate un compañero.
## Las vueltas son anillos alrededor de la pantorrilla (hueso LegLower, hacia Foot). Los números
## de las vueltas son los de `prone_bandage_*` (tools/retarget_mocap.py, WRAP_*): mantenerlos
## iguales.
## JUG-055 (D239): también el antebrazo (ArmLower, hacia Hand). Mientras lo cura un compañero
## (`aid_helper_id`, `aid_progress`), las vueltas de cada herida sin curar aparecen una a una; ya
## curada (Wound.DRESSED), todas.

const WRAP_SECONDS: float = 8.0
const TURNS: int = 6
## Parte del vendaje (0–1) en que empiezan y acaban las vueltas (WRAP_TURNS_FROM/TO ÷ WRAP_SECONDS).
const TURNS_FROM: float = 0.4 / WRAP_SECONDS
const TURNS_TO: float = 6.8 / WRAP_SECONDS
## Parte de la pantorrilla, desde la rodilla, que cubre la venda (WRAP_BAND).
const BAND_FROM: float = 0.20
const BAND_TO: float = 0.44
## Radio de la venda si no se puede medir la malla (m) y lo que engorda cada vuelta. La pantorrilla
## con el pantalón no es redonda (0,07–0,13 m del eje en la malla LOD): cada vuelta se ajusta a la
## malla (`_profile`): en SECTORS sectores alrededor del hueso, lo más lejano del eje más CLEARANCE.
const LEG_RADIUS: float = 0.112
const LAYER: float = 0.003
const SECTORS: int = 16
const CLEARANCE: float = 0.006
## Peso mínimo de la pantorrilla en un vértice para medirlo.
const MIN_WEIGHT: float = 0.4
## Alto de cada vuelta respecto del paso entre vueltas (se solapan, como una venda de verdad).
const RING_OVERLAP: float = 1.6
## El rollo: radio y largo (m), y cuánto entra desde la muñeca hacia la pierna (en la palma).
const ROLL_RADIUS: float = 0.022
const ROLL_LENGTH: float = 0.055
const ROLL_INSET: float = 0.055
## La tira entre la pierna y el rollo: ancho y grosor (m).
const STRIP_WIDTH: float = 0.04
const STRIP_THICKNESS: float = 0.003
const COLOR: Color = Color(0.86, 0.84, 0.76)
const LEGS: Dictionary = {"leg_left": "L", "leg_right": "R"}
## JUG-055: cada miembro: [hueso, hueso hijo hacia el que va, parte del hueso donde empieza y acaba
## la venda, holgura extra (m)]. La manga se hincha al doblar el codo (el contorno se mide en
## reposo): sin holgura extra, la venda del antebrazo quedaba casi toda dentro de la manga.
const LIMBS: Dictionary = {
	"leg_left": ["LegLower.L", "Foot.L", BAND_FROM, BAND_TO, 0.0],
	"leg_right": ["LegLower.R", "Foot.R", BAND_FROM, BAND_TO, 0.0],
	"arm_left": ["ArmLower.L", "Hand.L", 0.4, 0.75, ARM_CLEARANCE],
	"arm_right": ["ArmLower.R", "Hand.R", 0.4, 0.75, ARM_CLEARANCE],
}
const ARM_CLEARANCE: float = 0.014

static var _material: StandardMaterial3D
## Mallas de las vueltas por modelo y pierna ("ruta|lado" → Array[Mesh]); las comparten los
## soldados del mismo modelo.
static var _ring_meshes: Dictionary = {}

var _soldier: Soldier
var _skeleton: Skeleton3D
## zona → Array[MeshInstance3D] (las vueltas, de la rodilla hacia el pie).
var _rings: Dictionary = {}
## zona → [hueso LegLower, hueso Foot].
var _bones: Dictionary = {}
var _hands: Dictionary = {}
var _model_key: String = ""
var _roll: MeshInstance3D
var _strip: MeshInstance3D
var _shown: Dictionary = {}
var _last_angle: float = INF
var _wrap_sign: float = 1.0


func configure(skeleton: Skeleton3D, soldier: Soldier, model_key: String = "") -> void:
	_skeleton = skeleton
	_soldier = soldier
	_model_key = model_key
	name = "BandageVisual"
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.albedo_color = COLOR
		_material.roughness = 1.0
		_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	for zone: String in LIMBS:
		var lower := skeleton.find_bone(LIMBS[zone][0])
		var end := skeleton.find_bone(LIMBS[zone][1])
		if lower >= 0 and end >= 0:
			_bones[zone] = [lower, end]
			_shown[zone] = 0
	for side in ["L", "R"]:
		_hands[side] = skeleton.find_bone("Hand." + side)


## Las vueltas de `zone`, hechas la primera vez que hacen falta: un enganche al hueso se mueve con
## él en cada cuadro y la mayoría de los soldados nunca se venda.
func _leg_rings(zone: String) -> Array[MeshInstance3D]:
	if _rings.has(zone):
		return _rings[zone]
	var lower: int = _bones[zone][0]
	var foot: int = _bones[zone][1]
	var band_from: float = LIMBS[zone][2]
	var band_to: float = LIMBS[zone][3]
	var attachment := BoneAttachment3D.new()
	attachment.name = "Bandage_" + zone
	_skeleton.add_child(attachment)
	attachment.bone_name = LIMBS[zone][0]
	# El pie (o la mano), en el espacio del hueso: hacia dónde va y cuánto mide.
	var shin := _skeleton.get_bone_rest(foot).origin
	var step := (band_to - band_from) / TURNS
	var key := "%s|%s" % [_model_key, zone]
	if _model_key.is_empty() or not _ring_meshes.has(key):
		var meshes: Array[Mesh] = []
		var height := shin.length() * step * RING_OVERLAP
		for i in TURNS:
			var centre := shin.length() * (band_from + step * (i + 0.5))
			meshes.append(_tube(_profile(_skeleton, lower, centre - height * 0.5, centre + height * 0.5), height, LAYER * i + float(LIMBS[zone][4])))
		_ring_meshes[key] = meshes
	var rings: Array[MeshInstance3D] = []
	for i in TURNS:
		var ring := MeshInstance3D.new()
		ring.mesh = _ring_meshes[key][i]
		ring.material_override = _material
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# La malla de la vuelta ya está en el espacio del hueso; aquí, a su altura (el pie va por
		# +Y: Foot está en (0, largo, 0) de LegLower, comprobado en la captura).
		ring.transform = Transform3D(Basis.IDENTITY, Vector3(0.0, shin.length() * (band_from + step * (i + 0.5)), 0.0))
		ring.visible = false
		attachment.add_child(ring)
		rings.append(ring)
	_rings[zone] = rings
	return rings


## El rollo y la tira, hechos la primera vez.
func _ensure_pieces() -> void:
	if _roll != null:
		return
	_roll = MeshInstance3D.new()
	var roll_mesh := CylinderMesh.new()
	roll_mesh.top_radius = ROLL_RADIUS
	roll_mesh.bottom_radius = ROLL_RADIUS
	roll_mesh.height = ROLL_LENGTH
	roll_mesh.radial_segments = 10
	_roll.mesh = roll_mesh
	_strip = MeshInstance3D.new()
	var strip_mesh := BoxMesh.new()
	strip_mesh.size = Vector3(STRIP_THICKNESS, STRIP_WIDTH, 1.0)
	_strip.mesh = strip_mesh
	for piece: MeshInstance3D in [_roll, _strip]:
		piece.material_override = _material
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		piece.top_level = true
		piece.visible = false
		add_child(piece)


## Pone las vueltas, el rollo y la tira según el vendaje en curso y las heridas. Barato si no hay
## nada que mostrar.
func refresh() -> void:
	if _soldier == null:
		return
	var wrapping := _soldier.bandage_stage == Soldier.BandageStage.WRAP and _bones.has(_soldier.bandaging_zone)
	if not wrapping and _soldier.health.wounds.is_empty() and not _any_shown():
		return
	var turns := _turns(_soldier.bandage_progress) if wrapping else 0.0
	# JUG-055: lo cura un compañero: las heridas abiertas, vuelta a vuelta.
	var aided := not _soldier.aid_helper_id.is_empty() and _soldier.aid_progress > 0.0
	for zone: String in _bones:
		var count := 0
		var wound: int = _soldier.health.wounds.get(zone, -1)
		if wrapping and zone == _soldier.bandaging_zone:
			count = clampi(floori(turns + 0.5), 0, TURNS) if _soldier.bandage_progress < TURNS_TO else TURNS
		elif wound == HealthComponent.Wound.BANDAGED or wound == HealthComponent.Wound.DRESSED:
			count = TURNS
		elif aided and wound == HealthComponent.Wound.OPEN:
			count = clampi(ceili(_soldier.aid_progress * TURNS), 0, TURNS)
		_show_rings(zone, count)
	if not wrapping or _soldier.bandage_progress >= TURNS_TO:
		if _roll != null:
			_roll.visible = false
			_strip.visible = false
		_last_angle = INF
		return
	_ensure_pieces()
	_place_roll(_soldier.bandaging_zone, turns)


## Vueltas dadas (con la parte de la que va) en la parte `progress` del vendaje.
static func _turns(progress: float) -> float:
	return clampf((progress - TURNS_FROM) / (TURNS_TO - TURNS_FROM), 0.0, 1.0) * TURNS


## Lado de la mano que lleva el rollo: la de la pierna herida en la primera mitad de cada vuelta
## (por arriba), la otra en la segunda (por debajo).
static func carrier_side(zone: String, progress: float) -> String:
	var hurt: String = LEGS.get(zone, "R")
	var turns := _turns(progress)
	if progress < TURNS_FROM or fposmod(turns, 1.0) < 0.5:
		return hurt
	return "L" if hurt == "R" else "R"


func rings_shown(zone: String) -> int:
	return _shown.get(zone, 0)


func roll_visible() -> bool:
	return _roll != null and _roll.visible


func roll_position() -> Vector3:
	return _roll.global_position if _roll != null else Vector3.INF


func _place_roll(zone: String, turns: float) -> void:
	var bones: Array = _bones[zone]
	var to_world := _skeleton.global_transform
	var knee := to_world * _skeleton.get_bone_global_pose(bones[0]).origin
	var ankle := to_world * _skeleton.get_bone_global_pose(bones[1]).origin
	var along := (ankle - knee).normalized()
	var wrist := to_world * _skeleton.get_bone_global_pose(_hands[carrier_side(zone, _soldier.bandage_progress)]).origin
	# El rollo en la palma: de la muñeca hacia el eje de la pantorrilla, sin entrar en la pierna.
	var axis_point := knee + along * (wrist - knee).dot(along)
	var inward := axis_point - wrist
	var out := inward.length()
	var roll_at := wrist + inward.normalized() * clampf(out - LEG_RADIUS - ROLL_RADIUS, 0.0, ROLL_INSET)
	_roll.global_transform = Transform3D(_basis_along(along), roll_at)
	_roll.visible = true
	# La tira sale de la pierna por la tangente, por detrás del rollo según hacia dónde gira.
	var share := BAND_FROM + (BAND_TO - BAND_FROM) * turns / TURNS
	var centre := knee + along * (ankle - knee).length() * share
	var radial := roll_at - centre
	radial -= along * radial.dot(along)
	var distance := radial.length()
	if distance <= LEG_RADIUS + 0.005:
		_strip.visible = false
		return
	var reference := _skeleton.global_basis * _skeleton.get_bone_global_pose(bones[0]).basis.x
	reference = (reference - along * reference.dot(along)).normalized()
	var angle := atan2(along.dot(reference.cross(radial)), reference.dot(radial))
	if _last_angle != INF:
		var delta := wrapf(angle - _last_angle, -PI, PI)
		if absf(delta) > 0.002:
			_wrap_sign = signf(delta)
	_last_angle = angle
	var back := acos(clampf(LEG_RADIUS / distance, -1.0, 1.0)) * -_wrap_sign
	var leaves := centre + radial.normalized().rotated(along, back) * LEG_RADIUS
	var span := roll_at - leaves
	if span.length() < 0.01:
		_strip.visible = false
		return
	# Escala propia de la tira (a lo largo de su -Z), no la del padre.
	var basis := Basis.looking_at(span, along) * Basis.from_scale(Vector3(1.0, 1.0, span.length()))
	_strip.global_transform = Transform3D(basis, (leaves + roll_at) * 0.5)
	_strip.visible = true


func _show_rings(zone: String, count: int) -> void:
	if _shown.get(zone, 0) == count:
		return
	_shown[zone] = count
	var rings := _leg_rings(zone)
	for i in rings.size():
		rings[i].visible = i < count


func _any_shown() -> bool:
	for zone: String in _shown:
		if _shown[zone] > 0:
			return true
	return roll_visible()


## Lo más lejano del eje de la pantorrilla (hueso `bone`, por su Y) de la malla con piel, en SECTORS
## sectores, entre las alturas `from` y `to` del hueso (m): el contorno del pantalón ahí. Con la pose
## de reposo (`Skin.get_bind_pose`). Sectores sin vértices: los vecinos o LEG_RADIUS.
static func _profile(skeleton: Skeleton3D, bone: int, from: float, to: float) -> PackedFloat32Array:
	var found: Array[PackedFloat32Array] = []
	for part in BodyMeshData.parts_of(skeleton):
		var data := BodyMeshData.of(part, skeleton)
		found.append(radii(data, data.bind_of(skeleton.get_bone_name(bone)), from, to))
	return _filled(found)


## Radio en cada sector (0: sin vértices) de la malla `data` alrededor del hueso de la piel `bind`. Sirve en otro hilo.
static func radii(data: BodyMeshData, bind: int, from: float, to: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(SECTORS)
	if bind < 0:
		return out
	var to_bone := data.bind_poses[bind]
	for arrays in data.surfaces:
		if arrays[Mesh.ARRAY_BONES] == null:
			continue
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		if vertices.is_empty() or bones.is_empty():
			continue
		@warning_ignore("integer_division")
		var per := bones.size() / vertices.size()
		for v in vertices.size():
			var weight := 0.0
			for k in per:
				if bones[v * per + k] == bind:
					weight += weights[v * per + k]
			if weight < MIN_WEIGHT:
				continue
			var p := to_bone * vertices[v]
			if p.y < from or p.y > to:
				continue
			var sector := posmod(floori((atan2(p.z, p.x) + PI) / TAU * SECTORS), SECTORS)
			out[sector] = maxf(out[sector], Vector2(p.x, p.z).length())
	return out


## El contorno de todas las piezas; los sectores vacíos toman el de al lado.
static func _filled(found: Array[PackedFloat32Array]) -> PackedFloat32Array:
	var radii_all := PackedFloat32Array()
	radii_all.resize(SECTORS)
	for each in found:
		for i in SECTORS:
			radii_all[i] = maxf(radii_all[i], each[i])
	for i in SECTORS:
		if radii_all[i] <= 0.0:
			var a := radii_all[posmod(i - 1, SECTORS)]
			var b := radii_all[posmod(i + 1, SECTORS)]
			radii_all[i] = maxf(a, b) if maxf(a, b) > 0.0 else LEG_RADIUS - CLEARANCE
	return radii_all


## Una vuelta: tubo abierto a lo largo del Y del hueso, centrado en 0, `height` de alto, a
## CLEARANCE + `layer` por fuera del contorno `profile` (el radio de cada sector, en su centro).
static func _tube(profile: PackedFloat32Array, height: float, layer: float) -> Mesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := SECTORS * 2
	for i in steps + 1:
		var angle := -PI + TAU * (float(i) / steps)
		# Radio entre los centros de los sectores (el de cada sector, en su centro).
		var f := fposmod((angle + PI) / TAU * SECTORS - 0.5, SECTORS)
		var r := lerpf(profile[floori(f) % SECTORS], profile[(floori(f) + 1) % SECTORS], f - floori(f)) + CLEARANCE + layer
		var x := cos(angle) * r
		var z := sin(angle) * r
		tool.set_uv(Vector2(float(i) / steps, 0.0))
		tool.add_vertex(Vector3(x, -height * 0.5, z))
		tool.set_uv(Vector2(float(i) / steps, 1.0))
		tool.add_vertex(Vector3(x, height * 0.5, z))
	for i in steps:
		var a := i * 2
		tool.add_index(a)
		tool.add_index(a + 1)
		tool.add_index(a + 2)
		tool.add_index(a + 2)
		tool.add_index(a + 1)
		tool.add_index(a + 3)
	tool.generate_normals()
	return tool.commit()


## Giro cuyo eje Y es `along` (los cilindros de Godot van a lo largo de Y).
static func _basis_along(along: Vector3) -> Basis:
	var y := along.normalized()
	var helper := Vector3.UP if absf(y.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var x := helper.cross(y).normalized()
	return Basis(x, y, x.cross(y))
