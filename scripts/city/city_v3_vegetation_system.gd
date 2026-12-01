class_name CityV3VegetationSystem
extends RefCounted

## Sistema de Vegetação Cozy da Cidade V3 (G3).
## Popula calçadas, canteiros, quintal da casa e fachadas com a biblioteca própria (G2),
## usando MultiMeshInstance3D para alto desempenho e shader de vento suave nas folhas.

const WIND_SHADER_PATH: String = "res://assets/shaders/city/foliage_wind.gdshader"

const MODEL_PATHS: Dictionary = {
	"tree_oak": "res://assets/models/vegetation/tree_oak_cozy.glb",
	"tree_maple": "res://assets/models/vegetation/tree_maple_warm.glb",
	"tree_cherry": "res://assets/models/vegetation/tree_cherry_blossom.glb",
	"tree_cypress": "res://assets/models/vegetation/tree_cypress_slim.glb",
	"tree_linden": "res://assets/models/vegetation/tree_linden_canopy.glb",
	"bush_dark": "res://assets/models/vegetation/bush_round_dark.glb",
	"bush_flower": "res://assets/models/vegetation/bush_flowering_cozy.glb",
	"flower_warm": "res://assets/models/vegetation/flower_patch_warm.glb",
	"flower_lav": "res://assets/models/vegetation/flower_patch_lavender.glb",
	"grass_a": "res://assets/models/vegetation/grass_tuft_a.glb",
	"grass_b": "res://assets/models/vegetation/grass_tuft_b.glb",
	"pot_terra": "res://assets/models/vegetation/pot_terracotta_bush.glb",
	"pot_stone": "res://assets/models/vegetation/pot_stone_flowers.glb",
	"pot_wood": "res://assets/models/vegetation/pot_wood_planter.glb",
}

## Parâmetros do shader de vento por tipo de ativo (base sempre ancorada).
const WIND_PRESETS: Dictionary = {
	"tree_oak": {"strength": 0.11, "speed": 1.35, "h_start": 2.0, "h_range": 2.8},
	"tree_maple": {"strength": 0.11, "speed": 1.40, "h_start": 2.0, "h_range": 2.6},
	"tree_cherry": {"strength": 0.12, "speed": 1.45, "h_start": 1.9, "h_range": 2.5},
	"tree_cypress": {"strength": 0.10, "speed": 1.30, "h_start": 1.1, "h_range": 3.8},
	"tree_linden": {"strength": 0.10, "speed": 1.28, "h_start": 2.2, "h_range": 2.6},
	"bush_dark": {"strength": 0.052, "speed": 1.55, "h_start": 0.12, "h_range": 0.85},
	"bush_flower": {"strength": 0.055, "speed": 1.60, "h_start": 0.12, "h_range": 0.88},
	"flower_warm": {"strength": 0.048, "speed": 1.85, "h_start": 0.05, "h_range": 0.42},
	"flower_lav": {"strength": 0.055, "speed": 1.90, "h_start": 0.05, "h_range": 0.45},
	"grass_a": {"strength": 0.068, "speed": 2.05, "h_start": 0.03, "h_range": 0.36},
	"grass_b": {"strength": 0.058, "speed": 2.00, "h_start": 0.03, "h_range": 0.30},
	"pot_terra": {"strength": 0.036, "speed": 1.50, "h_start": 0.50, "h_range": 0.72},
	"pot_stone": {"strength": 0.034, "speed": 1.55, "h_start": 0.52, "h_range": 0.48},
	"pot_wood": {"strength": 0.035, "speed": 1.55, "h_start": 0.54, "h_range": 0.50},
}

