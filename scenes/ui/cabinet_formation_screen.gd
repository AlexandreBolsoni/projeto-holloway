class_name CabinetFormationScreen
extends Control
## Tela de Montagem do Gabinete de Estado Pós-Eleição:
## - Exibida logo após vencer a eleição, permitindo escolher ativamente os ministros das 4 pastas.
## - Apresenta dossiê completo por candidato (formação, competência, lealdade, engajamento, prós,
##   contras) e análise contextual comparada à pressão política e tensão dos outros países.

signal cabinet_confirmed(final_state: RefCounted)

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const IconRegistryScript = preload("res://scenes/theme/icon_registry.gd")
const ResourceCacheScript = preload("res://core/resource_cache.gd")
const CabinetSystemScript = preload("res://core/cabinet_system.gd")
const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")
const TacticalDividerScript = preload("res://scenes/ui/components/tactical_divider.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

const MINISTRIES: Array = [
	{"id": "defense", "label": "DEFESA", "icon": "defense", "noun": "Força Militar"},
	{"id": "economy", "label": "ECONOMIA", "icon": "economy", "noun": "Indústria & Receita"},
	{"id": "health", "label": "SAÚDE", "icon": "health", "noun": "Saúde & Saneamento"},
	{"id": "science", "label": "CIÊNCIA", "icon": "science", "noun": "Pesquisa & P&D"}
]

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

var _bg_rect: ColorRect
var _safe_margin: MarginContainer
var _scroll: ScrollContainer
var _content: VBoxContainer
var _confirm_btn: Button

var _state_ref: RefCounted
var _catalog_ref: RefCounted
var _audio_mgr: RefCounted
var _active_ministry: String = "defense"
var _selections: Dictionary = {"defense": "", "economy": "", "health": "", "science": ""}
var _free_mode_2026: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false

	var pal: Dictionary = HollowayThemeScript.get_era_palette(1)
	_bg_rect = ColorRect.new()
	_bg_rect.color = pal["base"] as Color
	_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg_rect)
	add_child(HollowayThemeScript.create_subtle_grain_overlay())

	_safe_margin = MarginContainer.new()
	_safe_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_safe_margin.add_theme_constant_override("margin_left", 24)
	_safe_margin.add_theme_constant_override("margin_right", 24)
	_safe_margin.add_theme_constant_override("margin_top", 28)
	_safe_margin.add_theme_constant_override("margin_bottom", 24)
	add_child(_safe_margin)

	var outer: VBoxContainer = VBoxContainer.new()
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 14)
	_safe_margin.add_child(outer)

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UIFxScript.configure_mobile_scroll(_scroll, 14)
	outer.add_child(_scroll)

	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 14)
	_scroll.add_child(_content)

	_confirm_btn = Button.new()
	_confirm_btn.name = "ConfirmCabinetFormationButton"
	_confirm_btn.custom_minimum_size = Vector2(0, 128)
	_confirm_btn.add_theme_font_size_override("font_size", 30)
	_confirm_btn.pressed.connect(_on_confirm_pressed)
	outer.add_child(_confirm_btn)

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


func start_for_state(campaign_state: RefCounted, catalog: RefCounted, audio_mgr: RefCounted = null, free_mode_2026: bool = false) -> void:
	_state_ref = campaign_state
	_catalog_ref = catalog
	_audio_mgr = audio_mgr
	_free_mode_2026 = free_mode_2026
	_active_ministry = "defense"
	_selections = {"defense": "", "economy": "", "health": "", "science": ""}
	_rebuild_ui()


func select_recommended_for_all() -> void:
	if _state_ref == null or _catalog_ref == null:
		return
	for m_var: Variant in MINISTRIES:
		var m_id: String = str((m_var as Dictionary)["id"])
		var best_id: String = ""
		var best_score: int = -1
		for raw_c: Variant in _catalog_ref.get_ministers_by_ministry(m_id):
			var cid: String = str((raw_c as Dictionary).get("id", ""))
			var cand: Dictionary = _catalog_ref.get_minister_for_era(cid, _state_ref.era)
			var fit: Dictionary = CabinetSystemScript.evaluate_candidate_fit(_state_ref, _catalog_ref, cand)
			var sc: int = int(fit.get("fit_score", 0))
			if sc > best_score:
				best_score = sc
				best_id = cid
		_selections[m_id] = best_id
	_rebuild_ui()


func get_selected_count() -> int:
	var c: int = 0
	for m_id: String in ["defense", "economy", "health", "science"]:
		if not str(_selections.get(m_id, "")).is_empty():
			c += 1
	return c


