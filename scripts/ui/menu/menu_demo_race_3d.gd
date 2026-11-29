class_name MenuDemoRace3D
extends Node3D

## Cena 3D da pista de miniaturas sobre a mesa do Rivals Café (Menu Principal).
## Renderiza em tempo real dentro de um SubViewport transparente com câmera fixa calibrada
## por projeção inversa exata (ray -> plano Y=0) para casar sub-pixel com a pista da arte limpa.
##
## Invariantes rigorosos:
## - Instancia EXATAMENTE dois carros 3D uma única vez (RED = supercar, BLUE = sport_coupe).
## - Nenhum spawn adicional ao longo de ciclos ou voltas.
## - Rodas giram proporcionalmente à velocidade e rodas dianteiras esterçam pela curvatura local.
## - Gelo 3D fica preso ao chassis do carro BLUE (nunca no asfalto); nitro 3D sai para trás do RED.

const ART_SIZE := Vector2(1672.0, 941.0)
const SUPERCAR_GLB := "res://assets/models/cars/car_style_supercar.glb"
const SPORT_COUPE_GLB := "res://assets/models/cars/car_style_sport_coupe.glb"

# Waypoints exatos da faixa tracejada branca medidos em menu_backdrop_clean.png (sentido anti-horário contínuo)
const TRACK_PIXELS: Array[Vector2] = [
	Vector2(1020.0, 560.0), # 0: Boca do túnel de pedra (saída)
	Vector2(988.0, 594.0),  # 1: Curva esquerda entrada
	Vector2(998.0, 632.0),  # 2: Curva esquerda ápice
	Vector2(1062.0, 662.0), # 3: Entrada reta frontal larga
	Vector2(1165.0, 680.0), # 4: Reta frontal esquerda
	Vector2(1295.0, 686.0), # 5: Reta frontal centro (zona principal de ultrapassagem)
	Vector2(1428.0, 678.0), # 6: Reta frontal direita
	Vector2(1526.0, 656.0), # 7: Entrada curva direita
	Vector2(1574.0, 622.0), # 8: Ápice curva direita externa
	Vector2(1545.0, 592.0), # 9: Saída curva direita
	Vector2(1470.0, 576.0), # 10: Passagem atrás do pinheiro de primeiro plano
	Vector2(1358.0, 578.0), # 11: Passagem sob o pórtico quadriculado de largada/chegada
	Vector2(1266.0, 608.0), # 12: Reta interna direita
	Vector2(1168.0, 610.0), # 13: Reta interna centro
	Vector2(1102.0, 592.0), # 14: Curva interna esquerda
	Vector2(1092.0, 562.0), # 15: Entrada atrás do pilar direito do túnel (ocluso)
	Vector2(1054.0, 536.0), # 16: Curva interna da montanha do túnel (ocluso)
	Vector2(1024.0, 542.0), # 17: Alinhamento dentro da boca escura do túnel
]

@export var car_scale: float = 0.205
@export var race_base_speed: float = 2.55
@export var lane_half_width: float = 0.20

var director: MenuRaceDirector
var camera: Camera3D
var track_path: Path3D
var track_curve: Curve3D
var track_length: float = 18.0
var static_mode: bool = false

var _racers_container: Node3D
var _car_rig_red: Dictionary = {}
var _car_rig_blue: Dictionary = {}
var _ice_bolt_node: Node3D
var _thaw_burst_particles: CPUParticles3D
var _prev_thaw_active: bool = false
var _initialized: bool = false


func _ready() -> void:
	_setup_environment_and_lights()
	_setup_camera()
	# Constrói pista e carros após um frame (ou imediatamente usando projection explícita do SubViewport)
	_build_calibrated_track_and_cars()


