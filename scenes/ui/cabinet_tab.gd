class_name CabinetTab
extends Control
## Gabinete de Estado — Cartões Contemporâneos + GradientProgressBar Contínuas:
## - 4 cartões amplos ocupando 100% da área útil do Stage sem espaço morto.
## - Insígnia 72×72 px, nome 34 px, selo (+26%) em 28 px, ação 'TROCAR · 15$ ▸' confortável e barras em degradê contínuo.

signal minister_appointed(ministry: String, minister_id: String)
signal help_requested(title: String, items: Array)

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const IconRegistryScript = preload("res://scenes/theme/icon_registry.gd")
const ResourceCacheScript = preload("res://core/resource_cache.gd")
const CabinetSystemScript = preload("res://core/cabinet_system.gd")
const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")
const GradientProgressBarScript = preload("res://scenes/ui/components/gradient_progress_bar.gd")
const TacticalDividerScript = preload("res://scenes/ui/components/tactical_divider.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

const MINISTRY_META: Array = [
	{"id": "defense", "label": "Defesa & Guerra", "effect_noun": "Defesa", "icon": "res://assets/icons/defense.svg", "tint_key": "danger"},
	{"id": "economy", "label": "Economia & Indústria", "effect_noun": "Indústria", "icon": "res://assets/icons/economy.svg", "tint_key": "accent"},
	{"id": "health", "label": "Saúde & Saneamento", "effect_noun": "Saúde", "icon": "res://assets/icons/health.svg", "tint_key": "ok"},
	{"id": "science", "label": "Ciência & Inteligência", "effect_noun": "P&D", "icon": "res://assets/icons/science.svg", "tint_key": "accent_secondary"}
]

const ICON_COMPETENCE: String = "res://assets/icons/competence.svg"
const ICON_ENGAGEMENT: String = "res://assets/icons/engagement.svg"
const ICON_LOYALTY: String = "res://assets/icons/loyalty.svg"
const ICON_HELP: String = "res://assets/icons/help.svg"

var _bg_rect: ColorRect
var _scroll: ScrollContainer
var _root_margin: MarginContainer
var _list_box: VBoxContainer
var _cards_box: VBoxContainer
var _feedback_lbl: Label
var _expanded_ministry: String = ""
var _state_ref: RefCounted
var _catalog_ref: RefCounted
var _audio_mgr: RefCounted


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_rect = ColorRect.new()
	_bg_rect.color = Color(HollowayThemeScript.BG_OCEAN.r, HollowayThemeScript.BG_OCEAN.g, HollowayThemeScript.BG_OCEAN.b, 0.86)
	_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	HollowayThemeScript.apply_liquid_glass(_bg_rect, 1, "backdrop")
	add_child(_bg_rect)
	add_child(HollowayThemeScript.create_subtle_grain_overlay())

	_scroll = ScrollContainer.new()
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UIFxScript.configure_mobile_scroll(_scroll, 12)
	add_child(_scroll)

	_root_margin = MarginContainer.new()
	_root_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root_margin.add_theme_constant_override("margin_left", 24)
	_root_margin.add_theme_constant_override("margin_right", 24)
	_root_margin.add_theme_constant_override("margin_top", 20)
	_root_margin.add_theme_constant_override("margin_bottom", 24)
	_scroll.add_child(_root_margin)

	_list_box = VBoxContainer.new()
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 16)
	_root_margin.add_child(_list_box)

	_feedback_lbl = Label.new()
	_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_lbl.add_theme_font_size_override("font_size", 26)
	_feedback_lbl.add_theme_color_override("font_color", HollowayThemeScript.ACCENT_HOVER)
	_feedback_lbl.visible = false
	_list_box.add_child(_feedback_lbl)

	_cards_box = VBoxContainer.new()
	_cards_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_cards_box.add_theme_constant_override("separation", 16)
	_list_box.add_child(_cards_box)

	resized.connect(_update_fill_height)


func show_feedback(msg: String) -> void:
	_feedback_lbl.text = msg
	_feedback_lbl.visible = not msg.is_empty()


func _update_fill_height() -> void:
	if _root_margin == null:
		return
	var avail_h: float = maxf(0.0, size.y - 4.0)
	_root_margin.custom_minimum_size = Vector2(0.0, avail_h) if _expanded_ministry.is_empty() else Vector2.ZERO


