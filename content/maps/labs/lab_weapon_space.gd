extends LabField

## Ensayo aislado con ayudas explícitas; la regla del arma la habilita Lab en todos los mapas.
var _barrels := ImmediateMesh.new()


func _ready() -> void:
	ready_for_commands.connect(_configure, CONNECT_ONE_SHOT)
	await super._ready()


func _build_world() -> void:
	_add_box("Ground", Vector3(0, -0.1, 0), Vector3(40, 0.2, 40), 0, GROUND_COLOR, false)
	_add_box("DoorLeft", Vector3(-2.5, 1.25, -8), Vector3(4, 2.5, 0.3), 0, HIGH_COLOR, true)
	_add_box("DoorRight", Vector3(2.5, 1.25, -8), Vector3(4, 2.5, 0.3), 0, HIGH_COLOR, true)
	_add_box("PassageLeft", Vector3(5, 1.25, -2), Vector3(0.3, 2.5, 8), 0, HIGH_COLOR, true)
	_add_box("PassageRight", Vector3(6.3, 1.25, -2), Vector3(0.3, 2.5, 8), 0, HIGH_COLOR, true)


func _spawn_plan() -> Array[Dictionary]:
	return [{"faction_id": "A", "position": Vector3(-1, 0, -8.8), "facing": Vector3.BACK},
		{"faction_id": "B", "position": Vector3(0, 0, 2), "facing": Vector3.FORWARD}]


func _configure() -> void:
	autonomous_cover.enabled = false
	postures.enabled = false
	peek.enabled = false
	contact_search.enabled = false
	for soldier in units:
		soldier.health.invulnerable = true
	tactical_camera.center_on(Vector3(0, 0, -5))
	tactical_camera.rotation.y = PI
	tactical_camera.camera.size = 25
	var legend := Label.new()
	legend.position = Vector2(330, 12)
	legend.text = "Ensayo aislado: IA de cobertura/asomo/búsqueda apagada\nIniciales inmortales · mismas reglas de arma que el campo\nRojo: obstruido · Cian: libre · Amarillo: recogido · 6/7: pruebas"
	legend.add_theme_font_size_override("font_size", 13)
	legend.add_theme_color_override("font_outline_color", Color.BLACK)
	legend.add_theme_constant_override("outline_size", 4)
	legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$Presentation/HudLayer.add_child(legend)
	var view := MeshInstance3D.new()
	view.mesh = _barrels
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.no_depth_test = true
	view.material_override = material
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)


func _process(_delta: float) -> void:
	if not is_ready_for_commands:
		return
	_barrels.clear_surfaces()
	_barrels.surface_begin(Mesh.PRIMITIVE_LINES)
	for soldier in units:
		if not soldier.is_capable() or soldier.weapon_slung or soldier.is_recovering():
			continue
		var weapon := soldier.weapon
		var color := Color.RED if weapon.barrel_blocked else Color.CYAN
		for box: AABB in weapon.clearance_boxes():
			_draw_box(box, soldier.global_transform, color)
		if weapon.carry_target() == WeaponComponent.Carry.COMPRESSED:
			_draw_box(weapon.barrel_bounds(true), soldier.global_transform, Color.YELLOW)
	_barrels.surface_end()


func _draw_box(box: AABB, transform: Transform3D, color: Color) -> void:
	_barrels.surface_set_color(color)
	for index in 8:
		for axis in [1, 2, 4]:
			if index & axis == 0:
				_barrels.surface_add_vertex(transform * box.get_endpoint(index))
				_barrels.surface_add_vertex(transform * box.get_endpoint(index | axis))


func _ready_text() -> String:
	return "Espacio del fusil: envolventes medidas por modelo/postura. Rojo obstruido, cian libre y amarillo recogido. Dos soldados con vida infinita. Acerca/gira junto a la puerta; al despejar debe volver a encarar. 6/7 añaden soldados de prueba."
