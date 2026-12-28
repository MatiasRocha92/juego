class_name GunnerView
extends Control

## JUG-299 (doc 21, etapa 2): el monitor del artillero a pantalla completa. Se abre con ARTILLERO o V sobre un vehículo y
## se cierra con RETORNO, V o Esc. Mientras está abierto, el jugador maneja ese vehículo (VehicleManualControl) y la
## batalla sigue. La imagen es la cámara principal puesta en la mira: el mapa no se dibuja dos veces.
##
## Ratón: apunta y tira (clic). Clic derecho: suelta el cursor para tocar las teclas del monitor; otra vez, o un clic en la
## pantalla, vuelve a apuntar.

signal opened
signal closed(reason: String)

const FRAME: Texture2D = preload("res://assets/ui/bmis/gunner_frame.png")
const KEY_LIT: Texture2D = preload("res://assets/ui/bmis/gunner_key_lit.png")
const SCREEN_SHADER: Shader = preload("res://game/ui/gunner/gunner_screen.gdshader")
const FRAME_SIZE: Vector2 = Vector2(2688, 1512)
const HOLE: Rect2 = Rect2(563, 191, 1563, 1146)
const SURROUND: Color = Color(0.02, 0.023, 0.023)
const KEY_X: float = 2254.0
const KEY_SIZE: Vector2 = Vector2(133, 80)
const KEY_CENTERS: Array[int] = [238, 369, 500, 631, 762, 894, 1025, 1156, 1287]
const KEY_LIT_RECT: Rect2 = Rect2(-74, -24, 232, 128)
const TOP_X: Array[int] = [807, 933, 1059, 1186, 1452, 1578, 1705, 1831]
const TOP_Y: float = 36.0
const TOP_SIZE: Vector2 = Vector2(50, 82)
const RATE_KEY: int = 6
const SMOKE_KEY: int = 7
## La cámara deja de dibujar el vehículo propio (capa aparte).
const OWN_LAYER: int = 1 << 18
const SIGNAL_LOSS_SECONDS: float = 1.1
const ZOOM_SPEED: float = 16.0
const WARM_FRAMES: int = 4
## El monitor se dibuja apenas más grande: al balancearse no asoma el borde.
const HEAD_SCALE: float = 1.015
## Cuánto falla la imagen con un tiro según la cámara: la térmica es la que más se encandila.
const SENSOR_SHOCK: Dictionary = {GunnerState.Vision.DAY: 0.35, GunnerState.Vision.THERMAL: 1.0, GunnerState.Vision.NIGHT: 0.8}
const MISSILE_SHOCK: float = 1.2
const HINT: String = "W A S D: manejar · clic: fuego · rueda: aumento · clic derecho: cursor para las teclas · V o Esc: volver"

var state := GunnerState.new()
var control: VehicleManualControl
var vehicle: TrackedVehicle
var camera := Camera3D.new()
var thermal := ThermalVision.new()
## JUG-314: la nocturna.
var night := NightVision.new()
## Lo que encandila un estallido de fósforo (kg), y cuántos se vieron de cada lanzador.
const WP_FLASH_KG: float = 0.03
## Luz pareja de la cámara térmica: de día, y lo que se suma de noche.
const THERMAL_AMBIENT: float = 0.75
const THERMAL_NIGHT_FILL: float = 0.35
var _bursts_seen: Dictionary = {}
var overlay := GunnerOverlay.new()
## JUG-300: fallas de la imagen, vibración del tiro y balanceo del cuerpo.
var effects := SightEffects.new()
var keys: Dictionary[String, BmisKey] = {}
var weapon_keys: Array[BmisKey] = []
## El ratón mueve la mira (si no, es el cursor).
var aiming: bool = false
var unit: float = 1.0
var _lab: Lab
var _force: VehicleForce
var _map: TacticalMap
var _map_home: Control
var _material := ShaderMaterial.new()
var _screen := ColorRect.new()
var _bezel := Control.new()
## Todo el monitor: se mueve entero respecto de los ojos.
var _monitor := Control.new()
var _sparks := Control.new()
var _last_aim := Vector2.ZERO
var _held: Dictionary[int, bool] = {}
var _saved_layers: Dictionary[VisualInstance3D, int] = {}
var _rig_yaw: float = 0.0
var _rig_distance: float = 0.0
var _roofs_were_hidden: bool = false
var _thermal_environment: Environment
var _loss: float = -1.0
var _loss_reason: String = ""
var _kick: float = 0.0
var _smoke_muted: bool = false


