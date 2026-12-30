class_name WhitePhosphorusVisual
extends Node3D

## JUG-219: dibujo del fósforo blanco de las granadas de humo de un vehículo (hijo de VehicleSmokeLauncher).
## Solo presentación: lee el estado del lanzador (pedazos en vuelo, pedazos ardiendo, focos) y nada lo lee.
## - Pedazos en vuelo: trazos blanco-amarillos muy brillantes, estirados según la velocidad (como en las
##   fotos de dibujos/humo-vehiclulo.webp, los «brazos» del estallido), y una estela de humo blanco en el
##   fluido volumétrico a lo largo del vuelo (SmokeVolumes.add_wp_trail; nada de carteles).
##   JUG-220: cada pedazo deja además una estela curva brillante (los últimos TRAIL_POINTS puntos de su
##   vuelo, cada vez más fina y oscura) y el estallido un fogonazo corto (luz y bola brillante).
## - Pedazos en el suelo: llamita amarilla que tiembla (carteles chicos de fuego, no de humo).
## - Focos: una luz amarilla chica que parpadea, hasta MAX_LIGHTS (las más nuevas).
## El humo que sale de los focos lo echa el fluido (SmokeVolumes.add_burning_piece, desde el lanzador).

const MAX_STREAKS: int = 128
const MAX_FIRES: int = 160
const MAX_LIGHTS: int = 12
## Cada cuánto suelta estela cada pedazo (s) y cuánto humo por bocanada.
const TRAIL_INTERVAL: float = 0.033
const TRAIL_SMOKE: float = 0.9
const STREAK_COLOR := Color(1.5, 1.15, 0.5)
const FIRE_COLOR := Color(1.4, 0.95, 0.35)
const LIGHT_COLOR := Color(1.0, 0.82, 0.5)
## JUG-220: estela brillante: puntos guardados por pedazo y cada cuánto (s); hasta MAX_GLOW tramos.
const TRAIL_POINTS: int = 10
const TRAIL_POINT_SECONDS: float = 0.03
const MAX_GLOW: int = 900
const GLOW_COLOR := Color(1.25, 1.05, 0.62)
## Fogonazo del estallido: segundos, radio máximo de la bola (m) y energía de la luz.
const FLASH_SECONDS: float = 0.3
const FLASH_RADIUS_M: float = 2.2
const FLASH_ENERGY: float = 9.0
const MAX_FLASHES: int = 8
const GLOW_SHADER: Shader = preload("res://game/effects/wp_glow.gdshader")
const HALO_SHADER: Shader = preload("res://game/effects/wp_halo.gdshader")
const FLASH_COLOR := Color(1.4, 1.2, 0.8)

var launcher: VehicleSmokeLauncher
var _streaks: MultiMeshInstance3D
var _fires: MultiMeshInstance3D
var _lights: Array[OmniLight3D] = []
var _trail_timer: float = 0.0
var _time: float = 0.0
var _glow: MultiMeshInstance3D
## JUG-315: puntos con disco de brillo; solo se ven en la cámara nocturna.
var _halos: MultiMeshInstance3D
## Estela de cada pedazo (número → puntos, el más nuevo primero) y reloj de muestreo.
var _history: Dictionary = {}
var _history_timer: float = 0.0
var _flash_meshes: Array[MeshInstance3D] = []
var _flash_lights: Array[OmniLight3D] = []
var _flash_age := PackedFloat32Array()
var _bursts_seen: int = 0


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_streaks = _multimesh(_streak_mesh(), MAX_STREAKS)
	_fires = _multimesh(_fire_mesh(), MAX_FIRES)
	_glow = _multimesh(_streak_mesh(true), MAX_GLOW, true)
	_halos = _multimesh(_halo_mesh(), MAX_STREAKS + MAX_FIRES)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 12
	ball.rings = 6
	var flash_material := _glow_material(FLASH_COLOR)
	ball.material = flash_material
	for i in MAX_FLASHES:
		var mesh := MeshInstance3D.new()
		mesh.mesh = ball
		mesh.material_override = flash_material.duplicate()
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh.visible = false
		add_child(mesh)
		_flash_meshes.append(mesh)
		var light := OmniLight3D.new()
		light.light_volumetric_fog_energy = LightShafts.fire_air()
		light.light_color = Color(1.0, 0.92, 0.75)
		light.omni_range = 14.0
		light.shadow_enabled = false
		light.visible = false
		add_child(light)
		_flash_lights.append(light)
		_flash_age.append(FLASH_SECONDS)
	for i in MAX_LIGHTS:
		var light := OmniLight3D.new()
		light.light_volumetric_fog_energy = LightShafts.fire_air()
		light.light_color = LIGHT_COLOR
		light.omni_range = 5.0
		light.shadow_enabled = false
		light.visible = false
		add_child(light)
		_lights.append(light)


