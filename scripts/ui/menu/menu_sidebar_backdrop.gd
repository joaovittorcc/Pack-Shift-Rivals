class_name MenuSidebarBackdrop
extends Control

## Painel lateral esquerdo do Menu Principal no estilo Street Rivals:
## - Fundo carbono/preto profundo com curvatura direita suave
## - Faixa vertical quadriculada discreta na extremidade esquerda
## - Borda dupla metálica + acento vermelho corrida separando o menu do Rivals Café

const COL_BASE := Color(0.052, 0.056, 0.072, 0.97)
const COL_CHECKER_A := Color(0.115, 0.124, 0.155, 0.90)
const COL_CHECKER_B := Color(0.038, 0.042, 0.054, 0.90)
const COL_EDGE_DARK := Color(0.02, 0.022, 0.032, 0.98)
const COL_EDGE_SILVER := Color(0.84, 0.87, 0.92, 0.88)
const COL_EDGE_RED := Color(0.86, 0.12, 0.15, 0.95)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 2.0 or h <= 2.0:
		return

	var pts := PackedVector2Array()
	pts.append(Vector2(0.0, 0.0))
	var steps: int = 24
	for i: int in range(steps + 1):
		var t: float = float(i) / float(steps)
		var curve_in: float = sin(t * PI) * (w * 0.068)
		var x: float = w - curve_in
		pts.append(Vector2(x, t * h))
	pts.append(Vector2(0.0, h))

	draw_colored_polygon(pts, COL_BASE)

	# Faixa vertical quadriculada sutil na borda esquerda
	var cell: float = clampf(h / 42.0, 14.0, 24.0)
	var cols: int = 2
	var rows: int = int(ceil(h / cell))
	for r: int in range(rows):
		for c: int in range(cols):
			var col: Color = COL_CHECKER_A if ((r + c) % 2 == 0) else COL_CHECKER_B
			draw_rect(Rect2(float(c) * cell, float(r) * cell, cell, cell), col)

	# Risco diagonal vermelho sutil atrás do topo do menu
	var slash := PackedVector2Array([
		Vector2(0.0, h * 0.25),
		Vector2(w * 0.94, h * 0.16),
		Vector2(w * 0.92, h * 0.19),
		Vector2(0.0, h * 0.29),
	])
	draw_colored_polygon(slash, Color(0.86, 0.12, 0.15, 0.24))

	# Borda direita metálica + filete vermelho corrida
	var edge := PackedVector2Array()
	var edge_inner := PackedVector2Array()
	for i: int in range(steps + 1):
		var t: float = float(i) / float(steps)
		var curve_in: float = sin(t * PI) * (w * 0.068)
		edge.append(Vector2(w - curve_in, t * h))
		edge_inner.append(Vector2(w - curve_in - 3.5, t * h))
	draw_polyline(edge, COL_EDGE_DARK, 7.0, true)
	draw_polyline(edge, COL_EDGE_SILVER, 2.4, true)
	draw_polyline(edge_inner, COL_EDGE_RED, 1.8, true)
