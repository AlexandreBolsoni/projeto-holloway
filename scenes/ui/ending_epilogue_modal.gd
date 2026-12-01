class_name EndingEpilogueModal
extends ColorRect
## Dossiê Histórico Completo dos 9 Finais Múltiplos (1938–2029):
## Exibe selo oficial, título do final, narrativa histórica, linha do tempo das 3 Eras,
## veículo mais icônico da Oficina, posição global e retorno ao Menu Inicial.

signal return_to_title_requested()
signal inspect_map_requested()
signal continue_endgame_infinite_requested()
signal export_empire_summary_requested()

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const IconRegistryScript = preload("res://scenes/theme/icon_registry.gd")
const TacticalDividerScript = preload("res://scenes/ui/components/tactical_divider.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

var _margin: MarginContainer
var _card: PanelContainer
var _badge_icon: TextureRect
var _badge_lbl: Label
var _title_lbl: Label
var _sub_lbl: Label
var _narrative_lbl: Label
var _timeline_box: VBoxContainer
var _vehicle_lbl: Label
var _score_lbl: Label
var _legacy_box: VBoxContainer
var _export_status_lbl: Label
var _endgame_btn: Button
var _export_btn: Button
var _inspect_btn: Button
var _title_btn: Button
var _audio_mgr: RefCounted


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.02, 0.03, 0.05, 0.90)
	visible = false

	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margin.add_theme_constant_override("margin_left", 24)
	_margin.add_theme_constant_override("margin_right", 24)
	_margin.add_theme_constant_override("margin_top", 44)
	_margin.add_theme_constant_override("margin_bottom", 44)
	add_child(_margin)

	var vcenter: VBoxContainer = VBoxContainer.new()
	vcenter.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vcenter.alignment = BoxContainer.ALIGNMENT_CENTER
	_margin.add_child(vcenter)

	_card = PanelContainer.new()
	_card.name = "EndingDossierCard"
	_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vcenter.add_child(_card)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	_card.add_child(vbox)

	var badge_row: HBoxContainer = HBoxContainer.new()
	badge_row.add_theme_constant_override("separation", 10)
	vbox.add_child(badge_row)

	_badge_icon = IconRegistryScript.make_icon_rect("trophy", 28, HollowayThemeScript.ACCENT_PRIMARY)
	badge_row.add_child(_badge_icon)

	_badge_lbl = Label.new()
	_badge_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_badge_lbl.add_theme_font_size_override("font_size", 25)
	badge_row.add_child(_badge_lbl)

	_title_lbl = Label.new()
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_lbl.add_theme_font_size_override("font_size", 44)
	vbox.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_lbl.add_theme_font_size_override("font_size", 25)
	vbox.add_child(_sub_lbl)

	_narrative_lbl = Label.new()
	_narrative_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_narrative_lbl.add_theme_font_size_override("font_size", 28)
	vbox.add_child(_narrative_lbl)

	vbox.add_child(TacticalDividerScript.new().setup("ARQUIVO HISTÓRICO DA NAÇÃO", 3))

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 320)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_timeline_box = VBoxContainer.new()
	_timeline_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_timeline_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_timeline_box)

	_vehicle_lbl = Label.new()
	_vehicle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vehicle_lbl.add_theme_font_size_override("font_size", 25)
	vbox.add_child(_vehicle_lbl)

	_score_lbl = Label.new()
	_score_lbl.add_theme_font_size_override("font_size", 30)
	vbox.add_child(_score_lbl)

	_legacy_box = VBoxContainer.new()
	_legacy_box.name = "EndingLegacyRetentionBox"
	_legacy_box.add_theme_constant_override("separation", 8)
	vbox.add_child(_legacy_box)

	_export_status_lbl = Label.new()
	_export_status_lbl.name = "ExportStatusLabel"
	_export_status_lbl.visible = false
	_export_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_export_status_lbl.add_theme_font_size_override("font_size", 23)
	vbox.add_child(_export_status_lbl)

	var btn_col: VBoxContainer = VBoxContainer.new()
	btn_col.add_theme_constant_override("separation", 10)
	vbox.add_child(btn_col)

	_endgame_btn = Button.new()
	_endgame_btn.name = "ContinueEndgameInfiniteBtn"
	_endgame_btn.text = "CONTINUAR NA NOVA ORDEM (2035+ INFINITO)"
	_endgame_btn.custom_minimum_size = Vector2(0, 120)
	_endgame_btn.add_theme_font_size_override("font_size", 26)
	_endgame_btn.pressed.connect(func() -> void:
		visible = false
		continue_endgame_infinite_requested.emit()
	)
	btn_col.add_child(_endgame_btn)

	_export_btn = Button.new()
	_export_btn.name = "ExportEmpireSummaryBtn"
	_export_btn.text = "EXPORTAR RESUMO DO IMPÉRIO"
	_export_btn.custom_minimum_size = Vector2(0, 108)
	_export_btn.add_theme_font_size_override("font_size", 25)
	_export_btn.pressed.connect(func() -> void:
		export_empire_summary_requested.emit()
	)
	btn_col.add_child(_export_btn)

	_inspect_btn = Button.new()
	_inspect_btn.name = "InspectWorldBtn"
	_inspect_btn.text = "INSPECIONAR MAPA FINAL"
	_inspect_btn.custom_minimum_size = Vector2(0, 106)
	_inspect_btn.add_theme_font_size_override("font_size", 25)
	_inspect_btn.pressed.connect(func() -> void:
		visible = false
		inspect_map_requested.emit()
	)
	btn_col.add_child(_inspect_btn)

	_title_btn = Button.new()
	_title_btn.name = "ReturnToMenuBtn"
	_title_btn.text = "VOLTAR AO MENU INICIAL  ▸"
	_title_btn.custom_minimum_size = Vector2(0, 114)
	_title_btn.add_theme_font_size_override("font_size", 27)
	_title_btn.pressed.connect(func() -> void:
		visible = false
		return_to_title_requested.emit()
	)
	btn_col.add_child(_title_btn)


