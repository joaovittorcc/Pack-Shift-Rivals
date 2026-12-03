class_name CityMinimapControl
extends Control

## Mapa 2D estilizado "Street Rivals" da Cidade V3 (9 quarteirões, ruas, praça, edifícios e POIs).
## Reutilizado no minimapa REDONDO da HUD (superior esquerdo) e no Mapa ampliado [M].

signal poi_clicked(poi: Dictionary)

const WORLD_HALF_EXTENT: float = 120.0

var interactive_mode: bool = false
var follow_player: bool = true
var zoom_level: float = 1.95
var pan_world_offset: Vector2 = Vector2.ZERO
var selected_poi_id: String = ""

var _player_world_pos: Vector3 = Vector3(-79.5, 0.36, 68.5)
var _player_yaw: float = PI
var _roads: Array[PackedVector2Array] = []
var _blocks: Array[Rect2] = []
var _pois: Array[Dictionary] = []
var _poi_textures: Dictionary = {}
var _dragging: bool = false
var _drag_moved: bool = false


func _ready() -> void:
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	for icon_name: String in ["poi_home.png", "poi_shop.png", "poi_race.png", "poi_bar.png", "poi_rival.png", "poi_landmark.png"]:
		var tex: Texture2D = StreetRivalsTheme.get_tex(icon_name)
		if tex != null:
			_poi_textures[icon_name] = tex


func configure_from_manifest(manifest: Dictionary, gps_destinations: Array[Dictionary]) -> void:
	_roads.clear()
	_blocks.clear()
	_pois.clear()

	if manifest.has("traffic_paths") and manifest["traffic_paths"] is Dictionary:
		var paths_dict: Dictionary = manifest["traffic_paths"] as Dictionary
		for key: Variant in paths_dict.keys():
			var arr: Variant = paths_dict[key]
			if not (arr is Array):
				continue
			var pts := PackedVector2Array()
			for p: Variant in (arr as Array):
				if p is Array and (p as Array).size() >= 3:
					pts.append(Vector2(float(p[0]), float(p[2])))
			if pts.size() >= 2:
				if str(key).begins_with("TRAFFIC_OUTER"):
					pts.append(pts[0])
				_roads.append(pts)

	if manifest.has("building_colliders") and manifest["building_colliders"] is Array:
		for entry: Variant in manifest["building_colliders"]:
			if not (entry is Dictionary):
				continue
			var d: Dictionary = entry as Dictionary
			var c: Array = d.get("center", [0.0, 0.0, 0.0])
			var s: Array = d.get("size", [10.0, 10.0, 10.0])
			var cx: float = float(c[0])
			var cz: float = float(c[2])
			var sx: float = float(s[0])
			var sz: float = float(s[2])
			_blocks.append(Rect2(cx - sx * 0.5, cz - sz * 0.5, sx, sz))

	# Prédios-herói da Cidade V3
	_blocks.append(Rect2(-90.0, 62.5, 14.0, 10.0))  # Casa / Garagem
	_blocks.append(Rect2(-24.0, 58.0, 16.0, 14.0))  # MiniBox
	_blocks.append(Rect2(-67.0, -21.0, 16.0, 18.0)) # Garagem Turbo Pro
	_blocks.append(Rect2(53.0, -21.0, 16.0, 18.0))  # Boutique Colecionador
	_blocks.append(Rect2(52.0, 58.0, 16.0, 14.0))   # Bar Rota 88
	_blocks.append(Rect2(60.0, -64.0, 22.0, 16.0))  # Posto Octane

	for idx: int in range(gps_destinations.size()):
		var dest: Dictionary = gps_destinations[idx]
		var pname: String = str(dest.get("name", "Local"))
		var pos3: Vector3 = dest.get("pos", Vector3.ZERO)
		var kind: String = _classify_poi(pname)
		_pois.append({
			"id": "poi_%d" % idx,
			"name": pname,
			"pos": pos3,
			"yaw": float(dest.get("yaw", 0.0)),
			"kind": kind,
			"color": _poi_color(kind),
			"short": _poi_short_tag(kind),
			"icon": _poi_icon_file(kind),
		})

	queue_redraw()


func update_player(world_pos: Vector3, yaw_rad: float) -> void:
	_player_world_pos = world_pos
	_player_yaw = yaw_rad
	queue_redraw()


func set_zoom(new_zoom: float) -> void:
	zoom_level = clampf(new_zoom, 0.85, 3.8)
	queue_redraw()


func reset_view() -> void:
	pan_world_offset = Vector2.ZERO
	zoom_level = 1.05 if interactive_mode else 1.95
	queue_redraw()


func get_pois() -> Array[Dictionary]:
	return _pois