func refresh(state: RefCounted, catalog: RefCounted, audio_mgr: RefCounted = null) -> void:
	_state_ref = state
	_catalog_ref = catalog
	if audio_mgr != null:
		_audio_mgr = audio_mgr

	var era: int = state.era
	var pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	var era_accent: Color = pal["accent"] as Color
	var disp_f: Font = HollowayThemeScript.get_font_display(era)
	var mono_f: Font = HollowayThemeScript.get_font_mono()
	if _bg_rect != null:
		var base_c: Color = pal["base"] as Color
		_bg_rect.color = Color(base_c.r, base_c.g, base_c.b, 0.86)
		HollowayThemeScript.apply_liquid_glass(_bg_rect, era, "backdrop")

	for child: Node in _list_box.get_children():
		if child != _feedback_lbl and child != _cards_box:
			_list_box.remove_child(child)
			child.queue_free()
	for child: Node in _cards_box.get_children():
		_cards_box.remove_child(child)
		child.queue_free()

	var mults: Dictionary = CabinetSystemScript.compute_multipliers(state, catalog)

	# Clean Editorial Header (ZERO square box on '?')
	var hdr_row: HBoxContainer = HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 14)
	_list_box.add_child(hdr_row)
	_list_box.move_child(hdr_row, 0)

	var title_col: VBoxContainer = VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 4)
	hdr_row.add_child(title_col)

	var title_lbl: Label = Label.new()
	title_lbl.text = "GABINETE DE ESTADO"
	title_lbl.add_theme_font_size_override("font_size", 44)
	title_lbl.add_theme_color_override("font_color", era_accent)
	if disp_f != null:
		title_lbl.add_theme_font_override("font", disp_f)
	title_col.add_child(title_lbl)

	var avg_eng: float = float(mults.get("avg_engagement", 50.0))
	var subtitle_lbl: Label = Label.new()
	subtitle_lbl.text = "Custo Ministerial: %s  ·  Engajamento Médio: %.0f/100" % [
		CurrencyFormatterScript.fmt_rate(float(mults.get("total_salary", 0.0)), false),
		avg_eng
	]
	subtitle_lbl.add_theme_font_size_override("font_size", 26)
	subtitle_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	if mono_f != null:
		subtitle_lbl.add_theme_font_override("font", mono_f)
	title_col.add_child(subtitle_lbl)

	var help_btn: Button = Button.new()
	help_btn.name = "CabinetHelpButton"
	help_btn.text = "?"
	help_btn.custom_minimum_size = Vector2(100, 100)
	help_btn.add_theme_font_size_override("font_size", 34)
	UIFxScript.style_tertiary(help_btn, era_accent, 14, 12, 18)
	IconRegistryScript.apply_button_icon(help_btn, "help", era_accent, true, 36)
	help_btn.pressed.connect(_open_cabinet_help)
	UIFxScript.bind_button(help_btn, _audio_mgr, "click")
	hdr_row.add_child(help_btn)

	var ctx: Dictionary = CabinetSystemScript.analyze_global_context(state, catalog)
	var ctx_panel: PanelContainer = PanelContainer.new()
	ctx_panel.name = "CabinetContextBanner"
	var ctx_accent: Color = (pal["danger"] as Color) if int(ctx.get("player_fronts", 0)) > 0 else ((pal["warn"] as Color) if float(ctx.get("global_tension", 0.0)) >= 60.0 else (pal["accent_secondary"] as Color))
	ctx_panel.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 14, ctx_accent, 12))
	_list_box.add_child(ctx_panel)

	var ctx_v: VBoxContainer = VBoxContainer.new()
	ctx_v.add_theme_constant_override("separation", 4)
	ctx_panel.add_child(ctx_v)

	ctx_v.add_child(IconRegistryScript.make_icon_label_row(
		"globe",
		"CENÁRIO GEOPOLÍTICO · PRESSÃO %s" % str(ctx.get("pressure_label", "MODERADA")),
		ctx_accent,
		ctx_accent,
		24,
		22
	))

	var ctx_sum: Label = Label.new()
	ctx_sum.text = str(ctx.get("summary_pt", ""))
	ctx_sum.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ctx_sum.add_theme_font_size_override("font_size", 22)
	ctx_sum.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	ctx_v.add_child(ctx_sum)

	_list_box.move_child(ctx_panel, 1)
	_list_box.move_child(_feedback_lbl, 2)
	_list_box.move_child(_cards_box, 3)

	for m_var: Variant in MINISTRY_META:
		var meta: Dictionary = m_var as Dictionary
		_cards_box.add_child(_build_minister_card(meta, state, catalog, mults, pal, disp_f, mono_f))

	UIFxScript.enable_touch_scroll_passthrough(_root_margin)
	_update_fill_height()


