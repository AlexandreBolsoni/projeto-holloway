class_name SettingsModal
extends Control
## Configurações do Sistema — Modal Elevado Tela Cheia com Safe Area Bilateral e Escala 1080w.

signal settings_changed()
signal advisor_tips_reset_requested()
signal save_deleted()
signal about_licenses_requested()
signal save_and_exit_to_menu_requested()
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
var _confirm_delete_overlay: ColorRect
var _confirm_delete_box: PanelContainer
var _confirm_delete_title: Label
var _confirm_delete_body: Label
var _cancel_delete_btn: Button
var _confirm_delete_btn: Button
var _delete_btn: Button
var _save_exit_btn: Button
var _close_btn: Button

var _settings: RefCounted
var _audio_mgr: RefCounted
var _settings_path: String = "user://settings.json"
var _save_path: String = SaveManagerScript.DEFAULT_SAVE_PATH
var _in_active_campaign: bool = false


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

	_save_exit_btn = Button.new()
	_save_exit_btn.name = "SaveAndExitToMenuButton"
	_save_exit_btn.text = "SALVAR E SAIR PARA O MENU"
	_save_exit_btn.visible = false
	_save_exit_btn.custom_minimum_size = Vector2(0, 108)
	_save_exit_btn.add_theme_font_size_override("font_size", 28)
	if disp_f != null:
		_save_exit_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_secondary(_save_exit_btn, 1, HollowayThemeScript.STATUS_OK, HollowayThemeScript.TEXT_PRIMARY, 22, 14, 16)
	IconRegistryScript.apply_button_icon(_save_exit_btn, "arrow_left", HollowayThemeScript.STATUS_OK)
	_save_exit_btn.pressed.connect(_on_save_and_exit_pressed)
	UIFxScript.bind_button(_save_exit_btn, null, "click", false)
	outer_vbox.add_child(_save_exit_btn)

	_close_btn = Button.new()
	_close_btn.name = "CloseSettingsButton"
	_close_btn.text = "CONCLUIR E SALVAR"
	_close_btn.custom_minimum_size = Vector2(0, 118)
	_close_btn.add_theme_font_size_override("font_size", 30)
	if disp_f != null:
		_close_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_primary(_close_btn, 1, Color(0, 0, 0, 0), true, 24, 18, 16)
	IconRegistryScript.apply_button_icon(_close_btn, "check", Color("#0D1014"))
	_close_btn.pressed.connect(close_modal)
	UIFxScript.bind_button(_close_btn, null, "click", false)
	outer_vbox.add_child(_close_btn)

	# Pop-up Modal Centralizado de Confirmação de Exclusão de Save (sobrepõe toda a tela sem exigir rolagem!)
	_confirm_delete_overlay = ColorRect.new()
	_confirm_delete_overlay.name = "ConfirmDeletePopupOverlay"
	_confirm_delete_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm_delete_overlay.color = Color(0.01, 0.02, 0.04, 0.88)
	_confirm_delete_overlay.visible = false
	_confirm_delete_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_confirm_delete_overlay)

	var popup_margin: MarginContainer = MarginContainer.new()
	popup_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	popup_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup_margin.add_theme_constant_override("margin_left", 40)
	popup_margin.add_theme_constant_override("margin_right", 40)
	popup_margin.add_theme_constant_override("margin_top", 80)
	popup_margin.add_theme_constant_override("margin_bottom", 80)
	_confirm_delete_overlay.add_child(popup_margin)

	var popup_center_vbox: VBoxContainer = VBoxContainer.new()
	popup_center_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	popup_center_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	popup_center_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	popup_center_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup_margin.add_child(popup_center_vbox)

	_confirm_delete_box = PanelContainer.new()
	_confirm_delete_box.name = "ConfirmDeleteBox"
	_confirm_delete_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_delete_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_confirm_delete_box.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(1, 22, 28, 28, 0.98, HollowayThemeScript.STATUS_DANGER))
	popup_center_vbox.add_child(_confirm_delete_box)

	var cd_vbox: VBoxContainer = VBoxContainer.new()
	cd_vbox.add_theme_constant_override("separation", 18)
	_confirm_delete_box.add_child(cd_vbox)

	var cd_hdr: HBoxContainer = HBoxContainer.new()
	cd_hdr.add_theme_constant_override("separation", 12)
	cd_vbox.add_child(cd_hdr)
	cd_hdr.add_child(IconRegistryScript.make_icon_rect("warning", 36, HollowayThemeScript.STATUS_DANGER))

	_confirm_delete_title = Label.new()
	_confirm_delete_title.name = "ConfirmDeletePopupTitle"
	_confirm_delete_title.text = "EXCLUIR CAMPANHA SALVA?"
	_confirm_delete_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_delete_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_delete_title.add_theme_font_size_override("font_size", 34)
	_confirm_delete_title.add_theme_color_override("font_color", HollowayThemeScript.STATUS_DANGER)
	if disp_f != null:
		_confirm_delete_title.add_theme_font_override("font", disp_f)
	cd_hdr.add_child(_confirm_delete_title)

	_confirm_delete_body = Label.new()
	_confirm_delete_body.name = "ConfirmDeletePopupBody"
	_confirm_delete_body.text = "Confirmar exclusão definitiva? Sua campanha salva do Modo História será apagada permanentemente deste dispositivo."
	_confirm_delete_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_delete_body.add_theme_font_size_override("font_size", 26)
	_confirm_delete_body.add_theme_color_override("font_color", HollowayThemeScript.TEXT_PRIMARY)
	cd_vbox.add_child(_confirm_delete_body)

	var cd_row: HBoxContainer = HBoxContainer.new()
	cd_row.add_theme_constant_override("separation", 14)
	cd_vbox.add_child(cd_row)

	_cancel_delete_btn = Button.new()
	_cancel_delete_btn.name = "CancelDeleteSaveButton"
	_cancel_delete_btn.text = "CANCELAR"
	_cancel_delete_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cancel_delete_btn.custom_minimum_size = Vector2(0, 116)
	_cancel_delete_btn.add_theme_font_size_override("font_size", 26)
	UIFxScript.style_secondary(_cancel_delete_btn, 1, HollowayThemeScript.BORDER_TECH)
	_cancel_delete_btn.pressed.connect(func() -> void: _confirm_delete_overlay.visible = false)
	cd_row.add_child(_cancel_delete_btn)

	_confirm_delete_btn = Button.new()
	_confirm_delete_btn.name = "ConfirmDeleteSaveButton"
	_confirm_delete_btn.text = "CONFIRMAR EXCLUSÃO"
	_confirm_delete_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_delete_btn.custom_minimum_size = Vector2(0, 116)
	_confirm_delete_btn.add_theme_font_size_override("font_size", 26)
	UIFxScript.style_primary(_confirm_delete_btn, 1, HollowayThemeScript.STATUS_DANGER, false)
	_confirm_delete_btn.pressed.connect(_on_confirm_delete_save_accepted)
	cd_row.add_child(_confirm_delete_btn)


