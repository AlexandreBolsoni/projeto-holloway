class_name MapTab
extends PanelContainer
## Gaveta Flutuante Liquid Glass Sem Bordas do País sobre o Mapa Edge-to-Edge:
## - Refração real Liquid Glass sobre o mapa, fontes ampliadas (>= 25px) e simetria bilateral (24px).
## - Comando completo de Frentes Ativas: [ −1 ] [ +1 ] [ MÁX ] + [ ENVIAR / LANÇAR OFENSIVA ].

signal support_bloc_requested(target_bloc: String)
signal neutrality_requested()
signal diplomacy_requested(country_id: String)
signal cancel_diplomatic_mission_requested()
signal secret_pact_requested(country_id: String)
signal declare_war_requested(country_id: String)
signal send_allied_reinforcements_requested(country_id: String)
signal request_allied_defense_requested(country_id: String)
signal espionage_requested(country_id: String)
signal mobilize_requested()
signal auto_recruit_changed(enabled: bool, target_divisions: int)
signal front_divisions_changed(front_id: String, delta: int)
signal front_max_requested(front_id: String)
signal front_offensive_requested(front_id: String)
signal zoom_requested(delta_dist: float)
signal recenter_requested()
signal collapse_toggled(collapsed: bool)
signal help_requested(title: String, items: Array)

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const IconRegistryScript = preload("res://scenes/theme/icon_registry.gd")
const ResourceCacheScript = preload("res://core/resource_cache.gd")
const DiplomacySystemScript = preload("res://core/diplomacy_system.gd")
const BlocAIScript = preload("res://core/bloc_ai.gd")
const TacticalDividerScript = preload("res://scenes/ui/components/tactical_divider.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

const ICON_HELP: String = "res://assets/icons/help.svg"

const FLAG_PATHS: Dictionary = {
	"bra": "res://assets/flags/bra.svg",
	"deu": "res://assets/flags/deu.svg",
	"ussr": "res://assets/flags/ussr.svg",
	"usa": "res://assets/flags/usa.svg",
	"gbr": "res://assets/flags/gbr.svg",
	"che": "res://assets/flags/che.svg",
	"bol": "res://assets/flags/bol.svg",
	"irn": "res://assets/flags/irn.svg",
	"jpn": "res://assets/flags/jpn.svg"
}

var is_collapsed: bool = false
var is_expanded_half: bool = false
var _last_stage_height: float = 1280.0
var _header_drag_active: bool = false
var _header_drag_start_y: float = 0.0
var _outer_vbox: VBoxContainer
var _handle_bar: Control
var _header_row: HBoxContainer
var _flag_rect: TextureRect
var _title_lbl: Label
var _collapse_btn: Button
var _help_btn: Button
var _body_scroll: ScrollContainer
var _content: VBoxContainer
var _feedback_lbl: Label
var _audio_mgr: RefCounted


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var disp_f: Font = HollowayThemeScript.get_font_display(1)
	add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(1, 22, 24, 18, 0.86))
	HollowayThemeScript.apply_liquid_glass(self, 1, "chrome")

	_outer_vbox = VBoxContainer.new()
	_outer_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_outer_vbox.add_theme_constant_override("separation", 10)
	add_child(_outer_vbox)

	# Native Mobile Bottom-Sheet Drag Handle Pill (arraste para cima = 50% da tela, para baixo = compacto/recolhido)
	var handle_center: CenterContainer = CenterContainer.new()
	handle_center.name = "SheetDragHandleZone"
	handle_center.custom_minimum_size = Vector2(0, 18)
	handle_center.mouse_filter = Control.MOUSE_FILTER_STOP
	handle_center.gui_input.connect(_on_header_drag_input)
	_outer_vbox.add_child(handle_center)

	var handle_pill: PanelContainer = PanelContainer.new()
	handle_pill.custom_minimum_size = Vector2(76, 6)
	handle_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pill_sb: StyleBoxFlat = StyleBoxFlat.new()
	pill_sb.bg_color = Color(1.0, 1.0, 1.0, 0.28)
	pill_sb.corner_radius_top_left = 3
	pill_sb.corner_radius_top_right = 3
	pill_sb.corner_radius_bottom_left = 3
	pill_sb.corner_radius_bottom_right = 3
	handle_pill.add_theme_stylebox_override("panel", pill_sb)
	handle_center.add_child(handle_pill)
	_handle_bar = handle_center

	_header_row = HBoxContainer.new()
	_header_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_row.add_theme_constant_override("separation", 8)
	_header_row.gui_input.connect(_on_header_drag_input)
	_outer_vbox.add_child(_header_row)

	_flag_rect = TextureRect.new()
	_flag_rect.custom_minimum_size = Vector2(52, 34)
	_flag_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_flag_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_flag_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_header_row.add_child(_flag_rect)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title_lbl.add_theme_font_size_override("font_size", 34)
	if disp_f != null:
		_title_lbl.add_theme_font_override("font", disp_f)
	_header_row.add_child(_title_lbl)

	var recenter_btn: Button = _make_hdr_tool_btn("◎", "Centralizar na sua nação")
	recenter_btn.name = "MapRecenterButton"
	recenter_btn.pressed.connect(func() -> void: recenter_requested.emit())
	_header_row.add_child(recenter_btn)

	var z_in: Button = _make_hdr_tool_btn("+", "Aproximar mapa")
	z_in.name = "MapZoomInButton"
	z_in.pressed.connect(func() -> void: zoom_requested.emit(-1.5))
	_header_row.add_child(z_in)

	var z_out: Button = _make_hdr_tool_btn("−", "Afastar mapa")
	z_out.name = "MapZoomOutButton"
	z_out.pressed.connect(func() -> void: zoom_requested.emit(1.5))
	_header_row.add_child(z_out)

	_collapse_btn = _make_hdr_tool_btn("▾", "Recolher ou expandir gaveta")
	_collapse_btn.pressed.connect(_on_toggle_collapse)
	_header_row.add_child(_collapse_btn)

	_help_btn = Button.new()
	_help_btn.name = "MapHelpButton"
	_help_btn.text = "?"
	_help_btn.custom_minimum_size = Vector2(68, 68)
	_help_btn.add_theme_font_size_override("font_size", 28)
	UIFxScript.style_tertiary(_help_btn, HollowayThemeScript.ACCENT_PRIMARY, 10, 8, 14)
	IconRegistryScript.apply_button_icon(_help_btn, "help", HollowayThemeScript.ACCENT_PRIMARY, true, 34)
	_help_btn.pressed.connect(func() -> void: help_requested.emit("map", []))
	UIFxScript.bind_button(_help_btn, null, "click", false)
	_header_row.add_child(_help_btn)

	var hair: ColorRect = ColorRect.new()
	hair.custom_minimum_size = Vector2(0, 1)
	hair.color = Color(1.0, 1.0, 1.0, 0.08)
	_outer_vbox.add_child(hair)

	_body_scroll = ScrollContainer.new()
	_body_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UIFxScript.configure_mobile_scroll(_body_scroll, 14)
	_body_scroll.get_v_scroll_bar().value_changed.connect(_on_body_scroll_changed)
	_outer_vbox.add_child(_body_scroll)

	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 14)
	_body_scroll.add_child(_content)

	_feedback_lbl = Label.new()
	_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_lbl.add_theme_font_size_override("font_size", 27)
	_feedback_lbl.add_theme_color_override("font_color", HollowayThemeScript.ACCENT_HOVER)
	_feedback_lbl.visible = false
	_content.add_child(_feedback_lbl)


