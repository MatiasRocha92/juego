class_name SoldierV2
extends Node3D
## Soldado nuevo (JUG-348): cuerpo, cabeza y arma como tres mallas sobre un mismo esqueleto, con cinco niveles de detalle.
## Solo se ve y se anima: no decide nada ni toca salud, munición o movimiento.

## Avisa los momentos del clip que otros sistemas necesitan: «fire», «mag_out», «grenade_release», «case_out»…
signal clip_event(event: StringName)
## El arma nueva ya está en las manos.
signal weapon_changed(weapon: StringName)

## Distancia (m) hasta la que se ve cada nivel; el último sigue hasta el infinito.
const LOD_ENDS: Array[float] = [7.0, 20.0, 50.0, 110.0, 0.0]

var role: String = ""
var head: String = ""
## Arma en las manos. El antitanque lleva dos: `rifle` y `launcher`; la que no usa cuelga en la espalda.
var weapon: StringName = &""
var rifle: StringName = &""
var launcher: StringName = &""
var skeleton: Skeleton3D
var player: AnimationPlayer
## Impactos, caídas y explosiones.
var physics: SoldierPhysics
## Proyectil puesto en el lanzacohetes y cuántos quedan en la espalda.
var loaded: bool = true
var spare_rounds: int = 2

## Cada cuántos cuadros se mueve según la distancia a la cámara: [metros, cuadros]. De lejos no se nota y ahorra casi todo el costo.
const ANIMATION_RATES: Array[Vector2] = [Vector2(25.0, 1.0), Vector2(60.0, 2.0), Vector2(120.0, 3.0), Vector2(INF, 5.0)]

## Clips de lanzacohetes que reemplazan a los generales de fusil.
const LAUNCHER_TAGS: Dictionary = {&"rpg7": "rpg", &"rpg7v2": "rpg", &"carl_gustaf": "cg"}

var _bridge: PoseBridge
var _varied: bool = false
var _pending: float = 0.0
var _phase: int = 0
var _body: Array[MeshInstance3D] = []
var _gun: Array[MeshInstance3D] = []
var _guns: Dictionary = {}
var _switching: bool = false
var _events: Array = []
var _slack: Array = []
var _next_event: int = 0
var _last_frame: float = 0.0
var _slack_value: float = 0.0


## role: «blue_sof_medic»…; head_id: «01»… (vacío = la primera de su grupo); tape: clave de SoldierCatalog.TAPES o vacío.
func setup(role_id: String, head_id: String = "", tape: StringName = &"") -> void:
	var data: Dictionary = SoldierCatalog.roles()[role_id]
	role = role_id
	head = head_id if not head_id.is_empty() else String(SoldierCatalog.heads(data["group"])[0])
	weapon = StringName(data["weapon"])
	rifle = weapon
	launcher = StringName(data.get("launcher", ""))
	var rig: Node3D = (load(SoldierCatalog.ANIMS) as PackedScene).instantiate()
	add_child(rig)
	skeleton = rig.find_children("*", "Skeleton3D", true, false)[0]
	player = rig.find_children("*", "AnimationPlayer", true, false)[0]
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.playback_default_blend_time = 0.25
	_phase = get_instance_id() % 60
	_body = _add_part("bodies/" + role, SoldierCatalog.material("bodies/kit_" + String(data["kit"])))
	_add_part("heads/head_" + head, SoldierCatalog.material("heads/head_" + head, true))
	for gun: StringName in [rifle, launcher]:
		if gun != &"":
			_guns[gun] = _add_part("weapons/" + String(gun), SoldierCatalog.material("weapons/" + String(gun)))
	_gun = _guns[weapon]
	if launcher != &"":
		_hang(launcher, true)
	player.current_animation_changed.connect(_on_clip_changed)
	set_tape(tape if tape != &"" else StringName(data["tape"]))
	_bridge = PoseBridge.new()
	_bridge.name = "PoseBridge"
	skeleton.add_child(_bridge)
	physics = SoldierPhysics.new()
	physics.name = "SoldierPhysics"
	add_child(physics)
	if data["pack"]:
		var sway := PackSway.new()
		sway.name = "PackSway"
		skeleton.add_child(sway)


func set_tape(tape: StringName) -> void:
	for mesh: MeshInstance3D in _body:
		mesh.set_instance_shader_parameter(&"tape_color", SoldierCatalog.TAPES[tape])


## Reproduce un clip por su nombre general («run_forward») o propio («rpg_fire»). Devuelve si existe para esta arma.
func play(clip: StringName, blend: float = 0.2, speed: float = 1.0) -> bool:
	var full := SoldierCatalog.resolve(clip, weapon)
	if full == &"":
		return false
	physics.release()
	if _switching:
		_take(weapon)                                                          # se interrumpió el cambio: el arma nueva queda en las manos
	player.clear_queue()
	_bridge.active = false
	player.play(full, blend, speed)
	_on_clip_changed(full)
	player.seek(0.0, true)
	if not _varied and player.get_animation(full).loop_mode != Animation.LOOP_NONE:
		_varied = true                                                         # cada uno arranca en otro punto: la escuadra no parece clonada
		player.seek(randf() * player.current_animation_length, true)
	_show_rounds()
	return true


