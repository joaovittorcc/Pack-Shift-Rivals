class_name CityV3VegetationV2
extends RefCounted
## Vegetação V2 da cidade: lê as posições fixas de data/city/vegetacao_v2.json
## (geradas por tools/gerar_plano_vegetacao.py) e monta um MultiMesh por modelo.
## Modelos CC0: KayKit Forest Nature Pack (Kay Lousberg) e Stylized Nature MegaKit (Quaternius).

const PLAN_PATH: String = "res://data/city/vegetacao_v2.json"
const SHADER_PATH: String = "res://assets/shaders/city/foliage_wind_tex.gdshader"
const KAY: String = "res://assets/models/vegetation/kaykit/"
const MEGA: String = "res://assets/models/vegetation/megakit/"
const KAY_TINT := Color(0.80, 0.86, 0.74)
const STREET: String = "res://assets/models/vegetation/street/"

## chave -> [caminho, altura do modelo (m), tinta, sombra]
const MODELS: Dictionary = {
	"tree_round_b": [KAY + "Tree_1_B_Color1.gltf", 4.93, KAY_TINT, true],
	"tree_round_c": [KAY + "Tree_1_C_Color1.gltf", 7.81, KAY_TINT, true],
	"tree_square_c": [KAY + "Tree_2_C_Color1.gltf", 6.92, KAY_TINT, true],
	"tree_square_e": [KAY + "Tree_2_E_Color1.gltf", 8.79, KAY_TINT, true],
	"tree_pine_a": [KAY + "Tree_4_A_Color1.gltf", 5.27, KAY_TINT, true],
	"tree_pine_b": [KAY + "Tree_4_B_Color1.gltf", 6.94, KAY_TINT, true],
	"bush_round": [KAY + "Bush_3_A_Color1.gltf", 0.49, KAY_TINT, false],
	"tree_red": [MEGA + "TwistedTree_1.gltf", 16.73, Color(0.92, 0.86, 0.86), true],
	"bush_flowers": [MEGA + "Bush_Common_Flowers.gltf", 1.58, Color(0.92, 0.95, 0.9), false],
	"flower_pink": [MEGA + "Flower_3_Group.gltf", 2.05, Color(0.95, 0.95, 0.95), false],
	"flower_yellow": [MEGA + "Flower_4_Group.gltf", 2.49, Color(0.95, 0.95, 0.95), false],
	"fern": [MEGA + "Fern_1.gltf", 0.84, Color(0.86, 0.92, 0.82), false],
	"pot_flowers": ["res://assets/models/vegetation/pot_stone_flowers.glb", 0.0, Color(1, 1, 1), false],
	# Árvores finas de calçada (modelos próprios, 2026-12-03)
	"rua_redonda": [STREET + "arvore_rua_redonda.glb", 4.4, Color(1, 1, 1), true],
	"rua_coluna": [STREET + "arvore_rua_coluna.glb", 4.6, Color(1, 1, 1), true],
	"rua_conica": [STREET + "arvore_rua_conica.glb", 4.5, Color(1, 1, 1), true],
	"rua_vermelha": [STREET + "arvore_rua_vermelha.glb", 4.4, Color(1, 1, 1), true],
}

static var _shader: Shader


static func available() -> bool:
	return FileAccess.file_exists(PLAN_PATH)


static func build(parent: Node3D, ground_space: PhysicsDirectSpaceState3D) -> Dictionary:
	var root := Node3D.new()
	root.name = "CityVegetationV2"
	parent.add_child(root)
	var f := FileAccess.open(PLAN_PATH, FileAccess.READ)
	if f == null:
		return {"root": root, "instances": 0, "batches": 0}
	var data: Variant = JSON.parse_string(f.get_as_text())
	if not (data is Dictionary):
		return {"root": root, "instances": 0, "batches": 0}
	if _shader == null and ResourceLoader.exists(SHADER_PATH):
		_shader = load(SHADER_PATH) as Shader
	var buckets: Dictionary = {}
	for it: Variant in (data as Dictionary).get("itens", []):
		var d: Dictionary = it as Dictionary
		var key: String = str(d["m"])
		var x: float = float(d["x"])
		var z: float = float(d["z"])
		var y: float = CityV3VegetationSystem._snap_ground_y(ground_space, x, z)
		var basis := Basis(Vector3.UP, float(d["yaw"])).scaled(Vector3.ONE * float(d["s"]))
		if not buckets.has(key):
			buckets[key] = []
		(buckets[key] as Array).append(Transform3D(basis, Vector3(x, y, z)))
	var total: int = 0
	var batches: int = 0
	for key: String in buckets.keys():
		var xforms: Array = buckets[key]
		var mmi: MultiMeshInstance3D = _pit_batch(xforms) if key == "pit" else _model_batch(key, xforms)
		if mmi == null:
			continue
		root.add_child(mmi)
		total += xforms.size()
		batches += 1
	return {"root": root, "instances": total, "batches": batches}


static func _model_batch(key: String, xforms: Array) -> MultiMeshInstance3D:
	if not MODELS.has(key):
		return null
	var spec: Array = MODELS[key]
	var path: String = str(spec[0])
	if not ResourceLoader.exists(path):
		return null
	var tmp: Node = (load(path) as PackedScene).instantiate()
	var src: Mesh = CityV3VegetationSystem._find_first_mesh(tmp)
	tmp.free()
	if src == null:
		return null
	var mesh: Mesh = src.duplicate() as Mesh
	var h: float = float(spec[1])
	var textured: bool = DisplayServer.get_name() != "headless" and _shader != null and h > 0.0
	for s: int in range(mesh.get_surface_count()):
		var m: Material = mesh.surface_get_material(s)
		if not textured or not (m is StandardMaterial3D):
			continue
		var sm: StandardMaterial3D = m as StandardMaterial3D
		var mat := ShaderMaterial.new()
		mat.shader = _shader
		mat.set_shader_parameter("albedo_tex", sm.albedo_texture)
		mat.set_shader_parameter("use_texture", sm.albedo_texture != null)
		var tint: Color = spec[2]
		mat.set_shader_parameter("tint", Color(tint.r * sm.albedo_color.r, tint.g * sm.albedo_color.g, tint.b * sm.albedo_color.b))
		var lname: String = sm.resource_name.to_lower()
		var cut: bool = sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or "leaves" in lname or "flowers" in lname
		mat.set_shader_parameter("alpha_cut", 0.5 if cut else 0.0)
		var tree: bool = key.begins_with("tree") or key.begins_with("rua_")
		mat.set_shader_parameter("height_start", h * (0.42 if tree else 0.2))
		mat.set_shader_parameter("height_range", h * 0.6)
		mat.set_shader_parameter("sway_strength", 0.07 if tree else 0.04)
		mat.set_shader_parameter("sway_speed", 1.3 if tree else 1.8)
		mesh.surface_set_material(s, mat)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i: int in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i] as Transform3D)
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "MM2_%s" % key
	mmi.multimesh = mm
	var shadow: bool = bool(spec[3])
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 200.0 if (key.begins_with("tree") or key.begins_with("rua_")) else 95.0
	return mmi


## Canteiro de terra quadrado (1,2 m) na base de cada árvore de rua.
static func _pit_batch(xforms: Array) -> MultiMeshInstance3D:
	var soil := BoxMesh.new()
	soil.size = Vector3(1.2, 0.05, 1.2)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.17, 0.11, 0.07)
	sm.roughness = 0.95
	soil.material = sm
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = soil
	mm.instance_count = xforms.size()
	for i: int in range(xforms.size()):
		var t: Transform3D = xforms[i]
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, t.origin + Vector3(0, 0.01, 0)))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "MM2_canteiros"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = 120.0
	return mmi
