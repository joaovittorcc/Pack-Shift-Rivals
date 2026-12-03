class_name CarMeshFactory
extends RefCounted

## Fábrica compartilhada de miniaturas 3D estilizadas com silhuetas distintas por BodyStyle e Raridade.
## Usada em corridas, estante da casa, pedestais de rivais e pré-visualização 3D no Scanner/Pacote.


const STYLE_GLB_PATHS: Dictionary = {
	CarData.BodyStyle.COMPACT: "res://assets/models/cars/car_style_compact.glb",
	CarData.BodyStyle.SPORT_COUPE: "res://assets/models/cars/car_style_sport_coupe.glb",
	CarData.BodyStyle.RALLY_HATCH: "res://assets/models/cars/car_style_rally_hatch.glb",
	CarData.BodyStyle.SUPERCAR: "res://assets/models/cars/car_style_supercar.glb",
	CarData.BodyStyle.HYPERCAR: "res://assets/models/cars/car_style_hypercar.glb",
}

const PLUS_PEARL_SHADER_PATH: String = "res://assets/shaders/cars/car_plus_pearl.gdshader"
static var _plus_pearl_shader: Shader = null


static func build_car_visual(car: CarData, include_race_vfx: bool = false, is_player_highlight: bool = false) -> Dictionary:
	var root := Node3D.new()
	root.name = "CarVisual_%s" % (car.id if car != null else "default")

	var body_color: Color = car.body_color if car != null else Color(0.3, 0.7, 1.0, 1.0)
	var trim_color: Color = car.trim_color if car != null else Color.WHITE
	var style: CarData.BodyStyle = car.body_style if car != null else CarData.BodyStyle.SPORT_COUPE
	var rarity: String = car.rarity.to_lower() if car != null else "comum"
	var is_plus: bool = car != null and car.is_plus

	var body_mat: Material = _build_body_material(body_color, trim_color, rarity, is_plus)
	var trim_mat: StandardMaterial3D = _build_trim_material(trim_color, rarity, is_plus)

	# Prioridade 1: carrega o modelo 3D .glb criado no Blender 5.3 (ou modelo customizado)
	var glb_path: String = ""
	if car != null and not car.custom_model_path.is_empty():
		glb_path = car.custom_model_path
	else:
		glb_path = str(STYLE_GLB_PATHS.get(style, ""))

	var loaded_glb: bool = false
	if not glb_path.is_empty() and ResourceLoader.exists(glb_path):
		var packed := load(glb_path) as PackedScene
		if packed != null:
			var inst: Node3D = packed.instantiate() as Node3D
			if inst != null:
				# Blender -Y exporta para +Z na Godot; gira 180° para alinhar frente em -Z (padrão PathFollow3D).
				inst.rotation.y = PI
				_apply_paint_overrides_recursive(inst, body_mat, trim_mat)
				root.add_child(inst)
				loaded_glb = true

	if not loaded_glb:
		_build_procedural_fallback(root, style, body_mat, trim_mat)

	# Indicador discreto do jogador na pista (útil principalmente no campeonato com 8 carros!)
	if is_player_highlight:
		var marker := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.35
		cone.bottom_radius = 0.0
		cone.height = 0.55
		marker.mesh = cone
		marker.position = Vector3(0.0, 2.05, 0.0)
		var m_mat := StandardMaterial3D.new()
		m_mat.albedo_color = Color(0.25, 0.95, 1.0, 1.0)
		m_mat.emission_enabled = true
		m_mat.emission = Color(0.25, 0.95, 1.0, 1.0)
		m_mat.emission_energy_multiplier = 2.0
		marker.material_override = m_mat
		root.add_child(marker)

	var vfx: Dictionary = {}
	if include_race_vfx:
		vfx = _attach_race_vfx(root)

	return {"root": root, "vfx": vfx}


