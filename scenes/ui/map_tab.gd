class_name MapTab
extends PanelContainer
## Gaveta Flutuante Translúcida do País sobre o Mapa Edge-to-Edge:
## - Cantos arredondados 20px, superfície de vidro escuro (alpha 0.91) e tipografia mobile legível (>= 24px).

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
signal front_divisions_changed(front_id: String, delta: int)
signal zoom_requested(delta_dist: float)
signal recenter_requested()
signal collapse_toggled(collapsed: bool)
signal help_requested(title: String, items: Array)

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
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
var _outer_vbox: VBoxContainer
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
	var disp_f: Font = HollowayThemeScript.get_font_display(1)
	add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(1, 20, 20, 18, 0.91))

	_outer_vbox = VBoxContainer.new()
	_outer_vbox.add_theme_constant_override("separation", 12)
	add_child(_outer_vbox)

	_header_row = HBoxContainer.new()
	_header_row.add_theme_constant_override("separation", 8)
	_outer_vbox.add_child(_header_row)

	_flag_rect = TextureRect.new()
	_flag_rect.custom_minimum_size = Vector2(46, 30)
	_flag_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_flag_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_flag_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_header_row.add_child(_flag_rect)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", 32)
	_title_lbl.clip_text = true
	if disp_f != null:
		_title_lbl.add_theme_font_override("font", disp_f)
	_header_row.add_child(_title_lbl)

	var recenter_btn: Button = _make_hdr_tool_btn("◎", "Centralizar na sua nação")
	recenter_btn.pressed.connect(func() -> void: recenter_requested.emit())
	_header_row.add_child(recenter_btn)

	var z_in: Button = _make_hdr_tool_btn("+", "Aproximar mapa")
	z_in.pressed.connect(func() -> void: zoom_requested.emit(-1.5))
	_header_row.add_child(z_in)

	var z_out: Button = _make_hdr_tool_btn("−", "Afastar mapa")
	z_out.pressed.connect(func() -> void: zoom_requested.emit(1.5))
	_header_row.add_child(z_out)

	_collapse_btn = _make_hdr_tool_btn("▾", "Recolher gaveta")
	_collapse_btn.pressed.connect(_on_toggle_collapse)
	_header_row.add_child(_collapse_btn)

	_help_btn = Button.new()
	_help_btn.name = "MapHelpButton"
	_help_btn.text = "?"
	_help_btn.custom_minimum_size = Vector2(68, 64)
	_help_btn.add_theme_font_size_override("font_size", 26)
	UIFxScript.style_tertiary(_help_btn, HollowayThemeScript.ACCENT_PRIMARY, 10, 8, 14)
	if ResourceLoader.exists(ICON_HELP):
		_help_btn.text = ""
		_help_btn.icon = load(ICON_HELP) as Texture2D
		_help_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_help_btn.expand_icon = true
		_help_btn.add_theme_color_override("icon_normal_color", HollowayThemeScript.ACCENT_PRIMARY)
	_help_btn.pressed.connect(func() -> void: help_requested.emit("map", []))
	UIFxScript.bind_button(_help_btn, null, "click", false)
	_header_row.add_child(_help_btn)

	var hair: ColorRect = ColorRect.new()
	hair.custom_minimum_size = Vector2(0, 1)
	hair.color = Color(1.0, 1.0, 1.0, 0.08)
	_outer_vbox.add_child(hair)

	_body_scroll = ScrollContainer.new()
	_body_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_outer_vbox.add_child(_body_scroll)

	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 12)
	_body_scroll.add_child(_content)

	_feedback_lbl = Label.new()
	_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_lbl.add_theme_font_size_override("font_size", 25)
	_feedback_lbl.add_theme_color_override("font_color", HollowayThemeScript.ACCENT_HOVER)
	_feedback_lbl.visible = false
	_content.add_child(_feedback_lbl)


func _make_hdr_tool_btn(symbol: String, tip: String) -> Button:
	var b: Button = Button.new()
	b.text = symbol
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(64, 64)
	b.add_theme_font_size_override("font_size", 28)
	UIFxScript.style_tertiary(b, HollowayThemeScript.TEXT_SECONDARY, 10, 8, 14)
	UIFxScript.bind_button(b, null, "click", false)
	return b


func _on_toggle_collapse() -> void:
	is_collapsed = not is_collapsed
	_body_scroll.visible = not is_collapsed
	_collapse_btn.text = "▴" if is_collapsed else "▾"
	collapse_toggled.emit(is_collapsed)


