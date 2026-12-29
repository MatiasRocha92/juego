class_name TrenchShelter
extends Building

## JUG-320 (D634): refugio (blindaje) de una trinchera, como los de la guerra de Ucrania: un hueco que sale de la pared de la
## trinchera, con frente de troncos, puerta con cortina (ShelterCurtain), paredes forradas con tablas, techo de rollizos y una
## loma de tierra encima con sacos. Es un Building de una sola habitación: los soldados entran, se agrupan y lo despejan con
## las reglas de cualquier casa. Medidas, cupo y resistencia: ShelterKind (JUG-321; el precario lo arma TrenchDugout).
## - Todo sale del hueco (`stub`, una Trench techada) y del terreno: vale en cualquier trinchera, pendiente y dirección.
## - Marco: origen al pie de la puerta, z hacia adentro de la tierra, y hacia arriba.
## - Lo choca de verdad: frente, techo, loma (misma malla que se ve) y catre. Lo demás es dibujo.
## - La navegación no lee sus cuerpos (cuelga fuera de la región): el techo está a 1,94 m y las celdas del horneado, de 25 cm, no
##   dejarían pasar. Entra por el hueco, que es una trinchera, y `nav_root` lleva lo que tapa: jambas, loma y catre.
## - Lo arma TrenchShelters por etapas (`show_stage`) y es suyo el estado (progreso, resistencia, derrumbe).

## La puerta y el grueso del frente (m).
const DOOR: float = 1.2
const WALL: float = 0.14
## Lo que el frente entra en la tierra a cada lado (m).
const FLANK: float = 0.45
const BUNK_DEPTH: float = 0.6
const BUNK_HEIGHT: float = 0.42
const GRID: float = 0.3
const ROOM: String = "refugio"
const PORTAL: String = "cortina"
const WORLD_LAYER: int = 1
## Etapas de la obra: parte del trabajo con que aparece cada una.
const STAGE_FRONT: float = 0.02
const STAGE_ROOF: float = 0.4
const STAGE_EARTH: float = 0.72
const IRON: Color = Color(0.2, 0.17, 0.15)

var stub: Trench
var curtain: ShelterCurtain
## Techo por dentro (m sobre el pie de la puerta).
var ceiling: float = 1.94
## Hoyos de las explosiones en la loma: [x, z, radio, hondura] en el marco del refugio.
var dents: Array = []
## Bajo la región de navegación: los NavigationObstacle3D del refugio (null: no hay región).
var nav_root: Node3D
var kind: ShelterKind
## Del suelo de afuera al piso (m): lo cavado de la trinchera más lo que baja el tipo.
var deep: float = 0.0
var _map: MapData
var _stage: int = 0
var _mound: StaticBody3D
var _mound_view: MeshInstance3D
var _mound_dressing: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()


func setup(map: MapData, trench: Trench) -> void:
	_map = map
	stub = trench
	kind = ShelterKind.of(trench)
	deep = trench.depth + trench.sink
	building_id = "refugio-%s" % trench.trench_id
	name = "Shelter_%s" % trench.trench_id
	capacity = kind.capacity
	_rng.seed = hash([roundi(trench.points[0].x * 10.0), roundi(trench.points[0].z * 10.0)])
	var at := trench.point_at(trench.front)
	var out := trench.direction_at(trench.front)
	transform = Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out), Vector3(at.x, map.height_at(at) - deep, at.z))
	var top := -INF
	var low := INF
	for x: float in [-kind.half - FLANK, 0.0, kind.half + FLANK]:
		for z: float in [0.0, kind.length * 0.5, kind.length]:
			var y := ground(x, z)
			top = maxf(top, y)
			low = minf(low, y)
	ceiling = top + kind.roof_over
	add_room(ROOM, "refugio", AABB(Vector3(-kind.half, low - deep - 0.1, WALL * 0.5), Vector3(kind.half * 2.0, ceiling - low + deep + 0.1, kind.length)))
	add_portal(PORTAL, PortalKind.OPENING, Vector3(0, 0, WALL * 0.5), Vector3.BACK, DOOR, ceiling)
	rebuild_graph()
	# Parados a los dos lados, del fondo hacia la puerta: el que entra después no tiene que pasar entre los demás.
	var spots := PackedVector3Array()
	for spot in kind.spots:
		spots.append(Vector3(spot.x, ground(spot.x, WALL + spot.y) - deep, WALL + spot.y))
	room_spots[ROOM] = spots
	# Señalar la loma es mandar adentro.
	add_entrance(AABB(Vector3(-kind.half - FLANK - 0.9, deep - 0.4, -0.35), Vector3((kind.half + FLANK + 0.9) * 2.0, 3.0, kind.length + WALL + 1.4)), ROOM)


