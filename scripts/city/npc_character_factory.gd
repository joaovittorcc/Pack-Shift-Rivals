class_name NpcCharacterFactory
extends RefCounted

## Fábrica de NPCs 3D estilizados com suporte automático a modelos customizados (.glb) do criador.
## Se existir assets/models/npcs/<custom_id>.glb (ex.: npc_lucas.glb), carrega e roda a animação Idle;
## caso contrário, usa nosso boneco articulado suave npc_stylized.glb com animação procedural ao vivo.

const DEFAULT_NPC_GLB: String = "res://assets/models/npcs/npc_stylized.glb"
const CUSTOM_NPC_DIR: String = "res://assets/models/npcs/"
const CHARACTER_TSCN_DIR: String = "res://assets/models/npcs/characters/"


static func build_npc(
	custom_id: String,
	shirt_color: Color,
	pants_color: Color,
	accent_color: Color = Color(1.0, 0.84, 0.22, 1.0),
	cap_color: Color = Color(0.14, 0.48, 0.92, 1.0),
	skin_color: Color = Color(0.95, 0.78, 0.65, 1.0)
) -> Dictionary:
	var root := Node3D.new()
	root.name = "Npc_%s" % custom_id

	var char_tscn_path: String = "%s%s.tscn" % [CHARACTER_TSCN_DIR, custom_id]
	var custom_path: String = "%s%s.glb" % [CUSTOM_NPC_DIR, custom_id]
	var chosen_path: String = DEFAULT_NPC_GLB
	var is_custom: bool = false
	if ResourceLoader.exists(char_tscn_path):
		chosen_path = char_tscn_path
		is_custom = true
	elif ResourceLoader.exists(custom_path):
		chosen_path = custom_path
		is_custom = true

	var anim_data: Dictionary = {
		"root": root,
		"is_custom": is_custom,
		"torso": null,
		"head": null,
		"arm_l": null,
		"arm_r": null,
		"phase": float(abs(custom_id.hash()) % 628) * 0.01,
	}

	if ResourceLoader.exists(chosen_path):
		var packed: PackedScene = load(chosen_path) as PackedScene
		if packed != null:
			var inst: Node = packed.instantiate()
			if inst is Node3D:
				var model: Node3D = inst as Node3D
				root.add_child(model)
				if is_custom:
					_start_first_animation(model)
				else:
					_recolor_stylized_npc(model, shirt_color, pants_color, accent_color, cap_color, skin_color)
					anim_data["torso"] = _find_node_by_name(model, "TorsoPivot")
					anim_data["head"] = _find_node_by_name(model, "HeadPivot")
					anim_data["arm_l"] = _find_node_by_name(model, "ArmLPivot")
					anim_data["arm_r"] = _find_node_by_name(model, "ArmRPivot")
				return anim_data
			inst.queue_free()

	return anim_data


static func update_npc_idle(anim_data: Dictionary, time_sec: float, player_pos: Vector3, delta: float) -> void:
	if anim_data.get("is_custom", false):
		return
	var root: Node3D = anim_data.get("root", null) as Node3D
	if root == null or not is_instance_valid(root):
		return
	var phase: float = float(anim_data.get("phase", 0.0))
	var t: float = time_sec + phase

	var torso: Node3D = anim_data.get("torso", null) as Node3D
	if torso != null and is_instance_valid(torso):
		torso.rotation.x = sin(t * 2.0) * 0.035

	var arm_l: Node3D = anim_data.get("arm_l", null) as Node3D
	if arm_l != null and is_instance_valid(arm_l):
		arm_l.rotation.z = 0.08 + sin(t * 1.8) * 0.06
		arm_l.rotation.x = sin(t * 1.4) * 0.07

	var arm_r: Node3D = anim_data.get("arm_r", null) as Node3D
	if arm_r != null and is_instance_valid(arm_r):
		arm_r.rotation.z = -0.08 - sin(t * 1.8) * 0.06
		arm_r.rotation.x = -sin(t * 1.4) * 0.07

	var head: Node3D = anim_data.get("head", null) as Node3D
	if head != null and is_instance_valid(head):
		var target_yaw: float = sin(t * 0.9) * 0.14
		var to_player: Vector3 = player_pos - root.global_position
		to_player.y = 0.0
		if to_player.length() < 9.0 and to_player.length_squared() > 0.04:
			var local_dir: Vector3 = root.global_transform.basis.inverse() * to_player.normalized()
			target_yaw = clampf(atan2(local_dir.x, local_dir.z), -0.65, 0.65)
		head.rotation.y = lerpf(head.rotation.y, target_yaw, minf(delta * 5.0, 1.0))


static func _start_first_animation(node: Node) -> void:
	if node is AnimationPlayer:
		var ap: AnimationPlayer = node as AnimationPlayer
		var names: PackedStringArray = ap.get_animation_list()
		if not names.is_empty():
			var pick: String = names[0]
			for n: String in names:
				if "idle" in n.to_lower():
					pick = n
					break
			ap.play(pick)
		return
	for ch: Node in node.get_children():
		_start_first_animation(ch)


static func _find_node_by_name(node: Node, target_name: String) -> Node3D:
	if node is Node3D and node.name == target_name:
		return node as Node3D
	for ch: Node in node.get_children():
		var found: Node3D = _find_node_by_name(ch, target_name)
		if found != null:
			return found
	return null


static func _recolor_stylized_npc(
	node: Node,
	shirt_col: Color,
	pants_col: Color,
	accent_col: Color,
	cap_col: Color,
	skin_col: Color
) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			for s_i: int in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_active_material(s_i)
				if mat == null:
					continue
				var mname: String = mat.resource_name.to_lower()
				var custom_col: Color = Color(-1.0, 0.0, 0.0)
				if mname == "shirt":
					custom_col = shirt_col
				elif mname == "pants":
					custom_col = pants_col
				elif mname == "accent":
					custom_col = accent_col
				elif mname == "cap":
					custom_col = cap_col
				elif mname == "skin":
					custom_col = skin_col
				if custom_col.r >= 0.0:
					var dup: StandardMaterial3D = mat.duplicate() as StandardMaterial3D
					if dup != null:
						dup.albedo_color = custom_col
						mi.set_surface_override_material(s_i, dup)
	for ch: Node in node.get_children():
		_recolor_stylized_npc(ch, shirt_col, pants_col, accent_col, cap_col, skin_col)
