class_name HouseFarProxy
extends Node3D

## JUG-189: sustituto lejano de una casa (solo dibujo). Una casa son ~250 mallas (paredes, forjados, muebles,
## molduras, techo…), cada una una llamada de dibujo y otra por cada pasada de sombras; con 100 casas a la
## vista, 16 000 llamadas. El sustituto funde en una o dos mallas las que están a la vista, con una superficie
## por grupo de material:
## - materiales lisos (StandardMaterial3D sin texturas, solo cambian color y rugosidad): una superficie por
##   rugosidad con el color en los vértices (sRGB, como el albedo);
## - materiales sin texturas que no son lisos (vidrios transparentes, caras dobles) y texturas triplanares en
##   el espacio del mundo (TextureLibrary): una superficie por material (se ven igual fundidas, porque no
##   dependen del nodo);
## - lo demás (triplanares del objeto como SurfacePatterns, sombreadores propios) no se funde: se sigue
##   dibujando la pieza a cualquier distancia.
## Es la misma geometría con el mismo aspecto, así que el cambio no se nota: las piezas fundidas se dibujan
## hasta SWITCH_DISTANCE de la cámara y el sustituto desde ahí (HLOD de Godot: `visibility_parent` de cada
## pieza apunta a su sustituto, que tiene `visibility_range_begin`; las piezas y el sustituto cambian a la vez,
## sin huecos ni dobles). Las sombras siguen la misma regla.
## Las piezas siguen siendo las que chocan, tapan balas y se rompen: el sustituto no tiene colisión ni lógica.
## Se rehace solo (REBUILD_DELAY después del último cambio, con un tope de tiempo por cuadro para todas las
## casas) cuando cambia lo que se ve: una pieza fundida sale del árbol o cambia de visibilidad (techo oculto
## al entrar soldados, plantas ocultas, adornos que caen, muebles que salen despedidos), una malla vigilada
## aparece, DestructibleStructure avisa `appearance_changed` (piezas despiertas, agujeros) o el edificio
## cambia su grafo (puertas que caen). Mientras tanto se oculta y se dibujan las piezas (un sustituto oculto
## no cuenta para sus dependientes: Node3D.visibility_parent).

const NODE_NAME: String = "FarProxy"
const ARRAYS_META: StringName = &"far_proxy_arrays"
## Distancia de la cámara (al centro del sustituto) desde la que se dibuja el sustituto (m).
const SWITCH_DISTANCE: float = 50.0
## Histéresis del cambio (m), para que no parpadee justo en el límite.
const SWITCH_MARGIN: float = 4.0
## Espera tras el último cambio antes de rehacer (s): más que la caída de una puerta (0,35 s). JUG-328: 1 → 3: en un bombardeo
## se rehacía entre explosión y explosión (unos 10 ms cada vez).
const REBUILD_DELAY: float = 3.0
## La primera vez (al cargar) no hay nada que esperar.
const FIRST_DELAY: float = 1.0
## Tiempo de rehacer sustitutos por cuadro, entre todas las casas (µs).
const FRAME_BUDGET_USEC: int = 4000
## Propiedades que pueden cambiar en un material «liso».
const PLAIN_FREE: Array[String] = ["albedo_color", "roughness", "resource_name", "resource_local_to_scene",
	"resource_path", "resource_scene_unique_id", "script"]

## Sin sustitutos (medidas A/B: tools/measure_house_draw.gd --no-proxy).
static var disabled: bool = false
## Clave de grupo por material (instance id → «p<rugosidad>», «m<id>» o "" si no se funde).
static var _keys: Dictionary = {}
static var _plain_reference: StandardMaterial3D
static var _plain_materials: Dictionary = {}
static var _unit_vertices: PackedVector3Array
static var _unit_normals: PackedVector3Array
static var _budget_frame: int = -1
static var _budget_used: int = 0

