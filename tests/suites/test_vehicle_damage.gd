extends TestSuite

## JUG-226: daño por punto del Bradley. El blindaje y el ángulo del punto tocado deciden rebote, marca o
## perforación; adentro el núcleo y las esquirlas dañan solo lo que cruzan (piezas y soldados sentados); piezas
## externas en el punto exacto; munición → incendio → deflagración; conductor herido → se detiene; aro de torreta
## → trabada y reparación en el taller; reparación de oruga con tiempo; evacuación; costo por impacto.
## Usa el laboratorio de vehículos con comandos directos (sin teclado).

const LAB_SCENE: String = "res://content/maps/labs/lab_vehicle.tscn"
const BRADLEY: VehicleDefinition = preload("res://content/definitions/vehicles/bradley_m3a3.tres")
const RIFLE: ArmorPenetration = preload("res://content/definitions/vehicles/armor/ammo_rifle_ball.tres")
const HMG: ArmorPenetration = preload("res://content/definitions/vehicles/armor/ammo_12_7_ap.tres")
const HEI_25: ArmorPenetration = preload("res://content/definitions/vehicles/armor/ammo_25_hei.tres")
const APDS_25: ArmorPenetration = preload("res://content/definitions/vehicles/armor/ammo_25_apds.tres")
const AP_30: ArmorPenetration = preload("res://content/definitions/vehicles/armor/ammo_30_ap.tres")
const MORTAR: ExplosiveDefinition = preload("res://content/definitions/weapons/explosive_mortar_82.tres")
const LOG_PATH: String = "res://logs/jug226/medidas_test_vehicle_damage.txt"

var _log: PackedStringArray = []
## JUG-230
const LOG_230: String = "res://logs/jug230/medidas_jug230.txt"
const PG7VL: RocketDefinition = preload("res://content/definitions/weapons/rocket_pg7vl.tres")
const PG7V: RocketDefinition = preload("res://content/definitions/weapons/rocket_pg7v.tres")
const HEAT_VL: ArmorPenetration = preload("res://content/definitions/vehicles/armor/ammo_pg7vl_heat.tres")
const SOLDIER_SCENE: PackedScene = preload("res://game/units/soldier.tscn")

var _log230: PackedStringArray = []
## JUG-257: las medidas de tiempo dependen de la carga de la máquina (con la PC ocupada todo tardaba hasta 5 veces más
## y fallaban sin que cambiara el código). Los topes se escalan por cuánto tarda hoy un trabajo fijo de GDScript respecto
## de la máquina sin carga (mediana de 7 vueltas: 880 µs el 16/12/2026, RTX 3070 Ti). Nunca por debajo de 1.
const CALIBRATION_REF_USEC: float = 880.0


## JUG-230: registra las llamadas del modelo de daño al dibujo (en lugar de VehicleDamageEffects).
class EffectsProbe:
	extends Node
	var calls: Array[Array] = []

	func count(method: String) -> int:
		var n := 0
		for c in calls:
			if c[0] == method:
				n += 1
		return n

	func last(method: String) -> Array:
		for i in range(calls.size() - 1, -1, -1):
			if calls[i][0] == method:
				return calls[i]
		return []

	func ricochet(point: Vector3, normal: Vector3, in_dir: Vector3, out_dir: Vector3, caliber_mm: float) -> void:
		calls.append(["ricochet", point, normal, in_dir, out_dir, caliber_mm])

	func penetration(point: Vector3, normal: Vector3, dir: Vector3, caliber_mm: float) -> void:
		calls.append(["penetration", point, normal, dir, caliber_mm])

	func add_mark(vehicle: Node3D, local_point: Vector3, local_normal: Vector3, caliber_mm: float, kind: int) -> void:
		calls.append(["add_mark", local_point, local_normal, caliber_mm, kind, vehicle])

	func exit_spall(point: Vector3, dir: Vector3, caliber_mm: float) -> void:
		calls.append(["exit_spall", point, dir, caliber_mm])

	func heat_jet(point: Vector3, normal: Vector3, dir: Vector3, standoff_m: float) -> void:
		calls.append(["heat_jet", point, normal, dir, standoff_m])

	func start_fire(_vehicle: Node3D, _local: Vector3, _intensity: float) -> int:
		calls.append(["start_fire"])
		return calls.size()

	func set_fire_intensity(_id: int, _intensity: float) -> void:
		pass

	func stop_fire(_id: int) -> void:
		calls.append(["stop_fire"])

	func ammo_cookoff(_vehicle: Node3D, _vents: Array, _seconds: float) -> void:
		calls.append(["ammo_cookoff"])

	func vehicle_explosion(_vehicle: Node3D, _local: Vector3, _charge: float) -> void:
		calls.append(["vehicle_explosion"])

	func set_burnt(_vehicle: Node3D, _amount: float) -> void:
		pass


