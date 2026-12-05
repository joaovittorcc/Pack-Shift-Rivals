extends Node3D
## Horizonte da cidade (2026-12-03): dá profundidade sem renderizar uma cidade gigante.
##   Camada 1: anel de morros low poly (119 m a 300 m), árvores espalhadas, guard-rail no anel viário
##             e a avenida seguindo para dois túneis (leste e oeste) onde o tráfego entra e some.
##   Camada 2: cidade vizinha ao norte (blocos simples num MultiMesh, janelas acesas à noite) + antena.
##   Camada 3: serra pintada no shader do céu (DayNightSkyController).
## Tudo sem sombra projetada; só o guard-rail tem colisão.

const INNER: float = 119.0
const OUTER: float = 300.0
const STEP: float = 5.0
const AVENUE_Z: float = 40.0
const AVENUE_HALF: float = 9.2
const RING_EDGE: float = 109.0
const PORTAL_X: float = 135.0
const TUNNEL_END_X: float = 168.0
const PORTAL_TOP: float = 11.0
const EDGE: float = 109.2
const CUT_Z0: float = 25.0
const CUT_Z1: float = 55.0
const OPEN_HALF: float = 9.8
const EDGE_GREEN: Color = Color(0.24, 0.43, 0.16)
const OPENING_H: float = 7.4
const SEA_LEVEL: float = -4.5
## Rio do oeste: (x, z, leito). Desce do morro noroeste, cachoeira em z -90/-80 e chega ao mar no sudoeste.
const RIVER: PackedVector3Array = [
	Vector3(-238.0, -260.0, 19.0), Vector3(-222.0, -190.0, 16.5), Vector3(-206.0, -128.0, 13.5),
	Vector3(-201.0, -92.0, 12.0), Vector3(-199.0, -82.0, 6.5), Vector3(-194.0, -40.0, 5.2),
	Vector3(-189.0, 0.0, 4.4), Vector3(-193.0, 50.0, 3.4), Vector3(-184.0, 100.0, 0.6),
	Vector3(-163.0, 145.0, -1.6), Vector3(-143.0, 182.0, -3.2), Vector3(-130.0, 214.0, -4.6),
	Vector3(-124.0, 250.0, -5.4),
]
const RIVER_HALF: float = 5.5
## Trilha de terra da floresta leste até a cabana.
const TRAIL: PackedVector2Array = [Vector2(118.0, -6.0), Vector2(142.0, -14.0), Vector2(166.0, -30.0), Vector2(188.0, -38.0), Vector2(206.0, -44.0)]
const CABIN_POS: Vector2 = Vector2(210.0, -46.0)
const LIGHTHOUSE_POS: Vector2 = Vector2(178.0, 222.0)
const PIER_X: float = -22.0
## Orla (Lote 2, 2026-12-04): mirante no fim da rua x = -40 e passarela de madeira até a praia.
const ORLA_X: float = -40.0
const MIRANTE_Z0: float = 111.2
const MIRANTE_Z1: float = 119.0
const TREE_MODELS: Array[String] = [
	"res://assets/models/vegetation/street/arvore_rua_redonda.glb",
	"res://assets/models/vegetation/street/arvore_rua_conica.glb",
	"res://assets/models/vegetation/street/arvore_rua_coluna.glb",
	"res://assets/models/vegetation/street/arvore_rua_vermelha.glb",
]

const SKYLINE_SHADER: String = """
shader_type spatial;
render_mode cull_back, specular_disabled;

uniform float night = 0.0;
uniform vec3 window_color : source_color = vec3(1.0, 0.78, 0.45);
uniform vec2 cell = vec2(3.2, 3.4);
uniform float floor_offset = 2.0;
varying vec3 wpos;
varying vec3 wnrm;

float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
	float side = abs(wnrm.y) < 0.5 ? 1.0 : 0.0;
	float u = abs(wnrm.x) > 0.5 ? wpos.z : wpos.x;
	vec2 g = vec2(u / cell.x, (wpos.y - floor_offset) / cell.y);
	vec2 f = fract(g);
	float win = step(0.22, f.x) * step(f.x, 0.78) * step(0.28, f.y) * step(f.y, 0.78) * step(0.0, g.y);
	float lit = step(0.52, h21(floor(g) + floor(wpos.xz * 0.013)));
	ALBEDO = mix(ALBEDO, ALBEDO * 0.55 + vec3(0.05, 0.07, 0.1), win * side);
	EMISSION = window_color * win * side * lit * night * 2.2;
}
"""

var _noise := FastNoiseLite.new()
var _sky: Node = null
var _skyline_mat: ShaderMaterial = null
var _tunnel_glow: Array[StandardMaterial3D] = []
var _night_glow: Array[StandardMaterial3D] = []
var _house_mat: ShaderMaterial = null
var _boats: Array[Node3D] = []
var _beam: Node3D = null
var _beam_mat: StandardMaterial3D = null
var _night: float = 0.0
var _time: float = 0.0
var _tick: float = 0.0


static func build(parent: Node3D, sky: Node) -> Node3D:
	var h: Node3D = (load("res://scripts/city/city_v3_horizon.gd") as GDScript).new()
	h.name = "CityHorizon"
	parent.add_child(h)
	h.call("_build", sky)
	return h


func _build(sky: Node) -> void:
	_sky = sky
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.011
	_noise.seed = 1207
	_build_hills()
	_build_hill_trees()
	_build_guardrail()
	for sx: float in [-1.0, 1.0]:
		_build_tunnel(sx)
	_build_skyline()
	_build_sea()
	_build_beach()
	_build_orla()
	_build_lighthouse()
	_build_boats()
	_build_river()
	_build_cabin()
	_build_houses()


func _process(delta: float) -> void:
	_time += delta
	for i: int in range(_boats.size()):
		var b: Node3D = _boats[i]
		b.position.y = SEA_LEVEL + 0.05 + sin(_time * 1.1 + float(i) * 1.7) * 0.12
		b.rotation.z = sin(_time * 0.9 + float(i)) * 0.05
	if _beam != null:
		_beam.rotation.y = _time * 0.9
		_beam.visible = _night > 0.15
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.5
	var day_f: float = 1.0
	if is_instance_valid(_sky):
		day_f = float(_sky.get("_day_f"))
	var night: float = clampf(1.0 - day_f * 1.4, 0.0, 1.0)
	_night = night
	if _skyline_mat != null:
		_skyline_mat.set_shader_parameter("night", night)
	if _house_mat != null:
		_house_mat.set_shader_parameter("night", night)
	for m: StandardMaterial3D in _night_glow:
		m.emission_energy_multiplier = lerpf(0.0, 3.2, night)
	for m: StandardMaterial3D in _tunnel_glow:
		m.emission_energy_multiplier = lerpf(0.8, 3.0, night)


# ---------------------------------------------------------------- morros

func coast_z(x: float) -> float:
	return 206.0 + 10.0 * sin(x * 0.021 + 0.7)


## Distância até o rio (x) e altura do leito no ponto mais próximo (y).
func river_info(x: float, z: float) -> Vector2:
	var best_d: float = 1.0e9
	var best_bed: float = 0.0
	var p := Vector2(x, z)
	for i: int in range(RIVER.size() - 1):
		var a := Vector2(RIVER[i].x, RIVER[i].y)
		var b := Vector2(RIVER[i + 1].x, RIVER[i + 1].y)
		var ab: Vector2 = b - a
		var t: float = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d: float = p.distance_to(a + ab * t)
		if d < best_d:
			best_d = d
			best_bed = lerpf(RIVER[i].z, RIVER[i + 1].z, t)
	return Vector2(best_d, best_bed)


func trail_dist(x: float, z: float) -> float:
	var best: float = 1.0e9
	var p := Vector2(x, z)
	for i: int in range(TRAIL.size() - 1):
		var ab: Vector2 = TRAIL[i + 1] - TRAIL[i]
		var t: float = clampf((p - TRAIL[i]).dot(ab) / ab.length_squared(), 0.0, 1.0)
		best = minf(best, p.distance_to(TRAIL[i] + ab * t))
	return best


func forest_f(x: float, z: float) -> float:
	var l: float = maxf(Vector2(x, z).length(), 0.001)
	return smoothstep(0.35, 0.8, x / l) * (1.0 - smoothstep(0.1, 0.5, z / l))


