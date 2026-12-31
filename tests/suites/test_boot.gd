extends TestSuite

## M0: el entorno es el registrado y la escena de arranque abre y se libera sin dejar restos.
## JUG-181: menú del modo DEV con dos herramientas y los laboratorios en una solapa cerrada.

const BOOT_SCENE_PATH: String = "res://game/boot/boot.tscn"
const EXPECTED_ENGINE: String = "4.7.2-stable"
const EXPECTED_PHYSICS: String = "Jolt Physics"


func run() -> void:
	var info := BuildInfo.collect()
	check(info["engine"] == EXPECTED_ENGINE, "motor %s (obtenido %s)" % [EXPECTED_ENGINE, info["engine"]])
	check(info["physics_3d"] == EXPECTED_PHYSICS, "backend físico %s (obtenido %s)" % [EXPECTED_PHYSICS, info["physics_3d"]])
	check(info["physics_ticks"] == 60, "física a 60 Hz (obtenido %s)" % info["physics_ticks"])
	check(info["renderer_setting"] == "forward_plus", "renderer configurado Forward+ (obtenido %s)" % info["renderer_setting"])
	check(ProjectSettings.get_setting("application/run/main_scene") == BOOT_SCENE_PATH, "la escena principal es la de arranque")
	check(ProjectSettings.get_setting("debug/file_logging/enable_file_logging.pc", false), "el registro de errores a archivo está activo")

	var scene: PackedScene = load(BOOT_SCENE_PATH)
	check(scene != null, "la escena de arranque carga")
	if scene == null:
		return
	var boot: Control = scene.instantiate()
	tree.root.add_child(boot)
	await tree.process_frame
	var label: Label = boot.get_node("%InfoLabel")
	check(label.text.contains(EXPECTED_ENGINE), "la escena muestra la versión del motor")
	# JUG-181 (S-0, D415): dos herramientas a la vista y los laboratorios en una solapa cerrada.
	check(boot.theme != null and boot.theme == DevTheme.shared(), "el menú usa el tema compartido DevTheme")
	var fold := boot.get_node_or_null("%LabsFold") as FoldableContainer
	check(fold != null and fold.folded, "la solapa «Laboratorios (desarrollo)» existe y empieza cerrada")
	var buttons: Array[String] = []
	for node in boot.find_children("*", "Button", true, false):
		buttons.append(node.name)
	for main_name: String in ["OpenMapEditorButton", "OpenSoundLabButton", "QuitButton"]:
		var main := boot.get_node_or_null("%" + main_name) as Button
		check(main != null and main.is_visible_in_tree() and (fold == null or not fold.is_ancestor_of(main)),
			"%s está a la vista, fuera de la solapa" % main_name)
	var labs: Array[String] = []
	for node in boot.find_children("*", "Button", true, false):
		if fold != null and fold.is_ancestor_of(node):
			labs.append(node.name)
	check(labs == (["OpenFieldLabButton", "OpenPostureLabButton", "OpenMedicalLabButton", "OpenWeaponSpaceButton",
			"OpenHouseLabButton", "OpenVaultLabButton", "OpenTwoStoreyLabButton", "OpenProceduralLabButton",
			"OpenCraterLabButton", "OpenDestructionLabButton", "OpenExplosionLabButton", "OpenVehicleLabButton",
			"OpenSoldierLabButton"] as Array[String]),
		"la solapa tiene los 12 laboratorios (campo, posturas, heridos, fusil, casa, saltos, dos plantas, casa generada, cráteres, destrucción, explosiones, vehículos) %s" % [labs])
	check(buttons.size() == labs.size() + 3, "no hay otros botones en el menú %s" % [buttons])
	var lab_scenes: Dictionary = boot.LAB_SCENES
	check(lab_scenes.keys() == (labs as Array), "cada botón de la solapa tiene su escena en LAB_SCENES")
	for button_name: String in lab_scenes:
		var path: String = lab_scenes[button_name]
		check(ResourceLoader.exists(path), "la escena de %s existe (%s)" % [button_name, path])
		var lab_button := boot.get_node("%" + button_name) as Button
		check(not lab_button.disabled and not lab_button.tooltip_text.is_empty(), "%s está habilitado y tiene ayuda" % button_name)
	check(ResourceLoader.exists(boot.MAP_EDITOR_PATH), "la escena del creador de mapas existe")
	var sound := boot.get_node("%OpenSoundLabButton") as Button
	var sound_exists := ResourceLoader.exists(boot.SOUND_LAB_PATH)
	check(sound.disabled == not sound_exists, "el laboratorio de sonido se habilita solo si existe su escena (existe: %s)" % sound_exists)
	check(sound_exists or boot.find_child("SoonChip", true, false) != null, "sin escena de sonido se ve el chip «Próximamente»")
	await tree.process_frame
	check(boot.get_viewport().gui_get_focus_owner() == boot.get_node("%OpenMapEditorButton"),
		"el foco inicial está en «Abrir el creador de mapas» (Enter lo abre)")

	boot.queue_free()
	await tree.process_frame
	check(not is_instance_valid(boot), "la escena se libera")
	check(tree.root.get_child_count() == 0, "no quedan nodos en el árbol tras liberarla")