static func _build_body_material(body_color: Color, trim_color: Color, rarity: String, is_plus: bool) -> Material:
	if is_plus:
		if _plus_pearl_shader == null and ResourceLoader.exists(PLUS_PEARL_SHADER_PATH):
			_plus_pearl_shader = load(PLUS_PEARL_SHADER_PATH) as Shader
		if _plus_pearl_shader != null and DisplayServer.get_name() != "headless":
			var pearl := ShaderMaterial.new()
			pearl.shader = _plus_pearl_shader
			pearl.set_shader_parameter("base_color", body_color)
			pearl.set_shader_parameter("pearl_color", trim_color.lerp(Color(1.0, 0.94, 0.78, 1.0), 0.22))
			pearl.set_shader_parameter("metallic_amount", 0.78)
			pearl.set_shader_parameter("base_roughness", 0.16)
			pearl.set_shader_parameter("pearl_strength", 0.60)
			return pearl
		# Fallback StandardMaterial3D para headless ou sem shader: metálico com verniz clearcoat
		var plus_std := StandardMaterial3D.new()
		plus_std.albedo_color = body_color
		plus_std.metallic = 0.78
		plus_std.roughness = 0.16
		plus_std.clearcoat_enabled = true
		plus_std.clearcoat = 1.0
		plus_std.clearcoat_roughness = 0.08
		plus_std.emission_enabled = true
		plus_std.emission = trim_color * 0.14
		return plus_std

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = body_color
	body_mat.roughness = 0.2 if rarity in ["epico", "lendario"] else 0.32
	body_mat.metallic = 0.58 if rarity == "lendario" else (0.4 if rarity == "epico" else 0.22)
	if rarity == "lendario":
		body_mat.emission_enabled = true
		body_mat.emission = trim_color * 0.16
	return body_mat


static func _build_trim_material(trim_color: Color, rarity: String, is_plus: bool) -> StandardMaterial3D:
	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = trim_color
	if is_plus:
		trim_mat.metallic = 0.84
		trim_mat.roughness = 0.14
		trim_mat.clearcoat_enabled = true
		trim_mat.clearcoat = 0.9
		trim_mat.clearcoat_roughness = 0.08
		trim_mat.emission_enabled = true
		trim_mat.emission = trim_color * 0.42
		return trim_mat
	trim_mat.roughness = 0.28
	if rarity in ["raro", "epico", "lendario"]:
		trim_mat.emission_enabled = true
		trim_mat.emission = trim_color * (0.45 if rarity == "lendario" else 0.22)
	return trim_mat


static func _apply_paint_overrides_recursive(node: Node, body_mat: Material, trim_mat: Material) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		var mesh: Mesh = mi.mesh
		if mesh != null:
			for s_idx: int in range(mesh.get_surface_count()):
				var surf_mat: Material = mesh.surface_get_material(s_idx)
				if surf_mat != null:
					var mname: String = surf_mat.resource_name.to_lower()
					if mname.begins_with("paint"):
						mi.set_surface_override_material(s_idx, body_mat)
					elif mname.begins_with("trim"):
						mi.set_surface_override_material(s_idx, trim_mat)
	for child: Node in node.get_children():
		_apply_paint_overrides_recursive(child, body_mat, trim_mat)


static func _build_procedural_fallback(root: Node3D, style: CarData.BodyStyle, body_mat: Material, trim_mat: Material) -> void:
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.1, 0.14, 0.22, 1.0)
	glass_mat.roughness = 0.12
	glass_mat.metallic = 0.4

	match style:
		CarData.BodyStyle.COMPACT:
			_add_box(root, Vector3(0.0, 0.44, 0.0), Vector3(1.25, 0.55, 2.25), body_mat)
			_add_box(root, Vector3(0.0, 0.88, 0.1), Vector3(1.05, 0.48, 1.25), glass_mat)
			_add_box(root, Vector3(0.0, 1.12, 0.1), Vector3(1.0, 0.08, 1.15), trim_mat)
		CarData.BodyStyle.RALLY_HATCH:
			_add_box(root, Vector3(0.0, 0.48, 0.0), Vector3(1.42, 0.58, 2.55), body_mat)
			_add_box(root, Vector3(0.0, 0.92, 0.18), Vector3(1.18, 0.46, 1.38), glass_mat)
			_add_box(root, Vector3(0.0, 1.18, 0.78), Vector3(1.24, 0.12, 0.28), trim_mat)
			_add_box(root, Vector3(0.0, 0.52, 0.0), Vector3(1.46, 0.14, 1.6), trim_mat)
		CarData.BodyStyle.SUPERCAR:
			_add_box(root, Vector3(0.0, 0.38, 0.0), Vector3(1.52, 0.46, 2.95), body_mat)
			_add_box(root, Vector3(0.0, 0.72, -0.05), Vector3(1.12, 0.36, 1.32), glass_mat)
			_add_box(root, Vector3(0.0, 0.96, 1.24), Vector3(1.48, 0.09, 0.34), trim_mat)
		CarData.BodyStyle.HYPERCAR:
			_add_box(root, Vector3(0.0, 0.35, 0.0), Vector3(1.6, 0.4, 3.12), body_mat)
			_add_box(root, Vector3(0.0, 0.66, -0.1), Vector3(1.06, 0.32, 1.48), glass_mat)
			_add_box(root, Vector3(0.0, 0.9, 1.34), Vector3(1.62, 0.08, 0.36), trim_mat)
		_:
			_add_box(root, Vector3(0.0, 0.42, 0.0), Vector3(1.38, 0.52, 2.75), body_mat)
			_add_box(root, Vector3(0.0, 0.84, 0.12), Vector3(1.1, 0.4, 1.35), glass_mat)

	var wheel_mat := StandardMaterial3D.new()
	wheel_mat.albedo_color = Color(0.08, 0.08, 0.1, 1.0)
	for wpos: Vector3 in [
		Vector3(-0.72, 0.24, -0.82),
		Vector3(0.72, 0.24, -0.82),
		Vector3(-0.72, 0.24, 0.82),
		Vector3(0.72, 0.24, 0.82),
	]:
		var wheel := MeshInstance3D.new()
		var wmesh := CylinderMesh.new()
		wmesh.top_radius = 0.24
		wmesh.bottom_radius = 0.24
		wmesh.height = 0.22
		wheel.mesh = wmesh
		wheel.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		wheel.position = wpos
		wheel.material_override = wheel_mat
		root.add_child(wheel)


