extends TestSuite

const LAB: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")

func run() -> void:
	var harness := LabHarness.new(tree, LAB)
	var lab := await harness.open()
	for service: Node in [lab.autonomous_fire, lab.autonomous_cover, lab.postures, lab.peek,
			lab.contact_search, lab.care, lab.help_calls]:
		service.set("enabled", false)
	var unit := lab.spawn_soldier(Lab.FACTION_ID, Vector3(14, 0, -12), Vector3.BACK)
	await harness.wait_physics(10)
	var visual := unit.visual()
	visual.set_process(false)
	var skeleton := visual.find_child("Skeleton3D", true, false) as Skeleton3D
	var bone: int = visual.get("_magazine_bone")
	var mount: Node3D = visual.get("_weapon_mount")
	var prop := visual.weapon_prop()
	var position := skeleton.get_bone_pose_position(bone)
	skeleton.set_bone_pose_position(bone, position + Vector3(0.1, 0, 0))
	visual.call("_update_magazine")
	var revision := prop.magazine_revision
	var magazine: Node3D = prop.get("_magazine")
	for repeat in 20:
		visual.call("_update_magazine")
	check(prop.magazine_revision == revision, "OPT-01: pose idéntica no vuelve a escribir el cargador")
	skeleton.set_bone_pose_position(bone, position + Vector3(0.100001, 0, 0))
	visual.call("_update_magazine")
	check(prop.magazine_revision > revision, "OPT-02: un cambio de 1 micrómetro no se pierde por tolerancia")
	var moved := magazine.transform
	revision = prop.magazine_revision
	prop.drop()
	check(prop.magazine_revision > revision and not prop.is_held(), "OPT-02: soltar repone cargador e invalida cache")
	prop.hold(mount)
	visual.call("_update_magazine")
	# Hold vuelve a colocar el fusil en el montaje; comparar el cargador respecto al arma.
	check(magazine.transform == moved,
		"OPT-02: volver a mano con misma pose restaura el desplazamiento tras reset")
	revision = prop.magazine_revision
	# Girar, no trasladar: con un desplazamiento del cargador solo de traslación, trasladar el
	# montaje no cambia el desplazamiento resultante (lo deja igual y no hay nada que escribir),
	# y la prueba dependería de la pose del clip (JUG-030).
	mount.rotate_y(0.01)
	visual.call("_update_magazine")
	check(prop.magazine_revision > revision, "OPT-02: cambiar montaje invalida cache aunque pose sea igual")
	await harness.close_lab()
	await harness.dispose()