func _init() -> void:
	name = "GunnerView"
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## `map`: el mapa del monitor chico, que se presta mientras esta vista muestra MAPA.
func setup(lab: Lab, force: VehicleForce, map: TacticalMap) -> void:
	_lab = lab
	_force = force
	_map = map
	_map_home = map.get_parent() as Control
	_material.shader = SCREEN_SHADER
	_screen.material = _material
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_monitor.name = "Monitor"
	_monitor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_monitor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_monitor)
	_monitor.add_child(_screen)
	_sparks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sparks.clip_contents = true
	_sparks.draw.connect(_draw_sparks)
	_monitor.add_child(_sparks)
	overlay.state = state
	overlay.camera = camera
	overlay.is_friend = _is_friend
	_monitor.add_child(overlay)
	_bezel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bezel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bezel.draw.connect(_draw_bezel)
	_monitor.add_child(_bezel)
	_build_keys()
	camera.name = "GunnerCamera"
	camera.near = 0.08
	camera.far = lab.tactical_camera.camera.far
	lab.tactical_camera.get_parent().add_child(camera)
	thermal.soldiers = lab.registry.soldiers
	thermal.vehicles = func() -> Array[TrackedVehicle]: return force.vehicles
	add_child(thermal)
	thermal.set_process(false)
	add_child(night)
	night.burning = _hot_spots
	force.damage_effects.vehicle_exploded.connect(_on_vehicle_exploded)
	lab.explosions.exploded.connect(_on_exploded)
	_thermal_environment = _build_environment()
	if lab.day != null:
		lab.day.changed.connect(_light_thermal)
		_light_thermal()
	state.changed.connect(_apply_state)
	resized.connect(_layout)
	gui_input.connect(_on_screen_input)
	_warm_up()


## Prepara los sombreadores de la vista al cargar el mapa, en una pantalla chica que se borra enseguida: si no, la
## primera vez que se abre se traba 0,2 s.
func _warm_up() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var small := SubViewport.new()
	small.size = Vector2i(96, 64)
	small.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	small.audio_listener_enable_3d = false
	add_child(small)
	var eye := Camera3D.new()
	eye.environment = _thermal_environment
	small.add_child(eye)
	var body := _lab.units[0] if not _lab.units.is_empty() else null
	if body != null:
		eye.look_at_from_position(body.global_position + Vector3(0, 1.5, 3), body.global_position + Vector3.UP)
	var sample := MeshInstance3D.new()
	sample.mesh = BoxMesh.new()
	sample.material_override = thermal.sample_material()
	eye.add_child(sample)
	sample.position = Vector3(0, 0, -2)
	var glass := ColorRect.new()
	glass.size = Vector2(small.size)
	glass.material = _material
	small.add_child(glass)
	for i in WARM_FRAMES:
		await get_tree().process_frame
	small.queue_free()


func is_open() -> bool:
	return control != null