func open_modal(
	settings: RefCounted,
	audio_mgr: RefCounted = null,
	settings_path: String = "user://settings.json",
	save_path: String = SaveManagerScript.DEFAULT_SAVE_PATH,
	in_active_campaign: bool = false
) -> void:
	_settings = settings
	_audio_mgr = audio_mgr
	_settings_path = settings_path
	_save_path = save_path
	_in_active_campaign = in_active_campaign
	_status_lbl.visible = false
	if _confirm_delete_overlay != null:
		_confirm_delete_overlay.visible = false

	var vp_h: float = HollowayThemeScript.get_viewport_height_for(self)
	var top_in: int = int(roundf(HollowayThemeScript.get_safe_area_top_inset(vp_h)))
	var bot_in: int = int(roundf(HollowayThemeScript.get_safe_area_bottom_inset(vp_h)))
	_margin.add_theme_constant_override("margin_top", 36 + top_in)
	_margin.add_theme_constant_override("margin_bottom", 32 + bot_in)

	_rebuild_controls()
	mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	visible = true


func _on_save_and_exit_pressed() -> void:
	if _settings != null:
		_settings.call("save_settings", _settings_path)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	save_and_exit_to_menu_requested.emit()


func close_confirm_delete_popup() -> bool:
	if _confirm_delete_overlay != null and _confirm_delete_overlay.visible:
		_confirm_delete_overlay.visible = false
		return true
	return false


