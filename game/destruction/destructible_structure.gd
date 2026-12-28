class_name DestructibleStructure
extends Node3D

## F8-1 (D296, doc 17 §3.1): edificio destructible en el mundo. Un cuerpo estático por cada elemento de
## su StructureGraph, en la capa del mundo. Solo presentación y colisión: el grafo decide qué se rompe
## y qué cae; StructureService reparte las explosiones, hace avanzar el solucionador y lleva escombros
## y fragmentos.
## F8-2 (JUG-107): la malla y la colisión de cada elemento son los rectángulos de sus celdas en pie
## (StructureGraph.cell_rects): los agujeros de las explosiones se ven y se atraviesan.
## JUG-108 (D298): casa del juego (HouseBuilder). Mientras una pieza del grafo está intacta no tiene
## cuerpo propio («dormida»): la representan los cuerpos de la casa que la contienen (paredes,
## forjados y techo, con su aspecto, coberturas y plantas). Cuando una explosión o el derrumbe tocan
## una pieza dormida, se «despiertan» los cuerpos de la casa que la contienen: se quitan y cada pieza
## del grafo que había dentro pasa a tener su cuerpo, con el material de la casa. Las molduras,
## vidrios, hollín y adornos que caen donde se arrancan celdas o caen piezas se ocultan.
## JUG-109 (D299): piezas giradas (faldones y cabios de un tejado inclinado: StructureGraph.frames) y con
## contorno (StructureGraph.polygons: la malla se recorta al contorno exacto del faldón). Cada pieza
## toma el material de la malla de la casa que dice su `skin` (teja, techo, hastial, chimenea) o el de
## su material estructural (cabios y cumbrera de madera). El material de la casa se usa tal cual (sin
## copias: ninguna variante de sombreador nueva en plena partida).

## Elemento roto entero por la explosión (`point`: punto de la explosión).
signal element_destroyed(element: int, point: Vector3)
## Elemento que se queda sin apoyo y cae (su cuerpo estático se quita; StructureService pone el que cae).
signal element_fell(element: int)
## Celdas arrancadas a un elemento por una explosión en `point` (para fragmentos y polvo).
signal cells_removed(element: int, removed: PackedInt32Array, point: Vector3, charge_kg: float)
## JUG-109: una explosión alcanzó el edificio (para muebles, escaleras y puertas: HouseProps).
signal blasted(point: Vector3, charge_kg: float)
## JUG-109: elementos que ya no están (rotos o caídos) tras una explosión o una pasada del solucionador.
signal elements_gone(elements: PackedInt32Array)
## JUG-111: se quitó un cuerpo de la casa (al despertar sus piezas): caja en el mundo (lo apoyado en él
## mira si sigue apoyado).
signal host_removed(box: AABB)
## JUG-111: trozo grande de un elemento que se quedó sin unión ni suelo (`cells`): cae entero.
signal cells_detached(element: int, cells: PackedInt32Array)
## JUG-111: adornos de una ventana (marco, vidrio, molduras) que se quedan sin pared: caen juntos.
signal decor_fell(nodes: Array)
## F8-4 (JUG-116): una pared con cuerpo propio da cobertura (CoverVolume con la caja de la pared; los
## rayos miden lo que tapa lo que queda). `owner_id`, único en la batalla.
signal cover_volume_added(volume: CoverVolume, owner_id: String)
## JUG-189: cambió lo que se dibuja (pieza con cuerpo propio, agujeros, colores de tensión): el sustituto
## lejano de la casa (HouseFarProxy) se rehace. Solo dibujo.
signal appearance_changed
## Una pared así de baja o así de estrecha no da cobertura propia.
const COVER_MIN_HEIGHT: float = 0.9
const COVER_MIN_WIDTH: float = 0.7

## JUG-109: vértices y normales de una malla en construcción (más rápido que SurfaceTool).
class MeshData:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()

	func add(normal: Vector3, a: Vector3, b: Vector3, c: Vector3) -> void:
		vertices.append(a)
		vertices.append(b)
		vertices.append(c)
		normals.append(normal)
		normals.append(normal)
		normals.append(normal)

	func commit() -> ArrayMesh:
		var mesh := ArrayMesh.new()
		if vertices.is_empty():
			return mesh
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		# JUG-189: el sustituto lejano de la casa (HouseFarProxy) funde la malla sin leerla de la tarjeta.
		HouseFarProxy.remember_arrays(mesh, arrays)
		return mesh