func height_at(x: float, z: float) -> float:
	var cheb: float = maxf(absf(x), absf(z))
	var r: float = lerpf(cheb, Vector2(x, z).length(), 0.3)
	if r < INNER and absf(x) < EDGE + 6.0:
		return 0.0
	var len_xz: float = maxf(Vector2(x, z).length(), 0.001)
	# Norte (z negativo) fica baixo para a cidade vizinha aparecer por cima.
	var north: float = smoothstep(0.45, 0.9, -z / len_xz)
	var amp: float = lerpf(19.0, 5.5, north)
	var n: float = _noise.get_noise_2d(x, z) * 0.5 + 0.5
	var h: float = smoothstep(INNER + 7.0, 185.0, r) * amp * (0.5 + 0.8 * n)
	h += smoothstep(178.0, OUTER, r) * amp * 0.5
	# Os túneis ficam dentro de um morro mais alto nas pontas da avenida.
	var dz: float = z - AVENUE_Z
	# Morro do túnel: sobe em rampa até a boca (x = 135) e cobre o túnel; contínuo para não abrir frestas.
	var ax: float = absf(x)
	var tunnel_hill: float = (PORTAL_TOP + 1.5) * smoothstep(EDGE + 6.0, PORTAL_X, ax) * (1.0 - smoothstep(16.0, 36.0, absf(dz))) * (1.0 - smoothstep(185.0, 215.0, ax))
	h = maxf(h, tunnel_hill + n * 1.2 * smoothstep(PORTAL_X, PORTAL_X + 10.0, ax))
	# Sul: os morros descem até a praia e o mar.
	var south: float = smoothstep(0.32, 0.78, z / len_xz) if z > 0.0 else 0.0
	if south > 0.0:
		var cz: float = coast_z(x)
		var coast: float = -4.3 * smoothstep(INNER + 2.0, cz, z) + n * 0.5 * (1.0 - smoothstep(cz - 40.0, cz - 10.0, z))
		if z > cz:
			coast = -4.3 - minf((z - cz) * 0.3, 7.0)
		h = lerpf(h, coast, south)
	# Rio: cava um leito suave.
	if x < -95.0:
		var rv: Vector2 = river_info(x, z)
		if rv.x < 30.0:
			h = minf(h, lerpf(rv.y - 1.0, h, smoothstep(3.0, 28.0, rv.x)))
	return h


## Corredor da orla (mirante + passarela): sem árvores, casas nem guarda-sóis.
func in_orla(x: float, z: float) -> bool:
	return absf(x - ORLA_X) < 8.0 and z > 105.0


## Células do corte da avenida (entre os muros, antes da boca do túnel): chão plano.
func in_cut(cx: float, cz: float) -> bool:
	return cz > CUT_Z0 and cz < CUT_Z1 and absf(cx) < PORTAL_X


func _build_hills() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var cells: int = int(OUTER * 2.0 / STEP)
	for i: int in range(cells):
		for j: int in range(cells):
			var x0: float = -OUTER + float(i) * STEP
			var z0: float = -OUTER + float(j) * STEP
			var cx: float = x0 + STEP * 0.5
			var cz: float = z0 + STEP * 0.5
			# Começa colado no anel viário (cobre a faixa de grama da cidade) e vai até o fim do mapa de fundo.
			if maxf(absf(cx), absf(cz)) < EDGE - 2.0:
				continue
			var flat: bool = in_cut(cx, cz)
			var p00 := _hill_vertex(x0, z0, flat)
			var p10 := _hill_vertex(x0 + STEP, z0, flat)
			var p01 := _hill_vertex(x0, z0 + STEP, flat)
			var p11 := _hill_vertex(x0 + STEP, z0 + STEP, flat)
			_tri(st, p00, p10, p01)
			_tri(st, p10, p11, p01)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "HorizonHills"
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.metallic_specular = 0.2
	mi.material_override = mat
	add_child(mi)


func _hill_vertex(x: float, z: float, flat: bool) -> Vector3:
	# Vértices dentro do anel viário são empurrados para a borda dele: o gramado de fundo encosta no asfalto.
	if maxf(absf(x), absf(z)) < EDGE:
		if absf(x) >= absf(z):
			x = signf(x) * EDGE
		else:
			z = signf(z) * EDGE
	var y: float = 0.02 if flat else height_at(x, z) + 0.02
	return Vector3(x, y, z)


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var hmid: float = (a.y + b.y + c.y) / 3.0
	var n: float = _noise.get_noise_2d(a.x * 3.1 + c.z, a.z * 3.1 - b.x) * 0.5 + 0.5
	var low := Color(0.21, 0.40, 0.15)
	var high := Color(0.29, 0.48, 0.19)
	var col: Color = low.lerp(high, clampf(hmid / 16.0, 0.0, 1.0) * 0.7 + n * 0.3)
	var mx: float = (a.x + b.x + c.x) / 3.0
	var mz: float = (a.z + b.z + c.z) / 3.0
	# Perto da cidade a cor é a mesma do gramado dela, sem emenda.
	var near_f: float = 1.0 - smoothstep(EDGE + 2.0, EDGE + 26.0, maxf(absf(mx), absf(mz)))
	col = col.lerp(EDGE_GREEN, near_f)
	var ff: float = forest_f(mx, mz)
	if ff > 0.0:
		col = col.lerp(Color(0.15, 0.33, 0.14), ff * 0.7)
	if mz > 0.0 and hmid < SEA_LEVEL + 4.0 and mz > coast_z(mx) - 26.0:
		# Praia: areia clara; embaixo d'água, areia molhada.
		col = Color(0.93, 0.83, 0.62).lerp(Color(0.86, 0.75, 0.55), n) if hmid > SEA_LEVEL - 0.2 else Color(0.62, 0.58, 0.46)
	if mx < -95.0:
		var rv: Vector2 = river_info(mx, mz)
		if rv.x < 9.0:
			col = Color(0.46, 0.43, 0.38).lerp(Color(0.38, 0.34, 0.28), n)
	if mx > 100.0 and trail_dist(mx, mz) < 1.9:
		col = Color(0.55, 0.40, 0.25)
	st.set_color(col)
	st.add_vertex(a)
	st.set_color(col)
	st.add_vertex(b)
	st.set_color(col)
	st.add_vertex(c)


func _build_hill_trees() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4401
	var per_model: Array = [[], [], [], []]
	var tries: int = 0
	var placed: int = 0
	while placed < 1500 and tries < 16000:
		tries += 1
		var x: float = rng.randf_range(-285.0, 285.0)
		var z: float = rng.randf_range(-285.0, 285.0)
		var ff: float = forest_f(x, z)
		if ff < 0.3 and placed > 0 and rng.randf() < 0.55:
			continue
		var cheb: float = maxf(absf(x), absf(z))
		if cheb < INNER + 5.0:
			continue
		if in_orla(x, z):
			continue
		if absf(z - AVENUE_Z) < 19.0 and absf(x) < TUNNEL_END_X + 10.0:
			continue
		# Bosques: árvores agrupadas onde o ruído é alto.
		if ff < 0.3 and _noise.get_noise_2d(x * 0.7 + 300.0, z * 0.7) < -0.05:
			continue
		var y: float = height_at(x, z)
		if z > coast_z(x) - 30.0:
			continue
		# Campo aberto até a praia: poucas árvores no sul para o mar aparecer.
		if z > 60.0 and z / Vector2(x, z).length() > 0.5 and rng.randf() < 0.8:
			continue
		if x < -95.0 and river_info(x, z).x < 10.0:
			continue
		if x > 100.0 and (trail_dist(x, z) < 3.5 or Vector2(x, z).distance_to(CABIN_POS) < 9.0):
			continue
		var k: int = [0, 0, 1, 1, 1, 2][rng.randi_range(0, 5)] if rng.randf() > 0.1 else 3
		if ff > 0.3:
			k = 1 if rng.randf() < 0.65 else 0
		var s: float = rng.randf_range(1.3, 2.0)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(x, y - 0.2, z))
		(per_model[k] as Array).append(xf)
		placed += 1
	for k: int in range(TREE_MODELS.size()):
		var xforms: Array = per_model[k]
		if xforms.is_empty() or not ResourceLoader.exists(TREE_MODELS[k]):
			continue
		var mesh: Mesh = _first_mesh(load(TREE_MODELS[k]) as PackedScene)
		if mesh == null:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = xforms.size()
		for i: int in range(xforms.size()):
			mm.set_instance_transform(i, xforms[i] as Transform3D)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "HorizonTrees_%d" % k
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


func _first_mesh(ps: PackedScene) -> Mesh:
	if ps == null:
		return null
	var inst: Node = ps.instantiate()
	var found: Mesh = null
	var stack: Array[Node] = [inst]
	while not stack.is_empty() and found == null:
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			found = (n as MeshInstance3D).mesh
		stack.append_array(n.get_children())
	inst.free()
	return found


# ---------------------------------------------------------------- guard-rail

