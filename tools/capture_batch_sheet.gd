extends Node3D

## Renders a verification lineup of character .tscn files in a chosen UAL animation pose.
## Pass after `--`: --chars=id1,id2,... --anim=Idle_Talking --time=0.6 --out=C:/.../shot.png

var _frame: int = 0
var _out_path: String = ""


func _ready() -> void:
	var char_ids: PackedStringArray = PackedStringArray()
	var anim_name: String = "Idle_Talking"
	var seek_time: float = 0.6

	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--chars="):
			char_ids = arg.substr(8).split(",", false)
		elif arg.begins_with("--anim="):
			anim_name = arg.substr(7)
		elif arg.begins_with("--time="):
			seek_time = float(arg.substr(7))
		elif arg.begins_with("--out="):
			_out_path = arg.substr(6)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.16, 0.19, 0.25)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.88, 0.90, 0.96)
	e.ambient_light_energy = 0.85
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-36.0, 26.0, 0.0)
	sun.light_energy = 1.55
	sun.shadow_enabled = true
	add_child(sun)

	var floor_mi := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(maxf(16.0, float(char_ids.size()) * 2.4), 10.0)
	floor_mi.mesh = pl
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.30, 0.33, 0.38)
	floor_mi.material_override = fm
	add_child(floor_mi)

	var spacing: float = 1.25
	var start_x: float = -0.5 * float(max(0, char_ids.size() - 1)) * spacing
	var ok_count: int = 0

	for i: int in range(char_ids.size()):
		var cid: String = char_ids[i].strip_edges()
		var tscn_path: String = "res://assets/models/npcs/characters/%s.tscn" % cid
		var ps: PackedScene = load(tscn_path) as PackedScene
		if ps == null:
			push_error("Failed to load: " + tscn_path)
			continue
		var inst: Node3D = ps.instantiate() as Node3D
		inst.position = Vector3(start_x + float(i) * spacing, 0.0, 0.0)
		add_child(inst)

		if inst.has_method("seek_pose"):
			var played: bool = inst.call("seek_pose", anim_name, seek_time)
			if played:
				ok_count += 1
			else:
				push_error("Failed to play anim %s on %s" % [anim_name, cid])

		var lbl := Label3D.new()
		lbl.text = cid
		lbl.font_size = 38
		lbl.pixel_size = 0.004
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.position = Vector3(start_x + float(i) * spacing, 2.08, 0.0)
		add_child(lbl)

	print("Batch capture loaded %d/%d characters with anim=%s" % [ok_count, char_ids.size(), anim_name])

	var cam := Camera3D.new()
	var span: float = maxf(4.2, float(char_ids.size()) * spacing * 0.82)
	cam.position = Vector3(0.0, 1.38, span)
	cam.fov = 42.0
	cam.current = true
	add_child(cam)
	cam.look_at(Vector3(0.0, 1.02, 0.0))


func _process(_delta: float) -> void:
	_frame += 1
	if _frame == 6:
		if not _out_path.is_empty():
			var img: Image = get_viewport().get_texture().get_image()
			var err: Error = img.save_png(_out_path)
			print("Saved batch screenshot err=", err, " path=", _out_path)
		get_tree().quit(0)
