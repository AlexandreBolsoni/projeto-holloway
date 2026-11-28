class_name EndingEpilogueModal
extends ColorRect
## Dossiê Histórico Completo dos 9 Finais Múltiplos (1938–2029):
## Exibe selo oficial, título do final, narrativa histórica, linha do tempo das 3 Eras,
## veículo mais icônico da Oficina, posição global e retorno ao Menu Inicial.

signal return_to_title_requested()
signal inspect_map_requested()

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

	var btn_col: VBoxContainer = VBoxContainer.new()
	btn_col.add_theme_constant_override("separation", 12)
	vbox.add_child(btn_col)

	_inspect_btn = Button.new()
	_inspect_btn.name = "InspectWorldBtn"
	_inspect_btn.text = "INSPECIONAR MAPA FINAL"
	_inspect_btn.custom_minimum_size = Vector2(0, 114)
	_inspect_btn.add_theme_font_size_override("font_size", 26)
	_inspect_btn.pressed.connect(func() -> void:
		visible = false
		inspect_map_requested.emit()
	)
	btn_col.add_child(_inspect_btn)

	_title_btn = Button.new()
	_title_btn.name = "ReturnToMenuBtn"
	_title_btn.text = "VOLTAR AO MENU INICIAL  ▸"
	_title_btn.custom_minimum_size = Vector2(0, 124)
	_title_btn.add_theme_font_size_override("font_size", 28)
	_title_btn.pressed.connect(func() -> void:
		visible = false
		return_to_title_requested.emit()
	)
	btn_col.add_child(_title_btn)


func bind_audio(audio_mgr: RefCounted) -> void:
	_audio_mgr = audio_mgr


func show_ending(record: Dictionary, era: int = 3) -> void:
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

	_inspect_btn.visible = is_victory
	UIFxScript.style_secondary(_inspect_btn, era, pal["accent_secondary"] as Color, pal["text_primary"] as Color, 18, 14, 16)
	UIFxScript.style_primary(_title_btn, era, tint, is_victory, 22, 16, 16)
	UIFxScript.bind_button(_inspect_btn, _audio_mgr, "click")
	UIFxScript.bind_button(_title_btn, _audio_mgr, "click")

	if _audio_mgr != null:
		_audio_mgr.call("play_sfx", "turn_advance" if is_victory else "crisis_alert")
	visible = true
