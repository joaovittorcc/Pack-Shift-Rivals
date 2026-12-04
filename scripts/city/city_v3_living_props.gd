class_name CityV3LivingProps
extends RefCounted

## Popula a Cidade V3 com vida urbana, folhagem colorida cartunesca, detalhes de rua,
## bueiros/grades estilo Nova York soltando vapor e partículas atmosféricas no ar.
## Todos os modelos carregados aqui têm licença verificada em docs/ASSET_LICENSES.md.

const SMOKE_TEX: String = "res://assets/kenney_racing/sprites/smoke.png"

# Quaternius (CC0) & Poly Pizza (CC0 / CC-BY Jens Kull)
const P_STEAM_GRATE: String = "res://assets/city_props/urban/prop_steam_grate.glb"
const P_MANHOLE: String = "res://assets/city_props/urban/prop_manhole_cover.glb"
const P_BOLLARD: String = "res://assets/city_props/urban/prop_bollard.glb"
const P_AC_UNIT: String = "res://assets/city_props/urban/prop_ac_unit.glb"
const P_PLANTER: String = "res://assets/city_props/urban/prop_street_planter.glb"
const P_PARK_BENCH: String = "res://assets/city_props/urban/prop_park_bench.glb"
const P_DUMPSTER: String = "res://assets/city_props/urban/dumpster_quaternius.glb"
const P_TRASH_BIN: String = "res://assets/city_props/urban/trash_bin.glb"
const P_TRASH_BAG: String = "res://assets/city_props/urban/trash_bag_grey.glb"
const P_DEBRIS_PAPERS: String = "res://assets/city_props/urban/debris_papers.glb"

# Quaternius Stylized Nature (CC0)
const N_MAPLE_1: String = "res://assets/city_props/nature/maple_tree_1.glb"
const N_MAPLE_3: String = "res://assets/city_props/nature/maple_tree_3.glb"
const N_BIRCH_2: String = "res://assets/city_props/nature/birch_tree_2.glb"
const N_BUSH_FLOWERS: String = "res://assets/city_props/nature/bush_flowers.glb"
const N_BUSH_LARGE_FLOWERS: String = "res://assets/city_props/nature/bush_large_flowers.glb"
const N_FLOWER_1: String = "res://assets/city_props/nature/flower_clump_1.glb"
const N_FLOWER_3: String = "res://assets/city_props/nature/flower_clump_3.glb"
const N_FLOWER_5: String = "res://assets/city_props/nature/flower_clump_5.glb"
const N_GRASS: String = "res://assets/city_props/nature/grass_clump.glb"

# Kenney City Kit Roads / Nature Kit / Furniture Kit (CC0)
const K_TRAFFIC_LIGHT: String = "res://assets/city_props/kenney/traffic-light.glb"
const K_SIGN_STOP: String = "res://assets/city_props/kenney/road-sign-stop.glb"
const K_SIGN_WARN: String = "res://assets/city_props/kenney/road-sign-warning.glb"
const K_SIGN_STREET: String = "res://assets/city_props/kenney/road-sign-street.glb"
const K_LAMP_SINGLE: String = "res://assets/city_props/kenney/light-curved.glb"
const K_LAMP_DOUBLE: String = "res://assets/city_props/kenney/light-curved-double.glb"
const K_POLE: String = "res://assets/city_props/kenney/electricity-pole.glb"
const K_BARRIER: String = "res://assets/city_props/kenney/construction-barrier.glb"
const K_CONE: String = "res://assets/city_props/kenney/construction-cone.glb"
const K_WORK_LIGHT: String = "res://assets/city_props/kenney/construction-light.glb"
const K_TREE_OAK: String = "res://assets/city_props/kenney/tree_oak.glb"
const K_TREE_FALL: String = "res://assets/city_props/kenney/tree_detailed_fall.glb"
const K_TREE_PALM: String = "res://assets/city_props/kenney/tree_palm.glb"
const K_FLOWER_RED: String = "res://assets/city_props/kenney/flower_redA.glb"
const K_FLOWER_YELLOW: String = "res://assets/city_props/kenney/flower_yellowA.glb"
const K_FLOWER_PURPLE: String = "res://assets/city_props/kenney/flower_purpleA.glb"
const K_BUSH_KENNEY: String = "res://assets/city_props/kenney/plant_bushDetailed.glb"
const K_ROCK_SMALL: String = "res://assets/city_props/kenney/rock_smallA.glb"
const K_BENCH: String = "res://assets/city_props/kenney/bench.glb"
const K_TRASHCAN: String = "res://assets/city_props/kenney/trashcan.glb"
const K_OBELISK: String = "res://assets/city_props/kenney/statue_obelisk.glb"

