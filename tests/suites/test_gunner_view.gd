extends TestSuite

## JUG-299: vista del artillero. Se abre con ARTILLERO o V, esconde el HUD y pone la cámara en la mira; el ratón mueve la
## torreta a su velocidad real y el tiro cae donde marca el centro; WASD maneja; las teclas del monitor eligen arma; sin
## conductor no anda y sin artillero no tira; la térmica pinta lo caliente y al salir todo queda como estaba.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")

var _h: LabHarness
var _lab: MapLab
var _hud: BmisHud
var _view: GunnerView
var _v: TrackedVehicle


func run() -> void:
	HudSettings.persistent = false
	_check_texts()
	_check_effects()
	var map := MapData.create(192, "mira_prueba")
	map.add_spawn("A", Vector3(0, 0, 30), 0.0, 3)
	map.add_spawn("B", Vector3(60, 0, -80), 180.0, 1)
	MapLab.pending_map = map
	_h = LabHarness.new(tree, PLAY_SCENE)
	_lab = await _h.open() as MapLab
	_lab.perception.set_physics_process(false)
	_hud = _lab.bmis
	_view = _hud.gunner_view
	_v = _lab.vehicle_force.vehicles[0]
	_v.place_on_ground(_lab.map.on_ground(Vector3(0, 0, 0)), 0.0)
	await _frames(30)
	await _check_open()
	await _check_aim_and_fire()
	await _check_ammunition()
	await _check_shot_image()
	await _check_drive()
	await _check_screen_keys()
	await _check_thermal()
	await _check_missile()
	await _check_crew()
	await _check_close()
	await _check_red_vehicle()
	await _check_destroyed()
	await _h.close_lab()
	await _h.dispose()
	HudSettings.persistent = true


func _check_texts() -> void:
	check(GunnerOverlay.mils_text(TAU * 49.0 / 6000.0) == "00-49" and GunnerOverlay.mils_text(-TAU / 6000.0) == "59-99" and GunnerOverlay.mils_text(PI) == "30-00",
		"giro de la torreta en milésimas: 00-49, 59-99, 30-00")
	check(GunnerOverlay.angle_text(deg_to_rad(-1.4)) == "-1°24'" and GunnerOverlay.angle_text(deg_to_rad(12.5)) == "12°30'", "elevación en grados y minutos")
	var state := GunnerState.new()
	var wide := state.field_of_view()
	state.step_zoom(1)
	check(state.zoom() == 4 and is_equal_approx(tan(deg_to_rad(wide) * 0.5) / tan(deg_to_rad(state.field_of_view()) * 0.5), 4.0), "4x agranda cuatro veces")
	state.step_zoom(9)
	check(state.zoom() == 12, "el aumento no pasa de 12x")


