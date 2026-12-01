extends SceneTree

func _init() -> void:
	var ps: PackedScene = load("res://assets/animations/ual/UAL1_Standard.glb")
	if ps == null:
		push_error("Failed to load UAL1_Standard.glb")
		quit(1)
		return
	var inst: Node = ps.instantiate()
	var ap: AnimationPlayer = _find_anim_player(inst)
	if ap == null:
		push_error("No AnimationPlayer found in UAL1_Standard.glb")
		inst.free()
		quit(1)
		return

	var lib := AnimationLibrary.new()
	var names: PackedStringArray = ap.get_animation_list()
	print("UAL animations found: ", names.size(), " sample=", names.slice(0, min(10, names.size())))
	var sample_printed: bool = false
	var loop_names: Array[String] = [
		"Idle", "Idle_Talking", "Idle_Torch", "Walk", "Walk_Formal", "Jog_Fwd", "Sprint",
		"Sitting_Idle", "Sitting_Talking", "Dance", "Crouch_Idle", "Crouch_Fwd", "Driving",
		"Push", "Swim_Idle", "Swim_Fwd", "Jump", "Pistol_Idle", "Spell_Simple_Idle", "Sword_Idle",
		"Fixing_Kneeling",
	]
	for raw_name: String in names:
		var src: Animation = ap.get_animation(raw_name)
		if src == null:
			continue
		var clean_name: String = raw_name.get_slice("/", 1) if "/" in raw_name else raw_name
		var dup: Animation = src.duplicate(true) as Animation
		if clean_name in loop_names or clean_name.to_lower().ends_with("_loop"):
			dup.loop_mode = Animation.LOOP_LINEAR
		if not sample_printed and clean_name == "Idle":
			sample_printed = true
			print("Idle tracks: ", dup.get_track_count(), " length=", dup.length, " loop=", dup.loop_mode)
			for i in range(min(8, dup.get_track_count())):
				print("  track ", i, ": ", dup.track_get_path(i), " type=", dup.track_get_type(i))
		lib.add_animation(clean_name, dup)

	var out_path: String = "res://assets/animations/ual/ual_humanoid_library.res"
	var err: Error = ResourceSaver.save(lib, out_path)
	print("Saved ", out_path, " err=", err, " total_anims=", lib.get_animation_list().size())
	inst.free()
	quit(0 if err == OK else 1)

func _find_anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
	for c in n.get_children():
		var found: AnimationPlayer = _find_anim_player(c)
		if found != null:
			return found
	return null
