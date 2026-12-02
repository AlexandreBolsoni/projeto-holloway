class_name SettingsModal
extends Control
## Configurações do Sistema — Modal Elevado Tela Cheia com Safe Area Bilateral e Escala 1080w.

signal settings_changed()
signal advisor_tips_reset_requested()
signal save_deleted()
signal about_licenses_requested()
signal modal_closed()

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const IconRegistryScript = preload("res://scenes/theme/icon_registry.gd")
const SaveManagerScript = preload("res://core/save_manager.gd")
const PerformanceManagerScript = preload("res://core/performance_manager.gd")
const TacticalDividerScript = preload("res://scenes/ui/components/tactical_divider.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

var _backdrop: ColorRect
var _margin: MarginContainer
var _card: PanelContainer
var _content_box: VBoxContainer
var _status_lbl: Label
var _confirm_delete_box: PanelContainer
var _delete_btn: Button

var _settings: RefCounted
var _audio_mgr: RefCounted
var _settings_path: String = "user://settings.json"
var _save_path: String = SaveManagerScript.DEFAULT_SAVE_PATH


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_backdrop = ColorRect.new()
	_backdrop.color = Color(0.02, 0.03, 0.05, 0.86)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)

	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_margin.add_theme_constant_override("margin_left", 24)
	_margin.add_theme_constant_override("margin_right", 24)
	_margin.add_theme_constant_override("margin_top", 40)
	_margin.add_theme_constant_override("margin_bottom", 36)
	add_child(_margin)

	_card = PanelContainer.new()
	_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(1, 22, 26, 26, 0.96))
	_margin.add_child(_card)

	var outer_vbox: VBoxContainer = VBoxContainer.new()
	outer_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer_vbox.add_theme_constant_override("separation", 16)
	_card.add_child(outer_vbox)

	var disp_f: Font = HollowayThemeScript.get_font_display(1)

	var title_lbl: Label = Label.new()
	title_lbl.text = "CONFIGURAÇÕES DO SISTEMA"
	title_lbl.add_theme_font_size_override("font_size", 42)
	title_lbl.add_theme_color_override("font_color", HollowayThemeScript.ACCENT_PRIMARY)
	if disp_f != null:
		title_lbl.add_theme_font_override("font", disp_f)
	outer_vbox.add_child(title_lbl)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UIFxScript.configure_mobile_scroll(scroll, 14)
	outer_vbox.add_child(scroll)

	_content_box = VBoxContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_constant_override("separation", 18)
	scroll.add_child(_content_box)

	_status_lbl = Label.new()
	_status_lbl.visible = false
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_font_size_override("font_size", 26)
	_status_lbl.add_theme_color_override("font_color", HollowayThemeScript.STATUS_OK)
	outer_vbox.add_child(_status_lbl)

	var close_btn: Button = Button.new()
	close_btn.name = "CloseSettingsButton"
	close_btn.text = "CONCLUIR E SALVAR"
	close_btn.custom_minimum_size = Vector2(0, 128)
	close_btn.add_theme_font_size_override("font_size", 30)
	if disp_f != null:
		close_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_primary(close_btn, 1, Color(0, 0, 0, 0), true, 24, 18, 16)
	IconRegistryScript.apply_button_icon(close_btn, "check", Color("#0D1014"))
	close_btn.pressed.connect(close_modal)
	UIFxScript.bind_button(close_btn, null, "click", false)
	outer_vbox.add_child(close_btn)


func open_modal(
	settings: RefCounted,
	audio_mgr: RefCounted = null,
	settings_path: String = "user://settings.json",
	save_path: String = SaveManagerScript.DEFAULT_SAVE_PATH
) -> void:
	_settings = settings
	_audio_mgr = audio_mgr
	_settings_path = settings_path
	_save_path = save_path
	_status_lbl.visible = false

	var vp_h: float = HollowayThemeScript.get_viewport_height_for(self)
	var top_in: int = int(roundf(HollowayThemeScript.get_safe_area_top_inset(vp_h)))
	var bot_in: int = int(roundf(HollowayThemeScript.get_safe_area_bottom_inset(vp_h)))
	_margin.add_theme_constant_override("margin_top", 36 + top_in)
	_margin.add_theme_constant_override("margin_bottom", 32 + bot_in)

	_rebuild_controls()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	visible = true


func close_modal() -> void:
	if _settings != null:
		_settings.call("save_settings", _settings_path)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	modal_closed.emit()