## Capa de dibujo que reciben las marcas de quemado.
const SCORCH_LAYER: int = CraterService.SCORCH_LAYER

var structure_id: String = ""
var graph: StructureGraph
## Cuerpo estático de cada elemento (null si ya no está) y su malla.
var bodies: Array[StaticBody3D] = []
var meshes: Array[MeshInstance3D] = []
var _materials: Dictionary = {}
var _stress_view: bool = false
## JUG-309: la bóveda enterrada de una bodega (null en lo demás).
var vault: CellarVault
## JUG-108: casa del juego.
var building: Building
var _dormant := PackedByteArray()
## Cuerpos de la casa (null si ya se quitó) y las piezas que contiene cada uno; y al revés.
var _hosts: Array[StaticBody3D] = []
var _host_is_roof: Array[bool] = []
var _host_elements: Array[PackedInt32Array] = []
var _element_hosts: Array[PackedInt32Array] = []
var _element_materials: Array[Material] = []
var _element_colors := PackedColorArray()
## JUG-307: patrón de cada pieza de un objeto (setup_hosted), fachada de la casa y aspecto de los cascotes ya calculado.
var _element_patterns := PackedStringArray()
var _house_wall: String = ""
var _house_color: Color = Color.WHITE
var _looks: Dictionary[int, DebrisLook] = {}
## Adornos (solo dibujo) y su centro en el marco de la casa.
var _decor: Array[Node3D] = []
var _decor_points := PackedVector3Array()
## JUG-111: celdas del grafo que sostienen cada adorno (pares elemento, celda) y si cae (o se oculta).
var _decor_cells: Array[PackedInt32Array] = []
var _decor_falls := PackedByteArray()
## Parte de las celdas que lo sostienen por debajo de la que un adorno cae.
const DECOR_HOLD: float = 0.5


## Construye los cuerpos del grafo. `graph` ya está unido y calibrado (StructureBuilder).
func setup(id: String, structure_graph: StructureGraph) -> void:
	structure_id = id
	graph = structure_graph
	name = id
	_element_colors.resize(graph.element_count())
	for i in graph.element_count():
		_element_materials.append(null)
		_element_colors[i] = graph.materials[i].color
		bodies.append(null)
		meshes.append(null)
		_create_body(i)


## JUG-108: casa del juego ya construida por `builder` (el nodo tiene que estar ya en el árbol, con la
## transformación del edificio). Las piezas quedan dormidas dentro de los cuerpos de la casa.
func setup_house(id: String, structure_graph: StructureGraph, builder: HouseBuilder) -> void:
	structure_id = id
	graph = structure_graph
	building = builder.building
	_house_wall = builder.layout.wall_surface
	_house_color = builder.layout.wall_color
	name = id
	var count := graph.element_count()
	_dormant.resize(count)
	_dormant.fill(1)
	_element_colors.resize(count)
	for i in count:
		bodies.append(null)
		meshes.append(null)
		_element_hosts.append(PackedInt32Array())
		_element_materials.append(null)
		_element_colors[i] = graph.materials[i].color
	var to_local := global_transform.affine_inverse()
	var candidates: Array[StaticBody3D] = []
	for body in builder.bodies:
		if is_instance_valid(body) and (body.has_meta(HouseBuilder.WALL_META) or body.has_meta(HouseBuilder.HOST_META) or str(body.name).trim_prefix(builder.prefix).begins_with("Slab")):
			candidates.append(body)
	var roof := building.roof_body()
	if roof != null:
		candidates.append(roof)
	for body in candidates:
		var is_roof := body == roof
		var box := _local_bounds(body, to_local)
		var inside := PackedInt32Array()
		for i in count:
			var roof_piece := graph.kinds[i] == StructureGraph.Kind.ROOF
			if is_roof != roof_piece:
				continue
			var overlap := graph.world_box(i).intersection(box)
			if is_roof or (overlap.size.x > 0.02 and overlap.size.y > 0.02 and overlap.size.z > 0.02):
				inside.append(i)
		if inside.is_empty():
			continue
		for i in inside:
			_element_hosts[i].append(_hosts.size())
			if _element_materials[i] == null and graph.skins[i] != "-":
				var material := _material_named(body, graph.skins[i])
				if material != null:
					_element_materials[i] = material
					_element_colors[i] = Color(HouseSurfaces.color_of(material, _element_colors[i]), 1.0)
		_hosts.append(body)
		_host_is_roof.append(is_roof)
		_host_elements.append(inside)
	# Una pieza sin cuerpo de la casa que la represente se ve desde el principio.
	for i in count:
		if _element_hosts[i].is_empty():
			_activate(i)
	# JUG-189: las piezas despiertas también entran en el sustituto lejano de la casa.
	var proxy := HouseFarProxy.of(building)
	if proxy != null:
		proxy.add_source(self)
	_collect_decor(building.get_node_or_null("Trims"), to_local, true)
	_collect_decor(building.get_node_or_null("Entrance"), to_local, true)
	_collect_decor(building.get_node_or_null("Soot"), to_local, false)
	for child in building.get_children():
		if str(child.name).begins_with("Dressing"):
			_collect_decor(child, to_local, false)


