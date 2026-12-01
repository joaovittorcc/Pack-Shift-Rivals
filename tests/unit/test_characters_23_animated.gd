extends SceneTree

## Suíte headless de validação dos 23 personagens 3D animados + Sandbox + Sky Staging.

const REQUIRED_ANIMS: Array[String] = [
	"Idle",
	"Idle_Talking",
	"Walk",
	"Walk_Formal",
	"Jog_Fwd",
	"Sitting_Idle",
	"Sitting_Talking",
	"Interact",
	"Dance",
]


func _init() -> void:
	var failures: int = 0
	var checks: int = 0

	var entries: Array[Dictionary] = CharacterRosterCatalog.get_all()
	if entries.size() != 23:
		push_error("Expected 23 characters in catalog, got %d" % entries.size())
		failures += 1
	checks += 1

	var lib: AnimationLibrary = load(CharacterUalAnimator.UAL_LIBRARY_PATH) as AnimationLibrary
	if lib == null:
		push_error("Failed to load UAL AnimationLibrary")
		failures += 1
	else:
		for req: String in REQUIRED_ANIMS:
			checks += 1
			if not lib.has_animation(req):
				push_error("Missing required UAL animation: " + req)
				failures += 1

	for info: Dictionary in entries:
		var cid: String = String(info["id"])
		var path: String = String(info["scene_path"])
		checks += 1
		if not ResourceLoader.exists(path):
			push_error("Missing character scene: " + path)
			failures += 1
			continue
		var ps: PackedScene = load(path) as PackedScene
		if ps == null:
			push_error("Failed to load PackedScene: " + path)
			failures += 1
			continue
		var inst: Node = ps.instantiate()
		if inst == null or not (inst is CharacterUalAnimator):
			push_error("Root is not CharacterUalAnimator: " + cid)
			failures += 1
			if inst != null:
				inst.free()
			continue

		var sk: Skeleton3D = inst.find_child("GeneralSkeleton", true, false) as Skeleton3D
		checks += 1
		if sk == null or sk.get_bone_count() < 22:
			push_error("Invalid GeneralSkeleton on %s (bones=%d)" % [cid, sk.get_bone_count() if sk != null else -1])
			failures += 1

		var anim_ctrl: CharacterUalAnimator = inst as CharacterUalAnimator
		checks += 1
		if not anim_ctrl.play_anim("Idle", false, 0.0):
			push_error("Failed to play Idle on " + cid)
			failures += 1
		checks += 1
		if not anim_ctrl.play_anim("Idle_Talking", false, 0.0):
			push_error("Failed to play Idle_Talking on " + cid)
			failures += 1

		inst.free()

	# Validate dedicated Sandbox scene loads cleanly
	checks += 1
	var sandbox_ps: PackedScene = load("res://scenes/sandbox/characters_sandbox.tscn") as PackedScene
	if sandbox_ps == null:
		push_error("Failed to load characters_sandbox.tscn")
		failures += 1
	else:
		var sb: Node = sandbox_ps.instantiate()
		if sb == null:
			push_error("Failed to instantiate characters_sandbox.tscn")
			failures += 1
		else:
			sb.free()

	print("test_characters_23_animated: checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