## JUG-300: la imagen falla con el tiro como en el video de referencia, y el cuerpo se balancea.
func _check_effects() -> void:
	var step := 1.0 / 60.0
	var fx := SightEffects.new(3)
	fx.shot(1.0, 1.0)
	var flash := 0.0
	var dark := 0.0
	var dark_end := 1.0
	var wash_half := 0.0
	var shake := 0.0
	for i in 60:
		fx.step(step, Vector2.ZERO, 1.0)
		flash = maxf(flash, fx.flash)
		dark = maxf(dark, fx.dark)
		shake = maxf(shake, fx.offset.length())
		if i == 13:
			dark_end = fx.dark
		if i == 30:
			wash_half = fx.wash
	check(flash > 0.4 and dark > 0.85 and dark_end < 0.05, "tiro de 25 mm: destello (%.2f), negro (%.2f) y a los 0,23 s ya se ve" % [flash, dark])
	check(wash_half > 0.3 and wash_half < 0.9 and fx.wash < wash_half, "la imagen vuelve lavada y se recupera de a poco (%.2f a 0,5 s)" % wash_half)
	check(shake > 8.0 and shake < 21.0, "la vibración del tiro se nota (%.1f px de la lámina)" % shake)
	fx.shot(1.0, 1.0)
	fx.step(0.05, Vector2.ZERO, 1.0)
	fx.shot(1.0, 1.0)
	dark = 0.0
	for i in 10:
		fx.step(step, Vector2.ZERO, 1.0)
		dark = maxf(dark, fx.dark)
	check(dark <= SightEffects.BURST_DEPTH + 0.01, "en ráfaga no se cierra del todo (%.2f)" % dark)
	fx = SightEffects.new(3)
	fx.shot(0.1, 1.0)
	dark = 0.0
	for i in 20:
		fx.step(step, Vector2.ZERO, 1.0)
		dark = maxf(dark, fx.dark)
	check(dark < 0.15 and fx.sparks.is_empty(), "un arma chica apenas la altera (%.2f)" % dark)
	fx = SightEffects.new(3)
	fx.shot(1.0, 0.0)
	fx.step(0.02, Vector2.ZERO, 1.0)
	var shaken := fx.offset.length()
	fx.step(0.04, Vector2.ZERO, 1.0)
	check(fx.dark == 0.0 and fx.wash == 0.0 and shaken > 0.5, "con las fallas apagadas solo vibra")
	fx = SightEffects.new(3)
	var right := 0.0
	var left := 0.0
	for i in 60:
		fx.step(step, Vector2(0.78, 0.0), 1.0)
		right = maxf(right, fx.offset.x)
		left = minf(left, fx.offset.x)
	check(right > 4.0 and right < 13.0 and left < 0.0, "al arrancar la torreta el cuerpo queda atrás y se balancea poco (%.1f y %.1f px)" % [right, left])
	check(fx.jitter > SightEffects.JITTER_PX * 0.9 and fx.smear.x > 0.0, "girando rápido las líneas se ondulan y la imagen se arrastra")
	for i in 180:
		fx.step(step, Vector2.ZERO, 1.0)
	check(fx.offset.length() < 1.0 and fx.jitter < 0.1, "y al parar queda quieta")


## JUG-300: municiones del Bradley.
func _check_ammunition() -> void:
	var control := _view.control
	var feeds := _v.gun.feeds
	check(feeds.size() == 3 and feeds[0].impact_explosive != null and feeds[1].impact_explosive == null, "cañón con explosiva, perforante y flecha")
	var total := 0
	for i in feeds.size():
		total += _v.gun.feed_left(i).x + _v.gun.feed_left(i).y + (_v.gun.shots_fired if i == 0 else 0)
	check(total == 1500, "1500 tiros de 25 mm en total (%d)" % total)
	check(feeds[2].armor_profile.penetration_near_mm > feeds[1].armor_profile.penetration_near_mm
		and feeds[1].armor_profile.penetration_near_mm > feeds[0].armor_profile.penetration_near_mm * 5.0, "la flecha atraviesa más que la perforante, y esa más que la explosiva")
	_look_at(Vector3(6, 0.0, -60))
	await _frames(60)
	var landed: Array[VehicleWeaponDefinition] = []
	var points: Array[Vector3] = []
	var listen := func(point: Vector3, _normal: Vector3, d: VehicleWeaponDefinition) -> void:
		landed.append(d)
		points.append(point)
	_lab.vehicle_force.projectiles.impacted.connect(listen)
	for i in 4:
		landed.clear()
		points.clear()
		_key((KEY_1 + i) as Key, true)
		await _frames(20)
		var slot := control.current()
		var before := slot.ready()
		var aimed := control.hit_point
		_click(true)
		await _frames(25)
		_click(false)
		await _frames(30)
		check(slot.ready() < before and not landed.is_empty() and landed[0] == slot.gun.feeds[slot.feed], "%s: tira la suya y la descuenta (%d → %d)" % [slot.label(), before, slot.ready()])
		# En ángulo: el tiro es casi rasante y en el suelo un desvío mínimo se estira a metros.
		var eye := control.sight_position(_v.global_transform)
		var miss := rad_to_deg((points[0] - eye).angle_to(aimed - eye)) if not points.is_empty() else INF
		check(miss < 0.25, "%s: cae donde marca el centro (a %.2f°)" % [slot.label(), miss])
	_lab.vehicle_force.projectiles.impacted.disconnect(listen)
	check(_v.coax.shots_fired > 2 and _view.weapon_keys[3].lit, "COAX: tira la ametralladora")
	_key(KEY_1, true)
	await _frames(100)