## JUG-173 (D371): las granadas también lo dañan (muros, vallas de ladrillo, bloques, sacos; no las casas).
var grenade_damage: bool = false


## JUG-171 (D368): objeto del mapa con modelo de grafo (muro, valla de ladrillo, bloque, sacos: PropStructures).
## Mientras está entero lo representa su cuerpo `host` (su caja de colisión, su dibujo detallado, su
## cobertura y su salto): todas las piezas quedan dormidas dentro. Al primer daño se quita y cada pieza
## pasa a tener su cuerpo, del color `colors[i]` (como las casas). El nodo ya tiene que estar en el árbol.
## JUG-173: `patterns[i]`, el dibujo de la superficie de cada pieza (SurfacePatterns).
func setup_hosted(id: String, structure_graph: StructureGraph, host: StaticBody3D, colors: PackedColorArray,
		patterns: PackedStringArray = PackedStringArray()) -> void:
	structure_id = id
	graph = structure_graph
	name = id
	_element_patterns = patterns
	var count := graph.element_count()
	_dormant.resize(count)
	_dormant.fill(1)
	_element_colors.resize(count)
	var all := PackedInt32Array()
	for i in count:
		bodies.append(null)
		meshes.append(null)
		_element_hosts.append(PackedInt32Array([0]))
		var color := colors[i] if i < colors.size() else graph.materials[i].color
		_element_colors[i] = color
		var pattern := patterns[i] if i < patterns.size() else ""
		_element_materials.append(SurfacePatterns.material(color, pattern) if SurfacePatterns.has_pattern(pattern) else _material_for(color))
		all.append(i)
	_hosts.append(host)
	_host_is_roof.append(false)
	_host_elements.append(all)


## Piezas que siguen dormidas (dentro de los cuerpos de la casa) y cuerpos de la casa que quedan.
func dormant_count() -> int:
	var total := 0
	for value in _dormant:
		total += value
	return total


func host_count() -> int:
	var total := 0
	for body in _hosts:
		total += 1 if body != null else 0
	return total


## Explosión de `charge_kg` kilos de TNT en `world_point`. Devuelve los elementos rotos enteros.
func apply_blast(world_point: Vector3, charge_kg: float) -> PackedInt32Array:
	finish()
	var destroyed := begin_blast(world_point, charge_kg)
	finish()
	return destroyed


## JUG-304: una rotura va en dos partes para no hacer todo en un paso. Empieza con el cálculo (`begin_blast`,
## `begin_step`) y prepara los cuerpos de las piezas que despiertan de a pocos (`advance`), ocultos y sin chocar;
## con todos listos, cambia de una vez lo que se ve y lo que choca. El resultado es el mismo que de corrido.
var _waking := PackedInt32Array()
var _prepared: Dictionary[int, StaticBody3D] = {}
## Piezas armadas en esta rotura: ya tienen sus agujeros.
var _fresh: Dictionary[int, bool] = {}
var _after_wake: Callable
var is_busy_finishing: bool = false
## Zona (mundo) de lo último que cambió.
var last_change := AABB()


func is_busy() -> bool:
	return _after_wake.is_valid()


