extends RefCounted
## Vizinhança da casa do jogador (Lote 1 da cidade, 2026-12-04).
## Troca 4 prédios de fundo em volta da casa por casas cozy e uma lanchonete, todas procedurais:
##   - Torre Oeste          -> Lanchonete com toldo listrado, deck com mesas e hambúrguer gigante no telhado
##   - Residencial Alameda  -> dois sobrados (2 andares e 1 andar)
##   - Residencial Pinheiros -> sobrado atrás da casa do jogador
##   - Edificio Horizonte   -> duas casas baixas
## O lote vazio ao lado da casa fica livre (reservado para o editor de pista).
##
## Padrão do kit: cada construção vira UMA malha com uma superfície por material (poucas draw calls).
## Janelas acendem à noite pelo DayNightSkyController; telhados, portas e venezianas usam cores candy.

## Lote 1: Torre Oeste, Alameda, Pinheiros, Horizonte. Lote 3: Hotel Rota (ao lado do Bar 88) e Galeria Central (em frente).
## Lote 7: Residencial Cedro (atrás da casa ao lado do bar).
const REPLACED: Array[String] = ["Torre Oeste", "Residencial Alameda", "Residencial Pinheiros", "Edificio Horizonte", "Hotel Rota", "Galeria Central", "Residencial Cedro"]
## Prédios que não ganham térreo comercial (Torre Leste: lote reservado para a garagem dos vilões).
const NO_STOREFRONT: Array[String] = ["Torre Leste"]
const GROUND_Y: float = 0.27
const FLOOR_H: float = 3.0
const PLINTH_TOP: float = 0.45

const TREE_ROUND: String = "res://assets/models/vegetation/street/arvore_rua_redonda.glb"
const TREE_COLUMN: String = "res://assets/models/vegetation/street/arvore_rua_coluna.glb"
const TREE_RED: String = "res://assets/models/vegetation/street/arvore_rua_vermelha.glb"
const BUSH: String = "res://assets/city_props/nature/bush_flowers.glb"
const BUSH_LARGE: String = "res://assets/city_props/nature/bush_large_flowers.glb"
const FLOWERS: Array[String] = [
	"res://assets/city_props/nature/flower_clump_1.glb",
	"res://assets/city_props/nature/flower_clump_3.glb",
	"res://assets/city_props/nature/flower_clump_5.glb",
]

const C_TRIM := Color(0.97, 0.95, 0.90)
const C_STONE := Color(0.60, 0.57, 0.53)
const C_BRICK := Color(0.66, 0.36, 0.28)
const C_GRASS := Color(0.36, 0.60, 0.24)
const C_PATH := Color(0.74, 0.71, 0.66)
const C_WOOD := Color(0.62, 0.42, 0.26)
const C_DARK := Color(0.20, 0.22, 0.26)

var _mats: Dictionary = {}
var _sts: Dictionary = {}
var _sky: Node = null
var _win_lit: StandardMaterial3D
var _win_dark: StandardMaterial3D
var _shop_glass: StandardMaterial3D
var _vitrine: StandardMaterial3D
var _lamp: StandardMaterial3D
var _root: Node3D
var _props: Dictionary = {}
var _body: StaticBody3D


## Corta os prédios antigos da malha da cidade e monta a vizinhança nova. Devolve o nó raiz.
static func build(city_root: Node3D, sky: Node, colliders: Array) -> Node3D:
	var self_ref = load("res://scripts/city/city_v3_neighborhood.gd").new()
	return self_ref._build(city_root, sky, colliders)


## Lote 2 (2026-12-04): enche os vazios dos lados do Rivals Café (sorveteria, banca de flores, jardinzinho).
static func build_cafe_block(city_root: Node3D, sky: Node) -> Node3D:
	var self_ref = load("res://scripts/city/city_v3_neighborhood.gd").new()
	return self_ref._build_cafe_block(city_root, sky)


## Lote 3 (2026-12-04): casa ao lado do Bar Rota 88 e oficina de tunagem do outro lado da avenida.
static func build_bar_block(city_root: Node3D, sky: Node) -> Node3D:
	var self_ref = load("res://scripts/city/city_v3_neighborhood.gd").new()
	return self_ref._build_bar_block(city_root, sky)


## Lotes 4 e 6 (2026-12-04): estacionamento ao lado do Rivals Shop e remodelagem do Posto Octane.
static func build_shop_and_posto(city_root: Node3D, sky: Node) -> Node3D:
	var self_ref = load("res://scripts/city/city_v3_neighborhood.gd").new()
	return self_ref._build_shop_and_posto(city_root, sky)


## Lote 7 (2026-12-04): casas no lote do Residencial Cedro e térreo comercial nos prédios que ficaram.
static func build_storefronts(city_root: Node3D, sky: Node, colliders: Array) -> Node3D:
	var self_ref = load("res://scripts/city/city_v3_neighborhood.gd").new()
	return self_ref._build_storefronts(city_root, sky, colliders)


## Tira do manifesto os colisores dos prédios trocados (o controlador chama antes de criar colisores e ACs).
static func filter_colliders(colliders: Array) -> Array:
	var out: Array = []
	for e: Variant in colliders:
		if e is Dictionary and str((e as Dictionary).get("name", "")) in REPLACED:
			continue
		out.append(e)
	return out


func _build(city_root: Node3D, sky: Node, colliders: Array) -> Node3D:
	_sky = sky
	_root = Node3D.new()
	_root.name = "VizinhancaCasa"
	city_root.add_child(_root)
	_body = StaticBody3D.new()
	_body.name = "VizinhancaColisao"
	_root.add_child(_body)
	_make_shared_materials()
	_strip_old_buildings(city_root, colliders)

	# Lanchonete no lote da Torre Oeste (frente para a avenida, +Z).
	_lanchonete(Transform3D(Basis(), Vector3(-85.0, GROUND_Y, 20.6)))
	# Sobrados no lote do Residencial Alameda.
	_house_lot(Transform3D(Basis(), Vector3(-65.6, GROUND_Y, 20.4)), {
		"w": 7.6, "d": 8.0, "floors": 2, "wall": Color(0.70, 0.87, 0.80), "roof": Color(0.80, 0.17, 0.19),
		"door": Color(0.98, 0.80, 0.30), "shutter": Color(0.16, 0.48, 0.52), "seed": 11, "yard": 3.2, "door_slot": 0,
	})
	_house_lot(Transform3D(Basis(), Vector3(-56.2, GROUND_Y, 20.9)), {
		"w": 8.2, "d": 7.2, "floors": 1, "wall": Color(0.99, 0.89, 0.62), "roof": Color(0.17, 0.46, 0.56),
		"door": Color(0.82, 0.20, 0.22), "shutter": Color(0.82, 0.20, 0.22), "seed": 23, "yard": 3.4, "door_slot": 1,
	})
	# Sobrado atrás da casa do jogador (frente para o anel externo, +Z).
	_house_lot(Transform3D(Basis(), Vector3(-84.0, GROUND_Y, 87.4)), {
		"w": 9.2, "d": 8.0, "floors": 2, "wall": Color(0.98, 0.79, 0.68), "roof": Color(0.44, 0.30, 0.56),
		"door": Color(0.17, 0.46, 0.56), "shutter": Color(0.98, 0.97, 0.93), "seed": 37, "yard": 3.6, "door_slot": 1,
	})
	# Duas casas baixas no lote do Edificio Horizonte.
	_house_lot(Transform3D(Basis(), Vector3(-63.2, GROUND_Y, 85.2)), {
		"w": 8.0, "d": 7.0, "floors": 1, "wall": Color(0.76, 0.84, 0.97), "roof": Color(0.78, 0.38, 0.22),
		"door": Color(0.82, 0.20, 0.22), "shutter": Color(0.98, 0.97, 0.93), "seed": 41, "yard": 3.6, "door_slot": 0,
	})
	_house_lot(Transform3D(Basis(), Vector3(-52.4, GROUND_Y, 85.0)), {
		"w": 7.4, "d": 7.6, "floors": 2, "wall": Color(0.97, 0.94, 0.86), "roof": Color(0.20, 0.32, 0.56),
		"door": Color(0.80, 0.17, 0.19), "shutter": Color(0.80, 0.17, 0.19), "seed": 53, "yard": 3.6, "door_slot": 1,
	})
	_commit("VizinhancaMalha")
	return _root


func _begin(city_root: Node3D, sky: Node, root_name: String) -> void:
	_sky = sky
	_root = Node3D.new()
	_root.name = root_name
	city_root.add_child(_root)
	_body = StaticBody3D.new()
	_body.name = root_name + "Colisao"
	_root.add_child(_body)
	_make_shared_materials()


func _build_cafe_block(city_root: Node3D, sky: Node) -> Node3D:
	_begin(city_root, sky, "QuarteiraoCafe")
	# Leste do café: sorveteria virada para a avenida (-Z) e jardinzinho atrás dela.
	var yaw_av := Basis(Vector3.UP, PI)
	_sorveteria(Transform3D(yaw_av, Vector3(0.2, GROUND_Y, 61.2)))
	_pocket_garden(Transform3D(yaw_av, Vector3(0.2, GROUND_Y, 72.0)))
	# Oeste do café: banca de flores na frente e bicicletário com banco atrás.
	_flower_stand(Transform3D(yaw_av, Vector3(-28.9, GROUND_Y, 56.2)))
	_bike_corner(Transform3D(yaw_av, Vector3(-28.9, GROUND_Y, 64.5)))
	_commit("QuarteiraoCafeMalha")
	return _root


func _build_bar_block(city_root: Node3D, sky: Node) -> Node3D:
	_begin(city_root, sky, "QuarteiraoBar")
	var yaw_av := Basis(Vector3.UP, PI)
	# Lote do Hotel Rota (leste do bar): sobrado virado para a avenida e garagenzinha com entrada de carro.
	_house_lot(Transform3D(yaw_av, Vector3(86.5, GROUND_Y, 66.0)), {
		"w": 9.6, "d": 8.2, "floors": 2, "wall": Color(0.99, 0.88, 0.70), "roof": Color(0.17, 0.46, 0.56),
		"door": Color(0.84, 0.17, 0.18), "shutter": Color(0.17, 0.46, 0.56), "seed": 61, "yard": 3.8, "door_slot": 2,
	})
	_carport(Transform3D(yaw_av, Vector3(77.2, GROUND_Y, 66.4)))
	# Lote da Galeria Central (em frente ao bar): oficina de tunagem virada para a avenida (+Z).
	_oficina(Transform3D(Basis(), Vector3(62.0, GROUND_Y, 18.6)))
	_commit("QuarteiraoBarMalha")
	return _root


func _build_shop_and_posto(city_root: Node3D, sky: Node) -> Node3D:
	_begin(city_root, sky, "RivalsShopEPosto")
	_shop_parking()
	_posto_upgrade(city_root)
	_commit("RivalsShopEPostoMalha")
	return _root


func _build_storefronts(city_root: Node3D, sky: Node, colliders: Array) -> Node3D:
	_begin(city_root, sky, "TerreoComercial")
	# Lote do Residencial Cedro (x 75,6–94,4, z 79–97): duas casas viradas para o anel externo (+Z).
	_house_lot(Transform3D(Basis(), Vector3(80.0, GROUND_Y, 86.6)), {
		"w": 7.8, "d": 7.4, "floors": 1, "wall": Color(0.98, 0.80, 0.70), "roof": Color(0.80, 0.17, 0.19),
		"door": Color(0.17, 0.46, 0.56), "shutter": Color(0.17, 0.46, 0.56), "seed": 71, "yard": 3.6, "door_slot": 1,
	})
	_house_lot(Transform3D(Basis(), Vector3(90.2, GROUND_Y, 86.2)), {
		"w": 7.2, "d": 7.8, "floors": 2, "wall": Color(0.76, 0.88, 0.80), "roof": Color(0.44, 0.30, 0.56),
		"door": Color(0.99, 0.80, 0.30), "shutter": Color(0.98, 0.97, 0.93), "seed": 83, "yard": 3.4, "door_slot": 0,
	})
	var walls: Dictionary = _ground_floor_walls(city_root, colliders)
	var idx: int = 0
	for name: Variant in walls.keys():
		if str(name) in NO_STOREFRONT:
			continue
		_storefronts_for(walls[name] as AABB, idx)
		idx += 1
	_commit("TerreoComercialMalha")
	return _root


## Contorno real do térreo de cada prédio que ficou (vértices entre 0,6 e 3 m de altura dentro do colisor).
func _ground_floor_walls(city_root: Node3D, colliders: Array) -> Dictionary:
	var out: Dictionary = {}
	var mi: MeshInstance3D = city_root.find_child("Sector_10_Edificios", true, false) as MeshInstance3D
	if mi == null or mi.mesh == null:
		return out
	var boxes: Array[Array] = []
	for e: Variant in colliders:
		if not (e is Dictionary):
			continue
		var d: Dictionary = e as Dictionary
		var c: Array = d.get("center", [0, 0, 0])
		var sz: Array = d.get("size", [1, 1, 1])
		boxes.append([str(d.get("name", "")), Rect2(float(c[0]) - float(sz[0]) * 0.5 - 0.5, float(c[2]) - float(sz[2]) * 0.5 - 0.5, float(sz[0]) + 1.0, float(sz[2]) + 1.0)])
	var xf: Transform3D = mi.global_transform
	for s2: int in range(mi.mesh.get_surface_count()):
		var arrays: Array = mi.mesh.surface_get_arrays(s2)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for v: Vector3 in verts:
			var p: Vector3 = xf * v
			if p.y < 0.6 or p.y > 3.0:
				continue
			for b: Array in boxes:
				if (b[1] as Rect2).has_point(Vector2(p.x, p.z)):
					var key: String = b[0]
					if out.has(key):
						out[key] = (out[key] as AABB).expand(p)
					else:
						out[key] = AABB(p, Vector3.ZERO)
					break
	return out