## Suelo del terreno en (x, z) del marco (m sobre el pie de la puerta).
func ground(x: float, z: float) -> float:
	var p := transform * Vector3(x, 0.0, z)
	return _map.height_at(p) - transform.origin.y


## Caja de todo el refugio en el mundo (con su loma).
func world_box() -> AABB:
	var half := kind.half + FLANK + kind.skirt + 0.2
	return transform * AABB(Vector3(-half, -0.3, -0.6), Vector3(half * 2.0, ceiling + 1.6, kind.length + kind.skirt + 1.2))


## Distancia (m) de `point` al techo y las paredes del refugio (0 adentro o encima).
func distance_to(point: Vector3) -> float:
	var p := transform.affine_inverse() * point
	var box := AABB(Vector3(-kind.half - FLANK, -0.2, 0.0), Vector3((kind.half + FLANK) * 2.0, ceiling + kind.roof_log + kind.earth + 0.2, kind.length + WALL))
	return p.distance_to(p.clamp(box.position, box.end))


func is_inside(point: Vector3) -> bool:
	# Bajo el techo: con uno fino, lo que cae encima está muy cerca de la habitación.
	return room_at(point) == ROOM and to_local(point).y < ceiling


## Deja de ser un sitio: se quitan todas sus piezas (el nodo queda, vacío).
func close_down() -> void:
	clear_entrances()
	set_portal_passable(PORTAL, false)
	room_spots.clear()
	curtain = null
	_mound = null
	if nav_root != null:
		nav_root.queue_free()
		nav_root = null
	for child in get_children():
		if child is CollisionObject3D:
			(child as CollisionObject3D).collision_layer = 0
		remove_child(child)
		child.queue_free()


## Muestra (y pone lo que choca de) la obra con `progress` hecho. Devuelve si cambió algo.
func show_stage(progress: float) -> bool:
	var wanted := 0 if progress < STAGE_FRONT else (1 if progress < STAGE_ROOF else (2 if progress < STAGE_EARTH else (3 if progress < 1.0 else 4)))
	var before := _stage
	while _stage < wanted:
		_stage += 1
		match _stage:
			1:
				_front()
				_lining()
			2:
				_cover()
			3:
				_earth()
			4:
				_furnish()
				hang_curtain()
	return _stage != before


func hang_curtain() -> void:
	if curtain != null:
		curtain.queue_free()
	curtain = ShelterCurtain.new()
	curtain.name = "Curtain"
	var tall := ceiling - 0.1 - 0.05
	curtain.setup(Vector2(DOOR - 0.06, tall), int(_rng.randi() % 1000), kind.dugout)
	curtain.position = Vector3(0, 0.05 + tall * 0.5, WALL * 0.5)
	curtain.frame = global_transform * curtain.transform
	add_child(curtain)


## Un hoyo de una explosión en la tierra de encima.
func dent(point: Vector3, radius: float, depth: float) -> void:
	var p := transform.affine_inverse() * point
	dents.append([p.x, p.z, radius, depth])
	if dents.size() > 12:
		dents.pop_front()
	refresh_earth()