## Prepara hasta `limit` cuerpos. Devuelve si terminó.
func advance(limit: int) -> bool:
	if not is_busy():
		return true
	var made := mini(limit, _waking.size())
	for k in made:
		_prepare(_waking[k])
	_waking = _waking.slice(made)
	if not _waking.is_empty():
		return false
	var after := _after_wake
	_after_wake = Callable()
	is_busy_finishing = true
	after.call()
	is_busy_finishing = false
	for body: StaticBody3D in _prepared.values():
		body.queue_free()
	_prepared.clear()
	_fresh.clear()
	return true


func finish() -> void:
	while not advance(1 << 20):
		pass


## Cuerpo de una pieza dormida, todavía sin verse ni chocar.
func _prepare(i: int) -> void:
	if _dormant[i] == 0 or graph.alive[i] == 0 or _prepared.has(i):
		return
	var body := _create_body(i)
	body.collision_layer = 0
	body.visible = false
	bodies[i] = null
	_prepared[i] = body


func _plan_wake(elements: Array) -> void:
	_waking.clear()
	_fresh.clear()
	if _dormant.is_empty():
		return
	var planned: Dictionary[int, bool] = {}
	for i: int in elements:
		if _dormant[i] == 0:
			continue
		for h in _element_hosts[i]:
			if _hosts[h] == null:
				continue
			for e in _host_elements[h]:
				if _dormant[e] == 1 and graph.alive[e] == 1 and not planned.has(e):
					planned[e] = true
					_waking.append(e)


func _note_change(elements: Array) -> void:
	for k in elements.size():
		var box: AABB = global_transform * graph.world_box(elements[k])
		last_change = box if k == 0 else last_change.merge(box)


## Primera parte de una explosión: el daño en el grafo. Devuelve los elementos rotos enteros.
func begin_blast(world_point: Vector3, charge_kg: float) -> PackedInt32Array:
	var destroyed := graph.apply_blast(global_transform.affine_inverse() * world_point, charge_kg)
	var touched := graph.last_removed.keys() + graph.last_detached.keys() + Array(destroyed)
	_note_change(touched)
	_plan_wake(touched)
	_after_wake = _finish_blast.bind(world_point, charge_kg, destroyed, graph.last_removed, graph.last_detached)
	return destroyed


func _finish_blast(world_point: Vector3, charge_kg: float, destroyed: PackedInt32Array, removed: Dictionary, detached: Dictionary) -> void:
	for i: int in removed:
		_wake(i)
		_hide_decor_near(graph.frames[i] * _removed_bounds(i, removed[i]))
	for i: int in detached:
		_wake(i)
	for i in destroyed:
		_wake(i)
		_hide_decor_near(graph.world_box(i))
	for i: int in removed:
		cells_removed.emit(i, removed[i], world_point, charge_kg)
	for i: int in detached:
		for group: PackedInt32Array in detached[i]:
			cells_detached.emit(i, group)
	for i: int in removed.keys() + detached.keys():
		if not destroyed.has(i):
			_rebuild(i)
	for i in destroyed:
		element_destroyed.emit(i, world_point)
		_drop_body(i)
	blasted.emit(world_point, charge_kg)
	if not destroyed.is_empty():
		elements_gone.emit(destroyed)
	_check_decor()


## Una pasada del solucionador. Devuelve si algo cambió (enlaces rotos o elementos caídos).
func step() -> bool:
	finish()
	var changed := begin_step()
	finish()
	return changed


## Primera parte de una pasada: el cálculo.
func begin_step() -> bool:
	var result := graph.step()
	var fallen: PackedInt32Array = result["fallen"]
	var torn: PackedInt32Array = result.get("torn", PackedInt32Array())
	var touched := Array(fallen)
	if not torn.is_empty():
		touched += graph.last_removed.keys() + graph.last_detached.keys()
	if not touched.is_empty():
		_note_change(touched)
	_plan_wake(touched)
	_after_wake = _finish_step.bind(fallen, torn, graph.last_removed, graph.last_detached)
	return not fallen.is_empty() or not torn.is_empty() or not (result["broken"] as PackedInt32Array).is_empty()