## Vitrines no térreo das faces que dão para uma rua a menos de 7 m.
func _storefronts_for(wall: AABB, idx: int) -> void:
	var x0: float = wall.position.x
	var x1: float = wall.end.x
	var z0: float = wall.position.z
	var z1: float = wall.end.z
	# Ruas: [eixo, coordenada, meia largura]. Avenida z 40; ruas x ±40 e z -40; anel ±104.
	var roads_z: Array[Vector2] = [Vector2(40.0, 9.2), Vector2(-40.0, 5.5), Vector2(104.0, 5.0), Vector2(-104.0, 5.0)]
	var roads_x: Array[Vector2] = [Vector2(40.0, 5.5), Vector2(-40.0, 5.5), Vector2(104.0, 5.0), Vector2(-104.0, 5.0)]
	var faces: Array[Array] = []
	for r: Vector2 in roads_z:
		if r.x > z1 and r.x - r.y - z1 < 7.0:
			faces.append([Basis(), Vector3((x0 + x1) * 0.5, GROUND_Y, z1), x1 - x0])
		if r.x < z0 and z0 - (r.x + r.y) < 7.0:
			faces.append([Basis(Vector3.UP, PI), Vector3((x0 + x1) * 0.5, GROUND_Y, z0), x1 - x0])
	for r: Vector2 in roads_x:
		if r.x > x1 and r.x - r.y - x1 < 7.0:
			faces.append([Basis(Vector3.UP, PI * 0.5), Vector3(x1, GROUND_Y, (z0 + z1) * 0.5), z1 - z0])
		if r.x < x0 and x0 - (r.x + r.y) < 7.0:
			faces.append([Basis(Vector3.UP, -PI * 0.5), Vector3(x0, GROUND_Y, (z0 + z1) * 0.5), z1 - z0])
	var palettes: Array[Array] = [
		[Color(0.86, 0.18, 0.20), Color(0.97, 0.95, 0.90)],
		[Color(0.13, 0.50, 0.56), Color(0.97, 0.95, 0.90)],
		[Color(1.0, 0.80, 0.22), Color(0.86, 0.18, 0.20)],
		[Color(0.98, 0.60, 0.74), Color(0.97, 0.95, 0.90)],
		[Color(0.36, 0.30, 0.62), Color(1.0, 0.80, 0.22)],
		[Color(0.20, 0.52, 0.36), Color(0.97, 0.95, 0.90)],
	]
	for fi: int in range(faces.size()):
		var f: Array = faces[fi]
		var pal: Array = palettes[(idx * 2 + fi) % palettes.size()]
		_storefront_row(Transform3D(f[0] as Basis, f[1] as Vector3), float(f[2]), pal[0], pal[1], idx * 7 + fi)


## Uma fileira de lojinhas: base, vitrines acesas com moldura, porta, toldo listrado, placa (sem texto) e floreiras.
## Origem no pé da parede, +Z para fora.
func _storefront_row(xf: Transform3D, length: float, c1: Color, c2: Color, seed_i: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + seed_i
	var usable: float = length - 1.2
	if usable < 4.0:
		return
	var n: int = maxi(1, int(usable / 5.6))
	var uw: float = usable / float(n)
	var trim := _m(C_TRIM)
	var dark := _m(Color(0.22, 0.24, 0.28))
	_box(xf, Vector3(0.0, 0.25, 0.12), Vector3(usable + 0.4, 0.5, 0.24), dark)
	_box(xf, Vector3(0.0, 3.35, 0.1), Vector3(usable + 0.4, 0.14, 0.2), trim)
	for i: int in range(n):
		var cx: float = -usable * 0.5 + uw * (i + 0.5)
		var a: Color = c1 if i % 2 == 0 else c2
		var b: Color = c2 if i % 2 == 0 else c1
		var door_left: bool = rng.randf() < 0.5
		var door_x: float = cx + (-uw * 0.5 + 0.9 if door_left else uw * 0.5 - 0.9)
		var gx0: float = cx - uw * 0.5 + (1.6 if door_left else 0.35)
		var gx1: float = cx + uw * 0.5 - (0.35 if door_left else 1.6)
		# Vitrine.
		_box(xf, Vector3((gx0 + gx1) * 0.5, 1.75, 0.03), Vector3(gx1 - gx0, 2.3, 0.06), _vitrine)
		_box(xf, Vector3((gx0 + gx1) * 0.5, 0.58, 0.14), Vector3(gx1 - gx0 + 0.2, 0.12, 0.26), trim)
		for gx: float in [gx0, (gx0 + gx1) * 0.5, gx1]:
			_box(xf, Vector3(gx, 1.75, 0.08), Vector3(0.12, 2.4, 0.12), _m(a.darkened(0.2)))
		_box(xf, Vector3((gx0 + gx1) * 0.5, 2.92, 0.08), Vector3(gx1 - gx0 + 0.12, 0.12, 0.12), _m(a.darkened(0.2)))
		# Bandeira de vidro e produtos na vitrine (quebra o painel liso de dia).
		_box(xf, Vector3((gx0 + gx1) * 0.5, 2.45, 0.08), Vector3(gx1 - gx0, 0.08, 0.1), _m(a.darkened(0.2)))
		var goods: Array[Color] = [Color(1.0, 0.80, 0.22), Color(0.98, 0.60, 0.74), Color(0.13, 0.50, 0.56), Color(0.97, 0.95, 0.90)]
		var gn: int = maxi(2, int((gx1 - gx0) / 0.9))
		for g: int in range(gn):
			var gxp: float = gx0 + (gx1 - gx0) * (g + 0.5) / float(gn)
			var gh: float = 0.25 + rng.randf() * 0.35
			_box(xf, Vector3(gxp, 0.64 + gh * 0.5, 0.12), Vector3(0.4, gh, 0.14), _m(goods[(g + seed_i) % goods.size()]))
		# Porta.
		_box(xf, Vector3(door_x, 1.25, 0.03), Vector3(1.0, 2.3, 0.06), _vitrine)
		_box(xf, Vector3(door_x, 2.45, 0.08), Vector3(1.24, 0.12, 0.12), _m(a.darkened(0.2)))
		for sx: float in [-0.56, 0.56]:
			_box(xf, Vector3(door_x + sx, 1.25, 0.08), Vector3(0.12, 2.4, 0.12), _m(a.darkened(0.2)))
		# Toldo listrado.
		var stripes: int = maxi(4, int((uw - 0.3) / 0.55))
		var sw: float = (uw - 0.3) / float(stripes)
		for k: int in range(stripes):
			var sx2: float = cx - (uw - 0.3) * 0.5 + sw * (k + 0.5)
			var col: Material = _m(a) if k % 2 == 0 else _m(b)
			_box_b(xf, Basis(Vector3.RIGHT, 0.4), Vector3(sx2, 3.1, 0.55), Vector3(sw + 0.005, 0.07, 1.2), col)
			_box(xf, Vector3(sx2, 2.74, 1.1), Vector3(sw + 0.005, 0.24, 0.04), col)
		# Placa sem texto: moldura colorida com miolo claro e um ícone simples.
		_box(xf, Vector3(cx, 3.75, 0.1), Vector3(minf(uw - 1.0, 3.6), 0.7, 0.16), _m(a))
		_box(xf, Vector3(cx, 3.75, 0.2), Vector3(minf(uw - 1.0, 3.6) - 0.3, 0.42, 0.04), _m(b))
		_box(xf, Vector3(cx - minf(uw - 1.0, 3.6) * 0.5 + 0.45, 3.75, 0.24), Vector3(0.3, 0.3, 0.04), _m(a))
		_box(xf, Vector3(cx + uw * 0.35, 3.3, 0.14), Vector3(0.26, 0.12, 0.18), _lamp)
		# Floreira ao lado da vitrine.
		var px: float = gx1 - 0.6 if door_left else gx0 + 0.6
		_box(xf, Vector3(px, 0.3, 0.55), Vector3(1.0, 0.6, 0.5), _m(C_WOOD))
		_prop(FLOWERS[(seed_i + i) % FLOWERS.size()], xf * Vector3(px, 0.6, 0.55), float(i), 0.85)


# ------------------------------------------------------------------ remoção dos prédios antigos

func _strip_old_buildings(city_root: Node3D, colliders: Array) -> void:
	var mi: MeshInstance3D = city_root.find_child("Sector_10_Edificios", true, false) as MeshInstance3D
	if mi == null or not (mi.mesh is ArrayMesh):
		return
	var boxes: Array[AABB] = []
	for e: Variant in colliders:
		if not (e is Dictionary):
			continue
		var d: Dictionary = e as Dictionary
		if not (str(d.get("name", "")) in REPLACED):
			continue
		var c: Array = d.get("center", [0, 0, 0])
		var s: Array = d.get("size", [1, 1, 1])
		var size := Vector3(float(s[0]) + 1.2, float(s[1]) + 6.0, float(s[2]) + 1.2)
		boxes.append(AABB(Vector3(float(c[0]) - size.x * 0.5, -0.5, float(c[2]) - size.z * 0.5), size))
	if boxes.is_empty():
		return
	var src: ArrayMesh = mi.mesh as ArrayMesh
	var xf: Transform3D = mi.global_transform if mi.is_inside_tree() else mi.transform
	var out := ArrayMesh.new()
	var overrides: Array[Material] = []
	for s: int in range(src.get_surface_count()):
		var arrays: Array = src.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if not idx.is_empty() and src.surface_get_primitive_type(s) == Mesh.PRIMITIVE_TRIANGLES:
			var kept := PackedInt32Array()
			for t: int in range(0, idx.size(), 3):
				var centroid: Vector3 = xf * ((verts[idx[t]] + verts[idx[t + 1]] + verts[idx[t + 2]]) / 3.0)
				var inside: bool = false
				for b: AABB in boxes:
					if b.has_point(centroid):
						inside = true
						break
				if not inside:
					kept.append(idx[t])
					kept.append(idx[t + 1])
					kept.append(idx[t + 2])
			if kept.is_empty():
				continue
			arrays[Mesh.ARRAY_INDEX] = kept
		out.add_surface_from_arrays(src.surface_get_primitive_type(s), arrays)
		out.surface_set_material(out.get_surface_count() - 1, src.surface_get_material(s))
		overrides.append(mi.get_surface_override_material(s))
	mi.mesh = out
	for s: int in range(overrides.size()):
		mi.set_surface_override_material(s, overrides[s])


# ------------------------------------------------------------------ casas

func _house_lot(xf: Transform3D, p: Dictionary) -> void:
	_house(xf, p)
	_yard(xf, p)


func _house(xf: Transform3D, p: Dictionary) -> void:
	var w: float = p["w"]
	var d: float = p["d"]
	var floors: int = p["floors"]
	var wall_c: Color = p["wall"]
	var roof_c: Color = p["roof"]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p["seed"])
	var wall_h: float = floors * FLOOR_H + 0.2
	var top: float = PLINTH_TOP + wall_h
	var wall := _m(wall_c)

	_box(xf, Vector3(0.0, (PLINTH_TOP - 0.3) * 0.5, 0.0), Vector3(w + 0.24, PLINTH_TOP + 0.3, d + 0.24), _m(C_STONE))
	_box(xf, Vector3(0.0, PLINTH_TOP + wall_h * 0.5, 0.0), Vector3(w, wall_h, d), wall)
	for f: int in range(1, floors):
		_box(xf, Vector3(0.0, PLINTH_TOP + f * FLOOR_H, 0.0), Vector3(w + 0.12, 0.16, d + 0.12), _m(C_TRIM))
	_box(xf, Vector3(0.0, top - 0.09, 0.0), Vector3(w + 0.16, 0.18, d + 0.16), _m(C_TRIM))
	# Cantoneiras claras.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(xf, Vector3(sx * (w * 0.5 - 0.06), PLINTH_TOP + wall_h * 0.5, sz * (d * 0.5 - 0.06)), Vector3(0.24, wall_h, 0.24), _m(C_TRIM))
	_gable_roof(xf, w, d, top, roof_c, wall)
	var rh: float = d * 0.36
	_box(xf, Vector3(w * 0.27, top + rh * 0.55 + 0.5, -d * 0.2), Vector3(0.8, rh + 1.3, 0.8), _m(C_BRICK))
	_box(xf, Vector3(w * 0.27, top + rh * 1.1 + 1.2, -d * 0.2), Vector3(0.95, 0.14, 0.95), _m(C_STONE))

	# Fachada da frente: porta no slot escolhido, janelas com veneziana e floreira.
	var slots: int = maxi(2, int(w / 2.6))
	var door_slot: int = clampi(int(p.get("door_slot", 0)), 0, slots - 1)
	var front := Basis()
	for f: int in range(floors):
		var y: float = PLINTH_TOP + f * FLOOR_H + 1.55
		for i: int in range(slots):
			var x: float = lerpf(-w * 0.5 + 1.4, w * 0.5 - 1.4, float(i) / float(slots - 1))
			var face := xf * Transform3D(front, Vector3(x, y, d * 0.5))
			if f == 0 and i == door_slot:
				_door(xf * Transform3D(front, Vector3(x, PLINTH_TOP, d * 0.5)), p["door"])
				continue
			_window(face, rng, true, p["shutter"], f == 0)
	# Laterais e fundos.
	for side: int in range(3):
		var basis := Basis(Vector3.UP, [PI * 0.5, -PI * 0.5, PI][side])
		var span: float = d if side < 2 else w
		var off: float = w * 0.5 if side < 2 else d * 0.5
		var n: int = maxi(1, int(span / 3.4))
		for f: int in range(floors):
			var y: float = PLINTH_TOP + f * FLOOR_H + 1.55
			for i: int in range(n):
				var t: float = 0.0 if n == 1 else lerpf(-span * 0.5 + 1.5, span * 0.5 - 1.5, float(i) / float(n - 1))
				var local := Transform3D(basis, Vector3.ZERO) * Transform3D(Basis(), Vector3(t, y, off))
				_window(xf * local, rng, false, p["shutter"], false)
	_add_collision(xf, Vector3(0.0, PLINTH_TOP + wall_h * 0.5, 0.0), Vector3(w + 0.3, wall_h + PLINTH_TOP, d + 0.3))