## Detiene la animación donde está: desde acá manda la física.
func halt() -> void:
	if _switching:
		_take(weapon)
	player.clear_queue()
	player.pause()
	_bridge.active = false
	_events = []
	_slack = []


## También al pasar al clip encolado: cada uno trae sus propios momentos.
func _on_clip_changed(clip: StringName) -> void:
	var info := SoldierCatalog.clip_info(clip)
	_events = info.get("events", [])
	_slack = info.get("belt_slack", [])
	_next_event = 0
	_last_frame = 0.0
	_set_slack(0.0)


## Cambia entre el fusil y el lanzacohetes: cuelga uno en la espalda y saca el otro. Devuelve si lleva dos armas.
## instant: sin animación (para aparecer ya armado o al tirarse al piso, donde el lanzacohetes no se usa).
func switch_weapon(crouched: bool = false, instant: bool = false) -> bool:
	if launcher == &"":
		return false
	return use_weapon(rifle if weapon == launcher else launcher, crouched, instant)


func use_weapon(wanted: StringName, crouched: bool = false, instant: bool = false) -> bool:
	if not _guns.has(wanted):
		return false
	if wanted == weapon:
		return true
	var stance := "_crouch" if crouched else ""
	var old := weapon
	if instant:
		weapon = wanted
		_take(wanted)
		return true
	play(StringName("%s_stow%s" % [LAUNCHER_TAGS.get(old, old), stance]))
	weapon = wanted
	_switching = true
	then(StringName("%s_draw%s" % [LAUNCHER_TAGS.get(wanted, wanted), stance]))
	if LAUNCHER_TAGS.has(wanted):
		then(StringName("%s_hold%s" % [LAUNCHER_TAGS[wanted], stance]))
	else:
		then(&"idle_crouching" if crouched else &"idle")
	return true


func is_switching() -> bool:
	return _switching


## Deja `gun` en las manos y la otra en la espalda.
func _take(gun: StringName) -> void:
	for other: StringName in _guns:
		_hang(other, other != gun)
	_gun = _guns[gun]
	_switching = false
	weapon_changed.emit(gun)


## En la espalda, la misma malla cuelga del hueso de la mochila; en las manos vuelve a su piel original.
func _hang(gun: StringName, on_back: bool) -> void:
	var levels := SoldierCatalog.part("weapons/" + String(gun))
	for i: int in levels.size():
		(_guns[gun][i] as MeshInstance3D).skin = SoldierCatalog.sling_skin(gun, skeleton, i) if on_back else levels[i]["skin"]


## Clip que sigue cuando termina el actual (arrancar → caminar, levantarse → quieto).
func then(clip: StringName) -> void:
	var full := SoldierCatalog.resolve(clip, weapon)
	if full != &"":
		player.queue(full)


func idle_clip() -> StringName:
	return StringName("%s_hold" % LAUNCHER_TAGS[weapon]) if LAUNCHER_TAGS.has(weapon) else &"idle"


func is_face_up() -> bool:
	var chest := skeleton.find_bone("chest")
	var turn := skeleton.global_basis * skeleton.get_bone_global_pose(chest).basis * skeleton.get_bone_global_rest(chest).basis.inverse()
	return (turn * Vector3.BACK).y > 0.0


## Se levanta desde como haya quedado el cuerpo, boca arriba o boca abajo. Saltea la parte del clip en la que está tendido
## y enlaza la pose real con el momento en que empieza a pararse. Gira y corre el nodo para que el cuerpo no se mueva del lugar.
func get_up(speed: float = 1.25, blend: float = 0.7) -> void:
	physics.freeze_ragdoll_after_settle(true)
	if skeleton.get_bone_global_pose(skeleton.find_bone("pelvis")).origin.y > 0.55:
		return                                                               # ya está de pie
	var clip: StringName = &"stand_up" if is_face_up() else &"standing_up"
	var poses: Array[Transform3D] = []
	for bone: int in skeleton.get_bone_count():
		poses.append(skeleton.get_bone_pose(bone))
	var pelvis := skeleton.find_bone("pelvis")
	var old_root := skeleton.global_transform
	var old_hip := old_root * skeleton.get_bone_global_pose(pelvis).origin
	var old_line := _body_line()
	play(clip, 0.0, speed)
	player.seek(float(SoldierCatalog.clip_info(SoldierCatalog.resolve(clip, weapon)).get("rise", 0)) / 30.0, true)
	global_rotate(Vector3.UP, _body_line().signed_angle_to(old_line, Vector3.UP))
	var shift := old_hip - skeleton.global_transform * skeleton.get_bone_global_pose(pelvis).origin
	global_position += Vector3(shift.x, _ground_under(old_hip) - global_position.y, shift.z)
	var parent := skeleton.get_bone_parent(pelvis)
	var base := skeleton.get_bone_global_pose(parent) if parent >= 0 else Transform3D.IDENTITY
	poses[pelvis] = base.affine_inverse() * skeleton.global_transform.affine_inverse() * old_root * base * poses[pelvis]
	_bridge.start(poses, blend)
	then(idle_clip())