## Veces que se rehízo y mallas fundidas la última vez (pruebas y medidas).
var rebuilds: int = 0
var merged_count: int = 0
var hidden_count: int = 0
var mirrored_count: int = 0
var last_rebuild_usec: int = 0
var _bodies: Array = []
var _roots: Array[Node] = []
var _watched: Array[MeshInstance3D] = []
var _members: Array[MeshInstance3D] = []
var _parts: Array[MeshInstance3D] = []
var _pending: bool = true
var _due_msec: int = 0


## Pone el sustituto de `building` (hijo suyo, en su marco). `bodies`: los cuerpos de la casa fuera del
## edificio (HouseBuilder.bodies; se mira el mismo arreglo, así que valen los que se añadan después).
static func attach(building: Building, bodies: Array) -> HouseFarProxy:
	if disabled:
		return null
	var proxy := HouseFarProxy.new()
	proxy.name = NODE_NAME
	proxy._bodies = bodies
	proxy._roots.append(building)
	building.add_child(proxy)
	building.graph_changed.connect(proxy._on_graph_changed)
	return proxy


## El sustituto de `building` (null si no tiene).
static func of(building: Node) -> HouseFarProxy:
	return building.get_node_or_null(NODE_NAME) as HouseFarProxy if building != null else null


## Añade otra raíz cuyas mallas son de la casa (DestructibleStructure: las piezas despiertas).
func add_source(node: Node) -> void:
	if _roots.has(node):
		return
	_roots.append(node)
	if node.has_signal(&"appearance_changed"):
		node.connect(&"appearance_changed", invalidate)
	invalidate()


## Algo de lo que se ve cambió: se dibujan las piezas y se rehace más tarde.
func invalidate() -> void:
	for part in _parts:
		if is_instance_valid(part):
			part.visible = false
	_drop_job()
	_pending = true
	_due_msec = Time.get_ticks_msec() + int((REBUILD_DELAY if rebuilds > 0 else FIRST_DELAY) * 1000.0)
	set_process(true)


func is_active() -> bool:
	return not _pending and not _parts.is_empty()


func parts() -> Array[MeshInstance3D]:
	return _parts


func _ready() -> void:
	set_process(_pending)


func _process(_delta: float) -> void:
	if not _pending or Time.get_ticks_msec() < _due_msec:
		return
	var frame := Engine.get_process_frames()
	if frame != _budget_frame:
		_budget_frame = frame
		_budget_used = 0
	if _budget_used >= FRAME_BUDGET_USEC:
		return
	var start := Time.get_ticks_usec()
	if _job.is_empty():
		_begin()
	if not _job.is_empty():
		_advance(start + FRAME_BUDGET_USEC - _budget_used)
	_budget_used += Time.get_ticks_usec() - start


func _on_graph_changed(_revision: int) -> void:
	invalidate()


## Al salir del árbol (casa quitada o movida en el creador) las piezas sueltan su padre de visibilidad: el
## sustituto ya no está para ellas. Al volver, se rehace.
func _exit_tree() -> void:
	for mesh in _members:
		if is_instance_valid(mesh):
			mesh.visibility_parent = NodePath()
	_members.clear()


func _enter_tree() -> void:
	if rebuilds > 0:
		invalidate()


## Una malla vigilada sale del árbol (rota, caída, despedida): suelta su padre de visibilidad (el camino
## relativo no valdría donde vuelva a entrar, por ejemplo como escombro) y se rehace.
func _on_mesh_exiting(mesh: MeshInstance3D) -> void:
	if is_instance_valid(mesh) and not mesh.visibility_parent.is_empty():
		mesh.visibility_parent = NodePath()
	if is_inside_tree() and not is_queued_for_deletion():
		invalidate()


## Vuelve a fundir las mallas que se ven ahora, de una vez.
func rebuild() -> void:
	_drop_job()
	_begin()
	if not _job.is_empty():
		_advance(0)


## JUG-328: fundido a medio hacer (vacío: ninguno). Una casa grande son unos 40 ms: se hace de a FRAME_BUDGET_USEC por cuadro
## y el sustituto aparece recién al final, entero. Si algo cambia en el medio, `invalidate` lo tira.
var _job: Dictionary = {}


