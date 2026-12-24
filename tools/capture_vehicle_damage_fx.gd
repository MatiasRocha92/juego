extends SceneTree

## JUG-227: capturas de los efectos del daño de vehículos (VehicleDamageEffects) sobre el Bradley del laboratorio de
## vehículos, llamando a la API directamente (sin la simulación del daño de JUG-226). Con ventana (GPU):
##   Godot --resolution 1600x900 --fixed-fps 60 --path . --script res://tools/capture_vehicle_damage_fx.gd -- <carpeta> [modo]
## Modos (por defecto `todo`; varios separados por comas):
## - `rebote`: rebotes rasantes de 12,7 y 25 mm en el costado del casco (cuadros 0, 1, 2 y 4 de cada uno, y una
##   ráfaga de 25 mm de 1 s).
## - `marcas`: rayones, agujeros de 12,7/25 mm y quemaduras en el costado y la torreta (recién hechas y frías).
## - `incendio`: incendio de motor (adelante a la derecha) a los 0, 5, 20 y 60 s, de cerca y de lejos.
## - `cookoff`: deflagración de la munición por las dos escotillas de la torreta (0,3, 1, 2 y 4 s).
## - `explosion`: explosión del vehículo (cuadros 1, 3, 8, 20, 45, 90 y 180).
## - `quemado`: el casco quemado (0, 0,5 y 1) con marcas, al lado de un vehículo sano.
## - `medida`: costo con ventana (cuadro, dibujo GPU y CPU; 480 cuadros por caso): `base` sin nada, `rafaga` 200
##   disparos/min con rebotes y marcas, `dos_fuegos` dos vehículos incendiándose, `cookoff`.
## JUG-229 (modos nuevos; los de arriba siguen):
## - `impacto`: impacto que no perfora de 12,7 (rayón) y de 25 mm (quemadura), solo con la marca (el impacto se
##   dibuja solo): cuadros 1, 2, 3, 6, 15 y 40 de cerca, y la marca resultante de cerca y desde la cámara de RTS a
##   34 m.
## - `rts`: marcas de 12,7 y 25 mm (agujeros, rayones, quemadura) en el casco, la torreta y la rampa vistas con la
##   cámara de RTS (fov 40°, inclinación 42–60°) a 20, 34 y 50 m; imprime su tamaño en píxeles.
## - `perforacion`: perforación de 25 mm con humo del agujero (0,1/1/3 s) y salida por la otra cara (exit_spall).
## - `heat`: impacto de cohete HEAT (heat_jet) con perforación y salida: cuadros 1, 2, 3, 6, 15, 40 y 120.
## - `real`: disparos de prueba del laboratorio (test_shot: la simulación de daño real de JUG-226 con el dibujo del
##   laboratorio) de 12,7, 25 HEI-T y 25 APDS-T al costado, vistos con la cámara de RTS a 34 m.
## - `medida` suma los casos `rafaga127` y `explosion`.
## JUG-231:
## - `tipos`: cada tipo de impacto con su munición (12,7 API, 25 HEI, 25 APDS, rebote de 25 mm con trazador, 30 mm que
##   perfora y sale, RPG): cuadros 1, 2, 3, 6, 15 y 40 de cerca, y los cuadros 2 y 15 desde la cámara de RTS a 34 m.
## - `costo`: tiempo de CPU de cada llamada de impacto (media de 40, cada una en su cuadro) y una ráfaga de 25 mm.
## Las capturas congelan el árbol (paused) mientras se guarda la imagen. Detrás del vehículo hay una pared verde
## oscura (como en capture_bradley_shot.gd) para que se lea el humo.

const LAB_SCENE: String = "res://content/maps/labs/lab_vehicle.tscn"

var _out_dir: String
var _lab: VehicleLab
var _fx: VehicleDamageEffects


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_out_dir = args[0] if not args.is_empty() else OS.get_user_data_dir()
	var mode := args[1] if args.size() > 1 else "todo"
	DirAccess.make_dir_recursive_absolute(_out_dir)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var modes: PackedStringArray = ["rebote", "impacto", "rts", "perforacion", "heat", "real", "marcas", "incendio", "cookoff",
		"explosion", "quemado"] if mode == "todo" else mode.split(",")
	for m in modes:
		await _open()
		await call(m)
		await _close()
	quit()


func _open() -> void:
	_lab = (load(LAB_SCENE) as PackedScene).instantiate()
	_lab.manual_control = false
	_lab.with_sound = false
	root.add_child(_lab)
	await _physics(2)
	for node in _lab.find_children("*", "CanvasLayer", true, false):
		(node as CanvasLayer).visible = false
	_lab.camera_locked = true
	var v := _lab.vehicle
	v.place_on_ground(Vector3(60.0, VehicleLab.ground_height(60.0, 80.0), 80.0), 0.0)
	v.aim_angles(0.0, 0.0)
	# JUG-239 `sin_pared`: sin la pared oscura de fondo (para comparar con la luz del laboratorio y la referencia).
	if not OS.get_cmdline_user_args().has("sin_pared"):
		_add_backdrop(v)
	_fx = VehicleDamageEffects.new()
	_fx.name = "VehicleDamageEffects"
	# `sin_humo` (medida): sin el humo en el fluido, para separar el costo de las llamas del del volumen.
	_fx.smoke_volumes = null if OS.get_cmdline_user_args().has("sin_humo") else _lab.smoke_volumes
	# `presupuesto` (medida): lo sólido con el presupuesto por cuadro del laboratorio principal (Lab.SOLID_BUDGET_USEC);
	# lab_vehicle no lo pone y el primer trozo que piden las chispas se arma entero en un cuadro (~500 ms).
	if OS.get_cmdline_user_args().has("presupuesto"):
		_lab.solids.frame_budget_usec = Lab.SOLID_BUDGET_USEC
	# `sin_solidos` (medida): chispas sin choques (diagnóstico del costo de armar lo sólido).
	_fx.solids = null if OS.get_cmdline_user_args().has("sin_solidos") else _lab.solids
	# JUG-235 `sin_ajuste`: marcas y efectos sobre el punto pedido (como antes), para comparar.
	_fx.snap_to_visible = not OS.get_cmdline_user_args().has("sin_ajuste")
	_lab.add_child(_fx)
	# Viento fijo (el de siempre) para comparar capturas.
	for vol in _lab.smoke_volumes.volumes:
		vol.vary_wind = false
	await _physics(120)


