class_name HouseSurfaces
extends RefCounted

## JUG-306: materiales de superficie de una casa (`house_surface.gdshader`): revoque, cal, ladrillo, tablas,
## pizarra ondulada, chapa, paja, zócalo y piso, teñidos con los colores de la casa. Texturas propias
## (tools/build_house_surfaces.py). Un juego de materiales por casa, porque dependen de su sitio: el dibujo
## sigue a la pared, la suciedad sube desde su suelo y el lado de dentro de la fachada va enlucido.
## Un material de superficie no es un StandardMaterial3D: quien necesite su color usa `color_of`; los escombros,
## `loose_material` (el dibujo se mueve con el trozo); la vista previa del creador, `ghost`.

const SHADER: Shader = preload("res://game/world/house_surface.gdshader")
const FOLDER: String = "res://assets/buildings/surfaces/"
const META: StringName = &"house_surface"
const INNER: String = "limewash"
## Metros que cubre cada textura (los de build_house_surfaces.py), color de lo que asoma (ladrillo bajo el
## revoque, junta, madera, óxido, musgo) y si es metal.
const SURFACES: Dictionary = {
	"plaster": {"tile": 3.0, "under": Color(0.5, 0.3, 0.22)},
	"limewash": {"tile": 3.0, "under": Color(0.6, 0.55, 0.45)},
	"brick": {"tile": 2.0, "under": Color(0.58, 0.56, 0.52), "regular": true, "faded": 0.12},
	"boards": {"tile": 2.0, "under": Color(0.44, 0.39, 0.33)},
	"planks": {"tile": 2.0, "under": Color(0.42, 0.38, 0.33)},
	"floor": {"tile": 2.0, "under": Color(0.4, 0.31, 0.22)},
	"slate": {"tile": 2.1, "under": Color(0.3, 0.34, 0.2)},
	"metal": {"tile": 2.2, "under": Color(0.33, 0.2, 0.13), "metal": 0.08, "faded": 0.34},
	"thatch": {"tile": 2.0, "under": Color(0.3, 0.33, 0.18), "faded": 0.45},
	"render": {"tile": 2.0, "under": Color(0.33, 0.3, 0.24)},
}

static var _textures: Dictionary = {}
static var _loose: Dictionary = {}
static var _two_sided_shader: Shader
var _materials: Dictionary = {}
var _to_house: Transform3D
var _ground_y: float
var _inside: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO]
var _inner_color: Color


## `to_house`: del mundo al marco de la casa. `inner_color`: el enlucido de dentro.
func _init(layout: HouseGenerator.HouseLayout, to_house: Transform3D, inner_color: Color) -> void:
	_to_house = to_house
	_inner_color = inner_color
	# En la bodega el terreno queda una planta por encima de su suelo.
	_ground_y = -layout.floor_raise if layout.cellar == null else HouseGenerator.FLOOR_HEIGHT
	# La veranda queda fuera: su lado de la pared de la casa sigue siendo fachada.
	var areas: Array[Rect2] = [layout.main_rect, layout.wing_rect]
	for k in areas.size():
		if areas[k].size != Vector2.ZERO:
			_inside[k] = Vector4(areas[k].position.x, areas[k].position.y, areas[k].end.x, areas[k].end.y)


static func has_surface(surface: String) -> bool:
	return SURFACES.has(surface)


## Material de `surface` con el color de la casa. `grime`: suciedad junto al suelo. `plastered`: el lado de dentro
## de las paredes va enlucido.
func material(surface: String, color: Color, grime: float = 0.0, plastered: bool = false) -> ShaderMaterial:
	var key := "%s|%s|%.2f|%s" % [surface, color.to_html(), grime, plastered]
	if _materials.has(key):
		return _materials[key]
	var spec: Dictionary = SURFACES[surface]
	var result := ShaderMaterial.new()
	result.shader = SHADER
	result.set_shader_parameter(&"detail_map", texture_of(surface, "detail"))
	result.set_shader_parameter(&"normal_map", texture_of(surface, "normal"))
	result.set_shader_parameter(&"inner_detail", texture_of(INNER, "detail"))
	result.set_shader_parameter(&"inner_normal", texture_of(INNER, "normal"))
	result.set_shader_parameter(&"color", color)
	result.set_shader_parameter(&"under", spec["under"])
	result.set_shader_parameter(&"inner", _inner_color)
	result.set_shader_parameter(&"tile", spec["tile"])
	result.set_shader_parameter(&"inner_tile", SURFACES[INNER]["tile"])
	result.set_shader_parameter(&"metal", spec.get("metal", 0.0))
	result.set_shader_parameter(&"faded", spec.get("faded", 0.22))
	result.set_shader_parameter(&"regular", spec.get("regular", false))
	result.set_shader_parameter(&"grime", grime)
	result.set_shader_parameter(&"ground_y", _ground_y)
	result.set_shader_parameter(&"to_house", Projection(_to_house))
	result.set_shader_parameter(&"inside_a", _inside[0] if plastered else Vector4.ZERO)
	result.set_shader_parameter(&"inside_b", _inside[1] if plastered else Vector4.ZERO)
	result.set_meta(META, surface)
	_materials[key] = result
	return result


