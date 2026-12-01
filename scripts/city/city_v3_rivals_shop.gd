class_name CityV3RivalsShop
extends RefCounted
## Loja 3 — Boutique Rivals Shop: carrega o modelo do Blender (gerar_loja3_rivals_shop.py),
## dá acabamento aos materiais (porcelanato espelhado, vidros, LEDs) e monta a iluminação:
## spots de trilho quentes, destaque sobre o carro da vitrine, preenchimento vermelho dos LEDs,
## sonda de reflexo do salão e luzes da fachada que acendem ao anoitecer.

const GLB_PATH: String = "res://assets/models/city/loja3_rivals_shop.glb"
## Lote do prédio no mundo Godot (x 54..70, z -22..-2) + calçada da frente.
const LOT_RECT := Rect2(49.5, -22.6, 21.0, 21.2)
## Centro e tamanho do salão (para a sonda de reflexo e a luz ambiente interna).
const HALL_CENTER := Vector3(62.0, 2.6, -12.0)
const HALL_SIZE := Vector3(15.4, 4.6, 19.4)

const SPOT_WARM := Color(1.0, 0.86, 0.70)
const LED_RED := Color(1.0, 0.10, 0.07)


static func build(city_root: Node3D, sky: DayNightSkyController) -> Node3D:
	if not ResourceLoader.exists(GLB_PATH):
		return null
	var packed: PackedScene = load(GLB_PATH) as PackedScene
	if packed == null:
		return null
	var shop: Node3D = packed.instantiate() as Node3D
	shop.name = "Loja3RivalsShop"
	city_root.add_child(shop)
	var cache: Dictionary = {}
	_prepare(shop, sky, cache)
	_build_lights(shop, sky)
	_build_reflection_zone(shop, sky)
	return shop


## Reflexos de tela (SSR) só enquanto o jogador está dentro do salão: o porcelanato espelha os LEDs
## como nas pranchas sem pesar no resto da cidade.
static var _env: Environment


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
	area.name = "Loja3ZonaReflexo"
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
		# Porcelanato escuro polido: placas 80 cm com rejunte fino, quase espelhado.
		m.roughness = 0.06
		m.metallic = 0.3
		m.metallic_specular = 1.0
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE / 3.2
		if DisplayServer.get_name() != "headless":
			m.albedo_texture = _tile_texture()
			m.albedo_color = Color(1, 1, 1)
	elif "vidro" in k or "acrilico" in k:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var a: float = 0.10 if "expositor" in k else (0.16 if "vitrine" in k else 0.22)
		m.albedo_color = Color(m.albedo_color.r, m.albedo_color.g, m.albedo_color.b, a)
		m.roughness = 0.03
		m.metallic = 0.2
		m.metallic_specular = 0.9
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.shadow_to_opacity = false
	elif "janela andar escuro" in k:
		m.roughness = 0.06
		m.metallic = 0.55
	elif "painel" in k or "preto fosco" in k or "forro" in k:
		m.roughness = clampf(m.roughness, 0.4, 0.6)
	if m.emission_enabled:
		# LEDs da fachada e janelas de cima ficam discretos de dia e fortes à noite.
		if "fachada" in k or "janela andar luz" in k:
			var night: float = m.emission_energy_multiplier
			if sky != null:
				sky.register_night_window_material(m, night * 0.22, night * 1.15)
		elif "led vermelho" in k and not "suave" in k:
			m.emission_energy_multiplier *= 1.1
	cache[key] = m
	return m


static func _tile_texture() -> ImageTexture:
	# 4 x 4 placas por textura; tom de cada placa varia de leve, rejunte escuro de 3 px.
	var size: int = 512
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3033
	var cell: int = size / 4
	var tones: Array[float] = []
	for i: int in range(16):
		tones.append(rng.randf_range(0.40, 0.46))
	for y: int in range(size):
		for x: int in range(size):
			var cx: int = x / cell
			var cy: int = y / cell
			var t: float = tones[cy * 4 + cx]
			# veio muito sutil em diagonal para não parecer chapado
			t += 0.02 * sin(float(x + y * 2 + cx * 37) * 0.045) * sin(float(y - x + cy * 53) * 0.021)
			var gx: int = x % cell
			var gy: int = y % cell
			if gx < 2 or gy < 2 or gx > cell - 2 or gy > cell - 2:
				t = 0.16
			img.set_pixel(x, y, Color(t, t, t * 1.04))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# --- ILUMINAÇÃO ---