## Ligado pelo hub quando a Praça V4 está ativa: não espalha props avulsos dentro do lote da praça.
static var skip_plaza_lot: bool = false
## Outras áreas sem props avulsos (x, z em coordenadas Godot), por exemplo o Bar Rota 88 V2.
static var skip_rects: Array[Rect2] = []
static var _scene_cache: Dictionary = {}
static var _ground_space: PhysicsDirectSpaceState3D = null
static var _batch_queues: Dictionary = {}

## Props pequenos/planos que não precisam projetar sombra direcional (SSAO já ancora no piso).
const NO_SHADOW_PROPS: Array[String] = [
	P_STEAM_GRATE, P_MANHOLE, P_BOLLARD, P_AC_UNIT,
	P_TRASH_BAG, P_DEBRIS_PAPERS, K_CONE, K_WORK_LIGHT,
]


static func populate(city_root: Node3D, manifest: Dictionary) -> Dictionary:
	var holder := Node3D.new()
	holder.name = "CityLivingProps"
	city_root.add_child(holder)

	_scene_cache.clear()
	_batch_queues.clear()
	_ground_space = city_root.get_world_3d().direct_space_state if city_root.is_inside_tree() else null
	_place_nyc_steam_grates_and_manholes(holder)
	_place_street_furniture_and_traffic_signs(holder)
	_place_urban_clutter_and_alleys(holder)
	var veg_res: Dictionary = CityV3VegetationSystem.populate(holder, city_root, manifest, _ground_space, skip_plaza_lot, skip_rects)
	if not skip_plaza_lot:
		_place_legacy_plaza_flowers(holder)
	_place_building_ac_units(holder, manifest)
	_flush_prop_batches(holder)
	var light_res: Dictionary = CityV3CozyLighting.setup(holder, city_root, manifest)
	_ground_space = null
	var air_particles: GPUParticles3D = _create_ambient_air_particles(city_root)

	return {
		"root": holder,
		"air_particles": air_particles,
		"vegetation": veg_res,
		"cozy_lighting": light_res,
	}


static func _snap_ground_pos(pos: Vector3, max_ground_y: float = 0.68) -> Vector3:
	if _ground_space == null:
		return pos
	var ray := PhysicsRayQueryParameters3D.create(Vector3(pos.x, max_ground_y + 1.2, pos.z), Vector3(pos.x, -0.5, pos.z))
	var hit: Dictionary = _ground_space.intersect_ray(ray)
	if not hit.is_empty():
		var col_node: Node = hit.get("collider") as Node
		var cname: String = str(col_node.name) if col_node != null else ""
		var gy: float = (hit["position"] as Vector3).y
		if not cname.contains("Veiculos") and not cname.contains("Building") and gy <= max_ground_y:
			return Vector3(pos.x, gy, pos.z)
	return pos


static func _spawn(parent: Node3D, path: String, pos: Vector3, yaw: float = 0.0, scale_f: float = 1.0) -> Node3D:
	# Converte transform local do parent para o espaço do CityLivingProps (suporta sub-grupos como obras)
	var local_xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale_f), pos)
	var world_xf: Transform3D = local_xf
	if parent != null and parent.name != "CityLivingProps":
		world_xf = parent.transform * local_xf
	var world_pos: Vector3 = world_xf.origin
	# A Praça V4 traz vegetação e mobiliário próprios: nada de props avulsos dentro do lote dela.
	if skip_plaza_lot or not skip_rects.is_empty():
		if skip_plaza_lot and CityHubV3Controller.is_inside_plaza_lot(world_pos):
			return null
		for r: Rect2 in skip_rects:
			if r.has_point(Vector2(world_pos.x, world_pos.z)):
				return null
	if not _batch_queues.has(path):
		_batch_queues[path] = []
	(_batch_queues[path] as Array).append(world_xf)
	return null