## La misma superficie dibujada por las dos caras (tejado con agujeros).
func two_sided(source: ShaderMaterial) -> ShaderMaterial:
	var key := "two_sided|%d" % source.get_instance_id()
	if not _materials.has(key):
		if _two_sided_shader == null:
			_two_sided_shader = Shader.new()
			_two_sided_shader.code = SHADER.code.replace("shader_type spatial;", "shader_type spatial;\nrender_mode cull_disabled;") \
				.replace("(frame * bent));", "(frame * bent)) * (FRONT_FACING ? 1.0 : -1.0);")
		var copy := source.duplicate() as ShaderMaterial
		copy.shader = _two_sided_shader
		for parameter: Dictionary in SHADER.get_shader_uniform_list():
			copy.set_shader_parameter(parameter["name"], source.get_shader_parameter(parameter["name"]))
		copy.set_meta(META, source.get_meta(META))
		_materials[key] = copy
	return _materials[key]


static func texture_of(surface: String, kind: String) -> Texture2D:
	var path := "%s%s_%s.png" % [FOLDER, surface, kind]
	if not _textures.has(path):
		_textures[path] = load(path)
	return _textures[path]


## ¿Es un material de superficie que se puede fundir con otros de la misma casa (no depende del nodo)?
static func is_fixed(material_value: Material) -> bool:
	return material_value.has_meta(META) and (material_value as ShaderMaterial).get_shader_parameter(&"loose") != true


## JUG-307: el color de una superficie ya comido por el sol, como lo dibuja el sombreador (para los cascotes).
static func aged(surface: String, color: Color) -> Color:
	if not SURFACES.has(surface):
		return Color(color, 1.0)
	var fade: float = (SURFACES[surface] as Dictionary).get("faded", 0.22)
	var c := color.srgb_to_linear()
	var gray := (c.r * 0.3 + c.g * 0.59 + c.b * 0.11) * 0.92 + 0.02
	return Color(lerpf(c.r, gray, fade), lerpf(c.g, gray, fade), lerpf(c.b, gray, fade)).linear_to_srgb()


## Superficie de un material de la casa ("" si es otra cosa).
static func surface_of(material_value: Material) -> String:
	return str(material_value.get_meta(META)) if material_value != null and material_value.has_meta(META) else ""


## Color de un material de la casa, sea liso o de superficie (`fallback` si es otra cosa).
static func color_of(material_value: Material, fallback: Color) -> Color:
	if material_value is StandardMaterial3D:
		return (material_value as StandardMaterial3D).albedo_color
	if material_value != null and material_value.has_meta(META):
		return (material_value as ShaderMaterial).get_shader_parameter(&"color")
	return fallback


## El mismo aspecto para un trozo suelto (el dibujo va con el trozo). Lo que no es de superficie, tal cual.
static func loose_material(source: Material) -> Material:
	if source == null or not source.has_meta(META):
		return source
	var surface: String = source.get_meta(META)
	var color := color_of(source, Color.WHITE)
	var key := "%s|%s" % [surface, color.to_html()]
	if not _loose.has(key):
		var copy := source.duplicate() as ShaderMaterial
		copy.set_shader_parameter(&"loose", true)
		copy.set_meta(META, surface)
		_loose[key] = copy
	return _loose[key]


## Deja `mesh` transparente (vista previa del creador), con el color de cada superficie.
static func ghost(mesh: MeshInstance3D, alpha: float) -> void:
	if mesh.mesh == null:
		return
	for s in mesh.mesh.get_surface_count():
		var source := mesh.get_active_material(s)
		var copy := (source as StandardMaterial3D).duplicate() as StandardMaterial3D if source is StandardMaterial3D else StandardMaterial3D.new()
		copy.albedo_color = Color(color_of(source, Color(0.7, 0.7, 0.7)), alpha)
		copy.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if mesh.material_override != null:
			mesh.material_override = copy
			return
		mesh.set_surface_override_material(s, copy)