func _add_backdrop(v: TrackedVehicle) -> void:
	var wall := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.0, 30.0, 120.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.13, 0.2, 0.12)
	material.roughness = 1.0
	box.material = material
	wall.mesh = box
	_lab.add_child(wall)
	wall.global_transform = v.global_transform * Transform3D(Basis.IDENTITY, Vector3(-40.0, 13.0, -10.0))


func _close() -> void:
	_lab.queue_free()
	await _physics(3)


# --- Partes del Bradley (caja en coordenadas del vehículo) ----------------------------------

## Caja (coordenadas del vehículo) de la malla llamada `mesh_name` (solo ella, sin sus hijas).
func _mesh_box(v: TrackedVehicle, mesh_name: String) -> AABB:
	var mesh := v.find_child(mesh_name, true, false) as MeshInstance3D
	if mesh == null or mesh.mesh == null:
		return AABB(Vector3(-1.7, 0.3, -3.3), Vector3(3.4, 1.7, 6.6))
	return (v.global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()


func _hull_box(v: TrackedVehicle) -> AABB:
	return _mesh_box(v, "Hull")


func _turret_box(v: TrackedVehicle) -> AABB:
	return _mesh_box(v, "Turret")


## Motor del Bradley: adelante a la derecha del casco (−z adelante, +x derecha), sobre la cubierta.
func _engine_point(v: TrackedVehicle) -> Vector3:
	var hull := _hull_box(v)
	var x := hull.position.x + hull.size.x * 0.72
	var z := hull.position.z + hull.size.z * 0.22
	return _surface_down(v, Vector3(x, hull.end.y + 0.5, z))


## Escotillas de la torreta (jefe a la derecha, tirador a la izquierda), sobre el techo.
func _hatches(v: TrackedVehicle) -> Array[Vector3]:
	var t := _turret_box(v)
	var c := t.get_center()
	var out: Array[Vector3] = []
	for s in [-1.0, 1.0]:
		out.append(_surface_down(v, Vector3(c.x + s * t.size.x * 0.24, t.end.y + 0.5, c.z + t.size.z * 0.12)))
	return out


## Baja desde `local_above` hasta la superficie del vehículo (rayo a la capa de vehículos y torreta).
func _surface_down(v: TrackedVehicle, local_above: Vector3) -> Vector3:
	var from := v.global_transform * local_above
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 4.0, TrackedVehicle.VEHICLE_LAYER | TrackedVehicle.TURRET_LAYER)
	var hit := v.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return local_above - Vector3(0.0, 0.5, 0.0)
	return v.global_transform.affine_inverse() * (hit["position"] as Vector3)


## Punto del costado derecho del casco a la altura `y` y a lo largo `z` (local), con su normal: en la chapa que se ve
## (la caja de la malla del casco; la colisión del Bradley queda ~0,7 m adentro de los faldones).
func _side_point(v: TrackedVehicle, y: float, z: float) -> Array:
	var hull := _hull_box(v)
	return [Vector3(hull.end.x - 0.01, y, z), Vector3.RIGHT]


# --- Modos ----------------------------------------------------------------------------------

## JUG-231: [nombre, calibre, tipo de munición, acción] de los casos de `tipos` y `costo`.
const TYPE_CASES: Array = [
	["127_api", 12.7, ArmorPenetration.Kind.AP, "impact"],
	["25_hei", 25.0, ArmorPenetration.Kind.HEI, "impact"],
	["25_apds", 25.0, ArmorPenetration.Kind.APDS, "impact"],
	["25_rebote", 25.0, ArmorPenetration.Kind.APDS, "ricochet"],
	["127_rebote", 12.7, ArmorPenetration.Kind.AP, "ricochet"],
	["30_perfora", 30.0, ArmorPenetration.Kind.AP, "penetration"],
	["rpg", 93.0, ArmorPenetration.Kind.HEAT, "heat"],
]


func _type_shot(v: TrackedVehicle, c: Array, hit: Array) -> void:
	var p: Vector3 = v.global_transform * (hit[0] as Vector3)
	var n: Vector3 = (v.global_transform.basis * (hit[1] as Vector3)).normalized()
	var along := v.global_transform.basis.z.normalized()
	var cal: float = c[1]
	var kind: int = c[2]
	# Llega con 25° de costado y algo de arriba (como el tirador del panel a 100 m).
	var in_dir := (-n + along * 0.45 - Vector3.UP * 0.1).normalized()
	match String(c[3]):
		"impact":
			_fx.add_mark(v, hit[0], hit[1], cal, 2 if kind == ArmorPenetration.Kind.HEI else 0)
			_fx.impact(p, n, in_dir, cal, kind)
		"ricochet":
			_fx.add_mark(v, hit[0], hit[1], cal, 0)
			var rasant := (along - n * 0.27).normalized()
			_fx.ricochet(p, n, rasant, (along + n * 0.2 + Vector3.UP * 0.05).normalized(), cal, kind)
		"penetration":
			_fx.add_mark(v, hit[0], hit[1], cal, 1)
			_fx.penetration(p, n, in_dir, cal, kind)
			# Sale por la otra cara.
			var hull := _hull_box(v)
			var out_local := Vector3(hull.position.x + 0.01, (hit[0] as Vector3).y - 0.2, (hit[0] as Vector3).z - 0.6)
			_fx.exit_spall(v.global_transform * out_local, in_dir, cal, kind)
		"heat":
			_fx.add_mark(v, hit[0], hit[1], 85.0, 2)
			_fx.add_mark(v, hit[0], hit[1], 40.0, 1)
			_fx.heat_jet(p, n, in_dir, 0.12)
			_fx.penetration(p, n, in_dir, 40.0, kind)


