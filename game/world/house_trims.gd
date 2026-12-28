class_name HouseTrims
extends RefCounted

## JUG-306: carpintería y remates de una casa con las piezas de HouseKit: ventanas, molduras, contraventanas, puertas
## con su marco, techito de la entrada, tabla del alero, canalones, bajantes, cumbrera, chimenea y antena.
## Solo dibujo: sin colisión y sin cambiar la visión ni la cobertura.
## Todo va bajo el nodo «Trims» del edificio, un grupo por planta («Level0»…) y «Roof» para lo del tejado: se oculta con su
## planta (Building.add_view_decor) y DestructibleStructure lo hace caer cuando se rompe lo que lo sostiene.
## El modelo de ventana, moldura y remate sale de la semilla y del material de la casa, siempre igual.

## Tramo máximo de alero de una pieza (m): se rompe por partes.
const EDGE_STEP: float = 3.0
const METAL_COLOR: Color = Color(0.56, 0.58, 0.58)
const WOOD_COLOR: Color = Color(0.36, 0.29, 0.22)
const FRAME_WHITE: Color = Color(0.9, 0.9, 0.86)
const DARK_COLOR: Color = Color(0.05, 0.05, 0.05)
const CEMENT_COLOR: Color = Color(0.55, 0.54, 0.51)
const PIPE_WALL_GAP: float = 0.07

var _builder: HouseBuilder
var _layout: HouseGenerator.HouseLayout
var _building: Building
var _root: Node3D
var _groups: Dictionary = {}
var _materials: Dictionary = {}
var _window_piece: String
var _arch_piece: String
var _canopy: bool
var _antenna_side: float


func _init(builder: HouseBuilder) -> void:
	_builder = builder
	_layout = builder.layout
	_building = builder.building
	var rng := RandomNumberGenerator.new()
	rng.seed = _layout.house_seed * 7919 + 3
	var old := _layout.roof_pattern == "thatch" or _layout.wall_surface == "boards"
	_window_piece = "window_six" if old else ["window_two", "window_three", "window_two", "window_six"][rng.randi_range(0, 3)]
	if _layout.wall_surface == "brick":
		_arch_piece = "arch_brick" if rng.randf() < 0.7 else "arch_simple"
	else:
		_arch_piece = "arch_carved" if old or rng.randf() < 0.45 else "arch_simple"
	_canopy = rng.randf() < 0.65
	_antenna_side = 0.0 if old or _layout.style != "ua" or rng.randf() < 0.45 else (1.0 if rng.randf() < 0.5 else -1.0)
	var trim := _layout.trim_color
	# Marcos blancos si las molduras son de color, y al revés: es lo que da vida a la ventana.
	var frame := FRAME_WHITE if trim.get_luminance() < 0.6 or _arch_piece == "arch_brick" else trim
	_materials = {
		"trim": SharedMeshes.color_material(trim, 0.7),
		"accent": SharedMeshes.color_material(FRAME_WHITE if trim.get_luminance() < 0.6 else _layout.wall_color.darkened(0.25), 0.7),
		"frame": SharedMeshes.color_material(frame, 0.6),
		"shutter": SharedMeshes.color_material(trim.darkened(0.12), 0.7),
		"door": SharedMeshes.color_material(HouseBuilder.DOOR_COLOR, 0.65),
		"metal": SharedMeshes.color_material(METAL_COLOR, 0.5),
		"wood": SharedMeshes.color_material(WOOD_COLOR, 0.85),
		"white": SharedMeshes.color_material(FRAME_WHITE, 0.6),
		"dark": SharedMeshes.color_material(DARK_COLOR),
		"cement": SharedMeshes.color_material(CEMENT_COLOR),
		"roof": builder._roof_material(),
		"masonry": builder.surfaces.material("brick", trim if trim.get_luminance() > 0.5 else FRAME_WHITE),
		"brick": builder.surfaces.material("brick", HouseBuilder.CHIMNEY_COLOR),
	}


func build() -> void:
	_root = Node3D.new()
	_root.name = "Trims"
	_building.add_child(_root)
	for window in _layout.windows:
		if not window.window_id.begins_with("breach"):
			_window(window)
	for portal in _layout.portals:
		if portal.kind != Building.PortalKind.STAIRS and not portal.breach:
			_door(portal)
	if _layout.roof_kind in ["hip", "gable", "mono"]:
		_roof_edges()