static func create_preview_viewport(car: CarData, viewport_size: Vector2i = Vector2i(220, 150)) -> SubViewportContainer:
	var container := SubViewportContainer.new()
	container.custom_minimum_size = Vector2(viewport_size.x, viewport_size.y)
	container.size = Vector2(viewport_size.x, viewport_size.y)
	container.stretch = true

	var vp := SubViewport.new()
	vp.size = viewport_size
	vp.own_world_3d = true
	vp.world_3d = World3D.new()
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = false
	container.add_child(vp)

	var world_root := Node3D.new()
	vp.add_child(world_root)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.055, 0.06, 0.085, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.84, 0.88, 0.96, 1.0)
	env.ambient_light_energy = 0.95
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new()
	we.environment = env
	world_root.add_child(we)

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-40.0, 38.0, 0.0)
	key_light.light_color = Color(1.0, 0.96, 0.90, 1.0)
	key_light.light_energy = 1.65
	world_root.add_child(key_light)

	var fill_light := DirectionalLight3D.new()
	fill_light.rotation_degrees = Vector3(-22.0, -135.0, 0.0)
	var is_plus: bool = car != null and car.is_plus
	fill_light.light_color = Color(1.0, 0.90, 0.72, 1.0) if is_plus else Color(0.75, 0.86, 1.0, 1.0)
	fill_light.light_energy = 1.05 if is_plus else 0.72
	world_root.add_child(fill_light)

	var platform := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 2.05
	disc.bottom_radius = 2.22
	disc.height = 0.16
	platform.mesh = disc
	platform.position = Vector3(0.0, -0.08, 0.0)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.11, 0.12, 0.16, 1.0)
	pmat.metallic = 0.22
	pmat.roughness = 0.74
	pmat.emission_enabled = true
	pmat.emission = (car.trim_color * 0.32 if is_plus else ContentCatalog.get_rarity_color(car.rarity if car != null else "comum") * 0.24)
	platform.material_override = pmat
	world_root.add_child(platform)

	var turntable := Node3D.new()
	turntable.name = "Turntable"
	turntable.rotation.y = deg_to_rad(28.0)
	world_root.add_child(turntable)
	var car_visual: Node3D = build_car_visual(car, false, false)["root"]
	turntable.add_child(car_visual)

	var cam := Camera3D.new()
	cam.fov = 36.0
	var cam_pos := Vector3(3.35, 2.05, 3.85)
	var target := Vector3(0.0, 0.42, 0.0)
	# Transform explícito (Basis.looking_at) funciona ANTES de entrar na SceneTree!
	cam.transform = Transform3D(Basis.looking_at((target - cam_pos).normalized(), Vector3.UP), cam_pos)
	cam.current = true
	world_root.add_child(cam)

	container.set_meta("turntable", turntable)
	return container


