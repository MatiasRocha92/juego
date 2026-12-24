extends TestSuite

const LAB: PackedScene = preload("res://content/maps/labs/lab_posture.tscn")

func run() -> void:
	var harness := LabHarness.new(tree, LAB)
	var lab := await harness.open()
	for service: Node in [lab.autonomous_fire, lab.autonomous_cover, lab.postures, lab.peek,
			lab.contact_search, lab.care, lab.help_calls]:
		service.set("enabled", false)
	var reference := await _check_players(lab, harness)
	await harness.close_lab()
	await harness.dispose()
	await tree.process_frame
	check(reference.get_ref() == null, "OPT-02: al liberar reproductores el índice débil no retiene la biblioteca")

func _check_players(lab: Lab, harness: LabHarness) -> WeakRef:
	var first := lab.spawn_soldier(Lab.FACTION_ID, Vector3(14, 0, -12), Vector3.BACK)
	var second := lab.spawn_soldier(Lab.FACTION_ID, Vector3(18, 0, -12), Vector3.BACK)
	await harness.wait_physics(5)
	var a := first.visual().find_child("AnimationPlayer", true, false) as AnimationPlayer
	var b := second.visual().find_child("AnimationPlayer", true, false) as AnimationPlayer
	var red := lab.registry.get_entity("B-SOL-01") as Soldier
	var r := red.visual().find_child("AnimationPlayer", true, false) as AnimationPlayer
	var library := a.get_animation_library("")
	check(library == b.get_animation_library("") and a != b, "OPT-01: mismo modelo comparte clips, conserva reproductores propios")
	check(library != r.get_animation_library(""), "OPT-02: modelos rojo y azul conservan bibliotecas distintas")
	var imported_model := SoldierVisual.BLUE_SCENE.instantiate()
	var imported_player := imported_model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var imported := imported_player.get_animation_library("")
	check(library != imported and library.get_animation("walk") != imported.get_animation("walk"),
		"OPT-02: biblioteca preparada y clips no son los originales del glTF")
	imported_model.free()
	first.visual().set_process(false)
	second.visual().set_process(false)
	a.play("walk")
	a.seek(0.1, true)
	b.play("walk")
	b.seek(0.3, true)
	check(absf(a.current_animation_position - b.current_animation_position) > 0.1,
		"OPT-02: reproducción y fase independientes sobre el mismo clip")
	a.speed_scale = 0.5
	b.speed_scale = 1.5
	a.play("aim")
	await harness.wait_physics(5)
	check(a.current_animation == "aim" and b.current_animation == "walk" and is_equal_approx(b.speed_scale, 1.5),
		"OPT-02: cambiar acción/velocidad de uno no altera al compañero")
	return weakref(library)