static func _flush_prop_batches(holder: Node3D) -> void:
	for path: String in _batch_queues.keys():
		var xforms: Array = _batch_queues[path] as Array
		if xforms.is_empty() or not ResourceLoader.exists(path):
			continue
		var packed: PackedScene = _scene_cache.get(path) as PackedScene
		if packed == null:
			packed = load(path) as PackedScene
			if packed == null:
				continue
			_scene_cache[path] = packed
		var inst: Node = packed.instantiate()
		var mesh_entries: Array[Dictionary] = []
		_collect_mesh_entries(inst, Transform3D.IDENTITY, mesh_entries)
		inst.free()
		if mesh_entries.is_empty():
			continue

		var cast_shadow_mode: GeometryInstance3D.ShadowCastingSetting = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if NO_SHADOW_PROPS.has(path)
			else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		)
		var vis_end: float = _prop_visibility_range(path)
		var base_name: String = path.get_file().get_basename()

		for m_i: int in range(mesh_entries.size()):
			var entry: Dictionary = mesh_entries[m_i]
			var mesh_res: Mesh = entry["mesh"] as Mesh
			var rel_xf: Transform3D = entry["xform"] as Transform3D
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh_res
			mm.instance_count = xforms.size()
			for idx: int in range(xforms.size()):
				mm.set_instance_transform(idx, (xforms[idx] as Transform3D) * rel_xf)
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "MMProp_%s_%d" % [base_name, m_i]
			mmi.multimesh = mm
			mmi.cast_shadow = cast_shadow_mode
			mmi.visibility_range_end = vis_end
			holder.add_child(mmi)
	_batch_queues.clear()


static func _collect_mesh_entries(node: Node, parent_xf: Transform3D, out: Array[Dictionary]) -> void:
	var cur_xf: Transform3D = parent_xf
	if node is Node3D:
		cur_xf = parent_xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			out.append({"mesh": mi.mesh, "xform": cur_xf})
	for child: Node in node.get_children():
		_collect_mesh_entries(child, cur_xf, out)


static func _prop_visibility_range(path: String) -> float:
	if path in [P_DEBRIS_PAPERS, P_MANHOLE, P_STEAM_GRATE, K_CONE]:
		return 75.0
	if path in [P_BOLLARD, P_AC_UNIT, P_TRASH_BAG, P_TRASH_BIN, K_TRASHCAN]:
		return 95.0
	return 130.0


# --- 1. GRADES ESTILO NOVA YORK SOLTANDO VAPOR + BUEIROS ---

