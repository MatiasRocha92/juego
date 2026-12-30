class_name HeBurstFx
extends Node3D

## JUG-313 (D627; dibujos/explosion-25mm-30mm-HE.png): estallido de un proyectil HE de 25 o 30 mm. Solo presentación.
## - Un fogonazo blanco de unos cuadros con resplandor (burst_flash.gdshader).
## - SPARKS chispas blancas, siempre las mismas por impacto: salen como rayitas, el aire las frena, quedan como puntos y
##   se apagan (he_sparks.gdshader). El vuelo lo calcula la GPU con la semilla; un impacto cuesta una instancia.
## - Una luz breve con una cola tenue (la de las chispas).
## La forma del estallido (Pattern) se sortea según dónde pega (Surface) sin repetir las últimas; la rapidez, la vida, el
## tinte y el rebote también dependen de la superficie y varían en cada impacto.
## Lo usan ShellImpactEffect (suelo y edificios) y VehicleDamageEffects (blindaje).

enum Surface { EARTH, MUD, HARD, MASONRY, WOOD, METAL }
enum Pattern { FAN, CROWN, TWIN, SIDE, JETS, DOME, FOUNTAIN }

const SPARKS_SHADER: Shader = preload("res://game/effects/he_sparks.gdshader")
const FLASH_SHADER: Shader = preload("res://game/effects/burst_flash.gdshader")
const SPARKS: int = 420
## Estallidos a la vez (un 2A42 a 600/min tiene unos 15 vivos); el más viejo deja su lugar.
const MAX_BURSTS: int = 48
const MAX_LIGHTS: int = 3
## Lo más que vive una chispa (s): la vida del shader (1 × 1,5) por la mayor de LOOKS y su variación.
const LIFE_MAX: float = 2.4
const FLASH_SECONDS := Vector2(0.11, 0.16)
const FLASH_WIDTH := Vector2(2.6, 3.6)
const LIGHT_COLOR := Color(1.0, 0.86, 0.62)
const LIGHT_ENERGY: float = 16.0
const LIGHT_RANGE: float = 13.0
const LIGHT_SECONDS: float = 0.1
const GLOW_SECONDS: float = 0.5
const GLOW_SHARE: float = 0.09
const NO_REPEAT: int = 2
## Las chispas y el fogonazo se dibujan encima del humo.
const SORT_AHEAD_M: float = 60.0
## Alcance (m) de la caja de recorte de un estallido.
const REACH_M: float = 16.0

## Por superficie: peso de cada forma (en el orden de Pattern), rapidez (m/s), vida (s), calidez (0 blanco, 1 dorado),
## aplastado contra la superficie, rebote y frenado (1/s).
const LOOKS: Dictionary = {
	Surface.EARTH: {"patterns": [0.34, 0.14, 0.2, 0.1, 0.12, 0.0, 0.1], "speed": 27.0, "life": 0.95, "warmth": 0.12, "flat": 0.3, "bounce": 0.12, "drag": 4.6},
	Surface.MUD: {"patterns": [0.2, 0.1, 0.1, 0.05, 0.2, 0.0, 0.35], "speed": 23.0, "life": 0.8, "warmth": 0.35, "flat": 0.1, "bounce": 0.0, "drag": 4.8},
	Surface.HARD: {"patterns": [0.2, 0.25, 0.2, 0.2, 0.15, 0.0, 0.0], "speed": 31.0, "life": 1.1, "warmth": 0.05, "flat": 0.5, "bounce": 0.45, "drag": 4.2},
	Surface.MASONRY: {"patterns": [0.2, 0.15, 0.1, 0.1, 0.2, 0.25, 0.0], "speed": 27.0, "life": 1.1, "warmth": 0.22, "flat": 0.0, "bounce": 0.3, "drag": 4.4},
	Surface.WOOD: {"patterns": [0.2, 0.0, 0.1, 0.15, 0.3, 0.25, 0.0], "speed": 22.0, "life": 1.3, "warmth": 0.6, "flat": 0.0, "bounce": 0.15, "drag": 4.4},
	Surface.METAL: {"patterns": [0.1, 0.25, 0.15, 0.25, 0.15, 0.1, 0.0], "speed": 32.0, "life": 1.1, "warmth": 0.0, "flat": 0.3, "bounce": 0.45, "drag": 4.2},
}

## Estallidos dibujados y lo último que salió (pruebas).
var played: int = 0
var last_pattern: int = -1
var last_surface: int = -1
var _sparks: MultiMeshInstance3D
var _flashes: MultiMeshInstance3D
var _spark_material: ShaderMaterial
var _flash_material: ShaderMaterial
var _born := PackedFloat32Array()
var _next: int = 0
var _recent: Array[int] = []
var _lights: Array[OmniLight3D] = []
var _light_age := PackedFloat32Array()
var _light_energy := PackedFloat32Array()
var _next_light: int = 0
var _now: float = 0.0
var _rng := RandomNumberGenerator.new()
static var _mesh: ArrayMesh


