class_name HouseDressing
extends RefCounted

## JUG-102 (D292): lo que se dibuja de una casa dañada o en ruinas además de sus paredes, huecos y
## muebles (HouseBuilder), y los vidrios de las ventanas. Casi todo es solo dibujo (sin colisión,
## no cambia la navegación, la visión ni la cobertura); lo único con colisión es la chimenea que
## queda en pie en una ruina (sobre el horno, que ya era un obstáculo).
## - Ventanas (todas las casas de fachada): vidrio en las intactas; en las «broken», esquirlas en las
##   esquinas del marco; las «empty» no tienen marco ni vidrio (HouseBuilder no lo dibuja).
## - Tejado con agujeros (`perforated_roof`): los faldones y el techo de debajo se dibujan por
##   celdas y faltan las del agujero (borde irregular), con un anillo chamuscado, cabios y listones
##   rotos que cruzan el hueco y tejas caídas en el suelo de debajo.
## - Huecos de metralla y brechas: revoque saltado (ladrillo a la vista) alrededor, por las dos caras.
## - Puertas arrancadas tiradas en el suelo (`fallen_doors`).
## - Ruina: remate de ladrillo roto en lo alto de las paredes que quedan (escalones), vigas
##   quemadas y chapas caídas, ceniza en el suelo, montones de cascotes irregulares sobre los
##   escombros (cuya caja sigue siendo la cobertura), ladrillos sueltos y la chimenea en pie.
## Siempre igual para la misma casa (semilla de la casa).

const GLASS_COLOR: Color = Color(0.62, 0.74, 0.78, 0.32)
const BRICK_COLOR: Color = Color(0.55, 0.29, 0.21)
const CHARRED_COLOR: Color = Color(0.13, 0.11, 0.1)
const ASH_COLOR: Color = Color(0.2, 0.19, 0.18, 0.85)
const SCORCH_COLOR: Color = Color(0.1, 0.09, 0.08)
## Celdas de un faldón con agujeros (a lo largo del alero y hacia la cumbrera).
const ROOF_CELLS: Vector2i = Vector2i(30, 12)
## Ladrillo suelto (m).
const LOOSE_BRICK: Vector3 = Vector3(0.25, 0.065, 0.12)

var builder: HouseBuilder
var layout: HouseGenerator.HouseLayout
var building: Building
var _rng := RandomNumberGenerator.new()
## Por planta, el cuerpo (sin forma) que agrupa lo dibujado (se oculta con su planta).
var _holders: Dictionary = {}
## Ladrillos sueltos por planta: [transformadas, colores].
var _bricks: Dictionary = {}


func _init(house_builder: HouseBuilder) -> void:
	builder = house_builder
	layout = house_builder.layout
	building = house_builder.building
	_rng.seed = layout.house_seed * 104729 + 17


## Todo lo de los daños (llamar después de construir paredes, muebles y techo).
func dress() -> void:
	if layout.damage.is_empty():
		return
	_chipped_plaster()
	_fallen_doors()
	if layout.damage == HouseDamage.RUINED:
		_ruin_tops()
		_fallen_timber()
		_ash()
		_chimney_stack()
	_rubble_heaps()
	_flush_bricks()


# --- Vidrios ---------------------------------------------------------------------------------

static var _glass_material: StandardMaterial3D

## Vidrio de una ventana (marco de la casa: `face` es el centro del hueco al nivel del suelo, `basis`
## la de la ventana): entero si está intacta; esquirlas en las esquinas si está rota.
static func glass(holder: Node3D, window: HouseGenerator.WindowSpec, basis: Basis, broken: bool) -> void:
	# JUG-189: un solo material de vidrio para todas las casas (no se modifica): una superficie en el
	# sustituto lejano y los vidrios iguales se dibujan juntos.
	if _glass_material == null:
		_glass_material = StandardMaterial3D.new()
		_glass_material.albedo_color = GLASS_COLOR
		_glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass_material.roughness = 0.05
		_glass_material.metallic = 0.4
		_glass_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var material := _glass_material
	var side := basis.x
	var out := basis.z
	var width := window.width - 0.04
	var height := window.top - window.sill - 0.04
	var bottom_left := window.center + Vector3.UP * (window.sill + 0.02) - side * width * 0.5 + out * 0.02
	var polygons: Array = []
	if not broken:
		polygons.append([bottom_left, bottom_left + side * width, bottom_left + side * width + Vector3.UP * height,
			bottom_left + Vector3.UP * height])
	else:
		var rng := RandomNumberGenerator.new()
		rng.seed = window.window_id.hash()
		for corner in 4:
			if rng.randf() < 0.3:
				continue
			var right := corner % 2 == 1
			var up := corner >= 2
			var origin := bottom_left + (side * width if right else Vector3.ZERO) + (Vector3.UP * height if up else Vector3.ZERO)
			var along := side * (-1.0 if right else 1.0) * width * rng.randf_range(0.2, 0.55)
			var vertical := Vector3.UP * (-1.0 if up else 1.0) * height * rng.randf_range(0.15, 0.5)
			polygons.append([origin, origin + along, origin + vertical])
	if polygons.is_empty():
		return
	var mesh := _mesh_of(polygons, window.center - out)
	mesh.name = "Glass_%s" % window.window_id
	mesh.material_override = material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(mesh)