static func _create_soft_steam_texture(size: int = 64) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var half: float = float(size) * 0.5
	for y: int in range(size):
		for x: int in range(size):
			var nx: float = (float(x) + 0.5 - half) / half
			var ny: float = (float(y) + 0.5 - half) / half
			var d0: float = Vector2(nx, ny).length()
			var d1: float = Vector2(nx - 0.20, ny + 0.14).length() * 1.35
			var d2: float = Vector2(nx + 0.22, ny - 0.12).length() * 1.40
			var d3: float = Vector2(nx - 0.08, ny - 0.24).length() * 1.45
			var lobe: float = maxf(exp(-d0 * d0 * 4.2), maxf(exp(-d1 * d1 * 5.0) * 0.72, maxf(exp(-d2 * d2 * 5.0) * 0.72, exp(-d3 * d3 * 5.0) * 0.65)))
			var edge_fade: float = clampf(1.0 - smoothstep(0.55, 0.98, d0), 0.0, 1.0)
			var a: float = clampf(lobe * edge_fade, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	return ImageTexture.create_from_image(img)


static func _place_nyc_steam_grates_and_manholes(parent: Node3D) -> void:
	var smoke_tex: Texture2D = _create_soft_steam_texture(64)
	var steam_mat := StandardMaterial3D.new()
	steam_mat.albedo_texture = smoke_tex
	steam_mat.albedo_color = Color(0.90, 0.95, 1.0, 0.30)
	steam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	steam_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	steam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	steam_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	steam_mat.no_depth_test = false

	var quad := QuadMesh.new()
	quad.size = Vector2(0.95, 0.95)
	quad.material = steam_mat

	# Grades na beira do asfalto (y = 0.072) livres de carros estacionados
	var steam_spots: Array[Vector3] = [
		Vector3(-68.0, 0.072, 48.0),   # Avenida perto da Casa
		Vector3(-28.0, 0.072, 48.0),   # Frente Rivals Café
		Vector3(24.0, 0.072, 48.0),    # Avenida lado sul (livre de carros)
		Vector3(50.0, 0.072, 48.0),    # Caminho para Bar Rota 88
		Vector3(-26.0, 0.072, 32.2),   # Avenida lado Praça Oeste
		Vector3(24.0, 0.072, 32.2),    # Avenida lado Praça Leste
		Vector3(-35.6, 0.072, 10.0),   # Rua Oeste da Praça
		Vector3(-35.6, 0.072, -18.0),  # Frente Turbo Pro
		Vector3(35.6, 0.072, -6.0),    # Frente Boutique
		Vector3(35.6, 0.072, 22.0),    # Rua Leste da Praça
		Vector3(-12.0, 0.072, -35.8),  # Rua Norte
		Vector3(48.0, 0.072, -35.8),   # Posto / Bairro Norte
	]

	for idx: int in range(steam_spots.size()):
		var pos: Vector3 = steam_spots[idx]
		_spawn(parent, P_STEAM_GRATE, pos, float(idx % 2) * PI * 0.5, 1.35)
		if DisplayServer.get_name() == "headless":
			continue

		var p := GPUParticles3D.new()
		p.name = "StreetSteam_%02d" % idx
		p.position = pos + Vector3(0.0, 0.08, 0.0)
		p.local_coords = false
		p.amount = 22
		p.lifetime = 2.8
		p.preprocess = 1.6
		p.visibility_aabb = AABB(Vector3(-2.5, -0.5, -2.5), Vector3(5.0, 6.0, 5.0))
		p.visibility_range_end = 78.0
		p.draw_pass_1 = quad

		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(0.24, 0.05, 0.24)
		pm.direction = Vector3(0.18, 1.0, 0.08)
		pm.spread = 18.0
		pm.initial_velocity_min = 0.85
		pm.initial_velocity_max = 1.45
		pm.gravity = Vector3(0.14, 0.20, 0.06)
		pm.scale_min = 0.55
		pm.scale_max = 1.75
		pm.color = Color(0.94, 0.97, 1.0, 0.42)

		var grad := Gradient.new()
		grad.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(0.92, 0.96, 1.0, 0.48), Color(0.90, 0.95, 1.0, 0.18), Color(1, 1, 1, 0.0)])
		grad.offsets = PackedFloat32Array([0.0, 0.16, 0.65, 1.0])
		var gtex := GradientTexture1D.new()
		gtex.gradient = grad
		pm.color_ramp = gtex

		p.process_material = pm
		parent.add_child(p)

	# Tampas de bueiro no meio das pistas
	for mpos: Vector3 in [
		Vector3(-56.0, 0.072, 40.0), Vector3(-6.0, 0.072, 40.0), Vector3(44.0, 0.072, 40.0),
		Vector3(-40.0, 0.072, 16.0), Vector3(40.0, 0.072, -16.0), Vector3(0.0, 0.072, -40.0),
		Vector3(-74.0, 0.072, -40.0), Vector3(68.0, 0.072, 40.0),
	]:
		_spawn(parent, P_MANHOLE, mpos, 0.0, 1.08)


# --- 2. SEMÁFOROS, PLACAS, POSTES, BOLLARDS E OBRAS ---

