class_name RaceMinimap
extends Control

## Minimapa 2D Street Rivals ao vivo do traçado da pista e posição dos competidores (2 ou 8 carros).

var _normalized_points: PackedVector2Array = PackedVector2Array()
var _bounds_min: Vector2 = Vector2(-40.0, -20.0)
var _bounds_size: Vector2 = Vector2(80.0, 40.0)
var _racer_dots: Array[Dictionary] = []


func configure_from_curve(curve: Curve3D, sample_count: int = 72) -> void:
	_normalized_points.clear()
	if curve == null or curve.get_baked_length() <= 0.0:
		return

	var raw_pts: Array[Vector2] = []
	var min_x: float = INF
	var max_x: float = -INF
	var min_z: float = INF
	var max_z: float = -INF

	var total_len: float = curve.get_baked_length()
	for i: int in range(sample_count):
		var d: float = (float(i) / float(sample_count)) * total_len
		var p3: Vector3 = curve.sample_baked(d, true)
		var p2 := Vector2(p3.x, p3.z)
		raw_pts.append(p2)
		min_x = minf(min_x, p2.x)
		max_x = maxf(max_x, p2.x)
		min_z = minf(min_z, p2.y)
		max_z = maxf(max_z, p2.y)

	_bounds_min = Vector2(min_x, min_z)
	_bounds_size = Vector2(maxf(max_x - min_x, 1.0), maxf(max_z - min_z, 1.0))

	for p2: Vector2 in raw_pts:
		_normalized_points.append(_world_to_norm(p2))
	if not _normalized_points.is_empty():
		_normalized_points.append(_normalized_points[0])
	queue_redraw()


func update_racers(racers: Array[Dictionary]) -> void:
	_racer_dots = racers
	queue_redraw()


func _world_to_norm(p2: Vector2) -> Vector2:
	var scale_span: float = maxf(_bounds_size.x, _bounds_size.y)
	var centered: Vector2 = (p2 - _bounds_min) - (_bounds_size * 0.5)
	return (centered / scale_span) + Vector2(0.5, 0.5)


func _norm_to_local(norm: Vector2) -> Vector2:
	var pad: float = 14.0
	var inner: Vector2 = size - Vector2(pad * 2.0, pad * 2.0)
	var span: float = minf(inner.x, inner.y)
	var origin: Vector2 = (size - Vector2(span, span)) * 0.5
	return origin + norm * span


func _draw() -> void:
	if _normalized_points.size() < 2:
		return

	var screen_pts := PackedVector2Array()
	for np: Vector2 in _normalized_points:
		screen_pts.append(_norm_to_local(np))

	# Borda externa escura + filete metálico + asfalto + linha central de corrida
	draw_polyline(screen_pts, Color(0.03, 0.035, 0.05, 0.98), 11.5, true)
	draw_polyline(screen_pts, Color(0.76, 0.80, 0.86, 0.80), 8.2, true)
	draw_polyline(screen_pts, Color(0.16, 0.18, 0.23, 0.98), 6.0, true)
	draw_polyline(screen_pts, Color(0.86, 0.14, 0.18, 0.45), 1.6, true)

	# Faixa de largada/chegada perpendicular ao traçado
	var start_p: Vector2 = screen_pts[0]
	var next_p: Vector2 = screen_pts[1]
	var tangent: Vector2 = (next_p - start_p).normalized()
	var normal: Vector2 = Vector2(-tangent.y, tangent.x)
	draw_line(start_p - normal * 6.5, start_p + normal * 6.5, Color(0.04, 0.04, 0.06, 1.0), 5.0, true)
	draw_line(start_p - normal * 5.5, start_p + normal * 5.5, Color(0.98, 0.96, 0.92, 1.0), 2.8, true)

	# Competidores (rivais primeiro, jogador no topo)
	var player_dot: Dictionary = {}
	for dot: Dictionary in _racer_dots:
		if bool(dot.get("is_player", false)):
			player_dot = dot
			continue
		var pos: Vector2 = _norm_to_local(_world_to_norm(dot["pos"]))
		var col: Color = dot.get("color", StreetRivalsTheme.RED_LT)
		var is_target: bool = bool(dot.get("is_target", false))
		if is_target:
			draw_arc(pos, 9.0, 0.0, TAU, 20, StreetRivalsTheme.RED_LT, 2.4, true)
		draw_circle(pos, 5.8, Color(0.03, 0.03, 0.05, 1.0))
		draw_circle(pos, 4.2, col)

	if not player_dot.is_empty():
		var p_pos: Vector2 = _norm_to_local(_world_to_norm(player_dot["pos"]))
		draw_circle(p_pos, 8.2, Color(0.03, 0.03, 0.05, 1.0))
		draw_circle(p_pos, 6.8, StreetRivalsTheme.GOLD)
		draw_circle(p_pos, 4.2, Color.WHITE)
