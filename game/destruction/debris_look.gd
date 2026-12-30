class_name DebrisLook
extends RefCounted

## JUG-307 (D621): de qué son los cascotes de una pieza rota: su clase, el color de fuera (`color`) y el de dentro (`core`),
## los mismos que se ven en la pared. Da el tamaño de cada cascote (`piece`) y cómo se dibuja un trozo (`layout`):
## los de ladrillo, con ladrillos del tamaño de los de la textura. Lo dibuja `debris.gdshader`. Solo aspecto.

## El orden es el del sombreador.
enum Kind { LUMP, BRICK, WOOD, SLATE, METAL, THATCH }

## Ladrillo macizo corriente (m), el de tools/build_house_surfaces.py.
const BRICK_SIZE: Vector3 = Vector3(0.25, 0.065, 0.12)
## Alto de una hilada con su junta.
const COURSE: float = 0.077
## Un trozo cuyo lado mayor no pasa de esto se dibuja como ladrillos (o tablas) sueltos que caen juntos.
const LOOSE_SIDE: float = 0.4
const SHADER: Shader = preload("res://game/destruction/debris.gdshader")
## Números por instancia en un búfer: transformación 3×4, color y datos propios.
const STRIDE: int = 20
## El tope del sombreador.
const MAX_CUTAWAYS: int = 8
## Fachadas: clase y color de dentro (sin color: el de la propia superficie).
const WALLS: Dictionary = {
	"brick": [Kind.BRICK], "plaster": [Kind.BRICK, Color(0.5, 0.3, 0.22)], "limewash": [Kind.LUMP, Color(0.5, 0.43, 0.34)],
	"boards": [Kind.WOOD, Color(0.44, 0.36, 0.27)], "planks": [Kind.WOOD, Color(0.44, 0.36, 0.27)],
}
const SURFACE_KINDS: Dictionary = {"slate": Kind.SLATE, "metal": Kind.METAL, "thatch": Kind.THATCH, "render": Kind.LUMP, "floor": Kind.WOOD}

static var _material: ShaderMaterial
static var _loose_mesh: BoxMesh
static var _slab_mesh: BoxMesh

var kind: Kind = Kind.LUMP
var color: Color
var core: Color


func _init(look_kind: Kind, outside: Color, inside: Color) -> void:
	kind = look_kind
	color = Color(outside, 1.0)
	core = Color(inside, 1.0)


## Aspecto de una pieza con `surface` (HouseSurfaces; "" si no tiene) y el material estructural `material_id`. `wall`:
## superficie de la fachada de la casa (de eso son también sus tabiques; "" si no es una casa). `pattern`: SurfacePatterns.
static func of(surface: String, outside: Color, material_id: String, wall: String, wall_color: Color, pattern: String = "") -> DebrisLook:
	var seen := HouseSurfaces.aged(surface, outside)
	if WALLS.has(surface) and (surface != "limewash" or not WALLS.has(wall)):
		var spec: Array = WALLS[surface]
		return DebrisLook.new(spec[0], seen, spec[1] if spec.size() > 1 else seen)
	if SURFACE_KINDS.has(surface):
		return DebrisLook.new(SURFACE_KINDS[surface], seen, seen)
	if surface == "limewash":
		# Encalado: la fachada de adobe, o un tabique de la misma obra que la fachada.
		material_id = "partition"
	match material_id:
		"brick", "partition":
			if WALLS.has(wall):
				var spec: Array = WALLS[wall]
				return DebrisLook.new(spec[0], seen, spec[1] if spec.size() > 1 else HouseSurfaces.aged(wall, wall_color))
			return DebrisLook.new(Kind.BRICK if pattern in ["", "brick"] else Kind.LUMP, seen, seen)
		"timber_beam", "timber_roof":
			return DebrisLook.new(Kind.WOOD, seen, seen)
	return DebrisLook.new(Kind.LUMP, seen, seen)


## Tamaño (largo, alto, ancho) de un cascote de unos `size` m.
func piece(size: float) -> Vector3:
	match kind:
		Kind.BRICK:
			if size > 0.13:
				return BRICK_SIZE * Vector3(1.0, 1.0, randf_range(0.96, 1.0))
			if size > 0.075:
				return Vector3(randf_range(0.08, 0.18), BRICK_SIZE.y, BRICK_SIZE.z)
			return Vector3(size, size * 0.55, size * 0.8)
		Kind.WOOD:
			return Vector3(size * randf_range(2.2, 4.0), randf_range(0.018, 0.032), randf_range(0.05, 0.125))
		Kind.SLATE:
			return Vector3(size * 1.7, 0.01, size * 1.3)
		Kind.METAL:
			return Vector3(size * 2.4, 0.008, size * 1.6)
		Kind.THATCH:
			return Vector3(size * randf_range(1.6, 2.6), 0.025, randf_range(0.03, 0.07))
	return Vector3(size, size * randf_range(0.45, 0.75), size * randf_range(0.65, 1.0))