func _rebuild_controls() -> void:
	for child: Node in _content_box.get_children():
		_content_box.remove_child(child)
		child.queue_free()
	if _settings == null:
		return

	var era: int = int(_audio_mgr.get("current_era")) if _audio_mgr != null and int(_audio_mgr.get("current_era")) > 0 else 1
	var pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	var accent: Color = pal["accent"] as Color
	var sec_acc: Color = pal["accent_secondary"] as Color
	var disp_f: Font = HollowayThemeScript.get_font_display(era)
	var mono_f: Font = HollowayThemeScript.get_font_mono()
	_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(era, 22, 26, 26, 0.90))
	HollowayThemeScript.apply_liquid_glass(_card, era, "modal")

	_content_box.add_child(TacticalDividerScript.new().setup("MODO DE PERFORMANCE & OTIMIZAÇÃO MOBILE", era, accent))

	var gfx_housing: PanelContainer = PanelContainer.new()
	var sw_sb: StyleBoxFlat = StyleBoxFlat.new()
	sw_sb.bg_color = pal["base"] as Color
	sw_sb.set_border_width_all(0)
	sw_sb.set_corner_radius_all(16)
	sw_sb.content_margin_left = 6
	sw_sb.content_margin_right = 6
	sw_sb.content_margin_top = 6
	sw_sb.content_margin_bottom = 6
	gfx_housing.add_theme_stylebox_override("panel", sw_sb)
	_content_box.add_child(gfx_housing)

	var gfx_vbox: VBoxContainer = VBoxContainer.new()
	gfx_vbox.add_theme_constant_override("separation", 8)
	gfx_housing.add_child(gfx_vbox)

	var gfx_row1: HBoxContainer = HBoxContainer.new()
	gfx_row1.add_theme_constant_override("separation", 6)
	gfx_vbox.add_child(gfx_row1)

	var gfx_row2: HBoxContainer = HBoxContainer.new()
	gfx_row2.add_theme_constant_override("separation", 6)
	gfx_vbox.add_child(gfx_row2)

	var presets_top: Array = [
		{"id": "auto", "label": "AUTO\n(RECOMEND.)"},
		{"id": "ultra_light", "label": "ULTRA-LEVE\n2 GB · ZERO-COPY"},
		{"id": "eco", "label": "ECONÔMICO\n3–4 GB · 60 FPS"}
	]
	var presets_bot: Array = [
		{"id": "balanced", "label": "EQUILIBRADO\n1.0× · KAWASE"},
		{"id": "high", "label": "ALTA\n1.25× + MSAA 2×"},
		{"id": "ultra", "label": "ULTRA\n1.50× + 120 Hz"}
	]
	var cur_gfx: String = str(_settings.get("graphics_quality"))
	for row_pair: Array in [[presets_top, gfx_row1], [presets_bot, gfx_row2]]:
		var plist: Array = row_pair[0] as Array
		var target_row: HBoxContainer = row_pair[1] as HBoxContainer
		for p_var: Variant in plist:
			var p: Dictionary = p_var as Dictionary
			var pid: String = str(p["id"])
			var pbtn: Button = Button.new()
			pbtn.name = "PerfPreset_%s" % pid
			pbtn.text = str(p["label"])
			pbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pbtn.custom_minimum_size = Vector2(0, 112)
			pbtn.add_theme_font_size_override("font_size", 25)
			if disp_f != null:
				pbtn.add_theme_font_override("font", disp_f)
			if pid == cur_gfx:
				UIFxScript.style_primary(pbtn, era, accent, true, 12, 10, 14)
			else:
				UIFxScript.style_tertiary(pbtn, pal["text_secondary"] as Color, 10, 10, 14)
			pbtn.pressed.connect(func() -> void:
				_settings.set("graphics_quality", pid)
				_settings.call("save_settings", _settings_path)
				settings_changed.emit()
				_rebuild_controls()
			)
			UIFxScript.bind_button(pbtn, _audio_mgr, "click")
			target_row.add_child(pbtn)

	var eff_specs: Dictionary = _settings.call("get_graphics_specs") as Dictionary
	var hw_info: Dictionary = PerformanceManagerScript.get_hardware_summary()
	var perf_note: Label = Label.new()
	perf_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	perf_note.text = "Perfil ativo: %s · Hardware detectado: RAM %s · %d núcleos (%s) · Orçamento seguro: <= %d MB · Governador anti-travamento (< 45 FPS) e segurança offline (atômico + .bak + SHA-256 + 0 rede)." % [
		str(eff_specs.get("label", "Equilibrado")),
		str(hw_info.get("ram_gb_label", "N/D")),
		int(hw_info.get("cpu_cores", 0)),
		str(hw_info.get("gpu_name", "GPU")),
		int(eff_specs.get("ram_budget_mb", 230))
	]
	perf_note.add_theme_font_size_override("font_size", 25)
	perf_note.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	_content_box.add_child(perf_note)

	_content_box.add_child(TacticalDividerScript.new().setup("ÁUDIO E CANAIS INDEPENDENTES", era, accent))

	var is_muted: bool = bool(_settings.get("master_muted"))
	var mute_btn: Button = Button.new()
	mute_btn.name = "MasterMuteToggleButton"
	mute_btn.text = "ÁUDIO GERAL: SILENCIADO (ATIVAR)" if is_muted else "ÁUDIO GERAL: ATIVO (SILENCIAR)"
	mute_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	mute_btn.custom_minimum_size = Vector2(0, 120)
	mute_btn.add_theme_font_size_override("font_size", 27)
	if disp_f != null:
		mute_btn.add_theme_font_override("font", disp_f)
	var mute_col: Color = (pal["warn"] if is_muted else pal["ok"]) as Color
	UIFxScript.style_secondary(mute_btn, era, mute_col)
	IconRegistryScript.apply_button_icon(mute_btn, "sound_off" if is_muted else "sound_on", mute_col)
	mute_btn.pressed.connect(func() -> void:
		_settings.set("master_muted", not bool(_settings.get("master_muted")))
		_apply_audio_and_save()
		_rebuild_controls()
	)
	UIFxScript.bind_button(mute_btn, _audio_mgr, "click")
	_content_box.add_child(mute_btn)

	_add_volume_slider(_content_box, "Música Ambiental das Eras", "music_volume", float(_settings.get("music_volume")), pal, mono_f)
	_add_volume_slider(_content_box, "Efeitos Táteis (SFX)", "sfx_volume", float(_settings.get("sfx_volume")), pal, mono_f)
	_add_volume_slider(_content_box, "Vozes do Conselheiro", "voice_volume", float(_settings.get("voice_volume")), pal, mono_f)

	_content_box.add_child(TacticalDividerScript.new().setup("CONSELHEIRO & DADOS LOCAIS", era, accent))

	var adv_on: bool = bool(_settings.get("advisor_enabled"))
	var adv_toggle: Button = Button.new()
	adv_toggle.name = "AdvisorToggleButton"
	adv_toggle.text = "CONSELHEIRO DE ESTADO-MAIOR: ATIVADO" if adv_on else "CONSELHEIRO DE ESTADO-MAIOR: DESATIVADO"
	adv_toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	adv_toggle.custom_minimum_size = Vector2(0, 120)
	adv_toggle.add_theme_font_size_override("font_size", 26)
	if disp_f != null:
		adv_toggle.add_theme_font_override("font", disp_f)
	UIFxScript.style_secondary(adv_toggle, era, sec_acc if adv_on else HollowayThemeScript.BORDER_DIM)
	adv_toggle.pressed.connect(func() -> void:
		_settings.set("advisor_enabled", not bool(_settings.get("advisor_enabled")))
		_settings.call("save_settings", _settings_path)
		settings_changed.emit()
		_rebuild_controls()
	)
	UIFxScript.bind_button(adv_toggle, _audio_mgr, "click")
	_content_box.add_child(adv_toggle)

	var reset_tips_btn: Button = Button.new()
	reset_tips_btn.name = "ResetAdvisorTipsButton"
	reset_tips_btn.text = "REVER DESPACHOS DO CONSELHEIRO"
	reset_tips_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	reset_tips_btn.custom_minimum_size = Vector2(0, 120)
	reset_tips_btn.add_theme_font_size_override("font_size", 26)
	if disp_f != null:
		reset_tips_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_secondary(reset_tips_btn, era, accent)
	IconRegistryScript.apply_button_icon(reset_tips_btn, "refresh", accent)
	reset_tips_btn.pressed.connect(func() -> void:
		_settings.call("reset_advisor_tips", _settings_path)
		_show_status("Despachos do Conselheiro restaurados para a próxima visita.")
		advisor_tips_reset_requested.emit()
		_rebuild_controls()
	)
	UIFxScript.bind_button(reset_tips_btn, _audio_mgr, "click")
	_content_box.add_child(reset_tips_btn)

	var has_save: bool = SaveManagerScript.has_save(_save_path)
	_delete_btn = Button.new()
	_delete_btn.name = "DeleteSaveButton"
	_delete_btn.text = "EXCLUIR CAMPANHA SALVA (AUTOSAVE)" if has_save else "NENHUMA CAMPANHA SALVA PARA EXCLUIR"
	_delete_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_delete_btn.disabled = not has_save
	_delete_btn.custom_minimum_size = Vector2(0, 120)
	_delete_btn.add_theme_font_size_override("font_size", 26)
	if disp_f != null:
		_delete_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_secondary(_delete_btn, era, pal["danger"] as Color, pal["danger"] as Color)
	IconRegistryScript.apply_button_icon(_delete_btn, "trash", pal["danger"] as Color)
	_delete_btn.pressed.connect(func() -> void:
		_confirm_delete_box.visible = true
	)
	UIFxScript.bind_button(_delete_btn, _audio_mgr, "click")
	_content_box.add_child(_delete_btn)

	_content_box.add_child(TacticalDividerScript.new().setup("INFORMAÇÕES LEGAIS & PRIVACIDADE", era, sec_acc))

	var about_btn: Button = Button.new()
	about_btn.name = "OpenAboutLicensesButton"
	about_btn.text = "SOBRE, LICENÇAS & PRIVACIDADE"
	about_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	about_btn.custom_minimum_size = Vector2(0, 112)
	about_btn.add_theme_font_size_override("font_size", 26)
	if disp_f != null:
		about_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_secondary(about_btn, era, sec_acc, pal["text_primary"] as Color)
	IconRegistryScript.apply_button_icon(about_btn, "document", sec_acc)
	about_btn.pressed.connect(func() -> void:
		about_licenses_requested.emit()
	)
	UIFxScript.bind_button(about_btn, _audio_mgr, "click")
	_content_box.add_child(about_btn)

	UIFxScript.enable_touch_scroll_passthrough(_content_box)

	_confirm_delete_box = PanelContainer.new()
	_confirm_delete_box.name = "ConfirmDeleteBox"
	_confirm_delete_box.visible = false
	_confirm_delete_box.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, true, 20, pal["danger"] as Color, 16))
	_content_box.add_child(_confirm_delete_box)

	var cd_vbox: VBoxContainer = VBoxContainer.new()
	cd_vbox.add_theme_constant_override("separation", 14)
	_confirm_delete_box.add_child(cd_vbox)

	cd_vbox.add_child(IconRegistryScript.make_icon_label_row(
		"warning",
		"Confirmar exclusão definitiva? Sua carreira salva será apagada do dispositivo.",
		pal["danger"] as Color,
		pal["danger"] as Color,
		26,
		24
	))

	var cd_row: HBoxContainer = HBoxContainer.new()
	cd_row.add_theme_constant_override("separation", 12)
	cd_vbox.add_child(cd_row)

	var cancel_del: Button = Button.new()
	cancel_del.text = "CANCELAR"
	cancel_del.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_del.custom_minimum_size = Vector2(0, 120)
	cancel_del.add_theme_font_size_override("font_size", 26)
	UIFxScript.style_secondary(cancel_del, era, HollowayThemeScript.BORDER_TECH)
	cancel_del.pressed.connect(func() -> void: _confirm_delete_box.visible = false)
	UIFxScript.bind_button(cancel_del, _audio_mgr, "click")
	cd_row.add_child(cancel_del)

	var confirm_del: Button = Button.new()
	confirm_del.name = "ConfirmDeleteSaveButton"
	confirm_del.text = "CONFIRMAR EXCLUSÃO"
	confirm_del.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm_del.custom_minimum_size = Vector2(0, 120)
	confirm_del.add_theme_font_size_override("font_size", 26)
	UIFxScript.style_primary(confirm_del, era, pal["danger"] as Color, false)
	confirm_del.pressed.connect(func() -> void:
		SaveManagerScript.delete_save(_save_path)
		if _settings != null:
			_settings.call("reset_for_new_career", _settings_path)
		_confirm_delete_box.visible = false
		_show_status("Campanha salva excluída e dicas do Conselheiro reativadas.")
		save_deleted.emit()
		_rebuild_controls()
	)
	UIFxScript.bind_button(confirm_del, _audio_mgr, "crisis_alert")
	cd_row.add_child(confirm_del)