func _make_hdr_tool_btn(symbol: String, tip: String) -> Button:
	var b: Button = Button.new()
	b.text = symbol
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(66, 68)
	b.add_theme_font_size_override("font_size", 30)
	UIFxScript.style_tertiary(b, HollowayThemeScript.TEXT_SECONDARY, 10, 8, 14)
	UIFxScript.bind_button(b, null, "click", false)
	return b


func is_sheet_expanded() -> bool:
	return is_expanded_half and not is_collapsed


func set_sheet_expanded(expanded: bool) -> void:
	if is_collapsed and expanded:
		is_collapsed = false
		if _body_scroll != null:
			_body_scroll.visible = true
	if is_expanded_half == expanded:
		return
	is_expanded_half = expanded
	if _collapse_btn != null:
		_collapse_btn.text = "▾" if not is_collapsed else "▴"
	apply_responsive_height(_last_stage_height)
	collapse_toggled.emit(is_collapsed)


func set_collapsed(collapsed_state: bool) -> void:
	if collapsed_state:
		is_expanded_half = false
	if is_collapsed == collapsed_state:
		return
	is_collapsed = collapsed_state
	if _body_scroll != null:
		_body_scroll.visible = not is_collapsed
		if not is_collapsed:
			_body_scroll.scroll_vertical = 0
	if _collapse_btn != null:
		_collapse_btn.text = "▴" if is_collapsed else "▾"
	apply_responsive_height(_last_stage_height)
	collapse_toggled.emit(is_collapsed)


func _on_toggle_collapse() -> void:
	if is_collapsed:
		set_collapsed(false)
	elif is_expanded_half:
		set_sheet_expanded(false)
	else:
		set_collapsed(true)


func _on_body_scroll_changed(new_val: float) -> void:
	if is_collapsed:
		return
	# Ao rolar para baixo nas ações do país, expande automaticamente a gaveta para ~50% da tela!
	if new_val >= 28.0 and not is_expanded_half:
		set_sheet_expanded(true)
	elif new_val <= 2.0 and is_expanded_half and _header_drag_active:
		set_sheet_expanded(false)


