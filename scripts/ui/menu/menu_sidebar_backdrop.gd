class_name MenuSidebarBackdrop
extends Control

## Painel lateral esquerdo do Menu Principal (fiel a menu_aprovado.png):
## - Fundo marrom-ameixa escuro com borda direita suavemente curva
## - Faixa vertical quadriculada discreta na extremidade esquerda
## - Detalhe de contorno sutil separando o painel do café sem invadir os personagens

const COL_BASE := Color(0.118, 0.075, 0.102, 0.97)
const COL_CHECKER_A := Color(0.176, 0.125, 0.158, 0.92)
const COL_CHECKER_B := Color(0.088, 0.055, 0.078, 0.92)
const COL_EDGE_DARK := Color(0.065, 0.035, 0.052, 0.95)
const COL_EDGE_WARM := Color(0.29, 0.18, 0.16, 0.65)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 2.0 or h <= 2.0:
		return

	# Polígono com curvatura elegante na borda direita (idêntico à silhueta da referência aprovada)
	var pts := PackedVector2Array()
	pts.append(Vector2(0.0, 0.0))
	var steps: int = 24
	for i: int in range(steps + 1):
		var t: float = float(i) / float(steps)
		# Leve arco côncavo: mais largo no topo/base, recolhendo sutilmente perto do treinador
		var curve_in: float = sin(t * PI) * (w * 0.072)
		var x: float = w - curve_in
		pts.append(Vector2(x, t * h))
	pts.append(Vector2(0.0, h))

	draw_colored_polygon(pts, COL_BASE)

	# Faixa vertical quadriculada discreta na borda esquerda (2 colunas pixeladas como na referência)
	var cell: float = clampf(h / 42.0, 14.0, 24.0)
	var cols: int = 2
	var rows: int = int(ceil(h / cell))
	for r: int in range(rows):
		for c: int in range(cols):
			var col: Color = COL_CHECKER_A if ((r + c) % 2 == 0) else COL_CHECKER_B
			draw_rect(Rect2(float(c) * cell, float(r) * cell, cell, cell), col)

	# Faixa sutil no topo-direito do painel (como na referência)
	for r2: int in range(4):
		for c2: int in range(3):
			var col2: Color = COL_CHECKER_A if ((r2 + c2) % 2 == 0) else COL_CHECKER_B
			var rx: float = w - float(3 - c2) * cell
			draw_rect(Rect2(rx, float(r2) * cell, cell, cell), col2)

	# Borda direita dupla suave (sombra + filete quente)
	var edge := PackedVector2Array()
	for i: int in range(steps + 1):
		var t: float = float(i) / float(steps)
		var curve_in: float = sin(t * PI) * (w * 0.072)
		edge.append(Vector2(w - curve_in, t * h))
	draw_polyline(edge, COL_EDGE_DARK, 5.0, true)
	draw_polyline(edge, COL_EDGE_WARM, 2.0, true)
