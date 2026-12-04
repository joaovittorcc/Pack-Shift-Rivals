class_name PBRMaterialFactory
extends RefCounted

## Fábrica de materiais PBR procedurais em cache (asfalto, concreto, madeira, tijolo, piso de loja, grama, vidro).
## Gera Albedo + Normal Map a partir de NoiseTexture2D nativo da Godot — 100% original e leve.

static var _cache: Dictionary = {}


static func get_asphalt(tint: Color = Color(0.16, 0.17, 0.2, 1.0), uv_scale: Vector3 = Vector3(14.0, 14.0, 1.0)) -> StandardMaterial3D:
	var key: String = "asphalt_%s_%s" % [tint.to_html(), str(uv_scale)]
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D

	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.88
	mat.metallic = 0.04
	mat.uv1_scale = uv_scale
	mat.uv1_triplanar = true
	if DisplayServer.get_name() != "headless":
		mat.albedo_texture = _make_noise_tex(128, 0.14, Color(0.76, 0.78, 0.82), Color(1.0, 1.0, 1.0), 101)
		mat.normal_enabled = true
		mat.normal_scale = 0.45
		mat.normal_texture = _make_normal_tex(128, 0.18, 101)
	_cache[key] = mat
	return mat


static func get_concrete(tint: Color = Color(0.58, 0.6, 0.63, 1.0), uv_scale: Vector3 = Vector3(0.35, 0.35, 0.35)) -> StandardMaterial3D:
	var key: String = "concrete_%s_%s" % [tint.to_html(), str(uv_scale)]
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D

	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.9
	mat.uv1_scale = uv_scale
	mat.uv1_triplanar = true
	if DisplayServer.get_name() != "headless":
		mat.albedo_texture = _make_noise_tex(128, 0.08, Color(0.84, 0.85, 0.87), Color(1.0, 1.0, 1.0), 202)
		mat.normal_enabled = true
		mat.normal_scale = 0.32
		mat.normal_texture = _make_normal_tex(128, 0.1, 202)
	_cache[key] = mat
	return mat


static func get_wood(tint: Color = Color(0.56, 0.4, 0.27, 1.0)) -> StandardMaterial3D:
	var key: String = "wood_%s" % tint.to_html()
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D

	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.62
	mat.metallic = 0.05
	mat.uv1_scale = Vector3(0.7, 0.7, 0.7)
	mat.uv1_triplanar = true
	if DisplayServer.get_name() != "headless":
		mat.albedo_texture = _make_noise_tex(128, 0.045, Color(0.78, 0.72, 0.66), Color(1.0, 0.98, 0.95), 303)
		mat.normal_enabled = true
		mat.normal_scale = 0.28
		mat.normal_texture = _make_normal_tex(128, 0.06, 303)
	_cache[key] = mat
	return mat


static func get_plaster(tint: Color = Color(0.92, 0.89, 0.84, 1.0)) -> StandardMaterial3D:
	var key: String = "plaster_%s" % tint.to_html()
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D

	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.82
	mat.uv1_scale = Vector3(0.45, 0.45, 0.45)
	mat.uv1_triplanar = true
	if DisplayServer.get_name() != "headless":
		mat.albedo_texture = _make_noise_tex(128, 0.09, Color(0.9, 0.9, 0.9), Color(1.0, 1.0, 1.0), 404)
		mat.normal_enabled = true
		mat.normal_scale = 0.22
		mat.normal_texture = _make_normal_tex(128, 0.11, 404)
	_cache[key] = mat
	return mat


static func get_shop_tile(tint: Color = Color(0.84, 0.86, 0.9, 1.0)) -> StandardMaterial3D:
	var key: String = "tile_%s" % tint.to_html()
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D

	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.32
	mat.metallic = 0.06
	mat.uv1_scale = Vector3(1.1, 1.1, 1.1)
	mat.uv1_triplanar = true
	if DisplayServer.get_name() != "headless":
		mat.albedo_texture = _make_checker_tile_tex(64, Color(0.92, 0.94, 0.96), Color(0.82, 0.85, 0.89))
	_cache[key] = mat
	return mat