## Toma el puesto en `v`. Devuelve por qué no, o "".
func open(v: TrackedVehicle) -> String:
	if is_open():
		return ""
	var reason := VehicleManualControl.refusal_for(v)
	if not reason.is_empty():
		return reason
	vehicle = v
	_force.take_over(v)
	control = VehicleManualControl.attach(v, _force.drivers[v], _force.gunners[v])
	control.ended.connect(_on_ended)
	control.message.connect(overlay.say)
	control.took_wheel.connect(func() -> void: _force.on_wheel_taken(v))
	for each in _guns():
		each.fired.connect(_on_fired)
	if v.missile_launcher != null:
		v.missile_launcher.fired.connect(_on_missile_fired)
	effects = SightEffects.new(randi())
	_mute_muzzle_smoke(true)
	overlay.control = control
	overlay.notice = ""
	_loss = -1.0
	_held.clear()
	state.zoom_index = 0
	state.source = BmisState.Source.GUNNER
	var rig := _lab.tactical_camera
	_rig_yaw = rig.rotation.y
	_rig_distance = rig.distance
	rig.input_enabled = false
	_force.view.visible = false
	var play := _lab as MapLab
	if play != null:
		_roofs_were_hidden = play.roofs_hidden
		if _roofs_were_hidden:
			play.set_roofs_hidden(false)
	_hide_own(true)
	visible = true
	camera.make_current()
	_layout()
	_apply_state()
	camera.fov = _camera_fov()
	_place_camera()
	_last_aim = _aim_now()
	_move_monitor(0.0)
	set_aiming(true)
	opened.emit()
	return ""