func _finish_step(fallen: PackedInt32Array, torn: PackedInt32Array, removed: Dictionary, detached: Dictionary) -> void:
	# JUG-113: trozos de techo o forjado quebrados por lo que colgaba de ellos: caen (y lo que colgaba,
	# sin contacto, cae en la pasada siguiente).
	if not torn.is_empty():
		for i: int in removed.keys() + detached.keys():
			_wake(i)
		for i: int in removed:
			_hide_decor_near(graph.frames[i] * _removed_bounds(i, removed[i]))
			cells_removed.emit(i, removed[i], global_transform * (graph.frames[i] * graph.boxes[i].get_center()), 0.0)
		for i: int in detached:
			for group: PackedInt32Array in detached[i]:
				_hide_decor_near(graph.frames[i] * _removed_bounds(i, group))
				cells_detached.emit(i, group)
		for i: int in removed.keys() + detached.keys():
			if graph.alive[i] == 1:
				_rebuild(i)
		_check_decor()
	for i in fallen:
		_wake(i)
		_hide_decor_near(graph.world_box(i))
		element_fell.emit(i)
		_drop_body(i)
	if not fallen.is_empty():
		elements_gone.emit(fallen)
		_check_decor()
	if _stress_view:
		_paint_stress()


## Transformación en el mundo del elemento `i` (centrada en su caja, girada como él).
func element_transform(i: int) -> Transform3D:
	return global_transform * _local_transform(i)


func element_color(i: int) -> Color:
	return _element_colors[i] if i < _element_colors.size() else graph.materials[i].color


## Ver en colores lo cerca que está cada elemento de romperse (verde: holgado; rojo: al límite).
func set_stress_view(enabled: bool) -> void:
	_stress_view = enabled
	appearance_changed.emit()
	if enabled:
		_paint_stress()
		return
	for i in meshes.size():
		if meshes[i] != null:
			meshes[i].material_override = element_material(i)


func _local_transform(i: int) -> Transform3D:
	var frame := graph.frames[i]
	return Transform3D(frame.basis, frame * graph.boxes[i].get_center())


func _create_body(i: int) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = graph.names[i]
	body.transform = _local_transform(i)
	body.set_meta(&"structure_element", i)
	var mesh := MeshInstance3D.new()
	mesh.name = "Mesh"
	mesh.layers |= SCORCH_LAYER
	mesh.material_override = element_material(i)
	body.add_child(mesh)
	add_child(body)
	bodies[i] = body
	meshes[i] = mesh
	_rebuild(i)
	return body


## Malla y colisión del elemento `i` con sus celdas en pie (cajas relativas al centro del elemento). Con
## contorno, la malla de cada rectángulo se recorta al contorno.
func _rebuild(i: int) -> void:
	var body := bodies[i]
	if body == null or _fresh.has(i):
		return
	for child in body.get_children():
		if child is CollisionShape3D:
			body.remove_child(child)
			child.queue_free()
	var center := graph.boxes[i].get_center()
	var polygon := graph.polygons[i]
	var u := graph.cell_u[i]
	var v := graph.cell_v[i]
	var tool := MeshData.new()
	for rect in graph.cell_rects(i):
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = rect.size
		shape.shape = box
		shape.position = rect.get_center() - center
		body.add_child(shape)
		if polygon.is_empty():
			append_box(tool, rect.get_center() - center, rect.size)
		else:
			append_clipped(tool, rect, polygon, u, v, center)
	meshes[i].mesh = tool.commit()
	appearance_changed.emit()


## Añade a `tool` una caja de `size` centrada en `center`, con la normal de cada cara (cara de delante
## hacia fuera: vértices en sentido horario vistos desde fuera).
static func append_box(tool: MeshData, center: Vector3, size: Vector3) -> void:
	var h := size * 0.5
	var corners: Array[Vector3] = []
	for k in 8:
		corners.append(center + Vector3(h.x if k & 1 else -h.x, h.y if k & 2 else -h.y, h.z if k & 4 else -h.z))
	# Caras: -x, +x, -y, +y, -z, +z (índices de esquinas en sentido antihorario visto desde fuera).
	var faces := [[0, 4, 6, 2], [1, 3, 7, 5], [0, 1, 5, 4], [2, 6, 7, 3], [0, 2, 3, 1], [4, 5, 7, 6]]
	var normals := [Vector3.LEFT, Vector3.RIGHT, Vector3.DOWN, Vector3.UP, Vector3.FORWARD, Vector3.BACK]
	for f in faces.size():
		var face: Array = faces[f]
		var a: Vector3 = corners[face[0]]
		var b: Vector3 = corners[face[1]]
		var c: Vector3 = corners[face[2]]
		var d: Vector3 = corners[face[3]]
		tool.add(normals[f], a, c, b)
		tool.add(normals[f], a, d, c)


