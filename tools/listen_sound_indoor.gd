extends SceneTree

## JUG-197 (S-4): demostración para ESCUCHAR las fuentes dentro de edificios, con auriculares. Dura
## ~80 s y anuncia en la consola cada parte. El mismo disparo a la misma distancia (unos 31 m), en este
## orden:
##   1. Afuera, al aire libre (la referencia).
##   2. Dentro de una casa con la puerta cerrada y sin ventanas: apagado (sin agudos) y más bajo.
##   3. La misma casa con la puerta tumbada, en línea con vos: sale por la puerta, casi claro.
##   4. Otra casa con la pared de atrás rota (brecha) hacia vos: sale por la brecha, casi claro.
##   5. Una casa con una ventana hacia vos: sale por la ventana, casi claro.
##   6. Una granada afuera y la misma dentro de una casa cerrada.
## JUG-198 (S-4b), casas en el medio (disparos en la calle, a unos 42 m):
##   7. Al aire libre y después detrás de 1 casa: apagado y más bajo (2 paredes), con el eco de la calle.
##   8. Detrás de 3 casas en fila: más apagado y bajo (tope de 3 paredes), pero se sigue oyendo.
##   9. La misma casa más cerca con la cámara baja (apagado) y con la cámara alta: la línea pasa por
##      encima de los techos y suena claro.
## Las partes 7 a 9 apagan el rodeo (S-4c) para oír la regla de las paredes sola.
## JUG-200 (S-4c), el sonido dobla las esquinas (con el rodeo encendido, como en el juego):
##  10. A la vuelta de la esquina de una manzana: primero a través de las casas (rodeo apagado: apagado)
##      y después por la calle (claro, con menos agudos, un poco más bajo y apenas más tarde).
##  11. Calle entre dos filas de casas, el oyente detrás de una fila: calle abierta al final (el sonido
##      dobla al final de la fila, claro) y la misma calle cerrada por otras casas (apagado, a través).
##  12. Variación de volumen: el mismo disparo sin variación y con ±4 dB (cada uno un poco distinto).
## Los sonidos son de prueba (generados por código): sirven para oír las reglas, no para juzgar el
## realismo. La consola dice, para cada parte, qué calculó el sonido (paredes, abertura, apagado).
## Uso: Godot_v4.7.2-stable_win64.exe --path . --script res://tools/listen_sound_indoor.gd

const GRENADE: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_frag_grenade.tres")
## Dónde está el oyente respecto de la fuente (unos 31 m, en diagonal).
const OFFSET_FRONT: Vector3 = Vector3(18, 0, -25)
const OFFSET_BACK: Vector3 = Vector3(18, 0, 25)
const OFFSET_EAST: Vector3 = Vector3(25, 0, 18)
const CAMERA_HEIGHT: float = 10.0
const SHOTS: int = 4
## S-4b: la casa sola y la primera de las tres en fila; la calle de la fuente queda 12 m al sur.
const STREET_ONE: Vector3 = Vector3(240, 0, 0)
const STREET_ROW: Vector3 = Vector3(360, 0, 0)
const STREET_OPEN: Vector3 = Vector3(480, 0, 0)
const IN_THE_STREET: Vector3 = Vector3(2, 1.5, -12)
const HIGH_CAMERA: float = 60.0
## S-4c: manzana de 2 × 2 casas, calle entre dos filas de 4 casas (abierta) y la misma cerrada al final.
const CORNER_BLOCK: Vector3 = Vector3(240, 0, 200)
const STREET_OPEN_END: Vector3 = Vector3(360, 0, 200)
const STREET_CLOSED_END: Vector3 = Vector3(480, 0, 200)
## A la vuelta de la esquina: la fuente en la calle de abajo, el oyente en la calle de la derecha.
const CORNER_SOURCE: Vector3 = Vector3(-10, 1.5, -6.5)
const CORNER_EAR: Vector3 = Vector3(17, 0, 15)
## Calle entre filas: la fuente en la calle, el oyente detrás de la primera fila, cerca del final.
const ROW_SOURCE: Vector3 = Vector3(5, 1.5, 10)
const ROW_EAR: Vector3 = Vector3(45, 0, -14)
const VARIATION_DB: float = 4.0