static func get_grass(tint: Color = Color(0.3, 0.5, 0.3, 1.0)) -> StandardMaterial3D:
	var key: String = "grass_%s" % tint.to_html()
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D

	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.roughness = 0.95
	mat.uv1_scale = Vector3(0.22, 0.22, 0.22)
	mat.uv1_triplanar = true
	if DisplayServer.get_name() != "headless":
		mat.albedo_texture = _make_noise_tex(128, 0.07, Color(0.74, 0.82, 0.72), Color(1.0, 1.0, 0.95), 505)
		mat.normal_enabled = true
		mat.normal_scale = 0.35
		mat.normal_texture = _make_normal_tex(128, 0.12, 505)
	_cache[key] = mat
	return mat


static func get_store_glass(tint: Color = Color(0.68, 0.88, 0.98, 0.26)) -> StandardMaterial3D:
	var key: String = "glass_%s" % tint.to_html()
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D

	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = tint
	mat.roughness = 0.06
	mat.metallic = 0.25
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache[key] = mat
	return mat


static func upgrade_city_v3_material(src: Material, house_finish: bool = false) -> StandardMaterial3D:
	var base_name: String = src.resource_name if src != null else "default"
	var key: String = "v3_mat_%s_%s" % [base_name, house_finish]
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D

	var mat := StandardMaterial3D.new()
	mat.resource_name = base_name
	var base_col: Color = Color(0.76, 0.76, 0.76, 1.0)
	var base_rough: float = 0.72
	var base_metal: float = 0.0
	if src is StandardMaterial3D:
		var sm: StandardMaterial3D = src as StandardMaterial3D
		base_col = sm.albedo_color
		base_rough = sm.roughness
		base_metal = sm.metallic
		mat.emission_enabled = sm.emission_enabled
		mat.emission = sm.emission
		mat.emission_energy_multiplier = sm.emission_energy_multiplier

	# Boost geral de vibração/calor para estética estilizada cartunesca viva (fora do opaco/pastel)
	var h: float = base_col.h
	var s: float = clampf(base_col.s * 1.38 + (0.06 if base_col.s > 0.08 else 0.0), 0.0, 0.96)
	var v: float = clampf(base_col.v * 1.12, 0.0, 1.0)
	base_col = Color.from_hsv(h, s, v, base_col.a)

	mat.albedo_color = base_col
	mat.roughness = base_rough
	mat.metallic = base_metal
	mat.uv1_triplanar = true

	var lname: String = base_name.to_lower()
	var is_headless: bool = (DisplayServer.get_name() == "headless")

	if "asphalt" in lname:
		# Asfalto liso (2026-12-03): cinza-grafite uniforme, só uma variação larga e suave, sem granulado.
		mat.albedo_color = Color(0.205, 0.215, 0.235, 1.0) if "2" not in lname else Color(0.24, 0.25, 0.27, 1.0)
		mat.roughness = 0.82
		mat.metallic = 0.0
		mat.uv1_scale = Vector3(0.035, 0.035, 0.035)
		if not is_headless:
			mat.albedo_texture = _make_noise_tex(256, 0.012, Color(0.93, 0.94, 0.96), Color(1.0, 1.0, 1.0), 101)
			mat.normal_enabled = true
			mat.normal_scale = 0.05
			mat.normal_texture = _make_normal_tex(256, 0.05, 101)
	elif "concrete" in lname or "curb" in lname or "paver" in lname or "roof" in lname:
		if "paver2" in lname:
			mat.albedo_color = Color(0.5, 0.54, 0.58, 1.0)
		elif "paver" in lname:
			mat.albedo_color = Color(0.68, 0.63, 0.55, 1.0)
		elif "curb" in lname:
			mat.albedo_color = Color(0.72, 0.7, 0.65, 1.0)
		elif "roof" in lname:
			mat.albedo_color = Color(0.26, 0.3, 0.38, 1.0)
		else:
			mat.albedo_color = Color(0.62, 0.61, 0.58, 1.0)
		mat.roughness = 0.82
		mat.uv1_scale = Vector3(0.28, 0.28, 0.28)
		if not is_headless:
			mat.albedo_texture = _make_noise_tex(128, 0.08, Color(0.93, 0.93, 0.93), Color(1.0, 1.0, 1.0), 202)
			mat.normal_enabled = true
			mat.normal_scale = 0.08
			mat.normal_texture = _make_normal_tex(128, 0.1, 202)
	elif "wood" in lname:
		mat.albedo_color = Color(0.84, 0.56, 0.28, 1.0) if "light" in lname else Color(0.66, 0.38, 0.17, 1.0)
		mat.roughness = 0.54
		mat.metallic = 0.04
		mat.uv1_scale = Vector3(0.6, 0.6, 0.6)
		if not is_headless:
			mat.albedo_texture = _make_noise_tex(128, 0.05, Color(0.88, 0.82, 0.76), Color(1.0, 0.98, 0.95), 303)
			mat.normal_enabled = true
			mat.normal_scale = 0.16
			mat.normal_texture = _make_normal_tex(128, 0.07, 303)
	elif "telha" in lname:
		mat.albedo_color = Color(0.94, 0.44, 0.22, 1.0) if "clara" in lname else Color(0.88, 0.32, 0.15, 1.0)
		mat.roughness = 0.7
		mat.uv1_scale = Vector3(0.55, 0.55, 0.55)
		if not is_headless:
			mat.normal_enabled = true
			mat.normal_scale = 0.22
			mat.normal_texture = _make_normal_tex(128, 0.12, 411)
	elif "brick" in lname or "rust" in lname:
		mat.albedo_color = Color(0.82, 0.32, 0.2, 1.0) if "rust" in lname else Color(0.74, 0.26, 0.17, 1.0)
		mat.roughness = 0.76
		mat.uv1_scale = Vector3(0.5, 0.5, 0.5)
		if not is_headless:
			mat.albedo_texture = _make_noise_tex(128, 0.11, Color(0.88, 0.85, 0.82), Color(1.0, 0.98, 0.96), 411)
			mat.normal_enabled = true
			mat.normal_scale = 0.24
			mat.normal_texture = _make_normal_tex(128, 0.13, 411)
	elif "grass" in lname:
		mat.albedo_color = Color(0.32, 0.76, 0.26, 1.0) if "2" in lname else Color(0.24, 0.68, 0.22, 1.0)
		mat.roughness = 0.88
		mat.uv1_scale = Vector3(0.25, 0.25, 0.25)
		if not is_headless:
			mat.albedo_texture = _make_noise_tex(128, 0.07, Color(0.84, 0.92, 0.8), Color(1.0, 1.0, 0.94), 505)
			mat.normal_enabled = true
			mat.normal_scale = 0.18
			mat.normal_texture = _make_normal_tex(128, 0.11, 505)
	elif "leaf" in lname:
		if "3" in lname:
			mat.albedo_color = Color(0.48, 0.82, 0.22, 1.0)
		elif "2" in lname:
			mat.albedo_color = Color(0.28, 0.74, 0.24, 1.0)
		else:
			mat.albedo_color = Color(0.18, 0.62, 0.24, 1.0)
		mat.roughness = 0.78
	elif "flower" in lname:
		mat.albedo_color = Color(1.0, 0.3, 0.42, 1.0)
		mat.roughness = 0.6
	elif "soil" in lname:
		mat.albedo_color = Color(0.42, 0.26, 0.14, 1.0)
		mat.roughness = 0.92
	elif "tile" in lname:
		mat.albedo_color = Color(0.86, 0.91, 0.96, 1.0)
		mat.roughness = 0.28
		mat.metallic = 0.06
		mat.uv1_scale = Vector3(1.1, 1.1, 1.1)
		if not is_headless:
			mat.albedo_texture = _make_checker_tile_tex(64, Color(0.97, 0.98, 1.0), Color(0.86, 0.9, 0.95))
	elif "vidro vitrine" in lname:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.62, 0.88, 1.0, 0.22)
		mat.roughness = 0.05
		mat.metallic = 0.28
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	elif "window" in lname:
		if "2" in lname:
			# Janelas aconchegantes que acendem suavemente à noite
			mat.albedo_color = Color(0.85, 0.76, 0.56, 1.0)
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.82, 0.45, 1.0)
			mat.emission_energy_multiplier = 0.15
		else:
			mat.albedo_color = Color(0.32, 0.62, 0.88, 1.0)
		mat.roughness = 0.1
		mat.metallic = 0.35
	elif "water" in lname:
		mat.albedo_color = Color(0.12, 0.78, 0.94, 0.86)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 0.06
		mat.metallic = 0.15
		if not is_headless:
			mat.normal_enabled = true
			mat.normal_scale = 0.22
			mat.normal_texture = _make_normal_tex(128, 0.1, 606)
	elif "scanner led" in lname or "tela pc" in lname or "led quente" in lname or "lamp" in lname or "lanterna" in lname:
		mat.emission_enabled = true
		mat.emission = base_col
		mat.emission_energy_multiplier = 2.4 if ("scanner" in lname or "tela" in lname) else 1.8
		mat.roughness = 0.22
	elif "steel" in lname or "cromado" in lname:
		mat.metallic = 0.72
		mat.roughness = 0.24
	else:
		# Cores de fachada vibrantes, quentes e limpas (cartunesco estilizado)
		if "cream" in lname or "ivory" in lname or "interior" in lname:
			mat.albedo_color = Color(0.98, 0.91, 0.76, 1.0)
		elif "sand" in lname:
			mat.albedo_color = Color(0.92, 0.75, 0.5, 1.0)
		elif "blue" in lname:
			mat.albedo_color = Color(0.14, 0.5, 0.92, 1.0)
		elif "teal" in lname:
			mat.albedo_color = Color(0.08, 0.72, 0.72, 1.0)
		elif "yellow" in lname:
			mat.albedo_color = Color(1.0, 0.78, 0.12, 1.0)
		elif "red" in lname:
			mat.albedo_color = Color(0.94, 0.22, 0.18, 1.0)
		elif "purple" in lname:
			mat.albedo_color = Color(0.58, 0.28, 0.86, 1.0)
		elif "sage" in lname:
			mat.albedo_color = Color(0.36, 0.74, 0.56, 1.0)
		elif "slate" in lname:
			mat.albedo_color = Color(0.36, 0.48, 0.64, 1.0)
		elif "white" in lname:
			mat.albedo_color = Color(0.98, 0.98, 0.95, 1.0)
		mat.roughness = 0.72
		mat.uv1_scale = Vector3(0.4, 0.4, 0.4)
		if not is_headless:
			mat.albedo_texture = _make_noise_tex(128, 0.08, Color(0.95, 0.95, 0.95), Color(1.0, 1.0, 1.0), 404)
			mat.normal_enabled = true
			mat.normal_scale = 0.09
			mat.normal_texture = _make_normal_tex(128, 0.1, 404)

	if house_finish:
		match lname.trim_prefix("psr | "):
			"tile":
				mat.albedo_color = Color(0.70, 0.69, 0.66)
				mat.roughness = 0.57
				mat.metallic = 0.0
				mat.uv1_scale = Vector3(0.93, 0.93, 0.93)
				if not is_headless:
					mat.albedo_texture = _make_checker_tile_tex(64, Color(0.95, 0.944, 0.926), Color(0.916, 0.910, 0.896), Color(0.71, 0.70, 0.67))
			"woodlight":
				mat.albedo_color = Color(0.67, 0.48, 0.34)
				mat.roughness = 0.63
			"cream", "ivory":
				mat.albedo_color = Color(0.92, 0.855, 0.77)
			"blue":
				mat.albedo_color = Color(0.24, 0.41, 0.57)
			"charcoal":
				mat.albedo_color = Color(0.18, 0.205, 0.24)
				mat.roughness = 0.63
			"telha terracota", "telha terracota clara":
				mat.albedo_color = Color(0.63, 0.33, 0.23) if "clara" in lname else Color(0.55, 0.26, 0.19)
			"grass2":
				mat.albedo_color = Color(0.37, 0.53, 0.27)
			"leaf2":
				mat.albedo_color = Color(0.33, 0.49, 0.26)
			"vidro vitrine":
				mat.albedo_color = Color(0.76, 0.88, 0.97, 0.16)
			"led quente":
				mat.emission_enabled = true
				mat.emission = Color(1.0, 0.79, 0.58)
				mat.emission_energy_multiplier = 1.15
			"tela pc", "scanner led":
				mat.emission_energy_multiplier = 1.5
	_cache[key] = mat
	return mat


