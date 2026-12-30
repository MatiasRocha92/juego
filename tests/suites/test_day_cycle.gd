extends TestSuite

## JUG-316 (D630): la hora del día. El sol y el cielo por hora, la hora de siempre igual a lo que puso el autor de la escena,
## el reloj de la simulación, el panel, las cámaras del artillero y el laboratorio de vehículos.

const PLAY_SCENE: PackedScene = preload("res://content/maps/play/map_play.tscn")
const VEHICLE_LAB: PackedScene = preload("res://content/maps/labs/lab_vehicle.tscn")


func run() -> void:
	# La raíz entra al árbol en el primer cuadro.
	await tree.process_frame
	_check_sun()
	_check_kept_look()
	_check_fire_glow()
	await _check_blast_light()
	await _check_play()
	await _check_shafts()
	await _check_vehicle_lab()
	DayCycle._kept.clear()


func _check_sun() -> void:
	var sun := DayCycle.sun_direction(DayCycle.DEFAULT_HOUR)
	var author := Basis.from_euler(Vector3(deg_to_rad(-55), deg_to_rad(35), 0)).z
	check(rad_to_deg(sun.angle_to(author)) < 1.0, "a las 11:24 el sol está donde lo tenían las escenas (%.2f°)" % rad_to_deg(sun.angle_to(author)))
	check(DayCycle.sun_direction(6.5).x > 0.5 and DayCycle.sun_direction(19.0).x < -0.5, "sale por el este y se pone por el oeste")
	check(DayCycle.sun_height(DayCycle.NOON) > 55.0 and DayCycle.sun_height(0.75) < -15.0, "alto al mediodía, bajo el horizonte a medianoche")
	var last := -1.0
	var rises := true
	for height in range(-20, 60):
		var light := DayCycle.light_at(height)
		var now: float = (light[2] as Vector3).y
		rises = rises and now >= last
		last = now
	check(rises and is_equal_approx(last, 1.0), "cuanto más alto el sol, más luz del cielo")
	check(is_zero_approx(DayCycle.light_at(DayCycle.SUN_OUT_DEG)[0]), "la luz del sol ya es cero cuando pasa a ser la luna")


## JUG-335 (D649): la luz volumétrica: bruma por hora y altura, la opción que la apaga, y que no toca el recurso compartido.
func _check_shafts() -> void:
	var scene := Node3D.new()
	var world := WorldEnvironment.new()
	world.environment = preload("res://content/environments/battlefield_day.tres")
	scene.add_child(world)
	scene.add_child(DirectionalLight3D.new())
	tree.root.add_child(scene)
	var day := DayCycle.attach(scene, null, "luz")
	var shafts := LightShafts.attach(scene, day, func(_at: Vector3) -> float: return 3.0)
	var camera := Camera3D.new()
	scene.add_child(camera)
	camera.position = Vector3(0, 6, 0)
	camera.make_current()
	await tree.process_frame
	await tree.process_frame
	check(day.environment.volumetric_fog_enabled and not (world.environment == day.source) and not day.source.volumetric_fog_enabled,
		"la luz volumétrica se pone en la copia del ambiente, no en el recurso compartido")
	var low := float(shafts._material.get_shader_parameter(&"density"))
	camera.position.y = 60.0
	await tree.process_frame
	var high := float(shafts._material.get_shader_parameter(&"density"))
	check(high > 0.0 and high < low * 0.3 and is_equal_approx(float(shafts._material.get_shader_parameter(&"ground")), 3.0),
		"desde arriba hay menos bruma (%.4f a %.4f), apoyada en el terreno" % [low, high])
	check(float(LightShafts.at_hour(6.2)[0]) > 2.0 * float(LightShafts.at_hour(11.4)[0]) and LightShafts.at_hour(0.0) == LightShafts.at_hour(24.0),
		"más bruma al amanecer que al mediodía, sin salto a medianoche")
	shafts.add_room(Transform3D.IDENTITY, AABB(Vector3.ZERO, Vector3(5, 3, 5)))
	var kept := HudSettings.shared().light_shafts
	HudSettings.shared().set_light_shafts(false)
	check(not day.environment.volumetric_fog_enabled and not shafts._volume.visible and not shafts._rooms[0].visible, "la opción la apaga del todo")
	HudSettings.shared().set_light_shafts(true)
	check(day.environment.volumetric_fog_enabled and shafts._rooms[0].visible, "y la vuelve a prender")
	check(not NightVision._build(day.environment).volumetric_fog_enabled, "la cámara nocturna del artillero no la usa")
	HudSettings.shared().set_light_shafts(kept)
	scene.queue_free()
	await tree.process_frame


