class_name SoldierLab
extends Node3D
## Laboratorio de los soldados nuevos (JUG-348): los 16 roles en fila, cualquier clip, cintas, caras al azar y multitud
## para medir cuánto cuestan. Solo muestra: acá no hay combate ni IA.

const CLIPS: Dictionary = {
	"Con el arma": [
		["Quieto", &"idle"],
		["Quieto (2)", &"rifle_aiming_idle"],
		["Apuntar", &"idle_aiming"],
		["Disparar", &"firing_rifle"],
		["Recargar", &"reload"],
		["Agachado", &"idle_crouching"],
		["Apuntar agachado", &"idle_crouching_aiming"],
		["Recargar agachado", &"reload_crouch"],
		["Recarga capturada (1)", &"captured_reloading"],
		["Recarga capturada (2)", &"captured_reload"],
		["Recarga capturada agachado", &"captured_reload_crouch"],
		["Recarga capturada tendido", &"captured_reload_prone"],
	],
	"Caminar": [
		["Arrancar a caminar", &"start_walking"],
		["Adelante", &"walk_forward"],
		["Adelante (2)", &"walking"],
		["Atrás", &"walk_backward"],
		["Atrás (2)", &"walking_backwards"],
		["Izquierda", &"walk_left"],
		["Derecha", &"walk_right"],
		["Adelante izquierda", &"walk_forward_left"],
		["Adelante derecha", &"walk_forward_right"],
		["Atrás izquierda", &"walk_backward_left"],
		["Atrás derecha", &"walk_backward_right"],
		["De costado rápido der.", &"strafe"],
		["De costado rápido izq.", &"strafe_2"],
		["De costado izquierda", &"strafe_left"],
		["De costado derecha", &"strafe_right"],
	],
	"Caminar agachado": [
		["Adelante", &"walk_crouching_forward"],
		["Atrás", &"walk_crouching_backward"],
		["Izquierda", &"walk_crouching_left"],
		["Derecha", &"walk_crouching_right"],
		["Adelante izquierda", &"walk_crouching_forward_left"],
		["Adelante derecha", &"walk_crouching_forward_right"],
		["Atrás izquierda", &"walk_crouching_backward_left"],
		["Atrás derecha", &"walk_crouching_backward_right"],
		["Correr a la izquierda", &"crouch_strafe_run_left"],
		["Correr a la derecha", &"crouch_strafe_run_right"],
	],
	"Correr": [
		["Arrancar a correr (1)", &"rifle_start_run"],
		["Arrancar a correr (2)", &"idle_to_running"],
		["Frenar", &"running_to_stop"],
		["Adelante", &"run_forward"],
		["Adelante (2)", &"rifle_run"],
		["Atrás", &"run_backward"],
		["Atrás (2)", &"run_backwards"],
		["Izquierda", &"run_left"],
		["Derecha", &"run_right"],
		["Adelante izquierda", &"run_forward_left"],
		["Adelante derecha", &"run_forward_right"],
		["Atrás izquierda", &"run_backward_left"],
		["Atrás derecha", &"run_backward_right"],
	],
	"A toda carrera": [
		["Adelante", &"sprint_forward"],
		["Atrás", &"sprint_backward"],
		["Izquierda", &"sprint_left"],
		["Derecha", &"sprint_right"],
		["Adelante izquierda", &"sprint_forward_left"],
		["Adelante derecha", &"sprint_forward_right"],
		["Atrás izquierda", &"sprint_backward_left"],
		["Atrás derecha", &"sprint_backward_right"],
	],
	"Girar y saltar": [
		["Girar 90° izquierda", &"turn_90_left"],
		["Girar 90° derecha", &"turn_90_right"],
		["Girar izquierda", &"turn_left"],
		["Girar 45° derecha", &"turning_right_45_degrees"],
		["Agachado 90° izquierda", &"crouching_turn_90_left"],
		["Agachado 90° derecha", &"crouching_turn_90_right"],
		["Salto completo", &"rifle_jump"],
		["Despegar", &"jump_up"],
		["En el aire", &"jump_air"],
		["Aterrizar", &"jump_down"],
	],
	"Cuerpo a tierra": [
		["Tirarse", &"crouch_to_prone"],
		["Tendido", &"prone_idle"],
		["Disparar", &"prone_firing_rifle"],
		["Recargar", &"reload_prone"],
		["Empezar a avanzar", &"prone_forward_start"],
		["Arrastrarse adelante", &"crawl_forward_in_prone"],
		["Dejar de avanzar", &"prone_forward_stop"],
		["Empezar a retroceder", &"prone_backwards_start"],
		["Arrastrarse atrás", &"crawl_backwards_in_prone"],
		["Arrastrarse atrás (2)", &"moving_backward_in_prone_position"],
		["Dejar de retroceder", &"prone_backwards_stop"],
		["Girar izquierda", &"prone_left_turn"],
		["Girar derecha", &"prone_right_turn"],
		["Rodar izquierda", &"prone_roll_left"],
		["Rodar derecha", &"prone_roll_right"],
		["Pasar a una rodilla", &"rifle_prone_to_kneel"],
	],
	"Cobertura y granadas": [
		["Cubrirse izquierda", &"taking_cover_left"],
		["Cubrirse derecha", &"taking_cover_right"],
		["Salir por la izquierda", &"leave_cover_left"],
		["Salir por la derecha", &"leave_cover_right"],
		["Lanzar granada", &"toss_grenade"],
		["Granada tendido", &"throw_grenade"],
		["Salir de la trinchera", &"braced_hang_to_crouch"],
	],
	"Heridas y caídas": [
		["Recibir un impacto", &"hit_reaction"],
		["Caer: de frente", &"death_from_front"],
		["Caer: por la espalda", &"death_from_back"],
		["Caer: desde la derecha", &"death_from_right"],
		["Caer: cabeza, de frente", &"death_from_front_headshot"],
		["Caer: cabeza, por detrás", &"death_from_back_headshot"],
		["Caer: agachado", &"death_crouching_headshot_front"],
		["Herido en el suelo", &"fallen_idle"],
		["Levantarse como quedó", &"get_up"],
		["Levantarse boca arriba", &"stand_up"],
		["Levantarse boca abajo", &"standing_up"],
		["Dar RCP", &"administering_cpr"],
		["Recibir RCP", &"receiving_cpr"],
		["Tirar de un peso", &"sumo_high_pull"],
		["Arrastrar a un herido", &"drag_wounded"],
	],
}
## Lo que sigue al terminar un clip de transición.
const NEXT: Dictionary = {
	&"start_walking": &"walk_forward", &"idle_to_running": &"run_forward", &"rifle_start_run": &"run_forward", &"running_to_stop": &"idle",
	&"leave_cover_left": &"run_forward", &"leave_cover_right": &"run_forward", &"crouch_to_prone": &"prone_idle", &"rifle_prone_to_kneel": &"idle_crouching",
	&"prone_forward_start": &"crawl_forward_in_prone", &"prone_backwards_start": &"crawl_backwards_in_prone", &"prone_forward_stop": &"prone_idle",
	&"prone_backwards_stop": &"prone_idle", &"prone_left_turn": &"prone_idle", &"prone_right_turn": &"prone_idle", &"prone_roll_left": &"prone_idle",
	&"prone_roll_right": &"prone_idle", &"reload": &"idle", &"reload_crouch": &"idle_crouching", &"reload_prone": &"prone_idle", &"toss_grenade": &"idle",
	&"throw_grenade": &"prone_idle", &"hit_reaction": &"idle", &"stand_up": &"idle", &"standing_up": &"idle", &"rifle_jump": &"idle", &"jump_up": &"jump_air", &"jump_down": &"idle",
}
const CROWDS: Array[int] = [16, 48, 96]
const AT_CLIPS: Dictionary = {&"idle": "hold", &"rifle_aiming_idle": "aim", &"idle_aiming": "aim", &"firing_rifle": "fire", &"reload": "reload", &"idle_crouching": "hold_crouch", &"idle_crouching_aiming": "aim_crouch", &"reload_crouch": "reload_crouch"}