func tipos() -> void:
	var v := _lab.vehicle
	_fx.auto_impacts = false
	var hit: Array = _side_point(v, 1.2, -0.3)
	var p: Vector3 = v.global_transform * (hit[0] as Vector3)
	var n: Vector3 = (v.global_transform.basis * (hit[1] as Vector3)).normalized()
	for c: Array in TYPE_CASES:
		var far := String(c[0]) == "rpg"
		_look_world(p + n * (11.0 if far else 6.0) + Vector3.UP * (2.2 if far else 1.2) + v.global_transform.basis.z * 2.5,
			p + Vector3.UP * 0.2)
		await _physics(2)
		_type_shot(v, c, hit)
		await _sequence("80_%s" % c[0], [1, 2, 3, 6, 15, 40])
		await _physics(240)
	for c: Array in TYPE_CASES:
		_rts_view(v, 34.0, 60.0)
		await _physics(2)
		_type_shot(v, c, hit)
		await _sequence("81_rts34_%s" % c[0], [2, 15])
		await _physics(240)


## JUG-235: [nombre, mira local, dispersión local, de dónde viene el tiro (local), cámara (local)] de `superficie`.
const SURFACE_ZONES: Array = [
	["costado", Vector3(1.6, 1.2, 0.0), Vector3(0.0, 0.4, 2.0), Vector3(1.0, 0.08, 0.15), Vector3(6.5, 2.2, 3.5)],
	["frente", Vector3(0.0, 1.1, -3.2), Vector3(1.0, 0.35, 0.0), Vector3(0.15, 0.1, -1.0), Vector3(2.5, 2.6, -8.5)],
	["trasera", Vector3(0.0, 1.1, 3.2), Vector3(1.0, 0.4, 0.0), Vector3(-0.15, 0.1, 1.0), Vector3(-2.5, 2.4, 8.5)],
	["torreta", Vector3(0.6, 2.35, -0.4), Vector3(0.0, 0.2, 0.7), Vector3(1.0, 0.15, 0.1), Vector3(5.5, 3.6, 2.5)],
	["techo", Vector3(0.0, 2.0, 1.4), Vector3(1.0, 0.0, 1.2), Vector3(0.4, 1.0, 0.3), Vector3(4.0, 6.5, 6.0)],
	["faldones", Vector3(1.6, 0.65, 0.0), Vector3(0.0, 0.12, 2.6), Vector3(1.0, 0.0, 0.1), Vector3(6.0, 1.6, 3.0)],
]


## JUG-235: impactos del panel (Bradley invencible) en varias zonas, de cerca: ráfaga mezclada (25 HEI, 25 APDS,
## 12,7, 30 mm) y fotos en pleno efecto, con las marcas solas y con la torreta girada 90° (las del casco no se mueven).
## Al final, una ráfaga vista a 34 m. `sin_ajuste`: como antes de JUG-235 (para comparar en la misma pose).
func superficie() -> void:
	var v := _lab.vehicle
	_lab.set_test_invulnerable(true)
	_lab.damage_effects.snap_to_visible = not OS.get_cmdline_user_args().has("sin_ajuste")
	_fx.auto_impacts = false
	const WEAPONS: Array[int] = [2, 3, 1, 4, 2, 3, 2, 1]
	for zone: Array in SURFACE_ZONES:
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(String(zone[0]))
		var xf := v.global_transform
		var aim: Vector3 = zone[1]
		_look(v, zone[4], aim)
		await _physics(2)
		for k in WEAPONS.size():
			var spread: Vector3 = zone[2]
			var local := aim + Vector3(rng.randf_range(-1.0, 1.0) * spread.x, rng.randf_range(-1.0, 1.0) * spread.y,
				rng.randf_range(-1.0, 1.0) * spread.z)
			var target := xf * local
			_lab.test_shot(target + xf.basis * (zone[3] as Vector3).normalized() * 80.0, target, WEAPONS[k])
			await _physics(4)
		await _sequence("90_%s" % zone[0], [2, 8])
		await _physics(240)
		# Las marcas sin el humo delante (el de la ráfaga sigue un rato).
		var smoke := _lab.smoke_volumes as Node3D
		smoke.visible = false
		await _sequence("91_%s_marcas" % zone[0], [1])
		v.aim_angles(PI * 0.5, 0.0)
		await _physics(150)
		await _sequence("92_%s_torreta_girada" % zone[0], [1])
		smoke.visible = true
		v.aim_angles(0.0, 0.0)
		await _physics(150)
		_lab.dev_repair_all()
		await _physics(30)
	_rts_view(v, 34.0, 60.0)
	await _physics(2)
	var xf2 := v.global_transform
	for k in WEAPONS.size():
		var target := xf2 * Vector3(1.6, 1.0 + 0.1 * k, -1.5 + 0.4 * k)
		_lab.test_shot(target + xf2.basis * Vector3(1.0, 0.1, 0.3).normalized() * 80.0, target, WEAPONS[k])
		await _physics(4)
	await _sequence("93_rts34", [2, 60])