## Zonas de exclusão de portas, garagens, entradas de lojas e prédios principais (x, z, w, h).
const HERO_EXCLUSION_RECTS: Array[Rect2] = [
	# Casa principal (corpo)
	Rect2(-90.8, 61.4, 16.6, 12.6),
	# Entrada e garagem da casa (mantém passagem e visão 100% livres)
	Rect2(-85.8, 49.5, 11.2, 13.5),
	# Loja 1 - Rivals Café (corpo + entrada frontal)
	Rect2(-24.8, 55.6, 17.6, 19.2),
	Rect2(-20.5, 49.5, 9.0, 7.5),
	# Loja 2 - Garagem Turbo Pro (corpo + entrada leste)
	Rect2(-71.0, -23.5, 20.5, 23.0),
	Rect2(-51.8, -16.8, 6.2, 9.6),
	# Loja 3 - Boutique Colecionador (corpo + entrada oeste)
	Rect2(52.2, -23.5, 20.5, 23.0),
	Rect2(45.6, -16.8, 6.8, 9.6),
	# Posto Octane (pátio e bombas)
	Rect2(51.5, -69.0, 38.0, 23.0),
	# Portal Sul da Praça (passagem livre da avenida até a entrada)
	Rect2(-7.0, 25.0, 14.0, 6.5),
	# Portais Leste/Oeste da Praça
	Rect2(-34.5, -7.8, 4.5, 7.6),
	Rect2(30.0, -7.8, 4.5, 7.6),
	# Portais Norte da Praça
	Rect2(-17.5, -34.5, 7.0, 4.5),
	Rect2(10.5, -34.5, 7.0, 4.5),
]

static var _wind_shader: Shader = null


static func populate(
	parent: Node3D,
	city_root: Node3D,
	manifest: Dictionary,
	ground_space: PhysicsDirectSpaceState3D,
	skip_plaza_lot: bool,
	skip_rects: Array[Rect2]
) -> Dictionary:
	# Vegetação V2 (posições fixas por regra, modelos KayKit/MegaKit): substitui o sorteio antigo.
	if CityV3VegetationV2.available():
		if _wind_shader == null and ResourceLoader.exists(WIND_SHADER_PATH):
			_wind_shader = load(WIND_SHADER_PATH) as Shader
		var v2: Dictionary = CityV3VegetationV2.build(parent, ground_space)
		_apply_wind_to_plaza_v4(city_root)
		return v2

	var veg_root := Node3D.new()
	veg_root.name = "CityCozyVegetation"
	parent.add_child(veg_root)

	if _wind_shader == null and ResourceLoader.exists(WIND_SHADER_PATH):
		_wind_shader = load(WIND_SHADER_PATH) as Shader

	var building_rects: Array[Rect2] = _extract_building_rects(manifest)
	var buckets: Dictionary = {}
	for key: String in MODEL_PATHS.keys():
		buckets[key] = []

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261130

	var ctx := {
		"buckets": buckets,
		"building_rects": building_rects,
		"skip_plaza_lot": skip_plaza_lot,
		"skip_rects": skip_rects,
		"ground_space": ground_space,
		"rng": rng,
		"placed_trees": [], # Array[Vector2] para manter espaçamento confortável
	}

	_populate_avenue_and_streets(ctx)
	_populate_house_yard_and_garden(ctx)
	_populate_shop_and_building_facades(ctx, manifest)
	_populate_outer_blocks_and_green_corners(ctx)

	var total_instances: int = 0
	var multimesh_count: int = 0
	for key: String in MODEL_PATHS.keys():
		var xforms: Array = buckets[key] as Array
		if xforms.is_empty():
			continue
		var mmi: MultiMeshInstance3D = _build_multimesh_batch(key, xforms)
		if mmi != null:
			veg_root.add_child(mmi)
			total_instances += xforms.size()
			multimesh_count += 1

	# Aplica vento suave também nas copas e flores da Praça V4
	_apply_wind_to_plaza_v4(city_root)

	return {
		"root": veg_root,
		"instances": total_instances,
		"batches": multimesh_count,
	}


# --- 1. CALÇADAS DA AVENIDA E RUAS PRINCIPAIS ---

