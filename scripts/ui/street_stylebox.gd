class_name StreetStyleBox
extends StyleBox

## Caixa vetorial "Street Rivals" com cantos chanfrados, moldura metálica dupla,
## acento vermelho em diagonal e brilho superior sutil. Usada como complemento ou fallback
## quando um painel exige cor dinâmica em tempo real.

var fill: Color = Color(0.055, 0.058, 0.075, 0.97)
var fill_top: Color = Color(0.13, 0.14, 0.18, 0.97)
var border: Color = Color(0.84, 0.87, 0.92, 1.0)
var accent: Color = Color(0.86, 0.12, 0.14, 1.0)
var border_width: float = 2.2
var cut: float = 12.0
var cut_tl: bool = true
var cut_br: bool = true
var cut_tr: bool = false
var cut_bl: bool = false
var ink: bool = true
var checker: bool = false
var glow: Color = Color(0.0, 0.0, 0.0, 0.0)


func _outline(rect: Rect2, inset: float = 0.0) -> PackedVector2Array:
	var r: Rect2 = rect.grow(-inset)
	var c: float = maxf(0.0, minf(cut - inset * 0.4, minf(r.size.x, r.size.y) * 0.42))
	var pts := PackedVector2Array()
	var p: Vector2 = r.position
	var e: Vector2 = r.end
	pts.append(Vector2(p.x + (c if cut_tl else 0.0), p.y))
	pts.append(Vector2(e.x - (c if cut_tr else 0.0), p.y))
	if cut_tr and c > 0.0:
		pts.append(Vector2(e.x, p.y + c))
	pts.append(Vector2(e.x, e.y - (c if cut_br else 0.0)))
	if cut_br and c > 0.0:
		pts.append(Vector2(e.x - c, e.y))
	pts.append(Vector2(p.x + (c if cut_bl else 0.0), e.y))
	if cut_bl and c > 0.0:
		pts.append(Vector2(p.x, e.y - c))
	pts.append(Vector2(p.x, p.y + (c if cut_tl else 0.0)))
	return pts


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if rect.size.x < 4.0 or rect.size.y < 4.0:
		return

	# Contorno externo preto nítido
	var outer_dark := _outline(rect, 0.0)
	var dark_cols := PackedColorArray()
	for _i: int in range(outer_dark.size()):
		dark_cols.append(Color(0.03, 0.035, 0.045, 0.98))
	RenderingServer.canvas_item_add_polygon(to_canvas_item, outer_dark, dark_cols)

	if glow.a > 0.0:
		var g := _outline(rect.grow(2.5), 0.0)
		var gc := PackedColorArray()
		for _i: int in range(g.size()):
			gc.append(glow)
		RenderingServer.canvas_item_add_polygon(to_canvas_item, g, gc)

	var half: float = maxf(border_width * 0.5, 1.0) + 1.0
	var out := _outline(rect, half)
	var colors := PackedColorArray()
	for i: int in range(out.size()):
		var t: float = clampf((out[i].y - rect.position.y) / maxf(rect.size.y, 1.0), 0.0, 1.0)
		colors.append(fill_top.lerp(fill, clampf(t * 1.45, 0.0, 1.0)))
	RenderingServer.canvas_item_add_polygon(to_canvas_item, out, colors)

	# Acento diagonal vermelho/cor no canto inferior direito (sem cobrir texto)
	if ink and rect.size.x > 52.0 and rect.size.y > 22.0:
		var ic := Color(accent.r, accent.g, accent.b, 0.82)
		var xr: float = rect.end.x - half - 2.0
		var yb: float = rect.end.y - half - 2.0
		var aw: float = minf(rect.size.x * 0.24, 52.0)
		var ah: float = minf(rect.size.y * 0.16, 6.0)
		var c_br: float = cut if cut_br else 0.0
		var slash := PackedVector2Array([
			Vector2(xr - aw, yb),
			Vector2(xr - c_br * 0.65, yb),
			Vector2(xr, yb - c_br * 0.65),
			Vector2(xr, yb - c_br * 0.65 - ah),
			Vector2(xr - c_br * 0.65 - ah * 0.6, yb - ah),
			Vector2(xr - aw + ah * 1.2, yb - ah),
		])
		var sc := PackedColorArray()
		for _i: int in range(slash.size()):
			sc.append(ic)
		RenderingServer.canvas_item_add_polygon(to_canvas_item, slash, sc)

	var closed := out.duplicate()
	closed.append(out[0])
	var inner := _outline(rect, half + border_width)
	inner.append(inner[0])
	RenderingServer.canvas_item_add_polyline(to_canvas_item, inner, PackedColorArray([Color(0.02, 0.02, 0.03, 0.8)]), 1.0, true)
	RenderingServer.canvas_item_add_polyline(to_canvas_item, closed, PackedColorArray([border]), border_width, true)