## Calçada (2026-12-03): materiais próprios do setor de calçadas, com desenho de placas.
## kind: "slab" (placas 1,2 m do passeio), "lot" (pavers 0,6 m do lote), "curb" (meio-fio claro).
static func get_sidewalk_material(kind: String) -> StandardMaterial3D:
	var key: String = "sidewalk_" + kind
	if _cache.has(key):
		return _cache[key] as StandardMaterial3D
	var mat := StandardMaterial3D.new()
	mat.resource_name = key
	mat.uv1_triplanar = true
	mat.roughness = 0.86
	var headless: bool = DisplayServer.get_name() == "headless"
	match kind:
		"slab":
			mat.albedo_color = Color(0.80, 0.79, 0.76, 1.0)
			mat.uv1_scale = Vector3.ONE / 3.6
			if not headless:
				_apply_paving_textures(mat, 3, 0.035, 0.07, 41)
		"lot":
			mat.albedo_color = Color(0.78, 0.73, 0.66, 1.0)
			mat.uv1_scale = Vector3.ONE / 3.6
			if not headless:
				_apply_paving_textures(mat, 6, 0.05, 0.09, 77)
		_:
			mat.albedo_color = Color(0.84, 0.83, 0.80, 1.0)
			mat.roughness = 0.8
	_cache[key] = mat
	return mat


