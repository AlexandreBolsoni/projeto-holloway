class_name CandidacyScreen
extends Control
## Prólogo Eleitoral Tela Cheia + Posse Presidencial em Pop-up/Modal:
## - Barra de Intenção de Voto com GradientProgressBar contínua (24 px, marcador luminoso em 50%).
## - Debates ocupam 100% da área útil com tipografia ampla (34 px título, 28 px descrição).
## - Ao concluir os 5 debates, abre um Pop-up/Modal Tático Centralizado elegante sobre backdrop escurecido!

signal candidacy_finished(final_state: RefCounted)
signal back_requested()
signal help_requested(title: String, items: Array)

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const CandidacySystemScript = preload("res://core/candidacy_system.gd")
const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")
const GradientProgressBarScript = preload("res://scenes/ui/components/gradient_progress_bar.gd")
const TacticalDividerScript = preload("res://scenes/ui/components/tactical_divider.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

const ICON_HELP: String = "res://assets/icons/help.svg"
const ICON_APPROVAL: String = "res://assets/icons/approval.svg"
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

var _safe_margin: MarginContainer
var _content: VBoxContainer
var _poll_bar: GradientProgressBar
var _poll_num_lbl: Label
var _poll_status_lbl: Label
var _body_box: VBoxContainer
var _inauguration_modal_backdrop: ColorRect

var _session: Dictionary = {}
var _catalog: RefCounted
var _audio_mgr: RefCounted


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pal: Dictionary = HollowayThemeScript.get_era_palette(1)

	var bg: ColorRect = ColorRect.new()
	bg.color = pal["base"] as Color
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	add_child(HollowayThemeScript.create_subtle_grain_overlay())

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	_safe_margin = MarginContainer.new()
	_safe_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_safe_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_safe_margin.add_theme_constant_override("margin_left", 24)
	_safe_margin.add_theme_constant_override("margin_right", 24)
	_safe_margin.add_theme_constant_override("margin_top", 26)
	_safe_margin.add_theme_constant_override("margin_bottom", 24)
	scroll.add_child(_safe_margin)

	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 16)
	_safe_margin.add_child(_content)

	# Centered Pop-up Modal Layer for Inauguration ("Eleito com Mandato Forte")
	_inauguration_modal_backdrop = ColorRect.new()
	_inauguration_modal_backdrop.name = "InaugurationModalBackdrop"
	_inauguration_modal_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_inauguration_modal_backdrop.color = Color(0.03, 0.04, 0.06, 0.84)
	_inauguration_modal_backdrop.visible = false
	_inauguration_modal_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_inauguration_modal_backdrop)

	_apply_safe_area()
	resized.connect(_apply_safe_area)


func _apply_safe_area() -> void:
	if _safe_margin == null:
		return
	var vp_h: float = HollowayThemeScript.get_viewport_height_for(self)
	var top_in: int = int(roundf(HollowayThemeScript.get_safe_area_top_inset(vp_h)))
	var bot_in: int = int(roundf(HollowayThemeScript.get_safe_area_bottom_inset(vp_h)))
	_safe_margin.add_theme_constant_override("margin_top", 24 + top_in)
	_safe_margin.add_theme_constant_override("margin_bottom", 22 + bot_in)
	_safe_margin.custom_minimum_size = Vector2(0.0, maxf(0.0, size.y - 4.0))


func start_for_country(
	country_id: String,
	catalog: RefCounted,
	audio_mgr: RefCounted = null,
	custom_seed: int = -1,
	difficulty_mode: String = "medium",
	timeline_mode: String = "historical"
) -> void:
	_catalog = catalog
	_audio_mgr = audio_mgr
	var seed_val: int = custom_seed
	if seed_val <= 0:
		seed_val = int(absi(int(Time.get_ticks_usec()) ^ int(Time.get_unix_time_from_system() * 1000.0)) % 2000000000) + 1001
	_session = CandidacySystemScript.start_candidacy(country_id, catalog, seed_val, true, [], difficulty_mode, timeline_mode)
	_build_shell_once()
	_refresh_view(false)