func _setup_environment_and_lights() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# Luz ambiente quente aconchegante do Rivals Café
	env.ambient_light_color = Color(1.0, 0.91, 0.78, 1.0)
	env.ambient_light_energy = 1.05
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.12

	var we := WorldEnvironment.new()
	we.name = "CafeLightingEnv"
	we.environment = env
	add_child(we)

	# Sol quente vindo das grandes janelas à esquerda-fundo (igual à arte aprovada)
	var sun := DirectionalLight3D.new()
	sun.name = "CafeWindowSun"
	sun.light_color = Color(1.0, 0.92, 0.76, 1.0)
	sun.light_energy = 1.85
	sun.rotation_degrees = Vector3(-42.0, -48.0, 0.0)
	sun.shadow_enabled = false
	add_child(sun)

	# Luz de preenchimento das luminárias pendentes quentes acima da mesa
	var fill := DirectionalLight3D.new()
	fill.name = "CafeLampFill"
	fill.light_color = Color(1.0, 0.84, 0.62, 1.0)
	fill.light_energy = 0.65
	fill.rotation_degrees = Vector3(-62.0, 125.0, 0.0)
	add_child(fill)


func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.name = "FixedCafeCamera"
	camera.fov = 34.0
	camera.near = 0.1
	camera.far = 60.0
	# Câmera absolutamente fixa combinando com o ângulo elevado/inclinado da mesa do Rivals Café
	# (horizonte próximo a 46% do topo, mesa abaixo)
	camera.position = Vector3(0.0, 3.05, 8.2)
	add_child(camera)
	camera.look_at(Vector3(0.0, 1.35, 0.0), Vector3.UP)
	camera.make_current()


func _unproject_art_pixel_to_plane(art_px: Vector2, plane_y: float = 0.0) -> Vector3:
	## Projeção inversa analítica exata usando o frustum da câmera fixa em proporção 16:9 (ART_SIZE).
	## Independente de viewport já ter renderizado o primeiro frame, garantindo determinismo até em headless!
	var ndc_x: float = (art_px.x / ART_SIZE.x) * 2.0 - 1.0
	var ndc_y: float = 1.0 - (art_px.y / ART_SIZE.y) * 2.0
	var aspect: float = ART_SIZE.x / ART_SIZE.y
	var tan_half_fov: float = tan(deg_to_rad(camera.fov * 0.5))

	var ray_local := Vector3(
		ndc_x * aspect * tan_half_fov,
		ndc_y * tan_half_fov,
		-1.0
	).normalized()
	var ray_world: Vector3 = (camera.global_transform.basis * ray_local).normalized()
	var origin: Vector3 = camera.global_transform.origin

	var denom: float = ray_world.y
	if absf(denom) < 0.0001:
		denom = -0.0001
	var t: float = (plane_y - origin.y) / denom
	return origin + ray_world * t


func _build_calibrated_track_and_cars() -> void:
	if _initialized:
		return
	_initialized = true

	var pts: Array[Vector3] = []
	for p2: Vector2 in TRACK_PIXELS:
		pts.append(_unproject_art_pixel_to_plane(p2, 0.0))

	track_curve = Curve3D.new()
	track_curve.bake_interval = 0.05
	var n: int = pts.size()
	for i: int in range(n):
		var p_prev: Vector3 = pts[(i - 1 + n) % n]
		var p_curr: Vector3 = pts[i]
		var p_next: Vector3 = pts[(i + 1) % n]
		# Tangentes Catmull-Rom suaves contínuas em todo o circuito fechado (inclusive costura!)
		var tangent: Vector3 = (p_next - p_prev) * 0.22
		track_curve.add_point(p_curr, -tangent, tangent)
	# Fecha o circuito exatamente no ponto 0 com a mesma tangente (zero salto na costura!)
	var p0_tan: Vector3 = (pts[1] - pts[n - 1]) * 0.22
	track_curve.add_point(pts[0], -p0_tan, p0_tan)

	track_path = Path3D.new()
	track_path.name = "TabletopTrackPath"
	track_path.curve = track_curve
	add_child(track_path)

	track_length = track_curve.get_baked_length()

	# Container dedicado exclusivamente aos 2 competidores (auditoria: sempre exatamente 2 filhos!)
	_racers_container = Node3D.new()
	_racers_container.name = "DemoRacers"
	add_child(_racers_container)

	# Instancia EXATAMENTE dois carros 3D reais uma única vez: RED e BLUE
	_car_rig_red = _create_racer_node(
		"RED",
		SUPERCAR_GLB,
		Color(0.88, 0.14, 0.12, 1.0), # Vermelho esportivo vibrante (como na referência)
		Color(0.14, 0.14, 0.18, 1.0), # Trim escuro esportivo
		true,
		false
	)
	_car_rig_blue = _create_racer_node(
		"BLUE",
		SPORT_COUPE_GLB,
		Color(0.14, 0.44, 0.92, 1.0), # Azul metálico esportivo (como na referência)
		Color(0.92, 0.96, 1.0, 1.0),  # Faixas brancas
		false,
		true
	)

	_build_ice_bolt_projectile()
	_build_thaw_burst_particles()

	director = MenuRaceDirector.new()
	director.setup(track_length, race_base_speed, lane_half_width)
	_sync_visuals(0.0)