## Lo que se ve al tirar: falla la imagen y se mueve el monitor, pero la mira no se corre.
func _check_shot_image() -> void:
	var axis := -_view.camera.global_basis.z
	var dark := 0.0
	var moved := 0.0
	_click(true)
	for i in 12:
		await _frames(1)
		dark = maxf(dark, _view.effects.dark)
		moved = maxf(moved, _view.effects.offset.length())
	_click(false)
	check(dark > 0.6 and moved > 0.5, "al tirar, la imagen se oscurece (%.2f) y el monitor vibra (%.1f px)" % [dark, moved])
	check(axis.angle_to(-_view.camera.global_basis.z) < 0.004, "la mira sigue apuntando al mismo lugar")
	await _frames(60)
	HudSettings.shared().set_sight_glitches(false)
	_click(true)
	dark = 0.0
	for i in 12:
		await _frames(1)
		dark = maxf(dark, _view.effects.dark)
	_click(false)
	HudSettings.shared().set_sight_glitches(true)
	check(dark == 0.0, "con la opción apagada en el menú, no hay destellos")
	await _frames(60)


func _check_open() -> void:
	check(_hud.monitor.keys["Gunner"].disabled and _hud.monitor.keys["Gunner"].tooltip_text.contains("elige un vehículo") and _hud.monitor.keys["Pov"].disabled,
		"sin vehículo elegido, ARTILLERO y POV apagadas y dicen por qué")
	_select()
	await _frames(2)
	check(not _hud.monitor.keys["Gunner"].disabled and not _hud.monitor.keys["Pov"].disabled, "con un vehículo, encendidas")
	_hud.monitor.keys["Pov"].pressed.emit()
	await _frames(2)
	check(_hud.monitor.feed.visible and not _hud.monitor.map.visible and _hud.monitor.keys["Pov"].lit, "POV: el monitor chico muestra la cámara del conductor")
	_hud.monitor.keys["Back"].pressed.emit()
	await _frames(1)
	check(not _hud.monitor.feed.visible and _hud.monitor.map.visible, "RETORNO: vuelve el mapa")
	# Sin GPU no hay humo volumétrico: se conecta a mano, como hace TrackedVehicle.set_smoke_services().
	var blast := _lab.vehicle_force.smoke_volumes.add_muzzle_blast
	if not _v.gun.fired.is_connected(blast):
		_v.gun.fired.connect(blast)
	_hud.monitor.keys["Gunner"].pressed.emit()
	await _frames(3)
	check(_view.is_open() and _view.visible and not _hud.visible and _view.camera.current, "ARTILLERO: el monitor ocupa la pantalla y la cámara pasa a la mira")
	var center := _view.overlay.get_global_rect().get_center()
	check(center.distance_to(Vector2(LabHarness.VIEWPORT_SIZE) * 0.5) < 1.5, "la pantalla del monitor queda centrada donde mira la cámara (%s)" % center)
	check(not _lab.tactical_camera.input_enabled and _view.keys["Gunner"].lit and _view.keys["Drone"].disabled, "la cámara del mapa no escucha teclas; ARTILLERO con luz, DRONE apagada")
	var names := _view.control.slots.map(func(s: VehicleManualControl.Slot) -> String: return s.label())
	check(names == ["HE", "AP", "SABOT", "COAX", "TOW"] and _view.weapon_keys[4].label == "TOW" and _view.weapon_keys[5].disabled,
		"Bradley: HE, AP, SABOT, COAX y TOW en las teclas de arriba (%s)" % [names])
	check(not _v.gun.fired.is_connected(_lab.vehicle_force.smoke_volumes.add_muzzle_blast), "el humo de los disparos propios no se pone delante de la mira")
	var before := _lab.tactical_camera.position
	await _frames(20)
	check(before.distance_to(_lab.tactical_camera.position) < 0.5, "quieto si no se toca nada")