func _add_volume_slider(parent: VBoxContainer, label_text: String, prop_key: String, initial_val: float, pal: Dictionary, mono_f: Font) -> void:
	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	parent.add_child(vb)

	var top: HBoxContainer = HBoxContainer.new()
	vb.add_child(top)

	var lbl: Label = Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 27)
	lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
	top.add_child(lbl)

	var pct_lbl: Label = Label.new()
	pct_lbl.text = "%d%%" % roundi(initial_val * 100.0)
	pct_lbl.add_theme_font_size_override("font_size", 28)
	pct_lbl.add_theme_color_override("font_color", pal["accent"] as Color)
	if mono_f != null:
		pct_lbl.add_theme_font_override("font", mono_f)
	top.add_child(pct_lbl)

	var slider: HSlider = HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = initial_val
	slider.custom_minimum_size = Vector2(0, 64)
	slider.value_changed.connect(func(new_val: float) -> void:
		pct_lbl.text = "%d%%" % roundi(new_val * 100.0)
		_settings.set(prop_key, new_val)
		_apply_audio_and_save()
	)
	vb.add_child(slider)


func _apply_audio_and_save() -> void:
	if _audio_mgr != null and _settings != null:
		_audio_mgr.call("apply_settings", _settings)
	if _settings != null:
		_settings.call("save_settings", _settings_path)
	settings_changed.emit()


func _show_status(msg: String) -> void:
	_status_lbl.text = msg
	_status_lbl.visible = true
