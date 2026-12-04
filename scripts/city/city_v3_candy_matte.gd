extends RefCounted
## Visual "fosco candy" da cidade (2026-12-03): tudo fosco (sem brilho plástico) e cores vivas tipo bala.
## Passa uma vez por todos os materiais da cidade depois de montada:
##   - aspereza mínima alta e especular baixo (fosco);
##   - cores já saturadas ficam mais vivas; cinzas e neutros (chão, concreto) ficam como estão.
## Não mexe em vidro, água, transparentes, emissivos (letreiros, lâmpadas, janelas acesas) nem personagens.

const MIN_ROUGHNESS: float = 0.86
const SPECULAR: float = 0.28
const SAT_GAIN: float = 1.28
const SAT_MIN: float = 0.16
const SKIP_WORDS: Array[String] = ["asphalt", "glass", "vidro", "water", "agua", "água", "window", "janela", "lamp", "neon", "screen", "tela", "led", "emiss"]

static var _cache: Dictionary = {}


static func apply(root: Node) -> int:
	_cache.clear()
	var count: int = _walk(root)
	_cache.clear()
	return count


static func _walk(node: Node) -> int:
	var n: int = 0
	if node is Skeleton3D:
		return 0
	if node is MeshInstance3D:
		n += _apply_mesh_instance(node as MeshInstance3D)
	elif node is MultiMeshInstance3D:
		n += _apply_multimesh(node as MultiMeshInstance3D)
	for c: Node in node.get_children():
		n += _walk(c)
	return n


static func _apply_mesh_instance(mi: MeshInstance3D) -> int:
	if mi.mesh == null or mi.skin != null:
		return 0
	var n: int = 0
	for s: int in range(mi.mesh.get_surface_count()):
		var src: Material = mi.get_active_material(s)
		var out: Material = _converted(src)
		if out != src:
			mi.set_surface_override_material(s, out)
			n += 1
	return n


static func _apply_multimesh(mmi: MultiMeshInstance3D) -> int:
	if mmi.multimesh == null or mmi.multimesh.mesh == null or not (mmi.multimesh.mesh is ArrayMesh):
		return 0
	var mesh: ArrayMesh = mmi.multimesh.mesh as ArrayMesh
	var changed: bool = false
	var copy: ArrayMesh = null
	for s: int in range(mesh.get_surface_count()):
		var src: Material = mesh.surface_get_material(s)
		var out: Material = _converted(src)
		if out != src:
			if copy == null:
				copy = mesh.duplicate() as ArrayMesh
			copy.surface_set_material(s, out)
			changed = true
	if changed:
		mmi.multimesh.mesh = copy
		return 1
	return 0


## Devolve o mesmo material quando não deve mudar; senão uma cópia fosca e saturada (uma por material de origem).
static func _converted(src: Material) -> Material:
	if not (src is StandardMaterial3D):
		return src
	if _cache.has(src):
		return _cache[src] as Material
	var sm: StandardMaterial3D = src as StandardMaterial3D
	var out: Material = src
	if _should_convert(sm):
		var m: StandardMaterial3D = sm.duplicate() as StandardMaterial3D
		m.roughness = maxf(m.roughness, MIN_ROUGHNESS)
		m.metallic_specular = minf(m.metallic_specular, SPECULAR)
		m.metallic = minf(m.metallic, 0.15)
		m.clearcoat_enabled = false
		if "grass" in (sm.resource_name + " " + sm.resource_path.get_file()).to_lower():
			# Gramado: menos neon, para não brigar com as cores dos prédios.
			var g: Color = m.albedo_color
			m.albedo_color = Color.from_hsv(g.h, g.s * 0.78, g.v * 0.92, g.a)
		else:
			m.albedo_color = candy(m.albedo_color)
		out = m
	_cache[src] = out
	return out


static func _should_convert(sm: StandardMaterial3D) -> bool:
	if sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or sm.emission_enabled:
		return false
	if sm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return false
	var name_l: String = (sm.resource_name + " " + sm.resource_path.get_file()).to_lower()
	for w: String in SKIP_WORDS:
		if w in name_l:
			return false
	return true


## Cor viva: só aumenta a saturação de quem já tem cor; neutros ficam neutros.
static func candy(c: Color) -> Color:
	if c.s < SAT_MIN:
		return c
	var out := Color.from_hsv(c.h, minf(c.s * SAT_GAIN, 0.92), c.v, c.a)
	return out