## Rehace la loma (hoyos nuevos o terreno cambiado alrededor).
func refresh_earth() -> void:
	if _mound == null:
		return
	_shape_mound()


# --- Partes ---------------------------------------------------------------------------------------------

## Lo que choca del frente y las paredes. Devuelve el pie más bajo del frente.
func _walls() -> float:
	var body := _body("Front")
	var wide := kind.half + FLANK
	var low := minf(ground(-wide, 0.0), ground(wide, 0.0)) - deep - 0.15
	for side: float in [-1.0, 1.0]:
		_box(body, Vector3(side * (DOOR * 0.5 + wide) * 0.5, (low + ceiling) * 0.5, WALL * 0.5), Vector3(wide - DOOR * 0.5, ceiling - low, WALL))
		# Costados y fondo: lo que asoma sobre el suelo entre la tierra y el techo.
		_box(body, Vector3(side * (kind.half + 0.14), (low + ceiling) * 0.5, WALL + kind.length * 0.5), Vector3(0.24, ceiling - low, kind.length))
	_box(body, Vector3(0, (low + ceiling) * 0.5, WALL + kind.length + 0.12), Vector3((kind.half + 0.26) * 2.0, ceiling - low, 0.24))
	add_level_body(0, body)
	_nav_block(Vector2(-wide, -DOOR * 0.5), Vector2(0.0, WALL), -0.4, 1.6)
	_nav_block(Vector2(DOOR * 0.5, wide), Vector2(0.0, WALL), -0.4, 1.6)
	return low


func _front() -> void:
	var low := _walls()
	var wide := kind.wide()
	var logs := PackedFloat32Array()
	var planks := PackedFloat32Array()
	# Troncos acostados, uno sobre otro, a los dos lados de la puerta.
	var y := low + 0.1
	while y < ceiling - 0.02:
		var thick := _rng.randf_range(0.13, 0.17)
		y += thick * 0.5
		for side: float in [-1.0, 1.0]:
			var a := Vector3(side * (DOOR * 0.5 + 0.02), y, WALL * 0.45)
			var b := Vector3(side * (wide + _rng.randf_range(-0.05, 0.12)), y + _rng.randf_range(-0.015, 0.015), WALL * 0.45)
			TrenchRevetment.beam(logs, a if side > 0.0 else b, b if side > 0.0 else a, Vector3.UP, Vector2(thick, thick), _timber())
		y += thick * 0.47
	# Marco de la puerta y puntales.
	for side: float in [-1.0, 1.0]:
		TrenchRevetment.beam(logs, Vector3(side * (DOOR * 0.5 + 0.04), -0.1, -0.06), Vector3(side * (DOOR * 0.5 + 0.04), ceiling, -0.05), Vector3.RIGHT, Vector2(0.14, 0.14), _timber())
		TrenchRevetment.beam(logs, Vector3(side * (wide - 0.12), low + 0.1, -0.06), Vector3(side * (wide - 0.14), ceiling, -0.05), Vector3.RIGHT, Vector2(0.13, 0.13), _timber())
	TrenchRevetment.beam(logs, Vector3(-wide - 0.05, ceiling - 0.05, -0.06), Vector3(wide + 0.05, ceiling - 0.05, -0.06), Vector3.UP, Vector2(0.16, 0.16), _timber())
	# Listón que aprieta la cortina.
	TrenchRevetment.beam(planks, Vector3(-DOOR * 0.5, ceiling - 0.13, WALL * 0.5 - 0.05), Vector3(DOOR * 0.5, ceiling - 0.13, WALL * 0.5 - 0.05), Vector3.UP, Vector2(0.09, 0.025), _wood())
	_view(0, TrenchDressing.Item.LOG, logs)
	_view(0, TrenchDressing.Item.PLANK, planks)


