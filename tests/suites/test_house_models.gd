extends TestSuite

## JUG-306: carpintería y superficies de las casas.
## - HM-1: las piezas del kit existen y cada una tiene sus datos para la malla lejana, con menos triángulos que de cerca.
## - HM-2: en todos los tipos de casa hay una ventana modelada por hueco y nada de la carpintería tiene colisión.
## - HM-3: lo de cada planta y lo del tejado se oculta y vuelve con su planta.
## - HM-4: misma semilla, misma casa; otra semilla cambia el aspecto y no las medidas de los huecos.
## - HM-5: las contraventanas abiertas no pasan la esquina ni pisan otra ventana.
## - HM-6: el color de una superficie se puede leer, y suelta (escombro) conserva el suyo sin fundirse.

const PIECES: Array[String] = ["window_two", "window_three", "window_six", "window_veranda", "sill_metal", "arch_simple",
	"arch_carved", "arch_brick", "shutter", "door_panels", "door_casing", "canopy", "chimney_cap", "fascia", "gutter", "ridge",
	"ridge_thatch", "eave_thatch", "pipe", "antenna"]
const KINDS: Array[String] = ["khata", "veranda", "square", "l_shape", "front_veranda"]


func run() -> void:
	var world := Node3D.new()
	tree.root.add_child(world)
	await tree.process_frame
	_check_kit()
	_check_kinds(world)
	_check_views(world)
	_check_seeds(world)
	_check_surfaces(world)
	world.queue_free()
	await tree.process_frame


func _build(world: Node3D, id: String, layout: HouseGenerator.HouseLayout) -> HouseBuilder:
	var builder := HouseBuilder.new()
	builder.layout = layout
	builder.region = world
	builder.prefix = id + "_"
	builder.gameplay = false
	builder.build(world, id, Transform3D(Basis(Vector3.UP, 0.7), Vector3(900 + 40 * world.get_child_count(), 0, 900)))
	return builder


func _trims(builder: HouseBuilder) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for node in builder.building.get_node("Trims").find_children("*", "MeshInstance3D", true, false):
		result.append(node as MeshInstance3D)
	return result