static func _attach_race_vfx(root: Node3D) -> Dictionary:
	var vfx_turbo := MeshInstance3D.new()
	var flame_mesh := BoxMesh.new()
	flame_mesh.size = Vector3(0.95, 0.35, 2.2)
	vfx_turbo.mesh = flame_mesh
	vfx_turbo.position = Vector3(0.0, 0.45, 2.35)
	var turbo_mat := StandardMaterial3D.new()
	turbo_mat.albedo_color = Color(1.0, 0.6, 0.1, 0.95)
	turbo_mat.emission_enabled = true
	turbo_mat.emission = Color(1.0, 0.55, 0.05, 1.0)
	turbo_mat.emission_energy_multiplier = 3.0
	vfx_turbo.material_override = turbo_mat
	vfx_turbo.visible = false
	root.add_child(vfx_turbo)

	var vfx_missile := MeshInstance3D.new()
	var missile_mesh := SphereMesh.new()
	missile_mesh.radius = 0.9
	missile_mesh.height = 1.8
	vfx_missile.mesh = missile_mesh
	vfx_missile.position = Vector3(0.0, 1.55, 0.0)
	var missile_mat := StandardMaterial3D.new()
	missile_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	missile_mat.albedo_color = Color(1.0, 0.18, 0.15, 0.65)
	missile_mat.emission_enabled = true
	missile_mat.emission = Color(1.0, 0.2, 0.15, 1.0)
	missile_mat.emission_energy_multiplier = 2.6
	vfx_missile.material_override = missile_mat
	vfx_missile.visible = false
	root.add_child(vfx_missile)

	var vfx_freeze := MeshInstance3D.new()
	var ice_mesh := BoxMesh.new()
	ice_mesh.size = Vector3(1.95, 1.35, 3.4)
	vfx_freeze.mesh = ice_mesh
	vfx_freeze.position = Vector3(0.0, 0.68, 0.0)
	var ice_mat := StandardMaterial3D.new()
	ice_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ice_mat.albedo_color = Color(0.35, 0.9, 1.0, 0.5)
	ice_mat.emission_enabled = true
	ice_mat.emission = Color(0.25, 0.82, 1.0, 1.0)
	ice_mat.emission_energy_multiplier = 1.8
	vfx_freeze.material_override = ice_mat
	vfx_freeze.visible = false
	root.add_child(vfx_freeze)

	var vfx_shield := MeshInstance3D.new()
	var shield_mesh := SphereMesh.new()
	shield_mesh.radius = 1.95
	shield_mesh.height = 2.1
	vfx_shield.mesh = shield_mesh
	vfx_shield.position = Vector3(0.0, 0.72, 0.0)
	var shield_mat := StandardMaterial3D.new()
	shield_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shield_mat.albedo_color = Color(0.28, 0.94, 0.56, 0.34)
	shield_mat.emission_enabled = true
	shield_mat.emission = Color(0.25, 0.9, 0.55, 1.0)
	shield_mat.emission_energy_multiplier = 1.7
	vfx_shield.material_override = shield_mat
	vfx_shield.visible = false
	root.add_child(vfx_shield)

	var vfx_recovery := MeshInstance3D.new()
	var rec_mesh := CylinderMesh.new()
	rec_mesh.top_radius = 1.65
	rec_mesh.bottom_radius = 1.65
	rec_mesh.height = 0.25
	vfx_recovery.mesh = rec_mesh
	vfx_recovery.position = Vector3(0.0, 0.35, 0.0)
	var rec_mat := StandardMaterial3D.new()
	rec_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rec_mat.albedo_color = Color(0.86, 0.52, 1.0, 0.65)
	rec_mat.emission_enabled = true
	rec_mat.emission = Color(0.86, 0.52, 1.0, 1.0)
	rec_mat.emission_energy_multiplier = 2.4
	vfx_recovery.material_override = rec_mat
	vfx_recovery.visible = false
	root.add_child(vfx_recovery)

	# Mira de alvo selecionado (para campeonatos com 8 carros!)
	var vfx_target := MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 1.45
	ring_mesh.outer_radius = 1.85
	vfx_target.mesh = ring_mesh
	vfx_target.position = Vector3(0.0, 0.22, 0.0)
	var target_mat := StandardMaterial3D.new()
	target_mat.albedo_color = Color(1.0, 0.25, 0.22, 0.92)
	target_mat.emission_enabled = true
	target_mat.emission = Color(1.0, 0.22, 0.18, 1.0)
	target_mat.emission_energy_multiplier = 2.8
	vfx_target.material_override = target_mat
	vfx_target.visible = false
	root.add_child(vfx_target)

	return {
		"turbo": vfx_turbo,
		"missile": vfx_missile,
		"freeze": vfx_freeze,
		"shield": vfx_shield,
		"recovery": vfx_recovery,
		"target": vfx_target,
	}


static func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
