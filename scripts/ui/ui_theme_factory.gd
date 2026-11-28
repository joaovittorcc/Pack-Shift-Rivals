class_name UIThemeFactory
extends RefCounted

## Fábrica de tema visual estilizado para Pack Shift Rivals (M5.5).
## Substitui painéis cinzas padrão da Godot por cards limpos, bordas arredondadas e hierarquia clara.


static func create_game_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 15

	# Painel principal (azul-ardósia escuro translúcido com borda sutil)
	var panel_sb := _make_stylebox(
		Color(0.08, 0.11, 0.17, 0.92),
		Color(0.24, 0.36, 0.52, 0.85),
		2,
		10,
		12,
		10
	)
	theme.set_stylebox("panel", "PanelContainer", panel_sb)

	# Botão normal / hover / pressed / disabled
	var btn_normal := _make_stylebox(
		Color(0.14, 0.2, 0.3, 0.96),
		Color(0.32, 0.5, 0.72, 0.9),
		2,
		8,
		14,
		8
	)
	var btn_hover := _make_stylebox(
		Color(0.2, 0.31, 0.46, 0.98),
		Color(0.42, 0.82, 1.0, 1.0),
		2,
		8,
		14,
		8
	)
	var btn_pressed := _make_stylebox(
		Color(0.1, 0.16, 0.26, 1.0),
		Color(0.25, 0.92, 0.78, 1.0),
		2,
		8,
		14,
		8
	)
	var btn_disabled := _make_stylebox(
		Color(0.11, 0.13, 0.17, 0.72),
		Color(0.22, 0.25, 0.3, 0.55),
		1,
		8,
		14,
		8
	)
	theme.set_stylebox("normal", "Button", btn_normal)
	theme.set_stylebox("hover", "Button", btn_hover)
	theme.set_stylebox("pressed", "Button", btn_pressed)
	theme.set_stylebox("focus", "Button", btn_hover)
	theme.set_stylebox("disabled", "Button", btn_disabled)

	theme.set_color("font_color", "Button", Color(0.95, 0.97, 1.0, 1.0))
	theme.set_color("font_hover_color", "Button", Color(1.0, 1.0, 1.0, 1.0))
	theme.set_color("font_disabled_color", "Button", Color(0.55, 0.59, 0.65, 0.85))
	theme.set_color("font_color", "Label", Color(0.94, 0.96, 0.99, 1.0))

	# ProgressBar estilizada
	var pb_bg := _make_stylebox(Color(0.06, 0.08, 0.12, 0.95), Color(0.24, 0.32, 0.44, 0.9), 1, 6, 2, 2)
	var pb_fill := _make_stylebox(Color(0.25, 0.82, 1.0, 1.0), Color(0.55, 0.95, 1.0, 1.0), 1, 6, 2, 2)
	theme.set_stylebox("background", "ProgressBar", pb_bg)
	theme.set_stylebox("fill", "ProgressBar", pb_fill)

	return theme


static func make_rarity_card_style(rarity: String) -> StyleBoxFlat:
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
	return _make_stylebox(bg, border, border_w, 12, 14, 12)


static func make_accent_panel_style(accent: Color) -> StyleBoxFlat:
	return _make_stylebox(Color(0.07, 0.1, 0.16, 0.94), accent, 2, 10, 12, 10)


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