var soldiers: Array[SoldierV2] = []
var clip: StringName = &"idle"

var _camera: Camera3D
var _target := Vector3(0.0, 1.0, 0.0)
var _yaw: float = 0.0
var _pitch: float = -0.22
var _distance: float = 9.0
var _count: int = 16
var _squad_seed: int = 1
var _blue: StringName = &"blue"
var _red: StringName = &"white"
var _status: Label


func _ready() -> void:
	_camera = Camera3D.new()
	_camera.fov = 45.0
	_camera.current = true
	add_child(_camera)
	var ground := StaticBody3D.new()
	var plane := CollisionShape3D.new()
	plane.shape = WorldBoundaryShape3D.new()
	ground.add_child(plane)
	add_child(ground)
	_build_panel()
	spawn(_count)


func spawn(count: int) -> void:
	for soldier: SoldierV2 in soldiers:
		soldier.queue_free()
	soldiers.clear()
	_count = count
	var ids: Array = SoldierCatalog.roles().keys()
	var faces: Dictionary = {}
	for i: int in count:
		var id: String = ids[i % ids.size()]
		var group: String = SoldierCatalog.roles()[id]["group"]
		var turn: int = faces.get(group, 0)
		faces[group] = turn + 1
		var soldier := SoldierV2.new()
		add_child(soldier)
		soldier.setup(id, SoldierCatalog.pick_heads(group, turn + 1, _squad_seed)[turn], _blue if id.begins_with("blue") else _red)
		soldier.position = _place(i)
		soldiers.append(soldier)
	play(clip)


