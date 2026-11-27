class_name TacticalDivider
extends HBoxContainer
## Cabeçalho de seção moderno com glifo da Era + título legível (26px) + linha sutil em degradê.

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")


class GradientHairline extends Control:
	var line_color: Color = Color(1.0, 1.0, 1.0, 0.16)

	func _draw() -> void:
		var w: float = size.x
		var y: float = floor(size.y * 0.5)
		if w <= 4.0:
			return
		var steps: int = 14
		var seg: float = w / float(steps)
		for i: int in range(steps):
			var fade: float = 1.0 - (float(i) / float(steps))
			var c: Color = Color(line_color.r, line_color.g, line_color.b, line_color.a * fade * fade)
			draw_rect(Rect2(float(i) * seg, y, seg + 0.5, 1.5), c, true)


func setup(title_text: String = "", era: int = 1, accent_override: Color = Color(0, 0, 0, 0)) -> TacticalDivider:
	var pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	var col: Color = accent_override if accent_override.a > 0.01 else (pal["accent"] as Color)
	var glyph_str: String = str(pal.get("glyph", "◆"))
	var disp_f: Font = HollowayThemeScript.get_font_display(era)

	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 10)
	alignment = BoxContainer.ALIGNMENT_CENTER

	var glyph_lbl: Label = Label.new()
	glyph_lbl.text = glyph_str
	glyph_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph_lbl.add_theme_font_size_override("font_size", 22)
	glyph_lbl.add_theme_color_override("font_color", col)
	add_child(glyph_lbl)

	if not title_text.is_empty():
		var lbl: Label = Label.new()
		lbl.text = title_text.to_upper()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 25)
		lbl.add_theme_color_override("font_color", col)
		if disp_f != null:
			lbl.add_theme_font_override("font", disp_f)
		add_child(lbl)

	var line: GradientHairline = GradientHairline.new()
	line.line_color = Color(col.r, col.g, col.b, 0.30)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.custom_minimum_size = Vector2(24.0, 18.0)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)

	return self