func _check_aim_and_fire() -> void:
	var control := _view.control
	var start := _v.state.turret_yaw
	_move_mouse(Vector2(260, 0))
	check(wrapf(control.yaw - control.view_yaw, -PI, PI) < -0.05, "el ratón a la derecha pide girar a la derecha")
	await _frames(1)
	var step := absf(_v.state.turret_yaw - start)
	check(step <= deg_to_rad(_v.definition.turret_yaw_speed_deg) / 60.0 * 2.5, "la torreta no salta: va a su velocidad (%.3f°)" % rad_to_deg(step))
	await _frames(60)
	check(_v.state.turret_yaw < start - 0.05 and absf(wrapf(control.yaw - control.view_yaw, -PI, PI)) < 0.01, "y termina donde se pidió")
	_look_at(Vector3(6, 0.0, -60))
	await _frames(90)
	check(control.range_m > 50.0 and control.range_m < 75.0, "telémetro: %.0f m al suelo" % control.range_m)
	var aimed := control.hit_point
	var impacts: Array[Vector3] = []
	var listen := func(point: Vector3, _normal: Vector3, _d: VehicleWeaponDefinition) -> void: impacts.append(point)
	_lab.vehicle_force.projectiles.impacted.connect(listen)
	var shots := _v.gun.shots_fired
	_click(true)
	await _frames(40)
	_click(false)
	await _frames(40)
	var fired := _v.gun.shots_fired - shots
	check(fired >= 2, "mantener el clic tira en ráfaga (%d)" % fired)
	check(not impacts.is_empty() and impacts[0].distance_to(aimed) < 1.5, "el tiro cae donde marca el centro (a %.2f m)" % (impacts[0].distance_to(aimed) if not impacts.is_empty() else INF))
	shots = _v.gun.shots_fired
	await _frames(40)
	check(_v.gun.shots_fired == shots, "al soltar deja de tirar")
	_lab.vehicle_force.projectiles.impacted.disconnect(listen)
	var low := deg_to_rad(_v.definition.gun_min_elevation_deg)
	for i in 30:
		_move_mouse(Vector2(0, 200))
		await _frames(2)
	await _frames(40)
	check(_v.state.gun_pitch >= low - 0.01 and control.view_pitch > -PI * 0.3, "la mira no baja más que el cañón (%.1f°)" % rad_to_deg(control.view_pitch))
	_look_at(Vector3(0, 1.0, -60))
	await _frames(60)


func _check_drive() -> void:
	var from := _v.global_position
	var aim := _view.control.view_yaw
	_key(KEY_W, true)
	await _frames(120)
	check(_v.global_position.z < from.z - 2.0 and _v.forward_speed() > 1.0, "W: avanza (%.1f m)" % from.distance_to(_v.global_position))
	_key(KEY_W, false)
	_key(KEY_D, true)
	var yaw := _v.global_rotation.y
	await _frames(90)
	check(wrapf(_v.global_rotation.y - yaw, -PI, PI) < -0.1, "D: gira a la derecha")
	check(absf(wrapf(_view.control.view_yaw - aim, -PI, PI)) < 0.05, "la mira sigue apuntando al mismo lado mientras el casco gira")
	_key(KEY_D, false)
	_key(KEY_W, true)
	await _frames(60)
	_key(KEY_W, false)
	_key(KEY_S, true)
	await _frames(20)
	var slowing := _v.forward_speed()
	await _frames(200)
	check(_v.forward_speed() < -0.5, "S: frena (%.1f m/s) y después retrocede (%.1f)" % [slowing, _v.forward_speed()])
	_key(KEY_S, false)
	await _frames(180)
	check(absf(_v.forward_speed()) < 0.3, "sin tocar nada, se para")
	_lab.vehicle_force.order_move([_v], _v.global_position + Vector3(0, 0, -30))
	_view.control.driving = false
	await _frames(60)
	check(_lab.vehicle_force.drivers[_v].is_moving(), "la marcha ordenada sigue con la mira puesta")
	_key(KEY_A, true)
	await _frames(3)
	check(not _lab.vehicle_force.drivers[_v].is_moving(), "tocar WASD toma la conducción")
	_key(KEY_A, false)
	await _frames(150)