# --- Tejado con agujeros ---------------------------------------------------------------------

## Faldones `quads` ([alero a, alero b, cumbrera b, cumbrera a]) y techo `soffit` con los agujeros
## de `layout.roof_holes`: mallas del tejado sin las celdas del hueco, el anillo chamuscado, el
## techo agujereado debajo y los cabios rotos. Devuelve false si la casa no tiene agujeros.
func perforated_roof(body: StaticBody3D, quads: Array, soffit: Array, center: Vector3, roof_color: Color,
		soffit_color: Color, roof_material: Material = null) -> bool:
	if layout.roof_holes.is_empty():
		return false
	var holes: Array = []
	for hole in layout.roof_holes:
		var quad: Array = quads[int(hole.x) % quads.size()]
		var eave := ((quad[1] as Vector3) - (quad[0] as Vector3)).length()
		holes.append({"center": HouseBuilder._bilerp(quad, hole.y, hole.z), "radius": hole.w * eave, "quad": quad, "u": hole.y,
			"v": hole.z})
	var solid: Array = []
	var scorched: Array = []
	for k in quads.size():
		_perforate(quads[k], holes, 1.0, k, solid, scorched)
	var ceiling_solid: Array = []
	var ceiling_scorched: Array = []
	_perforate(soffit, holes, 0.8, 7, ceiling_solid, ceiling_scorched)
	# JUG-306: el mismo material que el tejado entero.
	var slopes_material: Material
	if builder.surfaces != null and roof_material is ShaderMaterial:
		slopes_material = builder.surfaces.two_sided(roof_material as ShaderMaterial)
	else:
		var plain := HouseBuilder._color_material(roof_color)
		plain.cull_mode = BaseMaterial3D.CULL_DISABLED
		slopes_material = plain
	HouseBuilder._mesh(body, "RoofSlopes", HouseBuilder._faces(solid, center), slopes_material)
	var scorch := HouseBuilder._color_material(SCORCH_COLOR)
	scorch.cull_mode = BaseMaterial3D.CULL_DISABLED
	if not scorched.is_empty():
		HouseBuilder._mesh(body, "RoofScorch", HouseBuilder._faces(scorched, center), scorch)
	var ceiling_material := HouseBuilder._color_material(soffit_color)
	ceiling_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	HouseBuilder._mesh(body, "RoofSoffit", HouseBuilder._faces(ceiling_solid, center), ceiling_material)
	if not ceiling_scorched.is_empty():
		HouseBuilder._mesh(body, "CeilingScorch", HouseBuilder._faces(ceiling_scorched, center), scorch)
	var serial := 0
	for hole: Dictionary in holes:
		_broken_timbers(body, hole, serial)
		_fallen_tiles(hole, roof_color, serial)
		serial += 1
	return true