## Tablas en las tres paredes y el suelo, con puntales por dentro.
func _lining() -> void:
	var planks := PackedFloat32Array()
	var logs := PackedFloat32Array()
	var end := WALL + kind.length
	for side: float in [-1.0, 1.0]:
		var x := side * (kind.half - 0.02)
		var y0 := ground(x, WALL) - deep
		var y1 := ground(x, end) - deep
		_wall_rows(planks, Vector3(x, y0, WALL), Vector3(x, y1, end), 2)
		for z: float in [WALL + 0.1, WALL + kind.length * 0.5, end - 0.08]:
			var floor_y := ground(x, z) - deep
			TrenchRevetment.beam(logs, Vector3(x - side * 0.075, floor_y - 0.05, z), Vector3(x - side * 0.075, ceiling, z), Vector3.RIGHT, Vector2(0.12, 0.12), _timber())
	_wall_rows(planks, Vector3(-kind.half, ground(-kind.half, end) - deep, end - 0.02), Vector3(kind.half, ground(kind.half, end) - deep, end - 0.02), 2)
	# Piso de tablas a lo ancho, con huecos.
	var z := WALL + 0.12
	while z < end - 0.1:
		var a := Vector3(-kind.half + 0.06, 0.0, z)
		var b := Vector3(kind.half - 0.06, 0.0, z)
		a.y = ground(a.x, z) - deep + 0.025
		b.y = ground(b.x, z) - deep + 0.025
		TrenchRevetment.beam(planks, a, b, Vector3.BACK, Vector2(0.17, 0.03), _wood().darkened(0.22 + _rng.randf() * 0.15), _rng.randf() * 0.08)
		z += 0.185
	_view(0, TrenchDressing.Item.PLANK, planks)
	_view(0, TrenchDressing.Item.LOG, logs)


func _wall_rows(planks: PackedFloat32Array, a: Vector3, b: Vector3, pieces: int) -> void:
	var tall := ceiling - minf(a.y, b.y)
	var rows := ceili(tall / 0.2)
	for row in rows:
		var h := (row + 0.5) * 0.2
		for n in pieces:
			var p := a.lerp(b, float(n) / pieces)
			var q := a.lerp(b, float(n + 1) / pieces)
			TrenchRevetment.beam(planks, p + Vector3.UP * h, q + Vector3.UP * h, Vector3.UP, Vector2(0.19, 0.03), _wood().darkened(0.1 + _rng.randf() * 0.15), 0.01)


## Lo que choca del techo.
func _slab() -> void:
	var body := _body("Roof")
	var wide := kind.half + FLANK
	var lip := 0.02 if kind.dugout else -0.1
	var back := kind.length + WALL + 0.3
	_box(body, Vector3(0, ceiling + kind.roof_log * 0.5, (lip + back) * 0.5), Vector3(wide * 2.0, kind.roof_log, back - lip))
	add_roof_part(body)


## Rollizos de adelante hacia atrás: por el frente asoman las testas.
func _cover() -> void:
	_slab()
	var wide := kind.wide()
	var logs := PackedFloat32Array()
	var x := -wide + 0.08
	while x < wide:
		var thick := kind.roof_log * _rng.randf_range(0.88, 1.05)
		TrenchRevetment.beam(logs, Vector3(x, ceiling + kind.roof_log * 0.5, -0.2 - _rng.randf() * 0.1), Vector3(x, ceiling + kind.roof_log * 0.5, kind.length + WALL + 0.25), Vector3.UP, Vector2(thick, thick), _timber())
		x += kind.roof_log * 0.97
	_view(-1, TrenchDressing.Item.LOG, logs)


func _heap() -> void:
	_mound = _body("Mound")
	_mound_view = MeshInstance3D.new()
	_mound_view.name = "Mesh"
	_mound.add_child(_mound_view)
	add_roof_part(_mound)
	var reach := kind.half + FLANK + kind.skirt * 0.5
	_nav_block(Vector2(-reach, reach), Vector2(0.02, kind.length + WALL + kind.skirt * 0.5), deep - 0.45, 4.0)
	_shape_mound()