func close(reason: String = "") -> void:
	if not is_open():
		return
	set_aiming(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	thermal.set_active(false)
	night.set_active(false)
	_return_map()
	_hide_own(false)
	if is_instance_valid(vehicle):
		for each in _guns():
			if each.fired.is_connected(_on_fired):
				each.fired.disconnect(_on_fired)
		if vehicle.missile_launcher != null and vehicle.missile_launcher.fired.is_connected(_on_missile_fired):
			vehicle.missile_launcher.fired.disconnect(_on_missile_fired)
		_mute_muzzle_smoke(false)
		_lab.tactical_camera.center_on(vehicle.global_position)
	_smoke_muted = false
	if is_instance_valid(control):
		control.release()
	control = null
	overlay.control = null
	vehicle = null
	visible = false
	var rig := _lab.tactical_camera
	rig.rotation.y = _rig_yaw
	rig.distance = _rig_distance
	rig.input_enabled = true
	rig.camera.make_current()
	_force.view.visible = true
	if _roofs_were_hidden:
		(_lab as MapLab).set_roofs_hidden(true)
	closed.emit(reason)


func _exit_tree() -> void:
	if is_open():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		thermal.set_active(false)


# --- Entrada -------------------------------------------------------------------------------

func set_aiming(on: bool) -> void:
	aiming = on
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE
	if not on and is_instance_valid(control):
		control.set_trigger(false)
	_bezel.queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_open() or _lab.game_menu.visible:
		return
	if event is InputEventKey:
		# JUG-316: la hora del día se mueve también desde la mira.
		if (event as InputEventKey).keycode in [KEY_COMMA, KEY_PERIOD]:
			return
		_on_key(event)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		if aiming:
			_on_motion((event as InputEventMouseMotion).relative)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		_on_button(event)


func _on_motion(relative: Vector2) -> void:
	if state.source != BmisState.Source.GUNNER or _loss >= 0.0:
		return
	# Un punto de ratón, un punto de pantalla en el centro: con más aumento, más fino.
	var per_pixel := tan(deg_to_rad(state.field_of_view()) * 0.5) * 2.0 / maxf(overlay.size.y, 1.0)
	control.turn(relative.x * per_pixel, -relative.y * per_pixel)


func _on_button(event: InputEventMouseButton) -> void:
	match event.button_index:
		MOUSE_BUTTON_RIGHT:
			if event.pressed:
				set_aiming(not aiming)
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed and state.source == BmisState.Source.GUNNER:
				state.step_zoom(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
		MOUSE_BUTTON_LEFT:
			if not aiming:
				return
			control.set_trigger(event.pressed and state.source == BmisState.Source.GUNNER and _loss < 0.0)
		_:
			if not aiming:
				return
	get_viewport().set_input_as_handled()


## Con el cursor suelto, un clic en la imagen vuelve a apuntar.
func _on_screen_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT and not aiming \
			and state.source == BmisState.Source.GUNNER and Rect2(_screen.position, _screen.size).has_point(button.position):
		set_aiming(true)


func _on_key(event: InputEventKey) -> void:
	var physical := event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	if physical in [KEY_W, KEY_A, KEY_S, KEY_D]:
		_held[physical] = event.pressed
		control.throttle = float(_held.get(KEY_W, false)) - float(_held.get(KEY_S, false))
		control.steer = float(_held.get(KEY_D, false)) - float(_held.get(KEY_A, false))
		return
	if not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_ESCAPE, KEY_V:
			close()
		KEY_M:
			_press_map()
		KEY_C:
			_press_pov()
		KEY_Z:
			state.cycle_zoom()
		KEY_N:
			state.cycle_vision()
		KEY_F:
			state.toggle_polarity()
		KEY_R:
			_cycle_rate()
		KEY_G:
			_smoke()
		_:
			if event.keycode >= KEY_1 and event.keycode <= KEY_6:
				select_weapon(event.keycode - KEY_1)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_open():
		_held.clear()
		control.throttle = 0.0
		control.steer = 0.0
		control.set_trigger(false)


func select_weapon(index: int) -> void:
	control.select(index)
	_refresh_keys()


func _cycle_rate() -> void:
	control.cycle_rate()
	if not control.uses_missile() and vehicle.active_gun() != null:
		overlay.say("cadencia: %s" % vehicle.active_gun().fire_mode_name())


func _smoke() -> void:
	if vehicle.smoke_launcher == null:
		overlay.say("no tiene granadas de humo")
	elif not vehicle.fire_smoke_grenades():
		overlay.say("granadas de humo: recargando o agotadas")


func _press_map() -> void:
	state.select_source(BmisState.Source.GUNNER if state.source == BmisState.Source.MAP else BmisState.Source.MAP)


func _press_pov() -> void:
	state.select_source(BmisState.Source.GUNNER if state.source == BmisState.Source.POV else BmisState.Source.POV)


# --- Cuadro --------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not is_open():
		return
	if _loss >= 0.0:
		_loss += delta
		_material.set_shader_parameter("signal_loss", clampf(_loss / 0.25, 0.0, 1.0))
		if _loss > SIGNAL_LOSS_SECONDS:
			close(_loss_reason)
			return
	if not is_instance_valid(vehicle):
		return
	# El menú de Esc muestra el cursor: al cerrarse se vuelve a tomar.
	var wanted := Input.MOUSE_MODE_CAPTURED if aiming and not _lab.game_menu.visible else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != wanted and DisplayServer.get_name() != "headless":
		Input.mouse_mode = wanted
	_kick = lerpf(_kick, 0.0, minf(delta * 12.0, 1.0))
	camera.fov = lerpf(camera.fov, _camera_fov(), minf(delta * ZOOM_SPEED, 1.0))
	control.max_lead = deg_to_rad(state.field_of_view()) * 0.5
	_place_camera()
	_move_monitor(delta)
	_material.set_shader_parameter("seed", fposmod(Time.get_ticks_msec() / 1000.0, 10.0))
	_refresh_keys()


func _place_camera() -> void:
	var fraction := Engine.get_physics_interpolation_fraction()
	if state.source == BmisState.Source.POV:
		camera.global_transform = driver_frame(vehicle, control.shown_hull(fraction))
	else:
		var frame := control.sight_frame(fraction)
		frame.basis = frame.basis * Basis(Vector3.RIGHT, _kick)
		camera.global_transform = frame
	# Se escucha desde el vehículo.
	var rig := _lab.tactical_camera
	rig.center_on(vehicle.global_position)
	rig.rotation.y = control.view_yaw
	rig.distance = TacticalCamera.MIN_DISTANCE


func _aim_now() -> Vector2:
	return control.shown_view(Engine.get_physics_interpolation_fraction()) * Vector2(-1.0, 1.0)


## El balanceo del que mira y las fallas de la imagen. La cámara no se toca: la retícula sigue marcando adónde va el tiro.
func _move_monitor(delta: float) -> void:
	var aim := _aim_now()
	var way := Vector2(wrapf(aim.x - _last_aim.x, -PI, PI), aim.y - _last_aim.y)
	_last_aim = aim
	var width := 2.0 * tan(deg_to_rad(state.field_of_view()) * 0.5) * HOLE.size.x / HOLE.size.y
	effects.step(delta, way / delta if delta > 0.0 else Vector2.ZERO, 1.0 / width)
	_monitor.pivot_offset = size * 0.5
	_monitor.position = effects.offset * unit
	_monitor.rotation = effects.tilt
	_monitor.scale = Vector2.ONE * HEAD_SCALE
	var sight := state.source == BmisState.Source.GUNNER
	_material.set_shader_parameter("flash", effects.flash)
	_material.set_shader_parameter("dark", effects.dark)
	_material.set_shader_parameter("wash", effects.wash if sight else 0.0)
	_material.set_shader_parameter("roll", effects.roll)
	_material.set_shader_parameter("snow", effects.snow)
	if night.active:
		_material.set_shader_parameter("tube_gain", night.gain)
		_material.set_shader_parameter("flares", night.flare_data(camera, Rect2(_screen.position, _screen.size), state.zoom()))
	_material.set_shader_parameter("jitter", effects.jitter / HOLE.size.x if sight else 0.0)
	_material.set_shader_parameter("smear", effects.smear if sight else Vector2.ZERO)
	overlay.roll = effects.roll if sight else 0.0
	overlay.modulate.a = 1.0 - (0.5 * effects.dark + 0.45 * effects.flash if sight else 0.0)
	_sparks.visible = sight and not effects.sparks.is_empty()
	_sparks.queue_redraw()


func _draw_sparks() -> void:
	var color := Color(0.04, 0.04, 0.04) if state.black_hot and state.active_vision() == GunnerState.Vision.THERMAL else Color(1.0, 1.0, 0.97)
	if state.active_vision() == GunnerState.Vision.NIGHT:
		color = Color(0.8, 1.0, 0.82)
	elif state.active_vision() == GunnerState.Vision.DAY:
		color = Color(1.0, 0.82, 0.5)
	for spark in effects.sparks:
		var at: Vector2 = spark[0] * _sparks.size
		var tail: Vector2 = spark[1] * _sparks.size * 0.02
		_sparks.draw_line(at - tail, at + tail + Vector2(1.5, 0.0) * unit, Color(color, minf(1.0, 2.0 * spark[2] / spark[3])), 3.0 * unit)


## Cámara del conductor: en la nariz del casco, mirando al frente.
static func driver_frame(v: TrackedVehicle, hull: Transform3D) -> Transform3D:
	var at := Vector3(0.0, v.definition.hull_height + 0.35 - v.rig.ground_offset, -v.definition.hull_length * 0.5 - 0.1)
	return hull * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-5.0)), at)


