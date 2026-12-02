class_name CityV3TurboPro
extends RefCounted
## Loja 2 — Garagem Turbo Pro: carrega o modelo do Blender (gerar_loja2_turbo_pro.py),
## dá acabamento aos materiais (porcelanato polido, vidros, LEDs roxos e amarelos) e monta a iluminação:
## pendentes quentes, neon roxo do teto, destaque do carro no pódio, spots das estantes,
## sonda de reflexo do salão e letreiro/marquise/balizadores que acendem ao anoitecer.

const GLB_PATH: String = "res://assets/models/city/loja2_turbo_pro.glb"
## Lote do prédio no mundo Godot (x -70..-54, z -22..-2) + calçada da frente e faixa de serviço ao norte.
const LOT_RECT := Rect2(-71.0, -24.6, 20.6, 23.2)
## Centro e tamanho do salão (sonda de reflexo e zona de SSR).
const HALL_CENTER := Vector3(-62.0, 2.6, -12.0)
const HALL_SIZE := Vector3(15.4, 4.6, 19.4)

const PURPLE := Color(0.62, 0.22, 1.0)
const YELLOW := Color(1.0, 0.70, 0.18)
const WARM := Color(1.0, 0.80, 0.56)


static func build(city_root: Node3D, sky: DayNightSkyController) -> Node3D:
	if not ResourceLoader.exists(GLB_PATH):
		return null
	var packed: PackedScene = load(GLB_PATH) as PackedScene
	if packed == null:
		return null
	var shop: Node3D = packed.instantiate() as Node3D
	shop.name = "Loja2TurboPro"
	city_root.add_child(shop)
	var cache: Dictionary = {}
	_prepare(shop, sky, cache)
	_build_lights(shop, sky)
	_build_reflection_zone(shop, sky)
	return shop


static var _env: Environment


## Reflexos de tela só com o jogador dentro do salão (o piso espelha o neon como nas pranchas).
static func set_reflections(on: bool) -> void:
	if _env == null:
		return
	_env.ssr_enabled = on
	if on:
		_env.ssr_max_steps = 64
		_env.ssr_fade_in = 0.12
		_env.ssr_fade_out = 2.2
		_env.ssr_depth_tolerance = 0.25


static func _build_reflection_zone(shop: Node3D, sky: DayNightSkyController) -> void:
	_env = null
	if sky != null:
		for c: Node in sky.get_children():
			if c is WorldEnvironment:
				_env = (c as WorldEnvironment).environment
	var area := Area3D.new()
	area.name = "Loja2ZonaReflexo"
	area.monitorable = false
	shop.add_child(area)
	area.global_position = HALL_CENTER
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = HALL_SIZE
	cs.shape = box
	area.add_child(cs)
	area.body_entered.connect(func(b: Node3D) -> void:
		if b is CharacterBody3D:
			set_reflections(true))
	area.body_exited.connect(func(b: Node3D) -> void:
		if b is CharacterBody3D:
			set_reflections(false))


static func marker(shop: Node3D, marker_name: String, fallback: Vector3) -> Vector3:
	if shop == null:
		return fallback
	var n: Node3D = shop.find_child(marker_name, true, false) as Node3D
	return n.global_position if n != null else fallback


static func marker_yaw(shop: Node3D, marker_name: String, fallback: float) -> float:
	if shop == null:
		return fallback
	var n: Node3D = shop.find_child(marker_name, true, false) as Node3D
	return n.global_rotation.y if n != null else fallback


