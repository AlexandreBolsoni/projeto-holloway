class_name WeeklyChallengeModal
extends ColorRect
## Modal do Desafio da Semana 100% Offline:
## - Determinístico pela data local (YYYY-WW), zero servidor/internet.
## - Exibe cenário curto focado (12–16 turnos), regra especial, recorde salvo e Código de Legado copiável.

signal start_weekly_requested()
signal closed()

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const IconRegistryScript = preload("res://scenes/theme/icon_registry.gd")
const TacticalDividerScript = preload("res://scenes/ui/components/tactical_divider.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

var _margin: MarginContainer
var _card: PanelContainer
var _week_badge_lbl: Label
var _title_lbl: Label
var _country_meta_lbl: Label
var _modifier_lbl: Label
var _objective_lbl: Label
var _record_panel: PanelContainer
var _record_lbl: Label
var _copy_code_btn: Button
var _copy_feedback_lbl: Label
var _start_btn: Button
var _close_btn: Button
var _audio_mgr: RefCounted
var _current_share_code: String = ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.02, 0.03, 0.05, 0.90)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP

	var pal: Dictionary = HollowayThemeScript.get_era_palette(1)
	var disp_f: Font = HollowayThemeScript.get_font_display(1)
	var mono_f: Font = HollowayThemeScript.get_font_mono()

	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margin.add_theme_constant_override("margin_left", 26)
	_margin.add_theme_constant_override("margin_right", 26)
	_margin.add_theme_constant_override("margin_top", 40)
	_margin.add_theme_constant_override("margin_bottom", 36)
	add_child(_margin)

	var vcenter: VBoxContainer = VBoxContainer.new()
	vcenter.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vcenter.alignment = BoxContainer.ALIGNMENT_CENTER
	_margin.add_child(vcenter)

	_card = PanelContainer.new()
	_card.name = "WeeklyChallengeCard"
	_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(1, 22, 26, 24, 0.94, pal["accent_secondary"] as Color))
	vcenter.add_child(_card)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	_card.add_child(vbox)

	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	vbox.add_child(top_row)

	var ic: TextureRect = IconRegistryScript.make_icon_rect("clock", 32, pal["accent_secondary"] as Color)
	top_row.add_child(ic)

	_week_badge_lbl = Label.new()
	_week_badge_lbl.name = "WeeklyBadgeLabel"
	_week_badge_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_week_badge_lbl.add_theme_font_size_override("font_size", 24)
	_week_badge_lbl.add_theme_color_override("font_color", pal["accent_secondary"] as Color)
	if mono_f != null:
		_week_badge_lbl.add_theme_font_override("font", mono_f)
	top_row.add_child(_week_badge_lbl)

	_title_lbl = Label.new()
	_title_lbl.name = "WeeklyTitleLabel"
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_lbl.add_theme_font_size_override("font_size", 40)
	_title_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
	if disp_f != null:
		_title_lbl.add_theme_font_override("font", disp_f)
	vbox.add_child(_title_lbl)

	_country_meta_lbl = Label.new()
	_country_meta_lbl.name = "WeeklyMetaLabel"
	_country_meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_country_meta_lbl.add_theme_font_size_override("font_size", 24)
	_country_meta_lbl.add_theme_color_override("font_color", pal["accent"] as Color)
	if mono_f != null:
		_country_meta_lbl.add_theme_font_override("font", mono_f)
	vbox.add_child(_country_meta_lbl)

	vbox.add_child(TacticalDividerScript.new().setup("REGRA ESPECIAL & OBJETIVO", 1))

	_modifier_lbl = Label.new()
	_modifier_lbl.name = "WeeklyModifierLabel"
	_modifier_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_modifier_lbl.add_theme_font_size_override("font_size", 25)
	_modifier_lbl.add_theme_color_override("font_color", pal["warn"] as Color)
	vbox.add_child(_modifier_lbl)

	_objective_lbl = Label.new()
	_objective_lbl.name = "WeeklyObjectiveLabel"
	_objective_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective_lbl.add_theme_font_size_override("font_size", 25)
	_objective_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	vbox.add_child(_objective_lbl)

	_record_panel = PanelContainer.new()
	_record_panel.name = "WeeklyRecordPanel"
	_record_panel.visible = false
	_record_panel.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(1, false, 16, pal["ok"] as Color, 14))
	vbox.add_child(_record_panel)

	var rec_vbox: VBoxContainer = VBoxContainer.new()
	rec_vbox.add_theme_constant_override("separation", 10)
	_record_panel.add_child(rec_vbox)

	_record_lbl = Label.new()
	_record_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_record_lbl.add_theme_font_size_override("font_size", 23)
	_record_lbl.add_theme_color_override("font_color", pal["ok"] as Color)
	if mono_f != null:
		_record_lbl.add_theme_font_override("font", mono_f)
	rec_vbox.add_child(_record_lbl)

	_copy_code_btn = Button.new()
	_copy_code_btn.name = "CopyWeeklyShareCodeBtn"
	_copy_code_btn.text = "COPIAR CÓDIGO DE LEGADO"
	_copy_code_btn.custom_minimum_size = Vector2(0, 88)
	_copy_code_btn.add_theme_font_size_override("font_size", 24)
	if disp_f != null:
		_copy_code_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_secondary(_copy_code_btn, 1, pal["ok"] as Color, pal["text_primary"] as Color, 14, 10, 14)
	IconRegistryScript.apply_button_icon(_copy_code_btn, "document", pal["ok"] as Color)
	_copy_code_btn.pressed.connect(_on_copy_share_code)
	rec_vbox.add_child(_copy_code_btn)

	_copy_feedback_lbl = Label.new()
	_copy_feedback_lbl.visible = false
	_copy_feedback_lbl.add_theme_font_size_override("font_size", 22)
	_copy_feedback_lbl.add_theme_color_override("font_color", pal["accent"] as Color)
	rec_vbox.add_child(_copy_feedback_lbl)

	_start_btn = Button.new()
	_start_btn.name = "StartWeeklyChallengeButton"
	_start_btn.text = "INICIAR DESAFIO DA SEMANA  ▸"
	_start_btn.custom_minimum_size = Vector2(0, 114)
	_start_btn.add_theme_font_size_override("font_size", 28)
	if disp_f != null:
		_start_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_primary(_start_btn, 1, pal["accent_secondary"] as Color, true, 22, 16, 16)
	IconRegistryScript.apply_button_icon(_start_btn, "bolt", Color("#0D1014"))
	_start_btn.pressed.connect(func() -> void:
		visible = false
		start_weekly_requested.emit()
	)
	vbox.add_child(_start_btn)

	_close_btn = Button.new()
	_close_btn.name = "CloseWeeklyChallengeButton"
	_close_btn.text = "VOLTAR"
	_close_btn.custom_minimum_size = Vector2(0, 96)
	_close_btn.add_theme_font_size_override("font_size", 25)
	if disp_f != null:
		_close_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_secondary(_close_btn, 1, HollowayThemeScript.BORDER_TECH, pal["text_secondary"] as Color, 16, 12, 14)
	_close_btn.pressed.connect(func() -> void:
		visible = false
		closed.emit()
	)
	vbox.add_child(_close_btn)