func _create_racer_node(
	racer_id: String,
	glb_path: String,
	paint_color: Color,
	trim_color: Color,
	with_nitro: bool,
	with_freeze: bool
) -> Dictionary:
	var root := Node3D.new()
	root.name = "DemoCar_%s" % racer_id
	root.set_meta("racer_id", racer_id)
	_racers_container.add_child(root)

	# Sombra de contato rente ao asfalto (evita sensação de carro flutuando)
	var shadow := MeshInstance3D.new()
	shadow.name = "ContactShadow"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.46, 0.78)
	shadow.mesh = quad
	shadow.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	shadow.position = Vector3(0.0, 0.008, 0.0)
	var sh_mat := StandardMaterial3D.new()
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sh_mat.albedo_texture = _make_radial_shadow_texture()
	sh_mat.albedo_color = Color(0.04, 0.02, 0.02, 0.72)
	shadow.material_override = sh_mat
	root.add_child(shadow)

	# Pivot de chassis para inclinação em curvas (roll) e aceleração (pitch)
	var chassis := Node3D.new()
	chassis.name = "Chassis"
	root.add_child(chassis)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = paint_color
	body_mat.roughness = 0.18
	body_mat.metallic = 0.36
	body_mat.clearcoat_enabled = true
	body_mat.clearcoat = 0.92
	body_mat.clearcoat_roughness = 0.10

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = trim_color
	trim_mat.roughness = 0.26
	trim_mat.metallic = 0.24

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.09, 0.14, 0.22, 1.0)
	glass_mat.roughness = 0.08
	glass_mat.metallic = 0.45

	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(1.0, 0.96, 0.84, 1.0)
	head_mat.emission_enabled = true
	head_mat.emission = Color(1.0, 0.94, 0.76, 1.0)
	head_mat.emission_energy_multiplier = 1.6

	var tail_mat := StandardMaterial3D.new()
	tail_mat.albedo_color = Color(1.0, 0.14, 0.10, 1.0)
	tail_mat.emission_enabled = true
	tail_mat.emission = Color(1.0, 0.12, 0.08, 1.0)
	tail_mat.emission_energy_multiplier = 1.5

	var wheel_steer_pivots: Array[Node3D] = []
	var wheel_spin_hubs: Array[Node3D] = []

	var model_holder := Node3D.new()
	model_holder.name = "ModelHolder"
	model_holder.scale = Vector3.ONE * car_scale
	# Blender exporta frente em +Z; gira 180° para alinhar frente em -Z (padrão Godot look_at)
	model_holder.rotation.y = PI
	chassis.add_child(model_holder)

	if ResourceLoader.exists(glb_path):
		var packed := load(glb_path) as PackedScene
		if packed != null:
			var inst: Node3D = packed.instantiate() as Node3D
			if inst != null:
				model_holder.add_child(inst)
				_style_car_materials(inst, body_mat, trim_mat, glass_mat, head_mat, tail_mat)
				_rig_wheels(inst, wheel_steer_pivots, wheel_spin_hubs)

	var rig: Dictionary = {
		"id": racer_id,
		"root": root,
		"chassis": chassis,
		"model_holder": model_holder,
		"body_mat": body_mat,
		"base_paint": paint_color,
		"steer_pivots": wheel_steer_pivots,
		"spin_hubs": wheel_spin_hubs,
		"prev_yaw": 0.0,
		"yaw_initialized": false,
		"current_roll": 0.0,
		"current_steer": 0.0,
	}

	if with_nitro:
		rig["nitro"] = _attach_nitro_vfx(chassis)
	if with_freeze:
		rig["freeze"] = _attach_freeze_vfx(chassis)

	return rig


