class_name UpperBodyLayer
extends AnimationTree

## JUG-020 (F2-1): capa de torso. Pone `Spine` y lo que cuelga de él (brazos, fusil, cabeza)
## con un clip sobre las piernas y la cadera que deja el AnimationPlayer. Solo presentación:
## la simulación no la lee.
##
## Árbol no determinista que avanza después del reproductor y escribe solo las pistas del
## torso. Godot normaliza el peso en ese modo: para fundir, la base lleva el mismo clip y
## tiempo que el reproductor y la mezcla va de la base al clip de torso. Un `Blend2` filtrado
## deja pasar las pistas no filtradas desde su primera entrada: la máscara exterior tiene ahí
## un clip vacío, así que las piernas y la cadera no se escriben. Apagada (peso 0) no avanza
## ni escribe nada.

const UPPER_ROOT_BONE: StringName = &"Spine"
const DEFAULT_FADE_SECONDS: float = 0.2
const LIBRARY_NAME: StringName = &"upper_body_layer"
const EMPTY_CLIP: StringName = &"upper_body_layer/empty"
## Clip sin pistas, compartido por todas las capas (inmutable).
static var _library: AnimationLibrary

var _player: AnimationPlayer
var _base: AnimationNodeAnimation
var _upper: AnimationNodeAnimation
var _upper_clip: StringName = &""
var _upper_time: float = 0.0
var _upper_speed: float = 1.0
var _weight: float = 0.0
var _target: float = 0.0
var _fade_seconds: float = DEFAULT_FADE_SECONDS


## Monta la capa junto a `player` (mismo padre y mismo nodo raíz) sobre los huesos de `skeleton`.
func configure(player: AnimationPlayer, skeleton: Skeleton3D) -> void:
	_player = player
	name = "UpperBodyLayer"
	player.get_parent().add_child(self)
	root_node = player.root_node
	anim_player = get_path_to(player)
	deterministic = false
	callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if not player.has_animation_library(LIBRARY_NAME):
		player.add_animation_library(LIBRARY_NAME, _shared_library())
	var blend := AnimationNodeBlendTree.new()
	_base = AnimationNodeAnimation.new()
	_upper = AnimationNodeAnimation.new()
	var empty := AnimationNodeAnimation.new()
	empty.animation = EMPTY_CLIP
	var mask := AnimationNodeBlend2.new()
	mask.filter_enabled = true
	var root := get_node(root_node)
	var skeleton_path := String(root.get_path_to(skeleton))
	for bone in upper_bones(skeleton):
		mask.set_filter_path(NodePath("%s:%s" % [skeleton_path, skeleton.get_bone_name(bone)]), true)
	blend.add_node(&"base", _base)
	blend.add_node(&"base_seek", AnimationNodeTimeSeek.new())
	blend.add_node(&"upper", _upper)
	blend.add_node(&"upper_seek", AnimationNodeTimeSeek.new())
	blend.add_node(&"mix", AnimationNodeBlend2.new())
	blend.add_node(&"empty", empty)
	blend.add_node(&"mask", mask)
	blend.connect_node(&"base_seek", 0, &"base")
	blend.connect_node(&"upper_seek", 0, &"upper")
	blend.connect_node(&"mix", 0, &"base_seek")
	blend.connect_node(&"mix", 1, &"upper_seek")
	blend.connect_node(&"mask", 0, &"empty")
	blend.connect_node(&"mask", 1, &"mix")
	blend.connect_node(&"output", 0, &"mask")
	tree_root = blend
	set(&"parameters/mask/blend_amount", 1.0)
	active = false


static func _shared_library() -> AnimationLibrary:
	if _library == null:
		var empty := Animation.new()
		empty.length = 1.0
		_library = AnimationLibrary.new()
		_library.add_animation(&"empty", empty)
	return _library


## `Spine` y todos sus descendientes.
static func upper_bones(skeleton: Skeleton3D) -> PackedInt32Array:
	var root := skeleton.find_bone(UPPER_ROOT_BONE)
	var bones := PackedInt32Array()
	for bone in skeleton.get_bone_count():
		var current := bone
		while current >= 0 and current != root:
			current = skeleton.get_bone_parent(current)
		if current == root and root >= 0:
			bones.append(bone)
	return bones


## Enciende la capa con `clip` desde `time` s, fundiendo en `fade` s (0: de golpe).
func show_upper(clip: StringName, time: float = 0.0, fade: float = DEFAULT_FADE_SECONDS, speed: float = 1.0) -> void:
	if clip != _upper_clip:
		_upper_clip = clip
		_upper.animation = clip
		_upper_time = time
	_upper_speed = speed
	_target = 1.0
	_fade_seconds = fade
	if fade <= 0.0:
		_weight = 1.0


## Lleva el clip de torso a `time` s (JUG-032: la recarga sigue al reloj de la simulación).
func seek_upper(time: float) -> void:
	_upper_time = time


func hide_upper(fade: float = DEFAULT_FADE_SECONDS) -> void:
	_target = 0.0
	_fade_seconds = fade
	if fade <= 0.0:
		_weight = 0.0


## La capa pesa algo (se ve o se está fundiendo).
func is_shown() -> bool:
	return _weight > 0.0 or _target > 0.0


func weight() -> float:
	return _weight


func upper_clip() -> StringName:
	return _upper_clip


func upper_time() -> float:
	return _upper_time


## Después de que el reproductor avance `delta` s: funde el peso, avanza el clip de torso y
## aplica la capa sobre la pose que dejó el reproductor.
func apply(delta: float) -> void:
	if _fade_seconds > 0.0:
		_weight = move_toward(_weight, _target, delta / _fade_seconds)
	else:
		_weight = _target
	if _weight <= 0.0 or _upper_clip.is_empty():
		active = false
		return
	var base_clip := _player.assigned_animation
	if base_clip.is_empty():
		active = false
		return
	active = true
	_upper_time = _looped_time(_upper_clip, _upper_time + delta * _upper_speed)
	if _base.animation != StringName(base_clip):
		_base.animation = base_clip
	set(&"parameters/base_seek/seek_request", _player.current_animation_position)
	set(&"parameters/upper_seek/seek_request", _upper_time)
	set(&"parameters/mix/blend_amount", _weight)
	advance(0.0)


func _looped_time(clip: StringName, time: float) -> float:
	var animation := _player.get_animation(clip)
	if animation == null or animation.length <= 0.0:
		return time
	if animation.loop_mode == Animation.LOOP_NONE:
		return minf(time, animation.length)
	return fposmod(time, animation.length)