## JUG-109: el rectángulo `rect` (caja local) recortado al contorno `polygon` (ejes de celdas `u`, `v`) y
## extruido en el grosor, relativo a `center`.
static func append_clipped(tool: MeshData, rect: AABB, polygon: PackedVector2Array, u: int, v: int, center: Vector3) -> void:
	var thin := 3 - u - v
	var square := PackedVector2Array([Vector2(rect.position[u], rect.position[v]), Vector2(rect.end[u], rect.position[v]),
		Vector2(rect.end[u], rect.end[v]), Vector2(rect.position[u], rect.end[v])])
	var clipped := Geometry2D.intersect_polygons(square, polygon)
	if clipped.is_empty():
		return
	var outline: PackedVector2Array = clipped[0]
	var low: Array[Vector3] = []
	var high: Array[Vector3] = []
	for point in outline:
		var a := Vector3.ZERO
		a[u] = point.x
		a[v] = point.y
		a[thin] = rect.position[thin]
		var b := a
		b[thin] = rect.end[thin]
		low.append(a - center)
		high.append(b - center)
	var middle := rect.get_center() - center
	_append_polygon(tool, low, middle)
	_append_polygon(tool, high, middle)
	for k in outline.size():
		var n := (k + 1) % outline.size()
		_append_polygon(tool, [low[k], low[n], high[n], high[k]], middle)


## Polígono convexo plano, con la cara de delante hacia fuera de `inside`.
static func _append_polygon(tool: MeshData, points: Array[Vector3], inside: Vector3) -> void:
	if points.size() < 3:
		return
	var a := points[0]
	var normal := (points[1] - a).cross(points[2] - a)
	if normal.length_squared() < 1e-10:
		return
	normal = normal.normalized()
	var centroid := Vector3.ZERO
	for point in points:
		centroid += point
	centroid /= points.size()
	var flip := normal.dot(centroid - inside) < 0.0
	if flip:
		normal = -normal
	for k in range(1, points.size() - 1):
		if flip:
			tool.add(normal, a, points[k], points[k + 1])
		else:
			tool.add(normal, a, points[k + 1], points[k])


func _paint_stress() -> void:
	appearance_changed.emit()
	for i in meshes.size():
		if meshes[i] == null:
			continue
		var ratio := clampf(graph.stress_of(i), 0.0, 1.0)
		var color := Color(0.2, 0.75, 0.3).lerp(Color(1.0, 0.85, 0.2), clampf(ratio * 2.0, 0.0, 1.0))
		if ratio > 0.5:
			color = Color(1.0, 0.85, 0.2).lerp(Color(0.95, 0.15, 0.1), (ratio - 0.5) * 2.0)
		meshes[i].material_override = _material_for(Color(snappedf(color.r, 0.05), snappedf(color.g, 0.05), snappedf(color.b, 0.05)))


## Despierta los cuerpos de la casa que contienen la pieza `i` (si está dormida).
func _wake(i: int) -> void:
	if _dormant.is_empty() or _dormant[i] == 0:
		return
	for h in _element_hosts[i]:
		var host := _hosts[h]
		if host == null:
			continue
		_hosts[h] = null
		for e in _host_elements[h]:
			if _dormant[e] == 1:
				_activate(e)
		if is_instance_valid(host):
			host_removed.emit(global_transform * _local_bounds(host, global_transform.affine_inverse()))
		if _host_is_roof[h]:
			building.remove_roof()
		elif is_instance_valid(host):
			host.get_parent().remove_child(host)
			host.queue_free()


## La pieza `i` pasa a tener su propio cuerpo (con sus celdas en pie y el material de la casa).
func _activate(i: int) -> void:
	_dormant[i] = 0
	if graph.alive[i] == 0:
		return
	var ready: StaticBody3D = _prepared.get(i)
	if ready != null:
		_prepared.erase(i)
		bodies[i] = ready
		ready.collision_layer = 1
		ready.visible = true
	else:
		_create_body(i)
	if is_busy_finishing:
		_fresh[i] = true
	_add_cover(i)
	if building != null:
		if graph.kinds[i] == StructureGraph.Kind.ROOF:
			building.add_roof_part(bodies[i])
		else:
			building.add_level_body(graph.levels[i], bodies[i])


