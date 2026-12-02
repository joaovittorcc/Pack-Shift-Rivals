class_name CharacterUalAnimator
extends Node3D

## Controlador reutilizável para os personagens riggados.
## Usa as animações embutidas no GLB de cada personagem (retarget próprio feito no Blender por
## tools/retarget_ual_blender.py, que mantém braços e pernas na direção certa para cada corpo).
## Só se o GLB não trouxer animações cai na biblioteca compartilhada ual_humanoid_library.res.

const UAL_LIBRARY_PATH: String = "res://assets/animations/ual/ual_humanoid_library.res"
const LOOPING: PackedStringArray = [
	"Idle", "Idle_Talking", "Walk", "Walk_Formal", "Jog_Fwd", "Sprint", "Sitting_Idle", "Sitting_Talking",
	"Dance", "Driving", "Crouch_Idle", "Push",
]

@export var character_id: String = ""
@export var display_name: String = ""
@export var default_animation: String = "Idle"
@export var randomize_phase: bool = true

var _anim_player: AnimationPlayer = null
var _current_anim: String = ""


func _ready() -> void:
	_ensure_animation_player()
	if not default_animation.is_empty():
		play_anim(default_animation, randomize_phase)


func _ensure_animation_player() -> AnimationPlayer:
	if _anim_player != null and is_instance_valid(_anim_player):
		return _anim_player

	var model_root: Node = get_node_or_null("Model")
	if model_root == null:
		model_root = self

	var existing: AnimationPlayer = model_root.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if existing == null:
		existing = AnimationPlayer.new()
		existing.name = "AnimationPlayer"
		model_root.add_child(existing)

	if existing.get_animation_list().is_empty() and not existing.has_animation_library(""):
		var lib: AnimationLibrary = load(UAL_LIBRARY_PATH) as AnimationLibrary
		if lib != null:
			existing.add_animation_library("", lib)

	for anim_name: String in LOOPING:
		if existing.has_animation(anim_name):
			existing.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
	_anim_player = existing
	return _anim_player


func play_anim(anim_name: String, random_offset: bool = false, blend: float = 0.2) -> bool:
	var ap: AnimationPlayer = _ensure_animation_player()
	if ap == null or not ap.has_animation(anim_name):
		return false
	_current_anim = anim_name
	ap.play(anim_name, blend)
	if random_offset:
		var anim: Animation = ap.get_animation(anim_name)
		if anim != null and anim.length > 0.05:
			var seed_val: int = abs((character_id + name).hash()) % 1000
			var offset: float = (float(seed_val) / 1000.0) * anim.length
			ap.seek(offset, true)
	return true


func seek_pose(anim_name: String, time_sec: float) -> bool:
	var ap: AnimationPlayer = _ensure_animation_player()
	if ap == null or not ap.has_animation(anim_name):
		return false
	_current_anim = anim_name
	ap.play(anim_name, 0.0)
	ap.seek(time_sec, true)
	ap.pause()
	return true


func get_available_animations() -> PackedStringArray:
	var ap: AnimationPlayer = _ensure_animation_player()
	if ap == null:
		return PackedStringArray()
	return ap.get_animation_list()


func get_current_anim() -> String:
	return _current_anim