static func _populate_avenue_and_streets(ctx: Dictionary) -> void:
	var rng: RandomNumberGenerator = ctx["rng"]

	# Avenida Principal — Lado Sul (calçada em frente à Casa, Rivals Café e Bar Rota 88;
	# nenhuma árvore cobre fachadas/letreiros das lojas ou o corredor visual da avenida)
	var south_ave_trees: Array[Array] = [
		["tree_oak", -93.0, 51.4, 0.94],
		["tree_linden", -70.2, 51.3, 0.96],
		["tree_maple", -53.5, 51.4, 0.90],
		["tree_cherry", -1.8, 51.3, 0.92],
		["tree_linden", 13.5, 51.3, 0.96],
		["tree_oak", 29.0, 51.3, 0.95],
		["tree_linden", 79.5, 51.4, 0.95],
		["tree_oak", 93.0, 51.5, 0.94],
	]
	for t: Array in south_ave_trees:
		_try_place_tree_with_base(ctx, str(t[0]), float(t[1]), float(t[2]), float(t[3]))

	# Avenida Principal — Lado Norte (livres dos postes em ±25.5 e do rival Lucas em -12.0, 28.0)
	var north_ave_trees: Array[Array] = [
		["tree_linden", -91.0, 28.8, 0.96],
		["tree_maple", -74.5, 28.8, 0.92],
		["tree_oak", -52.5, 28.8, 0.95],
		["tree_linden", -29.8, 28.9, 0.92],
		["tree_cherry", -16.8, 28.9, 0.90],
		["tree_cherry", 16.8, 28.9, 0.90],
		["tree_linden", 29.8, 28.9, 0.92],
		["tree_oak", 52.5, 28.8, 0.95],
		["tree_maple", 74.5, 28.8, 0.92],
		["tree_linden", 91.0, 28.8, 0.96],
	]
	for t: Array in north_ave_trees:
		_try_place_tree_with_base(ctx, str(t[0]), float(t[1]), float(t[2]), float(t[3]))

	# Ruas Oeste e Leste da Praça (ciprestes afastados das fachadas da Turbo Pro e Boutique!)
	var side_street_trees: Array[Array] = [
		["tree_cypress", -47.6, 22.5, 0.92],
		["tree_oak", -47.6, 8.5, 0.88],
		["tree_cypress", -47.6, 0.8, 0.88],
		["tree_cypress", -47.6, -24.5, 0.90],
		["tree_maple", -47.6, -30.5, 0.88],

		["tree_cypress", 47.6, 22.5, 0.92],
		["tree_oak", 47.6, 8.5, 0.88],
		["tree_cypress", 47.6, 0.8, 0.88],
		["tree_cypress", 47.6, -24.5, 0.90],
		["tree_cherry", 47.6, -30.5, 0.90],

		# Calçadas externas das ruas norte/sul em direção aos bairros
		["tree_linden", -47.6, 66.0, 0.92],
		["tree_oak", -47.6, 84.0, 0.94],
		["tree_linden", 47.6, 84.0, 0.94],
		["tree_oak", -32.8, 66.0, 0.90],
		["tree_maple", -32.8, 84.0, 0.92],
		["tree_oak", 32.8, 66.0, 0.90],
		["tree_linden", 32.8, 84.0, 0.92],
	]
	for t: Array in side_street_trees:
		_try_place_tree_with_base(ctx, str(t[0]), float(t[1]), float(t[2]), float(t[3]))

	# Rua Norte (Z = -47.4, frente dos quarteirões do norte)
	var north_street_trees: Array[Array] = [
		["tree_oak", -90.0, -47.4, 0.95],
		["tree_maple", -70.0, -47.4, 0.92],
		["tree_cypress", -50.0, -47.4, 0.94],
		["tree_linden", -26.0, -47.4, 0.95],
		["tree_oak", -4.0, -47.4, 0.96],
		["tree_cherry", 16.0, -47.4, 0.92],
		["tree_linden", 32.0, -47.4, 0.94],
		["tree_cypress", 48.0, -47.4, 0.92],
		["tree_oak", 92.0, -47.4, 0.95],
	]
	for t: Array in north_street_trees:
		_try_place_tree_with_base(ctx, str(t[0]), float(t[1]), float(t[2]), float(t[3]))

	# Canteiros floridos e arbustos nos cantos verdes da avenida (livres de cruzamentos, placas e fachadas)
	var ave_beds: Array[Array] = [
		[-88.5, 51.8], [-64.0, 51.6], [-49.5, 52.0], [-28.8, 52.4],
		[-3.2, 51.8], [6.5, 51.8], [22.0, 51.8], [36.5, 52.0],
		[84.5, 51.8], [-82.0, 28.4], [-62.0, 28.4], [62.0, 28.4], [82.0, 28.4],
	]
	for i: int in range(ave_beds.size()):
		var bx: float = float(ave_beds[i][0])
		var bz: float = float(ave_beds[i][1])
		var bkey: String = "bush_flower" if i % 2 == 0 else "bush_dark"
		if _try_add(ctx, bkey, bx, bz, rng.randf_range(0.0, TAU), rng.randf_range(0.72, 0.92), 0.7):
			_try_add(ctx, "flower_warm" if i % 3 != 0 else "flower_lav",
				bx + 1.15, bz + 0.15, rng.randf_range(0.0, TAU), rng.randf_range(0.85, 1.05), 0.45)
			_try_add(ctx, "grass_a" if i % 2 == 0 else "grass_b",
				bx - 0.95, bz - 0.10, rng.randf_range(0.0, TAU), rng.randf_range(0.95, 1.2), 0.35)