## La pantalla del monitor es una parte de la ventana: el campo de la cámara es mayor en esa proporción.
func _camera_fov() -> float:
	var ratio := size.y / maxf(overlay.size.y, 1.0)
	return clampf(rad_to_deg(2.0 * atan(tan(deg_to_rad(state.field_of_view()) * 0.5) * ratio)), 1.0, 170.0)


func _on_fired(_muzzle: Transform3D, _direction: Vector3) -> void:
	var gun := vehicle.active_gun()
	_kick = minf(_kick + gun.definition.camera_shake * 0.05 / state.zoom(), 0.01)
	_shock(gun.definition.sight_shock)


## JUG-314: en la cámara nocturna, cada explosión encandila.
func _on_exploded(report: ExplosionService.ExplosionReport) -> void:
	if night.active and report.definition != null:
		night.flash_at(report.origin, report.definition.visual_kg(), camera, state.zoom(),
			SmokeFluid.MUSHROOM_SECONDS if report.definition.fire_mushroom > 0.0 else 0.0)


func _skip_old_bursts() -> void:
	_bursts_seen.clear()
	for each in _force.vehicles:
		if is_instance_valid(each) and each.smoke_launcher != null:
			_bursts_seen[each.smoke_launcher] = each.smoke_launcher.burst_points.size()