func _build_guardrail() -> void:
	var rail_mat := _mat(Color(0.78, 0.80, 0.82), 0.6)
	var post_mat := _mat(Color(0.36, 0.38, 0.42), 0.8)
	var r: float = 110.6
	var body := StaticBody3D.new()
	body.name = "HorizonGuardrailBody"
	add_child(body)
	var posts: Array[Transform3D] = []
	var spans: Array[Array] = []
	for side: int in range(4):
		var along_x: bool = side < 2
		var fixed: float = r if side % 2 == 0 else -r
		var segs: Array[Vector2] = [Vector2(-r, r)]
		if along_x and fixed > 0.0:
			# Abertura para o mirante da orla.
			segs = [Vector2(-r, ORLA_X - 4.2), Vector2(ORLA_X + 4.2, r)]
		if not along_x:
			segs = [Vector2(-r, AVENUE_Z - AVENUE_HALF - 0.4), Vector2(AVENUE_Z + AVENUE_HALF + 0.4, r)]
		for sg: Vector2 in segs:
			spans.append([along_x, fixed, sg])
			var p: float = sg.x
			while p <= sg.y:
				var pos := Vector3(p, 0.0, fixed) if along_x else Vector3(fixed, 0.0, p)
				posts.append(Transform3D(Basis(), pos + Vector3(0, 0.38, 0)))
				p += 3.0
	for sp: Array in spans:
		var along_x: bool = sp[0]
		var fixed: float = sp[1]
		var sg: Vector2 = sp[2]
		var length: float = sg.y - sg.x
		var mid: float = (sg.x + sg.y) * 0.5
		var size := Vector3(length, 0.32, 0.08) if along_x else Vector3(0.08, 0.32, length)
		var center := Vector3(mid, 0.62, fixed) if along_x else Vector3(fixed, 0.62, mid)
		var rail := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		rail.mesh = bm
		rail.material_override = rail_mat
		rail.position = center
		rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(rail)
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(size.x, 1.4, size.z) if along_x else Vector3(size.x, 1.4, size.z)
		cs.shape = shape
		cs.position = Vector3(center.x, 0.7, center.z)
		body.add_child(cs)
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(0.12, 0.76, 0.12)
	post_mesh.material = post_mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = post_mesh
	mm.instance_count = posts.size()
	for i: int in range(posts.size()):
		mm.set_instance_transform(i, posts[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "HorizonGuardrailPosts"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


# ---------------------------------------------------------------- túneis

func _build_tunnel(sx: float) -> void:
	var root := Node3D.new()
	root.name = "Tunnel_%s" % ("Leste" if sx > 0.0 else "Oeste")
	add_child(root)
	var city_asphalt: Material = _city_surface_material("Sector_01_Vias", "asphalt")
	var asphalt: Material = city_asphalt if city_asphalt != null else PBRMaterialFactory.get_asphalt(Color(0.205, 0.215, 0.235, 1.0), Vector3(0.05, 0.05, 0.05))
	var white: Material = _city_surface_material("Sector_01_Vias", "white")
	if white == null:
		white = _mat(Color(0.92, 0.92, 0.88), 0.9)
	var yellow: Material = _city_surface_material("Sector_01_Vias", "yellow")
	if yellow == null:
		yellow = _mat(Color(0.96, 0.70, 0.10), 0.9)
	var curb: Material = PBRMaterialFactory.get_sidewalk_material("curb")
	var stone := _mat(Color(0.82, 0.79, 0.74), 1.0)
	var stone_dark := _mat(Color(0.62, 0.60, 0.58), 1.0)
	var trim := _mat(Color(0.36, 0.35, 0.36), 1.0)
	var candy_red := _mat(Color(0.86, 0.10, 0.16), 0.9)
	var cream := _mat(Color(0.96, 0.93, 0.86), 0.9)
	var inside := _mat(Color(0.06, 0.06, 0.07), 1.0)
	# Pista: mesma malha de material e mesma pintura da avenida da cidade (topo em 0,07).
	var road_len: float = TUNNEL_END_X - RING_EDGE
	var road_cx: float = sx * (RING_EDGE + road_len * 0.5)
	_box(root, Vector3(road_cx, -0.08, AVENUE_Z), Vector3(road_len, 0.3, AVENUE_HALF * 2.0), asphalt)
	for side: float in [-1.0, 1.0]:
		_box(root, Vector3(road_cx, 0.07, AVENUE_Z + side * (AVENUE_HALF + 0.3)), Vector3(road_len, 0.3, 0.6), curb)
		_box(root, Vector3(road_cx, 0.082, AVENUE_Z + side * 6.4), Vector3(road_len, 0.013, 0.12), white)
	for off: float in [-0.12, 0.12]:
		_box(root, Vector3(road_cx, 0.082, AVENUE_Z + off), Vector3(road_len, 0.013, 0.095), yellow)
	for lane: float in [-3.2, 3.2]:
		var p: float = RING_EDGE + 2.0
		while p < TUNNEL_END_X - 2.0:
			_box(root, Vector3(sx * (p + 1.4), 0.082, AVENUE_Z + lane), Vector3(2.8, 0.013, 0.115), white)
			p += 6.0
	# Muros do corte: seguem exatamente a altura do morro nas linhas z = 25 e z = 55.
	_build_cut_wall(root, sx, CUT_Z0, -1.0, stone, trim)
	_build_cut_wall(root, sx, CUT_Z1, 1.0, stone, trim)
	# Boca do túnel em pedra: base, pilares com luminárias, moldura escura, faixa candy e cornija.
	var face_h: float = 0.0
	var zz: float = CUT_Z0
	while zz <= CUT_Z1:
		face_h = maxf(face_h, height_at(sx * PORTAL_X, zz))
		zz += 1.0
	face_h += 0.9
	var fx: float = sx * (PORTAL_X - 0.3)
	var depth: float = 1.4
	var side_w: float = (CUT_Z1 - CUT_Z0) * 0.5 - OPEN_HALF + 0.6
	for side: float in [-1.0, 1.0]:
		var pz: float = AVENUE_Z + side * (OPEN_HALF + side_w * 0.5)
		_box(root, Vector3(fx, face_h * 0.5 - 0.1, pz), Vector3(depth, face_h, side_w), stone)
		_box(root, Vector3(fx - sx * 0.2, 0.5, pz), Vector3(depth + 0.4, 1.2, side_w + 0.1), stone_dark)
		# Pilar saliente junto da abertura.
		var pil_z: float = AVENUE_Z + side * (OPEN_HALF + 0.9)
		_box(root, Vector3(fx - sx * 0.35, face_h * 0.5, pil_z), Vector3(depth + 0.7, face_h + 0.2, 1.8), stone_dark)
		var lamp := _glow_mat(Color(1.0, 0.80, 0.48))
		_night_glow.append(lamp)
		_box(root, Vector3(fx - sx * 1.25, 5.2, pil_z), Vector3(0.5, 0.7, 0.5), lamp)
		_box(root, Vector3(fx - sx * 1.05, 5.75, pil_z), Vector3(0.9, 0.12, 0.8), trim)
	_box(root, Vector3(fx, (OPENING_H + face_h) * 0.5, AVENUE_Z), Vector3(depth, face_h - OPENING_H, OPEN_HALF * 2.0), stone)
	# Moldura escura em volta da abertura.
	_box(root, Vector3(fx - sx * 0.25, OPENING_H + 0.3, AVENUE_Z), Vector3(depth + 0.5, 0.6, OPEN_HALF * 2.0), trim)
	# Faixa vermelho candy e creme logo acima, fina.
	var stripes: int = 14
	for k: int in range(stripes):
		var z0: float = AVENUE_Z - OPEN_HALF + (float(k) + 0.5) * (OPEN_HALF * 2.0 / float(stripes))
		_box(root, Vector3(fx - sx * 0.74, OPENING_H + 0.95, z0), Vector3(0.06, 0.55, OPEN_HALF * 2.0 / float(stripes)), candy_red if k % 2 == 0 else cream)
	# Cornija no topo, larga, com o gramado do morro logo atrás.
	_box(root, Vector3(fx - sx * 0.2, face_h + 0.15, AVENUE_Z), Vector3(depth + 0.8, 0.5, CUT_Z1 - CUT_Z0 + 1.6), trim)
	# Interior escuro com luminárias âmbar.
	var tdepth: float = TUNNEL_END_X - PORTAL_X
	var shell := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(tdepth, OPENING_H, OPEN_HALF * 2.0)
	bm.flip_faces = true
	shell.mesh = bm
	shell.material_override = inside
	shell.position = Vector3(sx * (PORTAL_X + tdepth * 0.5 + 0.4), OPENING_H * 0.5 - 0.05, AVENUE_Z)
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(shell)
	_box(root, Vector3(sx * (TUNNEL_END_X + 0.8), OPENING_H * 0.5, AVENUE_Z), Vector3(0.4, OPENING_H, OPEN_HALF * 2.0), _mat(Color(0.0, 0.0, 0.0), 1.0))
	var glow := _glow_mat(Color(1.0, 0.66, 0.28))
	_tunnel_glow.append(glow)
	var lx: float = PORTAL_X + 3.0
	while lx < TUNNEL_END_X - 2.0:
		for side: float in [-1.0, 1.0]:
			_box(root, Vector3(sx * lx, OPENING_H - 0.35, AVENUE_Z + side * (OPEN_HALF - 0.6)), Vector3(1.4, 0.16, 0.3), glow)
		lx += 5.0


func _build_cut_wall(root: Node3D, sx: float, wz: float, outward: float, mat: Material, cap_mat: Material) -> void:
	# Muro inteiro numa malha só; o topo acompanha o morro, com uma tampa (coping) fina por cima.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var cap := SurfaceTool.new()
	cap.begin(Mesh.PRIMITIVE_TRIANGLES)
	cap.set_smooth_group(-1)
	var x0: float = RING_EDGE + 1.0
	var a: float = x0
	while a < PORTAL_X - 0.01:
		var b: float = minf(a + STEP, PORTAL_X)
		var ha: float = height_at(sx * a, wz) + 0.35
		var hb: float = height_at(sx * b, wz) + 0.35
		if ha < 0.45 and hb < 0.45:
			a = b
			continue
		var zi: float = wz
		var zo: float = wz + outward * 0.7
		_quad_both(st, [Vector3(sx * a, -0.1, zi), Vector3(sx * b, -0.1, zi), Vector3(sx * b, hb, zi), Vector3(sx * a, ha, zi)])
		_quad_both(cap, [Vector3(sx * a, ha, zi - outward * 0.12), Vector3(sx * b, hb, zi - outward * 0.12), Vector3(sx * b, hb, zo), Vector3(sx * a, ha, zo)])
		_quad_both(cap, [Vector3(sx * a, ha - 0.25, zi - outward * 0.12), Vector3(sx * b, hb - 0.25, zi - outward * 0.12), Vector3(sx * b, hb, zi - outward * 0.12), Vector3(sx * a, ha, zi - outward * 0.12)])
		a = b
	for pair: Array in [[st, mat, "CutWall"], [cap, cap_mat, "CutWallCap"]]:
		var tool: SurfaceTool = pair[0]
		tool.generate_normals()
		var mi := MeshInstance3D.new()
		mi.name = pair[2]
		mi.mesh = tool.commit()
		mi.material_override = pair[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)


func _city_surface_material(sector: String, keyword: String) -> Material:
	var city: Node = get_parent()
	if city == null:
		return null
	var mi: MeshInstance3D = city.find_child(sector, true, false) as MeshInstance3D
	if mi == null or mi.mesh == null:
		return null
	for i: int in range(mi.mesh.get_surface_count()):
		var m: Material = mi.get_active_material(i)
		if m != null and keyword in m.resource_name.to_lower():
			return m
	return null


func _quad_both(st: SurfaceTool, q: Array[Vector3]) -> void:
	for tri: Array in [[0, 1, 2], [0, 2, 3], [0, 2, 1], [0, 3, 2]]:
		for k: int in tri:
			st.add_vertex(q[k])


# ---------------------------------------------------------------- cidade vizinha

func _build_skyline() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9031
	var xforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var palette: Array[Color] = [
		Color(0.36, 0.44, 0.62), Color(0.52, 0.36, 0.48), Color(0.30, 0.46, 0.50),
		Color(0.60, 0.48, 0.40), Color(0.42, 0.40, 0.58), Color(0.62, 0.32, 0.34),
	]
	# Centro da cidade vizinha ao norte; dois bairros menores a nordeste e noroeste.
	var clusters: Array[Array] = [
		[Vector2(0.0, -400.0), 320.0, 85.0, 120], [Vector2(0.0, -330.0), 220.0, 25.0, 30],
		[Vector2(340.0, -300.0), 90.0, 60.0, 26], [Vector2(-360.0, -340.0), 90.0, 60.0, 26],
	]
	var roof_xf: Array[Transform3D] = []
	for cl: Array in clusters:
		var c: Vector2 = cl[0]
		var half_w: float = cl[1]
		var half_d: float = cl[2]
		for i: int in range(int(cl[3])):
			var x: float = c.x + rng.randf_range(-half_w, half_w)
			var z: float = c.y + rng.randf_range(-half_d, half_d)
			var center_f: float = 1.0 - clampf(absf(x - c.x) / half_w, 0.0, 1.0)
			var hgt: float = rng.randf_range(14.0, 32.0) + center_f * center_f * rng.randf_range(10.0, 70.0)
			if rng.randf() < 0.04 and center_f > 0.6:
				hgt = rng.randf_range(95.0, 125.0)
			var size := Vector3(rng.randf_range(14.0, 30.0), hgt, rng.randf_range(14.0, 26.0))
			var yaw: float = rng.randf_range(-0.08, 0.08)
			var b := Basis(Vector3.UP, yaw).scaled(size)
			xforms.append(Transform3D(b, Vector3(x, hgt * 0.5 - 1.0, z)))
			colors.append(palette[rng.randi_range(0, palette.size() - 1)])
			# Telhado: caixa-d'água ou casa de máquinas em parte dos prédios.
			if rng.randf() < 0.45:
				var off := Vector3(rng.randf_range(-0.25, 0.25) * size.x, 0.0, rng.randf_range(-0.25, 0.25) * size.z)
				roof_xf.append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(rng.randf_range(3.0, 5.0), rng.randf_range(2.5, 4.0), rng.randf_range(3.0, 5.0))), Vector3(x, hgt - 1.0, z) + off + Vector3(0, 1.4, 0)))
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var sh := Shader.new()
	sh.code = SKYLINE_SHADER
	_skyline_mat = ShaderMaterial.new()
	_skyline_mat.shader = sh
	box.material = _skyline_mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = box
	mm.instance_count = xforms.size()
	for i: int in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "HorizonSkyline"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	if not roof_xf.is_empty():
		var tank := CylinderMesh.new()
		tank.top_radius = 0.5
		tank.bottom_radius = 0.5
		tank.height = 1.0
		tank.radial_segments = 8
		tank.material = _mat(Color(0.42, 0.38, 0.40), 1.0)
		var rmm := MultiMesh.new()
		rmm.transform_format = MultiMesh.TRANSFORM_3D
		rmm.mesh = tank
		rmm.instance_count = roof_xf.size()
		for i: int in range(roof_xf.size()):
			rmm.set_instance_transform(i, roof_xf[i])
		var rmi := MultiMeshInstance3D.new()
		rmi.name = "HorizonSkylineRoofs"
		rmi.multimesh = rmm
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(rmi)
	# Antena alta com luz vermelha no topo: marco visual de longe.
	var steel := _mat(Color(0.55, 0.57, 0.62), 0.8)
	_box(self, Vector3(40.0, 45.0, -330.0), Vector3(1.2, 90.0, 1.2), steel)
	var beacon := StandardMaterial3D.new()
	beacon.albedo_color = Color(1.0, 0.1, 0.1)
	beacon.emission_enabled = true
	beacon.emission = Color(1.0, 0.08, 0.08)
	beacon.emission_energy_multiplier = 4.0
	_box(self, Vector3(40.0, 90.6, -330.0), Vector3(1.6, 1.2, 1.6), beacon)