func _init() -> void:
	name = "HeBurstFx"
	top_level = true
	_rng.seed = 20261228
	_born.resize(MAX_BURSTS)
	_born.fill(-INF)
	_spark_material = ShaderMaterial.new()
	_spark_material.shader = SPARKS_SHADER
	_sparks = _instances("Sparks", spark_mesh(), _spark_material)
	_flash_material = ShaderMaterial.new()
	_flash_material.shader = FLASH_SHADER
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_flashes = _instances("Flashes", quad, _flash_material)
	for i in MAX_LIGHTS:
		var light := OmniLight3D.new()
		light.light_volumetric_fog_energy = LightShafts.fire_air()
		light.light_color = LIGHT_COLOR
		light.visible = false
		add_child(light)
		_lights.append(light)
		_light_age.append(INF)
		_light_energy.append(0.0)


func _instances(node_name: String, mesh: Mesh, material: ShaderMaterial) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = MAX_BURSTS
	mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = mm
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.sorting_offset = SORT_AHEAD_M
	node.visible = false
	add_child(node)
	return node


## SPARKS cuadrados (x de −0,5 a 0,5; y de 0 a 1) con el número de chispa en UV2.x.
static func spark_mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var ids := PackedVector2Array()
	var indices := PackedInt32Array()
	for k in SPARKS:
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			vertices.append(Vector3(corner.x - 0.5, corner.y, 0.0))
			uvs.append(corner)
			ids.append(Vector2(k, 0.0))
		var b := k * 4
		indices.append_array(PackedInt32Array([b, b + 1, b + 2, b, b + 2, b + 3]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = ids
	arrays[Mesh.ARRAY_INDEX] = indices
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _mesh


## Estallido en `point` sobre una superficie `surface` de normal `normal`, de un proyectil que venía hacia `incoming`
## (cero: sin saber). `floor_y`: suelo donde rebotan las chispas (-INF: ninguno). `size`: 1 para 25 mm.
func play(point: Vector3, normal: Vector3, surface: int, incoming: Vector3 = Vector3.ZERO, floor_y: float = -INF, size: float = 1.0) -> void:
	if not is_inside_tree():
		return
	var look: Dictionary = LOOKS[surface]
	var n := normal.normalized() if normal.length_squared() > 0.0001 else Vector3.UP
	var pattern := _pick(look["patterns"])
	last_pattern = pattern
	last_surface = surface
	# El costado: hacia donde seguía el proyectil, a lo largo de la superficie (con algo de azar).
	var side := incoming - n * incoming.dot(n)
	if side.length_squared() < 0.01 * maxf(incoming.length_squared(), 0.01):
		side = n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT)
	side = side.normalized().rotated(n, _rng.randf_range(-0.6, 0.6))
	if pattern == Pattern.TWIN:
		# Los dos abanicos se abren a los costados de la trayectoria.
		side = side.rotated(n, PI * 0.5)
	# El eje no es siempre la normal: el estallido se inclina un poco.
	var axis := (n + side * _rng.randf_range(-0.12, 0.3)).normalized()
	side = (side - axis * side.dot(axis)).normalized()
	var origin := point + n * 0.12
	var slot := _next
	_next = (_next + 1) % MAX_BURSTS
	_born[slot] = _now
	played += 1
	var ground := floor_y - origin.y if is_finite(floor_y) else -1000.0
	var mm := _sparks.multimesh
	mm.set_instance_transform(slot, Transform3D(Basis(axis, Vector3(_now, _rng.randf_range(1.0, 1000.0), ground), side), origin))
	mm.set_instance_color(slot, Color(float(pattern), clampf(float(look["flat"]) * _rng.randf_range(0.5, 1.4), 0.0, 0.8),
		float(look["speed"]) * sqrt(size) * _rng.randf_range(0.82, 1.2), float(look["life"]) * _rng.randf_range(0.8, 1.2)))
	mm.set_instance_custom_data(slot, Color(0.05 * sqrt(size) * _rng.randf_range(0.85, 1.15),
		clampf(float(look["warmth"]) + _rng.randf_range(-0.08, 0.14), 0.0, 1.0), look["bounce"], float(look["drag"]) * _rng.randf_range(0.9, 1.15)))
	_show(_sparks, slot, origin, REACH_M)
	# Fogonazo: apaisado en el suelo, redondo en una pared.
	var width := _rng.randf_range(FLASH_WIDTH.x, FLASH_WIDTH.y) * sqrt(size)
	var tall := -_rng.randf_range(0.6, 0.85) if n.y > 0.7 else _rng.randf_range(0.85, 1.05)
	var center := origin + n * width * 0.12
	mm = _flashes.multimesh
	mm.set_instance_transform(slot, Transform3D(Basis.IDENTITY, center))
	mm.set_instance_color(slot, Color(tall, clampf(float(look["warmth"]) + 0.25, 0.0, 1.0), 1.0, 1.0))
	mm.set_instance_custom_data(slot, Color(_now, _rng.randf_range(0.0, 100.0), width, _rng.randf_range(FLASH_SECONDS.x, FLASH_SECONDS.y)))
	_show(_flashes, slot, center, width * 2.0)
	var light := _lights[_next_light]
	_light_age[_next_light] = 0.0
	_light_energy[_next_light] = LIGHT_ENERGY * size * DayCycle.eye
	_next_light = (_next_light + 1) % MAX_LIGHTS
	light.global_position = origin + n * 0.9
	light.omni_range = LIGHT_RANGE * sqrt(size)
	light.light_energy = LIGHT_ENERGY * size * DayCycle.eye
	light.visible = true


func _show(node: MultiMeshInstance3D, slot: int, at: Vector3, reach: float) -> void:
	var mm := node.multimesh
	var box := AABB(at - Vector3.ONE * reach, Vector3.ONE * reach * 2.0)
	mm.custom_aabb = mm.custom_aabb.merge(box) if node.visible else box
	mm.visible_instance_count = maxi(mm.visible_instance_count, slot + 1)
	node.visible = true


func _pick(weights: Array) -> int:
	var total := 0.0
	for i in weights.size():
		total += 0.0 if _recent.has(i) else float(weights[i])
	var left := _rng.randf() * total
	var chosen := 0
	for i in weights.size():
		if _recent.has(i) or float(weights[i]) <= 0.0:
			continue
		chosen = i
		left -= float(weights[i])
		if left <= 0.0:
			break
	_recent.append(chosen)
	if _recent.size() > NO_REPEAT:
		_recent.pop_front()
	return chosen


## Estallidos con chispas en el aire.
func alive_count() -> int:
	var n := 0
	for born in _born:
		n += 1 if _now - born < LIFE_MAX else 0
	return n


func _process(delta: float) -> void:
	global_transform = Transform3D.IDENTITY
	_now += delta
	if _sparks.visible:
		_spark_material.set_shader_parameter("now", _now)
		_flash_material.set_shader_parameter("now", _now)
		if alive_count() == 0:
			for node: MultiMeshInstance3D in [_sparks, _flashes]:
				node.visible = false
				node.multimesh.visible_instance_count = 0
			_next = 0
	for i in _lights.size():
		if _light_age[i] == INF:
			continue
		_light_age[i] += delta
		var t := _light_age[i]
		if t >= GLOW_SECONDS:
			_light_age[i] = INF
			_lights[i].visible = false
			continue
		var flash := maxf(1.0 - t / LIGHT_SECONDS, 0.0)
		_lights[i].light_energy = _light_energy[i] * (flash * flash + GLOW_SHARE * (1.0 - t / GLOW_SECONDS))


## Tamaño del estallido de `definition`: 1 el de 25 mm.
static func size_of(definition: ExplosiveDefinition) -> float:
	return clampf(pow(definition.visual_kg() / 0.04, 1.0 / 3.0), 0.7, 1.4)


## Superficie de lo que tocó el proyectil: chapa, pared, madera, o el suelo que diga `explosions`.
static func surface_of(collider: Object, point: Vector3, explosions: ExplosionService) -> int:
	var node := collider as Node
	if node != null:
		if TrackedVehicle.of_collider(node) != null:
			return Surface.METAL
		if node.has_meta(StructureService.STANDING_TREE):
			return Surface.WOOD
		var structure := node.get_parent() as DestructibleStructure
		if structure != null and node.has_meta(&"structure_element"):
			return Surface.WOOD if structure.graph.materials[int(node.get_meta(&"structure_element"))].material_id.begins_with("timber") else Surface.MASONRY
		# Una casa intacta todavía no es una DestructibleStructure: sus cuerpos cuelgan del objeto del mapa.
		var owner_node := node
		for depth in 4:
			if owner_node == null:
				break
			if owner_node.has_meta(MapObjectBuilder.BUILDER_META):
				var builder := owner_node.get_meta(MapObjectBuilder.BUILDER_META) as HouseBuilder
				return Surface.WOOD if builder != null and builder.layout.wall_surface == "boards" else Surface.MASONRY
			owner_node = owner_node.get_parent()
		if node.has_meta(HouseBuilder.WALL_META):
			return Surface.MASONRY
		match ImpactSurface.material_of(node):
			"brick", "concrete":
				return Surface.MASONRY
			"metal":
				return Surface.METAL
			"wood":
				return Surface.WOOD
	if explosions != null:
		if explosions.mud_amount(point) > 0.0:
			return Surface.MUD
		if explosions.is_hard_ground(point):
			return Surface.HARD
	return Surface.EARTH