## Telhado de duas águas com beiral: cumeeira ao longo de X, empenas na cor da parede.
func _gable_roof(xf: Transform3D, w: float, d: float, top: float, roof_c: Color, wall: Material) -> void:
	var rh: float = d * 0.36
	var hw: float = w * 0.5
	var hd: float = d * 0.5
	for sx: float in [-1.0, 1.0]:
		var a := Vector3(sx * hw, top, hd)
		var b := Vector3(sx * hw, top, -hd)
		var c := Vector3(sx * hw, top + rh, 0.0)
		if sx > 0.0:
			_tri(xf, a, c, b, wall)
		else:
			_tri(xf, b, c, a, wall)
	var ang: float = atan2(rh, hd)
	var slope: float = sqrt(hd * hd + rh * rh)
	var over: float = 0.55
	var t: float = 0.2
	var roof := _m(roof_c)
	for sz: float in [1.0, -1.0]:
		var basis := Basis(Vector3.RIGHT, ang * sz)
		var n: Vector3 = basis.y
		var down := Vector3(0.0, -sin(ang), cos(ang) * sz)
		var center := Vector3(0.0, top + rh * 0.5, hd * 0.5 * sz) + n * (t * 0.5) + down * (over * 0.5)
		_box_b(xf, basis, center, Vector3(w + 0.8, t, slope + over), roof)
		# Faixa mais escura na beira do telhado.
		var eave := center + down * ((slope + over) * 0.5 - 0.12) + n * 0.02
		_box_b(xf, basis, eave, Vector3(w + 0.84, t + 0.04, 0.24), _m(roof_c.darkened(0.25)))
	_box(xf, Vector3(0.0, top + rh + 0.08, 0.0), Vector3(w + 0.9, 0.18, 0.36), _m(roof_c.darkened(0.25)))


## Janela no plano local da fachada (+Z = para fora, origem no centro da janela).
func _window(face: Transform3D, rng: RandomNumberGenerator, front: bool, shutter_c: Color, flower_box: bool) -> void:
	var trim := _m(C_TRIM)
	var glass: Material = _win_lit if rng.randf() < 0.72 else _win_dark
	var ww: float = 1.1
	var wh: float = 1.4
	_box(face, Vector3(0.0, 0.0, 0.02), Vector3(ww, wh, 0.06), glass)
	_box(face, Vector3(0.0, wh * 0.5 + 0.07, 0.07), Vector3(ww + 0.3, 0.14, 0.14), trim)
	_box(face, Vector3(0.0, -wh * 0.5 - 0.06, 0.1), Vector3(ww + 0.42, 0.12, 0.24), trim)
	for sx: float in [-1.0, 1.0]:
		_box(face, Vector3(sx * (ww * 0.5 + 0.07), 0.0, 0.07), Vector3(0.14, wh, 0.14), trim)
	_box(face, Vector3(0.0, 0.0, 0.06), Vector3(0.06, wh, 0.05), trim)
	_box(face, Vector3(0.0, 0.1, 0.06), Vector3(ww, 0.06, 0.05), trim)
	if front:
		for sx: float in [-1.0, 1.0]:
			_box(face, Vector3(sx * (ww * 0.5 + 0.42), 0.0, 0.05), Vector3(0.5, wh + 0.06, 0.07), _m(shutter_c))
			for k: int in range(4):
				_box(face, Vector3(sx * (ww * 0.5 + 0.42), -wh * 0.5 + 0.2 + k * 0.33, 0.09), Vector3(0.44, 0.04, 0.03), _m(shutter_c.darkened(0.18)))
	if flower_box:
		_box(face, Vector3(0.0, -wh * 0.5 - 0.3, 0.24), Vector3(ww + 0.2, 0.3, 0.32), _m(C_WOOD))
		var petals: Array[Color] = [Color(0.92, 0.25, 0.32), Color(0.98, 0.80, 0.26), Color(0.95, 0.55, 0.75)]
		for k: int in range(5):
			var x: float = -ww * 0.5 + 0.05 + k * (ww - 0.1) / 4.0
			_box(face, Vector3(x, -wh * 0.5 - 0.1, 0.24), Vector3(0.2, 0.18, 0.2), _m(Color(0.26, 0.52, 0.20)))
			_box(face, Vector3(x + 0.04, -wh * 0.5 + 0.02, 0.26), Vector3(0.13, 0.13, 0.13), _m(petals[(k + rng.randi()) % 3]))


## Porta com moldura, bandeira de vidro, marquise com mão-francesa, luminária e degrau. Origem no pé da porta.
func _door(face: Transform3D, door_c: Color) -> void:
	var trim := _m(C_TRIM)
	_box(face, Vector3(0.0, 1.1, 0.04), Vector3(1.1, 2.2, 0.08), _m(door_c))
	for k: int in range(2):
		_box(face, Vector3(0.0, 0.6 + k * 0.95, 0.09), Vector3(0.8, 0.7, 0.04), _m(door_c.darkened(0.15)))
	_box(face, Vector3(0.32, 1.05, 0.13), Vector3(0.08, 0.08, 0.08), _m(Color(0.85, 0.70, 0.30)))
	_box(face, Vector3(0.0, 2.45, 0.03), Vector3(1.1, 0.4, 0.06), _win_lit)
	for sx: float in [-1.0, 1.0]:
		_box(face, Vector3(sx * 0.63, 1.35, 0.08), Vector3(0.16, 2.7, 0.16), trim)
	_box(face, Vector3(0.0, 2.72, 0.08), Vector3(1.42, 0.16, 0.16), trim)
	# Marquise.
	_box(face, Vector3(0.0, 3.0, 0.6), Vector3(1.9, 0.12, 1.2), trim)
	for sx: float in [-1.0, 1.0]:
		_box(face, Vector3(sx * 0.8, 2.78, 0.3), Vector3(0.08, 0.36, 0.5), trim)
	# Luminária de parede.
	_box(face, Vector3(-1.0, 2.1, 0.1), Vector3(0.18, 0.3, 0.18), _m(C_DARK))
	_box(face, Vector3(-1.0, 2.08, 0.12), Vector3(0.14, 0.2, 0.16), _lamp)
	# Degraus.
	_box(face, Vector3(0.0, -0.18, 0.55), Vector3(1.8, 0.36, 1.1), _m(C_STONE))
	_box(face, Vector3(0.0, -0.32, 1.25), Vector3(1.8, 0.2, 0.5), _m(C_STONE))


## Jardim da frente: grama, caminho de pedras, cerca baixa com portão aberto, caixa de correio, arbustos e árvore.
func _yard(xf: Transform3D, p: Dictionary) -> void:
	var w: float = p["w"]
	var d: float = p["d"]
	var yard: float = p["yard"]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p["seed"]) * 7 + 3
	var slots: int = maxi(2, int(w / 2.6))
	var door_slot: int = clampi(int(p.get("door_slot", 0)), 0, slots - 1)
	var door_x: float = lerpf(-w * 0.5 + 1.4, w * 0.5 - 1.4, float(door_slot) / float(slots - 1))
	var z0: float = d * 0.5
	var z1: float = d * 0.5 + yard
	var gw: float = w + 1.2
	_box(xf, Vector3(0.0, 0.03, (z0 + z1) * 0.5), Vector3(gw, 0.1, yard), _m(C_GRASS))
	_box(xf, Vector3(0.0, 0.03, 0.0), Vector3(gw, 0.1, d + 0.4), _m(C_GRASS))
	for k: int in range(int(yard / 0.75)):
		_box(xf, Vector3(door_x + (0.12 if k % 2 == 0 else -0.12), 0.1, z0 + 1.6 + k * 0.75), Vector3(0.9, 0.06, 0.55), _m(C_PATH))
	# Cerca de estacas na frente (portão aberto no caminho) e nas laterais do jardim.
	var white := _m(C_TRIM)
	var fz: float = z1 - 0.15
	var x: float = -gw * 0.5
	while x <= gw * 0.5 + 0.01:
		if absf(x - door_x) > 0.75:
			_box(xf, Vector3(x, 0.45, fz), Vector3(0.09, 0.8, 0.06), white)
		x += 0.42
	for seg: Vector2 in [Vector2(-gw * 0.5, door_x - 0.75), Vector2(door_x + 0.75, gw * 0.5)]:
		var length: float = seg.y - seg.x
		if length <= 0.05:
			continue
		for ry: float in [0.3, 0.62]:
			_box(xf, Vector3((seg.x + seg.y) * 0.5, ry, fz - 0.05), Vector3(length, 0.07, 0.04), white)
	for sx: float in [-1.0, 1.0]:
		_box(xf, Vector3(sx * gw * 0.5, 0.42, (z0 + z1) * 0.5), Vector3(0.06, 0.06, yard), white)
		_box(xf, Vector3(sx * gw * 0.5, 0.42, (z0 + z1) * 0.5), Vector3(0.09, 0.75, 0.09), white)
	# Caixa de correio no portão.
	var mx: float = door_x + 1.05
	_box(xf, Vector3(mx, 0.55, fz + 0.3), Vector3(0.09, 1.1, 0.09), _m(C_WOOD))
	_box(xf, Vector3(mx, 1.15, fz + 0.3), Vector3(0.34, 0.3, 0.5), _m(p["door"]))
	_box(xf, Vector3(mx + 0.2, 1.25, fz + 0.2), Vector3(0.04, 0.24, 0.06), _m(Color(0.86, 0.18, 0.18)))
	# Arbustos rente à parede e uma árvore no canto do jardim.
	for k: int in range(3):
		var bx: float = lerpf(-w * 0.5 + 0.6, w * 0.5 - 0.6, rng.randf())
		if absf(bx - door_x) < 1.3:
			bx = door_x + (1.5 if bx >= door_x else -1.5)
		_prop(BUSH if k % 2 == 0 else BUSH_LARGE, xf * Vector3(bx, 0.08, z0 + 0.55), rng.randf() * TAU, rng.randf_range(0.8, 1.05))
	for k: int in range(4):
		var fx: float = lerpf(-gw * 0.5 + 0.5, gw * 0.5 - 0.5, rng.randf())
		if absf(fx - door_x) < 1.0:
			continue
		_prop(FLOWERS[k % FLOWERS.size()], xf * Vector3(fx, 0.08, rng.randf_range(z0 + 1.4, z1 - 0.6)), rng.randf() * TAU, 1.0)
	var tree_x: float = -gw * 0.5 + 1.0 if door_x > 0.0 else gw * 0.5 - 1.0
	_prop([TREE_ROUND, TREE_COLUMN, TREE_RED][int(p["seed"]) % 3], xf * Vector3(tree_x, 0.08, z1 - 1.1), rng.randf() * TAU, 1.0)


# ------------------------------------------------------------------ lanchonete

