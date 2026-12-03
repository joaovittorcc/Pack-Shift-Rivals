class_name StreetStyleBox
extends StyleBox

## Caixa "Street Rivals": fundo preto com cantos cortados em diagonal, borda vermelha,
## risco de tinta e detalhe quadriculado de bandeira de corrida. Desenhada por código
## (sem textura), então escala para qualquer tamanho.

var fill: Color = Color(0.055, 0.05, 0.055, 0.96)
var fill_top: Color = Color(0.12, 0.1, 0.105, 0.96)
var border: Color = Color(0.86, 0.12, 0.14, 1.0)
var border_width: float = 2.0
var cut: float = 12.0
var cut_tl: bool = true
var cut_br: bool = true
var cut_tr: bool = false
var cut_bl: bool = false
var ink: bool = true
var checker: bool = false
var glow: Color = Color(0.0, 0.0, 0.0, 0.0)


func _outline(rect: Rect2, inset: float = 0.0) -> PackedVector2Array:
	var r := rect.grow(-inset)
	var c: float = maxf(0.0, cut - inset * 0.4)
	var pts := PackedVector2Array()
	var p := r.position
	var e := r.end
	pts.append(Vector2(p.x + (c if cut_tl else 0.0), p.y))
	pts.append(Vector2(e.x - (c if cut_tr else 0.0), p.y))
	if cut_tr:
		pts.append(Vector2(e.x, p.y + c))
	pts.append(Vector2(e.x, e.y - (c if cut_br else 0.0)))
	if cut_br:
		pts.append(Vector2(e.x - c, e.y))
	pts.append(Vector2(p.x + (c if cut_bl else 0.0), e.y))
	if cut_bl:
		pts.append(Vector2(p.x, e.y - c))
	pts.append(Vector2(p.x, p.y + (c if cut_tl else 0.0)))
	return pts


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if rect.size.x < 4.0 or rect.size.y < 4.0:
		return
	var half: float = border_width * 0.5
	var out := _outline(rect, half)
	if glow.a > 0.0:
		var g := _outline(rect.grow(3.0), 0.0)
		var gc := PackedColorArray()
		for i in g.size():
			gc.append(glow)
		RenderingServer.canvas_item_add_polygon(to_canvas_item, g, gc)
	var colors := PackedColorArray()
	for i in out.size():
		var t: float = clampf((out[i].y - rect.position.y) / maxf(rect.size.y, 1.0), 0.0, 1.0)
		colors.append(fill_top.lerp(fill, clampf(t * 1.6, 0.0, 1.0)))
	RenderingServer.canvas_item_add_polygon(to_canvas_item, out, colors)
	if ink and rect.size.x > 60.0 and rect.size.y > 22.0:
		var ic := Color(border.r, border.g, border.b, 0.55)
		var x0 := rect.position.x + border_width + 2.0
		var yb := rect.end.y - border_width - 2.0
		var w := minf(rect.size.x * 0.42, 150.0)
		var h := minf(rect.size.y * 0.22, 10.0)
		var quad := PackedVector2Array([Vector2(x0, yb), Vector2(x0 + w, yb), Vector2(x0 + w - h * 1.6, yb - h), Vector2(x0 + h * 0.6, yb - h)])
		RenderingServer.canvas_item_add_polygon(to_canvas_item, quad, PackedColorArray([ic, ic, ic, ic]))
		var w2 := minf(rect.size.x * 0.2, 64.0)
		var xr := rect.end.x - border_width - 2.0 - (cut if cut_tr else 0.0)
		var yt := rect.position.y + border_width + 2.0
		var quad2 := PackedVector2Array([Vector2(xr, yt), Vector2(xr - w2, yt), Vector2(xr - w2 + h * 1.4, yt + h * 0.7), Vector2(xr, yt + h * 0.7)])
		var ic2 := Color(border.r, border.g, border.b, 0.4)
		RenderingServer.canvas_item_add_polygon(to_canvas_item, quad2, PackedColorArray([ic2, ic2, ic2, ic2]))
	if checker and rect.size.x > 90.0 and rect.size.y > 30.0:
		var s: float = clampf(rect.size.y * 0.14, 4.0, 8.0)
		var bx: float = rect.end.x - border_width - 2.0 - cut - s * 6.0
		var by: float = rect.end.y - border_width - 2.0 - s * 2.0
		for row in 2:
			for col in 6:
				if (row + col) % 2 == 0:
					var q := Rect2(bx + col * s, by + row * s, s, s)
					var qp := PackedVector2Array([q.position, Vector2(q.end.x, q.position.y), q.end, Vector2(q.position.x, q.end.y)])
					var cc := Color(0.95, 0.93, 0.87, 0.85)
					RenderingServer.canvas_item_add_polygon(to_canvas_item, qp, PackedColorArray([cc, cc, cc, cc]))
	var closed := out.duplicate()
	closed.append(out[0])
	var inner := _outline(rect, half + border_width + 1.0)
	inner.append(inner[0])
	RenderingServer.canvas_item_add_polyline(to_canvas_item, inner, PackedColorArray([Color(0.0, 0.0, 0.0, 0.7)]), 1.0, true)
	RenderingServer.canvas_item_add_polyline(to_canvas_item, closed, PackedColorArray([border]), border_width, true)