## Nodo de la planta `level` (o del tejado con -1).
func _group(level: int) -> Node3D:
	if not _groups.has(level):
		var group := Node3D.new()
		group.name = "Roof" if level < 0 else "Level%d" % level
		_root.add_child(group)
		_groups[level] = group
		_building.add_view_decor(level, group)
	return _groups[level]


func _add(level: int, piece_name: String, transform: Transform3D, overrides: Dictionary = {}) -> MeshInstance3D:
	var materials := _materials
	if not overrides.is_empty():
		materials = _materials.duplicate()
		materials.merge(overrides, true)
	var node := HouseKit.piece(piece_name, transform, materials)
	_group(level).add_child(node, true)
	return node


# --- Ventanas y puertas ----------------------------------------------------------------------

func _window(window: HouseGenerator.WindowSpec) -> void:
	var out := Vector3(window.normal.x, 0, window.normal.z).normalized()
	var level := roundi(window.center.y / HouseGenerator.FLOOR_HEIGHT)
	var outside := Vector2(window.center.x, window.center.z) + Vector2(out.x, out.z) * 0.5
	if _builder._footprint(level).has_point(outside) and not _layout.terrace_rect.has_point(outside):
		return
	var side := Vector3.UP.cross(out)
	var basis := Basis(side, Vector3.UP, out)
	var center := window.center + Vector3.UP * (window.sill + window.top) * 0.5
	var at := Transform3D(basis, center)
	var veranda := window.window_id.begins_with("L0_veranda")
	var ruined := _layout.damage == HouseDamage.RUINED
	_add(level, "sill_metal", at)
	if not ruined and not veranda:
		# El frontón tallado no cabe bajo el borde grueso de la paja ni en una pared muy baja.
		var arch := "arch_simple" if _arch_piece == "arch_carved" and (_layout.roof_surface == "thatch" or _layout.wall_height(level) < 2.42) else _arch_piece
		_add(level, arch, at)
		if _layout.shutters and _shutters_fit(window, side, level):
			# Las hojas, abiertas contra la pared por fuera de la moldura.
			var edge := window.width * 0.5 + (0.26 if _arch_piece == "arch_brick" else 0.13)
			var face := out * (HouseGenerator.WALL_THICKNESS * 0.5 + 0.004)
			_add(level, "shutter", Transform3D(basis, center + side * edge + face))
			_add(level, "shutter", Transform3D(basis, center - side * (edge + 0.57) + face))
	var state: String = _layout.window_states.get(window.window_id, "")
	if ruined or state == "empty":
		return
	HouseDressing.glass(_group(level), window, basis, state == "broken")
	_add(level, "window_veranda" if veranda else _window_piece, at)


## ¿Caben las dos hojas abiertas sin pisar otra ventana ni pasar la esquina?
func _shutters_fit(window: HouseGenerator.WindowSpec, side: Vector3, level: int) -> bool:
	var reach := window.width * 0.5 + 0.86
	for direction: float in [-1.0, 1.0]:
		var end := window.center + side * direction * reach
		if not _builder._footprint(level).grow(0.13).has_point(Vector2(end.x, end.z)):
			return false
	for other in _layout.windows:
		if other != window and other.center.distance_to(window.center) < 2.0 * reach and other.normal.is_equal_approx(window.normal):
			return false
	for portal in _layout.portals:
		if portal.center.distance_to(window.center) < reach + HouseGenerator.DOOR_WIDTH * 0.5 + 0.12 and absf(portal.normal.dot(window.normal)) > 0.9:
			return false
	return true


func _door(portal: HouseGenerator.PortalSpec) -> void:
	var out := Vector3(portal.normal.x, 0, portal.normal.z).normalized()
	var level := roundi(portal.center.y / HouseGenerator.FLOOR_HEIGHT)
	var at := Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), portal.center)
	var outside := _builder._is_outside_door(portal)
	if not _layout.damage == HouseDamage.RUINED:
		_add(level, "door_casing", at, {} if outside else {"trim": _materials["white"]})
	if outside and _canopy and _layout.wall_height(level) >= 2.7 and _on_main_wall(portal.center) and _layout.terrace_rect.size == Vector2.ZERO:
		_add(level, "canopy", at)
	var leaf := _building.door_leaf(portal.portal_id)
	if leaf != null:
		var panels := HouseKit.piece("door_panels", Transform3D(Basis.IDENTITY, Vector3.DOWN * (HouseGenerator.DOOR_HEIGHT - 0.02) * 0.5), _materials)
		leaf.add_child(panels)