## Como `piece`, con su propio azar (para que un montículo dé siempre los mismos).
func piece_with(rng: RandomNumberGenerator, size: float) -> Vector3:
	match kind:
		Kind.BRICK:
			return Vector3(rng.randf_range(0.08, BRICK_SIZE.x) if size < 0.17 else BRICK_SIZE.x, BRICK_SIZE.y, BRICK_SIZE.z)
		Kind.WOOD:
			return Vector3(size * rng.randf_range(2.2, 4.0), rng.randf_range(0.018, 0.032), rng.randf_range(0.05, 0.125))
		Kind.SLATE, Kind.METAL:
			return Vector3(size * 1.9, 0.01, size * 1.4)
		Kind.THATCH:
			return Vector3(size * rng.randf_range(1.6, 2.6), 0.025, rng.randf_range(0.03, 0.07))
	return Vector3(size, size * rng.randf_range(0.45, 0.75), size * rng.randf_range(0.65, 1.0))


## De qué es un cascote suelto: casi siempre de lo de dentro; a veces, un pedazo del revoque.
func fragment() -> DebrisLook:
	if kind == Kind.WOOD or color.is_equal_approx(core):
		return self
	return DebrisLook.new(Kind.LUMP, color, color) if randf() < 0.22 else DebrisLook.new(kind, core, core)


## Cajas ([transformación, tamaño]) con que se dibuja un trozo de `size`: ladrillos o tablas sueltos si es chico; si no, una
## sola (un pedazo de pared, con sus hiladas).
func layout(size: Vector3) -> Array:
	if maxf(size.x, maxf(size.y, size.z)) > LOOSE_SIDE or (kind != Kind.BRICK and kind != Kind.WOOD):
		return [[Transform3D.IDENTITY, size]]
	var unit := BRICK_SIZE if kind == Kind.BRICK else Vector3(0.0, 0.026, 0.11)
	var pitch := Vector3(BRICK_SIZE.x, COURSE, 0.125) if kind == Kind.BRICK else Vector3(size.x, 0.06, 0.12)
	var counts := Vector3i(maxi(1, roundi(size.x / pitch.x)), maxi(1, floori(size.y / pitch.y)), maxi(1, roundi(size.z / pitch.z)))
	var result: Array = []
	for y in counts.y:
		for x in counts.x:
			for z in counts.z:
				# Faltan algunos, sobre todo arriba.
				if (y > 0 or z > 0) and randf() < 0.2 + 0.2 * y / counts.y:
					continue
				var length := minf(unit.x, size.x / counts.x) * (randf_range(0.45, 0.8) if randf() < 0.35 else 1.0) if kind == Kind.BRICK \
					else size.x * randf_range(0.8, 1.7)
				var box := Vector3(length, minf(unit.y, size.y), minf(unit.z, size.z))
				var center := (Vector3(x, y, z) + Vector3.ONE * 0.5) / Vector3(counts) * size - size * 0.5
				center.y = -size.y * 0.5 + (y + 0.5) * minf(pitch.y, size.y / counts.y)
				center += Vector3(randf_range(-0.02, 0.02), 0.0, randf_range(-0.012, 0.012))
				var turn := Basis(Vector3.UP, randf_range(-0.35, 0.35) * (0.4 + y)) * Basis(Vector3.RIGHT, randf_range(-0.06, 0.06))
				result.append([Transform3D(turn, center), box])
	return result


## Número para el sombreador: clase y caras con el color de fuera (`slab`: pedazo de pared o de tejado, las dos anchas).
func code(slab: bool) -> float:
	if color.is_equal_approx(core):
		return float(kind)
	return float(kind + (10 if slab else 20))


## Escribe en `buffer` (desde `at`) el color y los datos propios de una instancia.
func write(buffer: PackedFloat32Array, at: int, slab: bool, shade: float = 0.0) -> void:
	var tint := color.darkened(shade)
	var deep := core.darkened(shade)
	buffer[at] = tint.r
	buffer[at + 1] = tint.g
	buffer[at + 2] = tint.b
	buffer[at + 3] = randf()
	buffer[at + 4] = code(slab)
	buffer[at + 5] = deep.r
	buffer[at + 6] = deep.g
	buffer[at + 7] = deep.b