func _earth() -> void:
	_heap()
	# Sacos: dos hiladas sobre el frente y una pila que ataja la tierra a cada costado.
	var sacks := PackedFloat32Array()
	var wide := kind.half + FLANK
	for row in 2:
		var x := -wide + 0.12 + row * 0.24
		while x < wide - row * 0.1:
			_sack(sacks, Vector3(x + _rng.randf_range(-0.03, 0.03), ceiling + kind.roof_log + 0.07 + row * 0.145, 0.06 + row * 0.05), _rng.randf_range(-0.12, 0.12))
			x += 0.5
	for side: float in [-1.0, 1.0]:
		var corner := wide + 0.22
		var base := ground(side * corner, 0.12)
		var rows := maxi(1, floori((ceiling + 0.15 - base) / 0.145))
		for row in rows:
			var out := 0.42 * (1.0 - float(row) / rows)
			_sack(sacks, Vector3(side * (corner - 0.1), base + 0.07 + row * 0.145, 0.16 + 0.05 * row), _rng.randf_range(-0.15, 0.15))
			if out > 0.15:
				_sack(sacks, Vector3(side * (corner + 0.38), base + 0.07 + row * 0.145, 0.22 + 0.05 * row), _rng.randf_range(-0.3, 0.3))
	_view(-1, TrenchDressing.Item.SACK, sacks)


func _sack(buffer: PackedFloat32Array, at: Vector3, yaw: float) -> void:
	var tone := Color(0.66, 0.56, 0.4).lerp(Color(0.58, 0.54, 0.44), _rng.randf()).darkened(_rng.randf() * 0.3)
	var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, _rng.randf_range(-0.05, 0.05))
	TrenchDressing.put(buffer, basis.scaled_local(Vector3(0.54, 0.17, 0.32) * _rng.randf_range(0.94, 1.06)), at, tone)