## ¿El punto está en una pared del cuerpo de la casa (no de la veranda)?
func _on_main_wall(point: Vector3) -> bool:
	var main := _layout.main_rect
	var on_x := absf(point.x - main.position.x) < 0.1 or absf(point.x - main.end.x) < 0.1
	var on_z := absf(point.z - main.position.y) < 0.1 or absf(point.z - main.end.y) < 0.1
	return (on_x or on_z) and main.grow(0.2).has_point(Vector2(point.x, point.z))


# --- Tejado ----------------------------------------------------------------------------------

func _roof_edges() -> void:
	var half_t := HouseGenerator.WALL_THICKNESS * 0.5
	var top := _layout.top_height()
	var main := _layout.main_rect.grow(half_t + _layout.roof_overhang)
	var x0 := main.position.x
	var x1 := main.end.x
	var z0 := main.position.y
	var z1 := main.end.y
	var thatch := _layout.roof_pattern == "thatch"
	var mono := _layout.roof_kind == "mono"
	if mono:
		z0 = _layout.main_rect.position.y - half_t
	var zc := z0 if mono else (z0 + z1) * 0.5
	var rise := (z1 - zc) * tan(deg_to_rad(_layout.roof_pitch_degrees))
	var hip := _layout.roof_kind == "hip"
	var inset := minf((z1 - z0) * 0.5, (x1 - x0) * 0.5) if hip else 0.0
	var r0 := Vector3(x0 + inset, top + rise, zc)
	var r1 := Vector3(x1 - inset, top + rise, zc)
	var a := Vector3(x0, top, z0)
	var b := Vector3(x1, top, z0)
	var c := Vector3(x1, top, z1)
	var d := Vector3(x0, top, z1)
	var wing := HouseBuilder.wing_roof_points(_layout)
	if not mono:
		if wing.is_empty():
			_eave(a, b, thatch)
		else:
			# El alero del frente se corta donde entra el ala.
			_eave(a, Vector3(wing["x0"], top, z0), thatch)
			_eave(Vector3(wing["x1"], top, z0), b, thatch)
	_eave(c, d, thatch)
	if hip:
		_eave(b, c, thatch)
		_eave(d, a, thatch)
		for pair: Array in [[a, r0], [d, r0], [b, r1], [c, r1]]:
			_ridge(pair[0], pair[1], thatch)
	else:
		_rake(d, r0, Vector3.LEFT)
		_rake(c, r1, Vector3.RIGHT)
		if not mono:
			_rake(a, r0, Vector3.LEFT)
			_rake(b, r1, Vector3.RIGHT)
	_ridge(r0, r1, thatch)
	if not wing.is_empty():
		var w0: Vector3 = wing["r0"]
		var join := z0
		_eave(Vector3(wing["x0"], top, join), wing["a0"], thatch)
		_eave(wing["a1"], Vector3(wing["x1"], top, join), thatch)
		_rake(wing["a0"], w0, Vector3.FORWARD)
		_rake(wing["a1"], w0, Vector3.FORWARD)
		_ridge(w0, wing["r1"], thatch)
	var quad := HouseBuilder.annex_roof_points(_layout)
	if not quad.is_empty():
		# El alero bajo de la veranda (la tabla la pone el grueso de su techo).
		_run("gutter", quad[0], quad[1], _outward(quad[0], quad[1], (quad[2] + quad[3]) * 0.5), {})
	if not thatch:
		_downpipes(top, z0, z1, mono)
	if _layout.chimney.is_finite():
		var y := top + rise + HouseBuilder.CHIMNEY_ABOVE_RIDGE + 0.25
		_add(-1, "chimney_cap", Transform3D(Basis.IDENTITY, Vector3(_layout.chimney.x, y, _layout.chimney.y)))
	if _antenna_side != 0.0 and not mono:
		var at := r0.lerp(r1, 0.2 if _antenna_side < 0.0 else 0.8)
		if not _layout.chimney.is_finite() or Vector2(at.x, at.z).distance_to(_layout.chimney) > 1.0:
			_add(-1, "antenna", Transform3D(Basis(Vector3.UP, _antenna_side * 0.7), at + Vector3.UP * 0.1))