## Lo que arde ahora: vehículos y fósforo. El estallido de cada granada de fósforo también encandila.
func _hot_spots() -> Array[Vector4]:
	var list := _force.damage_effects.hot_spots()
	for each in _force.vehicles:
		var launcher := each.smoke_launcher if is_instance_valid(each) else null
		if launcher == null or not launcher.definition.white_phosphorus:
			continue
		list.append_array(launcher.hot_spots())
		for i in range(_bursts_seen.get(launcher, 0), launcher.burst_points.size()):
			night.flash_at(launcher.burst_points[i], WP_FLASH_KG, camera, state.zoom())
		_bursts_seen[launcher] = launcher.burst_points.size()
	return list


func _on_vehicle_exploded(point: Vector3, charge_kg: float) -> void:
	night.flash_at(point, charge_kg, camera, state.zoom())


func _on_missile_fired(_muzzle: Transform3D, _definition: MissileDefinition) -> void:
	_shock(MISSILE_SHOCK)


func _shock(amount: float) -> void:
	if amount <= 0.0:
		return
	var fails := HudSettings.shared().sight_glitches and state.source == BmisState.Source.GUNNER
	effects.shot(amount, float(SENSOR_SHOCK[state.active_vision()]) if fails else 0.0)


func _on_ended(reason: String) -> void:
	if _loss < 0.0:
		_loss = 0.0
		_loss_reason = reason
		overlay.say(reason)


func _guns() -> Array[VehicleGun]:
	var list: Array[VehicleGun] = []
	if vehicle.gun != null:
		list.append(vehicle.gun)
	list.append_array(vehicle.extra_guns())
	return list


func _is_friend(body: Node3D) -> bool:
	if body is Soldier:
		return (body as Soldier).faction_id == _force.controlled_faction_id
	return _force.faction_by_vehicle.get(body as TrackedVehicle, "") == _force.controlled_faction_id


## El humo de los propios disparos nace delante de la mira y la dejaba ciega: con la vista abierta, ese cañón no lo hace.
func _mute_muzzle_smoke(on: bool) -> void:
	if _force.smoke_volumes == null or vehicle.gun == null:
		return
	var blast := _force.smoke_volumes.add_muzzle_blast
	if on and vehicle.gun.fired.is_connected(blast):
		vehicle.gun.fired.disconnect(blast)
		_smoke_muted = true
	elif not on and _smoke_muted:
		vehicle.gun.fired.connect(blast)
		_smoke_muted = false


func _hide_own(on: bool) -> void:
	camera.cull_mask = 0xFFFFF & ~OWN_LAYER
	if on:
		for node in vehicle.find_children("*", "GeometryInstance3D", true, false):
			var g := node as GeometryInstance3D
			if VehicleDamageEffects.is_body_part(g, vehicle):
				_saved_layers[g] = g.layers
				g.layers = OWN_LAYER
		return
	for g: Variant in _saved_layers:
		if is_instance_valid(g):
			(g as VisualInstance3D).layers = _saved_layers[g]
	_saved_layers.clear()


# --- Aspecto -------------------------------------------------------------------------------

func _apply_state() -> void:
	if not is_open():
		return
	var vision := state.active_vision()
	thermal.set_active(vision == GunnerState.Vision.THERMAL and state.source != BmisState.Source.MAP)
	if vision == GunnerState.Vision.NIGHT and not night.active:
		_skip_old_bursts()
	night.set_active(vision == GunnerState.Vision.NIGHT and state.source != BmisState.Source.MAP, camera.get_world_3d().environment)
	camera.environment = _thermal_environment if vision == GunnerState.Vision.THERMAL else night.environment if night.active else null
	_material.set_shader_parameter("mode", vision)
	_material.set_shader_parameter("black_hot", state.black_hot)
	_material.set_shader_parameter("grain", 0.022 + 0.0022 * state.zoom())
	_material.set_shader_parameter("signal_loss", 0.0)
	if state.source == BmisState.Source.MAP:
		_borrow_map()
	else:
		_return_map()
	if state.source != BmisState.Source.GUNNER:
		control.set_trigger(false)
	_refresh_keys()


