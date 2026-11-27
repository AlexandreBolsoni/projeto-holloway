class_name UIFx
extends RefCounted

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")


static func bind_button(btn: Button, audio_mgr: RefCounted = null, sfx_key: String = "click", allow_scroll_pass: bool = true) -> void:
	if btn == null:
		return
	if allow_scroll_pass:
		btn.mouse_filter = Control.MOUSE_FILTER_PASS
	btn.set_meta("_uifx_audio", audio_mgr)
	btn.set_meta("_uifx_sfx", sfx_key)
	if btn.has_meta("_uifx_bound"):
		return
	btn.set_meta("_uifx_bound", true)

	btn.button_down.connect(func() -> void:
		if DisplayServer.get_name() == "headless":
			return
		btn.pivot_offset = btn.size * 0.5
		var tw: Tween = btn.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "scale", Vector2(0.98, 0.97), 0.06)
	)
	btn.button_up.connect(func() -> void:
		var mgr: Variant = btn.get_meta("_uifx_audio", null)
		var key: String = str(btn.get_meta("_uifx_sfx", "click"))
		if mgr != null:
			(mgr as RefCounted).call("play_sfx", key)
		if DisplayServer.get_name() == "headless":
			return
		btn.pivot_offset = btn.size * 0.5
		var tw: Tween = btn.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "scale", Vector2.ONE, 0.10)
	)


static func style_primary(btn: Button, era: int = 1, fill_override: Color = Color(0, 0, 0, 0), dark_text: bool = true, pad_h: int = 24, pad_v: int = 16, radius: int = 16) -> void:
	if btn == null:
		return
	var pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	var base_fill: Color = fill_override if fill_override.a > 0.01 else (pal["accent"] as Color)
	btn.add_theme_stylebox_override("normal", HollowayThemeScript.make_primary_button(era, base_fill, false, pad_h, pad_v, radius))
	btn.add_theme_stylebox_override("hover", HollowayThemeScript.make_primary_button(era, base_fill.lightened(0.08), false, pad_h, pad_v, radius))
	btn.add_theme_stylebox_override("pressed", HollowayThemeScript.make_primary_button(era, base_fill, true, pad_h, pad_v, radius))
	btn.add_theme_stylebox_override("disabled", HollowayThemeScript.make_secondary_button(era, HollowayThemeScript.BORDER_DIM, false, pad_h, pad_v, radius))
	var txt_col: Color = (pal["base"] as Color) if dark_text else (pal["text_primary"] as Color)
	btn.add_theme_color_override("font_color", txt_col)
	btn.add_theme_color_override("font_hover_color", txt_col)
	btn.add_theme_color_override("font_pressed_color", txt_col)
	btn.add_theme_color_override("font_disabled_color", HollowayThemeScript.TEXT_DISABLED)


static func style_secondary(btn: Button, era: int = 1, tint: Color = Color(0, 0, 0, 0), text_col: Color = Color(0, 0, 0, 0), pad_h: int = 20, pad_v: int = 14, radius: int = 14) -> void:
	if btn == null:
		return
	var pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	var bar_c: Color = tint if tint.a > 0.01 else (pal["accent"] as Color)
	var txt_c: Color = text_col if text_col.a > 0.01 else (pal["text_primary"] as Color)
	btn.add_theme_stylebox_override("normal", HollowayThemeScript.make_secondary_button(era, bar_c, false, pad_h, pad_v, radius))
	btn.add_theme_stylebox_override("hover", HollowayThemeScript.make_secondary_button(era, bar_c.lightened(0.12), true, pad_h, pad_v, radius))
	btn.add_theme_stylebox_override("pressed", HollowayThemeScript.make_secondary_button(era, bar_c, false, pad_h, pad_v, radius))
	btn.add_theme_stylebox_override("disabled", HollowayThemeScript.make_secondary_button(era, HollowayThemeScript.BORDER_DIM, false, pad_h, pad_v, radius))
	btn.add_theme_color_override("font_color", txt_c)
	btn.add_theme_color_override("font_hover_color", pal["text_primary"] as Color)
	btn.add_theme_color_override("font_pressed_color", bar_c)
	btn.add_theme_color_override("font_disabled_color", HollowayThemeScript.TEXT_DISABLED)


static func style_tertiary(btn: Button, text_col: Color = Color(0, 0, 0, 0), pad_h: int = 14, pad_v: int = 10, radius: int = 14) -> void:
	if btn == null:
		return
	var txt_c: Color = text_col if text_col.a > 0.01 else HollowayThemeScript.TEXT_SECONDARY
	btn.add_theme_stylebox_override("normal", HollowayThemeScript.make_tertiary_button(false, pad_h, pad_v, radius))
	btn.add_theme_stylebox_override("hover", HollowayThemeScript.make_tertiary_button(true, pad_h, pad_v, radius))
	btn.add_theme_stylebox_override("pressed", HollowayThemeScript.make_tertiary_button(true, pad_h, pad_v, radius))
	btn.add_theme_stylebox_override("disabled", HollowayThemeScript.make_tertiary_button(false, pad_h, pad_v, radius))
	btn.add_theme_color_override("font_color", txt_c)
	btn.add_theme_color_override("font_hover_color", HollowayThemeScript.TEXT_PRIMARY)
	btn.add_theme_color_override("font_pressed_color", txt_c.lightened(0.15))
	btn.add_theme_color_override("font_disabled_color", HollowayThemeScript.TEXT_DISABLED)


static func animate_tab_enter(target: CanvasItem) -> void:
	if target == null or DisplayServer.get_name() == "headless":
		return
	target.modulate.a = 0.0
	var tw: Tween = target.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(target, "modulate:a", 1.0, 0.14)