# ---------------------------------------------------------------- mar e praia

const SEA_SHADER: String = """
shader_type spatial;
render_mode cull_back;

uniform vec3 shallow : source_color = vec3(0.16, 0.74, 0.74);
uniform vec3 deep : source_color = vec3(0.04, 0.30, 0.52);
uniform float river = 0.0;
varying vec3 wpos;
varying vec3 wnrm;

float coast(float x) { return 206.0 + 10.0 * sin(x * 0.021 + 0.7); }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float t = TIME;
	vec2 p = wpos.xz;
	vec2 flow = river > 0.5 ? vec2(0.0, -t * 2.2) : vec2(t * 0.35, t * 0.6);
	vec2 q = p + flow;
	float w1 = sin(q.x * 0.21 + q.y * 0.13) + sin(q.x * -0.11 + q.y * 0.27 + 1.3);
	float w2 = sin(q.x * 0.53 - q.y * 0.41 + t * 1.7) * 0.5 + sin(q.x * 0.9 + q.y * 0.7 - t * 2.3) * 0.3;
	vec3 n = normalize(vec3((cos(q.x * 0.21 + q.y * 0.13) * 0.21 + w2 * 0.25) * 0.35, 1.0, (cos(q.x * -0.11 + q.y * 0.27 + 1.3) * 0.27 + w2 * 0.2) * 0.35));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float d = river > 0.5 ? 0.25 : smoothstep(0.0, 90.0, p.y - coast(p.x));
	vec3 col = mix(shallow, deep, d);
	float foam = 0.0;
	if (river > 0.5) {
		foam = 1.0 - smoothstep(0.55, 0.85, wnrm.y);
		foam += smoothstep(0.55, 1.0, w1 * 0.5 + w2) * 0.25;
	} else {
		float shore = p.y - coast(p.x);
		foam = (1.0 - smoothstep(0.0, 3.5 + sin(p.x * 0.3 + t) * 1.2, shore)) * step(-6.0, shore);
		foam += smoothstep(1.55, 1.95, w1 + w2) * 0.35 * (1.0 - d * 0.6);
	}
	ALBEDO = mix(col, vec3(0.95, 0.98, 1.0), clamp(foam, 0.0, 1.0));
	ROUGHNESS = 0.32;
	SPECULAR = 0.55;
}
"""


func _water_mat(is_river: bool) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = SEA_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("river", 1.0 if is_river else 0.0)
	if is_river:
		m.set_shader_parameter("shallow", Color(0.22, 0.62, 0.66))
		m.set_shader_parameter("deep", Color(0.10, 0.38, 0.50))
	return m