func _build_shell_once() -> void:
	for child: Node in _content.get_children():
		_content.remove_child(child)
		child.queue_free()

	var pal: Dictionary = HollowayThemeScript.get_era_palette(1)
	var disp_f: Font = HollowayThemeScript.get_font_display(1)
	var mono_f: Font = HollowayThemeScript.get_font_mono()
	var cid: String = str(_session.get("country_id", "bra"))
	var country: Dictionary = _catalog.get_country(cid)

	# Clean Header Row (ZERO heavy square boxes on '←' and '?')
	var hdr_row: HBoxContainer = HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 14)
	_content.add_child(hdr_row)

	var back_btn: Button = Button.new()
	back_btn.text = "←"
	back_btn.custom_minimum_size = Vector2(104, 104)
	back_btn.add_theme_font_size_override("font_size", 38)
	UIFxScript.style_tertiary(back_btn, pal["text_primary"] as Color, 14, 12, 18)
	back_btn.pressed.connect(func() -> void: back_requested.emit())
	UIFxScript.bind_button(back_btn, _audio_mgr, "click")
	hdr_row.add_child(back_btn)

	var title_col: VBoxContainer = VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_col.add_theme_constant_override("separation", 4)
	hdr_row.add_child(title_col)

	var flag_title: HBoxContainer = HBoxContainer.new()
	flag_title.add_theme_constant_override("separation", 12)
	title_col.add_child(flag_title)

	var flag_tex: Texture2D = _load_tex(str(FLAG_PATHS.get(cid, "")))
	if flag_tex != null:
		var fr: TextureRect = TextureRect.new()
		fr.texture = flag_tex
		fr.custom_minimum_size = Vector2(60, 40)
		fr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		flag_title.add_child(fr)

	var t_lbl: Label = Label.new()
	t_lbl.text = "%s · PRÓLOGO ELEITORAL" % str(country.get("name", cid)).to_upper()
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_lbl.clip_text = true
	t_lbl.add_theme_font_size_override("font_size", 42)
	t_lbl.add_theme_color_override("font_color", pal["accent"] as Color)
	if disp_f != null:
		t_lbl.add_theme_font_override("font", disp_f)
	flag_title.add_child(t_lbl)

	var sub_lbl: Label = Label.new()
	var active_scens: Array = _session.get("active_scenarios", []) as Array
	if str(_session.get("timeline_mode", "historical")) == "divergent" and not active_scens.is_empty():
		var scen_titles: Array[String] = []
		for sid_var: Variant in active_scens:
			var s_def: Dictionary = _catalog.get_alt_scenario(str(sid_var))
			if not s_def.is_empty():
				scen_titles.append(str(s_def.get("title", "")))
		sub_lbl.text = "⚡ Linha Divergente 1938: %s · 5 debates adaptativos." % " + ".join(PackedStringArray(scen_titles))
	else:
		sub_lbl.text = "14 dias e 5 debates que calibram sua aprovação e metas do Turno 1."
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_lbl.add_theme_font_size_override("font_size", 26)
	sub_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	title_col.add_child(sub_lbl)

	var help_btn: Button = Button.new()
	help_btn.name = "CandidacyHelpButton"
	help_btn.text = "?"
	help_btn.custom_minimum_size = Vector2(104, 104)
	help_btn.add_theme_font_size_override("font_size", 34)
	UIFxScript.style_tertiary(help_btn, pal["accent"] as Color, 14, 12, 18)
	var htex: Texture2D = _load_tex(ICON_HELP)
	if htex != null:
		help_btn.text = ""
		help_btn.icon = htex
		help_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		help_btn.expand_icon = true
		help_btn.add_theme_color_override("icon_normal_color", pal["accent"] as Color)
	help_btn.pressed.connect(_open_candidacy_help)
	UIFxScript.bind_button(help_btn, _audio_mgr, "click", false)
	hdr_row.add_child(help_btn)

	# Continuous Gradient Polling Card (24 px capsule + luminous 50% marker)
	var poll_card: PanelContainer = PanelContainer.new()
	poll_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(1, false, 22, Color(0, 0, 0, 0), 18))
	_content.add_child(poll_card)

	var pv: VBoxContainer = VBoxContainer.new()
	pv.add_theme_constant_override("separation", 12)
	poll_card.add_child(pv)

	var p_top: HBoxContainer = HBoxContainer.new()
	p_top.add_theme_constant_override("separation", 10)
	pv.add_child(p_top)

	var app_tex: Texture2D = _load_tex(ICON_APPROVAL)
	if app_tex != null:
		var air: TextureRect = TextureRect.new()
		air.texture = app_tex
		air.custom_minimum_size = Vector2(28, 28)
		air.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		air.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		air.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		air.modulate = pal["accent"] as Color
		p_top.add_child(air)

	var p_caption: Label = Label.new()
	p_caption.text = "INTENÇÃO DE VOTO NAS PESQUISAS"
	p_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_caption.add_theme_font_size_override("font_size", 26)
	p_caption.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	if disp_f != null:
		p_caption.add_theme_font_override("font", disp_f)
	p_top.add_child(p_caption)

	_poll_num_lbl = Label.new()
	_poll_num_lbl.add_theme_font_size_override("font_size", 42)
	_poll_num_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
	if mono_f != null:
		_poll_num_lbl.add_theme_font_override("font", mono_f)
	p_top.add_child(_poll_num_lbl)

	_poll_bar = GradientProgressBarScript.new().setup(
		float(_session.get("polling_pct", 48.0)),
		100.0,
		"emerald",
		0.50,
		24.0
	)
	pv.add_child(_poll_bar)

	_poll_status_lbl = Label.new()
	_poll_status_lbl.add_theme_font_size_override("font_size", 25)
	pv.add_child(_poll_status_lbl)

	_body_box = VBoxContainer.new()
	_body_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body_box.add_theme_constant_override("separation", 16)
	_content.add_child(_body_box)