## Catre de tablas al fondo, una caja, y una estufa con su caño junto a la puerta.
func _furnish() -> void:
	var body := _body("Bunk")
	var end := WALL + kind.length
	var floor_y := ground(0.0, end) - deep
	_box(body, Vector3(0, floor_y + BUNK_HEIGHT * 0.5, end - BUNK_DEPTH * 0.5), Vector3(kind.half * 2.0, BUNK_HEIGHT, BUNK_DEPTH))
	add_level_body(0, body)
	_nav_block(Vector2(-kind.half, kind.half), Vector2(end - BUNK_DEPTH, end), floor_y - 0.4, 1.2)
	var planks := PackedFloat32Array()
	var logs := PackedFloat32Array()
	for n in 3:
		var z := end - BUNK_DEPTH + 0.1 + n * 0.195
		TrenchRevetment.beam(planks, Vector3(-kind.half + 0.05, floor_y + BUNK_HEIGHT, z), Vector3(kind.half - 0.05, floor_y + BUNK_HEIGHT, z), Vector3.BACK, Vector2(0.18, 0.03), _wood())
	for x: float in [-kind.half + 0.12, 0.0, kind.half - 0.12]:
		TrenchRevetment.beam(logs, Vector3(x, floor_y, end - BUNK_DEPTH + 0.06), Vector3(x, floor_y + BUNK_HEIGHT - 0.02, end - BUNK_DEPTH + 0.06), Vector3.RIGHT, Vector2(0.09, 0.09), _timber())
	TrenchRevetment.beam(logs, Vector3(-kind.half + 0.05, floor_y + BUNK_HEIGHT - 0.06, end - BUNK_DEPTH + 0.05), Vector3(kind.half - 0.05, floor_y + BUNK_HEIGHT - 0.06, end - BUNK_DEPTH + 0.05), Vector3.UP, Vector2(0.09, 0.09), _timber())
	_view(0, TrenchDressing.Item.PLANK, planks)
	_view(0, TrenchDressing.Item.LOG, logs)
	# Mantas enrolladas.
	var rolls := PackedFloat32Array()
	for x: float in [-0.75, 0.55]:
		TrenchDressing.put(rolls, Basis(Vector3.UP, _rng.randf_range(-0.2, 0.2)).scaled_local(Vector3(0.62, 0.2, 0.3)), Vector3(x, floor_y + BUNK_HEIGHT + 0.1, end - 0.3), Color(0.37, 0.38, 0.27).darkened(_rng.randf() * 0.3))
	_view(0, TrenchDressing.Item.SACK, rolls)
	var props := Node3D.new()
	props.name = "Props"
	add_child(props)
	add_view_decor(0, props)
	var stove := Vector3(kind.half - 0.27, ground(kind.half - 0.27, WALL + 0.3) - deep, WALL + 0.27)
	var iron := SharedMeshes.color_material(IRON, 0.75)
	_plain(props, SharedMeshes.box(Vector3(0.32, 0.36, 0.34)), stove + Vector3.UP * 0.28, iron)
	for x: float in [-0.11, 0.11]:
		_plain(props, SharedMeshes.box(Vector3(0.03, 0.12, 0.3)), stove + Vector3(x, 0.06, 0), iron)
	_plain(props, _pipe_mesh(ceiling - stove.y - 0.44), stove + Vector3.UP * (0.46 + (ceiling - stove.y - 0.44) * 0.5), iron)
	_plain(props, SharedMeshes.box(Vector3(0.36, 0.24, 0.5)), Vector3(-kind.half + 0.28, stove.y + 0.14, WALL + 0.36), SharedMeshes.color_material(Color(0.27, 0.29, 0.19), 0.85))
	var chimney := Node3D.new()
	chimney.name = "Chimney"
	add_child(chimney)
	add_view_decor(-1, chimney)
	var rise := kind.roof_log + kind.earth + 0.35
	_plain(chimney, _pipe_mesh(rise), Vector3(stove.x, ceiling + rise * 0.5, stove.z), iron)
	_plain(chimney, SharedMeshes.box(Vector3(0.2, 0.02, 0.2)), Vector3(stove.x, ceiling + rise + 0.04, stove.z), iron)


static var _pipes: Dictionary = {}


static func _pipe_mesh(length: float) -> CylinderMesh:
	var key := snappedf(length, 0.05)
	if not _pipes.has(key):
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.05
		mesh.bottom_radius = 0.05
		mesh.height = key
		mesh.radial_segments = 10
		mesh.rings = 1
		_pipes[key] = mesh
	return _pipes[key]


func _plain(parent: Node3D, mesh: Mesh, at: Vector3, material: Material) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	parent.add_child(node)


# --- Loma -----------------------------------------------------------------------------------------------