func _check_screen_keys() -> void:
	_wheel(true)
	check(_view.state.zoom() == 4, "la rueda aumenta a 4x")
	_view.keys["Zoom"].pressed.emit()
	await _frames(30)
	check(_view.state.zoom() == 8 and _view.camera.fov < 12.0, "ZOOM pasa a 8x (campo %.1f°)" % _view.camera.fov)
	var captured := _view.aiming
	_right_click()
	check(captured and not _view.aiming, "clic derecho suelta el cursor")
	_key(KEY_M, true)
	await _frames(2)
	check(_view.state.source == BmisState.Source.MAP and _view.is_ancestor_of(_hud.monitor.map) and _hud.monitor.map.size.x > 400.0 and _view.keys["Map"].lit,
		"MAPA: el mapa táctico dentro del monitor grande")
	_view.keys["Pov"].pressed.emit()
	await _frames(2)
	check(_view.state.source == BmisState.Source.POV and _hud.monitor.map.get_parent() == _hud.monitor and _view.keys["Vision"].disabled, "POV: cámara del conductor")
	var shots := _v.gun.shots_fired
	_right_click()
	_click(true)
	await _frames(20)
	_click(false)
	check(_v.gun.shots_fired == shots, "con la cámara del conductor no se tira")
	_view.keys["Gunner"].pressed.emit()
	_view.state.zoom_index = 0
	await _frames(2)


func _check_thermal() -> void:
	var soldier := _lab.player_units[0]
	var skin := (soldier.find_children("*", "MeshInstance3D", true, false).filter(func(n: Node) -> bool:
		return (n as MeshInstance3D).layers & WoundVisual.BODY_RENDER_LAYER != 0)[0]) as MeshInstance3D
	check(_view.thermal.active and skin.material_override is ShaderMaterial and _view.camera.environment != null, "térmica: los soldados, con el material de calor")
	_key(KEY_F, true)
	check(_view.state.black_hot, "FILTRO: lo caliente en negro")
	_key(KEY_N, true)
	await _frames(2)
	check(_view.state.vision == GunnerState.Vision.NIGHT and not _view.thermal.active and not skin.material_override is ShaderMaterial
		and _view.night.active and _view.camera.environment == _view.night.environment, "MODO: noche; los materiales vuelven a los suyos y la escena se oscurece")
	await _check_night()
	check(_view.keys["Filter"].disabled, "FILTRO solo sirve en la térmica")
	_key(KEY_N, true)
	check(not _view.night.active and _view.camera.environment == null, "MODO: de día, la nocturna se apaga")
	_key(KEY_N, true)
	check(_view.state.vision == GunnerState.Vision.THERMAL, "MODO da la vuelta: día y térmica")
	_key(KEY_F, true)