static func _place(i: int) -> Vector3:
	return Vector3((float(i % 8) - 3.5) * 1.5, 0.0, float(i / 8) * -2.4)


## Impacto a todos en el mismo hueso, de frente a cada uno. force en N·s.
func shoot_all(bone: String, force: float, lethal: bool, behind: bool = false) -> void:
	for soldier: SoldierV2 in soldiers:
		soldier.physics.take_hit(bone, (soldier.global_basis.z * (1.0 if behind else -1.0)).rotated(Vector3.UP, randf_range(-0.4, 0.4)), force, lethal)


func blast(at: Vector3, force: float = 620.0, radius: float = 6.0) -> void:
	for soldier: SoldierV2 in soldiers:
		soldier.physics.apply_explosion(at, force, radius)


## Lo que hay bajo el cursor: el hueso más cercano a la línea de tiro. Clic: disparo mortal; Mayús: solo se sacude; Ctrl: explosión.
func _click(event: InputEventMouseButton) -> void:
	var from := _camera.project_ray_origin(event.position)
	var line := _camera.project_ray_normal(event.position)
	if event.ctrl_pressed:
		if line.y < -0.01:
			blast(from + line * (-from.y / line.y) + Vector3.UP * 0.1)
		return
	var best := 0.22
	var target: SoldierV2 = null
	var bone := ""
	for soldier: SoldierV2 in soldiers:
		for spec: Dictionary in PhysicalSkeleton.BODIES:
			var at := soldier.physics.bone_position(spec["bone"])
			var gap := at.distance_to(from + line * maxf(0.0, (at - from).dot(line)))
			if gap < best:
				best = gap
				target = soldier
				bone = spec["bone"]
	if target != null:
		target.physics.take_hit(bone, line, 90.0 if event.shift_pressed else 60.0, not event.shift_pressed)


## Cada soldado hace lo mismo con su arma; los de lanzacohetes usan sus clips propios.
func play(what: StringName) -> void:
	clip = what
	for i: int in soldiers.size():
		var soldier := soldiers[i]
		if what == &"get_up":
			soldier.get_up()
			continue
		soldier.position = _place(i) if soldier.physics.is_down() else soldier.position
		if String(what).contains("prone") or what in [&"throw_grenade", &"stand_up", &"standing_up"]:
			soldier.use_weapon(soldier.rifle, false, true)                       # el lanzacohetes no se usa tendido: pasa al fusil
		var own := _own(what, soldier.weapon)
		if not soldier.play(own):                                             # los lanzacohetes nunca se usan tendido
			var low := String(what).contains("prone")
			soldier.play(_own(&"idle_crouching" if low else &"idle", soldier.weapon))
		elif NEXT.has(what):
			soldier.then(_own(NEXT[what], soldier.weapon))
		elif own.ends_with("_fire"):
			soldier.then(_own(&"idle_aiming", soldier.weapon))
		if bool(SoldierCatalog.clip_info(SoldierCatalog.resolve(own, soldier.weapon)).get("loop", false)):
			soldier.player.seek(fmod(float(i) * 0.37, soldier.player.current_animation_length), true)