static func _build_lights(shop: Node3D, sky: DayNightSkyController) -> void:
	var holder := Node3D.new()
	holder.name = "Loja3Luzes"
	shop.add_child(holder)

	# Spots de trilho (estantes, parede direita, armário do fundo) e destaque do carro.
	for mk: Node3D in markers(shop, "LUZ_LJ3_"):
		var nm: String = String(mk.name)
		if not (nm.begins_with("LUZ_LJ3_SPOT") or nm.begins_with("LUZ_LJ3_DESTAQUE")):
			continue
		var alvo: Node3D = shop.find_child(nm.replace("LUZ_", "ALVO_"), true, false) as Node3D
		if alvo == null:
			continue
		var hero: bool = nm.begins_with("LUZ_LJ3_DESTAQUE")
		var sp := SpotLight3D.new()
		holder.add_child(sp)
		sp.global_position = mk.global_position
		sp.look_at(alvo.global_position, Vector3.UP if absf((alvo.global_position - mk.global_position).normalized().y) < 0.98 else Vector3.FORWARD)
		var dist: float = mk.global_position.distance_to(alvo.global_position)
		sp.spot_range = dist * 1.7
		sp.spot_angle = 22.0 if hero else 27.0
		sp.spot_angle_attenuation = 0.9
		sp.spot_attenuation = 0.6
		sp.light_color = Color(1.0, 0.95, 0.88) if hero else SPOT_WARM
		sp.light_energy = 1.5 if hero else 4.0
		sp.light_specular = 0.8
		sp.light_volumetric_fog_energy = 0.35
		sp.shadow_enabled = false
		if hero:
			sp.shadow_blur = 2.0
			sp.light_size = 0.08
		sp.distance_fade_enabled = true
		sp.distance_fade_begin = 40.0
		sp.distance_fade_length = 12.0

	# Preenchimento vermelho dos LEDs e luz quente das prateleiras (sempre acesos, sem sombra).
	for mk: Node3D in markers(shop, "LUZ_LJ3_LED"):
		_omni(holder, mk.global_position, LED_RED, 0.75, 7.5)
	for mk: Node3D in markers(shop, "LUZ_LJ3_QUENTE"):
		_omni(holder, mk.global_position, Color(1.0, 0.72, 0.5), 1.7, 5.2)
	for mk: Node3D in markers(shop, "LUZ_LJ3_LUMINARIA"):
		_omni(holder, mk.global_position, Color(1.0, 0.74, 0.48), 1.1, 3.6)

	# Fachada: logo, marquise e arandelas acendem ao anoitecer.
	for mk: Node3D in markers(shop, "LUZ_LJ3_LOGO"):
		var l: OmniLight3D = _omni(holder, mk.global_position, LED_RED, 0.0, 9.0)
		if sky != null:
			sky.register_mood_light(l, 0.25, 2.2)
	for mk: Node3D in markers(shop, "LUZ_LJ3_MARQUISE"):
		var l: OmniLight3D = _omni(holder, mk.global_position, Color(1.0, 0.22, 0.14), 0.0, 5.5)
		if sky != null:
			sky.register_mood_light(l, 0.1, 1.6)
	for mk: Node3D in markers(shop, "LUZ_LJ3_ARANDELA"):
		var sp := SpotLight3D.new()
		holder.add_child(sp)
		sp.global_position = mk.global_position
		sp.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
		sp.light_color = Color(1.0, 0.78, 0.5)
		sp.spot_range = 3.2
		sp.spot_angle = 50.0
		sp.shadow_enabled = false
		sp.distance_fade_enabled = true
		sp.distance_fade_begin = 70.0
		sp.distance_fade_length = 15.0
		if sky != null:
			sky.register_mood_light(sp, 0.0, 1.6)

	# Sonda de reflexo do salão: reflete os LEDs no porcelanato e dá luz ambiente interna própria.
	var probe := ReflectionProbe.new()
	probe.name = "Loja3Reflexo"
	holder.add_child(probe)
	probe.global_position = HALL_CENTER
	probe.size = HALL_SIZE
	probe.box_projection = true
	probe.interior = true
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.max_distance = 40.0
	probe.intensity = 1.0
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color(0.30, 0.19, 0.18)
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