func _add_cover(i: int) -> void:
	if graph.kinds[i] != StructureGraph.Kind.WALL or graph.oriented[i] == 1 or bodies[i] == null:
		return
	var box := graph.boxes[i]
	if box.size.y < COVER_MIN_HEIGHT or maxf(box.size.x, box.size.z) < COVER_MIN_WIDTH:
		return
	var volume := CoverVolume.new()
	volume.name = "CoverVolume"
	volume.box_size = box.size
	bodies[i].add_child(volume)
	volume.global_transform = global_transform * Transform3D(Basis.IDENTITY, box.get_center())
	cover_volume_added.emit(volume, "%s/%s" % [structure_id, graph.names[i]])


## JUG-307: de qué son los cascotes de la pieza `i`.
func element_look(i: int) -> DebrisLook:
	if not _looks.has(i):
		_looks[i] = DebrisLook.of(HouseSurfaces.surface_of(element_material(i)), element_color(i), graph.materials[i].material_id,
			_house_wall, _house_color, _element_patterns[i] if i < _element_patterns.size() else "")
	return _looks[i]


func element_material(i: int) -> Material:
	var source: Material = _element_materials[i] if i < _element_materials.size() else null
	return source if source != null else _material_for(graph.materials[i].color)


## Material de la malla `skin` de `body` (la primera con material si `skin` está vacío o no existe).
static func _material_named(body: Node, skin: String) -> Material:
	var first: Material = null
	for child in body.get_children():
		var mesh := child as MeshInstance3D
		if mesh == null or mesh.material_override == null:
			continue
		if not skin.is_empty() and str(mesh.name) == skin:
			return mesh.material_override
		if first == null:
			first = mesh.material_override
	return first


## Caja de las mallas de `body` en el marco de la casa (`to_local`: de mundo a casa).
static func _local_bounds(body: Node3D, to_local: Transform3D) -> AABB:
	var box := AABB()
	var first := true
	for child in body.get_children():
		var mesh := child as MeshInstance3D
		if mesh == null or mesh.mesh == null:
			continue
		var part := (to_local * mesh.global_transform) * mesh.get_aabb()
		box = part if first else box.merge(part)
		first = false
	return box


## Adornos de `holder` (solo dibujo). JUG-111: con las celdas del grafo que los sostienen (las de las
## piezas que tocan su caja); `falls`: caen con física al quedarse sin ellas (si no, se ocultan).
func _collect_decor(holder: Node, to_local: Transform3D, falls: bool) -> void:
	if holder == null:
		return
	for node in holder.find_children("*", "GeometryInstance3D", true, false):
		var decor := node as GeometryInstance3D
		_decor.append(decor)
		_decor_points.append(to_local * decor.global_transform.origin)
		var box: AABB = (to_local * decor.global_transform) * decor.get_aabb()
		var pairs := PackedInt32Array()
		var near := box.grow(0.1)
		for i in graph.element_count():
			if graph.alive[i] == 0 or not graph.world_box(i).intersects(near):
				continue
			for c in graph._contact_cells(i, box):
				pairs.append(i)
				pairs.append(c)
		_decor_cells.append(pairs)
		_decor_falls.append(1 if falls and not (decor is MultiMeshInstance3D) else 0)


## JUG-111: los adornos que se quedan sin la mayor parte de las celdas que los sostenían caen (los de una
## misma ventana, juntos) o se ocultan (`drop` falso: todos se ocultan, al volver a poner un daño guardado).
func _check_decor(drop: bool = true) -> void:
	var groups: Dictionary = {}
	for k in _decor.size():
		if _decor[k] == null:
			continue
		var pairs := _decor_cells[k]
		if pairs.is_empty():
			continue
		var standing := 0
		for n in range(0, pairs.size(), 2):
			var i := pairs[n]
			if graph.alive[i] == 1 and graph.cells[graph.cell_start[i] + pairs[n + 1]] == 1:
				standing += 1
		if standing * 2 > pairs.size() * DECOR_HOLD:
			continue
		var decor := _decor[k]
		_decor[k] = null
		if not is_instance_valid(decor):
			continue
		if _decor_falls[k] == 0 or not drop:
			decor.visible = false
			continue
		# Los de la misma ventana (a menos de un metro y medio, en el mismo sitio de la rejilla), juntos.
		var key := Vector3i((_decor_points[k] / 1.5).floor())
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(decor)
	for key in groups:
		decor_fell.emit(groups[key])


