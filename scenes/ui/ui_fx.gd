class_name UIFx
extends RefCounted

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")

static var animations_enabled: bool = true
## Som usado pelos botões criados sem um gerenciador próprio.
static var default_audio: RefCounted = null
## Pedaços do nome do botão que indicam voltar ou fechar.
const BACK_WORDS: Array[String] = ["Back", "Close", "Cancel", "Recenter"]


static func set_animations_enabled(enabled: bool) -> void:
	animations_enabled = enabled


static func sound_for(btn: Button, sfx_key: String) -> String:
	if sfx_key != "click":
		return sfx_key
	for word: String in BACK_WORDS:
		if str(btn.name).contains(word):
			return "back"
	return "click"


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
		if DisplayServer.get_name() == "headless" or not animations_enabled:
			return
		btn.pivot_offset = btn.size * 0.5
		var tw: Tween = btn.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "scale", Vector2(0.98, 0.97), 0.06)
	)
	# Só no toque completo: arrastar a lista por cima do botão não faz som.
	btn.pressed.connect(func() -> void:
		var mgr: Variant = btn.get_meta("_uifx_audio") if btn.has_meta("_uifx_audio") else default_audio
		if mgr != null:
			(mgr as RefCounted).call("play_sfx", sound_for(btn, str(btn.get_meta("_uifx_sfx", "click"))))
	)
	btn.button_up.connect(func() -> void:
		if DisplayServer.get_name() == "headless" or not animations_enabled:
			btn.scale = Vector2.ONE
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


static func style_secondary(btn: Button, era: int = 1, tint: Color = Color(0, 0, 0, 0), text_col: Color = Color(0, 0, 0, 0), pad_h: int = 22, pad_v: int = 14, radius: int = 16) -> void:
	if btn == null:
		return
	var pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	var bar_c: Color = tint if tint.a > 0.01 else Color(0, 0, 0, 0)
	var txt_c: Color = text_col if text_col.a > 0.01 else (pal["text_primary"] as Color)
	btn.add_theme_stylebox_override("normal", HollowayThemeScript.make_secondary_button(era, bar_c, false, pad_h, pad_v, radius))
	btn.add_theme_stylebox_override("hover", HollowayThemeScript.make_secondary_button(era, bar_c.lightened(0.12) if bar_c.a > 0.01 else bar_c, true, pad_h, pad_v, radius))
	btn.add_theme_stylebox_override("pressed", HollowayThemeScript.make_secondary_button(era, bar_c, false, pad_h, pad_v, radius))
	btn.add_theme_stylebox_override("disabled", HollowayThemeScript.make_secondary_button(era, Color(0, 0, 0, 0), false, pad_h, pad_v, radius))
	btn.add_theme_color_override("font_color", txt_c)
	btn.add_theme_color_override("font_hover_color", pal["text_primary"] as Color)
	btn.add_theme_color_override("font_pressed_color", pal["accent"] as Color)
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
	if target == null or DisplayServer.get_name() == "headless" or not animations_enabled:
		if target != null:
			target.modulate.a = 1.0
		return
	target.modulate.a = 0.0
	var tw: Tween = target.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(target, "modulate:a", 1.0, 0.14)


static func configure_mobile_scroll(scroll: ScrollContainer, deadzone_px: int = 14) -> void:
	if scroll == null:
		return
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Oculta a barra lateral visualmente mantendo rolagem fluida por toque/arrasto direto na tela!
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.follow_focus = false
	scroll.scroll_deadzone = clampi(deadzone_px, 8, 28)


## Garante que PanelContainers, botões e rótulos dentro de ScrollContainer passem arrastos touch
## para cima (MOUSE_FILTER_PASS), eliminando travamento de rolagem vertical no celular!
static func enable_touch_scroll_passthrough(root_ctrl: Control, preserve_stop: Array = []) -> void:
	if root_ctrl == null:
		return
	var queue: Array[Node] = [root_ctrl]
	while not queue.is_empty():
		var nd: Node = queue.pop_front()
		if nd is Control:
			var ctrl: Control = nd as Control
			var keep_stop: bool = (
				ctrl is ScrollContainer
				or ctrl is Slider
				or ctrl is ScrollBar
				or ctrl is LineEdit
				or ctrl is TextEdit
				or preserve_stop.has(ctrl)
			)
			if not keep_stop and ctrl.mouse_filter == Control.MOUSE_FILTER_STOP:
				ctrl.mouse_filter = Control.MOUSE_FILTER_PASS
		for ch: Node in nd.get_children():
			queue.append(ch)