func _lanchonete(xf: Transform3D) -> void:
	var w: float = 14.0
	var d: float = 9.0
	var h: float = 4.6
	var hw: float = w * 0.5
	var hd: float = d * 0.5
	var red := _m(Color(0.84, 0.17, 0.18))
	var cream := _m(Color(0.99, 0.92, 0.78))
	var teal := _m(Color(0.13, 0.45, 0.50))
	var trim := _m(C_TRIM)
	var top: float = PLINTH_TOP + h

	_box(xf, Vector3(0.0, (PLINTH_TOP - 0.3) * 0.5, 0.0), Vector3(w + 0.3, PLINTH_TOP + 0.3, d + 0.3), _m(C_STONE))
	_box(xf, Vector3(0.0, PLINTH_TOP + h * 0.5, 0.0), Vector3(w, h, d), cream)
	_box(xf, Vector3(0.0, PLINTH_TOP + 0.45, 0.0), Vector3(w + 0.06, 0.9, d + 0.06), red)
	_box(xf, Vector3(0.0, PLINTH_TOP + 0.95, 0.0), Vector3(w + 0.1, 0.12, d + 0.1), trim)
	# Platibanda vermelha com friso branco.
	_box(xf, Vector3(0.0, top + 0.1, 0.0), Vector3(w + 0.3, 0.2, d + 0.3), trim)
	_box(xf, Vector3(0.0, top + 0.65, hd + 0.05), Vector3(w + 0.3, 0.9, 0.3), red)
	_box(xf, Vector3(0.0, top + 0.65, -hd - 0.05), Vector3(w + 0.3, 0.9, 0.3), red)
	for sx: float in [-1.0, 1.0]:
		_box(xf, Vector3(sx * (hw + 0.05), top + 0.65, 0.0), Vector3(0.3, 0.9, d + 0.3), red)
	_box(xf, Vector3(0.0, top + 1.14, hd + 0.05), Vector3(w + 0.4, 0.1, 0.4), trim)

	# Vitrine grande e porta de vidro.
	var front := Transform3D(Basis(), Vector3(0.0, 0.0, hd))
	var gx0: float = -hw + 1.0
	var gx1: float = hw - 3.4
	_box(xf * front, Vector3((gx0 + gx1) * 0.5, 2.35, 0.03), Vector3(gx1 - gx0, 2.5, 0.06), _shop_glass)
	var bars: int = 5
	for i: int in range(bars + 1):
		var bx: float = lerpf(gx0, gx1, float(i) / float(bars))
		_box(xf * front, Vector3(bx, 2.35, 0.08), Vector3(0.14, 2.6, 0.14), teal)
	_box(xf * front, Vector3((gx0 + gx1) * 0.5, 1.05, 0.12), Vector3(gx1 - gx0 + 0.2, 0.14, 0.26), teal)
	_box(xf * front, Vector3((gx0 + gx1) * 0.5, 3.65, 0.08), Vector3(gx1 - gx0 + 0.2, 0.14, 0.14), teal)
	var dx: float = hw - 1.9
	_box(xf * front, Vector3(dx, PLINTH_TOP + 1.3, 0.03), Vector3(1.5, 2.6, 0.06), _shop_glass)
	for sx: float in [-1.0, 1.0]:
		_box(xf * front, Vector3(dx + sx * 0.82, PLINTH_TOP + 1.4, 0.08), Vector3(0.14, 2.8, 0.14), teal)
	_box(xf * front, Vector3(dx, PLINTH_TOP + 2.72, 0.08), Vector3(1.78, 0.14, 0.14), teal)
	_box(xf * front, Vector3(dx - 0.45, PLINTH_TOP + 1.2, 0.14), Vector3(0.06, 0.7, 0.06), _m(Color(0.85, 0.70, 0.30)))

	# Toldo listrado inclinado (vermelho e branco) com bandô recortado.
	var stripes: int = 14
	var aw_w: float = w - 0.6
	var sw: float = aw_w / float(stripes)
	var tilt := Basis(Vector3.RIGHT, 0.36)
	var aw_d: float = 1.9
	for i: int in range(stripes):
		var sx: float = -aw_w * 0.5 + sw * (i + 0.5)
		var col: Material = red if i % 2 == 0 else trim
		var c := Vector3(sx, 4.2, hd + aw_d * 0.5 * cos(0.36))
		_box_b(xf, tilt, c, Vector3(sw + 0.005, 0.08, aw_d), col)
		_box(xf, Vector3(sx, 4.2 - aw_d * 0.5 * sin(0.36) - 0.18, hd + aw_d * cos(0.36) - 0.02), Vector3(sw + 0.005, 0.36, 0.05), col)
	# Letreiro no telhado: placa com hambúrguer gigante (sem texto).
	for sx: float in [-1.6, 1.6]:
		_box(xf, Vector3(-2.8 + sx, top + 1.6, hd - 0.4), Vector3(0.16, 1.4, 0.16), _m(C_DARK))
	_box(xf, Vector3(-2.8, top + 2.3, hd - 0.3), Vector3(4.6, 1.3, 0.24), _m(Color(0.99, 0.80, 0.22)))
	_box(xf, Vector3(-2.8, top + 2.3, hd - 0.16), Vector3(4.2, 0.95, 0.06), red)
	_burger(xf * Transform3D(Basis(Vector3.UP, 0.35), Vector3(3.6, top + 0.2, 0.4)))
	# Equipamentos no telhado.
	_box(xf, Vector3(-4.5, top + 0.55, -2.0), Vector3(1.4, 0.9, 1.0), _m(Color(0.78, 0.80, 0.82)))
	_box(xf, Vector3(0.5, top + 0.9, -2.6), Vector3(0.4, 1.6, 0.4), _m(Color(0.70, 0.72, 0.74)))

	# Janelas laterais e dos fundos.
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for side: int in range(3):
		var basis := Basis(Vector3.UP, [PI * 0.5, -PI * 0.5, PI][side])
		var span: float = d if side < 2 else w
		var off: float = hw if side < 2 else hd
		var n: int = 2 if side < 2 else 3
		for i: int in range(n):
			var t: float = lerpf(-span * 0.5 + 2.0, span * 0.5 - 2.0, float(i) / float(n - 1))
			_window(xf * Transform3D(basis, Vector3.ZERO) * Transform3D(Basis(), Vector3(t, 2.6, off)), rng, false, Color.WHITE, false)

	# Deck na frente com mesas e guarda-sóis, floreiras baixas e cavalete de cardápio.
	var deck_z0: float = hd
	var deck_z1: float = hd + 3.0
	_box(xf, Vector3(0.0, 0.08, (deck_z0 + deck_z1) * 0.5), Vector3(w, 0.16, deck_z1 - deck_z0), _m(C_WOOD))
	for k: int in range(int(w / 0.5)):
		_box(xf, Vector3(-hw + 0.25 + k * 0.5, 0.165, (deck_z0 + deck_z1) * 0.5), Vector3(0.04, 0.01, deck_z1 - deck_z0), _m(C_WOOD.darkened(0.25)))
	var umb: Array[Color] = [Color(0.84, 0.17, 0.18), Color(0.13, 0.45, 0.50), Color(0.99, 0.80, 0.22)]
	var tables_x: Array[float] = [-5.0, -1.6, 1.8]
	for i: int in range(tables_x.size()):
		_table(xf * Transform3D(Basis(), Vector3(tables_x[i], 0.16, hd + 1.7)), umb[i])
	for sx: float in [-1.0, 1.0]:
		_box(xf, Vector3(sx * (hw - 0.3), 0.4, (deck_z0 + deck_z1) * 0.5), Vector3(0.5, 0.5, deck_z1 - deck_z0 - 0.4), _m(C_WOOD.darkened(0.1)))
		_prop(BUSH, xf * Vector3(sx * (hw - 0.3), 0.6, hd + 0.9), 0.0, 0.7)
		_prop(FLOWERS[1], xf * Vector3(sx * (hw - 0.3), 0.6, hd + 2.2), 0.0, 1.0)
	_box_b(xf, Basis(Vector3.RIGHT, -0.15), Vector3(dx + 1.2, 0.75, hd + 1.1), Vector3(0.7, 1.1, 0.08), _m(C_DARK))
	_box(xf, Vector3(dx + 1.2, 0.85, hd + 1.13), Vector3(0.56, 0.7, 0.03), _m(Color(0.96, 0.95, 0.88)))
	# Luminárias da fachada.
	for lx: float in [-4.5, 0.0, 4.5]:
		_box(xf, Vector3(lx, 3.95, hd + 0.1), Vector3(0.3, 0.16, 0.2), _lamp)
	_add_collision(xf, Vector3(0.0, (PLINTH_TOP + h) * 0.5, 0.0), Vector3(w + 0.3, PLINTH_TOP + h, d + 0.3))


func _table(xf: Transform3D, umb_c: Color) -> void:
	_box(xf, Vector3(0.0, 0.75, 0.0), Vector3(1.0, 0.06, 1.0), _m(C_TRIM))
	_box(xf, Vector3(0.0, 0.4, 0.0), Vector3(0.1, 0.7, 0.1), _m(C_DARK))
	for sx: float in [-1.0, 1.0]:
		_box(xf, Vector3(sx * 0.85, 0.45, 0.0), Vector3(0.45, 0.06, 0.45), _m(Color(0.13, 0.45, 0.50)))
		_box(xf, Vector3(sx * 1.05, 0.75, 0.0), Vector3(0.06, 0.6, 0.45), _m(Color(0.13, 0.45, 0.50)))
		_box(xf, Vector3(sx * 0.85, 0.22, 0.0), Vector3(0.06, 0.44, 0.06), _m(C_DARK))
	_box(xf, Vector3(0.0, 1.5, 0.0), Vector3(0.06, 1.6, 0.06), _m(C_TRIM))
	var cone := CylinderMesh.new()
	cone.top_radius = 0.05
	cone.bottom_radius = 1.25
	cone.height = 0.5
	cone.radial_segments = 8
	cone.rings = 1
	_mesh_node(cone, xf * Transform3D(Basis(), Vector3(0.0, 2.35, 0.0)), _m(umb_c))


func _burger(xf: Transform3D) -> void:
	var parts: Array[Array] = [
		[0.0, 1.0, 1.0, 0.36, Color(0.88, 0.58, 0.26)],
		[0.36, 1.08, 1.08, 0.12, Color(0.38, 0.70, 0.22)],
		[0.48, 1.05, 1.05, 0.34, Color(0.42, 0.22, 0.12)],
		[0.82, 1.1, 1.1, 0.08, Color(0.99, 0.80, 0.22)],
		[0.9, 1.0, 1.04, 0.12, Color(0.88, 0.22, 0.18)],
	]
	_box(xf, Vector3(0.0, 0.05, 0.0), Vector3(1.4, 0.1, 1.4), _m(C_DARK))
	for part: Array in parts:
		var cyl := CylinderMesh.new()
		cyl.top_radius = float(part[1])
		cyl.bottom_radius = float(part[2])
		cyl.height = float(part[3])
		cyl.radial_segments = 12
		cyl.rings = 1
		_mesh_node(cyl, xf * Transform3D(Basis(), Vector3(0.0, 0.1 + float(part[0]) + float(part[3]) * 0.5, 0.0)), _m(part[4]))
	var bun := SphereMesh.new()
	bun.radius = 1.02
	bun.height = 1.3
	bun.is_hemisphere = true
	bun.radial_segments = 12
	bun.rings = 4
	_mesh_node(bun, xf * Transform3D(Basis(), Vector3(0.0, 1.12, 0.0)), _m(Color(0.90, 0.60, 0.27)))
	for k: int in range(7):
		var a: float = k * 0.9
		_box(xf, Vector3(cos(a) * 0.55, 1.12 + 0.55 + sin(k * 1.7) * 0.06, sin(a) * 0.55), Vector3(0.1, 0.04, 0.06), _m(Color(0.99, 0.95, 0.80)))


# ------------------------------------------------------------------ Lote 2: quarteirão do café

## Sorveteria pastel (menta e rosa) com toldo, vitrine, mesinhas e casquinha gigante no telhado. Frente = +Z local.
func _sorveteria(xf: Transform3D) -> void:
	var w: float = 7.0
	var d: float = 7.0
	var h: float = 3.9
	var hw: float = w * 0.5
	var hd: float = d * 0.5
	var mint := _m(Color(0.70, 0.90, 0.82))
	var pink := _m(Color(0.96, 0.52, 0.68))
	var trim := _m(C_TRIM)
	var top: float = PLINTH_TOP + h
	_box(xf, Vector3(0.0, (PLINTH_TOP - 0.3) * 0.5, 0.0), Vector3(w + 0.3, PLINTH_TOP + 0.3, d + 0.3), _m(C_STONE))
	_box(xf, Vector3(0.0, PLINTH_TOP + h * 0.5, 0.0), Vector3(w, h, d), mint)
	_box(xf, Vector3(0.0, PLINTH_TOP + 0.4, 0.0), Vector3(w + 0.06, 0.8, d + 0.06), pink)
	_box(xf, Vector3(0.0, PLINTH_TOP + 0.85, 0.0), Vector3(w + 0.1, 0.1, d + 0.1), trim)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(xf, Vector3(sx * (hw - 0.06), PLINTH_TOP + h * 0.5, sz * (hd - 0.06)), Vector3(0.24, h, 0.24), trim)
	# Platibanda ondulada: blocos alternando altura em rosa e branco.
	_box(xf, Vector3(0.0, top + 0.08, 0.0), Vector3(w + 0.3, 0.16, d + 0.3), trim)
	var n: int = 9
	for i: int in range(n):
		var x: float = -hw + w * (float(i) + 0.5) / float(n)
		var tall: float = 0.75 if i % 2 == 0 else 0.5
		_box(xf, Vector3(x, top + 0.16 + tall * 0.5, hd + 0.05), Vector3(w / float(n) + 0.01, tall, 0.3), pink if i % 2 == 0 else trim)
	_box(xf, Vector3(0.0, top + 0.45, -hd - 0.05), Vector3(w + 0.3, 0.6, 0.3), pink)
	for sx: float in [-1.0, 1.0]:
		_box(xf, Vector3(sx * (hw + 0.05), top + 0.45, 0.0), Vector3(0.3, 0.6, d + 0.3), pink)
	# Vitrine e porta.
	var front := Transform3D(Basis(), Vector3(0.0, 0.0, hd))
	_box(xf * front, Vector3(-1.0, 2.2, 0.03), Vector3(4.2, 2.0, 0.06), _shop_glass)
	for bx: float in [-3.1, -1.0, 1.1]:
		_box(xf * front, Vector3(bx, 2.2, 0.08), Vector3(0.14, 2.1, 0.14), trim)
	_box(xf * front, Vector3(-1.0, 1.15, 0.12), Vector3(4.4, 0.14, 0.26), trim)
	_box(xf * front, Vector3(-1.0, 3.25, 0.08), Vector3(4.4, 0.14, 0.14), trim)
	_box(xf * front, Vector3(2.35, PLINTH_TOP + 1.25, 0.03), Vector3(1.3, 2.5, 0.06), _shop_glass)
	for sx: float in [-0.72, 0.72]:
		_box(xf * front, Vector3(2.35 + sx, PLINTH_TOP + 1.3, 0.08), Vector3(0.14, 2.6, 0.14), trim)
	_box(xf * front, Vector3(2.35, PLINTH_TOP + 2.6, 0.08), Vector3(1.58, 0.14, 0.14), trim)
	# Toldo rosa e branco.
	var stripes: int = 10
	var aw_w: float = w - 0.4
	var sw: float = aw_w / float(stripes)
	var tilt := Basis(Vector3.RIGHT, 0.42)
	for i: int in range(stripes):
		var x: float = -aw_w * 0.5 + sw * (i + 0.5)
		var col: Material = pink if i % 2 == 0 else trim
		_box_b(xf, tilt, Vector3(x, 3.75, hd + 0.62), Vector3(sw + 0.005, 0.08, 1.4), col)
		_box(xf, Vector3(x, 3.75 - 0.29 - 0.15, hd + 1.25), Vector3(sw + 0.005, 0.3, 0.05), col)
	for lx: float in [-2.6, 0.6]:
		_box(xf, Vector3(lx, 3.55, hd + 0.1), Vector3(0.26, 0.14, 0.18), _lamp)
	# Casquinha gigante no telhado.
	_cone_sign(xf * Transform3D(Basis(Vector3.UP, -0.3), Vector3(1.6, top + 0.2, -0.6)))
	# Janelas laterais.
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	for side: int in range(2):
		var basis := Basis(Vector3.UP, [PI * 0.5, -PI * 0.5][side])
		_window(xf * Transform3D(basis, Vector3.ZERO) * Transform3D(Basis(), Vector3(0.0, 2.3, hw)), rng, false, Color.WHITE, false)
	# Mesinhas na frente com guarda-sóis menta e rosa.
	_table(xf * Transform3D(Basis(), Vector3(-2.0, 0.0, hd + 2.4)), Color(0.96, 0.52, 0.68))
	_table(xf * Transform3D(Basis(), Vector3(1.4, 0.0, hd + 2.6)), Color(0.40, 0.78, 0.70))
	_box_b(xf, Basis(Vector3.RIGHT, -0.15), Vector3(3.3, 0.6, hd + 1.0), Vector3(0.6, 0.95, 0.08), _m(C_DARK))
	_box(xf, Vector3(3.3, 0.68, hd + 1.03), Vector3(0.48, 0.6, 0.03), pink)
	_add_collision(xf, Vector3(0.0, (PLINTH_TOP + h) * 0.5, 0.0), Vector3(w + 0.3, PLINTH_TOP + h, d + 0.3))