# --- 2. QUINTAL E JARDIM DA CASA PRINCIPAL ---

static func _populate_house_yard_and_garden(ctx: Dictionary) -> void:
	var rng: RandomNumberGenerator = ctx["rng"]

	# Vasos acolhedores ladeando a entrada da Casa (sem bloquear a porta em -83.0, 61.7)
	_try_add(ctx, "pot_terra", -85.1, 61.1, 0.3, 0.90, 0.28, true)
	_try_add(ctx, "pot_terra", -81.1, 61.1, 1.8, 0.90, 0.28, true)
	_try_add(ctx, "pot_stone", -75.2, 61.0, 0.0, 0.95, 0.32, true)
	_try_add(ctx, "pot_wood", -88.2, 60.8, 0.0, 0.92, 0.40, true)

	# Jardim frontal-oeste da casa (X: -94.5..-86.8, Z: 54.0..60.8)
	_try_place_tree_with_base(ctx, "tree_cherry", -93.6, 56.8, 0.86)
	for pt: Array in [
		["bush_flower", -92.0, 59.4, 0.85],
		["bush_dark", -90.2, 56.2, 0.82],
		["bush_flower", -87.4, 57.6, 0.78],
		["flower_warm", -88.8, 59.5, 1.05],
		["flower_lav", -91.4, 57.6, 1.00],
		["flower_warm", -87.2, 55.4, 0.95],
		["grass_a", -89.8, 58.2, 1.15],
		["grass_b", -93.2, 59.0, 1.10],
		["grass_a", -86.9, 59.2, 1.05],
	]:
		_try_add(ctx, str(pt[0]), float(pt[1]), float(pt[2]), rng.randf_range(0.0, TAU), float(pt[3]), 0.35)

	# Lateral oeste da casa (corredor verde entre a casa e a rua oeste)
	for z_pos: float in [63.5, 67.5, 71.5, 75.0]:
		_try_add(ctx, "tree_cypress" if int(z_pos) % 2 == 1 else "bush_dark", -94.2, z_pos, rng.randf_range(0.0, TAU), 0.86, 0.55)
		_try_add(ctx, "flower_lav" if int(z_pos) % 2 == 0 else "grass_a", -92.6, z_pos + 0.8, rng.randf_range(0.0, TAU), 1.05, 0.35)

	# Quintal nos fundos da casa (faixa verde entre a casa Z~74 e o prédio de trás Z~78)
	for i: int in range(7):
		var qx: float = -92.5 + float(i) * 3.1
		var qz: float = 75.6 + rng.randf_range(-0.4, 0.5)
		var qkey: String = "bush_flower" if i % 2 == 0 else "bush_dark"
		_try_add(ctx, qkey, qx, qz, rng.randf_range(0.0, TAU), rng.randf_range(0.76, 0.92), 0.45)
		_try_add(ctx, "flower_warm" if i % 2 == 0 else "flower_lav", qx + 1.1, qz - 0.3, rng.randf_range(0.0, TAU), 0.95, 0.30)
		_try_add(ctx, "grass_b" if i % 2 == 0 else "grass_a", qx - 0.8, qz + 0.3, rng.randf_range(0.0, TAU), 1.10, 0.25)

	# Lateral leste e canteiro junto à entrada da casa (X: -73.0..-67.5, Z: 54.0..68.0)
	# (Mantém o beco da caçamba em -73.8, 71.0 desimpedido e enquadra bem a câmera 06_casa_quintal)
	_try_place_tree_with_base(ctx, "tree_maple", -70.0, 62.5, 0.86)
	for pt: Array in [
		["bush_flower", -72.2, 56.5, 0.84],
		["bush_dark", -71.8, 59.5, 0.82],
		["flower_warm", -72.8, 58.0, 1.00],
		["flower_lav", -70.6, 57.2, 0.95],
		["grass_a", -73.0, 55.4, 1.12],
		["grass_b", -71.2, 60.8, 1.08],
		["grass_a", -69.5, 58.8, 1.10],
	]:
		_try_add(ctx, str(pt[0]), float(pt[1]), float(pt[2]), rng.randf_range(0.0, TAU), float(pt[3]), 0.35)