## JUG-314: en la nocturna una explosión encandila, el tubo se cierra y se recupera, y el fuego tiene halo. No toca la
## simulación ni el ambiente del mapa.
func _check_night() -> void:
	var night := _view.night
	var day := _view.camera.get_world_3d().environment
	var exposure := day.tonemap_exposure
	var ahead := -_view.camera.global_basis.z
	var point := _view.camera.global_position + ahead * 30.0
	check(is_equal_approx(night.gain, 1.0) and night.flares.is_empty(), "NOCHE: en reposo, sin encandilamiento")
	night.flash_at(point, 0.06, _view.camera, 1.0)
	var small: float = night.flares[-1][1] if not night.flares.is_empty() else 0.0
	night.flash_at(point, 8.0, _view.camera, 1.0)
	var large: float = night.flares[-1][1]
	night.flash_at(_view.camera.global_position - ahead * 30.0, 0.06, _view.camera, 1.0)
	check(small > 0.0 and large > small * 2.0 and night.flares.size() == 2,
		"NOCHE: un 155 encandila más que un 30 mm (%.2f contra %.2f) y lo que estalla detrás no se ve" % [large, small])
	for i in 12:
		night.step(1.0 / 60.0)
	var low := night.gain
	check(NightVision.brightness(0.5, 1.0) > NightVision.brightness(0.5) * 1.5 and NightVision.brightness(1.3, 1.0) < 0.05,
		"NOCHE: el hongo de la artillería sigue encandilando mientras arde y después no")
	for i in 360:
		night.step(1.0 / 60.0)
	check(low < 0.75 and night.gain > 0.95 and night.flares.is_empty(), "NOCHE: el tubo se cierra (%.2f) y a los 6 s se recuperó (%.2f)" % [low, night.gain])
	var own := _view.vehicle
	if own.fire_smoke_grenades(0):
		var most := 0.0
		for i in 60:
			await _frames(5)
			for spot in own.smoke_launcher.hot_spots():
				most = maxf(most, spot.w)
			if most > 0.0 and not night.flares.is_empty():
				break
		check(most > 0.5 and not night.flares.is_empty(), "NOCHE: el fósforo que vuela brilla y su estallido encandila (%.2f)" % most)
	var enemy := _lab.vehicle_force.vehicles[1]
	var fires := _lab.vehicle_force.damage_effects
	var id := fires.start_fire(enemy, Vector3(0.0, 1.8, 0.3), 1.2)
	await _frames(420)
	var spots := fires.hot_spots()
	fires.stop_fire(id)
	check(spots.size() == 1 and spots[0].w > 0.1, "NOCHE: un vehículo que arde se anuncia como foco (%d)" % spots.size())
	check(_view.camera.get_world_3d().environment == day and is_equal_approx(day.tonemap_exposure, exposure), "NOCHE: el ambiente del mapa no cambia")
	check(night.flare_data(_view.camera, Rect2(0, 0, 100, 100)).size() == NightVision.MAX_FLARES + NightVision.MAX_FIRES, "NOCHE: datos completos para la pantalla")


func _check_missile() -> void:
	var enemy := _lab.vehicle_force.vehicles[1]
	enemy.place_on_ground(_lab.map.on_ground(_v.global_position + Vector3(4, 0, -75)), 0.6)
	await _frames(20)
	_key(KEY_5, true)
	check(_view.control.uses_missile() and _view.weapon_keys[4].lit, "la tecla 5 elige el TOW")
	await _frames(400)
	check(_v.missile_launcher.raised >= 1.0, "quieto, levanta el lanzador")
	_look_at(enemy.global_position + Vector3.UP * 0.6)
	await _frames(90)
	check(_view.control.target == enemy, "el blanco del centro es el vehículo enemigo (%s)" % _view.control.target)
	_click(true)
	_click(false)
	await _frames(3)
	check(_v.missile_launcher.is_busy(), "clic: marca y tira (%s)" % _view.overlay.notice)
	for i in 600:
		await _frames(1)
		if _v.missile_launcher.missile != null:
			break
	check(_v.missile_launcher.missile != null and not _view.control.select(0), "misil en vuelo: no deja cambiar de arma")
	for i in 600:
		await _frames(1)
		if _v.missile_launcher.missile == null:
			break
	await _frames(5)
	check(not _v.missile_launcher.is_following(), "después del impacto la torreta vuelve a la mano del jugador")
	_key(KEY_1, true)
	await _frames(5)
	check(not _view.control.uses_missile() and _v.missile_launcher.state == VehicleMissileLauncher.State.STOWED and not _v.missile_launcher.reload_allowed,
		"con la tecla 1 vuelve al cañón, baja el lanzador y no gira a recargar")