func _rebuild_ui() -> void:
	for child: Node in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	if _state_ref == null or _catalog_ref == null:
		return

	var era: int = 3 if _free_mode_2026 else _state_ref.era
	var pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	if _bg_rect != null:
		_bg_rect.color = pal["base"] as Color
	var accent: Color = pal["accent"] as Color
	var sec_acc: Color = pal["accent_secondary"] as Color
	var ok_col: Color = pal["ok"] as Color
	var warn_col: Color = pal["warn"] as Color
	var dng_col: Color = pal["danger"] as Color
	var disp_f: Font = HollowayThemeScript.get_font_display(era)
	var mono_f: Font = HollowayThemeScript.get_font_mono()
	var country: Dictionary = _catalog_ref.get_country(_state_ref.player_country_id)

	# 1. Header with Flag & Title
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 14)
	_content.add_child(hdr)

	var ftex: Texture2D = ResourceCacheScript.get_texture(str(FLAG_PATHS.get(_state_ref.player_country_id, "")))
	if ftex != null:
		var fr: TextureRect = TextureRect.new()
		fr.texture = ftex
		fr.custom_minimum_size = Vector2(64, 42)
		fr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hdr.add_child(fr)

	var title_v: VBoxContainer = VBoxContainer.new()
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_v.add_theme_constant_override("separation", 4)
	hdr.add_child(title_v)

	var title_lbl: Label = Label.new()
	title_lbl.text = "%s · FORMAÇÃO DO GABINETE" % str(country.get("name", "")).to_upper()
	title_lbl.add_theme_font_size_override("font_size", 40)
	title_lbl.add_theme_color_override("font_color", accent)
	if disp_f != null:
		title_lbl.add_theme_font_override("font", disp_f)
	title_v.add_child(title_lbl)

	var sub_lbl: Label = Label.new()
	sub_lbl.text = "Escolha seus 4 ministros de posse gratuitamente analisando formação, prós, contras e a pressão política externa."
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub_lbl.add_theme_font_size_override("font_size", 25)
	sub_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	title_v.add_child(sub_lbl)

	# 2. Global Geopolitical Context Panel
	var ctx: Dictionary = CabinetSystemScript.analyze_global_context(_state_ref, _catalog_ref)
	var ctx_card: PanelContainer = PanelContainer.new()
	ctx_card.name = "GlobalContextPanel"
	ctx_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, true, 18, sec_acc, 16))
	_content.add_child(ctx_card)

	var ctx_v: VBoxContainer = VBoxContainer.new()
	ctx_v.add_theme_constant_override("separation", 8)
	ctx_card.add_child(ctx_v)

	ctx_v.add_child(IconRegistryScript.make_icon_label_row(
		"globe",
		"ANÁLISE DO ÂMBITO GERAL · PRESSÃO POLÍTICA: %s" % str(ctx.get("pressure_label", "MODERADA")),
		sec_acc,
		sec_acc,
		26,
		22,
		disp_f
	))

	var ctx_body: Label = Label.new()
	ctx_body.text = str(ctx.get("summary_pt", ""))
	ctx_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ctx_body.add_theme_font_size_override("font_size", 25)
	ctx_body.add_theme_color_override("font_color", pal["text_primary"] as Color)
	ctx_v.add_child(ctx_body)

	var rec_btn: Button = Button.new()
	rec_btn.name = "AutoPickRecommendedCabinetButton"
	rec_btn.text = "SELECIONAR RECOMENDADOS PARA ESTE CENÁRIO"
	rec_btn.custom_minimum_size = Vector2(0, 88)
	rec_btn.add_theme_font_size_override("font_size", 24)
	if disp_f != null:
		rec_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_secondary(rec_btn, era, sec_acc, sec_acc, 14, 10, 14)
	IconRegistryScript.apply_button_icon(rec_btn, "star", sec_acc)
	rec_btn.pressed.connect(select_recommended_for_all)
	UIFxScript.bind_button(rec_btn, _audio_mgr, "click")
	ctx_v.add_child(rec_btn)

	# 3. 4 Ministry Selector Tabs
	var tab_row: HBoxContainer = HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	_content.add_child(tab_row)

	var active_noun: String = "Rendimento"
	for m_var: Variant in MINISTRIES:
		var m: Dictionary = m_var as Dictionary
		var mid: String = str(m["id"])
		var is_act: bool = (mid == _active_ministry)
		var chosen_id: String = str(_selections.get(mid, ""))
		var is_done: bool = not chosen_id.is_empty()
		if is_act:
			active_noun = str(m["noun"])

		var tb: Button = Button.new()
		tb.name = "FormMinistryTab_%s" % mid
		tb.text = str(m["label"])
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 96)
		tb.add_theme_font_size_override("font_size", 23)
		if disp_f != null:
			tb.add_theme_font_override("font", disp_f)
		if is_act:
			UIFxScript.style_primary(tb, era, accent, true, 10, 10, 14)
			IconRegistryScript.apply_button_icon(tb, "check" if is_done else str(m["icon"]), Color("#0D1014"))
		elif is_done:
			UIFxScript.style_secondary(tb, era, ok_col, ok_col, 10, 10, 14)
			IconRegistryScript.apply_button_icon(tb, "check", ok_col)
		else:
			UIFxScript.style_secondary(tb, era, Color(0, 0, 0, 0), pal["text_secondary"] as Color, 10, 10, 14)
			IconRegistryScript.apply_button_icon(tb, str(m["icon"]), pal["text_secondary"] as Color)
		tb.pressed.connect(func() -> void:
			_active_ministry = mid
			_rebuild_ui()
		)
		UIFxScript.bind_button(tb, _audio_mgr, "click")
		tab_row.add_child(tb)

	_content.add_child(TacticalDividerScript.new().setup("CANDIDATOS À PASTA · %s (%d/4 DEFINIDAS)" % [_active_ministry.to_upper(), get_selected_count()], era, accent))

	# 4. Candidate Dossiers for Active Ministry
	var cur_selected_id: String = str(_selections.get(_active_ministry, ""))
	for raw_c: Variant in _catalog_ref.get_ministers_by_ministry(_active_ministry):
		var cid: String = str((raw_c as Dictionary).get("id", ""))
		var cand: Dictionary = _catalog_ref.get_minister_for_era(cid, era)
		var fit: Dictionary = CabinetSystemScript.evaluate_candidate_fit(_state_ref, _catalog_ref, cand)
		var is_picked: bool = (cid == cur_selected_id)

		var verdict_id: String = str(fit.get("verdict_id", "balanced"))
		var verdict_col: Color = ok_col if verdict_id == "ideal" else (dng_col if verdict_id == "risky" else accent)

		var card: PanelContainer = PanelContainer.new()
		card.name = "CandidateCard_%s" % cid
		card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, is_picked, 20, ok_col if is_picked else verdict_col, 18))
		_content.add_child(card)

		var cv: VBoxContainer = VBoxContainer.new()
		cv.add_theme_constant_override("separation", 10)
		card.add_child(cv)

		var top_r: HBoxContainer = HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 10)
		cv.add_child(top_r)

		var name_col: VBoxContainer = VBoxContainer.new()
		name_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_col.add_theme_constant_override("separation", 3)
		top_r.add_child(name_col)

		var n_lbl: Label = Label.new()
		n_lbl.text = "%s · %s" % [str(cand.get("name", "")), str(cand.get("doctrine_label", ""))]
		n_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		n_lbl.add_theme_font_size_override("font_size", 30)
		n_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
		if disp_f != null:
			n_lbl.add_theme_font_override("font", disp_f)
		name_col.add_child(n_lbl)

		var edu_lbl: Label = Label.new()
		edu_lbl.text = "Formação: %s" % str(fit.get("education", ""))
		edu_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		edu_lbl.add_theme_font_size_override("font_size", 24)
		edu_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
		name_col.add_child(edu_lbl)

		var v_chip: PanelContainer = PanelContainer.new()
		v_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		v_chip.add_theme_stylebox_override("panel", HollowayThemeScript.make_chip(verdict_col, 0.24))
		top_r.add_child(v_chip)

		var v_lbl: Label = Label.new()
		v_lbl.text = "%s · %d%%" % [str(fit.get("verdict_label", "")), int(fit.get("fit_score", 60))]
		v_lbl.add_theme_font_size_override("font_size", 22)
		v_lbl.add_theme_color_override("font_color", verdict_col)
		if mono_f != null:
			v_lbl.add_theme_font_override("font", mono_f)
		v_chip.add_child(v_lbl)

		var comp: float = float(cand.get("competence", 70.0))
		var doc_b: float = float(cand.get("doctrine_bonus", 0.08))
		var est_pct: int = roundi((clampf(0.75 + 0.005 * comp + doc_b, 0.70, 1.40) - 1.0) * 100.0)
		var stats_lbl: Label = Label.new()
		stats_lbl.text = "Comp %d  ·  Engaj %d  ·  Lealdade %d  ·  Salário %s  ·  %+d%% %s" % [
			int(comp),
			int(cand.get("popular_engagement", 55)),
			int(cand.get("loyalty", 70)),
			CurrencyFormatterScript.fmt_rate(float(cand.get("salary", 7.0)), false),
			est_pct,
			active_noun
		]
		stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		stats_lbl.add_theme_font_size_override("font_size", 24)
		stats_lbl.add_theme_color_override("font_color", accent)
		if mono_f != null:
			stats_lbl.add_theme_font_override("font", mono_f)
		cv.add_child(stats_lbl)

		for pro_v: Variant in (fit.get("pros", []) as Array):
			cv.add_child(IconRegistryScript.make_icon_label_row("check", str(pro_v), ok_col, pal["text_primary"] as Color, 24, 20))
		for con_v: Variant in (fit.get("cons", []) as Array):
			cv.add_child(IconRegistryScript.make_icon_label_row("warning", str(con_v), warn_col, pal["text_secondary"] as Color, 24, 20))

		var sw_lbl: Label = Label.new()
		sw_lbl.text = "Quando revisar: %s" % str(fit.get("switch_when_pt", ""))
		sw_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sw_lbl.add_theme_font_size_override("font_size", 23)
		sw_lbl.add_theme_color_override("font_color", sec_acc)
		cv.add_child(sw_lbl)

		var pick_btn: Button = Button.new()
		pick_btn.name = "PickCandidateBtn_%s" % cid
		pick_btn.text = "SELECIONADO PARA ESTA PASTA" if is_picked else "ESCOLHER PARA %s" % _active_ministry.to_upper()
		pick_btn.custom_minimum_size = Vector2(0, 102)
		pick_btn.add_theme_font_size_override("font_size", 26)
		if disp_f != null:
			pick_btn.add_theme_font_override("font", disp_f)
		if is_picked:
			UIFxScript.style_primary(pick_btn, era, ok_col, true, 16, 12, 14)
			IconRegistryScript.apply_button_icon(pick_btn, "check", Color("#0D1014"))
		else:
			UIFxScript.style_secondary(pick_btn, era, accent, pal["text_primary"] as Color, 16, 12, 14)
			IconRegistryScript.apply_button_icon(pick_btn, "crown", accent)
		var captured_cid: String = cid
		var captured_min: String = _active_ministry
		pick_btn.pressed.connect(func() -> void:
			_selections[captured_min] = captured_cid
			_advance_to_next_empty_ministry()
			_rebuild_ui()
		)
		UIFxScript.bind_button(pick_btn, _audio_mgr, "click")
		cv.add_child(pick_btn)

	# 5. Bottom Confirm Button
	var done_cnt: int = get_selected_count()
	var ready_all: bool = (done_cnt == 4)
	_confirm_btn.disabled = not ready_all
	_confirm_btn.text = "EMPOSSAR GABINETE E ASSUMIR COMANDO" if ready_all else "SELECIONE AS 4 PASTAS (%d/4 CONCLUÍDAS)" % done_cnt
	if disp_f != null:
		_confirm_btn.add_theme_font_override("font", disp_f)
	if ready_all:
		UIFxScript.style_primary(_confirm_btn, era, accent, true, 24, 18, 16)
		IconRegistryScript.apply_button_icon(_confirm_btn, "check", Color("#0D1014"))
	else:
		UIFxScript.style_secondary(_confirm_btn, era, HollowayThemeScript.BORDER_DIM, HollowayThemeScript.TEXT_DISABLED, 24, 18, 16)
		_confirm_btn.icon = null
	UIFxScript.bind_button(_confirm_btn, _audio_mgr, "turn_advance", false)
	UIFxScript.enable_touch_scroll_passthrough(_content)


func _advance_to_next_empty_ministry() -> void:
	for m_var: Variant in MINISTRIES:
		var mid: String = str((m_var as Dictionary)["id"])
		if str(_selections.get(mid, "")).is_empty():
			_active_ministry = mid
			return


func _on_confirm_pressed() -> void:
	if _state_ref == null or _catalog_ref == null or get_selected_count() < 4:
		return
	var res: Dictionary = CabinetSystemScript.appoint_initial_cabinet(_state_ref, _catalog_ref, _selections)
	if bool(res.get("ok", false)):
		visible = false
		cabinet_confirmed.emit(_state_ref)