func _build_minister_card(
	meta: Dictionary,
	state: RefCounted,
	catalog: RefCounted,
	mults: Dictionary,
	pal: Dictionary,
	disp_f: Font,
	mono_f: Font
) -> PanelContainer:
	var era: int = state.era
	var ministry_id: String = str(meta["id"])
	var effect_noun: String = str(meta["effect_noun"])
	var ministry_tint: Color = pal[str(meta["tint_key"])] as Color
	var slot: Dictionary = state.cabinet.get(ministry_id, {}) as Dictionary
	var active_id: String = str(slot.get("minister_id", ""))
	var active_min: Dictionary = catalog.get_minister_for_era(active_id, era)
	var loyalty: float = float(slot.get("current_loyalty", 70.0))
	var mult: float = float(mults.get(ministry_id, 1.0))
	var effect_pct: int = roundi((mult - 1.0) * 100.0)
	var low_loyalty: bool = (loyalty <= 35.0)
	var is_open: bool = (_expanded_ministry == ministry_id)

	var alert_tint: Color = (pal["danger"] as Color) if low_loyalty else Color(0, 0, 0, 0)
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL if _expanded_ministry.is_empty() else Control.SIZE_FILL
	card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 22, alert_tint, 18))

	var cv: VBoxContainer = VBoxContainer.new()
	cv.alignment = BoxContainer.ALIGNMENT_CENTER
	cv.add_theme_constant_override("separation", 14)
	card.add_child(cv)

	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 16)
	cv.add_child(top_row)

	var crest: PanelContainer = PanelContainer.new()
	crest.custom_minimum_size = Vector2(72, 72)
	crest.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	crest.add_theme_stylebox_override("panel", HollowayThemeScript.make_era_insignia_frame(era, ministry_tint, 14))
	top_row.add_child(crest)

	var crest_tex: Texture2D = _load_icon(str(meta["icon"]))
	if crest_tex != null:
		var icon_rect: TextureRect = TextureRect.new()
		icon_rect.texture = crest_tex
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.modulate = ministry_tint
		crest.add_child(icon_rect)

	var name_col: VBoxContainer = VBoxContainer.new()
	name_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_col.add_theme_constant_override("separation", 4)
	top_row.add_child(name_col)

	var pasta_lbl: Label = Label.new()
	pasta_lbl.text = str(meta["label"]).to_upper()
	pasta_lbl.add_theme_font_size_override("font_size", 24)
	pasta_lbl.add_theme_color_override("font_color", ministry_tint)
	if disp_f != null:
		pasta_lbl.add_theme_font_override("font", disp_f)
	name_col.add_child(pasta_lbl)

	var name_lbl: Label = Label.new()
	name_lbl.text = str(active_min.get("name", "Vago"))
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.add_theme_font_size_override("font_size", 36)
	name_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
	var bold_f: Font = HollowayThemeScript.get_font_bold()
	if bold_f != null:
		name_lbl.add_theme_font_override("font", bold_f)
	name_col.add_child(name_lbl)

	var doc_lbl: Label = Label.new()
	doc_lbl.text = "%s · %s" % [str(active_min.get("doctrine_label", "")), CurrencyFormatterScript.fmt_rate(float(active_min.get("salary", 0.0)), false)]
	doc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	doc_lbl.add_theme_font_size_override("font_size", 26)
	doc_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	name_col.add_child(doc_lbl)

	var gen_bio: String = str(active_min.get("bio", ""))
	if not gen_bio.is_empty():
		var gen_bio_lbl: Label = Label.new()
		gen_bio_lbl.name = "MinisterBio_%s" % ministry_id
		gen_bio_lbl.text = gen_bio
		gen_bio_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		gen_bio_lbl.add_theme_font_size_override("font_size", 23)
		gen_bio_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
		name_col.add_child(gen_bio_lbl)

	var right_col: VBoxContainer = VBoxContainer.new()
	right_col.alignment = BoxContainer.ALIGNMENT_CENTER
	right_col.add_theme_constant_override("separation", 6)
	top_row.add_child(right_col)

	var badge_col: Color = (pal["ok"] as Color) if effect_pct >= 0 else (pal["warn"] as Color)
	var effect_lbl: Label = Label.new()
	effect_lbl.text = "%+d%% %s" % [effect_pct, effect_noun.to_upper()]
	effect_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	effect_lbl.add_theme_font_size_override("font_size", 28)
	effect_lbl.add_theme_color_override("font_color", badge_col)
	if mono_f != null:
		effect_lbl.add_theme_font_override("font", mono_f)
	right_col.add_child(effect_lbl)

	var swap_btn: Button = Button.new()
	swap_btn.name = "SwapMinister_%s" % ministry_id
	swap_btn.custom_minimum_size = Vector2(212, 80)
	swap_btn.text = "▲ FECHAR" if is_open else "TROCAR · $ 15M ▸"
	swap_btn.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	swap_btn.add_theme_font_size_override("font_size", 25)
	if disp_f != null:
		swap_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_tertiary(swap_btn, pal["accent"] as Color, 12, 10, 14)
	swap_btn.pressed.connect(func() -> void:
		_expanded_ministry = "" if _expanded_ministry == ministry_id else ministry_id
		refresh(state, catalog, _audio_mgr)
	)
	UIFxScript.bind_button(swap_btn, _audio_mgr, "click")
	right_col.add_child(swap_btn)

	var hair: ColorRect = ColorRect.new()
	hair.custom_minimum_size = Vector2(0, 1)
	hair.color = Color(1.0, 1.0, 1.0, 0.08)
	cv.add_child(hair)

	# 3 Identical Attribute Columns with Continuous GradientProgressBar (18px height)
	var attrs_row: HBoxContainer = HBoxContainer.new()
	attrs_row.add_theme_constant_override("separation", 18)
	cv.add_child(attrs_row)

	var comp_val: int = int(active_min.get("competence", 0))
	var eng_val: int = int(active_min.get("popular_engagement", 0))
	var loy_val: int = roundi(loyalty)

	attrs_row.add_child(_build_clean_attr_col(ICON_COMPETENCE, comp_val, "COMPET.", pal["accent_secondary"] as Color, "cyan", mono_f))
	attrs_row.add_child(_build_clean_attr_col(ICON_ENGAGEMENT, eng_val, "ENGAJ.", (pal["ok"] if eng_val >= 52 else pal["warn"]) as Color, "emerald" if eng_val >= 52 else "amber", mono_f))
	attrs_row.add_child(_build_clean_attr_col(
		ICON_LOYALTY,
		loy_val,
		"LEALDADE (!)" if low_loyalty else "LEALDADE",
		(pal["danger"] if low_loyalty else pal["accent"]) as Color,
		"coral" if low_loyalty else "indigo",
		mono_f,
		low_loyalty
	))

	if is_open:
		var bio_txt: String = str(active_min.get("bio", ""))
		if not bio_txt.is_empty():
			var bio_lbl: Label = Label.new()
			bio_lbl.text = "Perfil atual: %s" % bio_txt
			bio_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			bio_lbl.add_theme_font_size_override("font_size", 24)
			bio_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
			cv.add_child(bio_lbl)
		cv.add_child(TacticalDividerScript.new().setup("CANDIDATOS DA GERAÇÃO ATUAL (-5% APROV.)", era, pal["accent"] as Color))
		var candidates: Array = catalog.get_ministers_by_ministry(ministry_id)
		for cand_var: Variant in candidates:
			var raw_cand: Dictionary = cand_var as Dictionary
			var cid: String = str(raw_cand.get("id", ""))
			if cid == active_id:
				continue
			var cand: Dictionary = catalog.get_minister_for_era(cid, era)
			cv.add_child(_build_candidate_row(ministry_id, cand, effect_noun, era, pal))

	return card