## Tabla del alero y canalón entre dos esquinas del tejado; en el de paja, su borde grueso.
func _eave(from: Vector3, to: Vector3, thatch: bool) -> void:
	if from.distance_to(to) < 0.2:
		return
	var center := _layout.main_rect.get_center()
	var out := _outward(from, to, Vector3(center.x, from.y, center.y))
	if thatch:
		_run("eave_thatch", from, to, out, {})
		return
	_run("fascia", from, to, out, {"trim": _materials["wood"]} if _layout.wall_surface == "brick" else {})
	_run("gutter", from, to, out, {})


## Perpendicular a `from`→`to`, horizontal y alejándose de `inside`.
static func _outward(from: Vector3, to: Vector3, inside: Vector3) -> Vector3:
	var along := (to - from).normalized()
	var out := along.cross(Vector3.UP).normalized()
	return out if out.dot((from + to) * 0.5 - inside) > 0.0 else -out


## Pieza de 1 m repetida y estirada de `from` a `to`, con su z hacia `out`.
func _run(piece_name: String, from: Vector3, to: Vector3, out: Vector3, overrides: Dictionary) -> void:
	var length := from.distance_to(to)
	if length < 0.05:
		return
	var along := (to - from) / length
	var up := out.cross(along)
	if up.y < 0.0:
		along = -along
		up = -up
	var count := ceili(length / EDGE_STEP)
	var step := length / count
	for k in count:
		var center := from.lerp(to, (k + 0.5) / count)
		_add(-1, piece_name, Transform3D(Basis(along * step, up, out), center), overrides)


## Tabla inclinada del hastial.
func _rake(low: Vector3, high: Vector3, out: Vector3) -> void:
	_run("fascia", low, high, out, {"trim": _materials["wood"]} if _layout.wall_surface == "brick" else {})


## Cumbrera o lima: chapa (o caballete de paja) del color del tejado.
func _ridge(from: Vector3, to: Vector3, thatch: bool) -> void:
	var length := from.distance_to(to)
	if length < 0.2:
		return
	var along := (to - from) / length
	var side := along.cross(Vector3.UP).normalized()
	var cap := SharedMeshes.color_material(_layout.roof_color.darkened(0.12), 0.7)
	_run("ridge_thatch" if thatch else "ridge", from, to, side, {"metal": cap})


## Bajantes en dos esquinas del cuerpo que queden libres (sin veranda, ala ni terraza al lado).
func _downpipes(top: float, z0: float, z1: float, mono: bool) -> void:
	var main := _layout.main_rect.grow(HouseGenerator.WALL_THICKNESS * 0.5)
	var placed := 0
	for corner: Array in [[main.end.x - 0.14, 1], [main.position.x + 0.14, -1], [main.position.x + 0.14, 1], [main.end.x - 0.14, -1]]:
		var x: float = corner[0]
		var back: bool = corner[1] > 0
		if placed >= 2 or (mono and not back):
			continue
		var wall_z := main.end.y if back else main.position.y
		var out := 1.0 if back else -1.0
		var beside := Vector2(x, wall_z + out * 0.3)
		var free := true
		for area: Rect2 in [_layout.annex_rect, _layout.wing_rect, _layout.terrace_rect]:
			if area.size != Vector2.ZERO and area.grow(0.5).has_point(beside):
				free = false
		if not free:
			continue
		placed += 1
		var gutter := Vector3(x, top - 0.09, (z1 if back else z0) + out * 0.066)
		var wall := Vector3(x, top - 0.38, wall_z + out * PIPE_WALL_GAP)
		var foot := Vector3(x, -_layout.floor_raise + 0.22, wall.z)
		_pipe(-1, gutter, wall)
		_pipe(_layout.floors - 1, wall, foot)
		_pipe(0, foot, foot + Vector3(0, -0.12, out * 0.2))


func _pipe(level: int, from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	var along := (to - from) / length
	var side := along.cross(Vector3.RIGHT).normalized()
	_add(level, "pipe", Transform3D(Basis(along * (length + 0.04), side, along.cross(side)), (from + to) * 0.5))