func _drop_job() -> void:
	if _job.is_empty():
		return
	for part: Variant in (_job["meshes"] as Dictionary).values():
		if is_instance_valid(part) and not (part as Node).is_inside_tree():
			(part as Node).free()
	_job = {}


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_drop_job()


## Suelta el sustituto anterior y anota qué mallas hay que fundir.
func _begin() -> void:
	var start := Time.get_ticks_usec()
	for mesh in _watched:
		if is_instance_valid(mesh):
			mesh.visibility_changed.disconnect(invalidate)
			mesh.tree_exiting.disconnect(_on_mesh_exiting.bind(mesh))
	_watched.clear()
	for part in _parts:
		if is_instance_valid(part):
			remove_child(part)
			part.queue_free()
	_parts.clear()
	var previous := _members
	_members = []
	for mesh in previous:
		if is_instance_valid(mesh):
			mesh.visibility_parent = NodePath()
	if not is_inside_tree():
		_pending = false
		set_process(false)
		return
	var candidates := _candidates()
	if _is_preview():
		# Vista previa del creador (el fantasma que sigue al ratón): sin sustituto ni vigilancia.
		candidates.clear()
	hidden_count = 0
	mirrored_count = 0
	for mesh in candidates:
		mesh.visibility_changed.connect(invalidate)
		mesh.tree_exiting.connect(_on_mesh_exiting.bind(mesh))
		_watched.append(mesh)
	_job = {"candidates": candidates, "next": 0, "groups": {}, "built": 0, "meshes": {}, "linked": 0,
		"spent": Time.get_ticks_usec() - start}