static func _place_street_furniture_and_traffic_signs(parent: Node3D) -> void:
	# Semáforos (2026-12-03): um por aproximação, na diagonal de cada cruzamento interno, colado ao
	# meio-fio (0,45 m) e logo depois da faixa de pedestres (3,7 m da rua transversal). Fica fora da
	# linha de caminhada e do piso tátil. Luzes locais apontam em -X para yaw = 0.
	for cx: float in [-40.0, 40.0]:
		for cz: float in [40.0, -40.0]:
			var hz: float = 9.2 if cz > 0.0 else 5.5
			for corner: Vector2 in [Vector2(1.0, 1.0), Vector2(-1.0, -1.0)]:
				var pos := Vector3(cx + corner.x * (5.5 + 0.45), 0.24, cz + corner.y * (hz + 3.7))
				_spawn(parent, K_TRAFFIC_LIGHT, pos, corner.y * PI * 0.5, 1.0)

	# Placas (frente local = -X). Cruzamentos com semáforo não levam placa de pare.
	var signs: Array[Array] = [
		[K_SIGN_STREET, Vector3(-30.5, 0.24, 29.5), 0.0],
		[K_SIGN_STREET, Vector3(30.5, 0.24, 29.5), PI * 0.5],
		[K_SIGN_WARN, Vector3(-97.5, 0.24, 50.5), -PI * 0.75],
		[K_SIGN_WARN, Vector3(97.5, 0.24, 29.5), PI * 0.25],
	]
	for sg: Array in signs:
		_spawn(parent, str(sg[0]), sg[1] as Vector3, float(sg[2]), 1.0)

	# Postes de energia nas bordas dos quarteirões (os postes da avenida já existem na malha da cidade)
	for p_pos: Vector3 in [
		Vector3(-97.5, 0.24, 72.0), Vector3(-97.5, 0.24, -10.0),
		Vector3(97.5, 0.24, 72.0), Vector3(97.5, 0.24, -68.0),
	]:
		_spawn(parent, K_POLE, p_pos, 0.0, 1.15)

	# Balizadores (Bollards) protegendo calçadas na frente das lojas e faixas
	for bx: float in [-22.5, -20.5, -11.5, -9.5]:
		_spawn(parent, P_BOLLARD, Vector3(bx, 0.24, 50.1), 0.0, 1.05)
	for bx: float in [53.5, 55.5, 64.5, 66.5]:
		_spawn(parent, P_BOLLARD, Vector3(bx, 0.24, 50.1), 0.0, 1.05)
	for bz: float in [-18.0, -16.0, -8.0, -6.0]:
		_spawn(parent, P_BOLLARD, Vector3(-46.2, 0.24, bz), 0.0, 1.05)
		_spawn(parent, P_BOLLARD, Vector3(46.2, 0.24, bz), 0.0, 1.05)

	# 2 Cantinhos de obra estilizados fora das faixas de tráfego e longe de árvores/postes (cones, barreiras e luz)
	_spawn_roadwork_corner(parent, Vector3(-58.5, 0.24, 29.8), 0.08)
	_spawn_roadwork_corner(parent, Vector3(32.8, 0.24, -46.8), -0.4)


static func _spawn_roadwork_corner(parent: Node3D, base_pos: Vector3, yaw: float) -> void:
	var g := Node3D.new()
	g.position = base_pos
	g.rotation.y = yaw
	parent.add_child(g)
	_spawn(g, K_BARRIER, Vector3(0.0, 0.0, 0.0), PI * 0.5, 1.05)
	_spawn(g, K_BARRIER, Vector3(1.8, 0.0, 0.2), PI * 0.5 - 0.22, 1.05)
	_spawn(g, K_CONE, Vector3(-1.1, 0.0, 0.35), 0.0, 1.15)
	_spawn(g, K_CONE, Vector3(0.9, 0.0, 0.55), 0.0, 1.15)
	_spawn(g, K_CONE, Vector3(2.8, 0.0, 0.35), 0.0, 1.15)
	_spawn(g, K_WORK_LIGHT, Vector3(-0.7, 0.0, -0.35), 0.3, 1.05)


# --- 3. CAÇAMBAS, LIXEIRAS, SACOS DE LIXO, PAPÉIS E BANCOS ---