# --- 3. FACHADAS DE LOJAS E PRÉDIOS ---

static func _populate_shop_and_building_facades(ctx: Dictionary, manifest: Dictionary) -> void:
	var rng: RandomNumberGenerator = ctx["rng"]

	# Fachada Loja 1 — Rivals Café (floreiras e vasos nas extremidades externas da calçada, porta livre)
	_try_add(ctx, "pot_wood", -25.8, 53.8, 0.0, 0.95, 0.35, true)
	_try_add(ctx, "pot_terra", -8.8, 54.4, 0.6, 0.95, 0.30, true)
	_try_add(ctx, "pot_stone", -25.4, 51.8, 0.0, 0.88, 0.30, true)

	# Fachada Loja 2 — Garagem Turbo Pro (porta em -51.1, -12.0 livre!)
	_try_add(ctx, "pot_wood", -49.5, -18.8, PI * 0.5, 0.95, 0.35, true)
	_try_add(ctx, "pot_wood", -49.5, -5.2, PI * 0.5, 0.95, 0.35, true)
	_try_add(ctx, "pot_stone", -49.2, -16.8, 0.0, 0.86, 0.30, true)
	_try_add(ctx, "pot_stone", -49.2, -7.2, 0.0, 0.86, 0.30, true)

	# Fachada Loja 3 — a Rivals Shop traz floreiras e balizadores no próprio modelo (CityV3RivalsShop).

	# Entorno do Bar Rota 88 (fora do BAR_V2_RECT, nas quinas da calçada)
	_try_add(ctx, "pot_terra", 46.2, 53.5, 0.4, 0.96, 0.30)
	_try_add(ctx, "pot_wood", 75.8, 53.2, 0.0, 0.95, 0.35)

	# Vasos, floreiras e arbustos rentes às fachadas dos 24 prédios secundários do bairro
	if not manifest.has("building_colliders") or not (manifest["building_colliders"] is Array):
		return
	var colliders: Array = manifest["building_colliders"] as Array
	for idx: int in range(colliders.size()):
		var entry: Variant = colliders[idx]
		if not (entry is Dictionary):
			continue
		var d: Dictionary = entry as Dictionary
		var c: Array = d.get("center", [0.0, 0.0, 0.0])
		var s: Array = d.get("size", [10.0, 10.0, 10.0])
		var cx: float = float(c[0])
		var cz: float = float(c[2])
		var sx: float = float(s[0])
		var sz: float = float(s[2])

		# Escolhe a face voltada para a rua mais próxima (Norte/Sul)
		var face_south: bool = cz > 0.0
		var z_face: float = cz - sz * 0.5 - 0.85 if face_south else cz + sz * 0.5 + 0.85
		var yaw: float = 0.0 if face_south else PI

		var pot_key: String = "pot_wood" if idx % 3 == 0 else ("pot_stone" if idx % 3 == 1 else "pot_terra")
		var x_off: float = clampf(sx * 0.32, 3.2, 7.2)
		_try_add(ctx, pot_key, cx - x_off, z_face, yaw, 0.94, 0.35)
		_try_add(ctx, pot_key, cx + x_off, z_face, yaw, 0.94, 0.35)

		# Arbusto + grama no canto lateral do prédio
		var corner_x: float = cx + (sx * 0.5 + 1.15) * (1.0 if idx % 2 == 0 else -1.0)
		var corner_z: float = cz - sz * 0.5 + 1.2 if face_south else cz + sz * 0.5 - 1.2
		if _try_add(ctx, "bush_flower" if idx % 2 == 0 else "bush_dark", corner_x, corner_z, rng.randf_range(0.0, TAU), rng.randf_range(0.80, 0.98), 0.55):
			_try_add(ctx, "grass_a" if idx % 2 == 0 else "grass_b", corner_x + 0.65, corner_z + 0.65, rng.randf_range(0.0, TAU), 1.1, 0.30)


# --- 4. QUARTEIRÕES EXTERNOS, PERÍMETRO E CANTOS VERDES ---

static func _populate_outer_blocks_and_green_corners(ctx: Dictionary) -> void:
	var rng: RandomNumberGenerator = ctx["rng"]
	var tree_pool: Array[String] = ["tree_oak", "tree_linden", "tree_maple", "tree_cypress", "tree_oak", "tree_cherry"]

	# Faixas arborizadas ao longo do anel externo (borda interna do loop X=±96.2 e Z=±96.2)
	for i: int in range(11):
		var coord: float = -90.0 + float(i) * 18.0
		var k1: String = tree_pool[i % tree_pool.size()]
		var k2: String = tree_pool[(i + 2) % tree_pool.size()]
		_try_place_tree_with_base(ctx, k1, -96.2, coord, rng.randf_range(0.92, 1.12))
		_try_place_tree_with_base(ctx, k2, 96.2, coord, rng.randf_range(0.92, 1.12))
		_try_place_tree_with_base(ctx, k2, coord, -96.2, rng.randf_range(0.92, 1.12))
		_try_place_tree_with_base(ctx, k1, coord, 96.2, rng.randf_range(0.92, 1.12))

	# Pátios internos e cantos entre prédios nos quarteirões (evita grandes vazios de concreto)
	var courtyard_spots: Array[Array] = [
		[-30.0, 74.0], [-2.0, 74.0], [31.0, 74.0], [31.0, 56.0],
		[-70.0, 4.0], [-70.0, 22.0], [72.0, 4.0], [72.0, 22.0],
		[-72.0, -72.0], [-36.0, -72.0], [0.0, -72.0], [34.0, -72.0], [72.0, -74.0],
		[-4.0, 56.0], [2.5, 56.5], [35.0, 56.5],
	]
	for idx: int in range(courtyard_spots.size()):
		var sx: float = float(courtyard_spots[idx][0])
		var sz: float = float(courtyard_spots[idx][1])
		var tk: String = tree_pool[(idx + 1) % tree_pool.size()]
		if _try_place_tree_with_base(ctx, tk, sx, sz, rng.randf_range(0.88, 1.06)):
			_try_add(ctx, "bush_flower" if idx % 2 == 0 else "bush_dark",
				sx + rng.randf_range(-2.2, 2.2), sz + rng.randf_range(-2.2, 2.2),
				rng.randf_range(0.0, TAU), rng.randf_range(0.82, 1.02), 0.55)
			_try_add(ctx, "flower_warm" if idx % 2 == 0 else "flower_lav",
				sx + rng.randf_range(-2.6, 2.6), sz + rng.randf_range(-2.6, 2.6),
				rng.randf_range(0.0, TAU), rng.randf_range(0.90, 1.15), 0.40)

	# Tufos de grama espalhados discretamente nos canteiros/beiras de calçada fora das pistas
	for g_i: int in range(64):
		var gx: float = rng.randf_range(-95.0, 95.0)
		var gz: float = rng.randf_range(-95.0, 95.0)
		var gkey: String = "grass_a" if g_i % 2 == 0 else "grass_b"
		_try_add(ctx, gkey, gx, gz, rng.randf_range(0.0, TAU), rng.randf_range(0.90, 1.35), 0.45)


# --- HELPERS DE POSICIONAMENTO SEGURO & MULTIMESH ---

static func _try_place_tree_with_base(ctx: Dictionary, tree_key: String, x: float, z: float, scale_f: float) -> bool:
	var rng: RandomNumberGenerator = ctx["rng"]
	# Evita árvores coladas umas nas outras (< 5.2 m)
	var p2 := Vector2(x, z)
	for other: Vector2 in (ctx["placed_trees"] as Array):
		if other.distance_to(p2) < 5.2:
			return false
	if not _try_add(ctx, tree_key, x, z, rng.randf_range(0.0, TAU), scale_f, 1.15):
		return false
	(ctx["placed_trees"] as Array).append(p2)
	# Tufinhos de grama e flores na base do tronco (dá acabamento vivo no encontro com o piso)
	var n_tufts: int = 2
	for k: int in range(n_tufts):
		var ang: float = rng.randf_range(0.0, TAU)
		var dist: float = rng.randf_range(0.55, 0.92)
		_try_add(ctx, "grass_a" if k == 0 else "grass_b",
			x + cos(ang) * dist, z + sin(ang) * dist,
			rng.randf_range(0.0, TAU), rng.randf_range(0.85, 1.15), 0.25, true)
	return true