## Celdas de `quad` fuera de los agujeros (borde irregular), y las del anillo chamuscado aparte.
func _perforate(quad: Array, holes: Array, scale: float, salt: int, solid: Array, scorched: Array) -> void:
	for i in ROOF_CELLS.x:
		for j in ROOF_CELLS.y:
			var u0 := float(i) / ROOF_CELLS.x
			var u1 := float(i + 1) / ROOF_CELLS.x
			var v0 := float(j) / ROOF_CELLS.y
			var v1 := float(j + 1) / ROOF_CELLS.y
			var cell := [HouseBuilder._bilerp(quad, u0, v0), HouseBuilder._bilerp(quad, u1, v0), HouseBuilder._bilerp(quad, u1, v1),
				HouseBuilder._bilerp(quad, u0, v1)]
			var middle := HouseBuilder._bilerp(quad, (u0 + u1) * 0.5, (v0 + v1) * 0.5)
			var jag := 0.7 + 0.6 * _noise(i, j, salt)
			var state := 0
			for hole: Dictionary in holes:
				var hole_center: Vector3 = hole["center"]
				var distance := Vector2(middle.x - hole_center.x, middle.z - hole_center.z).length()
				var radius: float = hole["radius"] * scale
				if distance < radius * jag:
					state = 2
				elif distance < radius * (1.25 + 0.35 * _noise(j, i, salt + 3)) and state == 0:
					state = 1
			if state == 0:
				solid.append(cell)
			elif state == 1:
				scorched.append(cell)


func _noise(a: int, b: int, salt: int) -> float:
	var h := hash(Vector3i(a, b, salt * 131 + layout.house_seed))
	return float(absi(h) % 1000) / 999.0


## Cabios (a lo largo del faldón) y listones (a lo largo del alero) que cruzan el hueco: uno roto y
## colgando.
func _broken_timbers(body: StaticBody3D, hole: Dictionary, serial: int) -> void:
	var quad: Array = hole["quad"]
	var u: float = hole["u"]
	var v: float = hole["v"]
	var radius: float = hole["radius"]
	var at := HouseBuilder._bilerp(quad, u, v)
	var up_slope := (HouseBuilder._bilerp(quad, u, minf(v + 0.1, 1.0)) - HouseBuilder._bilerp(quad, u, maxf(v - 0.1, 0.0))).normalized()
	var eave := ((quad[1] as Vector3) - (quad[0] as Vector3)).normalized()
	var normal := up_slope.cross(eave).normalized()
	if normal.y < 0.0:
		normal = -normal
	var wood := SharedMeshes.color_material(CHARRED_COLOR.lerp(HouseBuilder.SOFFIT_COLOR, 0.5))
	var timbers: Array = []
	# Cabios: dos cruzan el hueco; el segundo, partido, cuelga hacia dentro.
	for k in 2:
		var offset := eave * radius * (-0.45 if k == 0 else 0.35)
		var length := radius * (2.4 if k == 0 else 1.1)
		var start := at + offset - normal * 0.1 + (up_slope * radius * 1.2 if k == 1 else -up_slope * length * 0.5)
		var direction := up_slope if k == 0 else (-up_slope).rotated(eave, deg_to_rad(28.0)).normalized()
		timbers.append([start + direction * length * 0.5, direction, length, Vector2(0.08, 0.14)])
	# Listones rotos: trozos a lo largo del alero, a los lados del hueco.
	for k in 3:
		var along := -radius * 0.9 + radius * 0.5 * k + _rng.randf_range(-0.1, 0.1)
		var length := radius * _rng.randf_range(0.5, 1.0)
		var middle := at + up_slope * along - normal * 0.04 + eave * (_rng.randf_range(-0.6, 0.6) * radius)
		timbers.append([middle, eave, length, Vector2(0.05, 0.03)])
	var index := 0
	for timber: Array in timbers:
		var direction: Vector3 = timber[1]
		var section: Vector2 = timber[3]
		var side := direction.cross(normal).normalized()
		var mesh := MeshInstance3D.new()
		mesh.name = "RoofTimber%d_%d" % [serial, index]
		index += 1
		mesh.mesh = SharedMeshes.box(Vector3(section.x, section.y, float(timber[2])))
		mesh.basis = Basis(side, direction.cross(side).normalized(), direction)
		mesh.position = timber[0]
		mesh.material_override = wood
		body.add_child(mesh)