static func _place_urban_clutter_and_alleys(parent: Node3D) -> void:
	# Lixeiras públicas nas esquinas e entradas (sobre calçada plana y = 0.24)
	for tpos: Array in [
		[P_TRASH_BIN, Vector3(-73.5, 0.24, 51.2), 0.0],
		[P_TRASH_BIN, Vector3(-25.0, 0.24, 51.2), PI * 0.5],
		[P_TRASH_BIN, Vector3(53.0, 0.24, 51.2), -PI * 0.5],
		[P_TRASH_BIN, Vector3(-18.0, 0.24, 29.2), 0.0],
		[P_TRASH_BIN, Vector3(18.0, 0.24, 29.2), PI],
		[K_TRASHCAN, Vector3(-47.4, 0.24, -19.5), PI * 0.5],
		[K_TRASHCAN, Vector3(47.4, 0.24, -19.5), -PI * 0.5],
		[K_TRASHCAN, Vector3(62.0, 0.24, -46.8), PI],
	]:
		_spawn(parent, str(tpos[0]), _snap_ground_pos(tpos[1] as Vector3), float(tpos[2]), 1.0)

	# Cantos de beco com Caçamba (frente local = +Z -> voltada para o beco/rua aberto)
	var alleys: Array[Array] = [
		[Vector3(-73.8, 0.24, 71.0), PI * 0.5],    # Lateral direita da casa / beco (+X)
		[Vector3(-8.8, 0.24, 67.5), PI * 0.5],     # Rente à parede leste do Rivals Café (+X)
		[Vector3(73.2, 0.24, 67.5), -PI * 0.5],    # Lateral do Bar Rota 88 (-X voltado ao pátio)
		[Vector3(-68.5, 0.24, -27.5), PI],         # Traseira Turbo Pro (-Z voltado à rua norte)
		[Vector3(68.5, 0.24, -27.5), PI],          # Traseira Boutique (-Z voltado à rua norte)
		[Vector3(82.0, 0.24, -55.0), -PI * 0.5],   # Lateral Posto Octane (-X voltado ao posto)
	]
	for al: Array in alleys:
		var p: Vector3 = _snap_ground_pos(al[0] as Vector3)
		var yaw: float = float(al[1])
		_spawn(parent, P_DUMPSTER, p, yaw, 0.95)
		var right_dir := Vector3(cos(yaw), 0.0, -sin(yaw))
		var fwd_dir := Vector3(sin(yaw), 0.0, cos(yaw))
		_spawn(parent, P_TRASH_BAG, _snap_ground_pos(p + right_dir * 1.25 + fwd_dir * 0.25), 0.4, 1.15)
		_spawn(parent, P_TRASH_BAG, _snap_ground_pos(p + right_dir * 1.55 - fwd_dir * 0.22), 1.8, 0.95)
		_spawn(parent, P_DEBRIS_PAPERS, _snap_ground_pos(p + right_dir * 0.75 + fwd_dir * 0.95) + Vector3(0.0, 0.01, 0.0), yaw + 0.5, 1.15)

	# Papéis pontuais próximos de sarjetas e becos
	for dp: Vector3 in [
		Vector3(-30.5, 0.25, 50.6), Vector3(48.5, 0.25, 51.0),
		Vector3(-47.5, 0.25, -4.5), Vector3(47.5, 0.25, -21.0),
	]:
		_spawn(parent, P_DEBRIS_PAPERS, dp, dp.x * 0.3, 1.1)

	# Bancos de praça estilizados (afastados de árvores/placas e apoiados exatamente no piso real)
	for b_def: Array in [
		[Vector3(-25.5, 0.24, 51.8), PI],
		[Vector3(8.0, 0.24, 51.8), PI],
		[Vector3(44.5, 0.24, 51.8), PI],
		[Vector3(-19.5, 0.24, 28.2), 0.0],
		[Vector3(18.5, 0.24, 28.2), 0.0],
		[Vector3(-19.5, 0.34, 6.0), PI * 0.5],
		[Vector3(19.5, 0.34, 6.0), -PI * 0.5],
		[Vector3(-19.5, 0.34, 15.5), PI * 0.5],
		[Vector3(19.5, 0.34, 15.5), -PI * 0.5],
	]:
		_spawn(parent, P_PARK_BENCH, _snap_ground_pos(b_def[0] as Vector3), float(b_def[1]), 1.0)


# --- 4. FALLBACK DE FLORES DA PRAÇA ANTIGA (usado apenas se Praça V4 estiver desativada) ---

