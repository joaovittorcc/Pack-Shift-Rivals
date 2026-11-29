class_name RivalsCafeWrapper
extends Node3D

## Wrapper modular da Loja 1 — RIVALS Café & Coleções (Rivals_Cafe.glb).
## Mantém o GLB importado intacto e adiciona colisões simplificadas, iluminação quente,
## ajuste de transparência/emissão de materiais e marcadores de gameplay/NPCs.


const SIGN_SHADER: Shader = preload("res://assets/loja/rivals_cafe_letreiro.gdshader")
const WOOD_SHADER: Shader = preload("res://assets/loja/rivals_cafe_madeira.gdshader")
const FLOOR_COLORS: Array[String] = ["985C38", "A0663C", "AA6E45", "915636", "A2653D", "A86B41"]
const PRODUCT_COLORS: Array[String] = ["D44935", "E9B83D", "359CC6", "8650B7", "3B9C7F", "C25386", "E2853B", "C8D3D1"]
const LEAF_COLORS: Array[String] = ["477443", "52853E", "739948", "365D3C"]
const FLOWER_COLORS: Array[String] = ["C34A6E", "DBA53C", "E07C50"]

# As cores são sRGB. O GLB fica intacto e cada material é reutilizado dentro da loja.
const FINISHES := {
	"madeira mel": ["A86E3E", 0.61],
	"madeira borda": ["75452E", 0.65],
	"madeira nogueira": ["573522", 0.68],
	"reboco creme": ["D9B88E", 0.91],
	"teto creme": ["B39B86", 0.87],
	"couro cereja": ["B02E40", 0.68],
	"tapete bordô": ["7D2839", 0.91],
	"tecido toldo vermelho": ["AD2637", 0.74],
	"tecido marfim": ["EFE0C5", 0.79],
	"tijolo vinho": ["733D44", 0.85],
	"metal grafite": ["34323A", 0.48],
	"latão": ["BD8741", 0.45],
	"cerâmica": ["AC6B52", 0.77],
	"terra": ["5C372B", 0.94],
}

@export var show_optional_sidewalk: bool = true:
	set(value):
		show_optional_sidewalk = value
		_apply_visibility_toggles()

@export var hide_roof_for_topdown: bool = false:
	set(value):
		hide_roof_for_topdown = value
		_apply_visibility_toggles()

@onready var _model_root: Node3D = $RivalsCafeModel
@onready var _markers_root: Node3D = $Markers
@onready var _roof_collider: CollisionShape3D = $Collisions/RoofCollider


func _ready() -> void:
	_polish_imported_materials()
	_apply_visibility_toggles()


func get_marker_node(marker_name: String) -> Marker3D:
	if _markers_root == null:
		return null
	return _markers_root.get_node_or_null(marker_name) as Marker3D


func get_marker_global_position(marker_name: String, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	var marker: Marker3D = get_marker_node(marker_name)
	if marker != null:
		return marker.global_position
	return global_position + fallback


func _apply_visibility_toggles() -> void:
	if not is_node_ready() or _model_root == null:
		return

	var stack: Array[Node] = [_model_root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is Node3D:
			var n3: Node3D = node as Node3D
			var nm: String = String(n3.name)
			if nm.begins_with("Calcada_Opicional"):
				n3.visible = show_optional_sidewalk
			elif nm.begins_with("Teto_REMOVIVEL") or nm.begins_with("Vigas_Teto"):
				n3.visible = not hide_roof_for_topdown
		for child: Node in node.get_children():
			stack.append(child)

	if _roof_collider != null:
		_roof_collider.disabled = hide_roof_for_topdown


func _polish_imported_materials() -> void:
	if _model_root == null:
		return

	var cached_materials: Dictionary = {}
	var stack: Array[Node] = [_model_root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			var mi: MeshInstance3D = node as MeshInstance3D
			if mi.mesh != null:
				var node_name: String = String(mi.name)
				for surf_idx: int in range(mi.mesh.get_surface_count()):
					var src_mat: Material = mi.get_active_material(surf_idx)
					if not (src_mat is StandardMaterial3D):
						continue
					var std_src: StandardMaterial3D = src_mat as StandardMaterial3D
					var material_name: String = std_src.resource_name
					var local_finish := node_name.get_slice("__", 0) if material_name == "Luz âmbar" else ""
					var mat_key := "%s|%s" % [material_name, local_finish]
					if not cached_materials.has(mat_key):
						cached_materials[mat_key] = _upgrade_cafe_material(std_src, node_name)
					var upgraded: Material = cached_materials[mat_key] as Material
					if upgraded != null:
						mi.set_surface_override_material(surf_idx, upgraded)
		for child: Node in node.get_children():
			stack.append(child)


func _upgrade_cafe_material(src: StandardMaterial3D, node_name: String) -> Material:
	var material_name: String = src.resource_name.to_lower()
	var object_name: String = node_name.to_lower()
	if object_name.begins_with("letreiro_exterior") or object_name.begins_with("letreiro_interno"):
		if src.albedo_texture == null:
			return null
		var lettering := ShaderMaterial.new()
		lettering.shader = SIGN_SHADER
		lettering.set_shader_parameter("artwork", src.albedo_texture)
		return lettering
	if material_name.begins_with("poster_"):
		return null

	if material_name.begins_with("assoalho_"):
		var index: int = material_name.get_slice("_", 1).to_int()
		return _wood_finish(FLOOR_COLORS[index % FLOOR_COLORS.size()], 0.52, true)
	if material_name.begins_with("madeira") and FINISHES.has(material_name):
		var wood: Array = FINISHES[material_name]
		return _wood_finish(wood[0], wood[1], false)
	var mat: StandardMaterial3D = src.duplicate() as StandardMaterial3D
	if material_name.contains("vidro"):
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = Color(0.84, 0.89, 0.90, 0.12)
		mat.roughness = 0.22
		mat.metallic = 0.0
		mat.metallic_specular = 0.22
		return mat
	if material_name in ["luz âmbar", "led vitrine", "tela azul"]:
		_apply_emissive_finish(mat, material_name, object_name)
		return mat

	var palette: Array[String] = []
	var roughness := 0.72
	if material_name.begins_with("coleção_"):
		palette = PRODUCT_COLORS
		roughness = 0.52
	elif material_name.begins_with("folha_"):
		palette = LEAF_COLORS
		roughness = 0.86
	elif material_name.begins_with("flor_"):
		palette = FLOWER_COLORS
		roughness = 0.80
	if not palette.is_empty():
		var index: int = material_name.get_slice("_", 1).to_int()
		mat.albedo_color = Color.html(palette[index % palette.size()])
		mat.roughness = roughness
		mat.metallic = 0.0
	elif FINISHES.has(material_name):
		var finish: Array = FINISHES[material_name]
		mat.albedo_color = Color.html(finish[0])
		mat.roughness = finish[1]
	else:
		return null

	if material_name == "teto creme":
		# Preenchimento difuso sob a cobertura, sem aumentar a exposição da cidade.
		mat.emission_enabled = true
		mat.emission = Color.html("B98560")
		mat.emission_energy_multiplier = 0.14
	mat.metallic_specular = 0.23
	return mat


func _wood_finish(hex: String, roughness: float, floorboards: bool) -> ShaderMaterial:
	var wood := ShaderMaterial.new()
	wood.shader = WOOD_SHADER
	wood.set_shader_parameter("timber", Color.html(hex))
	wood.set_shader_parameter("finish", roughness)
	wood.set_shader_parameter("floorboards", floorboards)
	return wood


func _apply_emissive_finish(mat: StandardMaterial3D, material_name: String, object_name: String) -> void:
	mat.emission_enabled = true
	mat.roughness = 0.65
	match material_name:
		"luz âmbar":
			var tabletop: bool = object_name.begins_with("mesa_desafio") or object_name.begins_with("booth")
			mat.albedo_color = Color.html("E9C378")
			mat.emission = Color.html("FFCA76")
			mat.emission_energy_multiplier = 0.36 if tabletop else 0.72
		"led vitrine":
			mat.albedo_color = Color.html("92C4D3")
			mat.emission = Color.html("85D9F2")
			mat.emission_energy_multiplier = 0.62
		"tela azul":
			mat.albedo_color = Color.html("354D83")
			mat.emission = Color.html("546FAD")
			mat.emission_energy_multiplier = 0.38