## Tejas y tablas caídas en el suelo bajo el agujero (la última planta).
func _fallen_tiles(hole: Dictionary, roof_color: Color, serial: int) -> void:
	var center: Vector3 = hole["center"]
	var radius: float = hole["radius"]
	var level := layout.floors - 1
	var floor_y := level * HouseGenerator.FLOOR_HEIGHT + 0.02
	var footprint := builder._footprint(level).grow(-HouseGenerator.WALL_THICKNESS)
	for k in _rng.randi_range(6, 11):
		var point := Vector3(center.x + _rng.randf_range(-radius, radius), floor_y, center.z + _rng.randf_range(-radius, radius))
		if not footprint.has_point(Vector2(point.x, point.z)):
			continue
		var size := Vector3(_rng.randf_range(0.2, 0.45), 0.03, _rng.randf_range(0.15, 0.3))
		var color := roof_color.darkened(_rng.randf_range(0.0, 0.35)) if k % 3 != 0 else CHARRED_COLOR
		_piece(level, "Tile%d_%d" % [serial, k], point + Vector3.UP * size.y * 0.5, size,
			Vector3(_rng.randf_range(-0.15, 0.15), _rng.randf() * TAU, _rng.randf_range(-0.15, 0.15)), color)


# --- Paredes ---------------------------------------------------------------------------------

## Revoque saltado alrededor de los impactos y las brechas, por fuera y por dentro.
func _chipped_plaster() -> void:
	var marks: Array = []
	for window in layout.windows:
		if window.window_id.begins_with("breach"):
			marks.append([window.window_id, window.center, window.normal, window.width, window.sill, window.top])
	for portal in layout.portals:
		if portal.breach:
			marks.append([portal.portal_id, portal.center, portal.normal, HouseDamage.BREACH_WIDTH.x, 0.0,
				HouseGenerator.DOOR_HEIGHT])
	for mark: Array in marks:
		var rng := RandomNumberGenerator.new()
		rng.seed = String(mark[0]).hash() + layout.house_seed
		var center: Vector3 = mark[1]
		var out := Vector3((mark[2] as Vector3).x, 0, (mark[2] as Vector3).z).normalized()
		var side := Vector3(-out.z, 0, out.x)
		var width: float = mark[3]
		var sill: float = mark[4]
		var top: float = mark[5]
		var level := roundi(center.y / HouseGenerator.FLOOR_HEIGHT)
		var wall_top := layout.wall_height(level)
		for face: float in [1.0, -1.0]:
			for k in rng.randi_range(3, 6):
				var angle := rng.randf() * TAU
				var reach := Vector2(width * 0.5 + rng.randf_range(0.0, 0.25), (top - sill) * 0.5 + rng.randf_range(0.0, 0.2))
				var spot := Vector2(cos(angle) * reach.x, (sill + top) * 0.5 + sin(angle) * reach.y)
				var size := Vector2(rng.randf_range(0.15, 0.5), rng.randf_range(0.12, 0.4))
				var low := maxf(spot.y - size.y * 0.5, 0.02)
				var high := minf(spot.y + size.y * 0.5, wall_top - 0.02)
				if high - low < 0.05:
					continue
				var position := center + side * spot.x + Vector3.UP * (low + high) * 0.5 \
					+ out * face * (HouseGenerator.WALL_THICKNESS * 0.5 + 0.006)
				var color := BRICK_COLOR.darkened(rng.randf_range(0.0, 0.25))
				_flat(level, "Chip_%s_%d_%d" % [mark[0], int(face), k], position, Basis(side, Vector3.UP, out),
					Vector3(size.x, high - low, 0.008), color)


## Puertas arrancadas tiradas en el suelo, dentro, junto a su hueco.
func _fallen_doors() -> void:
	for portal in layout.portals:
		if not layout.fallen_doors.has(portal.portal_id):
			continue
		var out := Vector3(portal.normal.x, 0, portal.normal.z).normalized()
		var side := Vector3(-out.z, 0, out.x)
		var rng := RandomNumberGenerator.new()
		rng.seed = portal.portal_id.hash()
		var level := roundi(portal.center.y / HouseGenerator.FLOOR_HEIGHT)
		var lying := portal.center - out * (HouseGenerator.DOOR_HEIGHT * 0.5 + 0.2) + side * rng.randf_range(-0.4, 0.4)
		lying.y = portal.center.y + 0.04 + 0.03
		var footprint := builder._footprint(level).grow(-0.3)
		if not footprint.has_point(Vector2(lying.x, lying.z)):
			continue
		var yaw := atan2(out.x, out.z) + rng.randf_range(-0.35, 0.35)
		_piece(level, "FallenDoor_%s" % portal.portal_id, lying, Vector3(HouseGenerator.DOOR_WIDTH * 0.9, 0.05,
			HouseGenerator.DOOR_HEIGHT * 0.95), Vector3(rng.randf_range(-0.05, 0.05), yaw, 0.0), HouseBuilder.DOOR_COLOR.darkened(0.15))