func _refresh_view(animate_poll: bool) -> void:
	var pal: Dictionary = HollowayThemeScript.get_era_palette(1)
	var disp_f: Font = HollowayThemeScript.get_font_display(1)
	var mono_f: Font = HollowayThemeScript.get_font_mono()
	var polling: float = float(_session.get("polling_pct", 50.0))
	var majority: bool = (polling >= 50.0)
	var bar_col: Color = (pal["ok"] if majority else pal["warn"]) as Color

	_poll_num_lbl.text = "%.1f%%" % polling
	_poll_bar.set_gradient_style("emerald" if majority else "amber")
	if animate_poll:
		_poll_bar.animate_to(polling, 0.28)
	else:
		_poll_bar.value = polling

	var proms_cnt: int = (_session.get("promises", []) as Array).size()
	_poll_status_lbl.text = "%s (meta 50%%)  ·  Promessas assumidas: %d" % [
		"✓ Maioria projetada nas urnas" if majority else "⚠ Abaixo de 50% (governo de coalizão)",
		proms_cnt
	]
	_poll_status_lbl.add_theme_color_override("font_color", bar_col)

	for child: Node in _body_box.get_children():
		_body_box.remove_child(child)
		child.queue_free()
	for child: Node in _inauguration_modal_backdrop.get_children():
		_inauguration_modal_backdrop.remove_child(child)
		child.queue_free()

	if bool(_session.get("completed", false)):
		_inauguration_modal_backdrop.visible = true
		_build_campaign_completed_backdrop_note(pal, disp_f)
		_build_inauguration_popup_modal(pal, disp_f, mono_f)
	else:
		_inauguration_modal_backdrop.visible = false
		_build_active_debate(pal, disp_f, mono_f)


func _build_campaign_completed_backdrop_note(pal: Dictionary, disp_f: Font) -> void:
	var note_card: PanelContainer = PanelContainer.new()
	note_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	note_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(1, false, 24, Color(0, 0, 0, 0), 18))
	_body_box.add_child(note_card)

	var center_box: VBoxContainer = VBoxContainer.new()
	center_box.alignment = BoxContainer.ALIGNMENT_CENTER
	center_box.add_theme_constant_override("separation", 10)
	note_card.add_child(center_box)

	var lbl: Label = Label.new()
	lbl.text = "APURAÇÃO ELEITORAL CONCLUÍDA · DIA 14 DE 14"
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 32)
	lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	if disp_f != null:
		lbl.add_theme_font_override("font", disp_f)
	center_box.add_child(lbl)