func _build_environment() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.09, 0.09, 0.09)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = THERMAL_AMBIENT
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	# Baja lo iluminado por el sol: el blanco queda para lo caliente (thermal_heat lo compensa).
	env.tonemap_exposure = ThermalVision.EXPOSURE
	return env


## JUG-316: el calor se ve igual a cualquier hora: lo que no pone el sol lo pone la luz pareja.
func _light_thermal() -> void:
	_thermal_environment.ambient_light_energy = THERMAL_AMBIENT + THERMAL_NIGHT_FILL * (1.0 - DayCycle.level)


func _borrow_map() -> void:
	if _map.get_parent() == _monitor:
		return
	_map.reparent(_monitor, false)
	_monitor.move_child(_map, _screen.get_index() + 1)
	_map.visible = true
	_place_map()


func _return_map() -> void:
	if _map.get_parent() != _monitor:
		return
	_map.reparent(_map_home, false)
	_map_home.move_child(_map, 0)
	(_map_home as BmisMonitor).set_unit((_map_home as BmisMonitor).unit())


func _place_map() -> void:
	_map.position = _screen.position
	_map.size = _screen.size
	_map.dock_top = 0.0
	_map.refresh_view()


func _build_keys() -> void:
	for i in BmisMonitor.KEYS.size():
		var entry: Array = BmisMonitor.KEYS[i]
		var key := _add_key(entry[0], entry[1])
		key.lit_texture = KEY_LIT
		key.lit_rect = KEY_LIT_RECT
		key.label_size = 25.0
	keys["Map"].tooltip_text = "Mapa táctico (M)"
	keys["Gunner"].tooltip_text = "La mira del artillero"
	keys["Drone"].disabled = true
	keys["Drone"].tooltip_text = "Sin señal: en el juego aún no hay drones"
	keys["Pov"].tooltip_text = "Cámara del conductor (C)"
	keys["Zoom"].tooltip_text = "Aumento: 1x, 4x, 8x, 12x (Z o la rueda)"
	keys["Vision"].tooltip_text = "Cámara de día, térmica o nocturna (N)"
	keys["Filter"].tooltip_text = "Térmica: lo caliente en blanco o en negro (F)"
	keys["Menu"].tooltip_text = "Menú, teclas y ayudas"
	keys["Back"].tooltip_text = "Vuelve al mapa de la batalla (V o Esc)"
	keys["Map"].pressed.connect(_press_map)
	keys["Gunner"].pressed.connect(func() -> void: state.select_source(BmisState.Source.GUNNER))
	keys["Pov"].pressed.connect(_press_pov)
	keys["Zoom"].pressed.connect(state.cycle_zoom)
	keys["Vision"].pressed.connect(state.cycle_vision)
	keys["Filter"].pressed.connect(state.toggle_polarity)
	keys["Menu"].pressed.connect(func() -> void: _lab.game_menu.open())
	keys["Back"].pressed.connect(func() -> void: close())
	for i in TOP_X.size():
		var key := _add_key("Top%d" % (i + 1), "")
		key.plain_light = true
		key.label_size = 25.0
		weapon_keys.append(key)
		if i < RATE_KEY:
			key.pressed.connect(select_weapon.bind(i))
	weapon_keys[RATE_KEY].tooltip_text = "Cadencia del arma (R)"
	weapon_keys[RATE_KEY].pressed.connect(_cycle_rate)
	weapon_keys[SMOKE_KEY].label = "HUMO"
	weapon_keys[SMOKE_KEY].tooltip_text = "Granadas de humo (G)"
	weapon_keys[SMOKE_KEY].pressed.connect(_smoke)


func _add_key(id: String, label: String) -> BmisKey:
	var key := BmisKey.new()
	key.name = id
	key.label = label
	keys[id] = key
	_bezel.add_child(key)
	return key