# --- Ruinas ----------------------------------------------------------------------------------

## Remate de ladrillo roto en lo alto de cada tramo de las paredes que quedaron al aire.
func _ruin_tops() -> void:
	var top := layout.floors - 1
	for wall in layout.walls:
		var exposed := wall.level == top or (wall.level == 0 and wall.height < layout.wall_height(0) - 0.1)
		if not exposed:
			continue
		# Tramos: [desde, hasta, alto de arriba].
		var spans: Array = []
		var start := wall.from
		for hole in wall.holes:
			var half := hole.width * 0.5
			spans.append([start, hole.at - half, wall.height])
			if hole.top >= wall.height - 0.001:
				if hole.bottom > 0.05:
					spans.append([hole.at - half, hole.at + half, hole.bottom])
			else:
				spans.append([hole.at - half, hole.at + half, wall.height])
			start = hole.at + half
		spans.append([start, wall.to, wall.height])
		var index := 0
		for span: Array in spans:
			var from: float = span[0]
			var to: float = span[1]
			if to - from < 0.05:
				continue
			var height := _rng.randf_range(0.05, 0.12)
			var along := (from + to) * 0.5
			var y := wall.level * HouseGenerator.FLOOR_HEIGHT + float(span[2]) - height * 0.5 + 0.01
			var position := Vector3(along, y, wall.line) if wall.along_x else Vector3(wall.line, y, along)
			var size := Vector3(to - from, height, HouseGenerator.WALL_THICKNESS + 0.012)
			var basis := Basis.IDENTITY if wall.along_x else Basis(Vector3.UP, PI * 0.5)
			_flat(wall.level, "RuinTop_%s%d_%d" % [wall.key, wall.level, index], position, basis, size,
				BRICK_COLOR.darkened(_rng.randf_range(0.0, 0.3)))
			index += 1
			# Ladrillos sueltos al pie de la pared.
			for k in _rng.randi_range(0, 2):
				var at := _rng.randf_range(from, to)
				var off := _rng.randf_range(0.25, 0.7) * (1.0 if _rng.randf() < 0.5 else -1.0)
				var foot := Vector3(at, wall.level * HouseGenerator.FLOOR_HEIGHT, wall.line + off) if wall.along_x \
					else Vector3(wall.line + off, wall.level * HouseGenerator.FLOOR_HEIGHT, at)
				_loose_brick(foot)


## Vigas quemadas y chapas del tejado caídas en las habitaciones de la última planta.
func _fallen_timber() -> void:
	var top := layout.floors - 1
	for room in layout.rooms:
		if room.level != top:
			continue
		var rect := room.rect.grow(-0.4)
		if rect.size.x < 0.8 or rect.size.y < 0.8:
			continue
		var floor_y := top * HouseGenerator.FLOOR_HEIGHT
		for k in _rng.randi_range(1, 3):
			var length := minf(_rng.randf_range(2.0, 4.0), rect.size.length() * 0.9)
			var yaw := _rng.randf() * PI
			var direction := Vector3(cos(yaw), 0, sin(yaw))
			var middle := Vector3(_rng.randf_range(rect.position.x, rect.end.x), 0, _rng.randf_range(rect.position.y, rect.end.y))
			var a := middle - direction * length * 0.5
			var b := middle + direction * length * 0.5
			a = Vector3(clampf(a.x, rect.position.x, rect.end.x), 0, clampf(a.z, rect.position.y, rect.end.y))
			b = Vector3(clampf(b.x, rect.position.x, rect.end.x), 0, clampf(b.z, rect.position.y, rect.end.y))
			if a.distance_to(b) < 0.8:
				continue
			# Una punta un poco levantada (sobre los cascotes).
			var lift := _rng.randf_range(0.0, 0.35)
			var from := Vector3(a.x, floor_y + 0.08, a.z)
			var to := Vector3(b.x, floor_y + 0.08 + lift, b.z)
			_beam(top, "Beam_%s_%d" % [room.room_id, k], from, to, Vector2(0.12, 0.16), CHARRED_COLOR)
		if _rng.randf() < 0.6:
			var spot := Vector3(_rng.randf_range(rect.position.x, rect.end.x), floor_y + 0.04, _rng.randf_range(rect.position.y, rect.end.y))
			var color := layout.roof_color.darkened(0.35) if layout.roof_color != Color() else Color(0.35, 0.36, 0.38)
			_piece(top, "Sheet_%s" % room.room_id, spot, Vector3(_rng.randf_range(0.9, 1.6), 0.02, _rng.randf_range(0.6, 1.0)),
				Vector3(_rng.randf_range(-0.12, 0.12), _rng.randf() * TAU, _rng.randf_range(-0.12, 0.12)), color)