func _on_confirm_delete_save_accepted() -> void:
	SaveManagerScript.delete_save(_save_path)
	if _settings != null:
		_settings.call("reset_for_new_career", _settings_path)
	if _confirm_delete_overlay != null:
		_confirm_delete_overlay.visible = false
	_show_status("Campanha salva excluída e dicas do Conselheiro reativadas.")
	save_deleted.emit()
	_rebuild_controls()


func close_modal() -> void:
	if _confirm_delete_overlay != null:
		_confirm_delete_overlay.visible = false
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

	if _save_exit_btn != null:
		_save_exit_btn.visible = _in_active_campaign
		var exit_col: Color = pal["ok"] as Color
		UIFxScript.style_secondary(_save_exit_btn, era, exit_col, pal["text_primary"] as Color, 22, 14, 16)
		IconRegistryScript.apply_button_icon(_save_exit_btn, "arrow_left", exit_col)
		if disp_f != null:
			_save_exit_btn.add_theme_font_override("font", disp_f)
	if _close_btn != null:
		_close_btn.text = "CONCLUIR E VOLTAR AO JOGO" if _in_active_campaign else "CONCLUIR E SALVAR"
		_close_btn.custom_minimum_size = Vector2(0, 110 if _in_active_campaign else 122)
		UIFxScript.style_primary(_close_btn, era, accent, true, 24, 16, 16)
		IconRegistryScript.apply_button_icon(_close_btn, "check", Color("#0D1014"))
		if disp_f != null:
			_close_btn.add_theme_font_override("font", disp_f)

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

	if _in_active_campaign:
		var save_list_btn: Button = Button.new()
		save_list_btn.name = "SaveCampaignInListButton"
		save_list_btn.text = "SALVAR CAMPANHA E SAIR PARA O MENU"
		save_list_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		save_list_btn.custom_minimum_size = Vector2(0, 120)
		save_list_btn.add_theme_font_size_override("font_size", 26)
		if disp_f != null:
			save_list_btn.add_theme_font_override("font", disp_f)
		var ok_c: Color = pal["ok"] as Color
		UIFxScript.style_secondary(save_list_btn, era, ok_c, pal["text_primary"] as Color)
		IconRegistryScript.apply_button_icon(save_list_btn, "arrow_left", ok_c)
		save_list_btn.pressed.connect(_on_save_and_exit_pressed)
		UIFxScript.bind_button(save_list_btn, _audio_mgr, "click")
		_content_box.add_child(save_list_btn)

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
		if _confirm_delete_overlay != null:
			var dng_col: Color = pal["danger"] as Color
			_confirm_delete_box.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(era, 22, 28, 28, 0.98, dng_col))
			_confirm_delete_title.add_theme_color_override("font_color", dng_col)
			if disp_f != null:
				_confirm_delete_title.add_theme_font_override("font", disp_f)
			UIFxScript.style_secondary(_cancel_delete_btn, era, HollowayThemeScript.BORDER_TECH)
			UIFxScript.style_primary(_confirm_delete_btn, era, dng_col, false)
			UIFxScript.bind_button(_cancel_delete_btn, _audio_mgr, "click")
			UIFxScript.bind_button(_confirm_delete_btn, _audio_mgr, "crisis_alert")
			_confirm_delete_overlay.visible = true
			UIFxScript.animate_tab_enter(_confirm_delete_box)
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