func save() -> Array:
	return [int(kind), color.to_html(false), core.to_html(false)]


## Lo guardado por `save`, o un aspecto liso de `fallback` si el mapa es de antes.
static func restore(data: Variant, fallback: Color) -> DebrisLook:
	if data is Array and (data as Array).size() >= 3 and Kind.values().has(int(data[0])):
		return DebrisLook.new(int(data[0]) as Kind, Color.from_string(str(data[1]), fallback), Color.from_string(str(data[2]), fallback))
	return DebrisLook.new(Kind.LUMP, fallback, fallback)


static func plain(outside: Color) -> DebrisLook:
	return DebrisLook.new(Kind.LUMP, outside, outside)


## JUG-310: no se dibuja lo que está dentro de `boxes` ([marco sin escala, caja]): las plantas que se ocultan para ver adentro.
static func set_cutaways(boxes: Array[Array]) -> void:
	var centers := PackedVector4Array()
	var halves := PackedVector4Array()
	for k in mini(boxes.size(), MAX_CUTAWAYS):
		var frame: Transform3D = boxes[k][0]
		var box: AABB = boxes[k][1]
		var center := frame * box.get_center()
		centers.append(Vector4(center.x, center.y, center.z, frame.basis.x.x))
		halves.append(Vector4(box.size.x * 0.5, box.size.y * 0.5, box.size.z * 0.5, frame.basis.x.z))
	var count := centers.size()
	centers.resize(MAX_CUTAWAYS)
	halves.resize(MAX_CUTAWAYS)
	for target: ShaderMaterial in [material(), RubblePile.material()]:
		target.set_shader_parameter(&"cut_centers", centers)
		target.set_shader_parameter(&"cut_halves", halves)
		target.set_shader_parameter(&"cut_count", count)


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		for entry: Array in [["brick_detail", "brick", "detail"], ["brick_normal", "brick", "normal"], ["wood_detail", "boards", "detail"],
				["lump_detail", "render", "detail"], ["slate_detail", "slate", "detail"], ["slate_normal", "slate", "normal"],
				["metal_detail", "metal", "detail"], ["thatch_detail", "thatch", "detail"]]:
			_material.set_shader_parameter(entry[0], HouseSurfaces.texture_of(entry[1], entry[2]))
	return _material


## Caja compartida: los cascotes sueltos, de 8 esquinas; los trozos (`slab`), con los lados partidos para comerles el borde.
static func mesh(slab: bool) -> BoxMesh:
	var made := _slab_mesh if slab else _loose_mesh
	if made == null:
		made = BoxMesh.new()
		made.size = Vector3.ONE
		if slab:
			made.subdivide_width = 2
			made.subdivide_height = 2
			made.subdivide_depth = 2
			_slab_mesh = made
		else:
			_loose_mesh = made
		made.material = material()
	return made


## MultiMesh de cascotes o trozos, vacío.
static func multimesh(slab: bool, count: int) -> MultiMesh:
	var result := MultiMesh.new()
	result.transform_format = MultiMesh.TRANSFORM_3D
	result.use_colors = true
	result.use_custom_data = true
	result.mesh = mesh(slab)
	result.instance_count = count
	return result


## Dibujo de las cajas `boxes` ([transformación, tamaño]) de un cuerpo que se mueve: un solo nodo.
func drawing(boxes: Array) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.name = "Mesh"
	node.multimesh = multimesh(true, boxes.size())
	var buffer := PackedFloat32Array()
	buffer.resize(boxes.size() * STRIDE)
	for k in boxes.size():
		var transform: Transform3D = boxes[k][0]
		write_transform(buffer, k * STRIDE, transform.basis * Basis.from_scale(boxes[k][1]), transform.origin)
		write(buffer, k * STRIDE + 12, true)
	node.multimesh.buffer = buffer
	return node


static func write_transform(buffer: PackedFloat32Array, base: int, basis: Basis, origin: Vector3) -> void:
	for row in 3:
		buffer[base + row * 4] = basis.x[row]
		buffer[base + row * 4 + 1] = basis.y[row]
		buffer[base + row * 4 + 2] = basis.z[row]
		buffer[base + row * 4 + 3] = origin[row]