func _style_car_materials(node: Node, body_mat: Material, trim_mat: Material, glass_mat: Material, head_mat: Material, tail_mat: Material) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			for s_idx: int in range(mi.mesh.get_surface_count()):
				var sm: Material = mi.mesh.surface_get_material(s_idx)
				if sm == null:
					continue
				var mn: String = sm.resource_name.to_lower()
				if mn.begins_with("paint"):
					mi.set_surface_override_material(s_idx, body_mat)
				elif mn.begins_with("trim"):
					mi.set_surface_override_material(s_idx, trim_mat)
				elif mn.begins_with("glass"):
					mi.set_surface_override_material(s_idx, glass_mat)
				elif mn.begins_with("headlight"):
					mi.set_surface_override_material(s_idx, head_mat)
				elif mn.begins_with("taillight"):
					mi.set_surface_override_material(s_idx, tail_mat)
	for c: Node in node.get_children():
		_style_car_materials(c, body_mat, trim_mat, glass_mat, head_mat, tail_mat)


func _rig_wheels(inst: Node3D, steer_pivots: Array[Node3D], spin_hubs: Array[Node3D]) -> void:
	## Reorganiza Wheel_0..3 (tire + rim) em pivôs de esterço (dianteiras 0,1) e giro (todas 0..3).
	for idx: int in range(4):
		var tire: Node3D = inst.find_child("Wheel_%d_tire" % idx, true, false) as Node3D
		var rim: Node3D = inst.find_child("Wheel_%d_rim" % idx, true, false) as Node3D
		if tire == null:
			continue
		var parent_node: Node = tire.get_parent()
		var wpos: Vector3 = tire.position

		var steer_pivot := Node3D.new()
		steer_pivot.name = "WheelSteer_%d" % idx
		steer_pivot.position = wpos
		parent_node.add_child(steer_pivot)

		var spin_hub := Node3D.new()
		spin_hub.name = "WheelSpin_%d" % idx
		steer_pivot.add_child(spin_hub)

		tire.reparent(spin_hub, false)
		tire.position = Vector3.ZERO
		if rim != null:
			rim.reparent(spin_hub, false)
			rim.position = Vector3.ZERO

		if idx <= 1:
			steer_pivots.append(steer_pivot)
		spin_hubs.append(spin_hub)


func _attach_nitro_vfx(chassis: Node3D) -> Dictionary:
	var nitro_root := Node3D.new()
	nitro_root.name = "NitroVFX"
	# Posição atrás do escapamento (+Z em espaço local pois frente é -Z)
	nitro_root.position = Vector3(0.0, 0.09, 0.31)
	chassis.add_child(nitro_root)

	var flames: Array[MeshInstance3D] = []
	for x_off: float in [-0.068, 0.068]:
		var outer := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.044
		cone.bottom_radius = 0.003
		cone.height = 0.48
		outer.mesh = cone
		outer.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		outer.position = Vector3(x_off, 0.0, 0.23)
		var fmat := StandardMaterial3D.new()
		fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fmat.albedo_color = Color(1.0, 0.56, 0.12, 0.86)
		fmat.emission_enabled = true
		fmat.emission = Color(1.0, 0.48, 0.06, 1.0)
		fmat.emission_energy_multiplier = 2.4
		outer.material_override = fmat
		nitro_root.add_child(outer)
		flames.append(outer)

		var inner := MeshInstance3D.new()
		var icone := CylinderMesh.new()
		icone.top_radius = 0.025
		icone.bottom_radius = 0.002
		icone.height = 0.30
		inner.mesh = icone
		inner.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		inner.position = Vector3(x_off, 0.0, 0.14)
		var imat := StandardMaterial3D.new()
		imat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		imat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		imat.albedo_color = Color(0.42, 0.90, 1.0, 0.94)
		imat.emission_enabled = true
		imat.emission = Color(0.28, 0.84, 1.0, 1.0)
		imat.emission_energy_multiplier = 2.8
		inner.material_override = imat
		nitro_root.add_child(inner)
		flames.append(inner)

	# Partículas de faísca/trilha saindo estritamente para trás (+Z em local space)
	var sparks := CPUParticles3D.new()
	sparks.name = "NitroTrailParticles"
	sparks.amount = 24
	sparks.lifetime = 0.28
	sparks.local_coords = false
	sparks.emitting = false
	sparks.direction = Vector3(0.0, 0.08, 1.0)
	sparks.spread = 14.0
	sparks.gravity = Vector3(0.0, -0.35, 0.0)
	sparks.initial_velocity_min = 0.85
	sparks.initial_velocity_max = 1.65
	var pmesh := SphereMesh.new()
	pmesh.radius = 0.022
	pmesh.height = 0.044
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.albedo_color = Color(1.0, 0.72, 0.22, 0.90)
	pmat.emission_enabled = true
	pmat.emission = Color(1.0, 0.58, 0.12, 1.0)
	pmat.emission_energy_multiplier = 2.2
	pmesh.material = pmat
	sparks.mesh = pmesh
	sparks.scale_amount_min = 0.45
	sparks.scale_amount_max = 1.1
	nitro_root.add_child(sparks)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.56, 0.16, 1.0)
	light.light_energy = 0.0
	light.omni_range = 0.95
	light.position = Vector3(0.0, 0.08, 0.14)
	nitro_root.add_child(light)

	nitro_root.visible = false
	return {"root": nitro_root, "flames": flames, "sparks": sparks, "light": light}