func _gui_input(event: InputEvent) -> void:
	if not interactive_mode:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			set_zoom(zoom_level * 1.16)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			set_zoom(zoom_level / 1.16)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_dragging = true
				_drag_moved = false
			else:
				var was_click: bool = _dragging and not _drag_moved
				_dragging = false
				if was_click:
					_try_select_poi_at(mb.position)
	elif event is InputEventMouseMotion and _dragging:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if mm.relative.length() > 1.5:
			_drag_moved = true
		var px_per_m: float = _pixels_per_meter()
		if px_per_m > 0.001:
			pan_world_offset -= mm.relative / px_per_m
			pan_world_offset.x = clampf(pan_world_offset.x, -WORLD_HALF_EXTENT, WORLD_HALF_EXTENT)
			pan_world_offset.y = clampf(pan_world_offset.y, -WORLD_HALF_EXTENT, WORLD_HALF_EXTENT)
			queue_redraw()


func _try_select_poi_at(local_click: Vector2) -> void:
	var best_poi: Dictionary = {}
	var best_dist: float = 26.0
	for poi: Dictionary in _pois:
		var p3: Vector3 = poi["pos"]
		var screen_p: Vector2 = _world_to_canvas(Vector2(p3.x, p3.z))
		var d: float = screen_p.distance_to(local_click)
		if d < best_dist:
			best_dist = d
			best_poi = poi
	if not best_poi.is_empty():
		selected_poi_id = str(best_poi["id"])
		poi_clicked.emit(best_poi)
		queue_redraw()


func _pixels_per_meter() -> float:
	var min_dim: float = minf(size.x, size.y)
	return (min_dim / (WORLD_HALF_EXTENT * 2.0)) * zoom_level


func _center_world() -> Vector2:
	if follow_player and not interactive_mode:
		return Vector2(_player_world_pos.x, _player_world_pos.z)
	return pan_world_offset


func _world_to_canvas(world_xz: Vector2) -> Vector2:
	var px_per_m: float = _pixels_per_meter()
	var c_world: Vector2 = _center_world()
	return size * 0.5 + (world_xz - c_world) * px_per_m


func _draw() -> void:
	if size.x < 8.0 or size.y < 8.0:
		return

	# 1. Base cartográfica Street Rivals (asfalto grafite + áreas verdes escuras)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.11, 0.14, 0.13, 1.0))

	# 2. Cinturão verde, lotes urbanos e Praça Central
	_draw_world_rect(Rect2(-116.0, -116.0, 232.0, 232.0), Color(0.16, 0.25, 0.17, 0.92))
	_draw_world_rect(Rect2(-96.0, -96.0, 192.0, 192.0), Color(0.20, 0.23, 0.26, 1.0))
	_draw_world_rect(Rect2(-26.0, -24.0, 52.0, 48.0), Color(0.18, 0.36, 0.22, 1.0)) # Praça Central
	_draw_world_rect(Rect2(-6.5, -6.5, 13.0, 13.0), Color(0.18, 0.56, 0.84, 0.95))   # Fonte Central

	# 3. Grade de avenidas principais com faixa central sutil
	var road_w: float = maxf(4.5, 11.5 * _pixels_per_meter())
	var curb_w: float = road_w + 2.4
	var line_w: float = maxf(1.0, 1.4 * _pixels_per_meter())
	for road_x: float in [-96.0, -38.0, 38.0, 96.0]:
		var a: Vector2 = _world_to_canvas(Vector2(road_x, -106.0))
		var b: Vector2 = _world_to_canvas(Vector2(road_x, 106.0))
		draw_line(a, b, Color(0.06, 0.07, 0.09, 0.95), curb_w)
		draw_line(a, b, Color(0.12, 0.13, 0.17, 1.0), road_w)
		draw_line(a, b, Color(0.86, 0.78, 0.52, 0.36), line_w)
	for road_z: float in [-96.0, -38.0, 40.0, 96.0]:
		var a: Vector2 = _world_to_canvas(Vector2(-106.0, road_z))
		var b: Vector2 = _world_to_canvas(Vector2(106.0, road_z))
		draw_line(a, b, Color(0.06, 0.07, 0.09, 0.95), curb_w)
		draw_line(a, b, Color(0.12, 0.13, 0.17, 1.0), road_w)
		draw_line(a, b, Color(0.86, 0.78, 0.52, 0.36), line_w)

	for poly: PackedVector2Array in _roads:
		var screen_pts := PackedVector2Array()
		for p: Vector2 in poly:
			screen_pts.append(_world_to_canvas(p))
		if screen_pts.size() >= 2:
			draw_polyline(screen_pts, Color(0.14, 0.16, 0.21, 0.85), maxf(2.0, road_w * 0.42), true)

	# 4. Edifícios e quarteirões com sombra/relevo sutil
	for r: Rect2 in _blocks:
		_draw_world_rect(r, Color(0.32, 0.35, 0.41, 0.96), Color(0.06, 0.07, 0.10, 0.98))

	# 5. POIs com ícones circulares Street Rivals (carrinho de compras, casa, bandeira xadrez, etc.)
	var font: Font = StreetRivalsTheme.get_font()
	var icon_sz: float = 24.0 if interactive_mode else 19.0
	for poi: Dictionary in _pois:
		var p3: Vector3 = poi["pos"]
		var sp: Vector2 = _world_to_canvas(Vector2(p3.x, p3.z))
		if sp.x < -16.0 or sp.x > size.x + 16.0 or sp.y < -16.0 or sp.y > size.y + 16.0:
			continue
		var is_sel: bool = (str(poi["id"]) == selected_poi_id)
		var col: Color = poi["color"]
		var icon_key: String = str(poi.get("icon", ""))
		var tex: Texture2D = _poi_textures.get(icon_key, null) as Texture2D
		var sz: float = icon_sz + (5.0 if is_sel else 0.0)

		if is_sel:
			draw_arc(sp, sz * 0.5 + 4.0, 0.0, TAU, 28, StreetRivalsTheme.GOLD, 2.8, true)

		if tex != null:
			draw_texture_rect(tex, Rect2(sp - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), false)
		else:
			var rad: float = (8.5 if is_sel else 6.0) if interactive_mode else 5.0
			draw_circle(sp, rad + 2.0, Color(0.04, 0.05, 0.08, 1.0))
			draw_circle(sp, rad, col)

		if interactive_mode and font != null:
			var label_txt: String = str(poi["short"])
			var lpos: Vector2 = sp + Vector2(sz * 0.5 + 4.0, 4.0)
			draw_string(font, lpos + Vector2(1.0, 1.0), label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.03, 0.03, 0.05, 0.96))
			draw_string(font, lpos, label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, StreetRivalsTheme.CREAM)

	# 6. Seta direcional do jogador (vermelho corrida + brilho branco + contorno escuro, igual à referência!)
	var p_screen: Vector2 = _world_to_canvas(Vector2(_player_world_pos.x, _player_world_pos.z))
	var fwd := Vector2(-sin(_player_yaw), -cos(_player_yaw)).normalized()
	var right_v := Vector2(-fwd.y, fwd.x)
	var arrow_s: float = 12.0 if interactive_mode else 10.5
	var tip: Vector2 = p_screen + fwd * arrow_s
	var left_wing: Vector2 = p_screen - fwd * (arrow_s * 0.72) - right_v * (arrow_s * 0.66)
	var right_wing: Vector2 = p_screen - fwd * (arrow_s * 0.72) + right_v * (arrow_s * 0.66)
	var notch: Vector2 = p_screen - fwd * (arrow_s * 0.30)

	# Borda externa branca + contorno preto para contraste imediato
	var poly_arrow := PackedVector2Array([tip, right_wing, notch, left_wing])
	var outline_pts := PackedVector2Array([tip, right_wing, notch, left_wing, tip])
	draw_polyline(outline_pts, Color(0.03, 0.03, 0.05, 1.0), 4.2, true)
	draw_colored_polygon(poly_arrow, StreetRivalsTheme.RED_LT)
	# Metade direita em branco/prata estilizado (efeito seta 3D esportiva)
	var half_white := PackedVector2Array([tip, right_wing, notch])
	draw_colored_polygon(half_white, Color(0.98, 0.97, 0.96, 0.95))
	draw_polyline(outline_pts, Color(0.05, 0.05, 0.07, 1.0), 1.8, true)