## JUG-239: video de una ráfaga de 25 mm del panel sobre el Bradley invencible (3,3 tiros/s como el M242: casi todos
## HEI-T, uno de cada cuatro APDS-T, y algunos que fallan y pegan en el suelo al lado), a 30 cuadros/s: desde un dron a
## ~70 m con zoom (fov 22°: el vehículo ocupa en pantalla lo mismo que en la referencia), en la cámara de RTS (fov
## 40° a ~40 m) y de cerca (12 m). Cuadros `rafaga_<vista>_NNNN.png` (se arman con ffmpeg). `solo_cerca`: solo cerca.
func rafaga() -> void:
	var v := _lab.vehicle
	_lab.set_test_invulnerable(true)
	_fx.auto_impacts = false
	var views: Array = [["dron", Vector3(-48.0, 42.0, -30.0), 22.0], ["rts", Vector3(-26.0, 28.0, -14.0), 40.0],
		["cerca", Vector3(-9.0, 3.2, -6.0), 60.0]]
	if OS.get_cmdline_user_args().has("solo_cerca"):
		views = [views[2]]
	for view: Array in views:
		var xf := v.global_transform
		_lab.camera.fov = view[2]
		_look(v, view[1], Vector3(0.0, 1.0, 0.0))
		await _physics(30)
		var rng := RandomNumberGenerator.new()
		rng.seed = 239
		var frame := 0
		for step in 240:
			if step % 18 == 0 and step < 200:
				var shot := step / 18
				var weapon := 3 if shot % 4 == 3 else 2
				var target := xf * Vector3(-1.6, rng.randf_range(0.7, 1.8), rng.randf_range(-2.4, 2.4))
				if shot % 5 == 2:
					# Falla: pega en el suelo al lado del vehículo.
					var g := xf * Vector3(rng.randf_range(-4.5, -2.4), 0.0, rng.randf_range(-3.0, 3.0))
					target = Vector3(g.x, VehicleLab.ground_height(g.x, g.z), g.z)
				_lab.test_shot(target + xf.basis * Vector3(-1.0, 0.12, -0.35).normalized() * 150.0, target, weapon)
			await physics_frame
			if step % 2 == 0:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(_out_dir.path_join("rafaga_%s_%04d.png" % [view[0], frame]))
				frame += 1
		print("[CAPTURA] ráfaga %s: %d cuadros" % [view[0], frame])
		_lab.dev_repair_all()
		await _physics(240)


func costo() -> void:
	var v := _lab.vehicle
	_fx.auto_impacts = false
	var hit: Array = _side_point(v, 1.2, -0.3)
	_rts_view(v, 34.0, 60.0)
	await _physics(10)
	for c: Array in TYPE_CASES:
		var total := 0
		var worst := 0
		for i in 40:
			var t0 := Time.get_ticks_usec()
			_type_shot(v, c, hit)
			var us := Time.get_ticks_usec() - t0
			total += us
			worst = maxi(worst, us)
			await _physics(20 if String(c[3]) != "heat" else 60)
		print("[COSTO] %s: %.3f ms por impacto (peor %.3f ms), chispas finas %d, gruesas %d" % [c[0], total / 40000.0,
			worst / 1000.0, _fx.impact_fx().fine.count(), _fx.impact_fx().coarse.count()])
		await _physics(120)

func rebote() -> void:
	var v := _lab.vehicle
	var hit: Array = _side_point(v, 1.2, -0.5)
	var p: Vector3 = v.global_transform * (hit[0] as Vector3)
	var n: Vector3 = (v.global_transform.basis * (hit[1] as Vector3)).normalized()
	_look_world(p + n * 4.5 + Vector3.UP * 0.8 + v.global_transform.basis.z * 2.5, p)
	for cal in [12.7, 25.0]:
		# Llega casi rasante (15° sobre la placa) desde adelante y sale rasante hacia atrás.
		var along := v.global_transform.basis.z.normalized()
		var in_dir := (along - n * 0.27).normalized()
		var out_dir := (along + n * 0.2 + Vector3.UP * 0.05).normalized()
		_fx.ricochet(p, n, in_dir, out_dir, cal)
		_fx.add_mark(v, hit[0], hit[1], cal, 0)
		await _sequence("10_rebote_%d" % roundi(cal), [0, 1, 2, 4])
		await _physics(40)
	# Ráfaga de 25 mm: 6 rebotes en 1 s.
	for i in 6:
		var off := Vector3(0.0, randf_range(-0.3, 0.3), randf_range(-1.0, 1.0))
		var along := v.global_transform.basis.z.normalized()
		_fx.ricochet(p + v.global_transform.basis * off, n, (along - n * 0.27).normalized(), (along + n * 0.25).normalized(), 25.0)
		_fx.add_mark(v, (hit[0] as Vector3) + off, hit[1], 25.0, 0)
		await _physics(10)
	await _frozen_shot("11_rafaga_25.png")


func marcas() -> void:
	var v := _lab.vehicle
	_fx.auto_impacts = false
	var hull := _hull_box(v)
	var pieces := [[1.0, -1.6, 12.7, 0], [1.3, -1.2, 12.7, 1], [0.9, -0.8, 25.0, 0], [1.25, -0.3, 25.0, 1],
		[1.0, 0.3, 25.0, 1], [1.1, 1.0, 120.0, 2], [1.4, 1.9, 12.7, 1], [0.8, 1.8, 25.0, 0]]
	for e in pieces:
		var hit: Array = _side_point(v, e[0], e[1])
		_fx.add_mark(v, hit[0], hit[1], e[2], e[3])
		if int(e[3]) == 1:
			var world: Vector3 = v.global_transform * (hit[0] as Vector3)
			_fx.penetration(world, v.global_transform.basis * (hit[1] as Vector3), -(v.global_transform.basis * (hit[1] as Vector3)), e[2])
	# Quemadura en el techo de la torreta.
	var t := _turret_box(v)
	_fx.add_mark(v, _surface_down(v, Vector3(t.get_center().x, t.end.y + 0.5, t.get_center().z)), Vector3.UP, 85.0, 2)
	var c := v.global_transform * Vector3(hull.end.x, 1.1, 0.0)
	_look_world(c + v.global_transform.basis.x * 5.0 + Vector3.UP * 2.2 + v.global_transform.basis.z * 1.0, c + Vector3.UP * 0.2)
	await _physics(2)
	await _frozen_shot("20_marcas_recien.png")
	await _physics(300)
	await _frozen_shot("21_marcas_frias.png")
	var p: Vector3 = v.global_transform * (_side_point(v, 1.25, -0.3)[0] as Vector3)
	_look_world(p + v.global_transform.basis.x * 2.2 + Vector3.UP * 0.4 + v.global_transform.basis.z * 0.6, p)
	await _frozen_shot("22_agujero_25_cerca.png")