func _attach_freeze_vfx(chassis: Node3D) -> Dictionary:
	## Cristais de gelo 3D translúcidos presos DIRETAMENTE ao chassis do carro BLUE (preservando a silhueta azul!).
	var freeze_root := Node3D.new()
	freeze_root.name = "FreezeVFX"
	chassis.add_child(freeze_root)

	var crystal_mat := StandardMaterial3D.new()
	crystal_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	crystal_mat.albedo_color = Color(0.45, 0.88, 1.0, 0.62)
	crystal_mat.roughness = 0.10
	crystal_mat.metallic = 0.22
	crystal_mat.emission_enabled = true
	crystal_mat.emission = Color(0.20, 0.74, 0.98, 1.0)
	crystal_mat.emission_energy_multiplier = 0.85

	# Cristais facetados saindo das laterais, capô e teto do carro BLUE (sem bloco opaco!)
	var crystal_specs: Array[Dictionary] = [
		{"pos": Vector3(-0.15, 0.13, -0.14), "rot": Vector3(20.0, 14.0, 32.0), "h": 0.21, "r": 0.044},
		{"pos": Vector3(0.15, 0.12, -0.06), "rot": Vector3(-14.0, -22.0, -34.0), "h": 0.19, "r": 0.040},
		{"pos": Vector3(-0.14, 0.14, 0.15), "rot": Vector3(-24.0, 10.0, 26.0), "h": 0.22, "r": 0.046},
		{"pos": Vector3(0.14, 0.15, 0.12), "rot": Vector3(-20.0, -16.0, -28.0), "h": 0.21, "r": 0.042},
		{"pos": Vector3(0.0, 0.22, -0.03), "rot": Vector3(8.0, 35.0, -10.0), "h": 0.18, "r": 0.046},
		{"pos": Vector3(0.02, 0.13, -0.25), "rot": Vector3(52.0, 8.0, 6.0), "h": 0.17, "r": 0.038},
	]
	for spec: Dictionary in crystal_specs:
		var shard := MeshInstance3D.new()
		var prism := CylinderMesh.new()
		prism.top_radius = 0.002
		prism.bottom_radius = float(spec["r"])
		prism.height = float(spec["h"])
		prism.radial_segments = 5
		shard.mesh = prism
		shard.position = spec["pos"] as Vector3
		shard.rotation_degrees = spec["rot"] as Vector3
		shard.material_override = crystal_mat
		freeze_root.add_child(shard)

	# Flocos de gelo suaves subindo ao redor do carro congelado
	var frost_parts := CPUParticles3D.new()
	frost_parts.name = "FrostMotes"
	frost_parts.amount = 14
	frost_parts.lifetime = 0.55
	frost_parts.local_coords = false
	frost_parts.emitting = false
	frost_parts.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	frost_parts.emission_box_extents = Vector3(0.18, 0.10, 0.28)
	frost_parts.direction = Vector3(0.0, 1.0, 0.0)
	frost_parts.spread = 42.0
	frost_parts.gravity = Vector3(0.0, -0.25, 0.0)
	frost_parts.initial_velocity_min = 0.14
	frost_parts.initial_velocity_max = 0.36
	var fmesh := BoxMesh.new()
	fmesh.size = Vector3(0.028, 0.028, 0.028)
	var fpmat := StandardMaterial3D.new()
	fpmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fpmat.albedo_color = Color(0.68, 0.94, 1.0, 0.88)
	fpmat.emission_enabled = true
	fpmat.emission = Color(0.32, 0.84, 1.0, 1.0)
	fpmat.emission_energy_multiplier = 1.4
	fmesh.material = fpmat
	frost_parts.mesh = fmesh
	freeze_root.add_child(frost_parts)

	var light := OmniLight3D.new()
	light.light_color = Color(0.28, 0.82, 1.0, 1.0)
	light.light_energy = 0.0
	light.omni_range = 0.95
	light.position = Vector3(0.0, 0.22, 0.0)
	freeze_root.add_child(light)

	freeze_root.visible = false
	return {"root": freeze_root, "frost": frost_parts, "light": light}