func _draw_world_rect(r: Rect2, fill: Color, border: Color = Color(0, 0, 0, 0)) -> void:
	var tl: Vector2 = _world_to_canvas(r.position)
	var br: Vector2 = _world_to_canvas(r.end)
	var sr := Rect2(tl, br - tl)
	if sr.end.x < 0.0 or sr.position.x > size.x or sr.end.y < 0.0 or sr.position.y > size.y:
		return
	draw_rect(sr, fill, true)
	if border.a > 0.01:
		draw_rect(sr, border, false, 1.4)


func _classify_poi(poi_name: String) -> String:
	var low: String = poi_name.to_lower()
	if low.begins_with("rival:"):
		return "rival"
	if "casa" in low or "garagem-hub" in low:
		return "home"
	if "loja" in low or "minibox" in low or "turbo" in low or "boutique" in low:
		return "shop"
	if "campeonato" in low or "praça" in low:
		return "championship"
	if "bar" in low:
		return "bar"
	if "rival" in low:
		return "rival"
	return "landmark"


func _poi_color(kind: String) -> Color:
	match kind:
		"home":
			return Color(0.24, 0.62, 1.0, 1.0)
		"shop":
			return StreetRivalsTheme.GOLD
		"championship":
			return StreetRivalsTheme.CREAM
		"bar":
			return StreetRivalsTheme.RED_LT
		"rival":
			return Color(0.76, 0.42, 1.0, 1.0)
		_:
			return StreetRivalsTheme.GREEN


func _poi_icon_file(kind: String) -> String:
	match kind:
		"home":
			return "poi_home.png"
		"shop":
			return "poi_shop.png"
		"championship":
			return "poi_race.png"
		"bar":
			return "poi_bar.png"
		"rival":
			return "poi_rival.png"
		_:
			return "poi_landmark.png"


func _poi_short_tag(kind: String) -> String:
	match kind:
		"home":
			return "Casa"
		"shop":
			return "Loja"
		"championship":
			return "Rivals Cup"
		"bar":
			return "Bar Rota 88"
		"rival":
			return "Rival"
		_:
			return "Posto"