func incendio() -> void:
	var v := _lab.vehicle
	var engine := _engine_point(v)
	print("[CAPTURA] motor en %s (local)" % engine)
	var id := _fx.start_fire(v, engine, 1.0)
	var close_from := Vector3(12.0, 4.0, -12.0)
	var far_from := Vector3(34.0, 9.0, -30.0)
	_look(v, close_from, engine + Vector3.UP * 2.0)
	await _physics(2)
	await _frozen_shot("30_incendio_00s.png")
	var times := [5, 20, 60]
	var at := 0
	for s: int in times:
		await _physics((s - at) * 60)
		at = s
		_look(v, close_from, engine + Vector3.UP * 2.5)
		await _frozen_shot("31_incendio_%02ds_cerca.png" % s)
		_look(v, far_from, engine + Vector3.UP * 9.0)
		await _frozen_shot("32_incendio_%02ds_lejos.png" % s)
	_fx.set_burnt(v, 0.7)
	_look(v, Vector3(6.0, 3.0, -7.0), engine + Vector3.UP * 1.5)
	await _frozen_shot("33_incendio_60s_detalle.png")
	_fx.stop_fire(id)


func cookoff() -> void:
	var v := _lab.vehicle
	var vents := _hatches(v)
	print("[CAPTURA] escotillas en %s" % str(vents))
	_fx.start_fire(v, _engine_point(v), 0.8)
	await _physics(240)
	_fx.ammo_cookoff(v, vents, 12.0)
	var frames := [18, 60, 120, 240]
	var at := 0
	for f: int in frames:
		await _physics(f - at)
		at = f
		_look(v, Vector3(16.0, 5.0, 10.0), Vector3(0.0, 4.5, 0.0))
		await _frozen_shot("40_cookoff_%03d.png" % f)
	_look(v, Vector3(5.0, 3.5, 5.0), Vector3(0.0, 4.0, 0.0))
	await _frozen_shot("41_cookoff_cerca.png")


func explosion() -> void:
	var v := _lab.vehicle
	# JUG-229: más lejos y más arriba que antes, para que entren el hongo (~13 m) y los pedazos.
	_look(v, Vector3(30.0, 7.0, 21.0), Vector3(0.0, 6.0, 0.0))
	await _physics(2)
	_fx.vehicle_explosion(v, Vector3(0.0, 1.6, 0.3), 12.0)
	_fx.start_fire(v, Vector3(0.0, 2.2, 0.3), 1.2)
	_fx.set_burnt(v, 1.0)
	await _sequence("50_explosion", [1, 3, 8, 20, 45, 90, 150, 240, 420])
	print("[CAPTURA] pedazos %d (arden %d), cuerpos en el fluido en el último cuadro %d" % [_fx.debris_count(),
		_fx.burning_debris_count(), _fx.debris_bodies_last])
	_rts_view(v, 34.0, 35.0)
	await _frozen_shot("51_explosion_rts_34m.png")


func quemado() -> void:
	var v := _lab.vehicle
	var other := _lab.spawn_vehicle(Vector3(66.0, 0.0, 80.0), 0.0, "SANO")
	await _physics(60)
	for e in [[1.0, -1.0, 25.0, 1], [1.2, 0.2, 25.0, 0], [1.0, 1.0, 120.0, 2]]:
		var hit: Array = _side_point(v, e[0], e[1])
		_fx.add_mark(v, hit[0], hit[1], e[2], e[3])
	await _physics(300)
	for amount in [0.0, 0.5, 1.0]:
		_fx.set_burnt(v, amount)
		_look(v, Vector3(-6.0, 4.0, -9.0), Vector3(3.0, 1.2, 0.0))
		await _physics(2)
		await _frozen_shot("60_quemado_%03d.png" % roundi(amount * 100.0))
	_look(v, Vector3(-3.0, 2.2, -4.5), Vector3(0.0, 1.3, -0.5))
	await _frozen_shot("61_quemado_cerca.png")
	other.queue_free()


# --- JUG-229 ---------------------------------------------------------------------------------

func impacto() -> void:
	var v := _lab.vehicle
	_fx.auto_impacts = true
	for e in [[12.7, 0, 1.2, -0.6], [25.0, 2, 1.25, 0.6]]:
		var cal: float = e[0]
		var hit: Array = _side_point(v, e[2], e[3])
		var p: Vector3 = v.global_transform * (hit[0] as Vector3)
		var n: Vector3 = (v.global_transform.basis * (hit[1] as Vector3)).normalized()
		_look_world(p + n * 7.0 + Vector3.UP * 1.5 + v.global_transform.basis.z * 2.0, p + Vector3.UP * 0.3)
		await _physics(2)
		# Como la simulación cuando no rebota ni perfora: solo la marca.
		_fx.add_mark(v, hit[0], hit[1], cal, e[1])
		await _sequence("12_impacto_%d" % roundi(cal), [1, 2, 3, 6, 15, 40])
		await _physics(120)
		_look_world(p + n * 1.6 + Vector3.UP * 0.3 + v.global_transform.basis.z * 0.4, p)
		await _frozen_shot("13_marca_%d_cerca.png" % roundi(cal))
	_rts_view(v, 34.0, 80.0)
	await _frozen_shot("14_marcas_rts_34m.png")


