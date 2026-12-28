extends TestSuite

## JUG-307: cascotes del tamaño y el color de lo que se rompió.
## - DL-1: cada clase de pared da sus cascotes; los tabiques, los de la fachada.
## - DL-2: un cascote o un trozo chico de ladrillo nunca pasa del tamaño de un ladrillo de la textura.
## - DL-3: tras una explosión contra una casa de ladrillo, los ladrillos enteros miden lo mismo que los de la textura y llevan
##   el color de la pared.
## - DL-4: el material se guarda con el campo y vuelve igual; un mapa de antes (sin él) también se lee.

const WALL: Color = Color(0.6, 0.3, 0.22)


func run() -> void:
	_check_kinds()
	_check_sizes()
	await _check_house()


func _look(surface: String, wall: String, material_id: String = "brick") -> DebrisLook:
	return DebrisLook.of(surface, WALL, material_id, wall, WALL)


func _check_kinds() -> void:
	var brick := _look("brick", "brick")
	var inner := _look("limewash", "brick", "partition")
	check(brick.kind == DebrisLook.Kind.BRICK and brick.core.is_equal_approx(HouseSurfaces.aged("brick", WALL))
		and inner.kind == DebrisLook.Kind.BRICK and inner.core.is_equal_approx(brick.core), "DL-1: ladrillo, por fuera y en los tabiques")
	check(_look("limewash", "limewash").kind == DebrisLook.Kind.LUMP and _look("boards", "boards").kind == DebrisLook.Kind.WOOD
		and _look("plaster", "plaster").kind == DebrisLook.Kind.BRICK and not _look("plaster", "plaster").core.is_equal_approx(WALL)
		and _look("slate", "brick", "timber_roof").kind == DebrisLook.Kind.SLATE and _look("", "", "concrete_wall").kind == DebrisLook.Kind.LUMP,
		"DL-1: adobe, tablas, revoque con ladrillo debajo, pizarra y hormigón")


func _check_sizes() -> void:
	var look := _look("brick", "brick")
	var limit := DebrisLook.BRICK_SIZE + Vector3.ONE * 0.001
	var largest := Vector3.ZERO
	for k in 200:
		largest = largest.max(look.piece(randf_range(0.04, 0.2)))
	var boxes := 0
	for k in 20:
		for entry: Array in look.layout(Vector3.ONE * 0.24):
			largest = largest.max(entry[1])
			boxes += 1
	check(largest.x <= limit.x and largest.y <= limit.y and largest.z <= limit.z and boxes >= 40,
		"DL-2: el mayor mide %s (ladrillo %s); %d ladrillos en 20 trozos" % [largest, DebrisLook.BRICK_SIZE, boxes])


func _check_house() -> void:
	var world := Node3D.new()
	tree.root.add_child(world)
	await tree.process_frame
	var service := StructureService.new()
	world.add_child(service)
	service.setup(null, world)
	var builder := HouseBuilder.new()
	builder.layout = UkrainianHouseGenerator.create(4, 1, "l_shape")
	builder.region = world
	builder.prefix = "DL_"
	builder.gameplay = false
	builder.build(world, "DL", Transform3D(Basis.IDENTITY, Vector3(1400, 0, 1400)))
	service.add_built_house(builder)
	var rect := builder.layout.main_rect
	service.blast(Vector3(1400 + rect.position.x + 2.0, 1.3, 1400 + rect.end.y + 0.5), 5.0)
	var field := service.fragments
	var wall := HouseSurfaces.aged("brick", builder.layout.wall_color)
	var whole := 0
	var too_big := 0
	var off_color := 0
	for k in field.fragment_count():
		var base := k * FragmentField.STRIDE
		if int(field._buffer[base + 16]) % 10 != DebrisLook.Kind.BRICK:
			continue
		var size := field._scale[k]
		too_big += 1 if size.x > 0.251 or size.y > 0.066 or size.z > 0.121 else 0
		whole += 1 if size.x > 0.24 else 0
		var core := Color(field._buffer[base + 17], field._buffer[base + 18], field._buffer[base + 19])
		off_color += 1 if absf(core.r / maxf(core.g, 0.01) - wall.r / wall.g) > 0.02 else 0
	check(builder.layout.wall_surface == "brick" and whole > 30 and too_big == 0 and off_color == 0,
		"DL-3: %d ladrillos enteros, %d más grandes que uno, %d de otro color" % [whole, too_big, off_color])
	for k in 900:
		await tree.physics_frame
		if service.is_settled() and field.flying_count() == 0:
			break
	var saved := service.capture_field()
	var positions := field.capture_resting()
	var looks := field.capture_looks()
	var other := FragmentField.new()
	world.add_child(other)
	other.restore_resting(positions, looks)
	var old := FragmentField.new()
	world.add_child(old)
	old.restore_resting(positions)
	var kept := 0
	for entry: Dictionary in saved["rubble"]:
		kept += 1 if entry.has("look") and DebrisLook.restore(entry["look"], Color.BLACK).save() == entry["look"] else 0
	check(looks.size() == positions.size() / 13 * 4 and looks.size() > 0 and other.capture_looks() == looks and other.capture_resting() == positions
		and saved.has("fragment_looks") and kept > 0 and old.capture_resting() == positions,
		"DL-4: %d cascotes y %d escombros guardan su material; sin él, se leen lisos" % [looks.size() / 4, kept])
	builder.free_all()
	world.queue_free()
	await tree.process_frame