static func markers(shop: Node3D, prefix: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if shop == null:
		return out
	for child: Node in shop.get_children():
		if child is Node3D and String(child.name).begins_with(prefix):
			out.append(child as Node3D)
	return out


# --- MATERIAIS E COLISÃO ---

static func _prepare(node: Node, sky: DayNightSkyController, cache: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		for i: int in range(mi.mesh.get_surface_count()):
			mi.set_surface_override_material(i, _polish(mi.get_active_material(i), sky, cache))
		var n: String = String(mi.name)
		if not ("SEMCOL" in n):
			mi.create_trimesh_collision()
		if "LEDS" in n or "VIDROS" in n:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if "CARROS" in n or "PLANTAS" in n or "DECOR" in n:
			mi.visibility_range_end = 90.0
	for child: Node in node.get_children():
		_prepare(child, sky, cache)


static func _polish(src: Material, sky: DayNightSkyController, cache: Dictionary) -> Material:
	if not (src is StandardMaterial3D):
		return src
	var key: String = src.resource_name
	if cache.has(key):
		return cache[key] as Material
	var m: StandardMaterial3D = (src as StandardMaterial3D).duplicate() as StandardMaterial3D
	var k: String = key.to_lower()
	if "porcelanato" in k:
		# Porcelanato cinza polido em placas de 80 cm (mesma textura da Loja 3, um tom mais claro).
		m.roughness = 0.08
		m.metallic = 0.25
		m.metallic_specular = 1.0
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE / 3.2
		if DisplayServer.get_name() != "headless":
			m.albedo_texture = CityV3RivalsShop._tile_texture()
			m.albedo_color = Color(0.95, 0.9, 1.0)
	elif "vidro" in k or "acrilico" in k:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var a: float = 0.10 if "expositor" in k else (0.16 if "vitrine" in k else 0.22)
		m.albedo_color = Color(m.albedo_color.r, m.albedo_color.g, m.albedo_color.b, a)
		m.roughness = 0.03
		m.metallic = 0.2
		m.metallic_specular = 0.9
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.shadow_to_opacity = false
	elif "fachada grafite" in k or "painel" in k or "forro" in k:
		m.roughness = clampf(m.roughness, 0.45, 0.7)
	elif "carro roxo" in k:
		m.roughness = 0.12
		m.metallic = 0.45
		m.clearcoat_enabled = true
		m.clearcoat = 0.8
	if m.emission_enabled:
		# Letreiro, LEDs da fachada e janelas dos andares: discretos de dia e fortes à noite.
		if "fachada" in k or "janela andar" in k:
			var night: float = m.emission_energy_multiplier
			if sky != null:
				sky.register_night_window_material(m, night * 0.25, night * 1.15)
	cache[key] = m
	return m


# --- ILUMINAÇÃO ---

static func _build_lights(shop: Node3D, sky: DayNightSkyController) -> void:
	var holder := Node3D.new()
	holder.name = "Loja2Luzes"
	shop.add_child(holder)

	# Destaque do carro no pódio e spots das estantes (alvos exportados junto)
	for mk: Node3D in markers(shop, "LUZ_LJ2_"):
		var nm: String = String(mk.name)
		if not (nm.begins_with("LUZ_LJ2_SPOT") or nm.begins_with("LUZ_LJ2_DESTAQUE")):
			continue
		var alvo: Node3D = shop.find_child(nm.replace("LUZ_", "ALVO_"), true, false) as Node3D
		if alvo == null:
			continue
		var hero: bool = nm.begins_with("LUZ_LJ2_DESTAQUE")
		var sp := SpotLight3D.new()
		holder.add_child(sp)
		sp.global_position = mk.global_position
		var dir: Vector3 = (alvo.global_position - mk.global_position).normalized()
		sp.look_at(alvo.global_position, Vector3.UP if absf(dir.y) < 0.98 else Vector3.FORWARD)
		sp.spot_range = mk.global_position.distance_to(alvo.global_position) * 1.7
		sp.spot_angle = 24.0 if hero else 28.0
		sp.spot_angle_attenuation = 0.9
		sp.light_color = Color(1.0, 0.95, 0.9) if hero else WARM
		sp.light_energy = 1.8 if hero else 2.6
		sp.light_volumetric_fog_energy = 0.3
		sp.shadow_enabled = false
		sp.distance_fade_enabled = true
		sp.distance_fade_begin = 40.0
		sp.distance_fade_length = 12.0

	# Pendentes (cones quentes para baixo), neon roxo do teto e acentos amarelos (sempre acesos)
	for mk: Node3D in markers(shop, "LUZ_LJ2_PENDENTE"):
		var sp := SpotLight3D.new()
		holder.add_child(sp)
		sp.global_position = mk.global_position
		sp.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
		sp.light_color = WARM
		sp.light_energy = 2.4
		sp.spot_range = 5.5
		sp.spot_angle = 46.0
		sp.light_volumetric_fog_energy = 0.4
		sp.shadow_enabled = false
		sp.distance_fade_enabled = true
		sp.distance_fade_begin = 40.0
		sp.distance_fade_length = 12.0
	for mk: Node3D in markers(shop, "LUZ_LJ2_ROXO"):
		_omni(holder, mk.global_position, PURPLE, 1.1, 7.0)
	for mk: Node3D in markers(shop, "LUZ_LJ2_AMARELO"):
		_omni(holder, mk.global_position, YELLOW, 0.9, 3.6)
	for mk: Node3D in markers(shop, "LUZ_LJ2_QUENTE"):
		_omni(holder, mk.global_position, WARM, 0.9, 3.4)
	for mk: Node3D in markers(shop, "LUZ_LJ2_NEON"):
		_omni(holder, mk.global_position, PURPLE, 1.2, 4.5)

	# Fachada: letreiro, logo R, spots da marquise, arandelas e balizadores acendem ao anoitecer
	for mk: Node3D in markers(shop, "LUZ_LJ2_LETREIRO"):
		var l: OmniLight3D = _omni(holder, mk.global_position, PURPLE, 0.0, 10.0)
		if sky != null:
			sky.register_mood_light(l, 0.3, 2.6)
	for mk: Node3D in markers(shop, "LUZ_LJ2_LOGO"):
		var l: OmniLight3D = _omni(holder, mk.global_position, Color(0.85, 0.6, 1.0), 0.0, 7.0)
		if sky != null:
			sky.register_mood_light(l, 0.2, 1.8)
	for prefix: String in ["LUZ_LJ2_MARQUISE", "LUZ_LJ2_ARANDELA"]:
		for mk: Node3D in markers(shop, prefix):
			var sp := SpotLight3D.new()
			holder.add_child(sp)
			sp.global_position = mk.global_position
			sp.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
			sp.light_color = Color(1.0, 0.76, 0.46)
			sp.spot_range = 4.6 if prefix == "LUZ_LJ2_MARQUISE" else 3.2
			sp.spot_angle = 42.0 if prefix == "LUZ_LJ2_MARQUISE" else 50.0
			sp.shadow_enabled = false
			sp.distance_fade_enabled = true
			sp.distance_fade_begin = 70.0
			sp.distance_fade_length = 15.0
			if sky != null:
				sky.register_mood_light(sp, 0.0, 1.8)
	for mk: Node3D in markers(shop, "LUZ_LJ2_BALIZADOR"):
		var l: OmniLight3D = _omni(holder, mk.global_position, Color(1.0, 0.74, 0.42), 0.0, 2.4)
		l.distance_fade_enabled = true
		l.distance_fade_begin = 50.0
		l.distance_fade_length = 10.0
		if sky != null:
			sky.register_mood_light(l, 0.0, 1.1)

	# Sonda de reflexo do salão (o piso reflete o neon roxo) com luz ambiente interna própria
	var probe := ReflectionProbe.new()
	probe.name = "Loja2Reflexo"
	holder.add_child(probe)
	probe.global_position = HALL_CENTER
	probe.size = HALL_SIZE
	probe.box_projection = true
	probe.interior = true
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.max_distance = 40.0
	probe.intensity = 1.0
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color(0.22, 0.16, 0.30)
	probe.ambient_color_energy = 1.25


static func _omni(parent: Node3D, pos: Vector3, col: Color, energy: float, light_range: float) -> OmniLight3D:
	var o := OmniLight3D.new()
	parent.add_child(o)
	o.global_position = pos
	o.light_color = col
	o.light_energy = energy
	o.omni_range = light_range
	o.omni_attenuation = 1.2
	o.shadow_enabled = false
	return o