func rts() -> void:
	var v := _lab.vehicle
	_fx.auto_impacts = false
	var hull := _hull_box(v)
	var t := _turret_box(v)
	# Costado derecho del casco.
	var pieces := [[1.0, -1.8, 12.7, 1], [1.3, -1.4, 12.7, 1], [0.9, -1.0, 12.7, 0], [1.25, -0.4, 25.0, 1],
		[0.95, 0.1, 25.0, 1], [1.2, 0.7, 25.0, 0], [1.0, 1.4, 25.0, 2], [1.35, 1.9, 12.7, 0]]
	for e in pieces:
		var hit: Array = _side_point(v, e[0], e[1])
		_fx.add_mark(v, hit[0], hit[1], e[2], e[3])
	# Costado derecho de la torreta (punto en la chapa que se ve: rayo hacia adentro).
	for e in [[0.0, 25.0, 1], [0.4, 12.7, 1], [-0.4, 25.0, 0]]:
		# A media altura de la torreta (la caja de su malla incluye las antenas: su centro queda arriba del techo).
		var from := Vector3(t.end.x + 1.0, v.rig.turret_pivot.y + 0.45, v.rig.turret_pivot.z + float(e[0]))
		var at := _surface_in(v, from, Vector3.LEFT)
		_fx.add_mark(v, at, Vector3.RIGHT, e[1], e[2])
		print("[CAPTURA] torreta: desde %s toca %s" % [from, at])
	# Rampa (atrás, +z).
	for e in [[0.3, 25.0, 1], [-0.4, 12.7, 1], [0.0, 25.0, 0]]:
		var from := Vector3(float(e[0]), hull.get_center().y + 0.2, hull.end.z + 1.0)
		var at := _surface_in(v, from, Vector3.FORWARD)
		_fx.add_mark(v, at, Vector3.BACK, e[1], e[2])
		print("[CAPTURA] rampa: desde %s toca %s" % [from, at])
	await _physics(300)
	for d in [20.0, 34.0, 50.0]:
		_rts_view(v, d, 60.0)
		await _physics(1)
		await _frozen_shot("15_rts_%02dm.png" % roundi(d))
		_print_mark_pixels(v, d)
	_rts_view(v, 34.0, 15.0)
	await _frozen_shot("15_rts_34m_costado.png")
	_print_mark_pixels(v, 34.0)
	# Desde atrás a la derecha (la rampa es +z).
	_rts_view(v, 20.0, -60.0)
	await _frozen_shot("16_rts_20m_rampa.png")
	_rts_view(v, 12.0, 10.0)
	await _frozen_shot("16_rts_12m_torreta.png")
	_lab.camera.fov = 60.0
	_look(v, Vector3(6.0, 4.5, 1.5), v.rig.turret_pivot + Vector3(0.6, 0.4, 0.0))
	await _frozen_shot("16_torreta_cerca.png")
	_look(v, Vector3(2.0, 2.5, 8.5), Vector3(0.0, 1.3, 3.2))
	await _frozen_shot("16_rampa_cerca.png")


func perforacion() -> void:
	var v := _lab.vehicle
	var hit: Array = _side_point(v, 1.2, 0.0)
	var p: Vector3 = v.global_transform * (hit[0] as Vector3)
	var n: Vector3 = (v.global_transform.basis * (hit[1] as Vector3)).normalized()
	var hull := _hull_box(v)
	var exit_local := Vector3(hull.position.x + 0.01, 1.3, 0.3)
	var exit_world := v.global_transform * exit_local
	# Desde adelante y arriba para ver las dos caras.
	_look(v, Vector3(1.5, 8.0, -13.0), Vector3(0.0, 1.0, 0.0))
	await _physics(2)
	_fx.add_mark(v, hit[0], hit[1], 25.0, 1)
	_fx.penetration(p, n, -n, 25.0)
	_fx.add_mark(v, exit_local, Vector3.LEFT, 25.0, 1)
	_fx.exit_spall(exit_world, -n, 25.0)
	await _sequence("17_perforacion", [1, 2, 4, 10, 60, 180])


func heat() -> void:
	var v := _lab.vehicle
	var hit: Array = _side_point(v, 1.1, -0.3)
	var p: Vector3 = v.global_transform * (hit[0] as Vector3)
	var n: Vector3 = (v.global_transform.basis * (hit[1] as Vector3)).normalized()
	_look_world(p + n * 12.0 + Vector3.UP * 3.0 + v.global_transform.basis.z * 5.0, p + Vector3.UP * 0.8)
	await _physics(2)
	_fx.add_mark(v, hit[0], hit[1], 85.0, 2)
	_fx.add_mark(v, hit[0], hit[1], 40.0, 1)
	_fx.heat_jet(p, n, -n, 0.0)
	_fx.penetration(p, n, -n, 40.0)
	await _sequence("18_heat", [1, 2, 3, 6, 15, 40, 120])
	_rts_view(v, 34.0, 60.0)
	await _frozen_shot("19_heat_rts_34m.png")


