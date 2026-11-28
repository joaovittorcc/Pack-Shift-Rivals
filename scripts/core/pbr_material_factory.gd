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


static func _make_checker_tile_tex(tex_size: int, col_a: Color, col_b: Color) -> ImageTexture:
	var img := Image.create(tex_size, tex_size, false, Image.FORMAT_RGB8)
	var half: int = tex_size / 2
	for y: int in range(tex_size):
		for x: int in range(tex_size):
			var is_grout: bool = (x == 0 or y == 0 or x == half or y == half)
			if is_grout:
				img.set_pixel(x, y, Color(0.65, 0.68, 0.72))
			else:
				var even: bool = ((x < half) == (y < half))
				img.set_pixel(x, y, col_a if even else col_b)
	return ImageTexture.create_from_image(img)