func run() -> void:
	_test_layout()
	await _test_two_points()
	await _test_rifle_and_hmg()
	await _test_apds_side()
	await _test_physical_shot()
	await _test_track_link()
	await _test_external_parts()
	await _test_explosion_near()
	await _test_ammo_cookoff()
	await _test_driver_wounded()
	await _test_turret_ring_workshop()
	await _test_track_repair_time()
	await _test_evacuate_order()
	await _test_cost()
	# JUG-230: cableado de punta a punta, atravesar, RPG y contrachorro.
	await _test_panel_weapons()
	await _test_gun_vs_vehicle()
	await _test_exit_through()
	_test_rocket_flight()
	await _test_rocket_self_destruct()
	await _test_rocket_vehicle()
	await _test_rocket_graze()
	await _test_backblast()
	await _test_jug230_cost()
	var file := FileAccess.open(LOG_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string("\n".join(_log) + "\n")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://logs/jug230"))
	var file230 := FileAccess.open(LOG_230, FileAccess.WRITE)
	if file230 != null:
		file230.store_string("
".join(_log230) + "
")


# --- Ayudas --------------------------------------------------------------------------------

func _open_lab(occupants: int = 0) -> VehicleLab:
	var lab: VehicleLab = (load(LAB_SCENE) as PackedScene).instantiate()
	lab.manual_control = false
	lab.with_sound = false
	lab.crew_size = occupants
	tree.root.add_child(lab)
	await _frames(2)
	return lab


func _close(node: Node) -> void:
	node.queue_free()
	await _frames(3)


func _frames(count: int) -> void:
	for i in count:
		await tree.physics_frame


## Una copia de la ficha con tiempos cortos (las pruebas no esperan 25 minutos).
func _quick_definition() -> VehicleDefinition:
	var d := BRADLEY.duplicate() as VehicleDefinition
	d.track_repair_seconds = 3.0
	d.track_patch_seconds = 2.0
	d.ring_repair_seconds = 2.0
	d.crew_swap_seconds = 2.0
	return d


## Impacto directo (sin física) en el punto `local` del vehículo, con dirección y normal locales.
func _hit(v: TrackedVehicle, profile: ArmorPenetration, local: Vector3, dir: Vector3, normal: Vector3,
		distance: float = 50.0, frame: int = VehicleDamageLayout.Frame.HULL) -> Dictionary:
	var xf := v.global_transform
	return v.damage_model.resolve_hit(xf * local, xf.basis * dir.normalized(), xf.basis * normal, profile, distance,
		"PRUEBA", frame)


## Dispara `profile` por el costado izquierdo (de −X hacia +X) en el punto (y, z) hasta `tries` veces o hasta que
## `done` se cumpla. Devuelve los tiros.
func _side_shots(v: TrackedVehicle, profile: ArmorPenetration, y: float, z: float, tries: int, done: Callable) -> int:
	var shots := 0
	while shots < tries and not done.call():
		_hit(v, profile, Vector3(-1.72, y, z), Vector3.RIGHT, Vector3.LEFT, 30.0)
		shots += 1
	return shots


func _hurt(s: Soldier) -> bool:
	return s.health.state != HealthComponent.State.OPERATIONAL or not s.health.wounds.is_empty() 		or s.health.current < s.health.max_health


# --- Pruebas -------------------------------------------------------------------------------

func _test_layout() -> void:
	var rig := VehicleRig.from_definition(BRADLEY)
	var layout := VehicleDamageLayout.for_definition(BRADLEY, rig)
	check(layout.valid, "el rig.json del Bradley trae blindaje, piezas internas, asientos y piezas externas")
	check(layout.regions.size() >= 15 and layout.components.size() == 7, "%d regiones de blindaje y %d piezas internas" % [layout.regions.size(), layout.components.size()])
	var ids := PackedStringArray()
	for c in layout.components:
		ids.append(c.id)
	check(ids.has("engine") and ids.has("ammo_ready") and ids.has("ammo_stowed") and ids.has("turret_ring") and ids.has("fuel_upper"),
		"piezas: %s (sin radio, rampa ni TOW guardados)" % ", ".join(ids))
	check(layout.seat("driver") != null and layout.seat("gunner") != null and layout.seat("commander") != null,
		"asientos de conductor, artillero y comandante")
	check(layout.turret_hatches.size() == 2, "dos escotillas de torreta para la deflagración")
	var side := layout.region_at(VehicleDamageLayout.Frame.HULL, Vector3(-1.72, 1.4, 0.2), Vector3.LEFT)
	var roof := layout.region_at(VehicleDamageLayout.Frame.HULL, Vector3(0.0, 1.95, -1.5), Vector3.UP)
	check(side != null and side.name == "hull_side_upper_left_mid" and roof != null and roof.name == "hull_roof",
		"la región sale del punto y la cara: costado %s, techo %s" % [side.name if side else "-", roof.name if roof else "-"])


func _test_two_points() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	await _frames(30)
	v.damage_model.reseed(11)
	var a := _hit(v, APDS_25, Vector3(-1.72, 1.4, 0.2), Vector3.RIGHT, Vector3.LEFT, 30.0)
	var parts_a := a["parts"] as PackedStringArray
	v.damage_model.dev_restore()
	v.damage_model.reseed(11)
	var b := _hit(v, APDS_25, Vector3(-1.72, 1.2, -2.0), Vector3.RIGHT, Vector3.LEFT, 30.0)
	var parts_b := b["parts"] as PackedStringArray
	check(a["outcome"] == VehicleDamageModel.Outcome.PENETRATED and b["outcome"] == VehicleDamageModel.Outcome.PENETRATED,
		"el mismo APDS perfora en los dos puntos (%s, %s)" % [a["outcome_name"], b["outcome_name"]])
	check(parts_a.has("fuel_upper") and not parts_a.has("engine"), "en el medio del costado daña el tanque superior, no el motor (%s)" % ", ".join(parts_a))
	check(parts_b.has("engine") and not parts_b.has("fuel_upper"), "adelante daña el motor, no el tanque (%s)" % ", ".join(parts_b))
	_log.append("dos puntos: medio %s · adelante %s" % [", ".join(parts_a), ", ".join(parts_b)])
	await _close(lab)


func _test_rifle_and_hmg() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	await _frames(30)
	var model := v.damage_model
	var effects := lab.damage_effects
	var marks_before := int(effects.call("mark_count", v)) if effects != null and effects.has_method("mark_count") else -1
	var rifle := _hit(v, RIFLE, Vector3(-1.72, 1.4, 0.2), Vector3.RIGHT, Vector3.LEFT, 50.0)
	check(rifle["outcome"] == VehicleDamageModel.Outcome.STOPPED and (rifle["parts"] as PackedStringArray).is_empty(),
		"el fusil no perfora el costado (%.1f mm contra %.0f mm efectivos)" % [rifle["penetration_mm"], rifle["effective_mm"]])
	var roof := _hit(v, RIFLE, Vector3(0.0, 1.95, -1.5), Vector3.DOWN, Vector3.UP, 20.0)
	check(roof["outcome"] == VehicleDamageModel.Outcome.STOPPED, "ni el techo de aluminio (%.1f contra %.1f mm)" % [roof["penetration_mm"], roof["effective_mm"]])
	if marks_before >= 0:
		var marks_after := int(effects.call("mark_count", v))
		check(marks_after >= marks_before + 2, "deja marcas en el punto (%d → %d)" % [marks_before, marks_after])
	else:
		check(false, "sin VehicleDamageEffects no hay marcas que contar")
	# 12,7 rasante sobre el techo (80° de la normal): rebota.
	var grazing := Vector3(0.0, -sin(deg_to_rad(10.0)), -cos(deg_to_rad(10.0)))
	var rico := 0
	for i in 5:
		var r := _hit(v, HMG, Vector3(0.0, 1.95, 0.5 + i * 0.3), grazing, Vector3.UP, 100.0)
		if r["outcome"] == VehicleDamageModel.Outcome.RICOCHET:
			rico += 1
	check(rico == 5, "el 12,7 con 80° de la normal rebota en el techo (%d de 5)" % rico)
	check(model.last_result.has("out_direction"), "el rebote sale reflejado")
	# De frente: el costado superior (placa + chapas espaciadas + aluminio) aguanta, el inferior no.
	var upper := _hit(v, HMG, Vector3(-1.72, 1.4, 1.5), Vector3.RIGHT, Vector3.LEFT, 100.0)
	var lower := _hit(v, HMG, Vector3(-1.72, 0.75, 0.3), Vector3.RIGHT, Vector3.LEFT, 100.0)
	check(upper["outcome"] == VehicleDamageModel.Outcome.STOPPED, "el 12,7 no perfora el costado superior con placa (%.0f contra %.0f mm)" % [upper["penetration_mm"], upper["effective_mm"]])
	check(lower["outcome"] == VehicleDamageModel.Outcome.PENETRATED, "sí perfora el costado inferior (%s, %.0f contra %.0f mm, región %s)" % [lower["outcome_name"], lower["penetration_mm"], lower["effective_mm"], lower["region"]])
	var far := _hit(v, HMG, Vector3(-1.72, 0.75, 0.6), Vector3.RIGHT, Vector3.LEFT, 800.0)
	check(far["outcome"] == VehicleDamageModel.Outcome.STOPPED, "a 800 m ya no (%.0f contra %.0f mm)" % [far["penetration_mm"], far["effective_mm"]])
	_log.append("fusil: %.1f/%.0f mm · 12,7 sup %.0f/%.0f · inf %.0f/%.0f · 800 m %.0f/%.0f" % [rifle["penetration_mm"],
		rifle["effective_mm"], upper["penetration_mm"], upper["effective_mm"], lower["penetration_mm"], lower["effective_mm"],
		far["penetration_mm"], far["effective_mm"]])
	await _close(lab)


func _test_apds_side() -> void:
	var lab := await _open_lab(3 + 8)
	var v := lab.vehicle
	await _frames(30)
	v.damage_model.reseed(5)
	var hei := _hit(v, HEI_25, Vector3(-1.72, 1.4, 1.5), Vector3.RIGHT, Vector3.LEFT, 200.0)
	check(hei["outcome"] != VehicleDamageModel.Outcome.PENETRATED, "el 25 mm HEI-T no perfora el costado (%s)" % hei["outcome_name"])
	var apds := _hit(v, APDS_25, Vector3(-1.72, 1.35, 1.5), Vector3.RIGHT, Vector3.LEFT, 200.0)
	var hurt := apds["crew"] as PackedStringArray
	check(apds["outcome"] == VehicleDamageModel.Outcome.PENETRATED, "el 25 mm APDS-T perfora el costado (%.0f contra %.0f mm)" % [apds["penetration_mm"], apds["effective_mm"]])
	check(not (apds["parts"] as PackedStringArray).is_empty() or not hurt.is_empty(),
		"y daña lo que está detrás: piezas %s, soldados %s" % [", ".join(apds["parts"]), ", ".join(hurt)])
	var wounded := 0
	for s in lab.soldiers:
		if _hurt(s):
			wounded += 1
	check(wounded == hurt.size() and wounded > 0, "las heridas pasan por DamageService (%d heridos de %d tocados)" % [wounded, hurt.size()])
	_log.append("APDS costado: piezas %s · heridos %d" % [", ".join(apds["parts"]), wounded])
	await _close(lab)


func _test_physical_shot() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	await _frames(30)
	var target := v.global_transform * Vector3(-1.6, 1.4, 0.2)
	var from := target + v.global_transform.basis * Vector3(-40.0, 1.0, 0.0)
	var r := lab.test_shot(from, target, 3)
	check(bool(r.get("hit", false)) and r.has("outcome"), "el disparo de prueba con rayo de física pega en el vehículo (%s, región %s)" % [r.get("outcome_name", "-"), r.get("region", "-")])
	check(String(r.get("region", "")).begins_with("hull_side_upper_left") or String(r.get("external", "")) != "",
		"la región sale de la normal real de la colisión (%s)" % r.get("region", "-"))
	# Faldón inferior: la colisión queda ~0,7 m adentro de la chapa; la región y el punto salen de la chapa visible.
	var low_target := v.global_transform * Vector3(-1.0, 0.75, 0.3)
	var low := lab.test_shot(low_target + v.global_transform.basis * Vector3(-40.0, 0.0, 0.0), low_target, 0)
	var low_local := v.global_transform.affine_inverse() * (low.get("point", Vector3.ZERO) as Vector3)
	check(String(low.get("region", "")) == "hull_side_lower_left", "el tiro al faldón inferior usa su blindaje (%s)" % low.get("region", "-"))
	check(low_local.x < -1.6, "las chispas y la marca van sobre la chapa visible (x = %.2f m; la colisión está en −0,99)" % low_local.x)
	var top_query := PhysicsRayQueryParameters3D.create(v.global_transform * Vector3(0.0, 8.0, -1.5), v.global_transform * Vector3(0.0, 0.0, -1.5), VehicleLab.TEST_SHOT_MASK)
	var top_hit := v.get_world_3d().direct_space_state.intersect_ray(top_query)
	_log.append("tiro desde arriba: %s" % (str(top_hit.get("collider"), " ", v.global_transform.affine_inverse() * (top_hit["position"] as Vector3)) if not top_hit.is_empty() else "nada"))
	var top := lab.test_shot(v.global_transform * Vector3(0.0, 8.0, -1.5), v.global_transform * Vector3(0.0, 0.0, -1.5), 0)
	_log.append("tiro desde arriba, resultado: %s" % str(top))
	check(String(top.get("region", "")) == "hull_roof", "desde arriba pega en el techo aunque la normal de la colisión salga de costado (%s · %s · %s)" % [top.get("region", "-"), top.get("outcome_name", "-"), top.get("external", "-")])
	var turret_from := v.turret_node.global_position + v.global_transform.basis * Vector3(-40.0, 0.4, 0.0)
	var turret := lab.test_shot(turret_from, v.turret_node.global_position + Vector3.UP * 0.4, 0)
	check(int(turret.get("frame", -1)) == VehicleDamageLayout.Frame.TURRET, "pegando en la torreta se usa su blindaje (%s)" % turret.get("region", "-"))
	check(LineOfFire.SHOT_MASK & TrackedVehicle.VEHICLE_LAYER != 0 and LineOfFire.SHOT_MASK & TrackedVehicle.TURRET_LAYER != 0,
		"las balas de los soldados ya no atraviesan los vehículos (SHOT_MASK)")
	check(ArmorPenetration.for_weapon("rifle_provisional") != null and ArmorPenetration.for_weapon("m242_25mm") != null,
		"fusil y M242 tienen ficha contra blindaje")
	await _close(lab)


func _test_track_link() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	await _frames(30)
	var belt := v.belts[0]
	# Un eslabón del tramo de abajo, en el medio.
	var best := 0
	for i in belt.link_count:
		if absf(belt.link_positions[i].z) < 1.0 and belt.link_positions[i].y < belt.link_positions[best].y + 0.01:
			best = i
	var link := belt.link_positions[best]
	var r := _hit(v, AP_30, link + Vector3(-0.05, 0.0, 0.0), Vector3.RIGHT, Vector3.LEFT, 100.0)
	check(r["outcome"] == VehicleDamageModel.Outcome.EXTERNAL and String(r["external"]) == "oruga_izq",
		"el tiro en un eslabón cuenta como oruga izquierda (%s)" % r["external"])
	check(v.state.track_integrity[0] < BRADLEY.track_integrity and v.state.track_integrity[1] == BRADLEY.track_integrity,
		"daña esa oruga (%.0f) y no la otra (%.0f)" % [v.state.track_integrity[0], v.state.track_integrity[1]])
	await _close(lab)


func _test_external_parts() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	await _frames(30)
	var model := v.damage_model
	# Antena: tiro en su caja (sistema de la torreta a 0°).
	var antenna := model.layout.external_part("antenna_rear")
	var at := antenna.box.get_center()
	var shots := 0
	while model.part_state("antenna_rear") != VehicleDamageModel.PartState.DESTROYED and shots < 5:
		_hit(v, HMG, at + Vector3(-0.05, 0.0, 0.0), Vector3.RIGHT, Vector3.LEFT, 100.0, VehicleDamageLayout.Frame.TURRET)
		shots += 1
	check(model.part_state("antenna_rear") == VehicleDamageModel.PartState.DESTROYED, "la antena trasera se rompe con %d tiros de 12,7" % shots)
	check(v.part_visuals == null or v.part_visuals.is_hidden("antenna_rear"), "y desaparece del modelo")
	check(model.part_state("antenna_right") == VehicleDamageModel.PartState.OK, "la otra antena sigue sana")
	# Lanzahumos derecho: deja de disparar ese lado.
	var launcher := model.layout.external_part("smoke_launcher_right")
	for i in 4:
		_hit(v, AP_30, launcher.box.get_center() + Vector3(0.05, 0.0, 0.0), Vector3.LEFT, Vector3.RIGHT, 100.0, VehicleDamageLayout.Frame.TURRET)
	var ready := v.smoke_launcher.ready_count()
	check(model.part_state("smoke_launcher_right") == VehicleDamageModel.PartState.DESTROYED and ready == v.smoke_launcher.tubes.size() / 2,
		"el lanzahumos derecho roto deja %d de %d tubos listos" % [ready, v.smoke_launcher.tubes.size()])
	# JUG-337: los proyectiles (AP y HE) agrietan la placa y dejan su agujero, pero no sueltan ni un ladrillo.
	var kit := v.armor_kit
	check(kit != null and kit.pieces.size() == 11, "el Bradley lleva su blindaje añadido")
	if kit == null:
		await _close(lab)
		return
	var on_turret := 0
	for piece in kit.pieces:
		if v.turret_node.is_ancestor_of(piece):
			on_turret += 1
	check(on_turret == 3, "la parte de la torreta gira con ella (%d)" % on_turret)
	var hull := v.find_child("Hull", true, false) as MeshInstance3D
	var hull_mesh := hull.mesh
	var bricks := kit.bricks_left("plate_left_rear")
	var before := _hit(v, AP_30, Vector3(-1.72, 1.4, 2.0), Vector3.RIGHT, Vector3.LEFT, 1500.0)
	var he_30: ExplosiveDefinition = load("res://content/definitions/vehicles/explosive_30mm_he.tres")
	for i in 14:
		_hit(v, AP_30, Vector3(-1.72, 1.2, 2.2), Vector3.RIGHT, Vector3.LEFT, 1500.0)
		model.apply_explosion(v.global_transform * Vector3(-1.95, 1.2, 1.8), he_30, "prueba")
	check(int(model.plate_state["plate_left_rear"]) == 1, "14 impactos de 30 mm AP y HE agrietan la placa y no la sacan (%d)" % int(model.plate_state["plate_left_rear"]))
	check(bricks > 0 and kit.bricks_lost == 0 and kit.bricks_left("plate_left_rear") == bricks, "ningún ladrillo se cae por proyectiles (%d)" % bricks)
	# Una explosión sí: se van los ladrillos cercanos, la chapa del casco queda entera y las rejas se doblan y cortan.
	var fence := kit.linked["OpenTurret"] as MeshInstance3D
	var whole := fence.mesh
	var bomb: ExplosiveDefinition = load("res://content/definitions/weapons/explosive_mortar_120.tres")
	model.apply_explosion(v.global_transform * Vector3(-2.3, 1.2, 2.0), bomb, "prueba")
	check(kit.bricks_lost > 0 and kit.bricks_left("plate_right_mid") > 0 and kit.bricks_left("plate_left_front") > 0,
		"una explosión al lado suelta ladrillos cercanos (%d) y no los del otro lado" % kit.bricks_lost)
	check(int(model.plate_state["plate_left_rear"]) == 2 and kit.bricks_left("plate_left_rear") == 0, "la placa de ese costado queda sin ladrillos")
	check(hull.mesh == hull_mesh, "la chapa del casco no se arranca")
	check(v.part_visuals.fallen_bodies.size() > 0, "los ladrillos caen al suelo (%d cuerpos)" % v.part_visuals.fallen_bodies.size())
	var after := _hit(v, AP_30, Vector3(-1.72, 1.4, 2.0), Vector3.RIGHT, Vector3.LEFT, 1500.0)
	check(float(after["effective_mm"]) < float(before["effective_mm"]) - 20.0,
		"sin la placa el costado protege menos (%.0f → %.0f mm)" % [before["effective_mm"], after["effective_mm"]])
	kit.apply_blast(fence.global_transform * (fence.get_aabb().get_center() + Vector3(0.0, 0.0, fence.get_aabb().size.z * 0.5 + 0.2)), 2.2)
	kit.flush()
	var bent := 0.0
	var old: PackedVector3Array = whole.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var now: PackedVector3Array = fence.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for i in mini(old.size(), now.size()):
		bent = maxf(bent, old[i].distance_to(now[i]))
	check(kit.bars_cut > 0 and bent > 0.08 and bent < 0.42, "la reja se dobla (%.2f m) y se corta (%d tramos)" % [bent, kit.bars_cut])
	v.part_visuals.restore_all()
	check(kit.bricks_left("plate_left_rear") == bricks and fence.mesh == whole, "al reparar vuelve todo")
	await _armor_protects(v)
	# El hueco mide lo que el proyectil.
	check(absf(VehicleDamageEffects.hole_diameter(30.0) - 0.0345) < 0.001 and absf(VehicleDamageEffects.hole_diameter(152.0) - 0.175) < 0.002,
		"el agujero es del tamaño del proyectil (30 mm: %.1f cm; misil de 152 mm: %.1f cm)" % [VehicleDamageEffects.hole_diameter(30.0) * 100.0, VehicleDamageEffects.hole_diameter(152.0) * 100.0])
	await _close(lab)


func _test_explosion_near() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	await _frames(30)
	var model := v.damage_model
	var point := v.global_transform * Vector3(-3.0, 0.0, -1.5)
	point.y = VehicleLab.ground_height(point.x, point.z)
	var regions: Array[String] = []
	model.hit_resolved.connect(func(r: Dictionary) -> void: regions.append(String(r.get("region", "")) + String(r.get("external", ""))))
	var usec := Time.get_ticks_usec()
	var touched := lab.blast_damage.apply_to_damage_models(point, MORTAR, "PRUEBA")
	usec = Time.get_ticks_usec() - usec
	var broken := PackedStringArray()
	for p in model.layout.external_parts:
		if float(model.health[p.id]) < float(model.max_health[p.id]):
			broken.append(p.id)
	check(touched > 0, "un 82 mm a 3 m: %d rayos de esquirlas pegan en el vehículo (≤ %d)" % [touched, VehicleDamageModel.MAX_FRAGMENT_RAYS])
	check(touched <= VehicleDamageModel.MAX_FRAGMENT_RAYS, "con tope de rayos")
	var left_side := 0
	for id in regions:
		if id.contains("left") or id.contains("izq") or id.contains("floor"):
			left_side += 1
	check(left_side == regions.size() and regions.size() == touched, "las esquirlas pegan en el lado de la explosión o el piso, cada una en su zona (%s)" % ", ".join(regions))
	check(model.part_state("taillight_right") == VehicleDamageModel.PartState.OK, "el faro trasero del otro lado sigue sano")
	_log.append("82 mm a 3 m: %d esquirlas, rotas %s, %d µs" % [touched, ", ".join(broken), usec])
	await _close(lab)


func _test_ammo_cookoff() -> void:
	var lab := await _open_lab(3 + 8)
	var v := lab.vehicle
	await _frames(30)
	var model := v.damage_model
	model.reseed(3)
	var shots := _side_shots(v, APDS_25, 1.3, 1.9, 10, func() -> bool: return model.cookoff_left > 0.0 or model.cookoff)
	check(model.cookoff_left > 0.0, "un APDS en la munición estibada la enciende (%d tiros)" % shots)
	check(v.crew.is_evacuating() and v.crew.evac_auto, "la tripulación evacúa sola")
	await _frames(30)
	check(model.is_burning(), "hay fuego en la munición")
	var waited := 0
	while not model.cookoff and waited < 240:
		await tree.physics_frame
		waited += 1
	check(model.cookoff and model.is_destroyed(), "a los %.1f s deflagra y el vehículo queda destruido (%s)" % [waited / 60.0, model.destroy_reason])
	var effects := lab.damage_effects
	if effects != null and effects.has_method("cookoff_count"):
		check(int(effects.call("cookoff_count")) > 0, "los chorros salen por las escotillas (VehicleDamageEffects)")
	check(v.drive_locked and v.gun_locked and v.turret_locked, "destruido: no anda, no dispara, no gira")
	await _frames(90)
	var outside := v.crew.evacuated_count
	var dead_inside := 0
	for role: String in v.crew.occupants:
		var s := v.crew.occupant(role)
		if s != null and _hurt(s):
			dead_inside += 1
	check(outside > 0, "%d ocupantes alcanzaron a salir" % outside)
	check(dead_inside == v.crew.count(), "los %d que quedaron adentro están heridos o muertos" % v.crew.count())
	_log.append("deflagración: %d tiros, %.1f s, salieron %d, adentro %d" % [shots, waited / 60.0, outside, v.crew.count()])
	await _close(lab)


func _test_driver_wounded() -> void:
	var lab := await _open_lab(3)
	var v := lab.vehicle
	v.definition = _quick_definition()
	await _frames(60)
	v.set_drive(1.0, 0.0)
	await _frames(180)
	var speed_before := absf(v.forward_speed())
	var driver := v.crew.occupant("driver")
	var event := lab.damage.new_event("PRUEBA", driver.entity_id, driver.global_position, "bullet", 400.0, lab.clock.tick)
	event.hit_zone = "body"
	lab.damage.apply(event)
	await _frames(4)
	check(not v.crew.is_capable("driver"), "el conductor queda fuera de combate (%s)" % HealthComponent.State.keys()[driver.health.state])
	check(v.drive_locked, "sin conductor el vehículo no responde al acelerador")
	await _frames(90)
	var speed_after := absf(v.forward_speed())
	check(speed_before > 2.0 and speed_after < 0.5, "se detiene: %.1f → %.2f m/s" % [speed_before, speed_after])
	var waited := 0
	while v.crew.swap_count == 0 and waited < 300:
		await tree.physics_frame
		waited += 1
	check(v.crew.swap_count > 0 and v.crew.is_capable("driver"), "otro tripulante toma el puesto a los %.1f s" % (waited / 60.0))
	await _close(lab)


func _test_turret_ring_workshop() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	v.definition = _quick_definition()
	await _frames(30)
	var model := v.damage_model
	model.reseed(9)
	var shots := _side_shots(v, APDS_25, 1.75, 0.74, 12, func() -> bool: return model.turret_jammed())
	check(model.turret_jammed(), "el aro de la torreta se destruye (%d tiros de APDS a su altura)" % shots)
	await _frames(2)
	var yaw := v.state.turret_yaw
	v.aim_angles(90.0, 0.0)
	await _frames(60)
	check(absf(v.state.turret_yaw - yaw) < 0.001, "torreta trabada: no gira")
	check(model.start_ring_repair() != "", "fuera del taller no se repara (%s)" % model.last_repair_failure)
	check(model.start_track_repair() != "" and not model.is_repairing(), "R en el campo tampoco lo arregla")
	lab.workshop.global_position = v.global_position
	var waited := 0
	while model.turret_jammed() and waited < 300:
		await tree.physics_frame
		waited += 1
	check(not model.turret_jammed() and waited > 60, "en el taller, quieto, se repara solo en %.1f s (ficha: %.0f s)" % [waited / 60.0, v.definition.ring_repair_seconds])
	await _frames(90)
	check(absf(v.state.turret_yaw - yaw) > 0.3, "y la torreta vuelve a girar")
	await _close(lab)


func _test_track_repair_time() -> void:
	var lab := await _open_lab(3)
	var v := lab.vehicle
	v.definition = _quick_definition()
	await _frames(60)
	var model := v.damage_model
	v.damage_track(0, 1.0e6, v.global_transform * Vector3(-1.6, 0.4, 0.0))
	check(v.is_track_broken(0), "oruga izquierda cortada")
	v.set_drive(0.6, 0.0)
	await _frames(30)
	var moving := absf(v.forward_speed()) > VehicleDamageModel.STILL_SPEED
	if moving:
		check(model.start_track_repair() == "tiene que estar quieto", "andando no se puede reparar")
	v.set_drive(0.0, 0.0)
	await _frames(120)
	check(model.start_track_repair() == "", "quieto, empieza la reparación (%s)" % model.last_repair_failure)
	await _frames(60)
	check(v.is_track_broken(0) and model.is_repairing(), "al segundo sigue rota: lleva tiempo (faltan %.1f s)" % float(model.repair.get("left", 0.0)))
	check(v.drive_locked, "mientras reparan no anda")
	var waited := 60
	while v.is_track_broken(0) and waited < 600:
		await tree.physics_frame
		waited += 1
	check(not v.is_track_broken(0) and absf(waited / 60.0 - v.definition.track_repair_seconds) < 0.6,
		"queda reparada a los %.1f s (ficha de prueba: %.0f s; real %.0f s)" % [waited / 60.0, v.definition.track_repair_seconds, BRADLEY.track_repair_seconds])
	# Moverse corta la reparación.
	v.damage_track(1, 1.0e6, v.global_transform * Vector3(1.6, 0.4, 0.0))
	await _frames(30)
	model.start_track_repair()
	v.set_drive(1.0, 0.0)
	await _frames(20)
	check(not model.is_repairing() and model.last_repair_failure.contains("cortada"), "acelerar corta la reparación (%s)" % model.last_repair_failure)
	v.set_drive(0.0, 0.0)
	await _close(lab)


func _test_evacuate_order() -> void:
	var lab := await _open_lab(3 + 8)
	var v := lab.vehicle
	await _frames(60)
	check(v.crew.count() == 11, "11 soldados adentro (3 tripulantes y 8 pasajeros)")
	var all_hidden := true
	for s in lab.soldiers:
		all_hidden = all_hidden and s.collision_layer == 0
	check(all_hidden, "sentados no chocan ni se los apunta como soldados sueltos")
	check(lab.order_evacuate(), "P: evacuar")
	await _frames(60)
	check(v.ramp != null and not v.ramp.is_closed(), "la rampa baja para los pasajeros")
	check(not lab.order_evacuate() and not v.crew.is_evacuating(), "P otra vez: cancelada (salieron %d)" % v.crew.evacuated_count)
	var first := v.crew.evacuated_count
	check(lab.order_evacuate(), "P de nuevo: sigue evacuando")
	var waited := 0
	while v.crew.is_evacuating() and waited < 60 * 30:
		await tree.physics_frame
		waited += 1
	check(v.crew.count() == 0, "salieron todos en %.1f s (%s)" % [waited / 60.0, v.crew.last_outcome])
	var by_ramp := 0
	var by_hatch := 0
	var standing := 0
	for s in lab.soldiers:
		var local := v.global_transform.affine_inverse() * s.global_position
		if local.z > 2.5:
			by_ramp += 1
		elif absf(local.x) > 1.8:
			by_hatch += 1
		if s.collision_layer != 0 and s.process_mode != Node.PROCESS_MODE_DISABLED:
			standing += 1
	check(by_ramp >= 6 and by_hatch >= 2, "pasajeros por la rampa (%d atrás) y tripulantes por las escotillas (%d al costado)" % [by_ramp, by_hatch])
	check(standing == 11, "afuera vuelven a ser soldados normales (%d)" % standing)
	_log.append("evacuación: primera tanda %d, todos en %.1f s, rampa %d, escotillas %d" % [first, waited / 60.0, by_ramp, by_hatch])
	await _close(lab)


## Factor de carga de la máquina en este momento (ver CALIBRATION_REF_USEC).
static func _load_factor() -> float:
	var times: Array[float] = []
	for k in 7:
		var t0 := Time.get_ticks_usec()
		var acc := Vector3.ZERO
		for i in 20000:
			acc += Vector3(float(i), 1.0, 2.0).normalized() * 0.5
		times.append(float(Time.get_ticks_usec() - t0))
	times.sort()
	return maxf(1.0, times[3] / CALIBRATION_REF_USEC)


func _test_cost() -> void:
	var lab := await _open_lab(3 + 8)
	var v := lab.vehicle
	await _frames(30)
	var load_before := _load_factor()
	var model := v.damage_model
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var profiles: Array[ArmorPenetration] = [RIFLE, HMG, APDS_25, AP_30]
	var worst := 0
	var totals := {}
	for profile in profiles:
		var sum := 0
		for i in 50:
			var y := rng.randf_range(0.5, 1.9)
			var z := rng.randf_range(-2.8, 2.8)
			var r := _hit(v, profile, Vector3(-1.72, y, z), Vector3.RIGHT, Vector3.LEFT, 100.0)
			sum += int(r["usec"])
			worst = maxi(worst, int(r["usec"]))
			if model.is_destroyed() or model.is_burning():
				model.dev_restore()
		totals[profile.ammo_id] = sum / 50.0
	model.dev_restore()
	# Lo mismo sin el dibujo de efectos (solo la lógica del daño) y sin ocupantes heridos que procesar.
	var saved_effects := model.effects
	model.effects = null
	var logic_sum := 0
	for i in 50:
		var r := _hit(v, APDS_25, Vector3(-1.72, rng.randf_range(0.5, 1.9), rng.randf_range(-2.8, 2.8)), Vector3.RIGHT, Vector3.LEFT, 100.0)
		logic_sum += int(r["usec"])
		if model.is_destroyed() or model.is_burning():
			model.dev_restore()
	model.effects = saved_effects
	model.dev_restore()
	totals["apds_sin_efectos"] = logic_sum / 50.0
	# Ráfaga de 200 tiros/min de 12,7 durante 6 s (20 tiros), con el paso de física andando.
	var burst_usec := 0
	for i in 20:
		var r := _hit(v, HMG, Vector3(-1.72, 0.75 + (i % 4) * 0.25, -1.0 + i * 0.1), Vector3.RIGHT, Vector3.LEFT, 300.0)
		burst_usec += int(r["usec"])
		await _frames(18)
	var step_usec := Time.get_ticks_usec()
	for i in 600:
		model.physics_step(1.0 / 60.0)
	step_usec = Time.get_ticks_usec() - step_usec
	var text := ", ".join(PackedStringArray(totals.keys().map(func(k: String) -> String: return "%s %.0f µs" % [k, totals[k]])))
	var load := maxf(load_before, _load_factor())
	text += " (carga de la máquina ×%.2f)" % load
	check(float(totals["25_apds_m791"]) < 1500.0 * load and float(totals["rifle_ball"]) < 400.0 * load, "costo medio por impacto: %s" % text)
	check(worst < 5000 * load, "el peor impacto tarda %d µs" % worst)
	check(burst_usec / 20.0 < 1000.0 * load, "ráfaga de 12,7 a 200/min: %.0f µs por impacto" % (burst_usec / 20.0))
	check(step_usec / 600.0 < 60.0 * load, "el paso del modelo de daño cuesta %.1f µs por cuadro" % (step_usec / 600.0))
	_log.append("costo: %s · peor %d µs · ráfaga %.0f µs/impacto · paso %.1f µs/cuadro" % [text, worst, burst_usec / 20.0, step_usec / 600.0])
	await _close(lab)


# --- JUG-230 -------------------------------------------------------------------------------

func _probe(lab: VehicleLab, v: TrackedVehicle) -> EffectsProbe:
	var probe := EffectsProbe.new()
	probe.name = "EffectsProbe"
	lab.add_child(probe)
	lab.blast_damage.set_effects(probe)
	v.damage_model.effects = probe
	return probe


func _first(probe: EffectsProbe, method: String) -> Array:
	for c in probe.calls:
		if c[0] == method:
			return c
	return []


func _wait_rocket(lab: VehicleLab, before: int, max_frames: int) -> int:
	var frames := 0
	while lab.rockets.detonation_count + lab.rockets.graze_count == before and frames < max_frames:
		await tree.physics_frame
		frames += 1
	return frames


func _test_panel_weapons() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	await _frames(30)
	var probe := _probe(lab, v)
	var xf := v.global_transform
	var summary := PackedStringArray()
	for index in 5:
		v.damage_model.dev_restore()
		v.damage_model.reseed(3 + index)
		await _frames(2)
		probe.calls.clear()
		var target := xf * Vector3(-1.6, 0.8, 0.3)
		var from := target + xf.basis * Vector3(-100.0, 1.0, 0.0)
		var r := lab.test_shot(from, target, index)
		var mark := _first(probe, "add_mark")
		var local_x := (mark[1] as Vector3).x if not mark.is_empty() else 0.0
		var fx := probe.count("ricochet") + probe.count("penetration") + probe.count("add_mark")
		check(r.has("outcome") and fx > 0 and local_x < -1.4,
			"%s: llega al modelo (%s, %s) y llama al dibujo (%d llamadas); la marca va sobre la chapa visible (x = %.2f)" % [
			VehicleLab.TEST_WEAPON_NAMES[index], r.get("outcome_name", "-"), r.get("region", "-"), fx, local_x])
		if int(r.get("outcome", -1)) == VehicleDamageModel.Outcome.PENETRATED:
			var pen := _first(probe, "penetration")
			var pen_local := xf.affine_inverse() * (pen[1] as Vector3) if not pen.is_empty() else Vector3.ZERO
			check(not pen.is_empty() and pen_local.x < -1.4, "%s perfora y las chispas salen de la chapa visible (x = %.2f)" % [
				VehicleLab.TEST_WEAPON_NAMES[index], pen_local.x])
		summary.append("%s %s (%d llamadas)" % [VehicleLab.TEST_WEAPON_NAMES[index], r.get("outcome_name", "-"), fx])
	# RPG desde el panel: vuela como cohete y su chorro llega al modelo y al dibujo.
	v.damage_model.dev_restore()
	await _frames(2)
	probe.calls.clear()
	var rpg_target := xf * Vector3(-1.72, 1.4, 0.2)
	var before := lab.rockets.detonation_count + lab.rockets.graze_count
	lab.test_shot(rpg_target + xf.basis * Vector3(-100.0, 0.5, 0.0), rpg_target, 5)
	var frames := await _wait_rocket(lab, before, 150)
	var rr := lab.rockets.last_result
	check(lab.rockets.detonation_count > 0 and rr.has("outcome") and (probe.count("heat_jet") > 0 or probe.count("add_mark") > 0),
		"RPG-7 del panel: vuela %d cuadros (%.2f s), detona en el vehículo (%s, %s) y llama a heat_jet (%d)" % [frames,
		frames / 60.0, rr.get("outcome_name", "-"), rr.get("region", "-"), probe.count("heat_jet")])
	summary.append("RPG %s (%d heat_jet)" % [rr.get("outcome_name", "-"), probe.count("heat_jet")])
	# El tirador visible se para a la distancia elegida, del lado de la cámara.
	lab.test_distance_index = 1
	var aim := xf * Vector3(-1.6, 1.4, 0.3)
	lab.fire_test_at(aim, 0)
	var flat := Vector2(lab.shooter_position.x - aim.x, lab.shooter_position.z - aim.z).length()
	check(absf(flat - 100.0) < 0.5, "el tirador del panel se para a %.1f m del punto (100 m elegidos)" % flat)
	lab.toggle_test_mode()
	await _frames(3)
	var panel := lab.find_child("TestPanel", true, false) as Control
	check(lab.test_mode and panel != null and panel.visible and panel.size.x <= 900.0 and panel.size.y <= 280.0,
		"I abre el panel de pruebas de impacto (%.0f × %.0f px)" % [panel.size.x if panel else 0.0, panel.size.y if panel else 0.0])
	_log230.append("panel: %s · %.0f × %.0f px" % [", ".join(summary), panel.size.x if panel else 0.0, panel.size.y if panel else 0.0])
	await _close(lab)


func _test_exit_through() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	await _frames(30)
	var probe := _probe(lab, v)
	v.damage_model.reseed(21)
	var r := _hit(v, AP_30, Vector3(-1.72, 0.6, 0.5), Vector3.RIGHT, Vector3.LEFT, 50.0)
	var parts := r["parts"] as PackedStringArray
	check(r["outcome"] == VehicleDamageModel.Outcome.PENETRATED and bool(r.get("exited", false)),
		"el 30 mm a 50 m por el costado inferior perfora y ATRAVIESA (salida por %s: %.0f mm de sobra contra %.0f)" % [
		r.get("exit_region", "-"), float(r.get("residual_mm", 0.0)), float(r.get("exit_mm", 0.0))])
	check(parts.has("fuel_lower"), "y daña lo del medio (%s)" % ", ".join(parts))
	var exit_local := v.global_transform.affine_inverse() * (r.get("exit_point", Vector3.ZERO) as Vector3)
	check(String(r.get("exit_region", "")) == "hull_side_lower_right" and exit_local.x > 1.6,
		"sale por la chapa del otro lado (x = %.2f m)" % exit_local.x)
	var spall := probe.last("exit_spall")
	check(not spall.is_empty() and (spall[1] as Vector3).distance_to(r["exit_point"]) < 0.01,
		"el dibujo recibe exit_spall en el punto de salida")
	var holes := 0
	for c in probe.calls:
		if c[0] == "add_mark" and int(c[4]) == VehicleDamageModel.Mark.HOLE:
			holes += 1
	check(holes == 2, "dos agujeros: entrada y salida (%d)" % holes)
	v.damage_model.dev_restore()
	v.damage_model.reseed(5)
	var thick := _hit(v, APDS_25, Vector3(-1.72, 1.4, 0.2), Vector3.RIGHT, Vector3.LEFT, 30.0)
	check(thick["outcome"] == VehicleDamageModel.Outcome.PENETRATED and not bool(thick.get("exited", true)) and thick.has("exit_region"),
		"el APDS por el costado con placa perfora pero no sale por el otro (%.0f mm de sobra contra %.0f)" % [
		float(thick.get("residual_mm", 0.0)), float(thick.get("exit_mm", 0.0))])
	_log230.append("atravesar: 30 mm sale por %s con %.0f/%.0f mm, piezas %s · APDS no sale (%.0f/%.0f)" % [r.get("exit_region", "-"),
		float(r.get("residual_mm", 0.0)), float(r.get("exit_mm", 0.0)), ", ".join(parts), float(thick.get("residual_mm", 0.0)),
		float(thick.get("exit_mm", 0.0))])
	await _close(lab)


## Vuelo del cohete sin colisiones: velocidades, alcance y deriva con viento cruzado.
## JUG-339: los ladrillos explotan y paran el chorro; las rejas y jaulas aplastan cohetes o los hacen detonar lejos; los
## paneles se desprenden.
func _armor_protects(v: TrackedVehicle) -> void:
	var model := v.damage_model
	var kit := v.armor_kit
	model.dev_restore()
	kit.restore()
	var at := Vector3(-1.72, 1.3, 1.6)
	var mesh := kit.linked["plate_left_rear"] as MeshInstance3D
	var total := kit.bricks_left("plate_left_rear")
	var stopped := 0
	for i in 10:
		kit.restore()
		var r := _hit(v, PG7V.armor, at, Vector3.RIGHT, Vector3.LEFT, 50.0)
		stopped += 1 if bool(r.get("brick", false)) and int(r["outcome"]) == VehicleDamageModel.Outcome.STOPPED else 0
	check(stopped == 10, "un ladrillo para el cohete PG-7V (%d de 10)" % stopped)
	check(kit.bricks_burst == 1 and kit.bricks_left("plate_left_rear") == total - 1, "explota un solo ladrillo")
	var t0 := Time.get_ticks_usec()
	kit.flush()
	var spent := Time.get_ticks_usec() - t0
	var colors: Variant = mesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var darkest := 1.0
	var clean := 0.0
	if colors != null:
		for c: Color in colors:
			darkest = minf(darkest, c.r)
			clean = maxf(clean, c.r)
	check(darkest < 0.2 and clean > 0.95, "los de alrededor quedan con hollín y los lejanos limpios (%.2f a %.2f; %d µs)" % [darkest, clean, spent])
	var again := _hit(v, PG7V.armor, at, Vector3.RIGHT, Vector3.LEFT, 50.0)
	check(not again.has("brick") and int(again["outcome"]) == VehicleDamageModel.Outcome.PENETRATED, "en el hueco ya no hay ladrillo: el segundo perfora")
	model.dev_restore()
	kit.restore()
	var tow: ArmorPenetration = load("res://content/definitions/vehicles/armor/ammo_tow2a_heat.tres")
	var tandem := _hit(v, tow, at, Vector3.RIGHT, Vector3.LEFT, 200.0)
	check(bool(tandem.get("brick", false)) and int(tandem["outcome"]) == VehicleDamageModel.Outcome.PENETRATED, "el misil en tándem gasta el ladrillo y perfora igual")
	model.dev_restore()
	kit.restore()
	# Jaula: la barra del camino lo toca; donde ya no hay barras, pasa.
	var xf := v.global_transform
	var from := xf * Vector3(0.4, 8.0, 1.2)
	var to := xf * Vector3(0.4, 3.0, 1.2)
	var screen := VehicleArmorKit.screen_hit(from, to, 0.046)
	check(not screen.is_empty() and screen["kit"] == kit and VehicleArmorKit.screen_hit(from, to, 0.046, v.get_rid()).is_empty(), "la jaula toca lo que viene de arriba, menos lo que tira el propio vehículo")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var light := 0
	var heavy := 0
	var slat := {"part": null}
	for part in kit._parts:
		if part.instance.name == &"OpenTurret":
			slat["part"] = part
	for i in 400:
		light += 1 if VehicleArmorKit.screen_stops(slat, PG7V.armor, rng) else 0
		heavy += 1 if VehicleArmorKit.screen_stops(slat, tow, rng) else 0
	check(light > 195 and light < 245 and heavy < 48, "la reja aplasta más de la mitad de los cohetes (%d de 400) y casi ningún misil pesado (%d)" % [light, heavy])
	kit.apply_blast(xf * Vector3(0.4, 4.1, 1.2), 3.0)
	kit.flush()
	check(kit.panels_lost == 4 and VehicleArmorKit.screen_hit(from, to, 0.046).is_empty(), "una explosión encima arranca la jaula entera (%d paños) y ya no protege" % kit.panels_lost)
	kit.restore()
	check(not VehicleArmorKit.screen_hit(from, to, 0.046).is_empty(), "al reparar vuelve la jaula")


func _rocket_run(definition: RocketDefinition, wind: Vector3, until_z: float) -> RocketProjectiles.Rocket:
	var r := RocketProjectiles.Rocket.new()
	r.definition = definition
	r.velocity = Vector3.FORWARD * definition.muzzle_velocity
	r.heading = Vector3.FORWARD
	while r.position.z > until_z and r.age < definition.self_destruct_s:
		RocketProjectiles.advance(r, wind, 9.8, 1.0 / 60.0)
	return r


func _test_rocket_flight() -> void:
	var r := RocketProjectiles.Rocket.new()
	r.definition = PG7VL
	r.velocity = Vector3.FORWARD * PG7VL.muzzle_velocity
	r.heading = Vector3.FORWARD
	var v01 := 0.0
	var v1 := 0.0
	var peak := 0.0
	var ignition := -1.0
	while r.age < PG7VL.self_destruct_s - 0.001:
		var travelled := r.travelled
		RocketProjectiles.advance(r, Vector3.ZERO, 9.8, 1.0 / 60.0)
		peak = maxf(peak, r.velocity.length())
		# Enciende al empezar el paso en que ya pasó los 11 m: lo recorrido antes de ese paso.
		if ignition < 0.0 and r.ignite_age >= 0.0:
			ignition = travelled
		if v01 == 0.0 and r.age >= 0.1 - 0.0001:
			v01 = r.velocity.length()
		if v1 == 0.0 and r.age >= 1.0 - 0.0001:
			v1 = r.velocity.length()
	check(v01 > 108.0 and v01 < 125.0, "PG-7VL a 0,1 s: %.0f m/s (~115–120: solo la carga de salida)" % v01)
	check(ignition > 10.0 and ignition < 13.0, "el sostenedor enciende a %.1f m de la boca (~11 m)" % ignition)
	check(v1 > 275.0 and v1 < 305.0 and peak < 310.0, "a 1 s: %.0f m/s (máx. %.0f; ~295)" % [v1, peak])
	check(r.travelled > 850.0 and r.travelled < 1000.0, "a los 4,5 s lleva %.0f m (autodestrucción ~920 m)" % r.travelled)
	# Viento cruzado de 8 m/s hacia +X: el cohete se tuerce HACIA el viento (−X); una bala (sin veleta) a favor.
	var wind := Vector3(8.0, 0.0, 0.0)
	var rocket := _rocket_run(PG7VL, wind, -200.0)
	var no_vane := PG7VL.duplicate() as RocketDefinition
	no_vane.weathervane_rate = 0.0
	var plain := _rocket_run(no_vane, wind, -200.0)
	check(rocket.position.x < -0.5, "con viento cruzado de 8 m/s se desvía %.1f m HACIA el viento a 200 m (efecto veleta)" % rocket.position.x)
	check(plain.position.x > 0.0, "sin el efecto veleta se iría %.1f m a favor (como una bala)" % plain.position.x)
	var far := _rocket_run(PG7VL, wind, -400.0)
	_log230.append("RPG PG-7VL: 0,1 s %.0f m/s · enciende a %.1f m · 1 s %.0f m/s · máx %.0f · 4,5 s %.0f m · viento 8 m/s: %.1f m a 200 m, %.1f m a 400 m (sin veleta %.1f)" % [
		v01, ignition, v1, peak, r.travelled, rocket.position.x, far.position.x, plain.position.x])
	var v_old := RocketProjectiles.Rocket.new()
	v_old.definition = PG7V
	v_old.velocity = Vector3.FORWARD * PG7V.muzzle_velocity
	v_old.heading = Vector3.FORWARD
	while v_old.age < 1.0:
		RocketProjectiles.advance(v_old, Vector3.ZERO, 9.8, 1.0 / 60.0)
	check(PG7V.armor.penetration_at(10.0) == PG7V.armor.penetration_at(500.0) and PG7VL.armor.penetration_at(300.0) >= 500.0,
		"la carga hueca penetra lo mismo a cualquier distancia (PG-7VL %.0f mm, PG-7V %.0f mm)" % [PG7VL.armor.penetration_at(300.0),
		PG7V.armor.penetration_at(300.0)])


func _test_rocket_self_destruct() -> void:
	var lab := await _open_lab()
	await _frames(10)
	var origin := Vector3(60.0, VehicleLab.ground_height(60.0, 60.0) + 2.0, 60.0)
	var dir := Vector3(0.0, sin(deg_to_rad(35.0)), -cos(deg_to_rad(35.0)))
	lab.rockets.fire(PG7VL, origin, dir, "PRUEBA", RID(), false)
	var frames := 0
	while lab.rockets.self_destruct_count == 0 and frames < 360:
		await tree.physics_frame
		frames += 1
	var flight := float(lab.rockets.last_result.get("flight_s", 0.0))
	check(lab.rockets.self_destruct_count == 1 and flight > 4.4 and flight < 4.6,
		"sin tocar nada se autodestruye a los %.2f s (%.0f m recorridos)" % [flight, float(lab.rockets.last_result.get("travelled_m", 0.0))])
	_log230.append("autodestrucción: %.2f s, %.0f m" % [flight, float(lab.rockets.last_result.get("travelled_m", 0.0))])
	await _close(lab)


func _test_rocket_vehicle() -> void:
	var lab := await _open_lab(3 + 8)
	var v := lab.vehicle
	await _frames(30)
	var probe := _probe(lab, v)
	v.damage_model.reseed(7)
	_strip_bricks(v)
	var xf := v.global_transform
	var target := xf * Vector3(-1.72, 1.4, 0.2)
	var from := target + xf.basis * Vector3(-100.0, 0.0, 0.0)
	from.y = VehicleLab.ground_height(from.x, from.z) + 1.6
	var before := lab.rockets.detonation_count + lab.rockets.graze_count
	lab.rockets.fire(PG7VL, from, RocketProjectiles.aim_direction(PG7VL, from, target), "PRUEBA", RID(), false)
	await _wait_rocket(lab, before, 150)
	var r := lab.rockets.last_result
	var parts: PackedStringArray = r.get("parts", PackedStringArray())
	var crew: PackedStringArray = r.get("crew", PackedStringArray())
	var local := xf.affine_inverse() * (r.get("point", Vector3.ZERO) as Vector3)
	check(int(r.get("outcome", -1)) == VehicleDamageModel.Outcome.PENETRATED and String(r.get("region", "")).begins_with("hull_side_upper_left"),
		"el PG-7VL a 100 m perfora el costado del Bradley (%s, %.0f mm efectivos contra %.0f; punto a %.2f m del centro)" % [
		r.get("region", "-"), float(r.get("effective_mm", 0.0)), float(r.get("penetration_mm", 0.0)), local.x])
	check(parts.has("fuel_upper") or parts.has("ammo_ready") or parts.has("turret_ring"),
		"el chorro daña lo que está en su línea: %s; heridos %d" % [", ".join(parts), crew.size()])
	check(probe.count("heat_jet") == 1 and float((probe.last("heat_jet") as Array)[4]) > 0.0,
		"el dibujo recibe heat_jet (separación %.2f m por las chapas espaciadas)" % (float(probe.last("heat_jet")[4]) if probe.count("heat_jet") > 0 else 0.0))
	check(bool(r.get("exited", false)), "con 500 mm le sobra para atravesar y salir por el otro lado (%s)" % r.get("exit_region", "-"))
	check(bool(r.get("detonated", false)), "la cabeza estalla también afuera (ExplosionService)")
	_log230.append("RPG al costado: %s · %.0f/%.0f mm · piezas %s · heridos %d · sale por %s · %d µs el impacto" % [r.get("outcome_name", "-"),
		float(r.get("effective_mm", 0.0)), float(r.get("penetration_mm", 0.0)), ", ".join(parts), crew.size(), r.get("exit_region", "-"),
		lab.rockets.last_impact_usec])
	await _close(lab)


## JUG-339: deja la chapa sola, sin ladrillos (para probar el chorro contra el casco).
func _strip_bricks(v: TrackedVehicle) -> void:
	for piece in v.armor_kit.pieces:
		v.armor_kit.drop_all(String(piece.name), Vector3.LEFT)


func _test_rocket_graze() -> void:
	var lab := await _open_lab()
	var v := lab.vehicle
	await _frames(30)
	_probe(lab, v)
	var steep := Vector3(cos(deg_to_rad(75.0)), 0.0, -sin(deg_to_rad(75.0)))
	var failed := 0
	for i in 5:
		v.damage_model.dev_restore()
		var r := _hit(v, HEAT_VL, Vector3(-1.72, 1.4, 0.2), steep, Vector3.LEFT, 100.0)
		if r["outcome"] == VehicleDamageModel.Outcome.RICOCHET and bool(r.get("fuze_failed", false)) and (r["parts"] as PackedStringArray).is_empty():
			failed += 1
	check(failed == 5, "a 75° de la normal la espoleta no inicia: patina sin daño adentro (%d de 5)" % failed)
	v.damage_model.dev_restore()
	_strip_bricks(v)
	var square := _hit(v, HEAT_VL, Vector3(-1.72, 1.4, 0.2), Vector3(cos(deg_to_rad(30.0)), 0.0, -sin(deg_to_rad(30.0))), Vector3.LEFT, 100.0)
	check(square["outcome"] == VehicleDamageModel.Outcome.PENETRATED, "a 30° inicia y perfora (%s)" % square["outcome_name"])
	# En vuelo: rasante sobre el suelo, patina y sigue.
	var origin := Vector3(60.0, VehicleLab.ground_height(60.0, 40.0) + 0.6, 40.0)
	var dir := Vector3(0.0, -sin(deg_to_rad(4.0)), cos(deg_to_rad(4.0)))
	var grazes := lab.rockets.graze_count
	lab.rockets.fire(PG7VL, origin, dir, "PRUEBA", RID(), false)
	var frames := 0
	while lab.rockets.graze_count == grazes and frames < 60:
		await tree.physics_frame
		frames += 1
	check(lab.rockets.graze_count > grazes, "un RPG rasante (86°) sobre el suelo no detona: patina (%d)" % (lab.rockets.graze_count - grazes))
	await _close(lab)


func _spawn_soldier(lab: VehicleLab, point: Vector3, id_prefix: String) -> Soldier:
	var soldier: Soldier = SOLDIER_SCENE.instantiate()
	soldier.faction_id = id_prefix
	soldier.entity_id = lab.registry.register(soldier, id_prefix)
	soldier.name = soldier.entity_id
	soldier.position = Vector3(point.x, VehicleLab.ground_height(point.x, point.z), point.z)
	lab.get_node("World").add_child(soldier)
	soldier.setup_combat(lab.clock, lab.damage, hash(soldier.entity_id))
	return soldier


func _test_backblast() -> void:
	var lab := await _open_lab()
	await _frames(10)
	var base := Vector3(60.0, 0.0, -20.0)
	var near := _spawn_soldier(lab, base + Vector3(0.0, 0.0, 4.0), "B")
	var mid := _spawn_soldier(lab, base + Vector3(0.5, 0.0, 16.0), "B")
	var front := _spawn_soldier(lab, base + Vector3(0.0, 0.0, -10.0), "B")
	var side := _spawn_soldier(lab, base + Vector3(10.0, 0.0, 0.0), "B")
	await _frames(20)
	var origin := Vector3(base.x, VehicleLab.ground_height(base.x, base.z) + 1.5, base.z)
	var list := lab.rockets.backblast(PG7VL, origin, Vector3.FORWARD, "TIRADOR")
	var effects := {}
	for e in list:
		effects[e["id"]] = e["effect"]
	check(String(effects.get(near.entity_id, "")) == "herido" and _hurt(near), "a 4 m detrás el contrachorro hiere (%s)" % effects.get(near.entity_id, "nada"))
	check(effects.has(mid.entity_id), "a 16 m detrás aturde (%s)" % effects.get(mid.entity_id, "nada"))
	check(not effects.has(front.entity_id) and not effects.has(side.entity_id) and not _hurt(front),
		"adelante y al costado nada (%d afectados)" % list.size())
	# Pared a 1 m detrás del tirador: le devuelve el contrachorro.
	var shooter := _spawn_soldier(lab, base + Vector3(-20.0, 0.0, 0.0), "B")
	var at := origin + Vector3(-20.0, 0.0, 0.0)
	lab.add_obstacle(at + Vector3(0.0, 0.0, 1.2), Vector3(4.0, 3.0, 0.4))
	await _frames(3)
	var walled := lab.rockets.backblast(PG7VL, at, Vector3.FORWARD, shooter.entity_id)
	var reflected := false
	for e in walled:
		if e["id"] == shooter.entity_id and e["effect"] == "pared detrás":
			reflected = true
	check(reflected, "con una pared a 1 m detrás el contrachorro vuelve sobre el tirador")
	_log230.append("contrachorro: %s · pared: %s" % [str(effects), str(reflected)])
	await _close(lab)


func _test_jug230_cost() -> void:
	var lab := await _open_lab(3 + 8)
	var v := lab.vehicle
	await _frames(30)
	var load_before := _load_factor()
	var xf := v.global_transform
	var model_usec := PackedInt32Array()
	var impact_usec := PackedInt32Array()
	var flight_peak := 0
	for i in 4:
		v.damage_model.dev_restore()
		await _frames(2)
		var target := xf * Vector3(-1.72, 1.2 + 0.15 * i, -1.0 + 0.6 * i)
		var from := target + xf.basis * Vector3(-80.0, 0.0, 0.0)
		from.y = VehicleLab.ground_height(from.x, from.z) + 1.6
		var before := lab.rockets.detonation_count + lab.rockets.graze_count
		lab.rockets.fire(PG7VL, from, RocketProjectiles.aim_direction(PG7VL, from, target), "PRUEBA", RID(), false)
		var frames := 0
		while lab.rockets.detonation_count + lab.rockets.graze_count == before and frames < 120:
			await tree.physics_frame
			flight_peak = maxi(flight_peak, lab.rockets.last_physics_usec if lab.rockets.active_count() > 0 else 0)
			frames += 1
		model_usec.append(int(lab.rockets.last_result.get("usec", 0)))
		impact_usec.append(lab.rockets.last_impact_usec)
	v.damage_model.dev_restore()
	await _frames(2)
	# Ráfaga de 12,7 a ~9 tiros/s (como el botón mantenido) y de 25 mm HEI-T a ~3/s, con el paso de física andando.
	var burst := {}
	for spec: Array in [[1, 30, 7], [2, 10, 18]]:
		var sum := 0
		var worst := 0
		for i in int(spec[1]):
			var target := xf * Vector3(-1.6, 0.75 + (i % 4) * 0.25, -1.5 + i * 0.1)
			var t0 := Time.get_ticks_usec()
			lab.test_shot(target + xf.basis * Vector3(-150.0, 1.0, 0.0), target, int(spec[0]))
			var cost := Time.get_ticks_usec() - t0
			sum += cost
			worst = maxi(worst, cost)
			await _frames(int(spec[2]))
			if v.damage_model.is_destroyed() or v.damage_model.is_burning():
				v.damage_model.dev_restore()
		burst[VehicleLab.TEST_WEAPON_NAMES[int(spec[0])]] = [sum / float(spec[1]), worst]
	var model_avg := 0.0
	var impact_avg := 0.0
	for k in model_usec.size():
		model_avg += model_usec[k] / float(model_usec.size())
		impact_avg += impact_usec[k] / float(impact_usec.size())
	var hmg: Array = burst["12,7 mm"]
	var hei: Array = burst["25 mm HEI-T"]
	var load := maxf(load_before, _load_factor())
	check(model_avg < 5000.0 * load, "RPG: el modelo de daño resuelve el chorro en %.0f µs de media (carga ×%.2f)" % [model_avg, load])
	check(impact_avg < 40000.0 * load, "RPG: el impacto completo (chorro + explosión de la cabeza y su dibujo) %.0f µs de media" % impact_avg)
	check(float(hmg[0]) < 1500.0 * load, "ráfaga de 12,7 a 9/s: %.0f µs por tiro (peor %d)" % [hmg[0], hmg[1]])
	check(float(hei[0]) < 25000.0 * load, "ráfaga de 25 mm HEI-T a 3/s (con su explosión): %.0f µs por tiro (peor %d)" % [hei[0], hei[1]])
	_log230.append("costo: RPG modelo %.0f µs, impacto %.0f µs (%s), vuelo %d µs/paso · 12,7 %.0f µs (peor %d) · 25 HEI-T %.0f µs (peor %d)" % [
		model_avg, impact_avg, str(impact_usec), flight_peak, hmg[0], hmg[1], hei[0], hei[1]])
	await _close(lab)


## El M242 de un Bradley contra otro Bradley (VehicleProjectiles): el impacto llega al modelo del blanco y al dibujo.
func _test_gun_vs_vehicle() -> void:
	var lab := await _open_lab()
	var shooter := lab.vehicle
	await _frames(20)
	var target := lab.spawn_target_bradley()
	await _frames(30)
	var probe := _probe(lab, target)
	var list: Array[TrackedVehicle] = [shooter]
	lab.select_vehicles(list)
	var aim := target.global_transform * Vector3(-1.72, 1.2, 0.0)
	var picked: Variant = null
	# La orden apunta al casco del otro (Ctrl/Alt + clic derecho ya no ve solo el suelo de atrás).
	var cam := lab.active_camera()
	cam.global_position = shooter.global_position + Vector3(0.0, 25.0, 15.0)
	cam.look_at(aim, Vector3.UP)
	await _frames(2)
	picked = lab._pick_fire_target(cam.unproject_position(aim))
	check(picked != null and (picked as Vector3).distance_to(aim) < 3.0,
		"apuntar con el mouse sobre otro vehículo da un punto en él (a %.1f m del casco)" % ((picked as Vector3).distance_to(aim) if picked != null else -1.0))
	lab.order_fire(aim)
	var frames := 0
	while target.damage_model.hit_count == 0 and frames < 400:
		await tree.physics_frame
		frames += 1
	var r := target.damage_model.last_result
	check(target.damage_model.hit_count > 0 and probe.count("add_mark") > 0,
		"el 25 mm del Bradley propio pega en el otro: %s en %s, %d marcas (%.1f s)" % [r.get("outcome_name", "-"), r.get("region", "-"),
		probe.count("add_mark"), frames / 60.0])
	_log230.append("M242 contra otro Bradley: %s en %s a los %.1f s" % [r.get("outcome_name", "-"), r.get("region", "-"), frames / 60.0])
	await _close(lab)