func bind_audio(audio_mgr: RefCounted) -> void:
	_audio_mgr = audio_mgr


func open_modal(challenge: Dictionary, weekly_records: Dictionary = {}, audio_mgr: RefCounted = null) -> void:
	if audio_mgr != null:
		_audio_mgr = audio_mgr

	var vp_h: float = HollowayThemeScript.get_viewport_height_for(self)
	var top_in: int = int(roundf(HollowayThemeScript.get_safe_area_top_inset(vp_h)))
	var bot_in: int = int(roundf(HollowayThemeScript.get_safe_area_bottom_inset(vp_h)))
	_margin.add_theme_constant_override("margin_top", 34 + top_in)
	_margin.add_theme_constant_override("margin_bottom", 30 + bot_in)

	var wk: String = str(challenge.get("week_key", "2026-W01"))
	var mod: Dictionary = challenge.get("modifier", {}) as Dictionary

	_week_badge_lbl.text = "DESAFIO DA SEMANA %s · SEED %s" % [wk, str(challenge.get("seed_code", ""))]
	_title_lbl.text = str(challenge.get("title", "Operação Semanal"))
	_country_meta_lbl.text = "Nação: %s · Duração: %d Turnos · Dificuldade: %s" % [
		str(challenge.get("country_name", "Brasil")),
		int(challenge.get("turn_limit", 14)),
		str(challenge.get("difficulty_mode", "medium")).to_upper()
	]
	_modifier_lbl.text = "Modificador: %s — %s" % [
		str(mod.get("label", "Padrão")),
		str(mod.get("description", ""))
	]
	_objective_lbl.text = "Objetivo: %s" % str(challenge.get("objective_text", ""))

	_copy_feedback_lbl.visible = false
	_current_share_code = ""
	if weekly_records.has(wk):
		var rec: Dictionary = weekly_records[wk] as Dictionary
		_current_share_code = str(rec.get("share_code", ""))
		_record_lbl.text = "SEU RECORDE NA SEMANA: %.1f pts · Código: %s" % [
			float(rec.get("best_score", 0.0)),
			_current_share_code
		]
		_record_panel.visible = true
	else:
		_record_panel.visible = false

	UIFxScript.bind_button(_start_btn, _audio_mgr, "click", false)
	UIFxScript.bind_button(_close_btn, _audio_mgr, "click", false)
	UIFxScript.bind_button(_copy_code_btn, _audio_mgr, "click", false)
	visible = true


func _on_copy_share_code() -> void:
	if _current_share_code.is_empty():
		return
	if DisplayServer.get_name() != "headless":
		DisplayServer.clipboard_set(_current_share_code)
	_copy_feedback_lbl.text = "Código '%s' copiado para a área de transferência!" % _current_share_code
	_copy_feedback_lbl.visible = true