func _build_active_debate(pal: Dictionary, disp_f: Font, mono_f: Font) -> void:
	var debate: Dictionary = CandidacySystemScript.get_current_debate(_session, _catalog)
	if debate.is_empty():
		return

	var deb_idx: int = int(_session.get("debate_index", 0)) + 1
	var total_deb: int = maxi(1, int(_session.get("total_debates", 5)))
	var day_num: int = int(_session.get("day", 1))
	var is_repercussion: bool = bool(debate.get("is_repercussion", false))
	var vote_mult: float = float(debate.get("vote_multiplier", 1.0))

	var stage_card: PanelContainer = PanelContainer.new()
	var tint_col: Color = (pal["warn"] as Color) if is_repercussion else Color(0, 0, 0, 0)
	stage_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(1, false, 22, tint_col, 18))
	_body_box.add_child(stage_card)

	var sv: VBoxContainer = VBoxContainer.new()
	sv.add_theme_constant_override("separation", 12)
	stage_card.add_child(sv)

	sv.add_child(TacticalDividerScript.new().setup(
		"DIA %d DE 14 · DEBATE %d/%d · %s" % [day_num, deb_idx, total_deb, str(debate.get("pillar_label", "")).to_upper()],
		1,
		pal["accent"] as Color
	))

	if is_repercussion:
		var rep_panel: PanelContainer = PanelContainer.new()
		rep_panel.name = "RepercussionBanner"
		rep_panel.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(1, true, 18, pal["warn"] as Color, 14))
		sv.add_child(rep_panel)

		var rep_vbox: VBoxContainer = VBoxContainer.new()
		rep_vbox.add_theme_constant_override("separation", 6)
		rep_panel.add_child(rep_vbox)

		var rep_hdr: Label = Label.new()
		rep_hdr.text = "⚡ REPERCUSSÃO DA SUA FALA ANTERIOR · IMPACTO %.1f× NAS URNAS" % vote_mult
		rep_hdr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rep_hdr.add_theme_font_size_override("font_size", 26)
		rep_hdr.add_theme_color_override("font_color", pal["warn"] as Color)
		if disp_f != null:
			rep_hdr.add_theme_font_override("font", disp_f)
		rep_vbox.add_child(rep_hdr)

		var rep_body: Label = Label.new()
		rep_body.text = str(debate.get("repercussion_reason", ""))
		rep_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rep_body.add_theme_font_size_override("font_size", 26)
		rep_body.add_theme_color_override("font_color", pal["text_primary"] as Color)
		rep_vbox.add_child(rep_body)

	var d_title: Label = Label.new()
	d_title.text = str(debate.get("title", "")).strip_edges()
	d_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d_title.add_theme_font_size_override("font_size", 38)
	d_title.add_theme_color_override("font_color", pal["text_primary"] as Color)
	if disp_f != null:
		d_title.add_theme_font_override("font", disp_f)
	sv.add_child(d_title)

	var prompt_lbl: Label = Label.new()
	prompt_lbl.text = str(debate.get("prompt", ""))
	prompt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt_lbl.add_theme_font_size_override("font_size", 29)
	prompt_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	sv.add_child(prompt_lbl)

	var hair: ColorRect = ColorRect.new()
	hair.custom_minimum_size = Vector2(0, 1)
	hair.color = Color(1.0, 1.0, 1.0, 0.08)
	sv.add_child(hair)

	var hint_lbl: Label = Label.new()
	hint_lbl.text = "💡 NO GOVERNO: " + str(debate.get("tutorial_hint", ""))
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_lbl.add_theme_font_size_override("font_size", 25)
	hint_lbl.add_theme_color_override("font_color", pal["accent_secondary"] as Color)
	sv.add_child(hint_lbl)

	_body_box.add_child(TacticalDividerScript.new().setup("TOQUE EM UMA DIRETRIZ PARA DEFENDER", 1, pal["text_secondary"] as Color))

	var choices_box: VBoxContainer = VBoxContainer.new()
	choices_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	choices_box.add_theme_constant_override("separation", 16)
	_body_box.add_child(choices_box)

	var choices: Array = debate.get("choices", []) as Array
	for ch_var: Variant in choices:
		var ch: Dictionary = ch_var as Dictionary
		choices_box.add_child(_build_decree_button(ch, vote_mult, pal, disp_f, mono_f))