func _cone_sign(xf: Transform3D) -> void:
	_box(xf, Vector3(0.0, 0.05, 0.0), Vector3(1.0, 0.1, 1.0), _m(C_DARK))
	var cone := CylinderMesh.new()
	cone.top_radius = 0.75
	cone.bottom_radius = 0.06
	cone.height = 2.0
	cone.radial_segments = 10
	cone.rings = 1
	_mesh_node(cone, xf * Transform3D(Basis(), Vector3(0.0, 1.1, 0.0)), _m(Color(0.86, 0.62, 0.34)))
	var scoops: Array[Array] = [
		[Vector3(0.0, 2.3, 0.0), 0.82, Color(0.98, 0.62, 0.74)],
		[Vector3(0.05, 3.0, 0.0), 0.68, Color(0.66, 0.92, 0.78)],
		[Vector3(-0.02, 3.6, 0.02), 0.52, Color(0.52, 0.32, 0.22)],
	]
	for sc: Array in scoops:
		var sm := SphereMesh.new()
		sm.radius = float(sc[1])
		sm.height = float(sc[1]) * 1.7
		sm.radial_segments = 10
		sm.rings = 5
		_mesh_node(sm, xf * Transform3D(Basis(), sc[0]), _m(sc[2]))
	var cherry := SphereMesh.new()
	cherry.radius = 0.2
	cherry.height = 0.4
	cherry.radial_segments = 8
	cherry.rings = 4
	_mesh_node(cherry, xf * Transform3D(Basis(), Vector3(0.0, 4.15, 0.0)), _m(Color(0.86, 0.12, 0.16)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var sprinkle: Array[Color] = [Color(1.0, 0.85, 0.2), Color(0.3, 0.6, 0.95), Color(0.98, 0.97, 0.92), Color(0.5, 0.85, 0.4)]
	for k: int in range(14):
		var a: float = rng.randf() * TAU
		var el: float = rng.randf_range(0.1, 0.9)
		var r: float = 0.82
		var p := Vector3(cos(a) * cos(el) * r, 2.3 + sin(el) * r * 0.85, sin(a) * cos(el) * r)
		_box_b(xf, Basis(Vector3.UP, a), p, Vector3(0.14, 0.05, 0.05), _m(sprinkle[k % sprinkle.size()]))


## Banca de flores: carrinho de madeira verde com prateleiras em degrau, vasos e baldes coloridos, toldo listrado.
func _flower_stand(xf: Transform3D) -> void:
	var green := _m(Color(0.20, 0.52, 0.36))
	var trim := _m(C_TRIM)
	var red := _m(Color(0.84, 0.17, 0.18))
	_box(xf, Vector3(0.0, 0.45, 0.0), Vector3(3.0, 0.9, 1.6), green)
	_box(xf, Vector3(0.0, 0.93, 0.0), Vector3(3.1, 0.06, 1.7), trim)
	for k: int in range(3):
		_box(xf, Vector3(0.0, 1.05 + k * 0.32, -0.45 + k * 0.38), Vector3(2.9, 0.08, 0.36), _m(C_WOOD))
	var petals: Array[Color] = [Color(0.92, 0.25, 0.32), Color(0.98, 0.80, 0.26), Color(0.95, 0.55, 0.75), Color(0.62, 0.42, 0.86), Color(0.98, 0.97, 0.92)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 314
	for k: int in range(3):
		for i: int in range(6):
			var x: float = -1.2 + i * 0.48
			var y: float = 1.05 + k * 0.32
			var z: float = -0.45 + k * 0.38
			_box(xf, Vector3(x, y + 0.13, z), Vector3(0.24, 0.2, 0.24), _m(Color(0.78, 0.42, 0.26)))
			_box(xf, Vector3(x, y + 0.3, z), Vector3(0.22, 0.14, 0.22), _m(Color(0.30, 0.56, 0.22)))
			_box(xf, Vector3(x + 0.03, y + 0.4, z + 0.02), Vector3(0.16, 0.12, 0.16), _m(petals[rng.randi() % petals.size()]))
	# Baldes no chão na frente.
	for i: int in range(4):
		var x: float = -1.1 + i * 0.75
		_box(xf, Vector3(x, 0.22, 1.25), Vector3(0.42, 0.44, 0.42), _m(Color(0.70, 0.74, 0.78)))
		for j: int in range(3):
			_box(xf, Vector3(x - 0.1 + j * 0.1, 0.62, 1.25 + (j - 1) * 0.06), Vector3(0.14, 0.36, 0.14), _m(Color(0.30, 0.56, 0.22)))
			_box(xf, Vector3(x - 0.1 + j * 0.1, 0.86, 1.25 + (j - 1) * 0.06), Vector3(0.18, 0.14, 0.18), _m(petals[(i + j) % petals.size()]))
	# Postes e toldo listrado.
	for sx: float in [-1.45, 1.45]:
		for sz: float in [-0.75, 0.75]:
			_box(xf, Vector3(sx, 1.4, sz), Vector3(0.08, 2.8, 0.08), trim)
	for i: int in range(8):
		var x: float = -1.6 + 3.2 * (float(i) + 0.5) / 8.0
		var col: Material = red if i % 2 == 0 else trim
		_box_b(xf, Basis(Vector3.RIGHT, 0.18), Vector3(x, 2.85, 0.1), Vector3(0.405, 0.06, 2.1), col)
		_box(xf, Vector3(x, 2.55, 1.12), Vector3(0.405, 0.3, 0.04), col)
	_box(xf, Vector3(1.75, 1.0, 0.95), Vector3(0.06, 0.8, 0.5), _m(C_DARK))
	_add_collision(xf, Vector3(0.0, 0.6, 0.2), Vector3(3.2, 1.2, 2.4))


## Bicicletário com bicicletas simples, banco e arvorezinha.
func _bike_corner(xf: Transform3D) -> void:
	var metal := _m(Color(0.58, 0.62, 0.66))
	for i: int in range(4):
		var x: float = -1.5 + i * 1.0
		_box(xf, Vector3(x, 0.45, 0.0), Vector3(0.06, 0.9, 0.06), metal)
		_box(xf, Vector3(x, 0.45, 0.7), Vector3(0.06, 0.9, 0.06), metal)
		_box(xf, Vector3(x, 0.9, 0.35), Vector3(0.06, 0.06, 0.76), metal)
	var bike_cols: Array[Color] = [Color(0.86, 0.18, 0.20), Color(0.13, 0.50, 0.56), Color(0.98, 0.78, 0.22)]
	for i: int in range(2):
		_bike(xf * Transform3D(Basis(), Vector3(-1.0 + i * 2.0, 0.0, 0.35)), bike_cols[i])
	_box(xf, Vector3(0.0, 0.42, -2.6), Vector3(2.0, 0.08, 0.5), _m(C_WOOD))
	_box(xf, Vector3(0.0, 0.75, -2.88), Vector3(2.0, 0.5, 0.06), _m(C_WOOD))
	for lx: float in [-0.85, 0.85]:
		_box(xf, Vector3(lx, 0.21, -2.6), Vector3(0.08, 0.42, 0.45), _m(C_DARK))
	_box(xf, Vector3(0.0, 0.04, 3.2), Vector3(3.6, 0.12, 2.6), _m(C_GRASS))
	_prop(TREE_ROUND, xf * Vector3(0.6, 0.1, 3.2), 0.4, 1.0)
	_prop(BUSH_LARGE, xf * Vector3(-1.0, 0.1, 3.6), 1.2, 0.9)
	_prop(FLOWERS[0], xf * Vector3(1.4, 0.1, 2.4), 0.0, 1.0)


func _bike(xf: Transform3D, col: Color) -> void:
	var frame := _m(col)
	for wz: float in [-0.5, 0.5]:
		var wheel := CylinderMesh.new()
		wheel.top_radius = 0.33
		wheel.bottom_radius = 0.33
		wheel.height = 0.06
		wheel.radial_segments = 12
		wheel.rings = 1
		_mesh_node(wheel, xf * Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0.0, 0.34, wz)), _m(C_DARK))
	_box(xf, Vector3(0.0, 0.62, 0.0), Vector3(0.05, 0.05, 0.9), frame)
	_box_b(xf, Basis(Vector3.RIGHT, 0.5), Vector3(0.0, 0.48, -0.15), Vector3(0.05, 0.05, 0.6), frame)
	_box(xf, Vector3(0.0, 0.82, -0.25), Vector3(0.18, 0.06, 0.26), _m(C_DARK))
	_box(xf, Vector3(0.0, 0.92, 0.48), Vector3(0.5, 0.04, 0.04), _m(C_DARK))


## Jardinzinho atrás da sorveteria: grama, caminho, dois bancos frente a frente, árvore e flores.
func _pocket_garden(xf: Transform3D) -> void:
	_box(xf, Vector3(0.0, 0.03, 0.0), Vector3(9.0, 0.1, 8.0), _m(C_GRASS))
	for k: int in range(10):
		_box(xf, Vector3((0.1 if k % 2 == 0 else -0.1), 0.1, -3.6 + k * 0.8), Vector3(0.95, 0.06, 0.55), _m(C_PATH))
	for sx: float in [-1.0, 1.0]:
		var bxf := xf * Transform3D(Basis(Vector3.UP, sx * PI * 0.5), Vector3(sx * 1.9, 0.0, 0.5))
		_box(bxf, Vector3(0.0, 0.42, 0.0), Vector3(2.0, 0.08, 0.5), _m(C_WOOD))
		_box(bxf, Vector3(0.0, 0.75, -0.28), Vector3(2.0, 0.5, 0.06), _m(C_WOOD))
		for lx: float in [-0.85, 0.85]:
			_box(bxf, Vector3(lx, 0.21, 0.0), Vector3(0.08, 0.42, 0.45), _m(C_DARK))
	_prop(TREE_RED, xf * Vector3(-3.0, 0.08, 2.5), 0.3, 1.0)
	_prop(TREE_COLUMN, xf * Vector3(3.1, 0.08, -2.6), 1.1, 1.0)
	_prop(BUSH, xf * Vector3(3.2, 0.08, 2.8), 0.0, 1.0)
	_prop(BUSH_LARGE, xf * Vector3(-3.3, 0.08, -2.8), 0.7, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 808
	for k: int in range(8):
		var p := Vector3(rng.randf_range(-4.0, 4.0), 0.08, rng.randf_range(-3.5, 3.5))
		if absf(p.x) < 2.8:
			continue
		_prop(FLOWERS[k % FLOWERS.size()], xf * p, rng.randf() * TAU, 1.0)
	# Poste baixo de jardim.
	_box(xf, Vector3(0.0, 1.2, 3.6), Vector3(0.12, 2.4, 0.12), _m(C_DARK))
	_box(xf, Vector3(0.0, 2.5, 3.6), Vector3(0.36, 0.3, 0.36), _lamp)


# ------------------------------------------------------------------ Lote 3: em volta do Bar Rota 88

## Garagem aberta (telheiro) com carrinho estacionado, entrada de concreto e floreira. Frente = +Z local.
func _carport(xf: Transform3D) -> void:
	var w: float = 5.6
	var d: float = 7.0
	var wood := _m(C_WOOD)
	_box(xf, Vector3(0.0, 0.04, 1.2), Vector3(w, 0.1, d + 4.4), _m(Color(0.78, 0.76, 0.72)))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(xf, Vector3(sx * (w * 0.5 - 0.2), 1.45, sz * (d * 0.5 - 0.2)), Vector3(0.22, 2.9, 0.22), _m(C_TRIM))
	_box_b(xf, Basis(Vector3.RIGHT, -0.08), Vector3(0.0, 3.05, 0.0), Vector3(w + 0.6, 0.16, d + 0.6), _m(Color(0.17, 0.46, 0.56)))
	_box(xf, Vector3(0.0, 2.85, d * 0.5 - 0.2), Vector3(w, 0.2, 0.16), _m(C_TRIM))
	_box(xf, Vector3(0.0, 1.5, -d * 0.5 + 0.1), Vector3(w - 0.4, 2.6, 0.12), wood)
	for k: int in range(6):
		_box(xf, Vector3(0.0, 0.45 + k * 0.42, -d * 0.5 + 0.18), Vector3(w - 0.4, 0.04, 0.04), _m(C_WOOD.darkened(0.25)))
	_toy_car(xf * Transform3D(Basis(), Vector3(0.0, 0.08, -0.3)), Color(0.98, 0.78, 0.22))
	_box(xf, Vector3(w * 0.5 + 0.5, 0.3, 2.5), Vector3(0.6, 0.6, 3.0), wood)
	_prop(FLOWERS[2], xf * Vector3(w * 0.5 + 0.5, 0.6, 1.6), 0.0, 1.0)
	_prop(FLOWERS[0], xf * Vector3(w * 0.5 + 0.5, 0.6, 3.2), 0.0, 1.0)


## Carrinho de brinquedo (caixas + rodas), na mesma linguagem dos carros da cidade.
func _toy_car(xf: Transform3D, col: Color) -> void:
	var body := _m(col)
	_box(xf, Vector3(0.0, 0.62, 0.0), Vector3(1.8, 0.6, 3.9), body)
	_box(xf, Vector3(0.0, 1.12, -0.25), Vector3(1.55, 0.5, 2.0), body)
	_box(xf, Vector3(0.0, 1.12, -0.25), Vector3(1.6, 0.36, 1.7), _win_dark)
	_box(xf, Vector3(0.0, 0.66, 1.96), Vector3(1.5, 0.18, 0.04), _m(Color(0.98, 0.96, 0.80)))
	_box(xf, Vector3(0.0, 0.66, -1.96), Vector3(1.5, 0.14, 0.04), _m(Color(0.86, 0.16, 0.16)))
	for sx: float in [-0.86, 0.86]:
		for sz: float in [-1.25, 1.25]:
			var wheel := CylinderMesh.new()
			wheel.top_radius = 0.36
			wheel.bottom_radius = 0.36
			wheel.height = 0.28
			wheel.radial_segments = 10
			wheel.rings = 1
			_mesh_node(wheel, xf * Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(sx, 0.36, sz)), _m(C_DARK))


## Oficina de tunagem: 3 boxes com portão de enrolar (um aberto, carro no elevador e luz dentro),
## pneu gigante e bandeira quadriculada no telhado, faixa de neon, pilhas de pneus e tambores. Frente = +Z local.
func _oficina(xf: Transform3D) -> void:
	var w: float = 16.0
	var d: float = 12.0
	var h: float = 5.6
	var hw: float = w * 0.5
	var hd: float = d * 0.5
	var cream := _m(Color(0.97, 0.91, 0.80))
	var teal := _m(Color(0.13, 0.45, 0.50))
	var red := _m(Color(0.84, 0.17, 0.18))
	var trim := _m(C_TRIM)
	var dark := _m(C_DARK)
	var top: float = PLINTH_TOP + h
	_box(xf, Vector3(0.0, (PLINTH_TOP - 0.3) * 0.5, 0.0), Vector3(w + 0.3, PLINTH_TOP + 0.3, d + 0.3), _m(C_STONE))
	# Corpo em partes para o box do meio ficar oco (interior visível com o portão aberto).
	var front_z: float = hd - 1.2
	var back_z: float = -hd
	var inner_z: float = front_z - 4.05
	_box(xf, Vector3(0.0, PLINTH_TOP + h * 0.5, (back_z + inner_z) * 0.5), Vector3(w, h, inner_z - back_z), cream)
	for sx: float in [-1.0, 1.0]:
		var x0: float = 2.1 * sx
		var x1: float = hw * sx
		_box(xf, Vector3((x0 + x1) * 0.5, PLINTH_TOP + h * 0.5, (inner_z + front_z) * 0.5), Vector3(absf(x1 - x0), h, front_z - inner_z), cream)
	_box(xf, Vector3(0.0, PLINTH_TOP + 3.8 + (h - 3.8) * 0.5, (inner_z + front_z) * 0.5), Vector3(4.2, h - 3.8, front_z - inner_z), cream)
	# Fachada: faixa teal com friso, pilares entre os boxes.
	_box(xf, Vector3(0.0, top - 0.7, hd - 0.55), Vector3(w + 0.1, 1.4, 0.3), teal)
	_box(xf, Vector3(0.0, top - 1.45, hd - 0.5), Vector3(w + 0.14, 0.12, 0.36), trim)
	_box(xf, Vector3(0.0, top + 0.1, 0.0), Vector3(w + 0.3, 0.2, d + 0.3), trim)
	_box(xf, Vector3(0.0, top + 0.55, hd + 0.05), Vector3(w + 0.3, 0.7, 0.3), red)
	for sx: float in [-1.0, 1.0]:
		_box(xf, Vector3(sx * (hw + 0.05), top + 0.35, 0.0), Vector3(0.3, 0.4, d + 0.3), red)
	_box(xf, Vector3(0.0, top + 0.35, -hd - 0.05), Vector3(w + 0.3, 0.4, 0.3), red)
	# Faixa de neon na platibanda (acende à noite).
	var neon := StandardMaterial3D.new()
	neon.resource_name = "neon_oficina"
	neon.albedo_color = Color(0.35, 0.95, 0.90)
	neon.emission_enabled = true
	neon.emission = Color(0.30, 0.95, 0.90)
	neon.emission_energy_multiplier = 0.4
	if _sky != null and _sky.has_method("register_night_emissive_material"):
		_sky.call("register_night_emissive_material", neon)
	_box(xf, Vector3(0.0, top + 0.95, hd + 0.22), Vector3(w + 0.1, 0.08, 0.06), neon)
	var bay_w: float = 4.2
	var bay_h: float = 3.8
	var xs: Array[float] = [-5.0, 0.0, 5.0]
	for i: int in range(3):
		var bx: float = xs[i]
		var fz: float = hd - 1.2
		# Pilares claros entre os boxes.
		_box(xf, Vector3(bx - bay_w * 0.5 - 0.2, PLINTH_TOP + 2.0, fz + 0.15), Vector3(0.4, 4.1, 0.3), trim)
		_box(xf, Vector3(bx + bay_w * 0.5 + 0.2, PLINTH_TOP + 2.0, fz + 0.15), Vector3(0.4, 4.1, 0.3), trim)
		_box(xf, Vector3(bx, PLINTH_TOP + bay_h + 0.15, fz + 0.15), Vector3(bay_w + 0.8, 0.3, 0.3), trim)
		_box(xf, Vector3(bx, PLINTH_TOP + bay_h + 0.42, fz + 0.32), Vector3(0.34, 0.16, 0.24), _lamp)
		if i == 1:
			# Box aberto: fundo escuro, chão claro, luz quente e carro no elevador.
			_box(xf, Vector3(bx, PLINTH_TOP + bay_h * 0.5, fz - 4.0), Vector3(bay_w, bay_h, 0.1), _m(Color(0.30, 0.32, 0.36)))
			for sx: float in [-1.0, 1.0]:
				_box(xf, Vector3(bx + sx * bay_w * 0.5, PLINTH_TOP + bay_h * 0.5, fz - 2.0), Vector3(0.1, bay_h, 4.0), _m(Color(0.36, 0.38, 0.42)))
			_box(xf, Vector3(bx, PLINTH_TOP + bay_h - 0.05, fz - 2.0), Vector3(bay_w, 0.1, 4.0), _m(Color(0.28, 0.30, 0.34)))
			_box(xf, Vector3(bx, PLINTH_TOP + 0.02, fz - 2.0), Vector3(bay_w, 0.04, 4.0), _m(Color(0.62, 0.64, 0.66)))
			_box(xf, Vector3(bx, PLINTH_TOP + bay_h - 0.15, fz - 2.0), Vector3(0.18, 0.08, 3.0), _shop_glass)
			for sx: float in [-1.0, 1.0]:
				_box(xf, Vector3(bx + sx * 1.35, PLINTH_TOP + 1.0, fz - 2.0), Vector3(0.22, 2.0, 0.22), _m(Color(0.99, 0.78, 0.20)))
				_box(xf, Vector3(bx + sx * 0.7, PLINTH_TOP + 1.1, fz - 2.0), Vector3(1.1, 0.1, 0.3), _m(Color(0.99, 0.78, 0.20)))
			_toy_car(xf * Transform3D(Basis(Vector3.UP, 0.0), Vector3(bx, PLINTH_TOP + 0.85, fz - 2.0)), Color(0.13, 0.50, 0.56))
			# Ferramentas na parede do fundo.
			_box(xf, Vector3(bx, PLINTH_TOP + 2.2, fz - 3.9), Vector3(2.6, 1.2, 0.06), _m(Color(0.84, 0.17, 0.18)))
			for k: int in range(6):
				_box(xf, Vector3(bx - 1.0 + k * 0.4, PLINTH_TOP + 2.2, fz - 3.84), Vector3(0.08, 0.6, 0.05), _m(Color(0.75, 0.77, 0.80)))
			_box(xf, Vector3(bx - 1.4, PLINTH_TOP + 0.5, fz - 3.4), Vector3(1.0, 1.0, 0.6), red)
			# Luz quente dentro do box (só à noite).
			var omni := OmniLight3D.new()
			omni.light_color = Color(1.0, 0.82, 0.58)
			omni.omni_range = 7.0
			omni.light_energy = 0.0
			omni.position = xf * Vector3(bx, PLINTH_TOP + 3.0, fz - 1.4)
			_root.add_child(omni)
			if _sky != null and _sky.has_method("register_mood_light"):
				_sky.call("register_mood_light", omni, 0.3, 1.6)
			# Portão recolhido no alto.
			_box(xf, Vector3(bx, PLINTH_TOP + bay_h - 0.3, fz + 0.02), Vector3(bay_w, 0.5, 0.12), _m(Color(0.80, 0.82, 0.84)))
		else:
			# Portão de enrolar fechado (ripas).
			_box(xf, Vector3(bx, PLINTH_TOP + bay_h * 0.5, fz), Vector3(bay_w, bay_h, 0.1), _m(Color(0.80, 0.82, 0.84)))
			for k: int in range(int(bay_h / 0.3)):
				_box(xf, Vector3(bx, PLINTH_TOP + 0.15 + k * 0.3, fz + 0.06), Vector3(bay_w, 0.04, 0.03), _m(Color(0.62, 0.64, 0.68)))
			_box(xf, Vector3(bx, PLINTH_TOP + 0.1, fz + 0.08), Vector3(bay_w, 0.2, 0.06), dark)
	# Pátio com faixas pintadas e um carro tunado parado.
	_box(xf, Vector3(0.0, 0.03, hd + 2.2), Vector3(w, 0.08, 4.4), _m(Color(0.70, 0.71, 0.72)))
	for sx: float in [-7.5, -2.5, 2.5, 7.5]:
		_box(xf, Vector3(sx, 0.08, hd + 2.2), Vector3(0.12, 0.02, 4.2), _m(Color(0.99, 0.85, 0.25)))
	_toy_car(xf * Transform3D(Basis(Vector3.UP, 0.12), Vector3(-5.0, 0.08, hd + 2.6)), Color(0.86, 0.18, 0.40))
	# Pneu gigante e bandeira quadriculada no telhado.
	var tire_xf := xf * Transform3D(Basis(Vector3.FORWARD, PI * 0.5).rotated(Vector3.UP, 0.25), Vector3(4.5, top + 2.0, hd - 1.8))
	var tire := CylinderMesh.new()
	tire.top_radius = 1.7
	tire.bottom_radius = 1.7
	tire.height = 0.9
	tire.radial_segments = 16
	tire.rings = 1
	_mesh_node(tire, tire_xf, _m(Color(0.16, 0.17, 0.19)))
	var rim := CylinderMesh.new()
	rim.top_radius = 1.0
	rim.bottom_radius = 1.0
	rim.height = 0.96
	rim.radial_segments = 16
	rim.rings = 1
	_mesh_node(rim, tire_xf, _m(Color(0.80, 0.82, 0.85)))
	var hub := CylinderMesh.new()
	hub.top_radius = 0.35
	hub.bottom_radius = 0.35
	hub.height = 1.02
	hub.radial_segments = 8
	hub.rings = 1
	_mesh_node(hub, tire_xf, red)
	_box(xf, Vector3(4.5, top + 0.35, hd - 1.8), Vector3(2.0, 0.5, 1.2), dark)
	for k: int in range(2):
		_box(xf, Vector3(-4.8 + k * 3.6, top + 1.3, hd - 0.8), Vector3(0.16, 2.6, 0.16), dark)
	var cells_x: int = 8
	var cells_y: int = 4
	var cw: float = 4.0 / float(cells_x)
	for cy: int in range(cells_y):
		for cx: int in range(cells_x):
			var col: Material = dark if (cx + cy) % 2 == 0 else trim
			_box(xf, Vector3(-3.0 - 2.0 + cw * (cx + 0.5), top + 1.6 + cw * (cy + 0.5), hd - 0.8), Vector3(cw, cw, 0.12), col)
	_box(xf, Vector3(-3.0, top + 1.55, hd - 0.8), Vector3(4.2, 0.1, 0.16), red)
	_box(xf, Vector3(-3.0, top + 1.65 + cw * cells_y, hd - 0.8), Vector3(4.2, 0.1, 0.16), red)
	# Pilhas de pneus e tambores na lateral.
	var stacks: Array[Vector3] = [Vector3(hw + 0.9, 0.0, hd - 0.6), Vector3(hw + 0.9, 0.0, hd - 1.8), Vector3(hw + 2.0, 0.0, hd - 1.2)]
	for si: int in range(stacks.size()):
		var n: int = [4, 3, 2][si]
		for k: int in range(n):
			var t := CylinderMesh.new()
			t.top_radius = 0.42
			t.bottom_radius = 0.42
			t.height = 0.28
			t.radial_segments = 10
			t.rings = 1
			_mesh_node(t, xf * Transform3D(Basis(Vector3.UP, k * 0.4), stacks[si] + Vector3(0.0, 0.14 + k * 0.29, 0.0)), _m(Color(0.16, 0.17, 0.19)))
	var drum_cols: Array[Color] = [Color(0.84, 0.17, 0.18), Color(0.13, 0.45, 0.50), Color(0.99, 0.78, 0.20)]
	for k: int in range(3):
		var dr := CylinderMesh.new()
		dr.top_radius = 0.3
		dr.bottom_radius = 0.3
		dr.height = 0.9
		dr.radial_segments = 10
		dr.rings = 1
		_mesh_node(dr, xf * Transform3D(Basis(), Vector3(-hw - 0.7, 0.45, hd - 0.6 - k * 0.7)), _m(drum_cols[k]))
	# Janelas nas laterais (corpo vai de z -6 a 4,8) e nos fundos.
	var rng := RandomNumberGenerator.new()
	rng.seed = 131
	for u: float in [-3.2, 1.6]:
		_window(xf * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO) * Transform3D(Basis(), Vector3(-u, 3.2, hw)), rng, false, Color.WHITE, false)
		_window(xf * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3.ZERO) * Transform3D(Basis(), Vector3(u, 3.2, hw)), rng, false, Color.WHITE, false)
	for t: float in [-5.0, 0.0, 5.0]:
		_window(xf * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) * Transform3D(Basis(), Vector3(t, 3.2, hd)), rng, false, Color.WHITE, false)
	_add_collision(xf, Vector3(0.0, (PLINTH_TOP + h) * 0.5, -0.6), Vector3(w + 0.3, PLINTH_TOP + h, d - 0.9))