func _build_clean_attr_col(icon_path: String, value: int, short_label: String, tint_color: Color, grad_preset: String, mono_f: Font, is_alert: bool = false) -> VBoxContainer:
	var tv: VBoxContainer = VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 8)

	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	tv.add_child(top)

	var tex: Texture2D = _load_icon(icon_path)
	if tex != null:
		var ir: TextureRect = TextureRect.new()
		ir.texture = tex
		ir.custom_minimum_size = Vector2(26, 26)
		ir.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ir.modulate = tint_color
		top.add_child(ir)

	var cap_lbl: Label = Label.new()
	cap_lbl.text = short_label
	cap_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cap_lbl.add_theme_font_size_override("font_size", 25)
	cap_lbl.add_theme_color_override("font_color", tint_color if is_alert else HollowayThemeScript.TEXT_MUTED)
	top.add_child(cap_lbl)

	var num_lbl: Label = Label.new()
	num_lbl.text = "%d" % value
	num_lbl.add_theme_font_size_override("font_size", 32)
	num_lbl.add_theme_color_override("font_color", HollowayThemeScript.TEXT_PRIMARY)
	if mono_f != null:
		num_lbl.add_theme_font_override("font", mono_f)
	top.add_child(num_lbl)

	var g_bar: Control = GradientProgressBarScript.new().setup(float(value), 100.0, grad_preset, -1.0, 18.0)
	tv.add_child(g_bar)

	return tv


