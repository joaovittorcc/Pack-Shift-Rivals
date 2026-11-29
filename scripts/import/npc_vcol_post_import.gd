@tool
extends EditorScenePostImport

## Ativa vertex_color_use_as_albedo nos materiais de NPCs Low-Poly Facetados
## que carregam sombreamento estilizado e AO assados no canal COLOR_0 do glTF 2.0.
func _post_import(scene: Node) -> Object:
	_apply_recursive(scene)
	return scene


func _apply_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node
		var mesh: Mesh = mi.mesh
		if mesh != null:
			for surf_idx in range(mesh.get_surface_count()):
				var arrays: Array = mesh.surface_get_arrays(surf_idx)
				if arrays.size() <= Mesh.ARRAY_COLOR or arrays[Mesh.ARRAY_COLOR] == null:
					continue
				var mat: Material = mi.get_surface_override_material(surf_idx)
				if mat == null:
					mat = mesh.surface_get_material(surf_idx)
				if mat is StandardMaterial3D:
					var std: StandardMaterial3D = mat
					std.vertex_color_use_as_albedo = true
					std.vertex_color_is_srgb = false
	for child in node.get_children():
		_apply_recursive(child)