func _build_ice_bolt_projectile() -> void:
	_ice_bolt_node = Node3D.new()
	_ice_bolt_node.name = "IceBoltProjectile"
	_ice_bolt_node.visible = false
	add_child(_ice_bolt_node)

	var core := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.004
	cone.bottom_radius = 0.055
	cone.height = 0.26
	cone.radial_segments = 6
	core.mesh = cone
	core.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.72, 0.98, 1.0, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.35, 0.90, 1.0, 1.0)
	mat.emission_energy_multiplier = 3.8
	core.material_override = mat
	_ice_bolt_node.add_child(core)

	var halo := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.085
	sph.height = 0.17
	halo.mesh = sph
	var hmat := StandardMaterial3D.new()
	hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hmat.albedo_color = Color(0.4, 0.92, 1.0, 0.48)
	halo.material_override = hmat
	_ice_bolt_node.add_child(halo)


func _build_thaw_burst_particles() -> void:
	_thaw_burst_particles = CPUParticles3D.new()
	_thaw_burst_particles.name = "IceThawBurst"
	_thaw_burst_particles.one_shot = true
	_thaw_burst_particles.explosiveness = 0.92
	_thaw_burst_particles.amount = 18
	_thaw_burst_particles.lifetime = 0.45
	_thaw_burst_particles.emitting = false
	_thaw_burst_particles.direction = Vector3(0.0, 1.0, 0.0)
	_thaw_burst_particles.spread = 80.0
	_thaw_burst_particles.gravity = Vector3(0.0, -3.5, 0.0)
	_thaw_burst_particles.initial_velocity_min = 0.65
	_thaw_burst_particles.initial_velocity_max = 1.45
	var m := BoxMesh.new()
	m.size = Vector3(0.045, 0.045, 0.045)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.75, 0.96, 1.0, 0.95)
	mat.emission_enabled = true
	mat.emission = Color(0.45, 0.92, 1.0, 1.0)
	mat.emission_energy_multiplier = 2.4
	m.material = mat
	_thaw_burst_particles.mesh = m
	add_child(_thaw_burst_particles)


func _make_radial_shadow_texture() -> ImageTexture:
	var sz: int = 32
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y: int in range(sz):
		for x: int in range(sz):
			var ux: float = (float(x) + 0.5) / float(sz) * 2.0 - 1.0
			var uy: float = (float(y) + 0.5) / float(sz) * 2.0 - 1.0
			var d: float = sqrt(ux * ux + uy * uy)
			var a: float = clampf(1.0 - smoothstep(0.35, 1.0, d), 0.0, 1.0)
			img.set_pixel(x, y, Color(0.0, 0.0, 0.0, a))
	return ImageTexture.create_from_image(img)


func set_static_mode(enabled: bool) -> void:
	static_mode = enabled


func _process(delta: float) -> void:
	if not _initialized or director == null:
		return
	if static_mode:
		return
	director.advance_time(delta)
	_sync_visuals(delta)


func get_active_racer_count() -> int:
	return _racers_container.get_child_count() if _racers_container != null else 0