## Gera albedo (placas com leve variação de tom + rejunte) e normal (rejunte afundado).
static func _apply_paving_textures(mat: StandardMaterial3D, tiles: int, grout_frac: float, tone_var: float, seed_val: int) -> void:
	var size: int = 512
	var albedo := Image.create(size, size, false, Image.FORMAT_RGB8)
	var height := Image.create(size, size, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var cell: float = float(size) / float(tiles)
	var grout_px: float = maxf(1.5, cell * grout_frac)
	var tones: Array[float] = []
	for i: int in range(tiles * tiles):
		tones.append(1.0 - rng.randf() * tone_var)
	for y: int in range(size):
		for x: int in range(size):
			var cx: int = int(float(x) / cell)
			var cy: int = int(float(y) / cell)
			var fx: float = fmod(float(x), cell)
			var fy: float = fmod(float(y), cell)
			var edge: float = minf(minf(fx, cell - fx), minf(fy, cell - fy))
			var g: float = clampf(edge / grout_px, 0.0, 1.0)
			var tone: float = tones[cy * tiles + cx] * (0.985 + 0.015 * sin(float(x * 7 + y * 13)))
			var v: float = lerpf(0.72, tone, g)
			albedo.set_pixel(x, y, Color(v, v, v))
			var h: float = lerpf(0.0, 1.0, smoothstep(0.0, 1.0, g))
			height.set_pixel(x, y, Color(h, h, h))
	albedo.generate_mipmaps()
	height.bump_map_to_normal_map(2.0)
	height.generate_mipmaps()
	mat.albedo_texture = ImageTexture.create_from_image(albedo)
	mat.normal_enabled = true
	mat.normal_scale = 0.55
	mat.normal_texture = ImageTexture.create_from_image(height)


static func _make_noise_tex(tex_size: int, freq: float, col_a: Color, col_b: Color, seed_val: int) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.frequency = freq
	noise.fractal_octaves = 3

	var grad := Gradient.new()
	grad.set_color(0, col_a)
	grad.set_color(1, col_b)

	var tex := NoiseTexture2D.new()
	tex.width = tex_size
	tex.height = tex_size
	tex.seamless = true
	tex.noise = noise
	tex.color_ramp = grad
	return tex


static func _make_normal_tex(tex_size: int, freq: float, seed_val: int) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.seed = seed_val
	noise.frequency = freq
	noise.fractal_octaves = 3

	var tex := NoiseTexture2D.new()
	tex.width = tex_size
	tex.height = tex_size
	tex.seamless = true
	tex.as_normal_map = true
	tex.bump_strength = 4.5
	tex.noise = noise
	return tex


static func _make_checker_tile_tex(tex_size: int, col_a: Color, col_b: Color, grout: Color = Color(0.65, 0.68, 0.72)) -> ImageTexture:
	var img := Image.create(tex_size, tex_size, false, Image.FORMAT_RGB8)
	var half: int = tex_size / 2
	for y: int in range(tex_size):
		for x: int in range(tex_size):
			var is_grout: bool = (x == 0 or y == 0 or x == half or y == half)
			if is_grout:
				img.set_pixel(x, y, grout)
			else:
				var even: bool = ((x < half) == (y < half))
				img.set_pixel(x, y, col_a if even else col_b)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
