class_name UIThemeFactory
extends RefCounted

## Fábrica de tema visual Street Rivals para modais, cartas por raridade e barras de atributo.


static func create_game_theme() -> Theme:
	return StreetRivalsTheme.create_theme()


static func make_rarity_card_style(rarity: String) -> StyleBox:
	return StreetRivalsTheme.make_rarity_card_style(rarity, 14.0, 12.0)


static func make_accent_panel_style(accent: Color) -> StyleBox:
	var sb := StreetRivalsTheme.box(14.0, 10.0, accent, StreetRivalsTheme.BLACK, 12.0, true, false, 2.2)
	sb.accent = accent
	return sb


static func add_stat_bar(parent: Control, label_text: String, value: float, bar_color: Color) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_text.to_upper()
	lbl.custom_minimum_size = Vector2(96.0, 20.0)
	lbl.add_theme_font_override("font", StreetRivalsTheme.get_font())
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", StreetRivalsTheme.CREAM)
	row.add_child(lbl)

	var pb := ProgressBar.new()
	pb.min_value = 0.0
	pb.max_value = 100.0
	pb.value = clampf(value, 0.0, 100.0)
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(120.0, 16.0)
	pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pb.add_theme_stylebox_override("background", StreetRivalsTheme.make_bar_bg_style())
	var color_key: String = _pick_bar_color_key(bar_color)
	pb.add_theme_stylebox_override("fill", StreetRivalsTheme.make_bar_fill_style(color_key))
	row.add_child(pb)

	var val_lbl := Label.new()
	val_lbl.text = "%3.0f" % value
	val_lbl.custom_minimum_size = Vector2(36.0, 20.0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.add_theme_font_override("font", StreetRivalsTheme.get_display_font())
	val_lbl.add_theme_font_size_override("font_size", 16)
	val_lbl.add_theme_color_override("font_color", bar_color.lightened(0.18))
	row.add_child(val_lbl)


static func _pick_bar_color_key(col: Color) -> String:
	if col.b > 0.7 and col.r < 0.5:
		return "cyan"
	if col.g > 0.72 and col.r < 0.5:
		return "green"
	if col.r > 0.8 and col.g > 0.55:
		return "gold"
	return "red"