func _process(delta: float) -> void:
	if launcher == null:
		return
	_time += delta
	_draw_streaks()
	_draw_glow(delta)
	_draw_flashes(delta)
	_draw_fires()
	_draw_halos()
	_draw_lights()
	_trail_timer -= delta
	if _trail_timer <= 0.0:
		_trail_timer = TRAIL_INTERVAL
		var volumes := launcher.smoke_volumes
		if volumes != null:
			for i in launcher.wp_positions.size():
				# Echa más humo al salir (el pedazo grande y caliente) y menos al final del vuelo.
				var fresh := clampf(1.0 - launcher.wp_ages[i] / 2.5, 0.35, 1.0)
				volumes.add_wp_trail(launcher.wp_positions[i], launcher.wp_velocities[i], TRAIL_SMOKE * fresh)


## Trazos activos ahora (pruebas).
func streak_count() -> int:
	return _streaks.multimesh.visible_instance_count


## Tramos de estela brillante dibujados ahora (pruebas).
func glow_count() -> int:
	return _glow.multimesh.visible_instance_count


func fire_count() -> int:
	return _fires.multimesh.visible_instance_count


func light_count() -> int:
	var n := 0
	for light in _lights:
		if light.visible:
			n += 1
	return n


func _draw_streaks() -> void:
	var mm := _streaks.multimesh
	var count := mini(launcher.wp_positions.size(), MAX_STREAKS)
	for i in count:
		var v := launcher.wp_velocities[i]
		var speed := v.length()
		var axis := v / speed if speed > 0.01 else Vector3.DOWN
		var side := axis.cross(Vector3.UP)
		if side.length_squared() < 0.001:
			side = Vector3.RIGHT
		side = side.normalized()
		# Largo: lo que recorre en ~1/15 s (trazo de foto con movimiento); centrado detrás del pedazo.
		var length := 0.3 + speed * 0.07
		var basis := Basis(side * 0.16, axis * length, side.cross(axis) * 0.16)
		mm.set_instance_transform(i, Transform3D(basis, launcher.wp_positions[i] - axis * length * 0.5))
	mm.visible_instance_count = count


## JUG-220: estela curva brillante de cada pedazo: tramos entre sus últimos puntos, del pedazo hacia atrás
## cada vez más finos y apagados (color por instancia).
func _draw_glow(delta: float) -> void:
	_history_timer -= delta
	var sample := _history_timer <= 0.0
	if sample:
		_history_timer = TRAIL_POINT_SECONDS
	var alive := {}
	for i in launcher.wp_positions.size():
		var id := launcher.wp_ids[i]
		alive[id] = true
		var points: PackedVector3Array = _history.get(id, PackedVector3Array())
		if sample or points.is_empty():
			points.insert(0, launcher.wp_positions[i])
			if points.size() > TRAIL_POINTS:
				points.resize(TRAIL_POINTS)
		else:
			points[0] = launcher.wp_positions[i]
		_history[id] = points
	for id in _history.keys():
		if not alive.has(id):
			_history.erase(id)
	var mm := _glow.multimesh
	var n := 0
	for id in _history:
		var points: PackedVector3Array = _history[id]
		for k in points.size() - 1:
			if n >= MAX_GLOW:
				break
			var a := points[k]
			var b := points[k + 1]
			var d := b - a
			var length := d.length()
			if length < 0.01:
				continue
			var axis := d / length
			var side := axis.cross(Vector3.UP)
			if side.length_squared() < 0.001:
				side = Vector3.RIGHT
			side = side.normalized()
			var f := float(k) / float(TRAIL_POINTS - 1)
			var width := lerpf(0.12, 0.03, f)
			var basis := Basis(side * width, axis * (length + width), side.cross(axis) * width)
			mm.set_instance_transform(n, Transform3D(basis, (a + b) * 0.5))
			var fade := (1.0 - f) * (1.0 - f)
			mm.set_instance_color(n, Color(GLOW_COLOR.r * fade, GLOW_COLOR.g * fade, GLOW_COLOR.b * fade, 1.0))
			n += 1
	mm.visible_instance_count = n