func _build_sea() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(3000.0, 1100.0)
	plane.subdivide_width = 0
	plane.subdivide_depth = 0
	var mi := MeshInstance3D.new()
	mi.name = "HorizonSea"
	mi.mesh = plane
	mi.material_override = _water_mat(false)
	mi.position = Vector3(0.0, SEA_LEVEL, 175.0 + 550.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _build_beach() -> void:
	var wood := _mat(Color(0.58, 0.40, 0.24), 1.0)
	var wood_dark := _mat(Color(0.40, 0.27, 0.16), 1.0)
	# Píer de madeira entrando no mar, com postes e lampiões.
	var z0: float = coast_z(PIER_X) - 10.0
	var z1: float = z0 + 52.0
	var deck_y: float = SEA_LEVEL + 0.9
	_box(self, Vector3(PIER_X, deck_y, (z0 + z1) * 0.5), Vector3(3.4, 0.25, z1 - z0), wood)
	var zz: float = z0 + 3.0
	while zz <= z1:
		for side: float in [-1.0, 1.0]:
			_box(self, Vector3(PIER_X + side * 1.55, deck_y - 1.2, zz), Vector3(0.3, 2.6, 0.3), wood_dark)
			_box(self, Vector3(PIER_X + side * 1.6, deck_y + 0.55, zz), Vector3(0.12, 0.9, 0.12), wood_dark)
		zz += 4.0
	for side: float in [-1.0, 1.0]:
		_box(self, Vector3(PIER_X + side * 1.6, deck_y + 0.95, (z0 + z1) * 0.5), Vector3(0.1, 0.1, z1 - z0), wood_dark)
	var lamp := _glow_mat(Color(1.0, 0.78, 0.45))
	for lz: float in [z0 + 18.0, z1 - 1.0]:
		_box(self, Vector3(PIER_X + 1.6, deck_y + 1.9, lz), Vector3(0.14, 2.6, 0.14), wood_dark)
		_box(self, Vector3(PIER_X + 1.6, deck_y + 3.3, lz), Vector3(0.45, 0.45, 0.45), lamp)
	# Guarda-sóis candy na areia.
	var rng := RandomNumberGenerator.new()
	rng.seed = 771
	var candy: Array[Color] = [Color(0.92, 0.16, 0.24), Color(0.10, 0.70, 0.72), Color(1.0, 0.76, 0.12), Color(0.98, 0.45, 0.62)]
	for i: int in range(14):
		var x: float = rng.randf_range(-150.0, 150.0)
		if absf(x - PIER_X) < 8.0 or absf(x - ORLA_X) < 6.0:
			continue
		var z: float = coast_z(x) - rng.randf_range(6.0, 16.0)
		var y: float = height_at(x, z)
		if y < SEA_LEVEL + 0.2:
			continue
		_box(self, Vector3(x, y + 1.1, z), Vector3(0.08, 2.2, 0.08), _mat(Color(0.9, 0.9, 0.88), 1.0))
		var top := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.05
		cone.bottom_radius = 1.5
		cone.height = 0.7
		cone.radial_segments = 8
		top.mesh = cone
		top.material_override = _mat(candy[i % candy.size()], 1.0)
		top.position = Vector3(x, y + 2.3, z)
		top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(top)
		_box(self, Vector3(x + 1.2, y + 0.05, z + 0.6), Vector3(0.9, 0.06, 1.8), _mat(candy[(i + 1) % candy.size()], 1.0))


# ---------------------------------------------------------------- orla (Lote 2)

## Mirante de madeira colado ao anel viário (caminhável, com guarda-corpo e colisão), quiosque listrado,
## bancos, lunetas, varal de bandeirolas e postes; dele sai uma passarela que desce o morro até a praia,
## com lampiões que acendem à noite e um pórtico com pranchas de surfe na areia. A passarela é só visual
## (portãozinho fechado no mirante), porque o morro não tem colisão.
func _build_orla() -> void:
	var root := Node3D.new()
	root.name = "Orla"
	add_child(root)
	var wood := _mat(Color(0.66, 0.46, 0.28), 1.0)
	var wood_dark := _mat(Color(0.46, 0.30, 0.18), 1.0)
	var white := _mat(Color(0.97, 0.95, 0.90), 1.0)
	var red := _mat(Color(0.86, 0.18, 0.20), 1.0)
	var teal := _mat(Color(0.12, 0.55, 0.58), 1.0)
	var yellow := _mat(Color(1.0, 0.78, 0.20), 1.0)
	var dark := _mat(Color(0.22, 0.24, 0.28), 0.8)
	var lamp := _glow_mat(Color(1.0, 0.80, 0.50))
	_night_glow.append(lamp)
	var x0: float = ORLA_X - 9.0
	var x1: float = ORLA_X + 9.0
	var z0: float = MIRANTE_Z0
	var z1: float = MIRANTE_Z1
	var top: float = 0.42
	var body := StaticBody3D.new()
	body.name = "OrlaColisao"
	root.add_child(body)
	# Deck.
	_box(root, Vector3(ORLA_X, top - 0.3, (z0 + z1) * 0.5), Vector3(x1 - x0, 0.6, z1 - z0), wood)
	var bx: float = x0 + 0.5
	while bx < x1:
		_box(root, Vector3(bx, top + 0.005, (z0 + z1) * 0.5), Vector3(0.05, 0.01, z1 - z0), wood_dark)
		bx += 0.6
	_box(root, Vector3(ORLA_X, top - 0.35, z0 - 0.3), Vector3(8.4, 0.25, 0.6), wood)
	_collision(body, Vector3(ORLA_X, top - 0.3, (z0 + z1) * 0.5), Vector3(x1 - x0, 0.6, z1 - z0))
	# Guarda-corpo: laterais, fundo (com portãozinho fechado no meio) e frente (aberta só na entrada).
	var rails: Array[Array] = [
		[Vector3(x0, 0, z0), Vector3(x0, 0, z1)], [Vector3(x1, 0, z0), Vector3(x1, 0, z1)],
		[Vector3(x0, 0, z1), Vector3(ORLA_X - 1.8, 0, z1)], [Vector3(ORLA_X + 1.8, 0, z1), Vector3(x1, 0, z1)],
		[Vector3(x0, 0, z0), Vector3(ORLA_X - 4.2, 0, z0)], [Vector3(ORLA_X + 4.2, 0, z0), Vector3(x1, 0, z0)],
	]
	for r: Array in rails:
		var a: Vector3 = r[0]
		var b: Vector3 = r[1]
		var mid: Vector3 = (a + b) * 0.5
		var length: float = a.distance_to(b)
		var along_x: bool = absf(b.x - a.x) > 0.1
		var size := Vector3(length + 0.12, 0.1, 0.12) if along_x else Vector3(0.12, 0.1, length + 0.12)
		_box(root, Vector3(mid.x, top + 1.05, mid.z), size, white)
		_box(root, Vector3(mid.x, top + 0.55, mid.z), Vector3(size.x, 0.06, size.z) * Vector3(1, 1, 1), white)
		var steps: int = maxi(1, int(length / 1.5))
		for i: int in range(steps + 1):
			var p: Vector3 = a.lerp(b, float(i) / float(steps))
			_box(root, Vector3(p.x, top + 0.55, p.z), Vector3(0.12, 1.1, 0.12), white)
		_collision(body, Vector3(mid.x, top + 0.6, mid.z), Vector3(maxf(size.x, 0.2), 1.3, maxf(size.z, 0.2)))
	# Portãozinho fechado com corrente (a passarela é só para olhar).
	for sx: float in [-1.8, 1.8]:
		_box(root, Vector3(ORLA_X + sx, top + 0.65, z1), Vector3(0.22, 1.3, 0.22), wood_dark)
	_box(root, Vector3(ORLA_X, top + 0.9, z1), Vector3(3.4, 0.05, 0.05), dark)
	_box(root, Vector3(ORLA_X, top + 0.75, z1 + 0.02), Vector3(0.6, 0.4, 0.04), yellow)
	_collision(body, Vector3(ORLA_X, top + 0.6, z1), Vector3(3.6, 1.3, 0.3))
	# Bancos virados para o mar.
	for bxp: float in [ORLA_X - 5.0, ORLA_X + 5.0]:
		_box(root, Vector3(bxp, top + 0.42, z1 - 1.4), Vector3(2.0, 0.08, 0.5), wood)
		_box(root, Vector3(bxp, top + 0.75, z1 - 1.68), Vector3(2.0, 0.5, 0.06), wood)
		for lx: float in [-0.85, 0.85]:
			_box(root, Vector3(bxp + lx, top + 0.21, z1 - 1.4), Vector3(0.08, 0.42, 0.45), dark)
	# Lunetas.
	for lx2: float in [ORLA_X - 2.6, ORLA_X + 2.6]:
		_box(root, Vector3(lx2, top + 0.6, z1 - 0.6), Vector3(0.14, 1.2, 0.14), dark)
		var scope := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.12
		cyl.bottom_radius = 0.18
		cyl.height = 0.7
		cyl.radial_segments = 10
		scope.mesh = cyl
		scope.material_override = teal
		scope.position = Vector3(lx2, top + 1.35, z1 - 0.55)
		scope.rotation = Vector3(PI * 0.5 - 0.12, 0.0, 0.0)
		root.add_child(scope)
	# Quiosque listrado no canto oeste do deck.
	var kx: float = x0 + 2.2
	var kz: float = z0 + 2.4
	_box(root, Vector3(kx, top + 0.55, kz), Vector3(2.8, 1.1, 1.6), teal)
	_box(root, Vector3(kx, top + 1.14, kz), Vector3(3.0, 0.08, 1.8), white)
	for cx: float in [-1.3, 1.3]:
		for cz: float in [-0.7, 0.7]:
			_box(root, Vector3(kx + cx, top + 1.7, kz + cz), Vector3(0.1, 1.2, 0.1), white)
	var stripes: int = 8
	for i: int in range(stripes):
		var sx2: float = -1.6 + 3.2 * (float(i) + 0.5) / float(stripes)
		_box(root, Vector3(kx + sx2, top + 2.4, kz), Vector3(3.2 / float(stripes) + 0.005, 0.12, 2.4), red if i % 2 == 0 else white)
		_box(root, Vector3(kx + sx2, top + 2.2, kz + 1.2), Vector3(3.2 / float(stripes) + 0.005, 0.32, 0.04), red if i % 2 == 0 else white)
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 1.6
	cm.height = 0.9
	cm.radial_segments = 4
	cone.mesh = cm
	cone.material_override = red
	cone.position = Vector3(kx, top + 2.92, kz)
	cone.rotation.y = PI * 0.25
	root.add_child(cone)
	for k: int in range(3):
		var coco := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.32
		sm.radial_segments = 8
		sm.rings = 4
		coco.mesh = sm
		coco.material_override = _mat(Color(0.40, 0.62, 0.22), 1.0)
		coco.position = Vector3(kx - 0.8 + k * 0.5, top + 1.34, kz + 0.4)
		root.add_child(coco)
	_box(root, Vector3(kx + 0.9, top + 1.3, kz + 0.45), Vector3(0.3, 0.3, 0.3), yellow)
	_collision(body, Vector3(kx, top + 0.6, kz), Vector3(2.8, 1.2, 1.6))
	# Postes nos cantos + varal de bandeirolas candy entre eles.
	var poles: Array[Vector3] = [Vector3(x0 + 0.3, 0, z0 + 0.3), Vector3(x1 - 0.3, 0, z0 + 0.3), Vector3(x0 + 0.3, 0, z1 - 0.3), Vector3(x1 - 0.3, 0, z1 - 0.3)]
	for p: Vector3 in poles:
		_box(root, Vector3(p.x, top + 1.9, p.z), Vector3(0.16, 3.8, 0.16), dark)
		_box(root, Vector3(p.x, top + 3.9, p.z), Vector3(0.42, 0.4, 0.42), lamp)
		_box(root, Vector3(p.x, top + 4.15, p.z), Vector3(0.55, 0.1, 0.55), dark)
	var flag_cols: Array[Material] = [red, yellow, teal, white]
	for pair: Array in [[poles[0], poles[3]], [poles[1], poles[2]]]:
		var a2: Vector3 = pair[0]
		var b2: Vector3 = pair[1]
		var n: int = 16
		for i: int in range(n):
			var t: float = (float(i) + 0.5) / float(n)
			var p2: Vector3 = a2.lerp(b2, t)
			var sag: float = 0.6 * sin(t * PI)
			var flag := MeshInstance3D.new()
			var pm := PrismMesh.new()
			pm.size = Vector3(0.36, 0.42, 0.02)
			flag.mesh = pm
			flag.material_override = flag_cols[i % flag_cols.size()]
			flag.position = Vector3(p2.x, top + 3.35 - sag, p2.z)
			flag.rotation = Vector3(0.0, atan2(b2.x - a2.x, b2.z - a2.z) + PI * 0.5, PI)
			flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(flag)
	# Pórtico alto de entrada (listrado candy, com luzinhas) e mastros com flâmulas: chama o olho desde a cidade.
	for sx: float in [-1.0, 1.0]:
		var px: float = ORLA_X + sx * 4.5
		for k: int in range(6):
			_box(root, Vector3(px, top + 0.5 + k * 1.0, z0 + 0.2), Vector3(0.5, 1.0, 0.5), red if k % 2 == 0 else white)
		_box(root, Vector3(px, top + 6.15, z0 + 0.2), Vector3(0.7, 0.3, 0.7), white)
		_box(root, Vector3(px, top + 6.5, z0 + 0.2), Vector3(0.5, 0.4, 0.5), lamp)
		var mast_x: float = ORLA_X + sx * 8.6
		_box(root, Vector3(mast_x, top + 4.5, z1 - 0.3), Vector3(0.14, 9.0, 0.14), white)
		var pennant := MeshInstance3D.new()
		var pm2 := PrismMesh.new()
		pm2.size = Vector3(1.0, 2.2, 0.03)
		pennant.mesh = pm2
		pennant.material_override = teal if sx < 0.0 else yellow
		pennant.position = Vector3(mast_x + sx * -0.0 + 1.1 * (-sx), top + 8.4, z1 - 0.3)
		pennant.rotation = Vector3(0.0, 0.0, PI * 0.5 * sx)
		root.add_child(pennant)
	_box(root, Vector3(ORLA_X, top + 5.75, z0 + 0.2), Vector3(9.6, 0.7, 0.5), red)
	_box(root, Vector3(ORLA_X, top + 5.75, z0 + 0.48), Vector3(8.6, 0.42, 0.06), white)
	for k: int in range(9):
		var wx: float = ORLA_X - 4.0 + k * 1.0
		_box(root, Vector3(wx, top + 5.75, z0 + 0.53), Vector3(0.36, 0.18, 0.05), [teal, yellow, red][k % 3])
	for k: int in range(12):
		_box(root, Vector3(ORLA_X - 4.4 + k * 0.8, top + 5.3, z0 + 0.48), Vector3(0.14, 0.14, 0.14), lamp)
	# Floreiras nas pontas da entrada.
	for fx: float in [ORLA_X - 5.2, ORLA_X + 5.2]:
		_box(root, Vector3(fx, top + 0.3, z0 + 0.5), Vector3(1.6, 0.6, 0.7), wood_dark)
		for k: int in range(4):
			_box(root, Vector3(fx - 0.55 + k * 0.37, top + 0.68, z0 + 0.5), Vector3(0.26, 0.22, 0.26), [red, yellow, _mat(Color(0.95, 0.55, 0.75), 1.0), white][k])
	# Luz quente de verdade no deck à noite (2 luzes, apagadas de dia).
	for lp: Vector3 in [Vector3(ORLA_X - 3.5, top + 4.2, (z0 + z1) * 0.5), Vector3(ORLA_X + 4.0, top + 4.2, (z0 + z1) * 0.5)]:
		var omni := OmniLight3D.new()
		omni.light_color = Color(1.0, 0.74, 0.45)
		omni.omni_range = 11.0
		omni.light_energy = 0.0
		omni.shadow_enabled = false
		omni.position = lp
		root.add_child(omni)
		if is_instance_valid(_sky) and _sky.has_method("register_mood_light"):
			_sky.call("register_mood_light", omni, 0.0, 1.8)
	_build_boardwalk(root, z1, wood, wood_dark, white, lamp, red, yellow, teal)
	_merge_boxes(root)


## Passarela do mirante até a praia: tábuas seguindo o morro, pilares, corrimão de corda e lampiões.
func _build_boardwalk(root: Node3D, start_z: float, wood: Material, wood_dark: Material, white: Material, lamp: Material, red: Material, yellow: Material, teal: Material) -> void:
	var end_z: float = coast_z(ORLA_X) - 7.0
	var step: float = 2.0
	var planks: Array = []
	var posts: Array = []
	var ropes: Array = []
	var prev := Vector3(ORLA_X, 0.42, start_z)
	var z: float = start_z + step
	var count: int = 0
	while z <= end_z:
		var y: float = maxf(height_at(ORLA_X, z), SEA_LEVEL + 0.6) + 0.45
		y = minf(y, prev.y + 0.4)
		var cur := Vector3(ORLA_X, y, z)
		var mid: Vector3 = (prev + cur) * 0.5
		var pitch: float = atan2(prev.y - cur.y, cur.z - prev.z)
		var basis := Basis(Vector3.RIGHT, pitch)
		var length: float = prev.distance_to(cur)
		planks.append(Transform3D(basis * Basis.from_scale(Vector3(3.0, 0.14, length + 0.05)), mid))
		for sx: float in [-1.45, 1.45]:
			ropes.append(Transform3D(basis * Basis.from_scale(Vector3(0.07, 0.07, length + 0.05)), mid + Vector3(sx, 0.95, 0.0)))
		if count % 2 == 0:
			var ground: float = height_at(ORLA_X, z)
			for sx: float in [-1.45, 1.45]:
				var top_y: float = y + 1.0
				var h: float = top_y - ground + 0.3
				posts.append(Transform3D(Basis().scaled(Vector3(0.18, h, 0.18)), Vector3(ORLA_X + sx, ground - 0.3 + h * 0.5, z)))
		if count % 8 == 4:
			var side: float = -1.6 if (count / 8) % 2 == 0 else 1.6
			_box(root, Vector3(ORLA_X + side, y + 1.6, z), Vector3(0.12, 3.2, 0.12), wood_dark)
			_box(root, Vector3(ORLA_X + side, y + 3.2, z), Vector3(0.36, 0.36, 0.36), lamp)
			_box(root, Vector3(ORLA_X + side, y + 3.43, z), Vector3(0.5, 0.1, 0.5), wood_dark)
		prev = cur
		z += step
		count += 1
	_multimesh("OrlaTabuas", _box_mesh(wood), planks, _fill_white(planks.size()))
	_multimesh("OrlaPilares", _box_mesh(wood_dark), posts, _fill_white(posts.size()))
	_multimesh("OrlaCorrimao", _box_mesh(_mat(Color(0.86, 0.78, 0.62), 1.0)), ropes, _fill_white(ropes.size()))
	# Pórtico na areia com bandeirolas e pranchas de surfe encostadas.
	var gy: float = prev.y
	var gz: float = prev.z + 1.0
	for sx: float in [-1.9, 1.9]:
		_box(root, Vector3(ORLA_X + sx, gy + 1.6, gz), Vector3(0.3, 3.4, 0.3), white)
	_box(root, Vector3(ORLA_X, gy + 3.35, gz), Vector3(4.6, 0.4, 0.4), red)
	_box(root, Vector3(ORLA_X, gy + 3.6, gz), Vector3(4.8, 0.1, 0.5), white)
	var board_cols: Array[Material] = [teal, yellow, red]
	for i: int in range(3):
		var board := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.22
		cyl.bottom_radius = 0.22
		cyl.height = 2.1
		cyl.radial_segments = 8
		board.mesh = cyl
		board.scale = Vector3(1.0, 1.0, 0.25)
		board.material_override = board_cols[i]
		board.position = Vector3(ORLA_X + 2.6 + i * 0.5, gy + 0.95, gz - 0.2)
		board.rotation = Vector3(-0.12, 0.2 * i, -0.18)
		root.add_child(board)


## Junta as caixas soltas de um nó numa malha só (uma superfície por material) para cortar draw calls.
func _merge_boxes(root: Node3D) -> void:
	var sts: Dictionary = {}
	for c: Node in root.get_children():
		var mi := c as MeshInstance3D
		if mi == null or not (mi.mesh is BoxMesh) or mi.material_override == null:
			continue
		var mat: Material = mi.material_override
		if not sts.has(mat):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			sts[mat] = st
		(sts[mat] as SurfaceTool).append_from(mi.mesh, 0, mi.transform)
		root.remove_child(mi)
		mi.queue_free()
	var mesh := ArrayMesh.new()
	for mat: Variant in sts.keys():
		(sts[mat] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat as Material)
	var out := MeshInstance3D.new()
	out.name = root.name + "Malha"
	out.mesh = mesh
	root.add_child(out)


func _box_mesh(mat: Material) -> BoxMesh:
	var bm := BoxMesh.new()
	var m: StandardMaterial3D = (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
	m.vertex_color_use_as_albedo = true
	bm.material = m
	return bm


func _fill_white(n: int) -> Array:
	var cols: Array = []
	cols.resize(n)
	cols.fill(Color.WHITE)
	return cols


func _collision(body: StaticBody3D, center: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = center
	body.add_child(cs)


func _build_lighthouse() -> void:
	var root := Node3D.new()
	root.name = "Lighthouse"
	root.position = Vector3(LIGHTHOUSE_POS.x, SEA_LEVEL, LIGHTHOUSE_POS.y)
	add_child(root)
	var rock := _mat(Color(0.42, 0.40, 0.38), 1.0)
	for i: int in range(5):
		var r := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 4.5 - float(i) * 0.4
		sm.height = 4.0
		sm.radial_segments = 7
		sm.rings = 3
		r.mesh = sm
		r.material_override = rock
		r.position = Vector3(cos(float(i) * 1.3) * 3.0, 0.4, sin(float(i) * 1.3) * 3.0)
		root.add_child(r)
	var red := _mat(Color(0.88, 0.12, 0.16), 0.95)
	var white := _mat(Color(0.95, 0.94, 0.90), 0.95)
	for i: int in range(5):
		var seg := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.bottom_radius = 2.3 - float(i) * 0.22
		cm.top_radius = 2.3 - float(i + 1) * 0.22
		cm.height = 3.4
		cm.radial_segments = 12
		seg.mesh = cm
		seg.material_override = red if i % 2 == 0 else white
		seg.position = Vector3(0.0, 2.0 + 1.7 + float(i) * 3.4, 0.0)
		root.add_child(seg)
	var top_y: float = 2.0 + 17.0
	_box(root, Vector3(0.0, top_y + 0.15, 0.0), Vector3(3.6, 0.3, 3.6), _mat(Color(0.2, 0.2, 0.22), 0.9))
	var lamp := _glow_mat(Color(1.0, 0.92, 0.6))
	_night_glow.append(lamp)
	_box(root, Vector3(0.0, top_y + 1.2, 0.0), Vector3(1.6, 1.8, 1.6), lamp)
	var cap := MeshInstance3D.new()
	var cc := CylinderMesh.new()
	cc.top_radius = 0.1
	cc.bottom_radius = 1.5
	cc.height = 1.4
	cc.radial_segments = 10
	cap.mesh = cc
	cap.material_override = red
	cap.position = Vector3(0.0, top_y + 2.8, 0.0)
	root.add_child(cap)
	# Facho de luz girando (só à noite).
	_beam = Node3D.new()
	_beam.position = Vector3(0.0, top_y + 1.2, 0.0)
	root.add_child(_beam)
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beam_mat.albedo_color = Color(1.0, 0.9, 0.6, 0.07)
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for side: float in [-1.0, 1.0]:
		var bm := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.4
		cyl.bottom_radius = 3.2
		cyl.height = 70.0
		cyl.radial_segments = 10
		cyl.cap_top = false
		cyl.cap_bottom = false
		bm.mesh = cyl
		bm.material_override = _beam_mat
		bm.rotation = Vector3(0.0, 0.0, side * PI * 0.5)
		bm.position = Vector3(side * 35.0, 0.0, 0.0)
		bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_beam.add_child(bm)


func _build_boats() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var hulls: Array[Color] = [Color(0.88, 0.14, 0.20), Color(0.10, 0.62, 0.70), Color(0.98, 0.72, 0.12), Color(0.95, 0.95, 0.92)]
	var sail := _mat(Color(0.97, 0.96, 0.92), 1.0)
	for i: int in range(7):
		var b := Node3D.new()
		b.name = "Veleiro_%d" % i
		b.position = Vector3(rng.randf_range(-260.0, 260.0), SEA_LEVEL, rng.randf_range(265.0, 430.0))
		b.rotation.y = rng.randf() * TAU
		add_child(b)
		var hull := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(2.6, 1.1, 7.0)
		pm.left_to_right = 0.5
		hull.mesh = pm
		hull.material_override = _mat(hulls[i % hulls.size()], 1.0)
		hull.rotation = Vector3(PI, 0.0, 0.0)
		hull.position = Vector3(0.0, 0.35, 0.0)
		b.add_child(hull)
		_box(b, Vector3(0.0, 0.85, 0.0), Vector3(2.4, 0.1, 6.6), _mat(Color(0.62, 0.45, 0.28), 1.0))
		_box(b, Vector3(0.0, 4.6, 0.4), Vector3(0.14, 7.6, 0.14), _mat(Color(0.3, 0.25, 0.2), 1.0))
		var s := MeshInstance3D.new()
		var sp := PrismMesh.new()
		sp.size = Vector3(0.06, 6.6, 4.4)
		sp.left_to_right = 0.0
		s.mesh = sp
		s.material_override = sail
		s.rotation = Vector3(0.0, PI * 0.5, 0.0)
		s.position = Vector3(0.0, 4.6, -1.8)
		b.add_child(s)
		_boats.append(b)


# ---------------------------------------------------------------- rio

func _build_river() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	var has_prev: bool = false
	for i: int in range(RIVER.size() - 1):
		var a := Vector2(RIVER[i].x, RIVER[i].y)
		var b := Vector2(RIVER[i + 1].x, RIVER[i + 1].y)
		var steps: int = maxi(int(a.distance_to(b) / 3.0), 1)
		for k: int in range(steps + (1 if i == RIVER.size() - 2 else 0)):
			var t: float = float(k) / float(steps)
			var p: Vector2 = a.lerp(b, t)
			var dir: Vector2 = (b - a).normalized()
			var perp := Vector2(-dir.y, dir.x)
			var y: float = maxf(lerpf(RIVER[i].z, RIVER[i + 1].z, t), SEA_LEVEL + 0.02)
			var half: float = RIVER_HALF * lerpf(0.7, 1.4, smoothstep(-100.0, 230.0, p.y))
			var l := Vector3(p.x + perp.x * half, y, p.y + perp.y * half)
			var r := Vector3(p.x - perp.x * half, y, p.y - perp.y * half)
			if has_prev:
				for v: Vector3 in [prev_l, prev_r, l, prev_r, r, l]:
					st.add_vertex(v)
			prev_l = l
			prev_r = r
			has_prev = true
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "HorizonRiver"
	mi.mesh = st.commit()
	var m := _water_mat(true)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# Pedras na margem e na cachoeira.
	var rock := _mat(Color(0.50, 0.48, 0.45), 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 313
	for i: int in range(60):
		var seg: int = rng.randi_range(0, RIVER.size() - 2)
		var t: float = rng.randf()
		var p := Vector2(RIVER[seg].x, RIVER[seg].y).lerp(Vector2(RIVER[seg + 1].x, RIVER[seg + 1].y), t)
		var side: float = -1.0 if rng.randf() < 0.5 else 1.0
		var off := Vector2(rng.randf_range(5.0, 8.0) * side, rng.randf_range(-2.0, 2.0))
		var q: Vector2 = p + off
		var y: float = height_at(q.x, q.y)
		var rm := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = rng.randf_range(0.6, 1.6)
		sm.height = sm.radius * 1.3
		sm.radial_segments = 6
		sm.rings = 3
		rm.mesh = sm
		rm.material_override = rock
		rm.position = Vector3(q.x, y + 0.1, q.y)
		rm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(rm)
	# Ponte de pedra em arco sobre o rio.
	var bz: float = -30.0
	var rx: float = -192.0
	var bed: float = river_info(rx, bz).y
	var stone := _mat(Color(0.66, 0.62, 0.56), 1.0)
	var deck_y: float = bed + 2.6
	_box(self, Vector3(rx, deck_y, bz), Vector3(18.0, 0.6, 3.6), stone)
	for side: float in [-1.0, 1.0]:
		_box(self, Vector3(rx, deck_y + 0.6, bz + side * 1.7), Vector3(18.0, 0.7, 0.3), stone)
		_box(self, Vector3(rx + side * 8.2, deck_y - 1.6, bz), Vector3(1.6, 3.4, 3.6), stone)


# ---------------------------------------------------------------- floresta, cabana e casinhas

func _build_cabin() -> void:
	var y: float = height_at(CABIN_POS.x, CABIN_POS.y)
	var root := Node3D.new()
	root.name = "Cabana"
	root.position = Vector3(CABIN_POS.x, y, CABIN_POS.y)
	root.rotation.y = 0.35
	add_child(root)
	var logs := _mat(Color(0.50, 0.32, 0.18), 1.0)
	_box(root, Vector3(0.0, 1.6, 0.0), Vector3(7.0, 3.4, 5.5), logs)
	_box(root, Vector3(0.0, -0.6, 0.0), Vector3(7.6, 1.6, 6.1), _mat(Color(0.45, 0.43, 0.40), 1.0))
	var roof := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(8.4, 2.6, 6.8)
	roof.mesh = pm
	roof.material_override = _mat(Color(0.82, 0.16, 0.18), 1.0)
	roof.position = Vector3(0.0, 4.6, 0.0)
	root.add_child(roof)
	_box(root, Vector3(2.4, 5.0, 1.2), Vector3(0.8, 2.6, 0.8), _mat(Color(0.45, 0.43, 0.40), 1.0))
	var win := _glow_mat(Color(1.0, 0.74, 0.38))
	_night_glow.append(win)
	for wx: float in [-2.0, 1.8]:
		_box(root, Vector3(wx, 1.9, -2.78), Vector3(1.2, 1.1, 0.08), win)
	_box(root, Vector3(-0.1, 1.2, -2.78), Vector3(1.0, 2.2, 0.08), _mat(Color(0.32, 0.20, 0.12), 1.0))


func _build_houses() -> void:
	# Casinhas de um ou dois andares: base de pedra, paredes claras com janelas, porta, telhado com beiral e chaminé.
	var rng := RandomNumberGenerator.new()
	rng.seed = 2611
	var parts: Dictionary = {"base": [], "body": [], "roof": [], "door": [], "chimney": [], "step": []}
	var cols: Dictionary = {"body": [], "roof": []}
	var walls: Array[Color] = [Color(0.97, 0.92, 0.82), Color(0.98, 0.84, 0.74), Color(0.80, 0.90, 0.88), Color(0.99, 0.93, 0.70), Color(0.90, 0.86, 0.95), Color(0.96, 0.96, 0.93)]
	var roof_palette: Array[Color] = [Color(0.80, 0.18, 0.20), Color(0.16, 0.52, 0.58), Color(0.90, 0.48, 0.18), Color(0.42, 0.32, 0.58), Color(0.62, 0.30, 0.20)]
	var placed: Array[Vector2] = []
	var tries: int = 0
	while placed.size() < 130 and tries < 12000:
		tries += 1
		var x: float = rng.randf_range(-290.0, 290.0)
		var z: float = rng.randf_range(-290.0, 260.0)
		if maxf(absf(x), absf(z)) < 145.0:
			continue
		var l: float = Vector2(x, z).length()
		var north: float = smoothstep(0.45, 0.9, -z / l)
		if north < 0.5 and rng.randf() < 0.6:
			continue
		if forest_f(x, z) > 0.4 or (absf(z - AVENUE_Z) < 30.0 and absf(x) < 215.0):
			continue
		if x < -95.0 and river_info(x, z).x < 26.0:
			continue
		if absf(x - ORLA_X) < 14.0 and z > 100.0:
			continue
		if z > coast_z(x) - 34.0:
			continue
		var y: float = height_at(x, z)
		var slope: float = absf(height_at(x + 4.0, z) - y) + absf(height_at(x, z + 4.0) - y) + absf(height_at(x - 4.0, z) - y)
		if slope > 2.2:
			continue
		var p := Vector2(x, z)
		var crowded: bool = false
		for q: Vector2 in placed:
			if p.distance_to(q) < 16.0:
				crowded = true
				break
		if crowded:
			continue
		placed.append(p)
		var w: float = rng.randf_range(6.0, 8.0)
		var d: float = rng.randf_range(5.5, 7.0)
		var hh: float = 3.0 if rng.randf() < 0.7 else 5.6
		var yaw: float = atan2(-x, -z) + rng.randf_range(-0.35, 0.35)
		var hx := Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z))
		(parts["base"] as Array).append(hx * Transform3D(Basis().scaled(Vector3(w + 0.3, 2.6, d + 0.3)), Vector3(0.0, -0.9, 0.0)))
		(parts["body"] as Array).append(hx * Transform3D(Basis().scaled(Vector3(w, hh, d)), Vector3(0.0, 0.4 + hh * 0.5, 0.0)))
		(cols["body"] as Array).append(walls[rng.randi_range(0, walls.size() - 1)])
		var roof_h: float = rng.randf_range(1.8, 2.4)
		(parts["roof"] as Array).append(hx * Transform3D(Basis().scaled(Vector3(w + 1.0, roof_h, d + 1.2)), Vector3(0.0, 0.4 + hh + roof_h * 0.5, 0.0)))
		(cols["roof"] as Array).append(roof_palette[rng.randi_range(0, roof_palette.size() - 1)])
		var door_x: float = rng.randf_range(-w * 0.25, w * 0.25)
		(parts["door"] as Array).append(hx * Transform3D(Basis().scaled(Vector3(1.0, 2.0, 0.1)), Vector3(door_x, 0.4 + 1.0, d * 0.5 + 0.03)))
		(parts["step"] as Array).append(hx * Transform3D(Basis().scaled(Vector3(1.6, 0.3, 0.9)), Vector3(door_x, 0.25, d * 0.5 + 0.45)))
		(parts["chimney"] as Array).append(hx * Transform3D(Basis().scaled(Vector3(0.7, roof_h + 1.2, 0.7)), Vector3(w * 0.28, 0.4 + hh + roof_h * 0.6, -d * 0.18)))
	if placed.is_empty():
		return
	var sh := Shader.new()
	sh.code = SKYLINE_SHADER
	_house_mat = ShaderMaterial.new()
	_house_mat.shader = sh
	_house_mat.set_shader_parameter("cell", Vector2(2.3, 2.8))
	_house_mat.set_shader_parameter("floor_offset", 0.7)
	var body := BoxMesh.new()
	body.material = _house_mat
	_multimesh("HorizonHouses", body, parts["body"], cols["body"])
	var prism := PrismMesh.new()
	var roof_mat := StandardMaterial3D.new()
	roof_mat.vertex_color_use_as_albedo = true
	roof_mat.roughness = 1.0
	roof_mat.metallic_specular = 0.2
	prism.material = roof_mat
	_multimesh("HorizonHouseRoofs", prism, parts["roof"], cols["roof"])
	for key: String in ["base", "door", "chimney", "step"]:
		var bx := BoxMesh.new()
		var c: Color = {"base": Color(0.55, 0.52, 0.49), "door": Color(0.42, 0.26, 0.16), "chimney": Color(0.62, 0.36, 0.28), "step": Color(0.62, 0.60, 0.56)}[key]
		bx.material = _mat(c, 1.0)
		var arr: Array[Transform3D] = []
		arr.assign(parts[key])
		var white_cols: Array[Color] = []
		white_cols.resize(arr.size())
		white_cols.fill(Color.WHITE)
		_multimesh("HorizonHouse_" + key, bx, arr, white_cols)


func _multimesh(node_name: String, mesh: Mesh, xforms: Array, cols: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i: int in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, cols[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _glow_mat(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 1.5
	return m


# ---------------------------------------------------------------- utilidades

func _mat(col: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic_specular = 0.25
	return m


func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