func _build_decree_button(
	choice: Dictionary,
	vote_mult: float,
	pal: Dictionary,
	disp_f: Font,
	mono_f: Font
) -> PanelContainer:
	var cid: String = str(choice.get("id", ""))
	var v_delta: float = float(choice.get("vote_delta", 0.0))
	var prom_var: Variant = choice.get("promise", null)
	var s_bonus: Dictionary = choice.get("start_bonus", {}) as Dictionary

	var stance_col: Color = pal["accent_secondary"] as Color
	if typeof(prom_var) == TYPE_DICTIONARY:
		stance_col = pal["ok"] as Color
	elif v_delta < 0.0:
		stance_col = pal["accent"] as Color

	var wrapper: PanelContainer = PanelContainer.new()
	wrapper.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wrapper.add_theme_stylebox_override("panel", StyleBoxEmpty.new())

	var btn: Button = Button.new()
	btn.name = "Decree_%s" % cid
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UIFxScript.style_secondary(btn, 1, stance_col, pal["text_primary"] as Color, 0, 0, 16)
	btn.pressed.connect(func() -> void:
		CandidacySystemScript.answer_debate(_session, _catalog, cid)
		_refresh_view(true)
	)
	UIFxScript.bind_button(btn, _audio_mgr, "click")
	wrapper.add_child(btn)

	var content_margin: MarginContainer = MarginContainer.new()
	content_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content_margin.add_theme_constant_override("margin_left", 22)
	content_margin.add_theme_constant_override("margin_right", 22)
	content_margin.add_theme_constant_override("margin_top", 20)
	content_margin.add_theme_constant_override("margin_bottom", 20)
	wrapper.add_child(content_margin)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 16)
	content_margin.add_child(hbox)

	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.alignment = BoxContainer.ALIGNMENT_CENTER
	left_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_col.add_theme_constant_override("separation", 8)
	hbox.add_child(left_col)

	var lbl: Label = Label.new()
	lbl.text = str(choice.get("label", "")).to_upper()
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", 33)
	lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
	if disp_f != null:
		lbl.add_theme_font_override("font", disp_f)
	left_col.add_child(lbl)

	var desc: Label = Label.new()
	desc.text = str(choice.get("description", "")).strip_edges()
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desc.add_theme_font_size_override("font_size", 27)
	desc.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	left_col.add_child(desc)

	if typeof(prom_var) == TYPE_DICTIONARY:
		var prom: Dictionary = prom_var as Dictionary
		var p_lbl: Label = Label.new()
		p_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		p_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p_lbl.text = "📜 COMPROMISSO ATÉ T4: %s" % str(prom.get("title", ""))
		p_lbl.add_theme_font_size_override("font_size", 24)
		p_lbl.add_theme_color_override("font_color", pal["warn"] as Color)
		left_col.add_child(p_lbl)
	elif not s_bonus.is_empty():
		var tags: Array[String] = []
		if float(s_bonus.get("treasury", 0.0)) != 0.0:
			tags.append("%s Caixa T1" % CurrencyFormatterScript.fmt(float(s_bonus["treasury"]), true))
		if float(s_bonus.get("research_points", 0.0)) != 0.0:
			tags.append("%+.0f P&D T1" % float(s_bonus["research_points"]))
		if float(s_bonus.get("health", 0.0)) != 0.0:
			tags.append("%+.0f Saúde T1" % float(s_bonus["health"]))
		if float(s_bonus.get("ore", 0.0)) != 0.0:
			tags.append("%+.0f Minério T1" % float(s_bonus["ore"]))
		if float(s_bonus.get("oil", 0.0)) != 0.0:
			tags.append("%+.0f Petróleo T1" % float(s_bonus["oil"]))
		if float(s_bonus.get("tension_delta", 0.0)) != 0.0:
			tags.append("%+.0f Tensão" % float(s_bonus["tension_delta"]))
		if not tags.is_empty():
			var b_lbl: Label = Label.new()
			b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b_lbl.text = "✦ POSSE IMEDIATA: " + " · ".join(PackedStringArray(tags))
			b_lbl.add_theme_font_size_override("font_size", 24)
			b_lbl.add_theme_color_override("font_color", pal["accent_secondary"] as Color)
			left_col.add_child(b_lbl)

	var right_col: VBoxContainer = VBoxContainer.new()
	right_col.alignment = BoxContainer.ALIGNMENT_CENTER
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_col.add_theme_constant_override("separation", 4)
	hbox.add_child(right_col)

	var v_col: Color = (pal["ok"] if v_delta >= 0.0 else pal["danger"]) as Color
	var v_lbl: Label = Label.new()
	v_lbl.text = ("%+.1f%%" % v_delta) if vote_mult > 1.01 else ("%+.0f%%" % v_delta)
	v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v_lbl.add_theme_font_size_override("font_size", 34)
	v_lbl.add_theme_color_override("font_color", v_col)
	if mono_f != null:
		v_lbl.add_theme_font_override("font", mono_f)
	right_col.add_child(v_lbl)

	var sub_v: Label = Label.new()
	sub_v.text = ("VOTOS %.1f× ▸" % vote_mult) if vote_mult > 1.01 else "VOTOS  ▸"
	sub_v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sub_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_v.add_theme_font_size_override("font_size", 23)
	sub_v.add_theme_color_override("font_color", pal["accent"] as Color)
	if disp_f != null:
		sub_v.add_theme_font_override("font", disp_f)
	right_col.add_child(sub_v)

	return wrapper