func _refresh_keys() -> void:
	if not is_instance_valid(control):
		return
	keys["Map"].lit = state.source == BmisState.Source.MAP
	keys["Gunner"].lit = state.source == BmisState.Source.GUNNER
	keys["Pov"].lit = state.source == BmisState.Source.POV
	var sight := state.source == BmisState.Source.GUNNER
	keys["Zoom"].disabled = not sight
	keys["Vision"].disabled = not sight
	keys["Filter"].disabled = state.active_vision() != GunnerState.Vision.THERMAL or not sight
	for i in RATE_KEY:
		var key := weapon_keys[i]
		key.disabled = i >= control.slots.size()
		key.label = "" if key.disabled else control.slots[i].label()
		key.lit = i == control.slot and not key.disabled
		key.tooltip_text = "" if key.disabled else "%s (%d)" % [control.slots[i].missile.definition.display_name if control.slots[i].missile != null
			else control.slots[i].gun.feeds[control.slots[i].feed].display_name, i + 1]
	var gun := vehicle.active_gun()
	var single := gun != null and gun.definition.interval_ticks(gun.fire_mode) == 0
	weapon_keys[RATE_KEY].label = overlay.texts()["single" if single else "auto"]
	weapon_keys[RATE_KEY].disabled = control.uses_missile() or gun == null or gun.definition.fire_modes_rpm.size() < 2
	weapon_keys[SMOKE_KEY].disabled = vehicle.smoke_launcher == null


func _layout() -> void:
	unit = minf(size.x / FRAME_SIZE.x, size.y / FRAME_SIZE.y)
	if unit <= 0.0:
		return
	# El centro de la pantalla del monitor cae en el centro de la ventana: ahí mira la cámara.
	var origin := _origin()
	_screen.position = origin + HOLE.position * unit
	_screen.size = HOLE.size * unit
	overlay.position = _screen.position
	overlay.size = _screen.size
	overlay.unit = unit
	_sparks.position = _screen.position
	_sparks.size = _screen.size
	_material.set_shader_parameter("view_rect", Vector4(_screen.position.x / size.x, _screen.position.y / size.y, _screen.size.x / size.x, _screen.size.y / size.y))
	for i in KEY_CENTERS.size():
		_place_key(keys[BmisMonitor.KEYS[i][0]], origin + Vector2(KEY_X, KEY_CENTERS[i] - KEY_SIZE.y * 0.5) * unit, KEY_SIZE)
	for i in TOP_X.size():
		_place_key(weapon_keys[i], origin + Vector2(TOP_X[i], TOP_Y) * unit, TOP_SIZE)
	if _map != null and _map.get_parent() == _monitor:
		_place_map()
	_bezel.queue_redraw()


func _place_key(key: BmisKey, at: Vector2, key_size: Vector2) -> void:
	key.unit = unit
	key.position = at
	key.size = key_size * unit


func _origin() -> Vector2:
	return size * 0.5 - HOLE.get_center() * unit


func _draw_bezel() -> void:
	var origin := _origin()
	var frame := Rect2(origin, FRAME_SIZE * unit)
	# Sobra por afuera de la ventana: el monitor se balancea.
	var spare := 60.0 * unit
	var whole := Rect2(Vector2.ZERO, size).grow(spare)
	for side: Rect2 in [Rect2(whole.position, Vector2(maxf(frame.position.x, 0.0) + spare + 1.0, whole.size.y)),
			Rect2(frame.end.x - 1.0, whole.position.y, maxf(size.x - frame.end.x, 0.0) + spare + 1.0, whole.size.y),
			Rect2(whole.position, Vector2(whole.size.x, maxf(frame.position.y, 0.0) + spare + 1.0)),
			Rect2(whole.position.x, frame.end.y - 1.0, whole.size.x, maxf(size.y - frame.end.y, 0.0) + spare + 1.0)]:
		_bezel.draw_rect(side, SURROUND, true)
	_bezel.draw_texture_rect(FRAME, frame, false)
	var px := BmisTheme.font_px(23.0, unit)
	BmisTheme.text(_bezel, origin + Vector2(575, 1376) * unit, HINT, BmisTheme.fit_px(HINT, px, 1540.0 * unit), Color(BmisTheme.TEXT_DIM, 0.75))