func _check_crew() -> void:
	_v.gun_locked = true
	_v.drive_locked = true
	_v.damage_model.set_physics_process(false)
	var shots := _v.gun.shots_fired
	check(not _view.control.can_fire() and GunnerOverlay.warnings_for(_view.control).size() == 2, "sin conductor ni artillero lo avisa (%s)" % [GunnerOverlay.warnings_for(_view.control)])
	_click(true)
	_view.control._physics_process(1.0 / 60.0)
	_v.gun.physics_step(1.0 / 60.0)
	_click(false)
	check(_v.gun.shots_fired == shots and _view.overlay.notice.contains("sin artillero"), "sin artillero no tira y lo dice")
	_v.gun_locked = false
	_v.drive_locked = false
	_v.damage_model.set_physics_process(true)
	await _frames(5)


func _check_close() -> void:
	var skins := _lab.player_units[0].find_children("*", "MeshInstance3D", true, false)
	_key(KEY_ESCAPE, true)
	await _frames(3)
	check(not _view.is_open() and _hud.visible and _lab.tactical_camera.camera.current and _lab.tactical_camera.input_enabled, "Esc: vuelve la batalla y su cámara")
	check(not _lab.game_menu.visible and not _lab.selection.selected_vehicles().is_empty(), "sin abrir el menú ni soltar la selección")
	check(_v.get_node_or_null("ManualControl") == null and not _v.gun.trigger and _v.missile_launcher.reload_allowed, "el vehículo queda suelto y sin el gatillo apretado")
	check(not skins.any(func(n: Node) -> bool: return (n as MeshInstance3D).material_override is ShaderMaterial), "nadie queda pintado de calor")
	check(_v.model_root().find_children("*", "GeometryInstance3D", true, false).all(func(n: Node) -> bool: return (n as GeometryInstance3D).layers != GunnerView.OWN_LAYER),
		"el vehículo propio se vuelve a ver")
	check(_v.gun.fired.is_connected(_lab.vehicle_force.smoke_volumes.add_muzzle_blast), "afuera, el cañón vuelve a hacer humo")
	var smoke := _v.smoke_launcher.engine_smoke_on
	_key(KEY_G, true, true)
	await _frames(2)
	check(_v.smoke_launcher.engine_smoke_on != smoke, "Mayús + G: humo de motor")
	_key(KEY_G, true, true)
	_key(KEY_V, true)
	await _frames(3)
	check(_view.is_open(), "V abre la vista")
	_key(KEY_V, true)
	await _frames(3)
	check(not _view.is_open(), "V la cierra")


func _check_red_vehicle() -> void:
	_lab.set_controlled_faction(MapLab.HOSTILE_FACTION_ID)
	var btr := _lab.vehicle_force.spawn(load("res://content/definitions/vehicles/bmp_2m.tres") as VehicleDefinition, _lab.map.on_ground(Vector3(-40, 0, 20)), 0.0, "B-PRUEBA", MapLab.HOSTILE_FACTION_ID)
	await _frames(10)
	check(_view.open(btr).is_empty(), "también en un vehículo rojo")
	await _frames(3)
	var labels := _view.control.slots.map(func(s: VehicleManualControl.Slot) -> String: return s.label())
	check(labels.has("БТ") and labels.has("ОФ") and labels.has("ПКТ") and _view.overlay.texts()["seat"] == "КОМАНДИР", "BMP-2M: rótulos en cirílico (%s)" % [labels])
	for i in _view.control.slots.size():
		_view.select_weapon(i)
		await _frames(1)
		var slot := _view.control.current()
		check(_view.control.slot == i and (slot.missile != null or (btr.active_gun() == slot.gun and slot.gun.feed == slot.feed)), "elige %s" % slot.label())
	_view.close()
	await _check_same_shake(btr)
	_lab.set_controlled_faction(MapLab.FACTION_ID)
	await _frames(2)