func apply_responsive_height(stage_height: float) -> void:
	if is_collapsed:
		custom_minimum_size = Vector2(0, 100)
	else:
		var target_h: float = clampf(stage_height * 0.34, 300.0, 460.0)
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

	add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(era, 20, 20, 18, 0.91))
	if _help_btn != null:
		_help_btn.add_theme_color_override("icon_normal_color", era_accent)

	var target_id: String = selected_country_id if not selected_country_id.is_empty() else state.player_country_id
	var country: Dictionary = catalog.get_country(target_id)
	var is_player: bool = (target_id == state.player_country_id)

	var fpath: String = str(FLAG_PATHS.get(target_id, ""))
	if not fpath.is_empty() and ResourceLoader.exists(fpath):
		_flag_rect.texture = load(fpath) as Texture2D

	var bloc_id: String = state.player_bloc if is_player else str((state.ai_nations.get(target_id, country) as Dictionary).get("bloc", "non_aligned"))
	_title_lbl.text = "%s · %s" % [str(country.get("name", target_id)).to_upper(), state.get_bloc_display_name(bloc_id, catalog).to_upper()]
	_title_lbl.add_theme_color_override("font_color", era_accent if is_player else (pal["text_primary"] as Color))
	if disp_f != null:
		_title_lbl.add_theme_font_override("font", disp_f)

	var has_active_mission: bool = (typeof(state.active_diplomatic_mission) == TYPE_DICTIONARY)
	if has_active_mission:
		var m: Dictionary = state.active_diplomatic_mission as Dictionary
		var m_card: PanelContainer = PanelContainer.new()
		m_card.name = "ActiveDiplomacyBanner"
		m_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, true, 16, era_accent, 14))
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
		m_lbl.add_theme_font_size_override("font_size", 24)
		m_lbl.add_theme_color_override("font_color", era_accent)
		if mono_f != null:
			m_lbl.add_theme_font_override("font", mono_f)
		m_hbox.add_child(m_lbl)

		var cancel_m_btn: Button = Button.new()
		cancel_m_btn.name = "CancelMissionButton"
		cancel_m_btn.text = "CANCELAR"
		cancel_m_btn.custom_minimum_size = Vector2(148, 84)
		cancel_m_btn.add_theme_font_size_override("font_size", 23)
		UIFxScript.style_tertiary(cancel_m_btn, pal["danger"] as Color, 12, 10, 12)
		cancel_m_btn.pressed.connect(func() -> void: cancel_diplomatic_mission_requested.emit())
		UIFxScript.bind_button(cancel_m_btn, _audio_mgr, "click")
		m_hbox.add_child(cancel_m_btn)

	var res_out: Dictionary = country.get("resource_output", {}) as Dictionary
	var info: Label = Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_font_size_override("font_size", 26)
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
		var secret_tag: String = "  ·  🕵 Acordo Secreto" if state.secret_pacts.has(target_id) else ""
		var active_ai_war: Dictionary = BlocAIScript.find_active_ai_war_for(state, target_id)
		var war_tag: String = ""
		if not active_ai_war.is_empty():
			war_tag = "  ·  ⚔ Em guerra (%s)" % str(active_ai_war.get("name", ""))
		elif bool(ai.get("under_attack", false)):
			war_tag = "  ·  ⚠ Sob ataque"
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
	actions_row.add_theme_constant_override("separation", 10)
	_content.add_child(actions_row)

	var mob_btn: Button = Button.new()
	mob_btn.name = "MobilizeDivisionButton"
	mob_btn.text = "RECRUTAR +1 DIVISÃO · $ 20M\n+Defesa nas Frentes"
	mob_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	mob_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mob_btn.custom_minimum_size = Vector2(0, 112)
	mob_btn.add_theme_font_size_override("font_size", 24)
	UIFxScript.style_secondary(mob_btn, era, era_accent)
	mob_btn.pressed.connect(func() -> void: mobilize_requested.emit())
	UIFxScript.bind_button(mob_btn, _audio_mgr, "click")
	actions_row.add_child(mob_btn)

	if not is_player:
		var at_war_with_target: bool = DiplomacySystemScript.has_active_front_against(state, target_id)

		var dip_btn: Button = Button.new()
		dip_btn.name = "DiplomacyMissionButton"
		dip_btn.text = "CÚPULA EM CURSO..." if has_active_mission else "MISSÃO DIPLOMÁTICA · $ 12M\nIda & Volta (2–4 Rodadas)"
		dip_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		dip_btn.disabled = has_active_mission or at_war_with_target
		dip_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dip_btn.custom_minimum_size = Vector2(0, 112)
		dip_btn.add_theme_font_size_override("font_size", 24)
		UIFxScript.style_secondary(dip_btn, era, sec_accent)
		dip_btn.pressed.connect(func() -> void: diplomacy_requested.emit(target_id))
		UIFxScript.bind_button(dip_btn, _audio_mgr, "click")
		actions_row.add_child(dip_btn)

		if era >= 2:
			var spy_btn: Button = Button.new()
			spy_btn.text = "ESPIONAGEM\n$ 16M"
			spy_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			spy_btn.custom_minimum_size = Vector2(180, 112)
			spy_btn.add_theme_font_size_override("font_size", 24)
			UIFxScript.style_secondary(spy_btn, era, HollowayThemeScript.STATUS_INTEL)
			spy_btn.pressed.connect(func() -> void: espionage_requested.emit(target_id))
			UIFxScript.bind_button(spy_btn, _audio_mgr, "click")
			actions_row.add_child(spy_btn)

		var realpolitik_row: HBoxContainer = HBoxContainer.new()
		realpolitik_row.add_theme_constant_override("separation", 10)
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
			reinf_btn.text = ("★ ENVIAR REFORÇO (1 DIV) · +MATERIAIS" if in_war_urgent else "🛡 ENVIAR REFORÇO (1 DIV) · +MATERIAIS")
			reinf_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			reinf_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			reinf_btn.custom_minimum_size = Vector2(0, 108)
			reinf_btn.add_theme_font_size_override("font_size", 23)
			UIFxScript.style_secondary(reinf_btn, era, pal["ok"] as Color)
			reinf_btn.pressed.connect(func() -> void: send_allied_reinforcements_requested.emit(target_id))
			UIFxScript.bind_button(reinf_btn, _audio_mgr, "click")
			realpolitik_row.add_child(reinf_btn)

			if state.get_active_fronts_count() > 0 and (sel_rel >= 25.0 or (state.player_bloc != "non_aligned" and sel_bloc == state.player_bloc)):
				var def_aid_btn: Button = Button.new()
				def_aid_btn.name = "RequestAlliedDefenseButton"
				def_aid_btn.text = "📣 PEDIR SOCORRO DEFENSIVO"
				def_aid_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
				def_aid_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				def_aid_btn.custom_minimum_size = Vector2(0, 108)
				def_aid_btn.add_theme_font_size_override("font_size", 23)
				UIFxScript.style_secondary(def_aid_btn, era, era_accent)
				def_aid_btn.pressed.connect(func() -> void: request_allied_defense_requested.emit(target_id))
				UIFxScript.bind_button(def_aid_btn, _audio_mgr, "click")
				realpolitik_row.add_child(def_aid_btn)

		if is_target_neutral and not at_war_with_target:
			var sec_btn: Button = Button.new()
			sec_btn.name = "SecretPactButton"
			var already_secret: bool = state.secret_pacts.has(target_id)
			var refused_open: bool = bool(ai_sel.get("refused_open_alliance", false))
			if already_secret:
				sec_btn.text = "✓ ACORDO SECRETO ATIVO"
				sec_btn.disabled = true
			else:
				sec_btn.text = ("★ ACORDO SECRETO · $ 14M" if refused_open else "🕵 ACORDO SECRETO · $ 14M")
			sec_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			sec_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			sec_btn.custom_minimum_size = Vector2(0, 108)
			sec_btn.add_theme_font_size_override("font_size", 24)
			UIFxScript.style_secondary(sec_btn, era, sec_accent)
			sec_btn.pressed.connect(func() -> void: secret_pact_requested.emit(target_id))
			UIFxScript.bind_button(sec_btn, _audio_mgr, "click")
			realpolitik_row.add_child(sec_btn)

		if not at_war_with_target:
			var war_btn: Button = Button.new()
			war_btn.name = "DeclareWarButton"
			war_btn.text = "⚔ INVADIR NEUTRO" if is_target_neutral else "⚔ DECLARAR GUERRA"
			war_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			war_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			war_btn.custom_minimum_size = Vector2(0, 108)
			war_btn.add_theme_font_size_override("font_size", 24)
			UIFxScript.style_secondary(war_btn, era, pal["danger"] as Color)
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

		var bloc_row: HBoxContainer = HBoxContainer.new()
		bloc_row.add_theme_constant_override("separation", 10)
		_content.add_child(bloc_row)

		var bloc_choices: Array[String] = BlocAIScript.get_available_blocs(era, state)
		for b_id: String in bloc_choices:
			var b_btn: Button = Button.new()
			var verb: String = "ALINHAR" if (sup_level == 1 and sup_target == b_id) else "APOIAR"
			var display_lbl: String = _dynamic_bloc_button_label(state, catalog, b_id)
			b_btn.text = "%s\n%s" % [verb, display_lbl]
			b_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_btn.custom_minimum_size = Vector2(0, 108)
			b_btn.add_theme_font_size_override("font_size", 24)
			UIFxScript.style_secondary(b_btn, era, HollowayThemeScript.get_bloc_color(b_id))
			b_btn.pressed.connect(func() -> void: support_bloc_requested.emit(b_id))
			UIFxScript.bind_button(b_btn, _audio_mgr, "click")
			bloc_row.add_child(b_btn)

		var neut_btn: Button = Button.new()
		neut_btn.text = "REAFIRMAR NEUTRALIDADE ARMADA · $ 10M (-3 Tensão)"
		neut_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		neut_btn.custom_minimum_size = Vector2(0, 104)
		neut_btn.add_theme_font_size_override("font_size", 24)
		UIFxScript.style_secondary(neut_btn, era, HollowayThemeScript.BLOC_NON_ALIGNED)
		neut_btn.pressed.connect(func() -> void: neutrality_requested.emit())
		UIFxScript.bind_button(neut_btn, _audio_mgr, "click")
		_content.add_child(neut_btn)

	var active_ai_wars: Array = BlocAIScript.get_active_ai_wars(state)
	if not active_ai_wars.is_empty():
		var w_parts: Array[String] = []
		for aw_v: Variant in active_ai_wars:
			var aw_d: Dictionary = aw_v as Dictionary
			w_parts.append("%s (%+.0f%%)" % [str(aw_d.get("name", "")), float(aw_d.get("progress", 0.0))])
		var w_lbl: Label = Label.new()
		w_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		w_lbl.text = "🌍 GUERRAS EM CURSO NO MUNDO: %s" % "  ·  ".join(PackedStringArray(w_parts))
		w_lbl.add_theme_font_size_override("font_size", 23)
		w_lbl.add_theme_color_override("font_color", pal["warn"] as Color)
		_content.add_child(w_lbl)

	var active_fronts: Array = []
	for f_var: Variant in state.fronts:
		var f: Dictionary = f_var as Dictionary
		if str(f.get("status", "")) == "active":
			active_fronts.append(f)

	if not active_fronts.is_empty():
		var allied_def: Dictionary = DiplomacySystemScript.compute_allied_defense_support(state)
		var ally_cnt: int = int(allied_def.get("ally_count", 0))
		var ally_hdr: String = (" · 🛡 +%d ALIADO(S)" % ally_cnt) if ally_cnt > 0 else ""
		_content.add_child(TacticalDividerScript.new().setup(
			"FRENTES ATIVAS (%d) · RESERVA %d DIV%s" % [active_fronts.size(), state.get_free_divisions(), ally_hdr],
			era,
			pal["danger"] as Color
		))

		for f_var: Variant in active_fronts:
			var front: Dictionary = f_var as Dictionary
			var fid: String = str(front.get("id", ""))
			var f_row: HBoxContainer = HBoxContainer.new()
			f_row.add_theme_constant_override("separation", 10)
			_content.add_child(f_row)

			var f_lbl: Label = Label.new()
			f_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			f_lbl.text = "%s · %+.0f%% · %d DIV" % [
				str(front.get("name", "Frente")),
				float(front.get("progress", 0.0)),
				int(front.get("player_divisions_assigned", 0))
			]
			f_lbl.add_theme_font_size_override("font_size", 25)
			if mono_f != null:
				f_lbl.add_theme_font_override("font", mono_f)
			f_row.add_child(f_lbl)

			var minus_b: Button = Button.new()
			minus_b.text = "−1"
			minus_b.custom_minimum_size = Vector2(92, 88)
			minus_b.add_theme_font_size_override("font_size", 25)
			UIFxScript.style_secondary(minus_b, era, HollowayThemeScript.BORDER_TECH)
			minus_b.pressed.connect(func() -> void: front_divisions_changed.emit(fid, -1))
			UIFxScript.bind_button(minus_b, _audio_mgr, "click")
			f_row.add_child(minus_b)

			var plus_b: Button = Button.new()
			plus_b.text = "+1"
			plus_b.custom_minimum_size = Vector2(92, 88)
			plus_b.add_theme_font_size_override("font_size", 25)
			UIFxScript.style_secondary(plus_b, era, era_accent)
			plus_b.pressed.connect(func() -> void: front_divisions_changed.emit(fid, 1))
			UIFxScript.bind_button(plus_b, _audio_mgr, "click")
			f_row.add_child(plus_b)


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