static func _try_add(
	ctx: Dictionary,
	key: String,
	x: float,
	z: float,
	yaw: float,
	scale_f: float,
	radius: float,
	allow_near_hero: bool = false
) -> bool:
	if not (ctx["buckets"] as Dictionary).has(key):
		return false
	if not _is_spot_clear(ctx, x, z, radius, allow_near_hero):
		return false
	var y: float = _snap_ground_y(ctx["ground_space"] as PhysicsDirectSpaceState3D, x, z)
	var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale_f)
	var xf := Transform3D(basis, Vector3(x, y, z))
	(ctx["buckets"][key] as Array).append(xf)
	return true


static func _is_spot_clear(ctx: Dictionary, x: float, z: float, radius: float, allow_near_hero: bool) -> bool:
	# Limite do bairro
	if absf(x) > 97.6 or absf(z) > 97.6:
		return false
	# Corredores de ruas e faixas de tráfego (nunca colocar vegetação no asfalto!)
	if z > 30.2 - radius and z < 49.8 + radius:
		return false
	if x > -45.8 - radius and x < -34.2 + radius:
		return false
	if x > 34.2 - radius and x < 45.8 + radius:
		return false
	if z > -45.8 - radius and z < -34.2 + radius:
		return false

	var pt := Vector2(x, z)
	# Praça Central V4 tem vegetação própria
	if bool(ctx["skip_plaza_lot"]):
		if CityHubV3Controller.PLAZA_LOT_RECT.grow(radius * 0.5).has_point(pt):
			return false
	# Áreas reservadas (ex.: Bar Rota 88 V2)
	for sr: Rect2 in (ctx["skip_rects"] as Array[Rect2]):
		if sr.grow(radius * 0.4).has_point(pt):
			return false
	# Zonas de prédios principais e entradas
	if not allow_near_hero:
		for hr: Rect2 in HERO_EXCLUSION_RECTS:
			if hr.grow(radius * 0.4).has_point(pt):
				return false
	# Colisores dos 24 prédios secundários do manifest
	var b_pad: float = radius * 0.65 if not allow_near_hero else 0.15
	for br: Rect2 in (ctx["building_rects"] as Array[Rect2]):
		if br.grow(b_pad).has_point(pt):
			return false
	return true


static func _snap_ground_y(space: PhysicsDirectSpaceState3D, x: float, z: float) -> float:
	if space == null:
		return 0.24
	var ray := PhysicsRayQueryParameters3D.create(Vector3(x, 2.2, z), Vector3(x, -0.5, z))
	var hit: Dictionary = space.intersect_ray(ray)
	if not hit.is_empty():
		var col_node: Node = hit.get("collider") as Node
		var cname: String = str(col_node.name) if col_node != null else ""
		var gy: float = (hit["position"] as Vector3).y
		if not cname.contains("Veiculos") and not cname.contains("Building") and gy >= 0.02 and gy <= 0.65:
			return gy
	return 0.24


static func _extract_building_rects(manifest: Dictionary) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if not manifest.has("building_colliders") or not (manifest["building_colliders"] is Array):
		return rects
	for entry: Variant in (manifest["building_colliders"] as Array):
		if not (entry is Dictionary):
			continue
		var d: Dictionary = entry as Dictionary
		var c: Array = d.get("center", [0.0, 0.0, 0.0])
		var s: Array = d.get("size", [10.0, 10.0, 10.0])
		var cx: float = float(c[0])
		var cz: float = float(c[2])
		var sx: float = float(s[0])
		var sz: float = float(s[2])
		rects.append(Rect2(cx - sx * 0.5, cz - sz * 0.5, sx, sz))
	return rects


