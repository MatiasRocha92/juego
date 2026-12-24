extends TestSuite

## Las consultas reutilizadas deben leer geometría/estado actuales y ser independientes.
const LAB: PackedScene = preload("res://content/maps/labs/lab_field.tscn")

func run() -> void:
	var h := LabHarness.new(tree, LAB)
	var lab := await h.open()
	lab.get_node("Services").process_mode = Node.PROCESS_MODE_DISABLED
	for index in lab.units.size():
		var unit := lab.units[index] as Soldier
		unit.stop()
		_stop_callbacks(unit)
		unit.global_position = Vector3(200 + index * 5, 0, 200)
	var a := lab.player_units[0] as Soldier
	var b := lab.player_units[1] as Soldier
	a.global_position = Vector3(-36, 0, -45)
	b.global_position = a.global_position + Vector3.BACK * 2
	a.face(Vector3.BACK)
	b.face(Vector3.FORWARD)
	await h.wait_physics(2)
	var origin := a.global_position + Vector3.UP
	check(a.fire_control.ally_near_line(origin, origin + Vector3.BACK * 4),
		"QR-01: consulta larga detecta compañero")
	check(not a.fire_control.ally_near_line(origin, origin + Vector3.BACK * .5),
		"QR-02: acortar consulta no conserva longitud anterior")
	check(a.fire_control.ally_near_line(origin, origin + Vector3.BACK * 4),
		"QR-03: volver a alargar detecta en el mismo tick")
	check(not a.fire_control.ally_near_line(origin, origin + Vector3.BACK * 4, b),
		"QR-04: exclusión lógica se evalúa en cada llamada")
	check(not a.fire_control.ally_near_line(origin, origin + Vector3.RIGHT * 4),
		"QR-05: giro actualiza el prisma")
	check(a.scan.call("_ally_ahead") == b and b.scan.call("_ally_ahead") == a,
		"QR-06: observadores tienen origen y exclusión propios")
	a.face(Vector3.FORWARD)
	check(a.scan.call("_ally_ahead") == null and b.scan.call("_ally_ahead") == a,
		"QR-07: girar un observador no altera el otro")
	a.face(Vector3.BACK)
	b.global_position = a.global_position + Vector3.BACK * .8
	await h.wait_physics(2)
	var fast: Vector3 = a.locomotion.call("_keep_personal_space", Vector3.BACK * 6, 1.0 / 60.0)
	var slow: Vector3 = a.locomotion.call("_keep_personal_space", Vector3.BACK * .1, 1.0 / 60.0)
	var fast_again: Vector3 = a.locomotion.call("_keep_personal_space", Vector3.BACK * 6, 1.0 / 60.0)
	check(fast.z < 3.0 and slow.is_equal_approx(Vector3.BACK * .1) and fast_again.is_equal_approx(fast),
		"QR-08: radio exacto cambia con velocidad sin perder separación")
	var longer_step: Vector3 = a.locomotion.call("_keep_personal_space", Vector3.BACK * 6, 1.0 / 30.0)
	check(longer_step.z < fast.z and longer_step.z > 0,
		"QR-09: delta actual cambia radio y límite de avance")
	b.global_position = a.global_position + Vector3.RIGHT * 8
	await h.wait_physics(2)
	check(not a.fire_control.ally_near_line(origin, origin + Vector3.BACK * 4)
		and a.scan.call("_ally_ahead") == null,
		"QR-10: compañero que se retira desaparece de las consultas")
	var free: Vector3 = a.locomotion.call("_keep_personal_space", Vector3.BACK * 6, 1.0 / 60.0)
	check(free.is_equal_approx(Vector3.BACK * 6), "QR-11: espacio despejado permite velocidad completa")
	a.global_position += Vector3.RIGHT * 8
	a.face(Vector3.RIGHT)
	b.global_position = a.global_position + Vector3.RIGHT * 2
	await h.wait_physics(2)
	check(a.scan.call("_ally_ahead") == b, "QR-12: búsqueda usa posición nueva del observador")
	await h.close_lab()
	await h.dispose()


func _stop_callbacks(node: Node) -> void:
	# PROCESS_MODE_DISABLED retira CollisionObject3D del mundo por defecto.
	# Mantener sus colisiones activas y detener solo los callbacks del comportamiento.
	node.set_physics_process(false)
	node.set_process(false)
	for child: Node in node.get_children():
		_stop_callbacks(child)