func _build_candidate_row(
	ministry_id: String,
	cand: Dictionary,
	effect_noun: String,
	era: int,
	pal: Dictionary
) -> PanelContainer:
	var cid: String = str(cand.get("id", ""))
	var comp: float = float(cand.get("competence", 60.0))
	var doc_b: float = float(cand.get("doctrine_bonus", 0.08))
	var est_mult: float = clampf(0.75 + 0.005 * comp + doc_b, 0.70, 1.40)
	var est_pct: int = roundi((est_mult - 1.0) * 100.0)
	var fit: Dictionary = CabinetSystemScript.evaluate_candidate_fit(_state_ref, _catalog_ref, cand)
	var v_id: String = str(fit.get("verdict_id", "balanced"))
	var v_col: Color = (pal["ok"] if v_id == "ideal" else (pal["danger"] if v_id == "risky" else pal["accent"])) as Color

	var wrap: PanelContainer = PanelContainer.new()
	wrap.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, true, 16, v_col, 14, 0.88))

	var wv: VBoxContainer = VBoxContainer.new()
	wv.add_theme_constant_override("separation", 6)
	wrap.add_child(wv)

	var top_lbl: Label = Label.new()
	top_lbl.text = "%s · %s (%+d%% %s) · [%s %d%%]" % [
		str(cand.get("name", "")),
		str(cand.get("doctrine_label", "")),
		est_pct,
		effect_noun,
		str(fit.get("verdict_label", "")),
		int(fit.get("fit_score", 60))
	]
	top_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top_lbl.add_theme_font_size_override("font_size", 26)
	top_lbl.add_theme_color_override("font_color", v_col)
	wv.add_child(top_lbl)

	var meta_lbl: Label = Label.new()
	meta_lbl.text = "Formação: %s\nComp %d · Engaj %d · Lealdade %d · Salário %s" % [
		str(fit.get("education", "")),
		int(cand.get("competence", 0)),
		int(cand.get("popular_engagement", 0)),
		int(cand.get("loyalty", 0)),
		CurrencyFormatterScript.fmt_rate(float(cand.get("salary", 0.0)), false)
	]
	meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meta_lbl.add_theme_font_size_override("font_size", 24)
	meta_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	wv.add_child(meta_lbl)

	var pros_arr: Array = fit.get("pros", []) as Array
	var cons_arr: Array = fit.get("cons", []) as Array
	if not pros_arr.is_empty():
		wv.add_child(IconRegistryScript.make_icon_label_row("check", str(pros_arr[0]), pal["ok"] as Color, pal["text_primary"] as Color, 23, 18))
	if not cons_arr.is_empty():
		wv.add_child(IconRegistryScript.make_icon_label_row("warning", str(cons_arr[0]), pal["warn"] as Color, pal["text_secondary"] as Color, 23, 18))

	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(0, 92)
	btn.text = "NOMEAR PARA A PASTA ($ 15M · -5% APROV.)"
	btn.add_theme_font_size_override("font_size", 24)
	UIFxScript.style_secondary(btn, era, v_col)
	IconRegistryScript.apply_button_icon(btn, "crown", v_col)
	btn.pressed.connect(func() -> void:
		_expanded_ministry = ""
		minister_appointed.emit(ministry_id, cid)
	)
	UIFxScript.bind_button(btn, _audio_mgr, "click")
	wv.add_child(btn)
	return wrap


func _open_cabinet_help() -> void:
	help_requested.emit("COMO FUNCIONA O GABINETE", [
		{
			"title": "Competência, Engajamento & Lealdade",
			"color": HollowayThemeScript.ACCENT_SCIENCE,
			"body": "Competência eleva o rendimento da pasta; Engajamento sustenta a aprovação popular; Lealdade cai se a pasta receber menos de 15% do orçamento."
		}
	])


static func _load_icon(path: String) -> Texture2D:
	return ResourceCacheScript.get_texture(path)