## Sigue el fundido hasta `until` (µs; 0: hasta terminar).
func _advance(until: int) -> void:
	var start := Time.get_ticks_usec()
	var candidates: Array[MeshInstance3D] = _job["candidates"]
	var groups: Dictionary = _job["groups"]
	var meshes: Dictionary = _job["meshes"]
	var to_local := global_transform.affine_inverse()
	while int(_job["next"]) < candidates.size():
		if until > 0 and Time.get_ticks_usec() >= until:
			_job["spent"] += Time.get_ticks_usec() - start
			return
		var mesh := candidates[_job["next"]]
		_job["next"] += 1
		if not mesh.is_visible_in_tree():
			hidden_count += 1
			continue
		if not _mergeable(mesh):
			continue
		var xform := to_local * mesh.global_transform
		if xform.basis.determinant() <= 0.0:
			if not (mesh.mesh is BoxMesh):
				mirrored_count += 1
				continue
			# Una caja reflejada es la misma caja: se invierte un eje para no dar la vuelta a las caras.
			xform.basis.x = -xform.basis.x
		var bucket := "%d|%d" % [mesh.cast_shadow, mesh.layers]
		for s in _surface_count(mesh.mesh):
			var material := mesh.get_active_material(s)
			var key: String = _keys[material.get_instance_id()]
			var group: Dictionary = groups.get(bucket + "|" + key, {})
			if group.is_empty():
				group = {"bucket": bucket, "key": key, "material": material, "shadow": mesh.cast_shadow, "layers": mesh.layers,
					"v": [], "n": [], "c": [], "count": 0}
				groups[bucket + "|" + key] = group
			var added := _append_surface(mesh.mesh, s, xform, group)
			if key.begins_with("p") and added > 0:
				var colors := PackedColorArray()
				colors.resize(added)
				colors.fill((material as StandardMaterial3D).albedo_color)
				(group["c"] as Array).append(colors)
		_members.append(mesh)
	# Una malla por cubo (sombra y capas): cada pieza depende de la de su cubo.
	var keys := groups.keys()
	while int(_job["built"]) < keys.size():
		if until > 0 and Time.get_ticks_usec() >= until:
			_job["spent"] += Time.get_ticks_usec() - start
			return
		var group: Dictionary = groups[keys[_job["built"]]]
		_job["built"] += 1
		if int(group["count"]) == 0:
			continue
		var bucket: String = group["bucket"]
		if not meshes.has(bucket):
			var part := MeshInstance3D.new()
			part.name = "Part%d" % meshes.size()
			part.cast_shadow = group["shadow"]
			part.layers = group["layers"]
			part.visibility_range_begin = SWITCH_DISTANCE
			part.visibility_range_begin_margin = SWITCH_MARGIN
			part.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			part.mesh = ArrayMesh.new()
			meshes[bucket] = part
		var array_mesh := (meshes[bucket] as MeshInstance3D).mesh as ArrayMesh
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _joined_vectors(group["v"])
		arrays[Mesh.ARRAY_NORMAL] = _joined_vectors(group["n"])
		var key: String = group["key"]
		var surface_material: Material = group["material"]
		if key.begins_with("p"):
			var colors := PackedColorArray()
			for chunk: PackedColorArray in group["c"]:
				colors.append_array(chunk)
			arrays[Mesh.ARRAY_COLOR] = colors
			surface_material = _plain_material((group["material"] as StandardMaterial3D).roughness)
		array_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		array_mesh.surface_set_material(array_mesh.get_surface_count() - 1, surface_material)
	# Ocultos mientras se atan las piezas (un sustituto oculto no cuenta para sus dependientes).
	if _parts.is_empty():
		for bucket: String in meshes:
			var part: MeshInstance3D = meshes[bucket]
			part.visible = false
			add_child(part)
			_parts.append(part)
	while int(_job["linked"]) < _members.size():
		if until > 0 and Time.get_ticks_usec() >= until:
			_job["spent"] += Time.get_ticks_usec() - start
			return
		var mesh := _members[_job["linked"]]
		_job["linked"] += 1
		var part: MeshInstance3D = meshes.get("%d|%d" % [mesh.cast_shadow, mesh.layers])
		if part != null:
			mesh.visibility_parent = mesh.get_path_to(part)
	for part in _parts:
		part.visible = true
	_pending = false
	set_process(false)
	merged_count = _members.size()
	rebuilds += 1
	last_rebuild_usec = int(_job["spent"]) + Time.get_ticks_usec() - start
	_job = {}


## Una casa cuyos cuerpos no tienen capa de colisión es una vista previa (el creador se la quita a su
## fantasma, con materiales transparentes propios): no se funde.
func _is_preview() -> bool:
	for body: Variant in _bodies:
		if is_instance_valid(body) and body is CollisionObject3D:
			return (body as CollisionObject3D).collision_layer == 0
	return false


## Mallas de la casa (sin repetir y sin las del propio sustituto).
func _candidates() -> Array[MeshInstance3D]:
	var seen: Dictionary = {}
	var result: Array[MeshInstance3D] = []
	for body: Variant in _bodies:
		if not is_instance_valid(body) or not (body as Node).is_inside_tree():
			continue
		for child in (body as Node).get_children():
			var mesh := child as MeshInstance3D
			if mesh != null and not seen.has(mesh):
				seen[mesh] = true
				result.append(mesh)
	for root in _roots:
		if not is_instance_valid(root) or not root.is_inside_tree():
			continue
		for node in root.find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			if seen.has(mesh) or mesh.get_parent() == self:
				continue
			seen[mesh] = true
			result.append(mesh)
	return result


## Si la malla se puede fundir: triángulos, todas sus superficies con material fundible, sin rangos de vista
## ni transparencia propios y sin otro padre de visibilidad.
func _mergeable(mesh: MeshInstance3D) -> bool:
	if mesh.mesh == null or _surface_count(mesh.mesh) == 0 or mesh.transparency > 0.0:
		return false
	if mesh.visibility_range_begin > 0.0 or mesh.visibility_range_end > 0.0 or not mesh.skeleton.is_empty() and mesh.skin != null:
		return false
	if not mesh.visibility_parent.is_empty():
		var target := mesh.get_node_or_null(mesh.visibility_parent)
		if target != null and target.get_parent() != self:
			return false
	if mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		return false
	for s in _surface_count(mesh.mesh):
		if not _is_triangles(mesh.mesh, s):
			return false
		var material := mesh.get_active_material(s)
		if material == null or material_key(material).is_empty():
			return false
	return true