var _service: SoundService
var _rifle: WeaponDefinition
var _last: SoundCueReport


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	print("Controlador de audio: %s" % AudioServer.get_driver_name())
	var world := Node3D.new()
	root.add_child(world)
	# Sin una Camera3D en el viewport los reproductores 3D no suenan.
	var camera := Camera3D.new()
	camera.position = Vector3(0, 30, 20)
	world.add_child(camera)
	camera.make_current()
	_service = SoundService.new()
	root.add_child(_service)
	_service.setup(null, VoicePool.DEFAULT_VOICES, SoundMixSettings.new())
	_rifle = load("res://content/definitions/weapons/rifle_provisional.tres")
	var open_point := Vector3(-120, 0, 0)
	var closed_house := SoundTestHouse.build(world, Vector3(0, 0, 0), false, "BLD-DEMO-DOOR")
	var breach_house := SoundTestHouse.build(world, Vector3(120, 0, 0), false, "BLD-DEMO-BREACH")
	var window_house := SoundTestHouse.build(world, Vector3(0, 0, 120), true, "BLD-DEMO-WINDOW")
	var grenade_house := SoundTestHouse.build(world, Vector3(0, 0, -120), false, "BLD-DEMO-GRENADE")
	SoundTestHouse.break_wall(breach_house)
	# S-4b: una casa sola y tres en fila, entre la calle y el oyente.
	var street_house := SoundTestHouse.build(world, STREET_ONE, false, "BLD-DEMO-STREET")
	var street_list: Array[Building] = [closed_house, breach_house, window_house, grenade_house, street_house]
	for i in 3:
		street_list.append(SoundTestHouse.build(world, STREET_ROW + Vector3(0, 0, 14.0 * i), false, "BLD-DEMO-ROW%d" % i))
	# S-4c: manzana de 2 × 2 casas pegadas; calle entre dos filas de 4 casas, abierta y cerrada al final
	# por tres casas giradas.
	for i in 4:
		street_list.append(SoundTestHouse.build(world, CORNER_BLOCK + Vector3(9.0 * (i % 2), 0, 7.0 * (i / 2)), false, "BLD-DEMO-K%d" % i))
	for base: Vector3 in [STREET_OPEN_END, STREET_CLOSED_END]:
		for i in 4:
			for z: float in [0.0, 20.0]:
				street_list.append(SoundTestHouse.build(world, base + Vector3(9.0 * i, 0, z), false, "BLD-DEMO-S%d-%d-%d" % [int(base.x), i, int(z)]))
	for i in 3:
		var closing := SoundTestHouse.build(world, STREET_CLOSED_END + Vector3(36.0, 0, -1.0 + 8.0 * i), false, "BLD-DEMO-C%d" % i)
		closing.rotate_y(PI * 0.5)
		street_list.append(closing)
	_service.buildings = street_list
	# Partes 7 a 9: la regla de las paredes sola (sin rodeo); la parte 10 lo enciende.
	_service.occlusion.detours_enabled = false
	# Se anota el último estampido o explosión (no los impactos, cracks ni escombros).
	_service.cue_scheduled.connect(func(report: SoundCueReport) -> void:
		var id := report.event_id
		if not ("impact" in id or "crack" in id or "debris" in id):
			_last = report)
	await _wait(1.0)

	print("\n1. AFUERA: disparos al aire libre a 31 m. Es la referencia: golpe seco con agudos.")
	await _shots(open_point, OFFSET_FRONT)

	print("\n2. ADENTRO, PUERTA CERRADA Y SIN VENTANAS: el mismo disparo dentro de una casa. Más bajo y apagado,")
	print("   como si lo oyeras a través de la pared (se cortan los agudos por encima de 800 Hz).")
	await _shots(closed_house.global_position, OFFSET_FRONT)

	print("\n3. PUERTA ABIERTA: la misma casa con la puerta tumbada, en línea con vos. El sonido sale por la puerta:")
	print("   casi tan claro como afuera (un poco menos de agudos).")
	SoundTestHouse.open_door(closed_house)
	await physics_frame
	await _shots(closed_house.global_position, OFFSET_FRONT)

	print("\n4. PARED ROTA: otra casa con una brecha en la pared que da hacia vos. Sale por la brecha, casi claro.")
	await _shots(breach_house.global_position, OFFSET_BACK)

	print("\n5. VENTANA: una casa con una ventana hacia vos. Sale por la ventana, casi claro.")
	await _shots(window_house.global_position, OFFSET_EAST)

	print("\n6. GRANADA: primero afuera, después dentro de una casa cerrada (golpe sordo, sin el eco brillante de afuera).")
	for at: Vector3 in [open_point, grenade_house.global_position]:
		_service.set_listener_point(at + OFFSET_FRONT, CAMERA_HEIGHT)
		var report := ExplosionService.ExplosionReport.new()
		report.explosive_id = GRENADE.explosive_id
		report.definition = GRENADE
		report.origin = at
		_service._on_exploded(report)
		_describe("   granada")
		await _wait(3.5)

	print("\n7. EN LA CALLE: primero al aire libre (referencia) y después el mismo disparo detrás de 1 casa.")
	print("   Detrás de la casa: más bajo y apagado (2 paredes), pero con el eco de la calle.")
	await _street_shots(STREET_OPEN + IN_THE_STREET, STREET_OPEN + Vector3(2, 0, 30), 0.0)
	await _street_shots(STREET_ONE + IN_THE_STREET, STREET_ONE + Vector3(2, 0, 30), 0.0)

	print("\n8. DETRÁS DE 3 CASAS: más apagado y bajo todavía (tope de 3 paredes), pero nunca desaparece.")
	await _street_shots(STREET_ROW + IN_THE_STREET, STREET_ROW + Vector3(2, 0, 50), 0.0)

	print("\n9. POR ENCIMA DE LOS TECHOS: la casa sola, más cerca. Primero con la cámara baja (apagado) y después")
	print("   con la cámara alta (%.0f m): desde arriba la línea pasa por encima del techo y suena claro." % HIGH_CAMERA)
	await _street_shots(STREET_ONE + IN_THE_STREET, STREET_ONE + Vector3(2, 0, 15), 0.0)
	await _street_shots(STREET_ONE + IN_THE_STREET, STREET_ONE + Vector3(2, 0, 15), HIGH_CAMERA)

	var occlusion := _service.occlusion
	occlusion.detours_enabled = true
	print("\n10. A LA VUELTA DE LA ESQUINA: una manzana de 4 casas entre el disparo (en la calle de abajo) y vos")
	print("    (en la calle de la derecha). Primero como antes, atravesando las casas (apagado y bajo); después")
	print("    como ahora: el sonido dobla la esquina por la calle (claro, con menos agudos, apenas más tarde).")
	occlusion.detours_enabled = false
	await _street_shots(CORNER_BLOCK + CORNER_SOURCE, CORNER_BLOCK + CORNER_EAR, 0.0)
	occlusion.detours_enabled = true
	_service.clear()
	await _street_shots(CORNER_BLOCK + CORNER_SOURCE, CORNER_BLOCK + CORNER_EAR, 0.0)

	print("\n11. CALLE ENTRE CASAS: el disparo en una calle entre dos filas de casas; vos detrás de la primera fila,")
	print("    cerca del final. Calle abierta: el sonido sale por la calle y dobla al final de la fila (claro, con")
	print("    eco de calle). Después la misma calle cerrada al final por otras casas: llega a través (apagado).")
	await _street_shots(STREET_OPEN_END + ROW_SOURCE, STREET_OPEN_END + ROW_EAR, 0.0)
	await _street_shots(STREET_CLOSED_END + ROW_SOURCE, STREET_CLOSED_END + ROW_EAR, 0.0)

	print("\n12. VARIACIÓN DE VOLUMEN: el mismo disparo a 20 m, primero siempre igual y después con ±%.0f dB al azar." % VARIATION_DB)
	var shot := _service.shots.test_shot
	for spread: float in [0.0, VARIATION_DB]:
		shot.volume_variation_db = spread
		_service.set_listener_point(STREET_OPEN + Vector3(0, 0, 60), CAMERA_HEIGHT)
		var offsets := PackedStringArray()
		for i in SHOTS + 2:
			var report := _service.play_cue(shot, STREET_OPEN + Vector3(0, 1.5, 40))
			await _wait(0.7)
			offsets.append("%+.1f" % report.volume_variation_db)
		print("    ±%.0f dB: desvíos de cada disparo %s dB" % [spread, ", ".join(offsets)])
		await _wait(1.0)
	shot.volume_variation_db = 0.0

	print("\nFin. Cálculos de paredes adentro: %d (desde la memoria: %d); casas en el medio: %d (desde la memoria: %d); rodeos buscados: %d; rayos tirados: %d."
		% [occlusion.evaluations, occlusion.cache_hits, occlusion.between_evaluations, occlusion.between_hits,
			occlusion.detour_searches, occlusion.rays])
	_service.clear()
	_service.queue_free()
	await _wait(0.5)
	quit(0)