# ------------------------------------------------------------------ Lote 4: estacionamento do Rivals Shop

## Faixa norte do Rivals Shop (x 46–73, z -31,3 a -22,3): vagas a 90° com o nariz para a parede da loja,
## corredor junto à calçada com entrada pela rua x = 40, carros parados, carregadores, postes, canteiros e mural.
func _shop_parking() -> void:
	var o := Transform3D.IDENTITY
	var x0: float = 46.6
	var x1: float = 72.8
	var z_wall: float = -22.5
	var z_out: float = -31.0
	var asphalt := _m(Color(0.25, 0.26, 0.29))
	var paint := _m(Color(0.97, 0.96, 0.90))
	var yellow := _m(Color(1.0, 0.80, 0.22))
	_box(o, Vector3((x0 + x1) * 0.5, GROUND_Y + 0.02, (z_wall + z_out) * 0.5), Vector3(x1 - x0, 0.06, z_out - z_wall if z_out > z_wall else z_wall - z_out), asphalt)
	# Vagas.
	var stall: float = 2.75
	var n: int = int((x1 - x0 - 1.0) / stall)
	var sx0: float = x0 + 0.5
	for i: int in range(n + 1):
		var x: float = sx0 + i * stall
		_box(o, Vector3(x, GROUND_Y + 0.055, z_wall - 2.6), Vector3(0.12, 0.01, 4.8), paint)
	for i: int in range(n):
		var cx: float = sx0 + (i + 0.5) * stall
		_box(o, Vector3(cx, GROUND_Y + 0.12, z_wall - 0.9), Vector3(1.6, 0.16, 0.22), yellow)
	# Faixa do corredor e seta de entrada.
	_box(o, Vector3((x0 + x1) * 0.5, GROUND_Y + 0.055, z_wall - 6.6), Vector3(x1 - x0 - 2.0, 0.01, 0.12), yellow)
	for k: int in range(3):
		_box(o, Vector3(x0 + 3.0 + k * 1.2, GROUND_Y + 0.055, z_wall - 7.3), Vector3(0.8, 0.01, 0.18), paint)
	_box_b(o, Basis(Vector3.UP, PI * 0.25), Vector3(x0 + 6.6, GROUND_Y + 0.055, z_wall - 7.3), Vector3(0.6, 0.01, 0.6), paint)
	# Carros parados.
	var cars: Array[Array] = [[1, Color(0.86, 0.18, 0.20)], [2, Color(0.13, 0.50, 0.56)], [4, Color(0.98, 0.60, 0.74)], [7, Color(0.36, 0.30, 0.62)]]
	for c: Array in cars:
		var cx: float = sx0 + (int(c[0]) + 0.5) * stall
		_toy_car(Transform3D(Basis(Vector3.UP, PI), Vector3(cx, GROUND_Y + 0.04, z_wall - 2.7)), c[1])
	# Carregadores elétricos entre as vagas (luz verde à noite).
	var glow := StandardMaterial3D.new()
	glow.resource_name = "led_carregador"
	glow.albedo_color = Color(0.40, 1.0, 0.55)
	glow.emission_enabled = true
	glow.emission = Color(0.30, 1.0, 0.50)
	glow.emission_energy_multiplier = 0.6
	if _sky != null and _sky.has_method("register_night_emissive_material"):
		_sky.call("register_night_emissive_material", glow)
	for i: int in [3, 6]:
		var x: float = sx0 + i * stall
		_box(o, Vector3(x, GROUND_Y + 0.75, z_wall - 0.35), Vector3(0.42, 1.5, 0.3), paint)
		_box(o, Vector3(x, GROUND_Y + 1.15, z_wall - 0.52), Vector3(0.28, 0.3, 0.04), glow)
		_box(o, Vector3(x, GROUND_Y + 1.52, z_wall - 0.35), Vector3(0.5, 0.06, 0.38), _m(Color(0.13, 0.50, 0.56)))
	# Canteiro com cerca viva entre o corredor e a calçada (aberto na entrada).
	var hedge := _m(Color(0.26, 0.50, 0.22))
	_box(o, Vector3((x0 + 7.0 + x1) * 0.5, GROUND_Y + 0.2, z_out + 0.35), Vector3(x1 - x0 - 7.0, 0.4, 0.7), _m(C_STONE))
	_box(o, Vector3((x0 + 7.0 + x1) * 0.5, GROUND_Y + 0.6, z_out + 0.35), Vector3(x1 - x0 - 7.2, 0.5, 0.55), hedge)
	for k: int in range(6):
		_prop(FLOWERS[k % FLOWERS.size()], Vector3(x0 + 9.0 + k * 3.4, GROUND_Y + 0.4, z_out + 0.35), k * 1.3, 0.9)
	# Postes nas pontas e luz quente à noite.
	for px: float in [x0 + 0.6, x1 - 0.6]:
		_box(o, Vector3(px, GROUND_Y + 2.4, z_out + 1.3), Vector3(0.16, 4.8, 0.16), _m(C_DARK))
		_box(o, Vector3(px + (0.5 if px < 60.0 else -0.5), GROUND_Y + 4.75, z_out + 1.3), Vector3(1.1, 0.12, 0.2), _m(C_DARK))
		_box(o, Vector3(px + (0.9 if px < 60.0 else -0.9), GROUND_Y + 4.62, z_out + 1.3), Vector3(0.4, 0.12, 0.3), _lamp)
	var omni := OmniLight3D.new()
	omni.light_color = Color(1.0, 0.80, 0.55)
	omni.omni_range = 14.0
	omni.light_energy = 0.0
	omni.position = Vector3((x0 + x1) * 0.5, GROUND_Y + 5.0, (z_wall + z_out) * 0.5)
	_root.add_child(omni)
	if _sky != null and _sky.has_method("register_mood_light"):
		_sky.call("register_mood_light", omni, 0.0, 1.4)
	# Parquímetro e lixeira na entrada.
	_box(o, Vector3(x0 + 1.4, GROUND_Y + 0.65, z_out + 1.2), Vector3(0.36, 1.3, 0.3), _m(Color(0.13, 0.50, 0.56)))
	_box(o, Vector3(x0 + 1.4, GROUND_Y + 1.05, z_out + 1.04), Vector3(0.24, 0.2, 0.03), _win_dark)
	# Mural candy na parede norte da loja: faixas diagonais e bandeira quadriculada (sem texto).
	var mural: Array[Color] = [Color(0.86, 0.18, 0.20), Color(1.0, 0.80, 0.22), Color(0.13, 0.50, 0.56), Color(0.98, 0.60, 0.74)]
	for k: int in range(12):
		var mx: float = 50.0 + k * 1.6
		_box_b(o, Basis(Vector3.BACK, 0.5), Vector3(mx, GROUND_Y + 2.6, z_wall + 0.12), Vector3(0.9, 3.6, 0.06), _m(mural[k % mural.size()]))
	_box(o, Vector3(59.0, GROUND_Y + 0.75, z_wall + 0.14), Vector3(20.0, 0.12, 0.06), paint)
	_box(o, Vector3(59.0, GROUND_Y + 4.5, z_wall + 0.14), Vector3(20.0, 0.12, 0.06), paint)
	for cy: int in range(3):
		for cx: int in range(6):
			var col: Material = _m(C_DARK) if (cx + cy) % 2 == 0 else paint
			_box(o, Vector3(66.6 + cx * 0.45, GROUND_Y + 3.3 + cy * 0.45, z_wall + 0.16), Vector3(0.45, 0.45, 0.06), col)