## Ceniza en el suelo de las habitaciones.
func _ash() -> void:
	var material := HouseBuilder._color_material(ASH_COLOR)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for room in layout.rooms:
		var rect := room.rect.grow(-0.3)
		if rect.size.x < 0.6 or rect.size.y < 0.6:
			continue
		for k in _rng.randi_range(1, 3):
			var size := Vector2(minf(_rng.randf_range(0.8, 2.2), rect.size.x), minf(_rng.randf_range(0.8, 2.2), rect.size.y))
			var spot := Vector3(_rng.randf_range(rect.position.x + size.x * 0.5, rect.end.x - size.x * 0.5),
				room.level * HouseGenerator.FLOOR_HEIGHT + 0.012, _rng.randf_range(rect.position.y + size.y * 0.5, rect.end.y - size.y * 0.5))
			var mesh := MeshInstance3D.new()
			mesh.name = "Ash_%s_%d" % [room.room_id, k]
			var plane := PlaneMesh.new()
			plane.size = size
			mesh.mesh = plane
			mesh.position = spot
			mesh.rotation.y = _rng.randf_range(-0.3, 0.3)
			mesh.material_override = material
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_holder(room.level).add_child(mesh)


## La chimenea queda en pie sobre el horno, más alta que las paredes rotas (colisión: está encima
## del horno, que ya era un obstáculo).
func _chimney_stack() -> void:
	for furniture in layout.furniture:
		if furniture.furniture_id != "Stove":
			continue
		var top := layout.top_height() + _rng.randf_range(0.3, 0.9)
		var base := Vector3(furniture.center.x, furniture.size.y, furniture.center.z)
		var size := Vector3(HouseBuilder.CHIMNEY_SIZE.x, top - furniture.size.y, HouseBuilder.CHIMNEY_SIZE.y)
		if size.y < 0.5:
			return
		for stair in layout.stairs:
			if Rect2(base.x - size.x, base.z - size.z, size.x * 2, size.z * 2).intersects(stair.hole().grow(0.3)):
				return
		builder._house_box("RuinChimney", 0, base, size, SharedMeshes.color_material(HouseBuilder.CHIMNEY_COLOR.darkened(0.25)), false)
		return


## Montones irregulares de cascotes sobre los escombros (dentro y fuera), sin tocar su caja, que
## es la cobertura.
func _rubble_heaps() -> void:
	var ruined := layout.damage == HouseDamage.RUINED
	var base_color := layout.wall_color.lerp(HouseBuilder.RUBBLE_COLOR, 0.6).darkened(0.1)
	for furniture in layout.furniture:
		var id := furniture.furniture_id
		if not id.begins_with("Rubble") and not id.begins_with("Debris"):
			continue
		var outside := id.begins_with("Debris")
		var top := -layout.floor_raise + furniture.size.y if outside else furniture.level * HouseGenerator.FLOOR_HEIGHT + furniture.size.y
		var ground := -layout.floor_raise if outside else furniture.level * HouseGenerator.FLOOR_HEIGHT
		var level := furniture.level
		var half := Vector2(furniture.size.x, furniture.size.z) * 0.5
		for k in (_rng.randi_range(6, 10) if ruined else _rng.randi_range(3, 5)):
			var size := Vector3(_rng.randf_range(0.2, 0.55), _rng.randf_range(0.12, 0.3), _rng.randf_range(0.2, 0.5))
			var on_top := _rng.randf() < 0.55
			var spot := Vector3(furniture.center.x + _rng.randf_range(-half.x, half.x) * (0.8 if on_top else 1.25),
				(top if on_top else ground) + size.y * 0.35,
				furniture.center.z + _rng.randf_range(-half.y, half.y) * (0.8 if on_top else 1.25))
			var color := base_color.darkened(_rng.randf_range(-0.1, 0.25)) if k % 3 != 0 else BRICK_COLOR.darkened(_rng.randf_range(0.0, 0.3))
			_piece(level, "Heap_%s_%d" % [id, k], spot, size,
				Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf() * TAU, _rng.randf_range(-0.4, 0.4)), color)
		for k in (_rng.randi_range(4, 8) if ruined else 2):
			_loose_brick(Vector3(furniture.center.x + _rng.randf_range(-1.0, 1.0) * (half.x + 0.6), ground,
				furniture.center.z + _rng.randf_range(-1.0, 1.0) * (half.y + 0.6)))