func _build_inauguration_popup_modal(pal: Dictionary, disp_f: Font, mono_f: Font) -> void:
	var preview_state: RefCounted = CandidacySystemScript.finalize_into_game_state(_session, _catalog, 193801)
	var polling: float = float(_session.get("polling_pct", 50.0))
	var majority: bool = (polling >= 50.0)

	var modal_margin: MarginContainer = MarginContainer.new()
	modal_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var vp_h: float = HollowayThemeScript.get_viewport_height_for(self)
	var top_in: int = int(roundf(HollowayThemeScript.get_safe_area_top_inset(vp_h)))
	var bot_in: int = int(roundf(HollowayThemeScript.get_safe_area_bottom_inset(vp_h)))
	modal_margin.add_theme_constant_override("margin_left", 28)
	modal_margin.add_theme_constant_override("margin_right", 28)
	modal_margin.add_theme_constant_override("margin_top", 44 + top_in)
	modal_margin.add_theme_constant_override("margin_bottom", 40 + bot_in)
	_inauguration_modal_backdrop.add_child(modal_margin)

	var vcenter: VBoxContainer = VBoxContainer.new()
	vcenter.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vcenter.alignment = BoxContainer.ALIGNMENT_CENTER
	modal_margin.add_child(vcenter)

	var modal_card: PanelContainer = PanelContainer.new()
	modal_card.name = "InaugurationModalCard"
	modal_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(1, 22, 28, 28, 0.96, pal["accent"] as Color))
	vcenter.add_child(modal_card)

	var sv: VBoxContainer = VBoxContainer.new()
	sv.add_theme_constant_override("separation", 18)
	modal_card.add_child(sv)

	var kicker: Label = Label.new()
	kicker.text = "CERIMÔNIA DE POSSE · JANEIRO DE 1938"
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	kicker.add_theme_font_size_override("font_size", 24)
	kicker.add_theme_color_override("font_color", pal["accent"] as Color)
	if mono_f != null:
		kicker.add_theme_font_override("font", mono_f)
	sv.add_child(kicker)

	var res_title: Label = Label.new()
	res_title.text = "★ ELEITO COM MANDATO FORTE (%.1f%%)" % polling if majority else "MANDATO DE COALIZÃO FORMADO (%.1f%%)" % polling
	res_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	res_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	res_title.add_theme_font_size_override("font_size", 40)
	res_title.add_theme_color_override("font_color", (pal["ok"] if majority else pal["warn"]) as Color)
	if disp_f != null:
		res_title.add_theme_font_override("font", disp_f)
	sv.add_child(res_title)

	var mandate_bar: Control = GradientProgressBarScript.new().setup(polling, 100.0, "emerald" if majority else "amber", 0.50, 22.0)
	sv.add_child(mandate_bar)

	# Clean 2x2 Starting State Readout Grid inside Modal
	var metrics_grid: GridContainer = GridContainer.new()
	metrics_grid.columns = 2
	metrics_grid.add_theme_constant_override("h_separation", 14)
	metrics_grid.add_theme_constant_override("v_separation", 14)
	sv.add_child(metrics_grid)

	metrics_grid.add_child(_make_modal_stat_box("APROVAÇÃO INICIAL", "%.1f%%" % float(preview_state.nation.get("approval", 60.0)), pal["ok"] as Color, mono_f))
	metrics_grid.add_child(_make_modal_stat_box("CAIXA DO TESOURO", CurrencyFormatterScript.fmt(float(preview_state.nation.get("treasury", 100.0))), pal["accent"] as Color, mono_f))
	metrics_grid.add_child(_make_modal_stat_box("PONTOS DE P&D", "%.0f" % float(preview_state.nation.get("research_points", 20.0)), pal["accent_secondary"] as Color, mono_f))
	metrics_grid.add_child(_make_modal_stat_box(
		"ORÇAMENTO T1",
		"D%d · I%d · S%d · C%d%%" % [
			int(preview_state.budget.get("defense", 25)),
			int(preview_state.budget.get("industry", 25)),
			int(preview_state.budget.get("health", 25)),
			int(preview_state.budget.get("science", 25))
		],
		pal["text_primary"] as Color,
		mono_f
	))

	var proms: Array = preview_state.campaign_promises
	sv.add_child(TacticalDividerScript.new().setup("COMPROMISSOS ATÉ O TURNO 4 (%d)" % proms.size(), 1, pal["accent"] as Color))

	var prom_scroll: ScrollContainer = ScrollContainer.new()
	prom_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	prom_scroll.custom_minimum_size = Vector2(0, mini(260, maxi(88, proms.size() * 78)))
	sv.add_child(prom_scroll)

	var prom_list: VBoxContainer = VBoxContainer.new()
	prom_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prom_list.add_theme_constant_override("separation", 10)
	prom_scroll.add_child(prom_list)

	if proms.is_empty():
		var none_lbl: Label = Label.new()
		none_lbl.text = "• Nenhuma promessa vinculante assumida — liberdade total de gestão."
		none_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none_lbl.add_theme_font_size_override("font_size", 27)
		none_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
		prom_list.add_child(none_lbl)
	else:
		for p_var: Variant in proms:
			var p: Dictionary = p_var as Dictionary
			var pl: Label = Label.new()
			pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			pl.text = "• %s (+8%% Aprov., +$ 20M | quebra: -10%% Aprov.)" % str(p.get("title", ""))
			pl.add_theme_font_size_override("font_size", 27)
			pl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
			prom_list.add_child(pl)

	var start_btn: Button = Button.new()
	start_btn.name = "StartMandateButton"
	start_btn.text = "ASSUMIR GOVERNO · INICIAR TURNO 1 (1938 T1)  ▶"
	start_btn.custom_minimum_size = Vector2(0, 128)
	start_btn.add_theme_font_size_override("font_size", 30)
	if disp_f != null:
		start_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_primary(start_btn, 1, Color(0, 0, 0, 0), true, 24, 18, 16)
	start_btn.pressed.connect(func() -> void:
		if _audio_mgr != null:
			_audio_mgr.call("play_sfx", "turn_advance")
		candidacy_finished.emit(preview_state)
	)
	UIFxScript.bind_button(start_btn, _audio_mgr, "turn_advance")
	sv.add_child(start_btn)