func bind_audio(audio_mgr: RefCounted) -> void:
	_audio_mgr = audio_mgr


func show_ending(record: Dictionary, era: int = 3, legacy_result: Dictionary = {}) -> void:
	if record.is_empty():
		return

	var vp_h: float = HollowayThemeScript.get_viewport_height_for(self)
	var top_in: int = int(roundf(HollowayThemeScript.get_safe_area_top_inset(vp_h)))
	var bot_in: int = int(roundf(HollowayThemeScript.get_safe_area_bottom_inset(vp_h)))
	_margin.add_theme_constant_override("margin_top", 36 + top_in)
	_margin.add_theme_constant_override("margin_bottom", 36 + bot_in)

	var pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	var disp_f: Font = HollowayThemeScript.get_font_display(era)
	var mono_f: Font = HollowayThemeScript.get_font_mono()
	var is_victory: bool = bool(record.get("is_victory", true))
	var tint: Color = (pal["ok"] if is_victory else pal["danger"]) as Color

	_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(era, 22, 28, 26, 0.90, tint))
	HollowayThemeScript.apply_liquid_glass(_card, era, "modal")

	var b_icon_id: String = str(record.get("badge_icon", "trophy" if is_victory else "warning"))
	if _badge_icon != null:
		_badge_icon.texture = IconRegistryScript.get_icon(b_icon_id)
		_badge_icon.modulate = tint
	_badge_lbl.text = str(record.get("badge", "EPÍLOGO HISTÓRICO"))
	_badge_lbl.add_theme_color_override("font_color", tint)
	_title_lbl.text = str(record.get("title", "Desfecho da Nação"))
	_title_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
	if disp_f != null:
		_badge_lbl.add_theme_font_override("font", disp_f)
		_title_lbl.add_theme_font_override("font", disp_f)
		_endgame_btn.add_theme_font_override("font", disp_f)
		_export_btn.add_theme_font_override("font", disp_f)
		_inspect_btn.add_theme_font_override("font", disp_f)
		_title_btn.add_theme_font_override("font", disp_f)

	_sub_lbl.text = "%s · Encerrado em %s (%d turnos) · Ranking Global #%d" % [
		str(record.get("country_name", "")),
		str(record.get("ended_at_date", "")),
		int(record.get("total_turns", 0)),
		int(record.get("player_rank", 1))
	]
	_sub_lbl.add_theme_color_override("font_color", pal["accent"] as Color)
	if mono_f != null:
		_sub_lbl.add_theme_font_override("font", mono_f)
		_score_lbl.add_theme_font_override("font", mono_f)

	_narrative_lbl.text = str(record.get("narrative", ""))
	_narrative_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)

	for child: Node in _timeline_box.get_children():
		_timeline_box.remove_child(child)
		child.queue_free()

	for hl_var: Variant in (record.get("timeline_highlights", []) as Array):
		var hl_lbl: Label = Label.new()
		hl_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hl_lbl.text = "◆ %s" % str(hl_var)
		hl_lbl.add_theme_font_size_override("font_size", 25)
		hl_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
		_timeline_box.add_child(hl_lbl)

	_vehicle_lbl.text = "Símbolo da Oficina Nacional: %s" % str(record.get("iconic_vehicle", "Infantaria Padrão"))
	_vehicle_lbl.add_theme_color_override("font_color", pal["accent_secondary"] as Color)

	_score_lbl.text = "Pontuação Histórica Final: %.1f pts" % float(record.get("final_score", 0.0))
	_score_lbl.add_theme_color_override("font_color", tint)
	_export_status_lbl.visible = false

	# Populate Offline Retention Layer (Productive Defeat Dossier, Mastery Unlock, Counterfactual "E se?", Weekly Code)
	if _legacy_box != null:
		for lch: Node in _legacy_box.get_children():
			_legacy_box.remove_child(lch)
			lch.queue_free()

		var new_dos_var: Variant = legacy_result.get("newly_unlocked_dossier", null)
		if typeof(new_dos_var) == TYPE_DICTIONARY and not (new_dos_var as Dictionary).is_empty():
			var new_dos: Dictionary = new_dos_var as Dictionary
			var d_lbl: Label = Label.new()
			d_lbl.name = "UnlockedDossierBanner"
			d_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d_lbl.text = "DOSSIÊ DESCLASSIFICADO: %s — %s" % [
				str(new_dos.get("title", "")),
				str(new_dos.get("bonus_summary", ""))
			]
			d_lbl.add_theme_font_size_override("font_size", 23)
			d_lbl.add_theme_color_override("font_color", pal["accent"] as Color)
			_legacy_box.add_child(d_lbl)

		var new_mastery: int = int(legacy_result.get("newly_unlocked_mastery", 0))
		if new_mastery > 0:
			var m_lbl: Label = Label.new()
			m_lbl.name = "UnlockedMasteryBanner"
			m_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			m_lbl.text = "QUARTA ESTRELA DESBLOQUEADA: Maestria %d/10 agora disponível em Nova Carreira!" % new_mastery
			m_lbl.add_theme_font_size_override("font_size", 23)
			m_lbl.add_theme_color_override("font_color", pal["ok"] as Color)
			_legacy_box.add_child(m_lbl)

		var cf_var: Variant = legacy_result.get("counterfactual_suggestion", null)
		if typeof(cf_var) == TYPE_DICTIONARY:
			var cf: Dictionary = cf_var as Dictionary
			var cf_hint: String = str(cf.get("counterfactual_hint", ""))
			if not cf_hint.is_empty():
				var cf_lbl: Label = Label.new()
				cf_lbl.name = "CounterfactualSuggestionLabel"
				cf_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				cf_lbl.text = "CAMINHO CONTRAFACTUAL (%s): %s" % [str(cf.get("mystery_title", "Final Oculto")), cf_hint]
				cf_lbl.add_theme_font_size_override("font_size", 22)
				cf_lbl.add_theme_color_override("font_color", pal["accent_secondary"] as Color)
				_legacy_box.add_child(cf_lbl)

		var share_code: String = str(record.get("weekly_share_code", ""))
		if not share_code.is_empty():
			var sc_btn: Button = Button.new()
			sc_btn.name = "CopyEndingWeeklyCodeBtn"
			sc_btn.text = "COPIAR CÓDIGO SEMANAL · %s" % share_code
			sc_btn.custom_minimum_size = Vector2(0, 86)
			sc_btn.add_theme_font_size_override("font_size", 23)
			if mono_f != null:
				sc_btn.add_theme_font_override("font", mono_f)
			UIFxScript.style_secondary(sc_btn, era, pal["accent_secondary"] as Color, pal["text_primary"] as Color, 14, 10, 14)
			IconRegistryScript.apply_button_icon(sc_btn, "document", pal["accent_secondary"] as Color)
			sc_btn.pressed.connect(func() -> void:
				if DisplayServer.get_name() != "headless":
					DisplayServer.clipboard_set(share_code)
				show_export_feedback("Código semanal '%s' copiado!" % share_code)
			)
			UIFxScript.bind_button(sc_btn, _audio_mgr, "click", false)
			_legacy_box.add_child(sc_btn)

	var is_weekly: bool = bool(record.get("is_weekly_challenge", false))
	_endgame_btn.visible = is_victory and not is_weekly
	_export_btn.visible = true
	_inspect_btn.visible = is_victory
	UIFxScript.style_primary(_endgame_btn, era, pal["ok"] as Color, true, 18, 14, 16)
	IconRegistryScript.apply_button_icon(_endgame_btn, "satellite", Color("#0D1014"))
	UIFxScript.style_secondary(_export_btn, era, pal["accent"] as Color, pal["text_primary"] as Color, 16, 12, 16)
	IconRegistryScript.apply_button_icon(_export_btn, "document", pal["accent"] as Color)
	UIFxScript.style_secondary(_inspect_btn, era, pal["accent_secondary"] as Color, pal["text_primary"] as Color, 16, 12, 16)
	if is_victory:
		UIFxScript.style_secondary(_title_btn, era, HollowayThemeScript.BORDER_TECH, pal["text_secondary"] as Color, 18, 12, 16)
	else:
		UIFxScript.style_primary(_title_btn, era, tint, false, 22, 16, 16)
	UIFxScript.bind_button(_endgame_btn, _audio_mgr, "turn_advance")
	UIFxScript.bind_button(_export_btn, _audio_mgr, "click")
	UIFxScript.bind_button(_inspect_btn, _audio_mgr, "click")
	UIFxScript.bind_button(_title_btn, _audio_mgr, "click")

	if _audio_mgr != null:
		_audio_mgr.call("play_sfx", "turn_advance" if is_victory else "crisis_alert")
	visible = true


func show_export_feedback(msg: String) -> void:
	if _export_status_lbl == null:
		return
	_export_status_lbl.text = msg
	_export_status_lbl.add_theme_color_override("font_color", HollowayThemeScript.STATUS_OK)
	_export_status_lbl.visible = not msg.is_empty()