func get_racer_ids() -> Array[String]:
	var ids: Array[String] = []
	if _racers_container != null:
		for c: Node in _racers_container.get_children():
			ids.append(str(c.get_meta("racer_id", "")))
	return ids


func sample_track_frame(distance: float) -> Dictionary:
	## Amostra posição e tangente contínua módulo track_length (sem salto na costura!).
	var s: float = fposmod(distance, track_length)
	var eps: float = 0.08
	var p_curr: Vector3 = track_curve.sample_baked(s, true)
	var p_ahead: Vector3 = track_curve.sample_baked(fposmod(s + eps, track_length), true)
	var p_behind: Vector3 = track_curve.sample_baked(fposmod(s - eps, track_length), true)

	var tangent: Vector3 = p_ahead - p_behind
	tangent.y = 0.0
	if tangent.length_squared() < 0.000001:
		tangent = Vector3.RIGHT
	else:
		tangent = tangent.normalized()

	var right_vec: Vector3 = tangent.cross(Vector3.UP).normalized()
	# Curvatura com sinal (para esterço das rodas dianteiras e inclinação da carroceria)
	var t1: Vector3 = (p_curr - p_behind).normalized()
	var t2: Vector3 = (p_ahead - p_curr).normalized()
	var curvature: float = t1.cross(t2).y / maxf(eps, 0.01)
	return {
		"pos": p_curr,
		"tangent": tangent,
		"right": right_vec,
		"curvature": curvature,
		"s_norm": s / maxf(track_length, 0.001),
	}


func _sync_visuals(delta: float) -> void:
	var alpha: float = director.get_interpolation_alpha()
	_update_car_visual(_car_rig_red, director.red, alpha, delta)
	_update_car_visual(_car_rig_blue, director.blue, alpha, delta)

	# Atualiza projétil de gelo (arco 3D suave do RED ao BLUE)
	if _ice_bolt_node != null:
		if director.ice_bolt_active:
			var p_red: Vector3 = (_car_rig_red["root"] as Node3D).global_position + Vector3(0.0, 0.16, 0.0)
			var p_blue: Vector3 = (_car_rig_blue["root"] as Node3D).global_position + Vector3(0.0, 0.18, 0.0)
			var u: float = clampf(director.ice_bolt_progress, 0.0, 1.0)
			var arc_pos: Vector3 = p_red.lerp(p_blue, u)
			arc_pos.y += sin(u * PI) * 0.42
			_ice_bolt_node.global_position = arc_pos
			var next_u: float = minf(u + 0.06, 1.0)
			var next_pos: Vector3 = p_red.lerp(p_blue, next_u)
			next_pos.y += sin(next_u * PI) * 0.42
			if next_pos.distance_squared_to(arc_pos) > 0.00001:
				_ice_bolt_node.look_at(next_pos, Vector3.UP)
			_ice_bolt_node.visible = true
		else:
			_ice_bolt_node.visible = false

	# Estilhaço de gelo ao descongelar BLUE
	var thaw_now: bool = director.thaw_burst_timer > 0.0
	if thaw_now and not _prev_thaw_active and _thaw_burst_particles != null:
		_thaw_burst_particles.global_position = (_car_rig_blue["root"] as Node3D).global_position + Vector3(0.0, 0.18, 0.0)
		_thaw_burst_particles.restart()
		_thaw_burst_particles.emitting = true
	_prev_thaw_active = thaw_now