## Alto de la loma en (x, z) y cuánto hay de tierra puesta sobre el suelo (m).
func _mound_height(x: float, z: float) -> Vector2:
	var base := ground(x, z)
	var wide := kind.half + FLANK
	var top := ceiling + kind.roof_log + kind.earth
	var out := Vector2(maxf(absf(x) - wide + 0.05, 0.0), maxf(z - kind.length - WALL - 0.15, 0.0)).length()
	var world := transform * Vector3(x, 0, z)
	var p := Vector2(world.x, world.z)
	out *= 1.0 + 0.3 * TrenchShape.noise(p, 2.1, 41) + 0.12 * TrenchShape.noise(p, 0.7, 43)
	var share := 1.0 - smoothstep(0.0, kind.skirt, out)
	# Junto a la trinchera, fuera del frente, no queda tierra que se caiga adentro.
	if absf(x) > wide - 0.02:
		share *= smoothstep(0.0, 0.85, z)
	var y := lerpf(base, top + (0.09 * TrenchShape.noise(p, 1.4, 44) + 0.04 * TrenchShape.noise(p, 0.6, 42)) * maxf(kind.hump, 0.55), share)
	# Hombros redondeados: hacia los bordes del techo baja un poco.
	var rim := maxf(absf(x) / wide, z / (kind.length + WALL) * 0.9)
	y += (0.16 - 0.3 * minf(rim, 1.0) * minf(rim, 1.0)) * share * kind.hump
	for hole: Array in dents:
		var d := Vector2(x - float(hole[0]), z - float(hole[1])).length() / float(hole[2])
		if d < 1.35:
			y += float(hole[3]) * (0.22 * smoothstep(1.35, 1.05, d) if d > 1.0 else -(1.0 - d * d))
	# Sobre el frente baja hasta los sacos (sin hiladas de sacos, hasta el techo).
	if absf(x) < wide + 0.1:
		y = minf(y, lerpf(maxf(base, ceiling + kind.roof_log + (0.035 if kind.dugout else 0.24)), y, smoothstep(0.0, 1.0, z)))
	# Nunca se ven los rollizos por debajo de la tierra de verdad.
	if absf(x) < wide and z < kind.length + WALL + 0.2:
		y = maxf(y, ceiling + kind.roof_log + 0.03)
	return Vector2(maxf(y, base - 0.04), y - base)


func _shape_mound() -> void:
	var wide := kind.half + FLANK
	var xs := _stops(-wide - kind.skirt - 0.15, wide + kind.skirt + 0.15, [-wide, wide])
	var zs := _stops(0.1, kind.length + WALL + kind.skirt + 0.3, [])
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	for z in zs:
		for x in xs:
			var h := _mound_height(x, z)
			var world := transform * Vector3(x, 0, z)
			vertices.append(Vector3(x, h.x, z))
			var tone := TrenchShape.BERM_SHADE.lerp(TrenchShape.LOOSE_SHADE, 0.5 + 0.5 * TrenchShape.noise(Vector2(world.x, world.z), 0.8, 9))
			tone.a = 0.0
			colors.append(tone)
			uv.append(Vector2(0.0, -maxf(h.y, 0.0)))
			uv2.append(Vector2(1.0 - clampf(h.y / 0.09, 0.0, 1.0), z))
	var indices := PackedInt32Array()
	var row := xs.size()
	for n in zs.size() - 1:
		for m in row - 1:
			var a := n * row + m
			var b := a + 1
			var c := a + row
			var d := c + 1
			# Sin tierra puesta en ninguna esquina, no hay cara.
			if maxf(maxf(uv[a].y, uv[b].y), maxf(uv[c].y, uv[d].y)) > -0.004 and minf(minf(uv[a].y, uv[b].y), minf(uv[c].y, uv[d].y)) > -0.01:
				continue
			indices.append_array([a, b, d, a, d, c])
	# La cara de adelante, contra los sacos.
	var skirt_from := vertices.size()
	for m in row:
		if absf(xs[m]) <= wide + 0.01:
			for y: float in [_mound_height(xs[m], zs[0]).x, ceiling + 0.02]:
				vertices.append(Vector3(xs[m], y, zs[0]))
				colors.append(Color(TrenchShape.BERM_SHADE, 0.0))
				uv.append(Vector2(0.0, -0.3))
				uv2.append(Vector2.ZERO)
	for k in range(skirt_from, vertices.size() - 2, 2):
		indices.append_array([k, k + 1, k + 3, k, k + 3, k + 2])
	var faces := PackedVector3Array()
	for i in indices:
		faces.append(vertices[i])
	var tool := SurfaceTool.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = indices
	tool.create_from_arrays(arrays)
	tool.generate_normals()
	tool.set_material(TrenchService.trench_material(stub.style))
	_mound_view.mesh = tool.commit()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	for child in _mound.get_children():
		if child is CollisionShape3D:
			child.free()
	var collider := CollisionShape3D.new()
	collider.shape = shape
	_mound.add_child(collider)
	_dress_mound()