# ------------------------------------------------------------------ Lote 6: Posto Octane

## Mantém a estrutura do posto (colisão da malha), troca o piso por um liso e aconchegante e acrescenta:
## faixas pintadas, toldo e varandinha na loja de conveniência, máquina de bebidas, calibrador,
## lava-rápido com escovas, expositor de óleo e pneus, floreiras e luz quente sob a cobertura à noite.
func _posto_upgrade(city_root: Node3D) -> void:
	var o := Transform3D.IDENTITY
	var posto: MeshInstance3D = city_root.find_child("Sector_09_Posto", true, false) as MeshInstance3D
	if posto != null and posto.mesh != null:
		var floor_mat := StandardMaterial3D.new()
		floor_mat.resource_name = "piso_posto_liso"
		floor_mat.albedo_color = Color(0.86, 0.82, 0.74)
		floor_mat.roughness = 0.88
		floor_mat.metallic_specular = 0.25
		posto.set_surface_override_material(0, floor_mat)
	var paint := _m(Color(0.97, 0.96, 0.90))
	var yellow := _m(Color(1.0, 0.80, 0.22))
	var red := _m(Color(0.86, 0.18, 0.20))
	var teal := _m(Color(0.13, 0.50, 0.56))
	var y0: float = 0.31
	# Faixas de pista sob a cobertura e setas de sentido.
	for z: float in [-57.0, -53.0]:
		var x: float = 52.0
		while x < 86.0:
			_box(o, Vector3(x, y0, z), Vector3(1.6, 0.01, 0.14), yellow)
			x += 3.0
	for ax: float in [54.0, 82.0]:
		_box(o, Vector3(ax, y0, -51.2), Vector3(1.6, 0.01, 0.3), paint)
		_box_b(o, Basis(Vector3.UP, PI * 0.25), Vector3(ax + 0.9, y0, -51.2), Vector3(0.6, 0.01, 0.6), paint)
	# Faixa de borda clara contornando o pátio.
	_box(o, Vector3(72.0, y0, -48.1), Vector3(46.0, 0.01, 0.18), paint)
	# Loja de conveniência (fachada em z -60, x 79,5–88,5): toldo listrado, deck, banco, máquina de bebidas, gelo.
	for i: int in range(10):
		var x: float = 79.6 + 0.9 * (i + 0.5)
		var col: Material = red if i % 2 == 0 else paint
		_box_b(o, Basis(Vector3.RIGHT, -0.35), Vector3(x, 3.45, -59.35), Vector3(0.905, 0.08, 1.5), col)
		_box(o, Vector3(x, 3.04, -58.7), Vector3(0.905, 0.3, 0.05), col)
	_box(o, Vector3(84.0, y0 + 0.05, -58.6), Vector3(9.6, 0.1, 2.6), _m(C_WOOD))
	_box(o, Vector3(81.0, y0 + 0.5, -59.0), Vector3(1.8, 0.08, 0.45), _m(C_WOOD))
	_box(o, Vector3(81.0, y0 + 0.8, -59.25), Vector3(1.8, 0.45, 0.06), _m(C_WOOD))
	var vend_glow := StandardMaterial3D.new()
	vend_glow.resource_name = "led_maquina_bebidas"
	vend_glow.albedo_color = Color(0.70, 0.92, 1.0)
	vend_glow.emission_enabled = true
	vend_glow.emission = Color(0.55, 0.85, 1.0)
	vend_glow.emission_energy_multiplier = 0.5
	if _sky != null and _sky.has_method("register_night_emissive_material"):
		_sky.call("register_night_emissive_material", vend_glow)
	_box(o, Vector3(87.6, y0 + 0.95, -59.3), Vector3(1.1, 1.9, 0.8), red)
	_box(o, Vector3(87.6, y0 + 1.15, -58.88), Vector3(0.8, 1.2, 0.04), vend_glow)
	_box(o, Vector3(85.8, y0 + 0.45, -59.2), Vector3(1.3, 0.9, 0.7), _m(Color(0.80, 0.92, 0.98)))
	_box(o, Vector3(85.8, y0 + 0.92, -59.2), Vector3(1.36, 0.06, 0.76), teal)
	for fx: float in [80.0, 83.0]:
		_box(o, Vector3(fx, y0 + 0.3, -57.6), Vector3(0.8, 0.6, 0.8), _m(Color(0.78, 0.42, 0.26)))
		_prop(BUSH, Vector3(fx, y0 + 0.6, -57.6), fx, 0.6)
	# Calibrador e água (perto da saída leste).
	_box(o, Vector3(90.5, y0 + 0.7, -52.0), Vector3(0.5, 1.4, 0.4), teal)
	_box(o, Vector3(90.5, y0 + 1.15, -51.79), Vector3(0.34, 0.34, 0.04), paint)
	_box(o, Vector3(90.5, y0 + 1.5, -52.0), Vector3(0.62, 0.12, 0.52), red)
	for k: int in range(5):
		_box(o, Vector3(90.25 - k * 0.12, y0 + 0.9 - k * 0.16, -51.75), Vector3(0.06, 0.06, 0.06), _m(C_DARK))
	# Expositor de óleo e pilha de pneus na frente da loja.
	_box(o, Vector3(78.2, y0 + 0.55, -57.3), Vector3(1.4, 1.1, 0.5), _m(C_WOOD))
	var oil: Array[Color] = [Color(1.0, 0.80, 0.22), Color(0.86, 0.18, 0.20), Color(0.13, 0.50, 0.56)]
	for r: int in range(2):
		for k: int in range(5):
			_box(o, Vector3(77.65 + k * 0.27, y0 + 0.8 + r * 0.42, -57.2), Vector3(0.2, 0.3, 0.16), _m(oil[(k + r) % 3]))
	for k: int in range(4):
		var t := CylinderMesh.new()
		t.top_radius = 0.42
		t.bottom_radius = 0.42
		t.height = 0.28
		t.radial_segments = 10
		t.rings = 1
		_mesh_node(t, Transform3D(Basis(), Vector3(76.4, y0 + 0.14 + k * 0.29, -57.6)), _m(Color(0.16, 0.17, 0.19)))
	# Lava-rápido no canto oeste (x 49–57, z -70 a -62), entrada para +Z.
	_car_wash(Transform3D(Basis(), Vector3(53.0, y0, -66.0)))
	# Floreiras ao longo da calçada, com espaço para as entradas.
	for fx: float in [62.0, 66.0, 70.0, 74.0]:
		_box(o, Vector3(fx, y0 + 0.25, -48.6), Vector3(2.0, 0.5, 0.7), _m(C_STONE))
		_prop(FLOWERS[int(fx) % FLOWERS.size()], Vector3(fx - 0.5, y0 + 0.5, -48.6), fx, 0.9)
		_prop(FLOWERS[(int(fx) + 1) % FLOWERS.size()], Vector3(fx + 0.5, y0 + 0.5, -48.6), fx + 1.0, 0.9)
	# Luz quente sob a cobertura à noite.
	for lx: float in [60.0, 76.0]:
		var omni := OmniLight3D.new()
		omni.light_color = Color(1.0, 0.86, 0.66)
		omni.omni_range = 12.0
		omni.light_energy = 0.0
		omni.position = Vector3(lx, 4.2, -55.0)
		_root.add_child(omni)
		if _sky != null and _sky.has_method("register_mood_light"):
			_sky.call("register_mood_light", omni, 0.0, 1.5)
	_toy_car(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(68.0, y0, -55.0)), Color(0.98, 0.60, 0.74))