func _own(what: StringName, weapon: StringName) -> StringName:
	if SoldierV2.LAUNCHER_TAGS.has(weapon) and AT_CLIPS.has(what):
		return StringName("%s_%s" % [SoldierV2.LAUNCHER_TAGS[weapon], AT_CLIPS[what]])
	if what in [&"reload", &"reload_crouch", &"reload_prone"]:
		return StringName("%s_%s" % [weapon, what])
	return what


func look_from(target: Vector3, yaw: float, pitch: float, distance: float) -> void:
	_target = target
	_yaw = yaw
	_pitch = pitch
	_distance = distance


func _process(delta: float) -> void:
	var move := Vector3(float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)), 0.0, float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
	_target += move.rotated(Vector3.UP, _yaw) * delta * maxf(1.5, _distance * 0.7)
	var turn := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _pitch)
	_camera.transform = Transform3D(turn, _target + turn.z * _distance)
	_status.text = "%d soldados · %d FPS · %d dibujos" % [soldiers.size(), Engine.get_frames_per_second(), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		_yaw -= event.relative.x * 0.006
		_pitch = clampf(_pitch - event.relative.y * 0.005, -1.45, 0.25)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_click(event)
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = maxf(0.7, _distance * 0.88)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = minf(200.0, _distance * 1.14)
	elif event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file("res://game/boot/boot.tscn")


func _build_panel() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.theme = DevTheme.shared()
	panel.position = Vector2(12, 12)
	layer.add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)
	_status = Label.new()
	box.add_child(_status)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(390, 330)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for group: String in CLIPS:
		var heading := Label.new()
		heading.text = group
		list.add_child(heading)
		var grid := GridContainer.new()
		grid.columns = 2
		list.add_child(grid)
		for item: Array in CLIPS[group]:
			_button(grid, item[0], play.bind(item[1]))
	var heading := Label.new()
	heading.text = "Físicas"
	box.add_child(heading)
	var hits := GridContainer.new()
	hits.columns = 2
	box.add_child(hits)
	_button(hits, "Impacto sin caer", shoot_all.bind("chest", 90.0, false))
	_button(hits, "Caer: tiro al pecho", shoot_all.bind("chest", 65.0, true))
	_button(hits, "Caer: tiro en la cabeza", shoot_all.bind("head", 30.0, true))
	_button(hits, "Caer: por la espalda", shoot_all.bind("chest", 65.0, true, true))
	_button(hits, "Explosión en el medio", blast.bind(Vector3(0.0, 0.1, -1.2)))
	_button(hits, "Levantarse", play.bind(&"get_up"))
	_button(box, "Antitanque: cambiar de arma", _switch.bind(false))
	_button(box, "Antitanque: cambiar agachado", _switch.bind(true))
	_button(box, "Otras caras", func() -> void:
		_squad_seed += 1
		spawn(_count))
	var blue := HBoxContainer.new()
	box.add_child(blue)
	for pair: Array in [["Azul", &"blue"], ["Amarilla", &"yellow"], ["Verde", &"green"]]:
		_button(blue, pair[0], _tape.bind(true, pair[1]))
	var red := HBoxContainer.new()
	box.add_child(red)
	for pair: Array in [["Blanca", &"white"], ["Roja", &"red"]]:
		_button(red, pair[0], _tape.bind(false, pair[1]))
	var crowd := HBoxContainer.new()
	box.add_child(crowd)
	for count: int in CROWDS:
		_button(crowd, "%d soldados" % count, spawn.bind(count))
	var help := Label.new()
	help.text = "Botón derecho: girar · Rueda: acercar · WASD: mover · Esc: menú\nClic en un soldado: disparo · Mayús+clic: herida leve · Ctrl+clic: explosión"
	box.add_child(help)


func _switch(crouched: bool) -> void:
	for soldier: SoldierV2 in soldiers:
		soldier.switch_weapon(crouched)


func _tape(is_blue: bool, tape: StringName) -> void:
	if is_blue:
		_blue = tape
	else:
		_red = tape
	for soldier: SoldierV2 in soldiers:
		if soldier.role.begins_with("blue") == is_blue:
			soldier.set_tape(tape)


func _button(parent: Control, title: String, action: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(action)
	parent.add_child(button)