func _make_modal_stat_box(caption: String, val_txt: String, val_col: Color, mono_f: Font) -> PanelContainer:
	var box: PanelContainer = PanelContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(1, true, 16, Color(0, 0, 0, 0), 14))

	var vb: VBoxContainer = VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	box.add_child(vb)

	var cap: Label = Label.new()
	cap.text = caption
	cap.add_theme_font_size_override("font_size", 23)
	cap.add_theme_color_override("font_color", HollowayThemeScript.TEXT_MUTED)
	vb.add_child(cap)

	var v: Label = Label.new()
	v.text = val_txt
	v.add_theme_font_size_override("font_size", 31)
	v.add_theme_color_override("font_color", val_col)
	if mono_f != null:
		v.add_theme_font_override("font", mono_f)
	vb.add_child(v)

	return box


func _open_candidacy_help() -> void:
	help_requested.emit("COMO FUNCIONA O PRÓLOGO ELEITORAL", [
		{
			"title": "Diretrizes de Campanha & Repercussão (1.5×)",
			"color": HollowayThemeScript.ACCENT_PRIMARY,
			"body": "Toque diretamente sobre a diretriz desejada. Escolhas fortes disparam repercussão imediata no debate seguinte com impacto 1.5× nas urnas."
		}
	])


static func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null