## Altura del piso debajo de un punto; si no hay, la del soldado.
func _ground_under(point: Vector3) -> float:
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.3, point + Vector3.DOWN * 1.5, PhysicalSkeleton.WORLD)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return (hit["position"] as Vector3).y if hit.has("position") else global_position.y


## Dirección horizontal de la cadera a la cabeza, en el mundo.
func _body_line() -> Vector3:
	var line := skeleton.global_basis * (skeleton.get_bone_global_pose(skeleton.find_bone("head")).origin - skeleton.get_bone_global_pose(skeleton.find_bone("pelvis")).origin)
	line.y = 0.0
	return line.normalized() if line.length() > 0.05 else global_basis.z


func _process(delta: float) -> void:
	_pending += delta
	if (Engine.get_process_frames() + _phase) % _animation_step() == 0:
		if player.is_playing():                                                  # terminado el clip, avanzar rearma la lista entera de animaciones en cada cuadro (5 ms por soldado)
			player.advance(_pending)
		_bridge.advance(_pending)
		_pending = 0.0
	if _events.is_empty() and _slack.is_empty():
		return
	var frame := player.current_animation_position * 30.0 if player.is_playing() else INF
	if frame < _last_frame:
		_next_event = 0
	_last_frame = frame
	while _next_event < _events.size() and float(_events[_next_event]["frame"]) <= frame:
		var event := StringName(_events[_next_event]["event"])
		_next_event += 1
		_on_event(event)
		clip_event.emit(event)
	if not _slack.is_empty():
		_set_slack(_along(_slack, minf(frame, 1e6)))


func _animation_step() -> int:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return 1
	var distance := camera.global_position.distance_to(global_position)
	for rate: Vector2 in ANIMATION_RATES:
		if distance < rate.x:
			return int(rate.y)
	return 1


func _on_event(event: StringName) -> void:
	match event:
		&"stowed":
			_hang(rifle if weapon == launcher else launcher, true)
		&"drawn":
			_take(weapon)
		&"round_out":
			loaded = false
		&"round_in_hand":
			spare_rounds = maxi(0, spare_rounds - 1)
			loaded = true
	if event == &"round_out" or event == &"round_in_hand":
		_show_rounds()


## Oculta los proyectiles gastados: el del tubo tras disparar y los de la espalda al sacarlos.
func _show_rounds() -> void:
	for mesh: MeshInstance3D in _body:
		mesh.set_instance_shader_parameter(&"hidden_rounds", Vector2(1.0 if spare_rounds < 2 else 0.0, 1.0 if spare_rounds < 1 else 0.0))
	for mesh: MeshInstance3D in _guns.get(launcher, _gun):
		mesh.set_instance_shader_parameter(&"hidden_rounds", Vector2(0.0 if loaded else 1.0, 0.0))


func _set_slack(value: float) -> void:
	if is_equal_approx(value, _slack_value):
		return
	_slack_value = value
	for mesh: MeshInstance3D in _gun:
		if mesh.get_blend_shape_count() > 0:
			mesh.set_blend_shape_value(0, value)


static func _along(keys: Array, frame: float) -> float:
	var value: float = keys[0][1]
	for i: int in range(1, keys.size()):
		if frame > float(keys[i - 1][0]):
			value = lerpf(keys[i - 1][1], keys[i][1], smoothstep(float(keys[i - 1][0]), float(keys[i][0]), frame))
	return value


func _add_part(path: String, material: Material) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var levels := SoldierCatalog.part(path)
	for i: int in levels.size():
		var mesh := MeshInstance3D.new()
		mesh.name = "%s_%d" % [path.get_file(), i]
		mesh.mesh = levels[i]["mesh"]
		mesh.skin = levels[i]["skin"]
		skeleton.add_child(mesh)
		mesh.skeleton = NodePath("..")
		mesh.set_surface_override_material(0, material)
		if mesh.mesh.get_surface_count() > 1:
			mesh.set_surface_override_material(1, SoldierCatalog.glass())
		mesh.visibility_range_begin = LOD_ENDS[i - 1] if i > 0 else 0.0
		mesh.visibility_range_end = LOD_ENDS[i]
		out.append(mesh)
	return out