static func _build_multimesh_batch(key: String, xforms: Array) -> MultiMeshInstance3D:
	var path: String = str(MODEL_PATHS.get(key, ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return null
	var tmp: Node = packed.instantiate()
	var src_mesh: Mesh = _find_first_mesh(tmp)
	if src_mesh == null:
		tmp.free()
		return null

	# Clona a malha para injetar shader de vento apenas nas superfícies de folhagem/flor/grama
	var mesh_copy: Mesh = src_mesh.duplicate() as Mesh
	tmp.free()
	var preset: Dictionary = WIND_PRESETS.get(key, {"strength": 0.08, "speed": 1.4, "h_start": 0.15, "h_range": 1.5})

	for s_idx: int in range(mesh_copy.get_surface_count()):
		var src_mat: Material = mesh_copy.surface_get_material(s_idx)
		if not (src_mat is StandardMaterial3D):
			continue
		var sm: StandardMaterial3D = src_mat as StandardMaterial3D
		var mname: String = sm.resource_name.to_lower()
		var is_wind_part: bool = (
			"leaf" in mname or "blossom" in mname or "flower" in mname or "grass" in mname
		)
		if is_wind_part and _wind_shader != null and DisplayServer.get_name() != "headless":
			mesh_copy.surface_set_material(s_idx, _make_wind_material(sm, preset))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh_copy
	mm.instance_count = xforms.size()
	for i: int in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i] as Transform3D)

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "MM_%s" % key
	mmi.multimesh = mm
	# Sombras direcionais nas árvores; arbustos/vasos/flores/gramas usam SSAO (ganho alto de FPS sem perda visual)
	if key.begins_with("tree"):
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mmi.visibility_range_end = 195.0
	elif key.begins_with("bush"):
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 120.0
	elif key.begins_with("pot"):
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 105.0
	else:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 82.0
	return mmi


static func _make_wind_material(src: StandardMaterial3D, preset: Dictionary) -> ShaderMaterial:
	var smat := ShaderMaterial.new()
	smat.shader = _wind_shader
	var col: Color = src.albedo_color
	var lname: String = src.resource_name.to_lower()
	var is_pink: bool = "cherry" in lname or "cerejeira" in lname or "blossom" in lname
	if is_pink:
		# Aprofunda levemente o rosa das cerejeiras para não lavar sob sol forte de manhã/tarde.
		col = Color(col.r * 0.86, col.g * 0.74, col.b * 0.80, col.a)
	smat.set_shader_parameter("albedo_color", col)
	smat.set_shader_parameter("roughness", clampf(src.roughness, 0.78, 0.95))
	# Subsurface/backlight acolhedor para folhas e flores sob sol baixo de fim de tarde
	var bl := Color(
		clampf(col.r * 1.35 + 0.05, 0.0, 1.0),
		clampf(col.g * 1.28 + 0.04, 0.0, 1.0),
		clampf(col.b * 0.88 + 0.02, 0.0, 1.0)
	)
	smat.set_shader_parameter("backlight_color", bl)
	smat.set_shader_parameter("backlight_strength", 0.13 if is_pink else 0.24)
	smat.set_shader_parameter("sway_strength", float(preset["strength"]))
	smat.set_shader_parameter("sway_speed", float(preset["speed"]))
	smat.set_shader_parameter("height_start", float(preset["h_start"]))
	smat.set_shader_parameter("height_range", float(preset["h_range"]))
	smat.set_shader_parameter("color_variation", 0.065)
	return smat


static func _find_first_mesh(node: Node) -> Mesh:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return (node as MeshInstance3D).mesh
	for child: Node in node.get_children():
		var found: Mesh = _find_first_mesh(child)
		if found != null:
			return found
	return null


static func _apply_wind_to_plaza_v4(city_root: Node3D) -> void:
	if city_root == null or _wind_shader == null or DisplayServer.get_name() == "headless":
		return
	var praca: Node = city_root.find_child("PracaV4", true, false)
	if praca == null:
		return
	var veg_mi: MeshInstance3D = praca.find_child("PV4_10_VEGETACAO", true, false) as MeshInstance3D
	if veg_mi == null or veg_mi.mesh == null:
		return
	var plaza_preset := {"strength": 0.065, "speed": 1.38, "h_start": 0.48, "h_range": 3.4}
	for s_idx: int in range(veg_mi.mesh.get_surface_count()):
		var cur_mat: Material = veg_mi.get_active_material(s_idx)
		if not (cur_mat is StandardMaterial3D):
			continue
		var sm: StandardMaterial3D = cur_mat as StandardMaterial3D
		var lname: String = sm.resource_name.to_lower()
		if "copa" in lname or "arbusto" in lname or "flor" in lname:
			var wm: ShaderMaterial = _make_wind_material(sm, plaza_preset)
			wm.set_shader_parameter("color_variation", 0.02)
			veg_mi.set_surface_override_material(s_idx, wm)