func _car_wash(xf: Transform3D) -> void:
	var w: float = 6.4
	var d: float = 7.6
	var teal := _m(Color(0.13, 0.50, 0.56))
	var paint := _m(C_TRIM)
	var pink := _m(Color(0.98, 0.60, 0.74))
	for sx: float in [-1.0, 1.0]:
		_box(xf, Vector3(sx * (w * 0.5 - 0.15), 1.8, 0.0), Vector3(0.3, 3.6, d), teal)
		for k: int in range(4):
			_box(xf, Vector3(sx * (w * 0.5 - 0.32), 1.0 + k * 0.6, d * 0.5 - 0.1), Vector3(0.06, 0.3, 0.06), paint)
	_box(xf, Vector3(0.0, 3.75, 0.0), Vector3(w + 0.4, 0.3, d + 0.4), paint)
	_box(xf, Vector3(0.0, 1.8, -d * 0.5 + 0.1), Vector3(w, 3.6, 0.2), teal)
	# Arco listrado na entrada.
	for i: int in range(8):
		var x: float = -w * 0.5 + w * (i + 0.5) / 8.0
		_box(xf, Vector3(x, 4.2, d * 0.5 + 0.1), Vector3(w / 8.0 + 0.005, 0.6, 0.3), pink if i % 2 == 0 else paint)
	# Escovas giratórias (azul e rosa) e bolhas de espuma.
	var brush_cols: Array[Color] = [Color(0.30, 0.55, 0.95), Color(0.98, 0.60, 0.74)]
	for i: int in range(2):
		var b := CylinderMesh.new()
		b.top_radius = 0.55
		b.bottom_radius = 0.55
		b.height = 2.8
		b.radial_segments = 10
		b.rings = 1
		_mesh_node(b, xf * Transform3D(Basis(), Vector3((-1.0 if i == 0 else 1.0) * 2.1, 1.6, -0.6)), _m(brush_cols[i]))
	var top_b := CylinderMesh.new()
	top_b.top_radius = 0.45
	top_b.bottom_radius = 0.45
	top_b.height = w - 1.2
	top_b.radial_segments = 10
	top_b.rings = 1
	_mesh_node(top_b, xf * Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0.0, 3.1, 0.8)), _m(brush_cols[0]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	for k: int in range(9):
		var bubble := SphereMesh.new()
		var r: float = rng.randf_range(0.15, 0.35)
		bubble.radius = r
		bubble.height = r * 2.0
		bubble.radial_segments = 8
		bubble.rings = 4
		_mesh_node(bubble, xf * Transform3D(Basis(), Vector3(rng.randf_range(-2.6, 2.6), 3.95 + rng.randf_range(0.0, 0.4), rng.randf_range(-3.2, 3.2))), _m(Color(0.92, 0.97, 1.0)))
	_box(xf, Vector3(0.0, 0.02, 0.0), Vector3(w - 0.6, 0.02, d), _m(Color(0.55, 0.70, 0.80)))
	for k: int in range(int(d / 0.6)):
		_box(xf, Vector3(0.0, 0.04, -d * 0.5 + 0.3 + k * 0.6), Vector3(1.0, 0.02, 0.08), _m(C_DARK))
	_add_collision(xf, Vector3(-w * 0.5 + 0.15, 1.8, 0.0), Vector3(0.3, 3.6, d))
	_add_collision(xf, Vector3(w * 0.5 - 0.15, 1.8, 0.0), Vector3(0.3, 3.6, d))
	_add_collision(xf, Vector3(0.0, 1.8, -d * 0.5 + 0.1), Vector3(w, 3.6, 0.2))


# ------------------------------------------------------------------ construção da malha

func _make_shared_materials() -> void:
	_win_lit = StandardMaterial3D.new()
	_win_lit.resource_name = "janela_casa_acesa"
	_win_lit.albedo_color = Color(0.36, 0.52, 0.68)
	_win_lit.roughness = 0.35
	_win_lit.emission_enabled = true
	_win_lit.emission = Color(1.0, 0.76, 0.44)
	_win_lit.emission_energy_multiplier = 0.0
	_win_dark = StandardMaterial3D.new()
	_win_dark.resource_name = "janela_casa_apagada"
	_win_dark.albedo_color = Color(0.30, 0.44, 0.60)
	_win_dark.roughness = 0.35
	_shop_glass = StandardMaterial3D.new()
	_shop_glass.resource_name = "vidro_lanchonete"
	_shop_glass.albedo_color = Color(0.42, 0.58, 0.70)
	_shop_glass.roughness = 0.3
	_shop_glass.emission_enabled = true
	_shop_glass.emission = Color(1.0, 0.82, 0.56)
	_shop_glass.emission_energy_multiplier = 0.04
	# Vitrine do térreo comercial: mais clara de dia e brilho baixo à noite (fileiras longas estouravam).
	_vitrine = StandardMaterial3D.new()
	_vitrine.resource_name = "vidro_vitrine"
	_vitrine.albedo_color = Color(0.52, 0.70, 0.82)
	_vitrine.roughness = 0.3
	_vitrine.emission_enabled = true
	_vitrine.emission = Color(1.0, 0.70, 0.42)
	_vitrine.emission_energy_multiplier = 0.02
	_lamp = StandardMaterial3D.new()
	_lamp.resource_name = "lamp_casa"
	_lamp.albedo_color = Color(1.0, 0.88, 0.62)
	_lamp.emission_enabled = true
	_lamp.emission = Color(1.0, 0.78, 0.45)
	_lamp.emission_energy_multiplier = 0.4
	if _sky != null:
		if _sky.has_method("register_night_window_material"):
			_sky.call("register_night_window_material", _win_lit, 0.0, 1.7)
			_sky.call("register_night_window_material", _shop_glass, 0.04, 1.2)
			_sky.call("register_night_window_material", _vitrine, 0.02, 0.45)
		if _sky.has_method("register_night_emissive_material"):
			_sky.call("register_night_emissive_material", _lamp)


func _m(c: Color) -> StandardMaterial3D:
	var key: String = c.to_html()
	if _mats.has(key):
		return _mats[key] as StandardMaterial3D
	var m := StandardMaterial3D.new()
	m.resource_name = "vizinhanca_" + key
	# Mesma saturação "candy" do passe fosco (que não alcança cor por vértice).
	m.albedo_color = (load("res://scripts/city/city_v3_candy_matte.gd") as GDScript).call("candy", c)
	m.roughness = 0.9
	m.metallic_specular = 0.25
	_mats[key] = m
	return m


## Cores do kit (_m) vão todas para UMA superfície com cor por vértice; vidro, janela, lâmpada e neon
## ficam em superfícies próprias. Assim cada construção tem ~6 superfícies em vez de ~40.
func _st(mat: Material) -> SurfaceTool:
	var is_color: bool = mat.resource_name.begins_with("vizinhanca_")
	var key: String = "base" if is_color else str(mat.get_instance_id())
	if _sts.has(key):
		return (_sts[key] as Array)[0] as SurfaceTool
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_sts[key] = [st, _base_material() if is_color else mat]
	return st


func _col(mat: Material) -> Color:
	if mat.resource_name.begins_with("vizinhanca_"):
		return (mat as StandardMaterial3D).albedo_color
	return Color.WHITE


static var _shared_base: StandardMaterial3D = null


static func _base_material() -> StandardMaterial3D:
	if _shared_base == null:
		_shared_base = StandardMaterial3D.new()
		_shared_base.resource_name = "kit_vizinhanca_cores"
		_shared_base.vertex_color_use_as_albedo = true
		_shared_base.vertex_color_is_srgb = true
		_shared_base.roughness = 0.9
		_shared_base.metallic_specular = 0.25
	return _shared_base


func _box(xf: Transform3D, center: Vector3, size: Vector3, mat: Material) -> void:
	_box_b(xf, Basis(), center, size, mat)


## Caixa com rotação local: 6 faces planas, frente horária (padrão Godot).
func _box_b(xf: Transform3D, basis: Basis, center: Vector3, size: Vector3, mat: Material) -> void:
	var st := _st(mat)
	var col: Color = _col(mat)
	var h: Vector3 = size * 0.5
	var full := xf * Transform3D(basis, center)
	var faces: Array[Array] = [
		[Vector3.RIGHT, Vector3.BACK * -1.0, Vector3.UP, h.x, h.z, h.y],
		[Vector3.LEFT, Vector3.BACK, Vector3.UP, h.x, h.z, h.y],
		[Vector3.BACK, Vector3.RIGHT, Vector3.UP, h.z, h.x, h.y],
		[Vector3.FORWARD, Vector3.LEFT, Vector3.UP, h.z, h.x, h.y],
		[Vector3.UP, Vector3.RIGHT, Vector3.FORWARD, h.y, h.x, h.z],
		[Vector3.DOWN, Vector3.RIGHT, Vector3.BACK, h.y, h.x, h.z],
	]
	for f: Array in faces:
		var n: Vector3 = f[0]
		var u: Vector3 = (f[1] as Vector3) * float(f[4])
		var v: Vector3 = (f[2] as Vector3) * float(f[5])
		var c: Vector3 = n * float(f[3])
		var a: Vector3 = full * (c - u - v)
		var b: Vector3 = full * (c + u - v)
		var cc: Vector3 = full * (c + u + v)
		var d: Vector3 = full * (c - u + v)
		var nn: Vector3 = (full.basis * n).normalized()
		for p: Vector3 in [a, cc, b, a, d, cc]:
			st.set_color(col)
			st.set_normal(nn)
			st.add_vertex(p)


## Triângulo já na ordem horária vista de fora.
func _tri(xf: Transform3D, a: Vector3, b: Vector3, c: Vector3, mat: Material) -> void:
	var st := _st(mat)
	var col: Color = _col(mat)
	var pa: Vector3 = xf * a
	var pb: Vector3 = xf * b
	var pc: Vector3 = xf * c
	var n: Vector3 = (pc - pa).cross(pb - pa).normalized()
	for p: Vector3 in [pa, pb, pc]:
		st.set_color(col)
		st.set_normal(n)
		st.add_vertex(p)


func _commit(node_name: String) -> void:
	var mesh := ArrayMesh.new()
	for key: Variant in _sts.keys():
		var pair: Array = _sts[key] as Array
		(pair[0] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, pair[1] as Material)
	_sts.clear()
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	_root.add_child(mi)
	_commit_props()


## Primitiva da Godot (cilindro, esfera) entra na mesma malha da construção.
func _mesh_node(mesh: PrimitiveMesh, xf: Transform3D, mat: Material) -> void:
	var st := _st(mat)
	var col: Color = _col(mat)
	var arrays: Array = mesh.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var nb: Basis = xf.basis.inverse().transposed()
	var count: int = idx.size() if not idx.is_empty() else verts.size()
	for i: int in range(count):
		var vi: int = idx[i] if not idx.is_empty() else i
		st.set_color(col)
		st.set_normal((nb * norms[vi]).normalized())
		st.add_vertex(xf * verts[vi])


## Planta/árvore: só guarda a posição; no _commit cada modelo vira um MultiMesh (poucas draw calls).
func _prop(path: String, pos: Vector3, yaw: float, scale: float) -> void:
	if not ResourceLoader.exists(path):
		return
	if not _props.has(path):
		_props[path] = []
	(_props[path] as Array).append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale), pos))


func _commit_props() -> void:
	for path: Variant in _props.keys():
		var ps: PackedScene = load(str(path)) as PackedScene
		if ps == null:
			continue
		var inst: Node3D = ps.instantiate() as Node3D
		var parts: Array = []
		_collect_meshes(inst, Transform3D.IDENTITY, parts)
		var placements: Array = _props[path] as Array
		for part: Array in parts:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part[0] as Mesh
			mm.instance_count = placements.size()
			for i: int in range(placements.size()):
				mm.set_instance_transform(i, (placements[i] as Transform3D) * (part[1] as Transform3D))
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "Plantas_" + str(path).get_file().get_basename()
			mmi.multimesh = mm
			_root.add_child(mmi)
		inst.free()
	_props.clear()


func _collect_meshes(n: Node, parent_xf: Transform3D, out: Array) -> void:
	var xf: Transform3D = parent_xf
	if n is Node3D:
		xf = parent_xf * (n as Node3D).transform
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mi := n as MeshInstance3D
		var mesh: Mesh = mi.mesh
		# Materiais de override da cena vão para a cópia da malha.
		var has_override: bool = false
		for s2: int in range(mesh.get_surface_count()):
			if mi.get_surface_override_material(s2) != null:
				has_override = true
		if has_override and mesh is ArrayMesh:
			mesh = (mesh as ArrayMesh).duplicate() as ArrayMesh
			for s2: int in range(mesh.get_surface_count()):
				var o: Material = mi.get_surface_override_material(s2)
				if o != null:
					(mesh as ArrayMesh).surface_set_material(s2, o)
		out.append([mesh, xf])
	for c: Node in n.get_children():
		_collect_meshes(c, xf, out)


func _add_collision(xf: Transform3D, center: Vector3, size: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = size
	cs.shape = bx
	cs.transform = xf * Transform3D(Basis(), center)
	_body.add_child(cs)