func _on_header_drag_input(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		var st: InputEventScreenTouch = ev as InputEventScreenTouch
		if st.pressed:
			_header_drag_active = true
			_header_drag_start_y = st.position.y
		else:
			_header_drag_active = false
	elif ev is InputEventScreenDrag and _header_drag_active:
		var sd: InputEventScreenDrag = ev as InputEventScreenDrag
		_handle_sheet_vertical_swipe(sd.position.y - _header_drag_start_y)
	elif ev is InputEventMouseButton:
		var mb: InputEventMouseButton = ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_header_drag_active = true
				_header_drag_start_y = mb.position.y
			else:
				_header_drag_active = false
	elif ev is InputEventMouseMotion and _header_drag_active:
		var mm: InputEventMouseMotion = ev as InputEventMouseMotion
		if (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			_header_drag_active = false
			return
		_handle_sheet_vertical_swipe(mm.position.y - _header_drag_start_y)


func _handle_sheet_vertical_swipe(dy: float) -> void:
	if dy <= -32.0:
		_header_drag_active = false
		if is_collapsed:
			set_collapsed(false)
		else:
			set_sheet_expanded(true)
	elif dy >= 36.0:
		_header_drag_active = false
		if is_expanded_half:
			set_sheet_expanded(false)
		else:
			set_collapsed(true)


func apply_responsive_height(stage_height: float) -> void:
	if stage_height > 100.0:
		_last_stage_height = stage_height
	if is_collapsed:
		custom_minimum_size = Vector2(0, 118)
	elif is_expanded_half:
		# Ocupa metade da tela útil (~54% do Stage) com rolagem livre para ver todas as ações com folga!
		var exp_h: float = clampf(_last_stage_height * 0.56, 480.0, 820.0)
		custom_minimum_size = Vector2(0, exp_h)
	else:
		var target_h: float = clampf(_last_stage_height * 0.34, 310.0, 460.0)
		custom_minimum_size = Vector2(0, target_h)


func show_feedback(msg: String) -> void:
	_feedback_lbl.text = msg
	_feedback_lbl.visible = not msg.is_empty()


func refresh(state: RefCounted, catalog: RefCounted, selected_country_id: String, audio_mgr: RefCounted = null) -> void:
	if audio_mgr != null:
		_audio_mgr = audio_mgr
	for child: Node in _content.get_children():
		if child != _feedback_lbl:
			_content.remove_child(child)
			child.queue_free()

	var era: int = state.era
	var pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	var era_accent: Color = pal["accent"] as Color
	var sec_accent: Color = pal["accent_secondary"] as Color
	var disp_f: Font = HollowayThemeScript.get_font_display(era)
	var mono_f: Font = HollowayThemeScript.get_font_mono()

	add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(era, 22, 24, 18, 0.86))
	HollowayThemeScript.apply_liquid_glass(self, era, "chrome")
	if _help_btn != null:
		_help_btn.add_theme_color_override("icon_normal_color", era_accent)

	var target_id: String = selected_country_id if not selected_country_id.is_empty() else state.player_country_id
	var country: Dictionary = catalog.get_country(target_id)
	var is_player: bool = (target_id == state.player_country_id)

	var fpath: String = str(FLAG_PATHS.get(target_id, ""))
	var ftex: Texture2D = ResourceCacheScript.get_texture(fpath)
	if ftex != null:
		_flag_rect.texture = ftex

	var bloc_id: String = state.player_bloc if is_player else str((state.ai_nations.get(target_id, country) as Dictionary).get("bloc", "non_aligned"))
	var bloc_members_sel: Array = BlocAIScript.get_bloc_members(state, catalog, bloc_id)
	_title_lbl.text = "%s · %s (%d)" % [str(country.get("name", target_id)).to_upper(), state.get_bloc_display_name(bloc_id, catalog).to_upper(), bloc_members_sel.size()]
	_title_lbl.add_theme_color_override("font_color", era_accent if is_player else HollowayThemeScript.get_bloc_color(bloc_id).lightened(0.28))
	if disp_f != null:
		_title_lbl.add_theme_font_override("font", disp_f)

	var has_active_mission: bool = (typeof(state.active_diplomatic_mission) == TYPE_DICTIONARY)
	if has_active_mission:
		var m: Dictionary = state.active_diplomatic_mission as Dictionary
		var m_card: PanelContainer = PanelContainer.new()
		m_card.name = "ActiveDiplomacyBanner"
		m_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, true, 18, era_accent, 16))
		_content.add_child(m_card)

		var m_hbox: HBoxContainer = HBoxContainer.new()
		m_hbox.add_theme_constant_override("separation", 12)
		m_card.add_child(m_hbox)

		var m_lbl: Label = Label.new()
		m_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		m_lbl.text = "MISSÃO DIPLOMÁTICA · %s (RODADA %d/%d)\n%s" % [
			str(m.get("target_name", "")).to_upper(),
			int(m.get("current_round", 1)),
			int(m.get("total_rounds", 2)),
			DiplomacySystemScript.get_phase_label_pt(str(m.get("phase", "")))
		]
		m_lbl.add_theme_font_size_override("font_size", 26)
		m_lbl.add_theme_color_override("font_color", era_accent)
		if mono_f != null:
			m_lbl.add_theme_font_override("font", mono_f)
		m_hbox.add_child(m_lbl)

		var cancel_m_btn: Button = Button.new()
		cancel_m_btn.name = "CancelMissionButton"
		cancel_m_btn.text = "CANCELAR"
		cancel_m_btn.custom_minimum_size = Vector2(158, 86)
		cancel_m_btn.add_theme_font_size_override("font_size", 25)
		UIFxScript.style_tertiary(cancel_m_btn, pal["danger"] as Color, 12, 10, 14)
		cancel_m_btn.pressed.connect(func() -> void: cancel_diplomatic_mission_requested.emit())
		UIFxScript.bind_button(cancel_m_btn, _audio_mgr, "click")
		m_hbox.add_child(cancel_m_btn)

	var res_out: Dictionary = country.get("resource_output", {}) as Dictionary
	var info: Label = Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 28)
	info.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	if is_player:
		info.text = "Divisões: %d (Livres: %d)  ·  Arsenal: %d Tanques · %d Aviões · %d Navios  ·  %s" % [
			int(state.nation.get("divisions", 0)),
			state.get_free_divisions(),
			state.get_total_units_in_service("tank"),
			state.get_total_units_in_service("aircraft"),
			state.get_total_units_in_service("ship"),
			"Costeiro" if bool(country.get("is_coastal", true)) else "Sem Mar"
		]
	else:
		var ai: Dictionary = state.ai_nations.get(target_id, {}) as Dictionary
		var secret_tag: String = "  ·  Acordo Secreto" if state.secret_pacts.has(target_id) else ""
		var active_ai_war: Dictionary = BlocAIScript.find_active_ai_war_for(state, target_id)
		var war_tag: String = ""
		if not active_ai_war.is_empty():
			war_tag = "  ·  Em guerra (%s)" % str(active_ai_war.get("name", ""))
		elif bool(ai.get("under_attack", false)):
			war_tag = "  ·  Sob ataque"
		info.text = "Relação: %+.0f (%s)  ·  Militar: %.0f  ·  Minério +%.0f · Petróleo +%.0f%s%s" % [
			float(ai.get("relation_with_player", 0.0)),
			_stance_pt(str(ai.get("stance", "neutral"))),
			float(ai.get("military_power", 0.0)),
			float(res_out.get("ore", 0.0)),
			float(res_out.get("oil", 0.0)),
			secret_tag,
			war_tag
		]
	_content.add_child(info)

	var actions_row: HBoxContainer = HBoxContainer.new()
	actions_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions_row.add_theme_constant_override("separation", 12)
	_content.add_child(actions_row)

	var mob_btn: Button = Button.new()
	mob_btn.name = "MobilizeDivisionButton"
	mob_btn.text = "RECRUTAR +1 DIVISÃO · $ 20M\n+Defesa e Ataque nas Frentes"
	mob_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	mob_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mob_btn.clip_text = true
	mob_btn.custom_minimum_size = Vector2(0, 114)
	mob_btn.add_theme_font_size_override("font_size", 26)
	UIFxScript.style_secondary(mob_btn, era, era_accent)
	IconRegistryScript.apply_button_icon(mob_btn, "infantry", era_accent)
	mob_btn.pressed.connect(func() -> void: mobilize_requested.emit())
	UIFxScript.bind_button(mob_btn, _audio_mgr, "click")
	actions_row.add_child(mob_btn)

	if is_player:
		# 2ª linha dedicada para Auto-Recrutar + Meta (elimina estouro horizontal > 1080px que arrastava a gaveta à direita!)
		var auto_row: HBoxContainer = HBoxContainer.new()
		auto_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		auto_row.add_theme_constant_override("separation", 12)
		_content.add_child(auto_row)

		var ar_cfg: Dictionary = state.auto_recruit_config
		var ar_on: bool = bool(ar_cfg.get("enabled", false))
		var ar_tgt: int = clampi(int(ar_cfg.get("target_divisions", 12)), 2, 60)

		var ar_btn: Button = Button.new()
		ar_btn.name = "AutoRecruitToggleBtn"
		ar_btn.text = ("AUTO-RECRUTAR: ON · Meta %d Div." % ar_tgt) if ar_on else "AUTO-RECRUTAR: OFF · Ativar se saldo +"
		ar_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		ar_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ar_btn.clip_text = true
		ar_btn.custom_minimum_size = Vector2(0, 102)
		ar_btn.add_theme_font_size_override("font_size", 24)
		if ar_on:
			UIFxScript.style_primary(ar_btn, era, pal["ok"] as Color, true, 14, 10, 14)
			IconRegistryScript.apply_button_icon(ar_btn, "auto_cycle", Color("#0D1014"))
		else:
			UIFxScript.style_secondary(ar_btn, era, sec_accent)
			IconRegistryScript.apply_button_icon(ar_btn, "auto_cycle", sec_accent)
		ar_btn.pressed.connect(func() -> void: auto_recruit_changed.emit(not ar_on, ar_tgt))
		UIFxScript.bind_button(ar_btn, _audio_mgr, "click")
		auto_row.add_child(ar_btn)

		var ar_step_btn: Button = Button.new()
		ar_step_btn.name = "AutoRecruitTargetBtn"
		ar_step_btn.text = "META\n%d DIV" % ar_tgt
		ar_step_btn.custom_minimum_size = Vector2(150, 102)
		ar_step_btn.add_theme_font_size_override("font_size", 23)
		UIFxScript.style_secondary(ar_step_btn, era, era_accent)
		ar_step_btn.pressed.connect(func() -> void:
			var next_t: int = 8 if ar_tgt >= 24 else (ar_tgt + 4)
			auto_recruit_changed.emit(ar_on, next_t)
		)
		UIFxScript.bind_button(ar_step_btn, _audio_mgr, "click")
		auto_row.add_child(ar_step_btn)

	if not is_player:
		var at_war_with_target: bool = DiplomacySystemScript.has_active_front_against(state, target_id)

		var dip_btn: Button = Button.new()
		dip_btn.name = "DiplomacyMissionButton"
		dip_btn.text = "CÚPULA EM CURSO..." if has_active_mission else "MISSÃO DIPLOMÁTICA · $ 12M\nIda & Volta (2–4 Rodadas)"
		dip_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		dip_btn.disabled = has_active_mission or at_war_with_target
		dip_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dip_btn.clip_text = true
		dip_btn.custom_minimum_size = Vector2(0, 114)
		dip_btn.add_theme_font_size_override("font_size", 25)
		UIFxScript.style_secondary(dip_btn, era, sec_accent)
		IconRegistryScript.apply_button_icon(dip_btn, "diplomacy_plane", sec_accent)
		dip_btn.pressed.connect(func() -> void: diplomacy_requested.emit(target_id))
		UIFxScript.bind_button(dip_btn, _audio_mgr, "click")
		actions_row.add_child(dip_btn)

		if era >= 2:
			var spy_btn: Button = Button.new()
			spy_btn.text = "ESPIONAGEM\n$ 16M (+14 P&D)"
			spy_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			spy_btn.clip_text = true
			spy_btn.custom_minimum_size = Vector2(204, 114)
			spy_btn.add_theme_font_size_override("font_size", 23)
			UIFxScript.style_secondary(spy_btn, era, HollowayThemeScript.STATUS_INTEL)
			IconRegistryScript.apply_button_icon(spy_btn, "spy", HollowayThemeScript.STATUS_INTEL)
			spy_btn.pressed.connect(func() -> void: espionage_requested.emit(target_id))
			UIFxScript.bind_button(spy_btn, _audio_mgr, "click")
			actions_row.add_child(spy_btn)

		var realpolitik_row: GridContainer = GridContainer.new()
		realpolitik_row.columns = 2
		realpolitik_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		realpolitik_row.add_theme_constant_override("h_separation", 12)
		realpolitik_row.add_theme_constant_override("v_separation", 10)
		_content.add_child(realpolitik_row)

		var ai_sel: Dictionary = state.ai_nations.get(target_id, {}) as Dictionary
		var sel_rel: float = float(ai_sel.get("relation_with_player", 0.0))
		var sel_bloc: String = str(ai_sel.get("bloc", "non_aligned"))
		var is_target_neutral: bool = (sel_bloc == "non_aligned")
		var is_ally_or_friendly: bool = (sel_rel >= 15.0 or (state.player_bloc != "non_aligned" and sel_bloc == state.player_bloc))

		if is_ally_or_friendly and not at_war_with_target:
			var reinf_btn: Button = Button.new()
			reinf_btn.name = "SendAlliedReinforcementsButton"
			var in_war_urgent: bool = not BlocAIScript.find_active_ai_war_for(state, target_id).is_empty() or bool(ai_sel.get("under_attack", false))
			reinf_btn.text = "REFORÇO (1 DIV) · +MATERIAIS"
			reinf_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			reinf_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			reinf_btn.clip_text = true
			reinf_btn.custom_minimum_size = Vector2(0, 106)
			reinf_btn.add_theme_font_size_override("font_size", 23)
			UIFxScript.style_secondary(reinf_btn, era, pal["ok"] as Color)
			IconRegistryScript.apply_button_icon(reinf_btn, "star" if in_war_urgent else "shield", pal["ok"] as Color)
			reinf_btn.pressed.connect(func() -> void: send_allied_reinforcements_requested.emit(target_id))
			UIFxScript.bind_button(reinf_btn, _audio_mgr, "click")
			realpolitik_row.add_child(reinf_btn)

			if state.get_active_fronts_count() > 0 and (sel_rel >= 25.0 or (state.player_bloc != "non_aligned" and sel_bloc == state.player_bloc)):
				var def_aid_btn: Button = Button.new()
				def_aid_btn.name = "RequestAlliedDefenseButton"
				def_aid_btn.text = "PEDIR SOCORRO DEFENSIVO"
				def_aid_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
				def_aid_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				def_aid_btn.clip_text = true
				def_aid_btn.custom_minimum_size = Vector2(0, 106)
				def_aid_btn.add_theme_font_size_override("font_size", 23)
				UIFxScript.style_secondary(def_aid_btn, era, era_accent)
				IconRegistryScript.apply_button_icon(def_aid_btn, "megaphone", era_accent)
				def_aid_btn.pressed.connect(func() -> void: request_allied_defense_requested.emit(target_id))
				UIFxScript.bind_button(def_aid_btn, _audio_mgr, "click")
				realpolitik_row.add_child(def_aid_btn)

		if is_target_neutral and not at_war_with_target:
			var sec_btn: Button = Button.new()
			sec_btn.name = "SecretPactButton"
			var already_secret: bool = state.secret_pacts.has(target_id)
			var refused_open: bool = bool(ai_sel.get("refused_open_alliance", false))
			if already_secret:
				sec_btn.text = "ACORDO SECRETO ATIVO"
				sec_btn.disabled = true
			else:
				sec_btn.text = "ACORDO SECRETO · $ 14M"
			sec_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			sec_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sec_btn.clip_text = true
			sec_btn.custom_minimum_size = Vector2(0, 106)
			sec_btn.add_theme_font_size_override("font_size", 24)
			UIFxScript.style_secondary(sec_btn, era, sec_accent)
			IconRegistryScript.apply_button_icon(sec_btn, "check" if already_secret else ("star" if refused_open else "spy"), sec_accent)
			sec_btn.pressed.connect(func() -> void: secret_pact_requested.emit(target_id))
			UIFxScript.bind_button(sec_btn, _audio_mgr, "click")
			realpolitik_row.add_child(sec_btn)

		if not at_war_with_target:
			var war_btn: Button = Button.new()
			war_btn.name = "DeclareWarButton"
			war_btn.text = "INVADIR NEUTRO" if is_target_neutral else "DECLARAR GUERRA"
			war_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			war_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			war_btn.clip_text = true
			war_btn.custom_minimum_size = Vector2(0, 106)
			war_btn.add_theme_font_size_override("font_size", 24)
			UIFxScript.style_secondary(war_btn, era, pal["danger"] as Color)
			IconRegistryScript.apply_button_icon(war_btn, "sword", pal["danger"] as Color)
			war_btn.pressed.connect(func() -> void: declare_war_requested.emit(target_id))
			UIFxScript.bind_button(war_btn, _audio_mgr, "crisis_alert")
			realpolitik_row.add_child(war_btn)

	if state.player_bloc == "non_aligned":
		var sup_level: int = int(state.bloc_alignment_support.get("level", 0))
		var sup_target: String = str(state.bloc_alignment_support.get("target_bloc", ""))
		var hdr_txt: String = "DIPLOMACIA DE BLOCO"
		if sup_level == 1 and not sup_target.is_empty():
			hdr_txt += " · APOIANDO %s" % state.get_bloc_display_name(sup_target, catalog).to_upper()
		_content.add_child(TacticalDividerScript.new().setup(hdr_txt, era, era_accent))

		var bloc_choices: Array[String] = BlocAIScript.get_available_blocs(era, state)
		for b_id: String in bloc_choices:
			var b_col: Color = HollowayThemeScript.get_bloc_color(b_id)
			var members: Array = BlocAIScript.get_bloc_members(state, catalog, b_id)
			var b_card: PanelContainer = PanelContainer.new()
			b_card.name = "BlocRosterCard_%s" % b_id
			b_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 14, b_col, 12))
			_content.add_child(b_card)

			var bv: VBoxContainer = VBoxContainer.new()
			bv.add_theme_constant_override("separation", 8)
			b_card.add_child(bv)

			var b_top: HBoxContainer = HBoxContainer.new()
			b_top.add_theme_constant_override("separation", 10)
			bv.add_child(b_top)

			var swatch: ColorRect = ColorRect.new()
			swatch.name = "BlocColorSwatch_%s" % b_id
			swatch.color = b_col
			swatch.custom_minimum_size = Vector2(26, 26)
			swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b_top.add_child(swatch)

			var verb: String = "ALINHAR" if (sup_level == 1 and sup_target == b_id) else "APOIAR"
			var display_lbl: String = _dynamic_bloc_button_label(state, catalog, b_id)
			var b_name_lbl: Label = Label.new()
			b_name_lbl.text = "%s (%d países)" % [display_lbl, members.size()]
			b_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_name_lbl.add_theme_font_size_override("font_size", 25)
			b_name_lbl.add_theme_color_override("font_color", b_col.lightened(0.28))
			b_top.add_child(b_name_lbl)

			var b_btn: Button = Button.new()
			b_btn.name = "SupportBlocBtn_%s" % b_id
			b_btn.text = verb
			b_btn.custom_minimum_size = Vector2(180, 74)
			b_btn.add_theme_font_size_override("font_size", 24)
			UIFxScript.style_secondary(b_btn, era, b_col)
			IconRegistryScript.apply_button_icon(b_btn, "handshake", b_col.lightened(0.22))
			b_btn.pressed.connect(func() -> void: support_bloc_requested.emit(b_id))
			UIFxScript.bind_button(b_btn, _audio_mgr, "click")
			b_top.add_child(b_btn)

			var m_row: HBoxContainer = HBoxContainer.new()
			m_row.add_theme_constant_override("separation", 8)
			bv.add_child(m_row)

			var member_names: Array[String] = []
			for m_var: Variant in members:
				var m_d: Dictionary = m_var as Dictionary
				var m_cid: String = str(m_d.get("id", ""))
				member_names.append(str(m_d.get("name", m_cid.to_upper())))
				var mf_path: String = str(FLAG_PATHS.get(m_cid, ""))
				if not mf_path.is_empty():
					var mf_tex: Texture2D = ResourceCacheScript.get_texture(mf_path)
					if mf_tex != null:
						var mfr: TextureRect = TextureRect.new()
						mfr.texture = mf_tex
						mfr.custom_minimum_size = Vector2(30, 20)
						mfr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
						mfr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
						mfr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
						m_row.add_child(mfr)

			var m_lbl: Label = Label.new()
			m_lbl.name = "BlocMembersLabel_%s" % b_id
			m_lbl.text = ("Membros: " + ", ".join(PackedStringArray(member_names))) if not member_names.is_empty() else "Membros: Bloco em formação"
			m_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			m_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			m_lbl.add_theme_font_size_override("font_size", 22)
			m_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
			m_row.add_child(m_lbl)

		var neut_btn: Button = Button.new()
		neut_btn.text = "REAFIRMAR NEUTRALIDADE ARMADA · $ 10M (-3 Tensão)"
		neut_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		neut_btn.custom_minimum_size = Vector2(0, 104)
		neut_btn.add_theme_font_size_override("font_size", 25)
		UIFxScript.style_secondary(neut_btn, era, HollowayThemeScript.BLOC_NON_ALIGNED)
		IconRegistryScript.apply_button_icon(neut_btn, "shield", HollowayThemeScript.BLOC_NON_ALIGNED.lightened(0.25))
		neut_btn.pressed.connect(func() -> void: neutrality_requested.emit())
		UIFxScript.bind_button(neut_btn, _audio_mgr, "click")
		_content.add_child(neut_btn)
	else:
		var player_b_col: Color = HollowayThemeScript.get_bloc_color(state.player_bloc)
		var allied_members: Array = BlocAIScript.get_bloc_members(state, catalog, state.player_bloc)
		var allied_names: Array[String] = []
		for am_var: Variant in allied_members:
			allied_names.append(str((am_var as Dictionary).get("name", "")))
		var ally_card: PanelContainer = PanelContainer.new()
		ally_card.name = "PlayerBlocRosterCard"
		ally_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 14, player_b_col, 10))
		_content.add_child(ally_card)
		var ally_row: HBoxContainer = HBoxContainer.new()
		ally_row.add_theme_constant_override("separation", 10)
		ally_card.add_child(ally_row)
		var a_sw: ColorRect = ColorRect.new()
		a_sw.name = "BlocColorSwatch_%s" % state.player_bloc
		a_sw.color = player_b_col
		a_sw.custom_minimum_size = Vector2(24, 24)
		a_sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ally_row.add_child(a_sw)
		var a_lbl: Label = Label.new()
		a_lbl.name = "BlocMembersLabel_%s" % state.player_bloc
		a_lbl.text = "SUA ALIANÇA (%s): %s" % [
			state.get_bloc_display_name(state.player_bloc, catalog),
			", ".join(PackedStringArray(allied_names))
		]
		a_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		a_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		a_lbl.add_theme_font_size_override("font_size", 22)
		a_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
		ally_row.add_child(a_lbl)

	var active_ai_wars: Array = BlocAIScript.get_active_ai_wars(state)
	if not active_ai_wars.is_empty():
		var w_parts: Array[String] = []
		for aw_v: Variant in active_ai_wars:
			var aw_d: Dictionary = aw_v as Dictionary
			w_parts.append("%s (%+.0f%%)" % [str(aw_d.get("name", "")), float(aw_d.get("progress", 0.0))])
		_content.add_child(IconRegistryScript.make_icon_label_row(
			"globe",
			"GUERRAS EM CURSO NO MUNDO: %s" % "  ·  ".join(PackedStringArray(w_parts)),
			pal["warn"] as Color,
			pal["warn"] as Color,
			25,
			22
		))

	var active_fronts: Array = []
	for f_var: Variant in state.fronts:
		var f: Dictionary = f_var as Dictionary
		if str(f.get("status", "")) == "active":
			active_fronts.append(f)

	if not active_fronts.is_empty():
		var allied_def: Dictionary = DiplomacySystemScript.compute_allied_defense_support(state)
		var ally_cnt: int = int(allied_def.get("ally_count", 0))
		var ally_hdr: String = (" · +%d ALIADO(S)" % ally_cnt) if ally_cnt > 0 else ""
		_content.add_child(TacticalDividerScript.new().setup(
			"FRENTES ATIVAS (%d) · RESERVA %d DIV%s" % [active_fronts.size(), state.get_free_divisions(), ally_hdr],
			era,
			pal["danger"] as Color
		))

		for f_var: Variant in active_fronts:
			var front: Dictionary = f_var as Dictionary
			var fid: String = str(front.get("id", ""))
			var is_off: bool = bool(front.get("offensive_launched", false))
			var f_card: PanelContainer = PanelContainer.new()
			f_card.name = "FrontCard_%s" % fid
			f_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, true, 16, (pal["ok"] if is_off else pal["danger"]) as Color, 16, 0.88))
			_content.add_child(f_card)

			var f_vbox: VBoxContainer = VBoxContainer.new()
			f_vbox.add_theme_constant_override("separation", 10)
			f_card.add_child(f_vbox)

			var off_tag: String = "  ·  OFENSIVA EM MARCHA" if is_off else ""
			f_vbox.add_child(IconRegistryScript.make_icon_label_row(
				"offensive" if is_off else "sword",
				"%s · %+.0f%% · %d DIV%s" % [
					str(front.get("name", "Frente")),
					float(front.get("progress", 0.0)),
					int(front.get("player_divisions_assigned", 0)),
					off_tag
				],
				(pal["ok"] if is_off else pal["danger"]) as Color,
				pal["text_primary"] as Color,
				27,
				24,
				mono_f
			))

			var f_btns: HBoxContainer = HBoxContainer.new()
			f_btns.add_theme_constant_override("separation", 10)
			f_vbox.add_child(f_btns)

			var minus_b: Button = Button.new()
			minus_b.text = "−1"
			minus_b.custom_minimum_size = Vector2(92, 92)
			minus_b.add_theme_font_size_override("font_size", 27)
			UIFxScript.style_secondary(minus_b, era, Color(0, 0, 0, 0))
			minus_b.pressed.connect(func() -> void: front_divisions_changed.emit(fid, -1))
			UIFxScript.bind_button(minus_b, _audio_mgr, "click")
			f_btns.add_child(minus_b)

			var plus_b: Button = Button.new()
			plus_b.text = "+1"
			plus_b.custom_minimum_size = Vector2(92, 92)
			plus_b.add_theme_font_size_override("font_size", 27)
			UIFxScript.style_secondary(plus_b, era, era_accent)
			plus_b.pressed.connect(func() -> void: front_divisions_changed.emit(fid, 1))
			UIFxScript.bind_button(plus_b, _audio_mgr, "click")
			f_btns.add_child(plus_b)

			var max_b: Button = Button.new()
			max_b.name = "FrontMaxBtn_%s" % fid
			max_b.text = "MÁX"
			max_b.custom_minimum_size = Vector2(114, 92)
			max_b.add_theme_font_size_override("font_size", 26)
			if disp_f != null:
				max_b.add_theme_font_override("font", disp_f)
			UIFxScript.style_secondary(max_b, era, sec_accent, sec_accent)
			max_b.pressed.connect(func() -> void: front_max_requested.emit(fid))
			UIFxScript.bind_button(max_b, _audio_mgr, "click")
			f_btns.add_child(max_b)

			var off_b: Button = Button.new()
			off_b.name = "LaunchOffensiveBtn_%s" % fid
			off_b.text = "OFENSIVA ATIVA" if is_off else "ENVIAR OFENSIVA"
			off_b.disabled = is_off
			off_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			off_b.custom_minimum_size = Vector2(0, 92)
			off_b.add_theme_font_size_override("font_size", 27)
			if disp_f != null:
				off_b.add_theme_font_override("font", disp_f)
			if is_off:
				UIFxScript.style_secondary(off_b, era, pal["ok"] as Color, pal["ok"] as Color)
				IconRegistryScript.apply_button_icon(off_b, "check", pal["ok"] as Color)
			else:
				UIFxScript.style_primary(off_b, era, pal["danger"] as Color, false, 16, 12, 16)
				IconRegistryScript.apply_button_icon(off_b, "offensive", Color.WHITE)
			off_b.pressed.connect(func() -> void: front_offensive_requested.emit(fid))
			UIFxScript.bind_button(off_b, _audio_mgr, "turn_advance")
			f_btns.add_child(off_b)

	UIFxScript.enable_touch_scroll_passthrough(_content)


static func _dynamic_bloc_button_label(state: RefCounted, catalog: RefCounted, bloc_id: String) -> String:
	match bloc_id:
		"allies":
			return "Aliados"
		"axis":
			return "Eixo"
		"comintern":
			return "Oriental"
		"sovereign_league":
			return "Liga Soberana"
		"pacific_empire":
			return "Pacífico"
		"pole_alpha":
			return "Polo %s" % state.get_pole_leader_name("pole_alpha", catalog)
		"pole_beta":
			return "Polo %s" % state.get_pole_leader_name("pole_beta", catalog)
		_:
			return "Neutro"


static func _stance_pt(stance: String) -> String:
	match stance:
		"allied":
			return "Aliado"
		"friendly":
			return "Amigável"
		"tense":
			return "Tenso"
		"hostile":
			return "Hostil"
		_:
			return "Neutro"