## SHOTS disparos desde el centro de `house_center` (a 1,5 m de alto), con el oyente en `offset`.
func _shots(center: Vector3, offset: Vector3) -> void:
	_service.set_listener_point(center + offset, CAMERA_HEIGHT)
	var muzzle := center + Vector3(-1.0, 1.5, 0.5)
	for i in SHOTS:
		# La bala para en el suelo a 2 m (su impacto suena según el lugar).
		_service.play_shot(muzzle, muzzle + Vector3(0.0, -1.5, -2.0), _rifle)
		if i == 0:
			_describe("   disparo")
		await _wait(0.8)
	await _wait(1.2)


## S-4b: SHOTS disparos desde `muzzle` (en la calle) con el oyente en `listener` y la cámara a
## `camera_height` m.
func _street_shots(muzzle: Vector3, listener: Vector3, camera_height: float) -> void:
	_service.set_listener_point(listener, camera_height)
	for i in SHOTS:
		_service.play_shot(muzzle, muzzle + Vector3(0.0, -1.5, -2.0), _rifle)
		if i == 0:
			_describe("   disparo")
		await _wait(0.8)
	await _wait(1.2)


func _describe(what: String) -> void:
	if _last == null:
		print("%s: (no se programó ningún sonido)" % what)
		return
	var where := _last.occlusion_text()
	print("%s: %s; %.0f m; llega en %.2f s; %.1f dB; bus %s" % [what, where if not where.is_empty() else "afuera",
		_last.ground_distance, _last.delay, _last.gain_db, _last.bus])


## Espera `seconds` de tiempo real.
func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout
