class_name TrenchDugout
extends TrenchShelter

## JUG-321 (D635): refugio precario (ShelterKind "dugout"): lo que arma un par de soldados con lo que hay. Un hueco en la pared de
## tierra, una puerta de palos torcidos con una lona, el techo de palos con un nailon encima y un palmo de tierra. Las reglas
## (lugares, choque, navegación, daño, loma) son las de TrenchShelter; aquí solo cambia de qué está hecho.

const PLASTICS: Array[Color] = [Color(0.055, 0.058, 0.062), Color(0.12, 0.2, 0.27), Color(0.2, 0.23, 0.18)]
const JAMB_STEP: float = 0.13


## Tierra a los dos lados de la puerta, y el marco: dos palos torcidos, un travesaño y tablas clavadas de cualquier manera.
func _front() -> void:
	var low := _walls()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		_jamb(tool, side, low)
	tool.index()
	tool.generate_normals()
	var earth := MeshInstance3D.new()
	earth.name = "Jambs"
	earth.mesh = tool.commit()
	earth.material_override = TrenchService.trench_material(stub.style)
	add_child(earth)
	add_view_decor(0, earth)
	var logs := PackedFloat32Array()
	var planks := PackedFloat32Array()
	var edge := DOOR * 0.5
	for side: float in [-1.0, 1.0]:
		var thick := _rng.randf_range(0.085, 0.115)
		TrenchRevetment.beam(logs, Vector3(side * (edge + 0.05 + _rng.randf() * 0.04), -0.12, -0.07), Vector3(side * (edge + 0.02), ceiling + 0.02 + _rng.randf() * 0.1, -0.05),
			Vector3.RIGHT, Vector2(thick, thick), _timber())
	TrenchRevetment.beam(logs, Vector3(-edge - 0.42, ceiling - 0.01, -0.08), Vector3(edge + 0.3, ceiling + 0.02, -0.09), Vector3.UP, Vector2(0.1, 0.1), _timber())
	# De un lado, tablas sueltas que atajan la tierra; del otro, una apoyada.
	var patched := 1.0 if _rng.randf() < 0.5 else -1.0
	for n in 4:
		var y := 0.42 + n * 0.29 + _rng.randf_range(-0.05, 0.05)
		if _rng.randf() < 0.2:
			continue
		TrenchRevetment.beam(planks, Vector3(patched * (edge - 0.02), y, -0.03), Vector3(patched * (edge + _rng.randf_range(0.5, 0.85)), y + _rng.randf_range(-0.07, 0.07), -0.02),
			Vector3.UP, Vector2(_rng.randf_range(0.1, 0.17), 0.028), _wood())
	TrenchRevetment.beam(planks, Vector3(-patched * (edge + 0.34), 0.25, -0.2), Vector3(-patched * (edge + 0.2), 1.5, -0.03), Vector3.RIGHT, Vector2(0.14, 0.028), _wood())
	TrenchRevetment.beam(planks, Vector3(-edge, ceiling - 0.13, WALL * 0.5 - 0.04), Vector3(edge, ceiling - 0.11, WALL * 0.5 - 0.04), Vector3.UP, Vector2(0.06, 0.025), _wood())
	_view(0, TrenchDressing.Item.LOG, logs)
	_view(0, TrenchDressing.Item.PLANK, planks)


## Pared de tierra a un lado de la puerta, con su canto redondeado hacia adentro. Lleva los mismos datos que la trinchera
## (TrenchShape: hondura en UV.y), para que las capas de tierra sigan de largo.
func _jamb(tool: SurfaceTool, side: float, low: float) -> void:
	var from := DOOR * 0.5 - 0.02
	var to := kind.wide() + 0.12
	var rows := maxi(2, ceili((ceiling + 0.06 - low) / JAMB_STEP))
	var columns: Array[Vector2] = [Vector2(from + 0.03, WALL + 0.3), Vector2(from, WALL * 0.8), Vector2(from + 0.02, 0.05)]
	var count := maxi(2, ceili((to - from - 0.12) / JAMB_STEP))
	for n in count:
		columns.append(Vector2(lerpf(from + 0.1, to, float(n) / (count - 1)), 0.0))
	var grid: Array = []
	for r in rows + 1:
		var y := lerpf(low, ceiling + 0.06, float(r) / rows)
		var line: Array = []
		for column in columns:
			var x := side * column.x
			var world := transform * Vector3(x, 0.0, column.y)
			var rough := TrenchShape.noise(Vector2(world.x + world.z, y * 1.3 + 7.0), 0.55, 51) * 0.045 + TrenchShape.noise(Vector2(world.x - world.z, y), 0.2, 52) * 0.015
			var at := Vector3(x + (side * rough if column.y > 0.0 else 0.0), y, column.y + (rough if column.y <= 0.06 else 0.0))
			line.append([at, Vector2(0.0, ground(x, 0.0) - y), Vector2(0.0, world.x + world.z)])
		grid.append(line)
	for r in rows:
		for m in columns.size() - 1:
			var a: Array = grid[r][m]
			var b: Array = grid[r][m + 1]
			var c: Array = grid[r + 1][m + 1]
			var d: Array = grid[r + 1][m]
			for corner: Array in ([a, b, c, a, c, d] if side < 0.0 else [a, c, b, a, d, c]):
				tool.set_color(Color(TrenchShape.WALL_SHADE, 0.0))
				tool.set_uv(corner[1])
				tool.set_uv2(corner[2])
				tool.add_vertex(corner[0])


## Las paredes quedan de tierra: palos parados, ramas y tablas que la atajan a medias, y tablones sobre el barro.
func _lining() -> void:
	var logs := PackedFloat32Array()
	var planks := PackedFloat32Array()
	var end := WALL + kind.length
	for side: float in [-1.0, 1.0]:
		var x := side * (kind.half - 0.08)
		for z: float in [WALL + 0.3, WALL + kind.length * 0.52, end - 0.12]:
			var foot := ground(x, z) - deep
			var thick := _rng.randf_range(0.075, 0.105)
			TrenchRevetment.beam(logs, Vector3(x, foot - 0.08, z + _rng.randf_range(-0.05, 0.05)), Vector3(x + side * 0.02, ceiling, z + _rng.randf_range(-0.05, 0.05)), Vector3.RIGHT, Vector2(thick, thick), _timber())
		# El palo donde apoya el techo, y lo que tapa la tierra suelta de arriba.
		TrenchRevetment.beam(logs, Vector3(x + side * 0.1, ceiling - 0.05, 0.02), Vector3(x + side * 0.1, ceiling - 0.05, end + 0.05), Vector3.UP, Vector2(0.11, 0.11), _timber())
		for n in 2:
			TrenchRevetment.beam(planks, Vector3(side * (kind.half + 0.02), ceiling - 0.16 - n * 0.15, WALL + 0.05), Vector3(side * (kind.half + 0.02), ceiling - 0.16 - n * 0.15 + _rng.randf_range(-0.03, 0.03), end), Vector3.UP, Vector2(0.15, 0.025), _wood().darkened(0.2))
		for n in 5:
			var h := 0.25 + n * 0.23 + _rng.randf_range(-0.07, 0.07)
			var z0 := WALL + 0.1 + _rng.randf() * 0.7
			var z1 := minf(end - 0.05, z0 + _rng.randf_range(1.1, 2.2))
			var foot := ground(x, z0) - deep
			if _rng.randf() < 0.45:
				TrenchRevetment.beam(planks, Vector3(side * (kind.half - 0.01), foot + h, z0), Vector3(side * (kind.half - 0.01), foot + h + _rng.randf_range(-0.12, 0.12), z1), Vector3.UP, Vector2(_rng.randf_range(0.09, 0.16), 0.025), _wood().darkened(0.12))
			else:
				var thin := _rng.randf_range(0.03, 0.05)
				TrenchRevetment.beam(logs, Vector3(side * (kind.half - 0.02), foot + h, z0), Vector3(side * (kind.half - 0.02), foot + h + _rng.randf_range(-0.1, 0.1), z1), Vector3.UP, Vector2(thin, thin), _timber())
	for n in 4:
		var h := 0.35 + n * 0.36
		var foot := ground(0.0, end) - deep
		TrenchRevetment.beam(planks, Vector3(-kind.half + _rng.randf() * 0.3, foot + h, end - 0.03), Vector3(kind.half - _rng.randf() * 0.3, foot + h + _rng.randf_range(-0.06, 0.06), end - 0.03), Vector3.UP, Vector2(0.14, 0.025), _wood().darkened(0.15))
	TrenchRevetment.beam(planks, Vector3(-kind.half, ceiling - 0.1, end - 0.02), Vector3(kind.half, ceiling - 0.1, end - 0.02), Vector3.UP, Vector2(0.2, 0.025), _wood().darkened(0.2))
	for n in 3:
		var x := -0.42 + n * 0.4 + _rng.randf_range(-0.05, 0.05)
		var from := Vector3(x, ground(x, WALL) - deep + 0.02, WALL + 0.12 + _rng.randf() * 0.25)
		var to := Vector3(x + _rng.randf_range(-0.09, 0.09), 0.0, WALL + kind.length * _rng.randf_range(0.6, 0.78))
		to.y = ground(to.x, to.z) - deep + 0.025
		TrenchRevetment.beam(planks, from, to, Vector3.RIGHT, Vector2(0.19, 0.03), _wood().darkened(0.3))
	_view(0, TrenchDressing.Item.LOG, logs)
	_view(0, TrenchDressing.Item.PLANK, planks)


## Palos finos y desparejos, y encima el nailon, que asoma por delante.
func _cover() -> void:
	_slab()
	var wide := kind.wide()
	var logs := PackedFloat32Array()
	var x := -wide + 0.06
	while x < wide:
		var thick := kind.roof_log * _rng.randf_range(0.62, 1.05)
		var y := ceiling + kind.roof_log * 0.45
		TrenchRevetment.beam(logs, Vector3(x + _rng.randf_range(-0.05, 0.05), y, -0.08 - _rng.randf() * 0.2), Vector3(x + _rng.randf_range(-0.05, 0.05), y, kind.length + WALL + 0.2 + _rng.randf() * 0.1),
			Vector3.UP, Vector2(thick, thick), _timber())
		x += kind.roof_log * _rng.randf_range(1.05, 1.7)
	_view(-1, TrenchDressing.Item.LOG, logs)
	var sheet := MeshInstance3D.new()
	sheet.name = "Plastic"
	sheet.mesh = _sheet_mesh(wide)
	sheet.material_override = _plastic(PLASTICS[_rng.randi() % PLASTICS.size()])
	add_child(sheet)
	add_view_decor(-1, sheet)


func _sheet_mesh(wide: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var phase := _rng.randf() * 9.0
	var columns := 28
	var stops: Array[float] = [-1.0, -0.6, -0.2, 0.0, 0.3, 0.8, 1.4, 2.0, kind.length + WALL + 0.1]
	var grid: Array = []
	for z in stops:
		var row := PackedVector3Array()
		for n in columns + 1:
			var x := lerpf(-wide, wide, float(n) / columns)
			var p := Vector2(x, z + phase)
			var y := ceiling + kind.roof_log + 0.012 + 0.012 * TrenchShape.noise(p, 0.2, 61)
			if z >= 0.0:
				row.append(Vector3(x, y, z))
				continue
			# El borde de adelante cuelga sobre las puntas de los palos, más en unos lados que en otros.
			var hang := (0.1 + 0.13 * maxf(0.0, TrenchShape.noise(Vector2(x, phase), 0.55, 62) + 0.4)) * -z
			row.append(Vector3(x, y - hang, -0.2 - 0.06 * TrenchShape.noise(p, 0.35, 63) - 0.05 * sin(x * 17.0 + phase) * -z))
		grid.append(row)
	for r in grid.size() - 1:
		for n in columns:
			var a: Vector3 = grid[r][n]
			var b: Vector3 = grid[r][n + 1]
			var c: Vector3 = grid[r + 1][n + 1]
			var d: Vector3 = grid[r + 1][n]
			for p: Vector3 in [a, b, c, a, c, d]:
				tool.add_vertex(p)
	tool.index()
	tool.generate_normals()
	return tool.commit()


static var _plastics: Dictionary = {}


static func _plastic(color: Color) -> StandardMaterial3D:
	if not _plastics.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.42
		material.metallic_specular = 0.45
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_plastics[color] = material
	return _plastics[color]


## Un palmo de tierra, tres o cuatro sacos y unos palos cruzados para que no la lleve el agua.
func _earth() -> void:
	_heap()
	var sacks := PackedFloat32Array()
	var logs := PackedFloat32Array()
	var wide := kind.wide()
	for n in 4:
		var x := -wide + 0.35 + n * 0.62 + _rng.randf_range(-0.14, 0.14)
		if n == 2 and _rng.randf() < 0.5:
			continue
		_sack(sacks, Vector3(x, _mound_height(x, 0.25).x + 0.05, 0.2 + _rng.randf() * 0.14), _rng.randf_range(-0.35, 0.35))
	for n in 5:
		var at := Vector3(_rng.randf_range(-wide, wide) * 0.8, 0.0, _rng.randf_range(0.6, kind.length))
		var turn := Vector3(1, 0, 0).rotated(Vector3.UP, _rng.randf_range(-0.6, 0.6)) * _rng.randf_range(0.4, 0.75)
		var a := at - turn
		var b := at + turn
		a.y = _mound_height(a.x, a.z).x + 0.03
		b.y = _mound_height(b.x, b.z).x + 0.03
		var thin := _rng.randf_range(0.05, 0.075)
		TrenchRevetment.beam(logs, a, b, Vector3.UP, Vector2(thin, thin), _timber())
	_view(-1, TrenchDressing.Item.SACK, sacks)
	_view(-1, TrenchDressing.Item.LOG, logs)


## Paja en el piso, bolsas de dormir enrolladas al fondo y un cajón de munición.
func _furnish() -> void:
	var end := WALL + kind.length
	var straw := PackedFloat32Array()
	for n in 46:
		var x := _rng.randf_range(-kind.half + 0.1, kind.half - 0.1)
		var z := _rng.randf_range(WALL + kind.length * 0.45, end - 0.1)
		TrenchDressing.put(straw, (Basis(Vector3.UP, _rng.randf() * TAU) * Basis(Vector3.RIGHT, 1.35)).scaled(Vector3.ONE * _rng.randf_range(0.6, 0.95)),
			Vector3(x, ground(x, z) - deep + 0.03, z), Color(0.5, 0.42, 0.24).darkened(_rng.randf() * 0.35))
	_view(0, TrenchDressing.Item.STRAW, straw)
	var rolls := PackedFloat32Array()
	for x: float in [-0.62, 0.1, 0.72]:
		var at := Vector3(x, ground(x, end - 0.25) - deep + 0.1, end - 0.22 - _rng.randf() * 0.08)
		TrenchDressing.put(rolls, Basis(Vector3.UP, _rng.randf_range(-0.3, 0.3)).scaled_local(Vector3(0.6, 0.2, 0.28)), at, Color(0.33, 0.35, 0.25).darkened(_rng.randf() * 0.35))
	_view(0, TrenchDressing.Item.SACK, rolls)
	var props := Node3D.new()
	props.name = "Props"
	add_child(props)
	add_view_decor(0, props)
	var crate := Vector3(-kind.half + 0.24, 0.0, WALL + 0.42)
	crate.y = ground(crate.x, crate.z) - deep + 0.13
	_plain(props, SharedMeshes.box(Vector3(0.3, 0.22, 0.46)), crate, SharedMeshes.color_material(Color(0.25, 0.27, 0.18), 0.85))