## Escena mínima: a la hora de siempre no cambia nada y el recurso compartido queda intacto.
func _check_kept_look() -> void:
	var shared: Environment = preload("res://content/environments/battlefield_day.tres")
	var top := (shared.sky.sky_material as ProceduralSkyMaterial).sky_top_color
	var exposure := shared.tonemap_exposure
	var scene := Node3D.new()
	var world := WorldEnvironment.new()
	world.environment = shared
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 35, 0)
	sun.light_energy = 1.4
	sun.light_color = Color(1, 0.94, 0.86)
	scene.add_child(world)
	scene.add_child(sun)
	tree.root.add_child(scene)
	var way := sun.basis.z
	var day := DayCycle.attach(scene, null, "prueba")
	var sky := day.environment.sky.sky_material as ProceduralSkyMaterial
	check(rad_to_deg(way.angle_to(sun.basis.z)) < 0.1 and is_equal_approx(sun.light_energy, 1.4) and sun.light_color.is_equal_approx(Color(1, 0.94, 0.86)),
		"a la hora de siempre el sol queda como lo puso el autor")
	check(sky.sky_top_color.is_equal_approx(top) and is_equal_approx(day.environment.tonemap_exposure, exposure) and is_equal_approx(DayCycle.level, 1.0),
		"a la hora de siempre el cielo y la exposición no cambian")
	day.hour = DayCycle.DEFAULT_HOUR + 1.0 / 60.0
	var before := sun.basis.z
	day.apply()
	check(rad_to_deg(before.angle_to(sun.basis.z)) < 1.0, "el sol no salta al pasar el primer minuto")
	day.set_hour(0.5)
	check(DayCycle.level < 0.3 and sun.light_energy > 0.05 and sun.light_energy < 0.6 and sun.basis.z.y > 0.3, "de noche alumbra la luna, desde arriba y poco (%.3f)" % sun.light_energy)
	check(DayCycle.eye > 1.5 and DayCycle.eye <= DayCycle.EYE_MAX and sky.sky_top_color.get_luminance() < top.get_luminance() * 0.4
		and is_equal_approx(day.environment.tonemap_exposure, exposure), "de noche, cielo oscuro y el ojo acostumbrado, sin tocar la exposición")
	day.set_moon(0.0)
	check(is_zero_approx(sun.light_energy), "sin luna no hay luz directa")
	check(scene.find_children("*", "DirectionalLight3D", true, false).size() == 1, "una sola luz direccional (el humo toma la primera que encuentra)")
	check((shared.sky.sky_material as ProceduralSkyMaterial).sky_top_color.is_equal_approx(top) and is_equal_approx(shared.tonemap_exposure, exposure),
		"el ambiente compartido por las escenas no se toca")
	day.set_hour(-1.0)
	check(is_equal_approx(day.hour, 23.0) and day.text() == "23:00:00", "la hora da la vuelta")
	scene.free()
	check(is_equal_approx(DayCycle.level, 1.0), "al salir de la escena la luz vuelve a la de siempre")


func _check_play() -> void:
	var map := MapData.create(128, "hora_prueba")
	map.add_spawn("A", Vector3(0, 0, 40), 0.0, 2)
	map.add_spawn("B", Vector3(0, 0, -50), 180.0, 1)
	var lab := await _open(map)
	var day := lab.day
	check(day != null and lab.day_panel != null and absf(day.hour - DayCycle.DEFAULT_HOUR) < 0.05, "la partida empieza de día")
	day.speed = 3600.0
	day.set_hour(12.0)
	for i in 60:
		await tree.physics_frame
	await tree.process_frame
	check(absf(day.hour - 13.0) < 0.1, "el reloj avanza con la simulación: 1 h por segundo (%s)" % day.text())
	tree.paused = true
	# El ciclo lee los últimos pasos de la simulación en este cuadro.
	await tree.process_frame
	await tree.process_frame
	var stopped := day.hour
	for i in 20:
		await tree.process_frame
	check(is_equal_approx(day.hour, stopped), "en pausa se detiene")
	_key(KEY_PERIOD, true)
	for i in 20:
		await tree.process_frame
	_key(KEY_PERIOD, false)
	await tree.process_frame
	check(day.hour > stopped, "«.» adelanta la hora también en pausa (%s)" % day.text())
	var after := day.hour
	for i in 5:
		await tree.process_frame
	check(is_equal_approx(day.hour, after), "al soltar la tecla se queda")
	tree.paused = false
	day.speed = 0.0
	_key(KEY_O, true)
	await tree.process_frame
	check(lab.day_panel.visible, "O abre el panel")
	(lab.day_panel.find_child("Noche", true, false) as Button).pressed.emit()
	await tree.process_frame
	check(is_equal_approx(day.hour, 0.5) and (lab.day_panel.find_child("Hour", true, false) as HSlider).value < 1.0, "el botón «Noche» pone las 0:30 y mueve la barra")
	(lab.day_panel.find_child("Hour", true, false) as HSlider).value = 19.5
	check(absf(day.hour - 19.5) < 0.02, "la barra pone la hora")
	_key(KEY_O, true)
	await tree.process_frame
	check(not lab.day_panel.visible, "O lo cierra")
	check(lab.game_menu.find_child("DayHour", true, false) != null, "está en el menú de Esc")
	# La cámara nocturna amplifica más cuanto menos luz hay; la térmica no depende del sol.
	day.set_hour(DayCycle.DEFAULT_HOUR)
	var view := lab.bmis.gunner_view
	var thermal: float = view._thermal_environment.ambient_light_energy
	check(is_equal_approx(NightVision.boost(), 1.0), "de día la cámara nocturna no suma ganancia")
	day.set_hour(0.5)
	check(NightVision.boost() > 4.0 and NightVision.boost() <= NightVision.BOOST_MAX, "de noche la cámara nocturna amplifica (×%.0f)" % NightVision.boost())
	check(view._thermal_environment.ambient_light_energy > thermal, "la térmica compensa la falta de sol")
	# Reiniciar conserva la hora elegida; otro mapa empieza de día.
	lab.queue_free()
	await tree.process_frame
	lab = await _open(map)
	check(absf(lab.day.hour - 0.5) < 0.05, "al reiniciar el mapa se conserva la hora elegida")
	lab.queue_free()
	await tree.process_frame