## JUG-220: fogonazo de cada estallido nuevo (luz fuerte y bola brillante que crece y se apaga).
func _draw_flashes(delta: float) -> void:
	while _bursts_seen < launcher.burst_points.size():
		var at := launcher.burst_points[_bursts_seen]
		_bursts_seen += 1
		var slot := 0
		for k in MAX_FLASHES:
			if _flash_age[k] > _flash_age[slot]:
				slot = k
		_flash_age[slot] = 0.0
		_flash_meshes[slot].global_position = at
		_flash_lights[slot].global_position = at
	for k in MAX_FLASHES:
		_flash_age[k] += delta
		var f := _flash_age[k] / FLASH_SECONDS
		var on := f < 1.0
		_flash_meshes[k].visible = on
		_flash_lights[k].visible = on
		if not on:
			continue
		var r := FLASH_RADIUS_M * (0.4 + 0.6 * sqrt(f))
		_flash_meshes[k].scale = Vector3(r, r, r)
		var fade := (1.0 - f) * (1.0 - f)
		(_flash_meshes[k].material_override as ShaderMaterial).set_shader_parameter("glow_color", Color(FLASH_COLOR.r * fade, FLASH_COLOR.g * fade, FLASH_COLOR.b * fade, 1.0))
		_flash_lights[k].light_energy = FLASH_ENERGY * fade * DayCycle.eye


func _draw_fires() -> void:
	var mm := _fires.multimesh
	var count := mini(launcher.fire_positions.size(), MAX_FIRES)
	for i in count:
		# Tiembla y se achica en los últimos segundos.
		var flicker := 0.75 + 0.25 * sin(_time * 17.0 + i * 2.3) * sin(_time * 7.3 + i)
		var dying := clampf(launcher.fire_left[i] / 4.0, 0.0, 1.0)
		var s := flicker * dying
		var at := launcher.fire_positions[i] + Vector3.UP * 0.18 * s
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(s, s, s)), at))
	mm.visible_instance_count = count


func _draw_halos() -> void:
	var mm := _halos.multimesh
	var flying := mini(launcher.wp_positions.size(), MAX_STREAKS)
	for i in flying:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, launcher.wp_positions[i]))
	var burning := mini(launcher.fire_positions.size(), MAX_FIRES)
	for i in burning:
		var size := 0.6 * clampf(launcher.fire_left[i] / 4.0, 0.05, 1.0)
		mm.set_instance_transform(flying + i, Transform3D(Basis.from_scale(Vector3.ONE * size), launcher.fire_positions[i] + Vector3.UP * 0.2))
	mm.visible_instance_count = flying + burning


func _draw_lights() -> void:
	var focuses := launcher.focus_positions
	var first := maxi(focuses.size() - MAX_LIGHTS, 0)
	for k in MAX_LIGHTS:
		var light := _lights[k]
		var index := first + k
		if index >= focuses.size():
			light.visible = false
			continue
		light.visible = true
		light.global_position = focuses[index] + Vector3.UP * 0.4
		var dying := clampf(launcher.focus_left[index] / 4.0, 0.0, 1.0)
		light.light_energy = (1.3 + 0.4 * sin(_time * 13.0 + k * 1.7)) * dying * DayCycle.eye


func _multimesh(mesh: Mesh, count: int, colors: bool = false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = colors
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = mm
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Se mueven por toda la cortina: sin recorte por la caja de la malla.
	instance.custom_aabb = AABB(Vector3(-5000, -500, -5000), Vector3(10000, 1000, 10000))
	add_child(instance)
	return instance


## Trazo: caja de 1 m de largo en y (se escala por instancia), sin luz, que suma brillo. `tinted`: el color
## de cada instancia multiplica el del material (estela que se apaga).
func _streak_mesh(tinted: bool = false) -> Mesh:
	var box := BoxMesh.new()
	box.size = Vector3(1.0, 1.0, 1.0)
	var material := _glow_material(Color.WHITE if tinted else STREAK_COLOR)
	material.set_shader_parameter("tinted", tinted)
	material.set_shader_parameter("night_wide", 1.8)
	box.material = material
	return box


static func _glow_material(color: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = GLOW_SHADER
	material.set_shader_parameter("glow_color", color)
	return material


func _halo_mesh() -> Mesh:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var material := ShaderMaterial.new()
	material.shader = HALO_SHADER
	quad.material = material
	return quad


## Llamita: cartel chico que mira a la cámara, más ancho abajo (degradado de la textura).
func _fire_mesh() -> Mesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.3, 0.45)
	var material := _glow_material(FIRE_COLOR)
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.75)
	texture.fill_to = Vector2(0.5, 0.05)
	texture.width = 32
	texture.height = 32
	material.set_shader_parameter("flame", true)
	material.set_shader_parameter("flame_tex", texture)
	quad.material = material
	return quad