## Superficies de la malla. Las primitivas tienen una (preguntárselo las genera ya, antes de dibujarlas).
static func _surface_count(mesh: Mesh) -> int:
	return 1 if mesh is PrimitiveMesh else mesh.get_surface_count()


## Superficie de triángulos: ArrayMesh que lo dice, o una de las primitivas de cajas, cilindros y demás.
static func _is_triangles(mesh: Mesh, s: int) -> bool:
	if mesh is ArrayMesh:
		return (mesh as ArrayMesh).surface_get_primitive_type(s) == Mesh.PRIMITIVE_TRIANGLES
	return mesh is BoxMesh or mesh is CylinderMesh or mesh is SphereMesh or mesh is PrismMesh or mesh is PlaneMesh 		or mesh is CapsuleMesh


## Grupo de un material: «p<rugosidad>» (liso y opaco: va con el color en los vértices), «m<id>» (sin
## texturas, o triplanar del mundo: se funde tal cual, con su material) o "" (no se funde: texturas que
## dependen del nodo, carteles, desvanecido por distancia, sombreadores propios).
static func material_key(material: Material) -> String:
	var id := material.get_instance_id()
	if _keys.has(id):
		return _keys[id]
	var key := ""
	# JUG-306: las superficies de la casa se proyectan en el marco de la casa: fundidas se ven igual.
	if HouseSurfaces.is_fixed(material):
		key = "m%d" % id
	var base := material as BaseMaterial3D
	if base != null and not base.vertex_color_use_as_albedo and material.next_pass == null 			and base.billboard_mode == BaseMaterial3D.BILLBOARD_DISABLED and not base.fixed_size and not base.use_point_size 			and base.distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_DISABLED:
		var textured := false
		for t in BaseMaterial3D.TEXTURE_MAX:
			if base.get_texture(t) != null:
				textured = true
				break
		if not textured and base.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and material.get_class() == "StandardMaterial3D" 				and _is_plain(material as StandardMaterial3D):
			key = "p%.3f" % base.roughness
		elif not textured:
			# Sin texturas (vidrios, superficies de dos caras): nada depende del nodo; se funde con su material.
			key = "m%d" % id
		elif base.uv1_triplanar and base.uv1_world_triplanar and not base.detail_enabled and not base.ao_on_uv2 				and not base.emission_on_uv2 and not base.uv2_triplanar:
			key = "m%d" % id
	_keys[id] = key
	return key


static func _is_plain(material: StandardMaterial3D) -> bool:
	if _plain_reference == null:
		_plain_reference = StandardMaterial3D.new()
	for property in material.get_property_list():
		if (int(property["usage"]) & PROPERTY_USAGE_STORAGE) == 0:
			continue
		var property_name: String = property["name"]
		if PLAIN_FREE.has(property_name):
			continue
		if material.get(property_name) != _plain_reference.get(property_name):
			return false
	return true


## Material de las superficies lisas fundidas (compartido por rugosidad): el color sale de los vértices.
static func _plain_material(roughness: float) -> StandardMaterial3D:
	var key := snappedf(roughness, 0.001)
	if not _plain_materials.has(key):
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = roughness
		_plain_materials[key] = material
	return _plain_materials[key]


## Datos de la superficie `s`: los que guardó quien hizo la malla (`remember_arrays`) o, si no, los que
## devuelve el servidor (leerlos de la tarjeta gráfica es lento: se guardan para la próxima vez).
static func surface_arrays(mesh: Mesh, s: int) -> Array:
	var cached: Array = mesh.get_meta(ARRAYS_META, [])
	if s < cached.size() and cached[s] is Array:
		return cached[s]
	var arrays := without_indices(mesh.surface_get_arrays(s))
	if cached.size() <= s:
		cached.resize(s + 1)
	cached[s] = arrays
	mesh.set_meta(ARRAYS_META, cached)
	return arrays