func _update_car_visual(rig: Dictionary, st: MenuRaceDirector.DemoCarState, alpha: float, delta: float) -> void:
	var root: Node3D = rig["root"] as Node3D
	var chassis: Node3D = rig["chassis"] as Node3D
	if root == null or chassis == null:
		return

	var dist: float = st.get_interpolated_distance(alpha)
	var lane: float = st.get_interpolated_lane(alpha)
	var frame: Dictionary = sample_track_frame(dist)
	var pos: Vector3 = (frame["pos"] as Vector3) + (frame["right"] as Vector3) * lane
	var tangent: Vector3 = frame["tangent"] as Vector3
	var curvature: float = float(frame["curvature"])
	var s_norm: float = float(frame["s_norm"])

	root.position = pos

	# Alinha nariz (-Z) à tangente à frente com suavização angular (jamais reverte 180°)
	var target_yaw: float = atan2(-tangent.x, -tangent.z)
	if not bool(rig["yaw_initialized"]):
		rig["prev_yaw"] = target_yaw
		rig["yaw_initialized"] = true
	else:
		var smooth_t: float = 1.0 - exp(-18.0 * maxf(delta, 0.008))
		rig["prev_yaw"] = lerp_angle(float(rig["prev_yaw"]), target_yaw, smooth_t)
	root.rotation = Vector3(0.0, float(rig["prev_yaw"]), 0.0)

	# Dentro da curva oculta atrás da montanha do túnel (s_norm ~ 0.87..0.975), oculta suavemente
	# para que o carro nunca vaze pela boca escura antes de emergir pela frente
	var hidden_deep_in_tunnel: bool = s_norm > 0.885 and s_norm < 0.968
	root.visible = not hidden_deep_in_tunnel

	# Inclinação realista de carroceria em curva + empinada leve no nitro
	var target_roll: float = clampf(-curvature * 0.24, -0.14, 0.14)
	var target_pitch: float = st.boost_intensity * 0.045
	var roll_t: float = 1.0 - exp(-10.0 * maxf(delta, 0.008))
	rig["current_roll"] = lerpf(float(rig["current_roll"]), target_roll, roll_t)
	chassis.rotation = Vector3(target_pitch, 0.0, float(rig["current_roll"]))

	# Giro das 4 rodas proporcional à velocidade e esterço dianteiro pela curvatura
	var target_steer: float = clampf(curvature * 0.42, -0.38, 0.38)
	rig["current_steer"] = lerpf(float(rig["current_steer"]), target_steer, roll_t)
	var steer_pivots: Array = rig["steer_pivots"]
	for sp: Node3D in steer_pivots:
		sp.rotation.y = float(rig["current_steer"])
	var spin_hubs: Array = rig["spin_hubs"]
	for sh: Node3D in spin_hubs:
		# No espaço do GLB (frente em +Z antes do giro 180°), rolar para frente gira +X
		sh.rotation.x = st.wheel_spin_rad

	# VFX Nitro (somente RED)
	if rig.has("nitro"):
		var nitro: Dictionary = rig["nitro"]
		var nroot: Node3D = nitro["root"] as Node3D
		var sparks: CPUParticles3D = nitro["sparks"] as CPUParticles3D
		var nlight: OmniLight3D = nitro["light"] as OmniLight3D
		var bi: float = st.boost_intensity
		nroot.visible = bi > 0.04 and root.visible
		if nroot.visible:
			var flicker: float = 0.88 + 0.22 * sin(director.elapsed_time * 48.0)
			nroot.scale = Vector3(0.85 + 0.25 * bi, 0.85 + 0.25 * bi, bi * flicker)
		sparks.emitting = st.is_boosting and root.visible
		nlight.light_energy = bi * 2.2

	# VFX Gelo preso ao carro BLUE (somente BLUE)
	if rig.has("freeze"):
		var frz: Dictionary = rig["freeze"]
		var froot: Node3D = frz["root"] as Node3D
		var frost: CPUParticles3D = frz["frost"] as CPUParticles3D
		var flight: OmniLight3D = frz["light"] as OmniLight3D
		var fi: float = st.freeze_intensity
		froot.visible = fi > 0.04 and root.visible
		if froot.visible:
			var sc: float = lerpf(0.55, 1.0, fi)
			froot.scale = Vector3(sc, sc, sc)
		frost.emitting = st.is_frozen and root.visible
		flight.light_energy = fi * 2.0

		# Tom gélido sutil na pintura do carro azul enquanto congelado (sem estourar o azul!)
		var bmat: StandardMaterial3D = rig["body_mat"] as StandardMaterial3D
		var base_col: Color = rig["base_paint"] as Color
		if bmat != null:
			bmat.albedo_color = base_col.lerp(Color(0.38, 0.78, 1.0, 1.0), fi * 0.42)
			bmat.emission_enabled = fi > 0.05
			bmat.emission = Color(0.18, 0.66, 0.96, 1.0)
			bmat.emission_energy_multiplier = fi * 0.30