## JUG-317: qué fuegos alumbran un volumen de humo, y el color de ese humo.
func _check_fire_glow() -> void:
	FireGlow._fires.clear()
	var box := AABB(Vector3.ZERO, Vector3(10, 10, 10))
	FireGlow.put(1, [[Vector3(5, 5, 5), 4.0, 2.0, 1.5], [Vector3(40, 5, 5), 4.0, 9.0, 1.5]])
	FireGlow.put(2, [[Vector3(12, 5, 5), 4.0, 1.0, 1.5]])
	check(FireGlow.reaching(box).size() == 12, "solo los fuegos que llegan al humo")
	for k in 8:
		FireGlow.put(10 + k, [[Vector3(5, 5, 5), 4.0, 3.0 + k, 1.5]])
	var many := FireGlow.reaching(box)
	check(many.size() == FireGlow.MAX_FIRES * 6 and is_equal_approx(many[4], 10.0), "como mucho %d, los más fuertes" % FireGlow.MAX_FIRES)
	FireGlow._fires.clear()
	check(FireGlow.reaching(box).is_empty(), "sin fuegos no hay luz")
	var code: String = (load("res://game/effects/smoke_volume.gdshader") as Shader).code
	for part: String in ["ember_dark", "ember_bright"]:
		var numbers := code.get_slice("uniform vec3 %s = vec3(" % part, 1).get_slice(")", 0).split_floats(",")
		check(numbers.size() == 3 and numbers[1] < numbers[0] * 0.35 and numbers[2] < numbers[0] * 0.05,
			"el humo alumbrado (%s) es rojo o naranja, nunca blanco" % part)


## JUG-317: la explosión anota su fuego mientras arde y lo borra al apagarse; de noche su luz llega más lejos.
func _check_blast_light() -> void:
	var shell: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_artillery_155.tres")
	var stage := Node3D.new()
	tree.root.add_child(stage)
	var reach: Array[float] = []
	for bright: float in [1.0, DayCycle.EYE_MAX]:
		DayCycle.eye = bright
		var effect := ExplosionEffect.spawn(stage, Vector3.ZERO, shell, null, 7)
		reach.append(effect.fire_light.omni_range)
		effect._process(0.05)
		var burning := FireGlow.count()
		effect._process(SmokeFluid.MUSHROOM_SECONDS)
		check(burning == 1 and FireGlow.count() == 0, "alumbra el humo solo mientras arde (%d, %d)" % [burning, FireGlow.count()])
		var cut := ExplosionEffect.spawn(stage, Vector3.ZERO, shell, null, 7)
		cut._process(0.05)
		cut.free()
		check(FireGlow.count() == 0, "si se corta antes, tampoco queda")
	DayCycle.eye = 1.0
	check(reach[1] > reach[0] * 1.8, "de noche la luz llega más lejos (%.0f y %.0f m)" % [reach[0], reach[1]])
	stage.queue_free()
	await tree.process_frame


func _check_vehicle_lab() -> void:
	var lab := VEHICLE_LAB.instantiate() as VehicleLab
	tree.root.add_child(lab)
	await tree.process_frame
	check(lab.day != null and lab.day_panel != null, "el laboratorio de vehículos también tiene la hora")
	lab.day.set_hour(20.6)
	check(DayCycle.level < 0.4, "y oscurece")
	lab.queue_free()
	await tree.process_frame


func _open(map: MapData) -> MapLab:
	MapLab.pending_map = map
	var lab := PLAY_SCENE.instantiate() as MapLab
	tree.root.add_child(lab)
	while not lab.is_ready_for_commands:
		await tree.physics_frame
	return lab


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	tree.root.push_input(event)