## La vibración y las fallas de imagen son las mismas en todos los vehículos con mira de artillero.
func _check_same_shake(bmp: TrackedVehicle) -> void:
	var btr := _lab.vehicle_force.spawn(load("res://content/definitions/vehicles/btr_82a.tres") as VehicleDefinition, _lab.map.on_ground(Vector3(-60, 0, 20)), 0.0, "B-PRUEBA-2", MapLab.HOSTILE_FACTION_ID)
	await _frames(10)
	for v: TrackedVehicle in [bmp, btr, _v]:
		_lab.set_controlled_faction(MapLab.FACTION_ID if v == _v else MapLab.HOSTILE_FACTION_ID)
		check(_view.open(v).is_empty(), "%s: abre la mira" % v.definition.display_name)
		_view.select_weapon(0)
		await _frames(30)
		var shots := v.gun.shots_fired
		var shake := 0.0
		var dark := 0.0
		_click(true)
		for i in 10:
			await _frames(1)
			shake = maxf(shake, _view.effects.offset.length())
			dark = maxf(dark, _view.effects.dark)
		_click(false)
		check(v.gun.shots_fired > shots and shake > 8.0 and dark > 0.6 and is_equal_approx(v.gun.definition.sight_shock, _v.gun.definition.sight_shock),
			"%s: vibra y falla la imagen igual que en el Bradley (%.1f px, %.2f)" % [v.definition.display_name, shake, dark])
		await _frames(150)
		for i in v.extra_guns().size():
			var extra := v.extra_guns()[i]
			_view.select_weapon(v.gun.feeds.size() + i)
			await _frames(90)
			var before := extra.shots_fired
			shake = 0.0
			dark = 0.0
			_click(true)
			for k in 30:
				await _frames(1)
				shake = maxf(shake, _view.effects.offset.length())
				dark = maxf(dark, _view.effects.dark)
			_click(false)
			check(extra.shots_fired > before and shake < 0.5 and dark == 0.0, "%s: %s no sacude la mira (%.2f px)" % [v.definition.display_name, extra.definition.display_name, shake])
		_view.close()
		await _frames(3)


func _check_destroyed() -> void:
	_select()
	check(_view.open(_v).is_empty(), "se vuelve a abrir")
	await _frames(3)
	_v.damage_model._destroy("prueba")
	for i in 200:
		await _frames(1)
		if not _view.is_open():
			break
	check(not _view.is_open() or not _v.damage_model.is_destroyed(), "con el vehículo destruido se corta la señal y vuelve el mapa")
	if _view.is_open():
		_view.close()
	check(_v.damage_model.is_destroyed(), "la prueba lo destruyó de verdad")


# --- Ayudas --------------------------------------------------------------------------------

func _select() -> void:
	_lab.selection._apply([] as Array[Soldier], [_v] as Array[TrackedVehicle])


func _look_at(point: Vector3) -> void:
	var control := _view.control
	var way := point - control.sight_position(_v.global_transform)
	control.max_lead = PI
	control.yaw = atan2(-way.x, -way.z)
	control.pitch = asin(way.normalized().y)
	control.view_yaw = control.yaw
	control.view_pitch = control.pitch


func _move_mouse(relative: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.relative = relative
	_view._input(event)


func _click(on: bool) -> void:
	_button(MOUSE_BUTTON_LEFT, on)


func _right_click() -> void:
	_button(MOUSE_BUTTON_RIGHT, true)
	_button(MOUSE_BUTTON_RIGHT, false)


func _wheel(up: bool) -> void:
	_button(MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN, true)


func _button(index: MouseButton, on: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = index
	event.pressed = on
	_view._input(event)


func _key(code: Key, on: bool, shift: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = on
	event.shift_pressed = shift
	_h.viewport.push_input(event)


func _frames(count: int) -> void:
	for i in count:
		await tree.physics_frame
		await tree.process_frame