static func _place_legacy_plaza_flowers(parent: Node3D) -> void:
	var plaza_flowers: Array[String] = [N_FLOWER_1, N_FLOWER_3, N_FLOWER_5, K_FLOWER_RED, K_FLOWER_YELLOW, K_FLOWER_PURPLE]
	for ring_i: int in range(12):
		var ang: float = float(ring_i) * (TAU / 12.0)
		var r: float = 8.4
		var fp := _snap_ground_pos(Vector3(cos(ang) * r, 0.34, sin(ang) * r))
		if absf(fp.x) < 3.0 and fp.z > 6.0:
			continue
		_spawn(parent, plaza_flowers[ring_i % plaza_flowers.size()], fp, ang, 1.35)
		if ring_i % 3 == 0 and sin(ang) < 0.5:
			_spawn(parent, K_BUSH_KENNEY, _snap_ground_pos(Vector3(cos(ang) * 11.2, 0.34, sin(ang) * 11.2)), ang, 0.95)

	_spawn(parent, K_OBELISK, _snap_ground_pos(Vector3(-7.5, 0.37, 24.5)), 0.0, 0.72)
	_spawn(parent, K_OBELISK, _snap_ground_pos(Vector3(7.5, 0.37, 24.5)), 0.0, 0.72)


# --- 5. UNIDADES DE AR CONDICIONADO NAS FACHADAS DOS PRÉDIOS ---

static func _place_building_ac_units(parent: Node3D, manifest: Dictionary) -> void:
	if not manifest.has("building_colliders") or not (manifest["building_colliders"] is Array):
		return
	var colliders: Array = manifest["building_colliders"] as Array
	for b_idx: int in range(colliders.size()):
		var entry: Variant = colliders[b_idx]
		if not (entry is Dictionary):
			continue
		var d: Dictionary = entry as Dictionary
		var c: Array = d.get("center", [0.0, 0.0, 0.0])
		var s: Array = d.get("size", [10.0, 10.0, 10.0])
		var cx: float = float(c[0])
		var cz: float = float(c[2])
		var sx: float = float(s[0])
		var sz: float = float(s[2])

		# Monta unidades de AC na face voltada à rua mais próxima (sem flutuar!)
		var face_south: bool = cz > 0.0
		var wall_z: float = cz - sz * 0.5 - 0.14 if face_south else cz + sz * 0.5 + 0.14
		var yaw: float = PI if face_south else 0.0
		for level_y: float in [3.2, 6.4]:
			var off_x: float = -sx * 0.26 if int(level_y) % 2 == 0 else sx * 0.24
			_spawn(parent, P_AC_UNIT, Vector3(cx + off_x, level_y, wall_z), yaw, 1.1)


# --- 6. PARTÍCULAS ATMOSFÉRICAS NO AR AO REDOR DO JOGADOR ---

static func _create_ambient_air_particles(parent: Node3D) -> GPUParticles3D:
	if DisplayServer.get_name() == "headless":
		return null
	var p := GPUParticles3D.new()
	p.name = "AmbientAirMotes"
	p.local_coords = false
	p.amount = 140
	p.lifetime = 5.5
	p.preprocess = 3.0
	p.visibility_aabb = AABB(Vector3(-28.0, -4.0, -28.0), Vector3(56.0, 16.0, 56.0))

	var mote_mat := StandardMaterial3D.new()
	var smoke_tex: Texture2D = load(SMOKE_TEX) as Texture2D if ResourceLoader.exists(SMOKE_TEX) else null
	if smoke_tex != null:
		mote_mat.albedo_texture = smoke_tex
	mote_mat.albedo_color = Color(1.0, 0.96, 0.80, 0.65)
	mote_mat.emission_enabled = true
	mote_mat.emission = Color(1.0, 0.92, 0.68, 1.0)
	mote_mat.emission_energy_multiplier = 0.75
	mote_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mote_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mote_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES

	var quad := QuadMesh.new()
	quad.size = Vector2(0.11, 0.11)
	quad.material = mote_mat
	p.draw_pass_1 = quad

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(20.0, 5.5, 20.0)
	pm.direction = Vector3(1.0, 0.25, 0.35)
	pm.spread = 35.0
	pm.initial_velocity_min = 0.25
	pm.initial_velocity_max = 0.75
	pm.gravity = Vector3(0.08, 0.04, 0.02)
	pm.scale_min = 0.55
	pm.scale_max = 1.45

	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1, 1, 1, 0.0), Color(1.0, 0.97, 0.84, 0.85), Color(1, 1, 1, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var gtex := GradientTexture1D.new()
	gtex.gradient = grad
	pm.color_ramp = gtex

	p.process_material = pm
	parent.add_child(p)
	return p