func real() -> void:
	var v := _lab.vehicle
	var fx := _lab.damage_effects
	if fx == null:
		print("[CAPTURA] el laboratorio no tiene damage_effects")
		return
	var hit: Array = _side_point(v, 1.2, 0.0)
	var target: Vector3 = v.global_transform * (hit[0] as Vector3)
	var side := v.global_transform.basis.x.normalized()
	var names := ["12_7", "25_hei", "25_apds"]
	for k in 3:
		var aim := target + v.global_transform.basis.z * (k - 1) * 1.2
		var from := aim + side * 300.0 + Vector3.UP * 4.0
		_rts_view(v, 34.0, 60.0)
		await _physics(2)
		var result := _lab.test_shot(from, aim, k + 1)
		print("[CAPTURA] disparo real %s: resultado %s, región %s, ángulo %.0f°" % [names[k], str(result.get("outcome", -1)),
			str(result.get("region", "")), float(result.get("angle_deg", 0.0))])
		await _sequence("70_real_%s" % names[k], [1, 2, 3, 8])
		await _physics(90)
	# Ráfaga de 12,7: 20 tiros en 3 s.
	for i in 20:
		var aim := target + v.global_transform.basis.z * randf_range(-1.8, 1.8) + Vector3.UP * randf_range(-0.3, 0.3)
		_lab.test_shot(aim + side * 300.0 + Vector3.UP * 4.0, aim, 1)
		await _physics(9)
	await _physics(120)
	for d in [20.0, 34.0, 50.0]:
		_rts_view(v, d, 60.0)
		await _physics(1)
		await _frozen_shot("71_real_marcas_rts_%02dm.png" % roundi(d))


## Cámara de RTS como la táctica del laboratorio (TacticalCamera): fov 40°, a `distance` m del centro del vehículo
## con la inclinación de esa distancia (42° a 12 m, 60° a 75 m), desde el rumbo `yaw_deg` (0: del costado derecho).
func _rts_view(v: TrackedVehicle, distance: float, yaw_deg: float) -> void:
	var pitch := deg_to_rad(lerpf(TacticalCamera.NEAR_PITCH_DEG, TacticalCamera.FAR_PITCH_DEG,
		clampf(inverse_lerp(TacticalCamera.MIN_DISTANCE, TacticalCamera.MAX_DISTANCE, distance), 0.0, 1.0)))
	var center := v.global_transform * Vector3(0.0, 1.2, 0.0)
	var yaw := deg_to_rad(yaw_deg)
	var flat := (v.global_transform.basis * Vector3(cos(yaw), 0.0, -sin(yaw))).normalized()
	_lab.camera.fov = TacticalCamera.FOV_DEG
	_look_world(center + flat * cos(pitch) * distance + Vector3.UP * sin(pitch) * distance, center)


## Tamaño en pantalla (px) de las marcas del vehículo: ancho y largo del decal, y para el agujero el hueco (~11 %).
func _print_mark_pixels(v: TrackedVehicle, distance: float) -> void:
	var cam := _lab.camera
	var summary := {}
	for node in v.find_children("*", "Decal", true, false):
		var d := node as Decal
		var xf := d.global_transform
		if cam.is_position_behind(xf.origin):
			continue
		var c := cam.unproject_position(xf.origin)
		var w := cam.unproject_position(xf.origin + xf.basis.x.normalized() * d.size.x * 0.5).distance_to(c) * 2.0
		var l := cam.unproject_position(xf.origin + xf.basis.z.normalized() * d.size.z * 0.5).distance_to(c) * 2.0
		var key := "%s %.1f mm" % [["rayón", "agujero", "quemadura"][int(d.get_meta("kind", 0))], float(d.get_meta("caliber", 0.0))]
		var list: Array = summary.get(key, [])
		list.append(Vector2(w, l))
		summary[key] = list
	for key: String in summary:
		var acc := Vector2.ZERO
		for s: Vector2 in summary[key]:
			acc += s
		acc /= float((summary[key] as Array).size())
		print("[PIXELES] %.0f m: %s: decal %.1f × %.1f px (%d marcas)%s" % [distance, key, acc.x, acc.y, (summary[key] as Array).size(),
			"; hueco ~%.1f px" % (acc.x * 0.11) if key.begins_with("agujero") else ""])


## Desde `local_from` (afuera) hacia `local_dir` hasta la superficie del vehículo; local. Si no toca, el punto de
## partida corrido 1 m.
func _surface_in(v: TrackedVehicle, local_from: Vector3, local_dir: Vector3) -> Vector3:
	var from := v.global_transform * local_from
	var to := v.global_transform * (local_from + local_dir * 3.0)
	var query := PhysicsRayQueryParameters3D.create(from, to, TrackedVehicle.VEHICLE_LAYER | TrackedVehicle.TURRET_LAYER)
	var hit := v.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return local_from + local_dir
	return v.global_transform.affine_inverse() * (hit["position"] as Vector3)


func medida() -> void:
	var cases := OS.get_cmdline_user_args().slice(2)
	cases.erase("sin_humo")
	cases.erase("sin_solidos")
	cases.erase("presupuesto")
	if cases.is_empty():
		cases = PackedStringArray(["base", "rafaga", "rafaga127", "dos_fuegos", "cookoff", "explosion"])
	for c in cases:
		if c != cases[0]:
			await _close()
			await _open()
		await _measure(c)