## JUG-306: los triángulos sin índices, una sola vez por malla: hacerlo en cada fundido de una casa con carpintería del
## kit costaba 8 ms por casa dañada.
static func without_indices(arrays: Array) -> Array:
	if arrays.size() <= Mesh.ARRAY_INDEX or arrays[Mesh.ARRAY_VERTEX] == null or arrays[Mesh.ARRAY_INDEX] == null:
		return arrays
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if indices.is_empty():
		return arrays
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var flat_v := PackedVector3Array()
	var flat_n := PackedVector3Array()
	flat_v.resize(indices.size())
	flat_n.resize(indices.size())
	flat_n.fill(Vector3.UP)
	for k in indices.size():
		flat_v[k] = vertices[indices[k]]
		if normals.size() == vertices.size():
			flat_n[k] = normals[indices[k]]
	var result := []
	result.resize(Mesh.ARRAY_MAX)
	result[Mesh.ARRAY_VERTEX] = flat_v
	result[Mesh.ARRAY_NORMAL] = flat_n
	return result


## Guarda en `mesh` los datos de su superficie 0 (quien arma una ArrayMesh en el juego: así el sustituto no
## tiene que leerla de la tarjeta gráfica).
static func remember_arrays(mesh: ArrayMesh, arrays: Array) -> void:
	mesh.set_meta(ARRAYS_META, [arrays])


static func _joined_vectors(chunks: Array) -> PackedVector3Array:
	var result := PackedVector3Array()
	for chunk: PackedVector3Array in chunks:
		result.append_array(chunk)
	return result


## Añade al grupo los triángulos de la superficie `s` (sin índices), en el marco del sustituto; devuelve
## cuántos vértices. Las cajas se arman sin leer la malla (es lo mismo que genera BoxMesh sin subdivisiones).
static func _append_surface(mesh: Mesh, s: int, xform: Transform3D, group: Dictionary) -> int:
	var normal_xform := Transform3D(xform.basis.inverse().transposed(), Vector3.ZERO)
	var box := mesh as BoxMesh
	if box != null and box.subdivide_width == 0 and box.subdivide_height == 0 and box.subdivide_depth == 0:
		if _unit_vertices.is_empty():
			var tool := DestructibleStructure.MeshData.new()
			DestructibleStructure.append_box(tool, Vector3.ZERO, Vector3.ONE)
			_unit_vertices = tool.vertices
			_unit_normals = tool.normals
		(group["v"] as Array).append((xform * Transform3D(Basis.from_scale(box.size), Vector3.ZERO)) * _unit_vertices)
		(group["n"] as Array).append(normal_xform * _unit_normals)
		group["count"] = int(group["count"]) + _unit_vertices.size()
		return _unit_vertices.size()
	var arrays := surface_arrays(mesh, s)
	if arrays.size() <= Mesh.ARRAY_INDEX or arrays[Mesh.ARRAY_VERTEX] == null:
		push_warning("HouseFarProxy: superficie sin vértices en %s" % mesh)
		return 0
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	if normals.size() != vertices.size():
		normals.resize(vertices.size())
		normals.fill(Vector3.UP)
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if not indices.is_empty():
		var flat_v := PackedVector3Array()
		var flat_n := PackedVector3Array()
		flat_v.resize(indices.size())
		flat_n.resize(indices.size())
		for k in indices.size():
			flat_v[k] = vertices[indices[k]]
			flat_n[k] = normals[indices[k]]
		vertices = flat_v
		normals = flat_n
	(group["v"] as Array).append(xform * vertices)
	(group["n"] as Array).append(normal_xform * normals)
	group["count"] = int(group["count"]) + vertices.size()
	return vertices.size()