## Terrones y matas sobre la loma.
func _dress_mound() -> void:
	for node in _mound_dressing:
		node.queue_free()
	_mound_dressing.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = _rng.seed
	var clods := PackedFloat32Array()
	var straw := PackedFloat32Array()
	var wide := kind.half + FLANK + kind.skirt
	for n in 260:
		var x := rng.randf_range(-wide, wide)
		var z := rng.randf_range(0.3, kind.length + WALL + kind.skirt)
		var dice := rng.randf()
		var turn := Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)
		var tone := rng.randf()
		var h := _mound_height(x, z)
		if h.y < 0.05:
			continue
		var size := 0.05 + 0.2 * pow(dice, 4.0)
		TrenchDressing.put(clods, Basis.from_euler(turn).scaled(Vector3(1.1, 0.8, 1.0) * size), Vector3(x, h.x + size * 0.12, z),
			TrenchDressing.TOPSOIL.lerp(TrenchDressing.SUBSOIL, smoothstep(0.4, 0.95, tone)).darkened(rng.randf() * 0.25))
	for n in 90:
		var x := rng.randf_range(-wide, wide)
		var z := rng.randf_range(0.4, kind.length + WALL + kind.skirt)
		var green := rng.randf()
		var h := _mound_height(x, z)
		if h.y < 0.04:
			continue
		TrenchDressing.put(straw, (Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf() * 0.5) * Basis(Vector3.UP, green * 40.0)).scaled(Vector3.ONE * rng.randf_range(0.7, 1.2)),
			Vector3(x, h.x - 0.02, z), Color(0.5, 0.42, 0.26).lerp(Color(0.27, 0.34, 0.15), smoothstep(0.5, 0.9, green)))
	for pair: Array in [[TrenchDressing.Item.CLOD, clods], [TrenchDressing.Item.STRAW, straw]]:
		var node := _view(-1, pair[0], pair[1])
		if node != null:
			_mound_dressing.append(node)


static func _stops(from: float, to: float, wanted: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var count := ceili((to - from) / GRID)
	for n in count + 1:
		out.append(lerpf(from, to, float(n) / count))
	for w: float in wanted:
		out.append(w - 0.04)
		out.append(w + 0.04)
	out.sort()
	return out


# --- Ayudas ---------------------------------------------------------------------------------------------

func _body(label: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = label
	body.collision_layer = WORLD_LAYER
	body.collision_mask = 0
	add_child(body)
	return body


func _box(body: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = at
	body.add_child(collider)


## Lo que no se pisa: el rectángulo `x` × `z` del marco, de `from` a `from` + `tall`.
func _nav_block(x: Vector2, z: Vector2, from: float, tall: float) -> void:
	if nav_root == null:
		return
	var block := NavigationObstacle3D.new()
	block.avoidance_enabled = false
	block.affect_navigation_mesh = true
	block.vertices = PackedVector3Array([Vector3(x.x, 0, z.x), Vector3(x.y, 0, z.x), Vector3(x.y, 0, z.y), Vector3(x.x, 0, z.y)])
	block.height = tall
	block.position = Vector3(0, from, 0)
	nav_root.add_child(block)


func _view(level: int, item: int, buffer: PackedFloat32Array) -> MultiMeshInstance3D:
	var node := TrenchDressing.apply(null, item, buffer)
	if node == null:
		return null
	add_child(node)
	add_view_decor(level, node)
	return node


func _wood() -> Color:
	return TrenchRevetment.WOOD[_rng.randi() % TrenchRevetment.WOOD.size()].darkened(_rng.randf() * 0.2)


func _timber() -> Color:
	return TrenchRevetment.TIMBER[_rng.randi() % TrenchRevetment.TIMBER.size()].darkened(_rng.randf() * 0.22)