func _measure(kind: String) -> void:
	var v := _lab.vehicle
	_look(v, Vector3(20.0, 7.0, -14.0), Vector3(0.0, 4.0, 0.0))
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	var second: TrackedVehicle = null
	var hit: Array = _side_point(v, 1.2, -0.5)
	if kind == "dos_fuegos":
		second = _lab.spawn_vehicle(Vector3(70.0, 0.0, 84.0), 0.0, "B2")
		await _physics(30)
		_fx.start_fire(v, _engine_point(v), 1.0)
		_fx.start_fire(second, _engine_point(second), 1.0)
	elif kind == "cookoff":
		_fx.ammo_cookoff(v, _hatches(v), 30.0)
	elif kind == "explosion":
		var t0 := Time.get_ticks_usec()
		_fx.vehicle_explosion(v, Vector3(0.0, 1.6, 0.3), 12.0)
		print("[MEDIDA] vehicle_explosion (llamada): %.2f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
		for k in 4:
			var t1 := Time.get_ticks_usec()
			await process_frame
			print("[MEDIDA] cuadro %d tras la explosión: %.2f ms" % [k, (Time.get_ticks_usec() - t1) / 1000.0])
	elif kind.begins_with("primer_"):
		# Diagnóstico del pico del primer uso: una sola cosa y los cuadros que siguen.
		match kind:
			"primer_impacto":
				_fx.impact(v.global_transform * (hit[0] as Vector3), v.global_transform.basis.x, -v.global_transform.basis.x, 25.0)
			"primer_resto":
				_fx.debris(v, Vector3(0.0, 1.6, 0.0), 12, 12.0, 0.0)
			"primer_luz":
				_fx._flash_light(v.global_position + Vector3.UP * 2.0, 56.0, 40.0)
			"primer_bola":
				_fx.heat_jet(v.global_transform * (hit[0] as Vector3), v.global_transform.basis.x, -v.global_transform.basis.x, 0.0)
		for k in 3:
			var t1 := Time.get_ticks_usec()
			await process_frame
			print("[MEDIDA] %s: cuadro %d: %.2f ms" % [kind, k, (Time.get_ticks_usec() - t1) / 1000.0])
	elif kind == "explosion2":
		# La segunda explosión del mapa (los shaders ya compilados): sin el pico del primer uso.
		_fx.vehicle_explosion(v, Vector3(0.0, 1.6, 0.3), 12.0)
		await _physics(400)
		_fx.vehicle_explosion(v, Vector3(0.0, 1.6, 0.3), 12.0)
	# Los fuegos crecen 16 s: se mide con el fuego ya pleno.
	var warm := 1200 if kind == "dos_fuegos" else (1 if kind.begins_with("explosion") or kind.begins_with("primer_") else 120)
	var shots := 0.0
	for i in warm:
		await process_frame
		if kind.begins_with("rafaga"):
			shots = _burst(v, hit, shots, 1.0 / 60.0, 12.7 if kind == "rafaga127" else 25.0)
	var frames := 480
	var total := 0.0
	var worst := 0.0
	var gpu := 0.0
	var cpu := 0.0
	var fx_usec := 0
	var stamp := Time.get_ticks_usec()
	for i in frames:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - stamp) / 1000.0
		stamp = now
		total += ms
		worst = maxf(worst, ms)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(viewport)
		if kind.begins_with("rafaga"):
			var t0 := Time.get_ticks_usec()
			shots = _burst(v, hit, shots, 1.0 / 60.0, 12.7 if kind == "rafaga127" else 25.0)
			fx_usec += Time.get_ticks_usec() - t0
	print("[MEDIDA] %s%s: cuadro medio %.2f ms (peor %.2f), dibujo GPU %.2f ms, dibujo CPU %.2f ms; volúmenes activos %d, llamas %d, chispas %d + %d + %d + %d finas + %d gruesas, marcas %d, luces %d, pedazos %d, llamadas a la API %.3f ms/cuadro" % [
		kind, " sin humo" if _fx.smoke_volumes == null else "", total / frames, worst, gpu / frames, cpu / frames, _lab.smoke_volumes.active_count(), _fx.flame_count(),
		_fx._sparks.count(), _fx._embers.count(), _fx._shower.count(), _fx.impact_fx().fine.count(), _fx.impact_fx().coarse.count(),
		_fx.mark_count(v), _fx.lights_on(), _fx.debris_count(), fx_usec / 1000.0 / frames])
	if second != null:
		second.queue_free()


## 200 disparos/min de `caliber` al costado: dos de cada tres rebotan (con rayón), uno perfora (con agujero).
func _burst(v: TrackedVehicle, hit: Array, shots: float, delta: float, caliber: float = 25.0) -> float:
	var before := floori(shots)
	shots += delta * 200.0 / 60.0
	for k in floori(shots) - before:
		var local: Vector3 = (hit[0] as Vector3) + Vector3(0.0, randf_range(-0.3, 0.3), randf_range(-1.2, 1.2))
		var p := v.global_transform * local
		var n: Vector3 = (v.global_transform.basis * (hit[1] as Vector3)).normalized()
		var along := v.global_transform.basis.z.normalized()
		if (before + k) % 3 == 2:
			_fx.add_mark(v, local, hit[1], caliber, 1)
			_fx.penetration(p, n, -n, caliber)
		else:
			_fx.add_mark(v, local, hit[1], caliber, 0)
			_fx.ricochet(p, n, (along - n * 0.27).normalized(), (along + n * 0.25).normalized(), caliber)
	return shots


# --- Ayudas ---------------------------------------------------------------------------------

## JUG-229: cada paso espera frame_post_draw (después de los _process y del dibujo de ese cuadro). Antes esperaba
## process_frame, que sale antes de los _process: la captura pausaba el árbol justo antes y entre cuadros seguidos
## los efectos no avanzaban (los cuadros 1, 2 y 3 salían iguales).
func _sequence(prefix: String, frames: Array) -> void:
	var at := 0
	for f: int in frames:
		while at < f:
			await RenderingServer.frame_post_draw
			at += 1
		await _frozen_shot("%s_c%03d.png" % [prefix, f])


func _look(v: TrackedVehicle, from_local: Vector3, at_local: Vector3) -> void:
	var xf := v.global_transform
	_look_world(xf * from_local, xf * at_local)


func _look_world(from: Vector3, at: Vector3) -> void:
	_lab.camera.global_position = from
	_lab.camera.look_at(at, Vector3.UP)


func _physics(count: int) -> void:
	for i in count:
		await physics_frame


func _frozen_shot(file_name: String) -> void:
	paused = true
	await RenderingServer.frame_post_draw
	var path := _out_dir.path_join(file_name)
	var error := root.get_texture().get_image().save_png(path)
	print("[CAPTURA] %s -> %s" % [path, error_string(error)])
	paused = false