# --- Piezas ----------------------------------------------------------------------------------

func _loose_brick(foot: Vector3) -> void:
	var level := clampi(floori((foot.y + 0.5) / HouseGenerator.FLOOR_HEIGHT), 0, layout.floors - 1)
	if not _bricks.has(level):
		_bricks[level] = [[], []]
	var transforms: Array = _bricks[level][0]
	var colors: Array = _bricks[level][1]
	var basis := Basis.from_euler(Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf() * TAU, _rng.randf_range(-0.3, 0.3)))
	transforms.append(Transform3D(basis.scaled(Vector3.ONE * _rng.randf_range(0.8, 1.15)), foot + Vector3.UP * LOOSE_BRICK.y * 0.5))
	colors.append(BRICK_COLOR.darkened(_rng.randf_range(-0.1, 0.35)) if _rng.randf() < 0.75
		else layout.wall_color.darkened(_rng.randf_range(0.0, 0.3)))


## Los ladrillos sueltos de cada planta en una sola malla múltiple.
func _flush_bricks() -> void:
	for level: int in _bricks:
		_brick_mesh(level, _bricks[level][0], _bricks[level][1])


func _brick_mesh(level: int, transforms: Array, colors: Array) -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	var box := BoxMesh.new()
	box.size = LOOSE_BRICK
	multimesh.mesh = box
	multimesh.instance_count = transforms.size()
	for i in transforms.size():
		multimesh.set_instance_transform(i, transforms[i])
		multimesh.set_instance_color(i, colors[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = "LooseBricks"
	instance.multimesh = multimesh
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	instance.material_override = material
	_holder(level).add_child(instance)


## Caja girada (solo dibujo) de la planta `level`, centrada en `center` (marco de la casa).
func _piece(level: int, piece_name: String, center: Vector3, size: Vector3, euler: Vector3, color: Color) -> void:
	_flat(level, piece_name, center, Basis.from_euler(euler), size, color)


func _flat(level: int, piece_name: String, center: Vector3, basis: Basis, size: Vector3, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	mesh.name = piece_name
	mesh.mesh = SharedMeshes.box(size)
	mesh.basis = basis
	mesh.position = center
	mesh.material_override = _material(color)
	_holder(level).add_child(mesh)


## Viga (solo dibujo) de `from` a `to`.
func _beam(level: int, beam_name: String, from: Vector3, to: Vector3, section: Vector2, color: Color) -> void:
	var direction := (to - from).normalized()
	var side := direction.cross(Vector3.UP).normalized()
	if side.length_squared() < 0.01:
		side = Vector3.RIGHT
	_flat(level, beam_name, (from + to) * 0.5, Basis(side, direction.cross(side).normalized(), direction),
		Vector3(section.x, section.y, from.distance_to(to)), color)


var _materials: Dictionary = {}


func _material(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if not _materials.has(key):
		_materials[key] = SharedMeshes.color_material(color)
	return _materials[key]


## Grupo de lo dibujado en la planta `level`: un cuerpo sin forma, hijo de la casa, que se oculta con
## su planta.
func _holder(level: int) -> Node3D:
	if not _holders.has(level):
		var holder := StaticBody3D.new()
		holder.name = "Dressing%d" % level
		holder.collision_layer = 0
		holder.collision_mask = 0
		building.add_child(holder)
		building.add_level_body(level, holder)
		_holders[level] = holder
	return _holders[level]


## Malla de polígonos convexos (cara hacia fuera de `center`).
static func _mesh_of(polygons: Array, center: Vector3) -> MeshInstance3D:
	var faces := HouseBuilder._faces(polygons, center)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = faces["vertices"]
	arrays[Mesh.ARRAY_NORMAL] = faces["normals"]
	var array_mesh := ArrayMesh.new()
	array_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mesh := MeshInstance3D.new()
	mesh.mesh = array_mesh
	return mesh