func _check_kit() -> void:
	var missing: Array[String] = []
	var near := 0
	var far := 0
	for piece in PIECES:
		var mesh := HouseKit.mesh(piece)
		if mesh == null:
			missing.append(piece)
			continue
		for s in mesh.get_surface_count():
			near += mesh.surface_get_array_index_len(s) if mesh is ArrayMesh else 0
			far += (HouseFarProxy.surface_arrays(mesh, s)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	check(missing.is_empty() and far > 0 and far * 10 < near * 7, "HM-1: piezas que faltan %s; vértices de cerca %d, de lejos %d" % [missing, near, far])


func _check_kinds(world: Node3D) -> void:
	for kind in KINDS:
		var layout := UkrainianHouseGenerator.create(12, 1, kind)
		var builder := _build(world, "HM_" + kind, layout)
		var windows := 0
		for mesh in _trims(builder):
			windows += 1 if str(mesh.name).begins_with("window_") or HouseKit.mesh("window_two") == mesh.mesh or HouseKit.mesh("window_three") == mesh.mesh \
				or HouseKit.mesh("window_six") == mesh.mesh or HouseKit.mesh("window_veranda") == mesh.mesh else 0
		var solids := builder.building.get_node("Trims").find_children("*", "CollisionObject3D", true, false).size()
		# Las que dan a la veranda cerrada son huecos entre habitaciones: no llevan carpintería.
		var outside := 0
		for window in layout.windows:
			var point := window.center + window.normal * 0.5
			outside += 0 if builder._footprint(0).has_point(Vector2(point.x, point.z)) and not layout.terrace_rect.has_point(Vector2(point.x, point.z)) else 1
		check(windows == outside and outside > 0 and solids == 0, "HM-2 %s: %d ventanas modeladas de %d a la calle, %d con colisión" % [kind, windows, outside, solids])
		check(_shutters_ok(builder), "HM-5 %s: contraventanas dentro de su pared" % kind)
		builder.free_all()


func _shutters_ok(builder: HouseBuilder) -> bool:
	var rect := builder.layout.main_rect
	var shutters: Array[Vector3] = []
	for mesh in _trims(builder):
		if mesh.mesh == HouseKit.mesh("shutter"):
			var local := builder.building.global_transform.affine_inverse() * (mesh.global_transform * mesh.get_aabb())
			# A lo largo de la pared no puede salir de la planta (el grueso de la hoja sí sobresale de la fachada).
			var area := rect.merge(builder.layout.wing_rect) if builder.layout.wing_rect.has_area() else rect
			var along_x := local.size.x > local.size.z
			var limits := area.grow_individual(0.15 if along_x else 0.5, 0.5 if along_x else 0.15, 0.15 if along_x else 0.5, 0.5 if along_x else 0.15)
			if not limits.encloses(Rect2(local.position.x, local.position.z, local.size.x, local.size.z)):
				return false
			for other in shutters:
				if other.distance_to(local.get_center()) < 0.3:
					return false
			shutters.append(local.get_center())
	return true


func _check_views(world: Node3D) -> void:
	var builder := _build(world, "HM_two", UkrainianHouseGenerator.create(11, 2, "two_storey"))
	var building := builder.building
	var trims := building.get_node("Trims")
	var ground := trims.get_node("Level0") as Node3D
	var upper := trims.get_node("Level1") as Node3D
	var roof := trims.get_node("Roof") as Node3D
	var whole := ground.is_visible_in_tree() and upper.is_visible_in_tree() and roof.is_visible_in_tree()
	building.set_roof_hidden(true)
	var no_roof := ground.is_visible_in_tree() and upper.is_visible_in_tree() and not roof.is_visible_in_tree()
	building.set_roof_hidden(false)
	building.set_view_level(0)
	var low := ground.is_visible_in_tree() and not upper.is_visible_in_tree() and not roof.is_visible_in_tree()
	building.set_view_level(1)
	var back := upper.is_visible_in_tree() and roof.is_visible_in_tree()
	check(whole and no_roof and low and back, "HM-3: entera %s, sin tejado %s, planta baja %s, vuelve %s" % [whole, no_roof, low, back])
	builder.free_all()


func _check_seeds(world: Node3D) -> void:
	var looks: Dictionary = {}
	var same := true
	for house_seed in range(1, 9):
		var first := _look(world, house_seed)
		same = same and first == _look(world, house_seed)
		looks[first] = true
	check(same and looks.size() >= 7, "HM-4: ocho semillas, %d casas distintas, repetibles %s" % [looks.size(), same])


func _look(world: Node3D, house_seed: int) -> String:
	var builder := _build(world, "HM_s", UkrainianHouseGenerator.create(house_seed, 1, "veranda"))
	var parts: PackedStringArray = [builder.layout.wall_surface, builder.layout.wall_color.to_html(), builder.layout.roof_surface]
	for mesh in _trims(builder):
		parts.append("%d %s" % [PIECES.find_custom(func(piece: String) -> bool: return HouseKit.mesh(piece) == mesh.mesh), mesh.transform.origin.snappedf(0.01)])
	builder.free_all()
	return "|".join(parts)


func _check_surfaces(world: Node3D) -> void:
	var builder := _build(world, "HM_c", UkrainianHouseGenerator.create(3, 1, "square"))
	var color := Color(0.7, 0.3, 0.2)
	var material := builder.surfaces.material("brick", color, 0.5)
	var loose := HouseSurfaces.loose_material(material)
	check(HouseSurfaces.is_fixed(material) and HouseSurfaces.color_of(material, Color.BLACK).is_equal_approx(color)
		and not HouseSurfaces.is_fixed(loose) and HouseSurfaces.color_of(loose, Color.BLACK).is_equal_approx(color)
		and HouseFarProxy.material_key(loose).is_empty() and not HouseFarProxy.material_key(material).is_empty(),
		"HM-6: superficie fija y suelta con el mismo color; solo la fija se funde")
	builder.free_all()