## JUG-112 (D303): daño de la casa para guardarlo en el mapa: piezas que ya no están y celdas arrancadas
## de las demás (índices en base64). `origin` y `elements` comprueban al cargar que es la misma casa.
func capture_damage() -> Dictionary:
	var dead: Array = []
	var holes: Dictionary = {}
	for i in graph.element_count():
		if graph.alive[i] == 0:
			dead.append(i)
			continue
		var gone := PackedInt32Array()
		var start := graph.cell_start[i]
		for c in graph.cell_count(i):
			if graph.cells[start + c] == 0:
				gone.append(c)
		if not gone.is_empty():
			holes[str(i)] = MapData.encode_bytes(gone.to_byte_array())
	var at := global_transform.origin
	return {"elements": graph.element_count(), "origin": [at.x, at.y, at.z], "dead": dead, "holes": holes}


## JUG-112: vuelve a poner un daño guardado (capture_damage) sin explosiones: quita las piezas y las celdas,
## redibuja y oculta los adornos sin pared. Lo que cayó ya está guardado como escombro. Devuelve si lo
## puso (no, si la casa cambió en el editor: otro número de piezas o se movió).
func restore_damage(data: Dictionary) -> bool:
	var origin: Array = data.get("origin", [])
	if int(data.get("elements", -1)) != graph.element_count() or origin.size() != 3 \
			or Vector3(float(origin[0]), float(origin[1]), float(origin[2])).distance_to(global_transform.origin) > 0.05:
		return false
	var count := graph.element_count()
	for entry: Variant in data.get("dead", []):
		var i := int(entry)
		if i < 0 or i >= count or graph.alive[i] == 0:
			continue
		_wake(i)
		_hide_decor_near(graph.world_box(i))
		graph.remove(i)
		_drop_body(i)
	var holes: Dictionary = data.get("holes", {})
	for key: Variant in holes:
		var i := int(key)
		if i < 0 or i >= count or graph.alive[i] == 0:
			continue
		var list := Marshalls.base64_to_raw(str(holes[key])).to_int32_array()
		_wake(i)
		var broken := graph.remove_cells(i, list)
		for j: int in graph.last_removed.keys() + graph.last_detached.keys():
			_wake(j)
			if graph.alive[j] == 1 and not broken.has(j):
				_rebuild(j)
		for j in broken:
			_wake(j)
			_hide_decor_near(graph.world_box(j))
			_drop_body(j)
	_check_decor(false)
	return true


## JUG-309: `node` y lo que cuelga de él dejan de ser adornos y no se ven más.
func forget_decor(node: Node3D) -> void:
	for k in _decor.size():
		if _decor[k] != null and is_instance_valid(_decor[k]) and node.is_ancestor_of(_decor[k]):
			_decor[k] = null
	node.visible = false


## Adornos que siguen en su sitio (pruebas).
func decor_standing() -> int:
	var total := 0
	for decor in _decor:
		total += 1 if decor != null else 0
	return total


## Oculta los adornos cuyo centro cae en `box` (marco de la casa), algo agrandada.
func _hide_decor_near(box: AABB) -> void:
	var grown := box.grow(0.3)
	for k in _decor.size():
		if _decor[k] != null and grown.has_point(_decor_points[k]):
			if is_instance_valid(_decor[k]):
				_decor[k].visible = false
			_decor[k] = null


func _removed_bounds(i: int, removed: PackedInt32Array) -> AABB:
	var box := graph.cell_box(i, removed[0])
	for c in removed:
		box = box.merge(graph.cell_box(i, c))
	return box


func _drop_body(i: int) -> void:
	if bodies[i] == null:
		return
	# Fuera del mundo ya (queue_free lo quitaría al final del cuadro y en este mismo paso aún chocaría).
	remove_child(bodies[i])
	bodies[i].queue_free()
	bodies[i] = null
	meshes[i] = null


func _material_for(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.95
		_materials[color] = material
	return _materials[color]
