class_name UIThemeFactory
extends RefCounted

## Fábrica de tema visual estilizado para Pack Shift Rivals (M5.5).
## Substitui painéis cinzas padrão da Godot por cards limpos, bordas arredondadas e hierarquia clara.


static func create_game_theme() -> Theme:
	return StreetRivalsTheme.create_theme()


static func make_rarity_card_style(rarity: String) -> StyleBox:
	var border: Color = ContentCatalog.get_rarity_color(rarity)
	var bg: Color = Color(0.09, 0.12, 0.18, 0.96)
	match rarity.to_lower():
		"incomum":
			bg = Color(0.08, 0.15, 0.14, 0.96)
		"raro":
			bg = Color(0.08, 0.13, 0.22, 0.96)
		"epico":
			bg = Color(0.18, 0.14, 0.08, 0.97)
		"lendario":
			bg = Color(0.19, 0.1, 0.22, 0.98)
	var border_w: int = 3 if rarity.to_lower() in ["epico", "lendario"] else 2
	return StreetRivalsTheme.box(14, 12, border, Color(bg.r * 0.6, bg.g * 0.55, bg.b * 0.6, 0.97), 14.0, true, rarity.to_lower() in ["epico", "lendario"], float(border_w))


static func make_accent_panel_style(accent: Color) -> StyleBox:
	return StreetRivalsTheme.box(12, 10, accent, StreetRivalsTheme.BLACK, 12.0)


static func add_stat_bar(parent: Control, label_text: String, value: float, bar_color: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = "%-11s %3.0f" % [label_text, value]
	lbl.custom_minimum_size = Vector2(128.0, 20.0)
	lbl.modulate = Color(0.86, 0.9, 0.96, 1.0)
	row.add_child(lbl)

	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = 100.0
	pb.value = clampf(value, 0.0, 100.0)
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(120.0, 14.0)
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill_sb := _make_stylebox(bar_color, bar_color.lightened(0.25), 0, 5, 0, 0)
	pb.add_theme_stylebox_override("fill", fill_sb)
	row.add_child(pb)


static func _make_stylebox(
	bg: Color,
	border: Color,
	border_width: int,
	radius: int,
	pad_x: int,
	pad_y: int
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb
