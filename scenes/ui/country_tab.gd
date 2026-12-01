class_name CountryTab
extends Control
## Gestão Nacional (País) — Liquid Glass Sem Bordas, Previsão Sem Clonagem,
## Mercado Global de Recursos, Programa Nacional de Indústria Petrolífera & Doutrina de Ocupação.

signal budget_updated(defense: int, industry: int, health: int, science: int, spending_rate: float)
signal market_purchase_requested(seller_id: String, resource_key: String)
signal oil_industry_upgrade_requested()
signal occupation_doctrine_changed(country_id: String, doctrine: String)
signal megaproject_start_requested(mp_id: String)
signal megaproject_pause_toggled()
signal export_empire_requested()
signal help_requested(title: String, items: Array)

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const IconRegistryScript = preload("res://scenes/theme/icon_registry.gd")
const ResourceCacheScript = preload("res://core/resource_cache.gd")
const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const CabinetSystemScript = preload("res://core/cabinet_system.gd")
const EconomySystemScript = preload("res://core/economy_system.gd")
const MarketSystemScript = preload("res://core/market_system.gd")
const MegaprojectSystemScript = preload("res://core/megaproject_system.gd")
const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")
const GradientProgressBarScript = preload("res://scenes/ui/components/gradient_progress_bar.gd")
const TacticalDividerScript = preload("res://scenes/ui/components/tactical_divider.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

const ICON_HELP: String = "res://assets/icons/help.svg"
const ICON_ORE: String = "res://assets/icons/ore.svg"
const ICON_OIL: String = "res://assets/icons/oil.svg"
const ICON_FOOD: String = "res://assets/icons/food.svg"
const ICON_SCIENCE: String = "res://assets/icons/science.svg"
const ICON_TREASURY: String = "res://assets/icons/treasury.svg"

var _bg_rect: ColorRect
var _scroll: ScrollContainer
var _root_margin: MarginContainer
var _content: VBoxContainer
var _draft_budget: Dictionary = {"defense": 25, "industry": 25, "health": 25, "science": 25, "spending_rate": 1.0}
var _selected_market_resource: String = "oil"
var _market_feedback_msg: String = ""
var _state_ref: RefCounted
var _catalog_ref: RefCounted
var _fallback_catalog: RefCounted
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
	_root_margin.add_theme_constant_override("margin_bottom", 28)
	_scroll.add_child(_root_margin)

	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 18)
	_root_margin.add_child(_content)

	resized.connect(_update_fill_height)


func focus_oil_supply() -> void:
	_selected_market_resource = "oil"
	_rebuild_ui()
	if _scroll != null:
		_scroll.scroll_vertical = 460


func show_feedback(msg: String) -> void:
	_market_feedback_msg = msg
	_rebuild_ui()


func _update_fill_height() -> void:
	if _root_margin == null:
		return
	_root_margin.custom_minimum_size = Vector2(0.0, maxf(0.0, size.y - 4.0))


func _get_active_catalog() -> RefCounted:
	if _catalog_ref != null:
		return _catalog_ref
	if _fallback_catalog == null:
		_fallback_catalog = CatalogLoaderScript.new()
		_fallback_catalog.load_all()
	return _fallback_catalog


func refresh(state: RefCounted, catalog: RefCounted = null, audio_mgr: RefCounted = null) -> void:
	_state_ref = state
	if catalog != null:
		_catalog_ref = catalog
	if audio_mgr != null:
		_audio_mgr = audio_mgr
	_draft_budget = {
		"defense": int(state.budget.get("defense", 25)),
		"industry": int(state.budget.get("industry", 25)),
		"health": int(state.budget.get("health", 25)),
		"science": int(state.budget.get("science", 25)),
		"spending_rate": float(state.budget.get("spending_rate", 1.0))
	}
	_rebuild_ui()


## Previsão fiscal 100% read-only sem clonar GameState.to_dict() (zero pico de memória/GC!)
func compute_live_forecast() -> Dictionary:
	if _state_ref == null:
		return {}
	var cat: RefCounted = _get_active_catalog()
	var mults: Dictionary = CabinetSystemScript.compute_multipliers(_state_ref, cat)
	return EconomySystemScript.preview_turn(_state_ref, cat, mults, _draft_budget)


func _rebuild_ui() -> void:
	if _content == null:
		return
	for child: Node in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	if _state_ref == null:
		return

	var cat: RefCounted = _get_active_catalog()
	var era: int = _state_ref.era
	var pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	var era_accent: Color = pal["accent"] as Color
	var sec_accent: Color = pal["accent_secondary"] as Color
	var ok_col: Color = pal["ok"] as Color
	var warn_col: Color = pal["warn"] as Color
	var dng_col: Color = pal["danger"] as Color
	var disp_f: Font = HollowayThemeScript.get_font_display(era)
	var mono_f: Font = HollowayThemeScript.get_font_mono()
	if _bg_rect != null:
		var base_c: Color = pal["base"] as Color
		_bg_rect.color = Color(base_c.r, base_c.g, base_c.b, 0.86)
		HollowayThemeScript.apply_liquid_glass(_bg_rect, era, "backdrop")

	var forecast: Dictionary = compute_live_forecast()

	# 0. Clean Editorial Header
	var hdr_row: HBoxContainer = HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 14)
	_content.add_child(hdr_row)

	var title_col: VBoxContainer = VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 4)
	hdr_row.add_child(title_col)

	var title_lbl: Label = Label.new()
	title_lbl.text = "GESTÃO NACIONAL"
	title_lbl.add_theme_font_size_override("font_size", 48)
	title_lbl.add_theme_color_override("font_color", era_accent)
	if disp_f != null:
		title_lbl.add_theme_font_override("font", disp_f)
	title_col.add_child(title_lbl)

	var subtitle_lbl: Label = Label.new()
	subtitle_lbl.text = "Telemetria econômica, mercado global, indústria petrolífera e orçamento."
	subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle_lbl.add_theme_font_size_override("font_size", 28)
	subtitle_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	title_col.add_child(subtitle_lbl)

	var help_btn: Button = Button.new()
	help_btn.name = "CountryHelpButton"
	help_btn.text = "?"
	help_btn.custom_minimum_size = Vector2(104, 104)
	help_btn.add_theme_font_size_override("font_size", 36)
	UIFxScript.style_tertiary(help_btn, era_accent, 14, 12, 18)
	IconRegistryScript.apply_button_icon(help_btn, "help", era_accent, true, 38)
	help_btn.pressed.connect(_open_country_help)
	UIFxScript.bind_button(help_btn, _audio_mgr, "click")
	hdr_row.add_child(help_btn)

	if not _market_feedback_msg.is_empty():
		var fb_lbl: Label = Label.new()
		fb_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fb_lbl.text = _market_feedback_msg
		fb_lbl.add_theme_font_size_override("font_size", 27)
		fb_lbl.add_theme_color_override("font_color", era_accent)
		_content.add_child(fb_lbl)

	# 1. Active Advance Warnings Card
	if not _state_ref.active_warnings.is_empty():
		var w_card: PanelContainer = PanelContainer.new()
		w_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 24, warn_col, 18))
		_content.add_child(w_card)

		var wv: VBoxContainer = VBoxContainer.new()
		wv.add_theme_constant_override("separation", 12)
		w_card.add_child(wv)
		wv.add_child(TacticalDividerScript.new().setup("ALERTAS ANTECIPADOS DO DIRETOR DE CRISES", era, warn_col))

		for idx: int in range(_state_ref.active_warnings.size()):
			if idx > 0:
				var whair: ColorRect = ColorRect.new()
				whair.custom_minimum_size = Vector2(0, 1)
				whair.color = Color(1.0, 1.0, 1.0, 0.08)
				wv.add_child(whair)
			var w: Dictionary = _state_ref.active_warnings[idx] as Dictionary
			var turns_left: int = int(w.get("turns_remaining", 1))
			var urgent: bool = (turns_left <= 1)
			var w_col: Color = dng_col if urgent else warn_col

			var top_w: HBoxContainer = HBoxContainer.new()
			wv.add_child(top_w)

			var wt: Label = Label.new()
			wt.text = str(w.get("title", "Alerta Prévio"))
			wt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			wt.add_theme_font_size_override("font_size", 30)
			wt.add_theme_color_override("font_color", pal["text_primary"] as Color)
			top_w.add_child(wt)

			var clbl: Label = Label.new()
			clbl.text = "1T · IMINENTE" if urgent else "%d TURNOS" % turns_left
			clbl.add_theme_font_size_override("font_size", 26)
			clbl.add_theme_color_override("font_color", w_col)
			if mono_f != null:
				clbl.add_theme_font_override("font", mono_f)
			top_w.add_child(clbl)

			var wm: Label = Label.new()
			wm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			wm.text = str(w.get("message", ""))
			wm.add_theme_font_size_override("font_size", 28)
			wm.add_theme_color_override("font_color", pal["text_secondary"] as Color)
			wv.add_child(wm)

	# 2. Fiscal Forecast Card
	var gross_rev: float = float(forecast.get("gross_revenue", 0.0))
	var net_tr: float = float(forecast.get("net_treasury", 0.0))
	var total_maint: float = roundf((gross_rev - net_tr) * 10.0) / 10.0
	var net_col: Color = ok_col if net_tr >= 0.0 else dng_col

	var fiscal_card: PanelContainer = PanelContainer.new()
	fiscal_card.name = "FiscalForecastCard"
	fiscal_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 24, dng_col if net_tr < 0.0 else Color(0, 0, 0, 0), 18))
	_content.add_child(fiscal_card)

	var fv: VBoxContainer = VBoxContainer.new()
	fv.add_theme_constant_override("separation", 10)
	fiscal_card.add_child(fv)

	var fh_row: HBoxContainer = HBoxContainer.new()
	fh_row.add_theme_constant_override("separation", 10)
	fv.add_child(fh_row)

	var f_icon: Texture2D = ResourceCacheScript.get_texture(ICON_TREASURY)
	if f_icon != null:
		var fir: TextureRect = TextureRect.new()
		fir.texture = f_icon
		fir.custom_minimum_size = Vector2(32, 32)
		fir.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		fir.modulate = era_accent
		fh_row.add_child(fir)

	var fh_lbl: Label = Label.new()
	fh_lbl.text = "BALANÇO FISCAL PREVISTO"
	fh_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fh_lbl.add_theme_font_size_override("font_size", 30)
	fh_lbl.add_theme_color_override("font_color", era_accent)
	if disp_f != null:
		fh_lbl.add_theme_font_override("font", disp_f)
	fh_row.add_child(fh_lbl)

	var net_lbl: Label = Label.new()
	net_lbl.text = CurrencyFormatterScript.fmt_rate(net_tr, true)
	net_lbl.add_theme_font_size_override("font_size", 38)
	net_lbl.add_theme_color_override("font_color", net_col)
	if mono_f != null:
		net_lbl.add_theme_font_override("font", mono_f)
	fh_row.add_child(net_lbl)

	var eq_lbl: Label = Label.new()
	eq_lbl.name = "FiscalEquationLabel"
	eq_lbl.text = "Receita %s  −  Manutenção %s  =  Saldo %s" % [
		CurrencyFormatterScript.fmt(gross_rev, true),
		CurrencyFormatterScript.fmt(absf(total_maint), false),
		CurrencyFormatterScript.fmt_rate(net_tr, true)
	]
	eq_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	eq_lbl.add_theme_font_size_override("font_size", 28)
	eq_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	if mono_f != null:
		eq_lbl.add_theme_font_override("font", mono_f)
	fv.add_child(eq_lbl)

	var overext_v: float = float(forecast.get("overextension_cost", 0.0))
	var mp_upk_v: float = float(forecast.get("megaproject_upkeep", 0.0))
	var wf_turns: int = int(_state_ref.war_exhaustion_turns)
	var coal_active: bool = bool((_state_ref.anti_hegemony_coalition as Dictionary).get("active", false))
	var sub_notes: Array[String] = []
	if mp_upk_v > 0.0:
		sub_notes.append("Megaprojeto: -%s/T" % CurrencyFormatterScript.fmt(mp_upk_v, false))
	if overext_v > 0.0:
		sub_notes.append("Custo de Império (%d anex.): -%s/T" % [_state_ref.conquered_tributes.size(), CurrencyFormatterScript.fmt(overext_v, false)])
	if wf_turns > 0:
		sub_notes.append("Guerra contínua: %dT%s" % [wf_turns, " (Fadiga ativa!)" if wf_turns > 8 else (" (Alerta em 8T)" if wf_turns >= 6 else "")])
	if coal_active:
		sub_notes.append("COALIZÃO ANTI-HEGEMÔNICA ATIVA (Embargo + Defesa Rival +25%)")
	if not sub_notes.is_empty():
		var brake_lbl: Label = Label.new()
		brake_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		brake_lbl.text = " · ".join(PackedStringArray(sub_notes))
		brake_lbl.add_theme_font_size_override("font_size", 24)
		brake_lbl.add_theme_color_override("font_color", dng_col if (coal_active or wf_turns > 8) else warn_col)
		if mono_f != null:
			brake_lbl.add_theme_font_override("font", mono_f)
		fv.add_child(brake_lbl)

	# 3. Strategic Pillars Card + Symmetrical 4-Column Stockpile Row
	var pillars_card: PanelContainer = PanelContainer.new()
	pillars_card.name = "PillarsForecastCard"
	pillars_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 24, Color(0, 0, 0, 0), 18))
	_content.add_child(pillars_card)

	var pv: VBoxContainer = VBoxContainer.new()
	pv.add_theme_constant_override("separation", 14)
	pillars_card.add_child(pv)

	pv.add_child(TacticalDividerScript.new().setup("LEITURA DOS PILARES & ESTOQUES", era, era_accent))

	var n: Dictionary = _state_ref.nation
	_add_pillar_gradient(pv, "Saúde Pública", float(n.get("health", 50.0)), float(forecast.get("delta_health", 0.0)), 45.0, "emerald", pal, mono_f)
	_add_pillar_gradient(pv, "Saneamento Básico", float(n.get("sanitation", 50.0)), float(forecast.get("delta_sanitation", 0.0)), 42.0, "emerald", pal, mono_f)
	_add_pillar_gradient(pv, "Nível Industrial", float(n.get("industry", 40.0)), float(forecast.get("delta_industry", 0.0)), 30.0, "gold", pal, mono_f)
	_add_pillar_gradient(pv, "Pesquisa (P&D)", float(n.get("research", 35.0)), float(forecast.get("delta_research", 0.0)), 25.0, "cyan", pal, mono_f)

	var shair: ColorRect = ColorRect.new()
	shair.custom_minimum_size = Vector2(0, 1)
	shair.color = Color(1.0, 1.0, 1.0, 0.08)
	pv.add_child(shair)

	var stock: Dictionary = n.get("stockpile", {}) as Dictionary
	var stock_row: HBoxContainer = HBoxContainer.new()
	stock_row.add_theme_constant_override("separation", 14)
	pv.add_child(stock_row)

	stock_row.add_child(_build_clean_stock_col(ICON_ORE, float(stock.get("ore", 0.0)), float(forecast.get("ore_delta", 0.0)), "MIN", era_accent, ok_col, dng_col, mono_f))
	stock_row.add_child(_build_clean_stock_col(ICON_OIL, float(stock.get("oil", 0.0)), float(forecast.get("oil_delta", 0.0)), "PET", warn_col, ok_col, dng_col, mono_f))
	stock_row.add_child(_build_clean_stock_col(ICON_FOOD, float(stock.get("food", 0.0)), float(forecast.get("food_delta", 0.0)), "ALI", ok_col, ok_col, dng_col, mono_f))
	stock_row.add_child(_build_clean_stock_col(ICON_SCIENCE, float(n.get("research_points", 0.0)), float(forecast.get("research_points_gain", 0.0)), "P&D", sec_accent, ok_col, dng_col, mono_f))

	# 3Z. National Megaprojects Card (8–14 Turns · Medium-Term Strategic Goals + Empire Export)
	_build_megaprojects_card(cat, era, pal, disp_f, mono_f)

	# 3A. National Oil & Synthetic Fuel Industry Self-Sufficiency Card!
	_build_oil_industry_card(era, pal, disp_f, mono_f, float(stock.get("oil", 0.0)), float(forecast.get("oil_delta", 0.0)))

	# 3B. Global Resource Market Card (Exporters + Blocked Enemies in Red!)
	_build_global_market_card(cat, era, pal, disp_f, mono_f)

	# 3C. Occupied Territories & Occupation Doctrine Switch (when conquered territories exist)
	if not _state_ref.conquered_tributes.is_empty():
		_build_occupied_territories_card(cat, era, pal, disp_f, mono_f)

	# 3D. Historical Memory & Intergenerational Scars Archive
	if not _state_ref.memory_tags.is_empty():
		var mem_card: PanelContainer = PanelContainer.new()
		mem_card.name = "HistoricalMemoryCard"
		mem_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 24, era_accent, 18))
		_content.add_child(mem_card)

		var mv: VBoxContainer = VBoxContainer.new()
		mv.add_theme_constant_override("separation", 10)
		mem_card.add_child(mv)
		mv.add_child(TacticalDividerScript.new().setup("ARQUIVO DE MEMÓRIA HISTÓRICA (%d)" % _state_ref.memory_tags.size(), era, era_accent))

		for tag_v: Variant in _state_ref.memory_tags:
			var t_key: String = str(tag_v)
			var led: Dictionary = _state_ref.memory_ledger.get(t_key, {}) as Dictionary
			var treaty_txt: String = str(led.get("treaty_name", t_key))
			var date_txt: String = str(led.get("recorded_date", ""))
			var min_txt: String = str(led.get("minister_name", ""))
			var line_txt: String = treaty_txt
			if not date_txt.is_empty():
				line_txt += " · %s" % date_txt
			if not min_txt.is_empty():
				line_txt += " (%s)" % min_txt
			mv.add_child(IconRegistryScript.make_icon_label_row(
				"scroll",
				line_txt,
				era_accent,
				pal["text_primary"] as Color,
				24,
				22
			))

	# Campaign Promises Card
	if not _state_ref.campaign_promises.is_empty():
		var p_card: PanelContainer = PanelContainer.new()
		p_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 24, sec_accent, 18))
		_content.add_child(p_card)

		var pr_box: VBoxContainer = VBoxContainer.new()
		pr_box.add_theme_constant_override("separation", 10)
		p_card.add_child(pr_box)
		pr_box.add_child(TacticalDividerScript.new().setup("COMPROMISSOS DE CAMPANHA (ATÉ T4)", era, sec_accent))

		for prom_var: Variant in _state_ref.campaign_promises:
			var prom: Dictionary = prom_var as Dictionary
			var st: String = str(prom.get("status", "active"))
			var tag: String = "EM CURSO"
			var p_icon: String = "clock"
			var col: Color = pal["text_secondary"] as Color
			if st == "fulfilled":
				tag = "CUMPRIDA (+8% Aprov., +$ 20M)"
				p_icon = "check"
				col = ok_col
			elif st == "broken":
				tag = "QUEBRADA (-10% Aprov.)"
				p_icon = "close"
				col = dng_col
			pr_box.add_child(IconRegistryScript.make_icon_label_row(
				p_icon,
				"%s — %s" % [str(prom.get("title", "")), tag],
				col,
				col,
				28,
				24
			))

	# 4. Budget Allocation Card (Borderless Symmetrical Controls)
	var budget_card: PanelContainer = PanelContainer.new()
	budget_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 24, Color(0, 0, 0, 0), 18))
	_content.add_child(budget_card)

	var bv: VBoxContainer = VBoxContainer.new()
	bv.add_theme_constant_override("separation", 16)
	budget_card.add_child(bv)

	bv.add_child(TacticalDividerScript.new().setup("CONTROLE ORÇAMENTÁRIO (SOMA = 100%)", era, era_accent))

	var sectors: Array = [
		{"key": "defense", "label": "Defesa & Forças Armadas", "col": dng_col, "preset": "coral"},
		{"key": "industry", "label": "Indústria & Siderurgia", "col": era_accent, "preset": "gold"},
		{"key": "health", "label": "Saúde & Saneamento", "col": ok_col, "preset": "emerald"},
		{"key": "science", "label": "Ciência & P&D Militar", "col": sec_accent, "preset": "cyan"}
	]
	for s_var: Variant in sectors:
		var s: Dictionary = s_var as Dictionary
		var key: String = str(s["key"])
		var pct: int = int(_draft_budget[key])
		var rail_col: Color = s["col"] as Color

		var rail_hbox: HBoxContainer = HBoxContainer.new()
		rail_hbox.add_theme_constant_override("separation", 14)
		bv.add_child(rail_hbox)

		var meter_col: VBoxContainer = VBoxContainer.new()
		meter_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		meter_col.alignment = BoxContainer.ALIGNMENT_CENTER
		meter_col.add_theme_constant_override("separation", 10)
		rail_hbox.add_child(meter_col)

		var top_r: HBoxContainer = HBoxContainer.new()
		meter_col.add_child(top_r)

		var slbl: Label = Label.new()
		slbl.text = str(s["label"])
		slbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slbl.add_theme_font_size_override("font_size", 30)
		slbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
		top_r.add_child(slbl)

		var plbl: Label = Label.new()
		plbl.text = "%d%%" % pct
		plbl.add_theme_font_size_override("font_size", 33)
		plbl.add_theme_color_override("font_color", rail_col)
		if mono_f != null:
			plbl.add_theme_font_override("font", mono_f)
		top_r.add_child(plbl)

		var s_bar: Control = GradientProgressBarScript.new().setup(float(pct), 70.0, str(s["preset"]), -1.0, 22.0)
		meter_col.add_child(s_bar)

		var stepper_shell: PanelContainer = PanelContainer.new()
		var step_sb: StyleBoxFlat = StyleBoxFlat.new()
		step_sb.bg_color = (pal["elevated"] as Color).lerp(rail_col, 0.12)
		step_sb.set_border_width_all(0)
		step_sb.set_corner_radius_all(16)
		step_sb.content_margin_left = 4
		step_sb.content_margin_right = 4
		step_sb.content_margin_top = 4
		step_sb.content_margin_bottom = 4
		stepper_shell.add_theme_stylebox_override("panel", step_sb)
		rail_hbox.add_child(stepper_shell)

		var step_hbox: HBoxContainer = HBoxContainer.new()
		step_hbox.add_theme_constant_override("separation", 0)
		stepper_shell.add_child(step_hbox)

		var minus_btn: Button = Button.new()
		minus_btn.text = "−"
		minus_btn.tooltip_text = "-5%"
		minus_btn.custom_minimum_size = Vector2(96, 118)
		minus_btn.add_theme_font_size_override("font_size", 38)
		UIFxScript.style_tertiary(minus_btn, pal["text_primary"] as Color, 0, 0, 12)
		minus_btn.pressed.connect(func() -> void: _adjust_sector(key, -5))
		UIFxScript.bind_button(minus_btn, _audio_mgr, "click")
		step_hbox.add_child(minus_btn)

		var mid_sep: ColorRect = ColorRect.new()
		mid_sep.custom_minimum_size = Vector2(1, 56)
		mid_sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mid_sep.color = Color(1.0, 1.0, 1.0, 0.12)
		step_hbox.add_child(mid_sep)

		var plus_btn: Button = Button.new()
		plus_btn.text = "+"
		plus_btn.tooltip_text = "+5%"
		plus_btn.custom_minimum_size = Vector2(96, 118)
		plus_btn.add_theme_font_size_override("font_size", 38)
		UIFxScript.style_tertiary(plus_btn, rail_col, 0, 0, 12)
		plus_btn.pressed.connect(func() -> void: _adjust_sector(key, 5))
		UIFxScript.bind_button(plus_btn, _audio_mgr, "click")
		step_hbox.add_child(plus_btn)

	bv.add_child(TacticalDividerScript.new().setup("POSTURA FISCAL DO ESTADO", era, pal["text_secondary"] as Color))

	var switch_housing: PanelContainer = PanelContainer.new()
	var sw_sb: StyleBoxFlat = StyleBoxFlat.new()
	sw_sb.bg_color = pal["base"] as Color
	sw_sb.set_border_width_all(0)
	sw_sb.set_corner_radius_all(16)
	sw_sb.content_margin_left = 6
	sw_sb.content_margin_right = 6
	sw_sb.content_margin_top = 6
	sw_sb.content_margin_bottom = 6
	switch_housing.add_theme_stylebox_override("panel", sw_sb)
	bv.add_child(switch_housing)

	var rate_row: HBoxContainer = HBoxContainer.new()
	rate_row.add_theme_constant_override("separation", 6)
	switch_housing.add_child(rate_row)

	var rates: Array = [
		{"val": 0.85, "label": "AUSTERIDADE\n0.85×"},
		{"val": 1.0, "label": "PADRÃO\n1.00×"},
		{"val": 1.2, "label": "EMERGÊNCIA\n1.20×"}
	]
	var cur_rate: float = float(_draft_budget["spending_rate"])
	for r_var: Variant in rates:
		var r: Dictionary = r_var as Dictionary
		var r_val: float = float(r["val"])
		var is_sel: bool = is_equal_approx(cur_rate, r_val)
		var rb: Button = Button.new()
		rb.text = str(r["label"])
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rb.custom_minimum_size = Vector2(0, 120)
		rb.add_theme_font_size_override("font_size", 27)
		if disp_f != null:
			rb.add_theme_font_override("font", disp_f)
		if is_sel:
			UIFxScript.style_primary(rb, era, era_accent, true, 12, 10, 14)
		else:
			UIFxScript.style_tertiary(rb, pal["text_secondary"] as Color, 10, 10, 14)
		rb.pressed.connect(func() -> void:
			_draft_budget["spending_rate"] = r_val
			_commit_budget()
		)
		UIFxScript.bind_button(rb, _audio_mgr, "click")
		rate_row.add_child(rb)

	UIFxScript.enable_touch_scroll_passthrough(_root_margin)
	_update_fill_height()


func _build_megaprojects_card(cat: RefCounted, era: int, pal: Dictionary, disp_f: Font, mono_f: Font) -> void:
	var era_accent: Color = pal["accent"] as Color
	var sec_accent: Color = pal["accent_secondary"] as Color
	var ok_col: Color = pal["ok"] as Color
	var warn_col: Color = pal["warn"] as Color
	var dng_col: Color = pal["danger"] as Color

	var mp_card: PanelContainer = PanelContainer.new()
	mp_card.name = "MegaprojectsCard"
	mp_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 24, sec_accent, 18))
	_content.add_child(mp_card)

	var mv: VBoxContainer = VBoxContainer.new()
	mv.add_theme_constant_override("separation", 12)
	mp_card.add_child(mv)

	mv.add_child(TacticalDividerScript.new().setup("MEGAPROJETOS NACIONAIS (8–14 TURNOS)", era, sec_accent))

	if typeof(_state_ref.active_megaproject) == TYPE_DICTIONARY:
		var act: Dictionary = _state_ref.active_megaproject as Dictionary
		var inv_t: int = int(act.get("turns_invested", 0))
		var tot_t: int = maxi(1, int(act.get("duration_turns", 10)))
		var pct_f: float = clampf((float(inv_t) / float(tot_t)) * 100.0, 0.0, 100.0)
		var is_paused: bool = bool(act.get("paused", false))
		var is_stalled: bool = bool(act.get("stalled_last_turn", false))

		var act_box: PanelContainer = PanelContainer.new()
		act_box.name = "ActiveMegaprojectPanel"
		var b_tint: Color = dng_col if is_stalled else (warn_col if is_paused else ok_col)
		act_box.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, true, 18, b_tint, 14))
		mv.add_child(act_box)

		var av: VBoxContainer = VBoxContainer.new()
		av.add_theme_constant_override("separation", 8)
		act_box.add_child(av)

		var a_top: HBoxContainer = HBoxContainer.new()
		av.add_child(a_top)

		var a_name: Label = Label.new()
		a_name.text = "EM OBRA: %s" % str(act.get("name", "Megaprojeto")).to_upper()
		a_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		a_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		a_name.add_theme_font_size_override("font_size", 28)
		a_name.add_theme_color_override("font_color", pal["text_primary"] as Color)
		if disp_f != null:
			a_name.add_theme_font_override("font", disp_f)
		a_top.add_child(a_name)

		var a_prog_lbl: Label = Label.new()
		a_prog_lbl.text = "%d/%dT (%.0f%%)" % [inv_t, tot_t, pct_f]
		a_prog_lbl.add_theme_font_size_override("font_size", 28)
		a_prog_lbl.add_theme_color_override("font_color", b_tint)
		if mono_f != null:
			a_prog_lbl.add_theme_font_override("font", mono_f)
		a_top.add_child(a_prog_lbl)

		var mp_bar: Control = GradientProgressBarScript.new().setup(float(inv_t), float(tot_t), "amber" if (is_paused or is_stalled) else "cyan", -1.0, 20.0)
		av.add_child(mp_bar)

		var cost_line: Label = Label.new()
		var st_note: String = " · PAUSADO" if is_paused else (" · ATRASADO (FALTA CAIXA/MINÉRIO)" if is_stalled else "")
		cost_line.text = "Investimento trimestral: -%s/T · -%.0f MIN/T%s" % [
			CurrencyFormatterScript.fmt(float(act.get("cost_per_turn_treasury", 10.0)), false),
			float(act.get("cost_per_turn_ore", 2.0)),
			st_note
		]
		cost_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cost_line.add_theme_font_size_override("font_size", 24)
		cost_line.add_theme_color_override("font_color", dng_col if is_stalled else (pal["text_secondary"] as Color))
		if mono_f != null:
			cost_line.add_theme_font_override("font", mono_f)
		av.add_child(cost_line)

		var pause_btn: Button = Button.new()
		pause_btn.name = "TogglePauseMegaprojectBtn"
		pause_btn.text = "RETOMAR OBRA NACIONAL" if is_paused else "PAUSAR OBRA (PRESERVA PROGRESSO)"
		pause_btn.custom_minimum_size = Vector2(0, 96)
		pause_btn.add_theme_font_size_override("font_size", 25)
		if disp_f != null:
			pause_btn.add_theme_font_override("font", disp_f)
		UIFxScript.style_secondary(pause_btn, era, ok_col if is_paused else warn_col, pal["text_primary"] as Color, 16, 10, 14)
		IconRegistryScript.apply_button_icon(pause_btn, "play" if is_paused else "pause", ok_col if is_paused else warn_col)
		pause_btn.pressed.connect(func() -> void: megaproject_pause_toggled.emit())
		UIFxScript.bind_button(pause_btn, _audio_mgr, "click")
		av.add_child(pause_btn)

	var projects: Array = MegaprojectSystemScript.get_available_projects(_state_ref, cat)
	for mp_var: Variant in projects:
		var mp: Dictionary = mp_var as Dictionary
		var mid: String = str(mp.get("id", ""))
		if bool(mp.get("is_active", false)):
			continue
		var comp_cnt: int = int(mp.get("completed_count", 0))
		var can_start: bool = bool(mp.get("available_to_start", false))
		var saved_p: int = int(mp.get("saved_progress", 0))
		var dur_t: int = int(mp.get("duration_turns", 10))

		if comp_cnt > 0 and not can_start:
			mv.add_child(IconRegistryScript.make_icon_label_row(
				"check",
				"%s — CONCLUÍDO (%s)" % [str(mp.get("name", mid)), str(mp.get("effects_summary", ""))],
				ok_col,
				ok_col,
				25,
				22
			))
			continue

		var item_hair: ColorRect = ColorRect.new()
		item_hair.custom_minimum_size = Vector2(0, 1)
		item_hair.color = Color(1.0, 1.0, 1.0, 0.08)
		mv.add_child(item_hair)

		var p_hdr: HBoxContainer = HBoxContainer.new()
		mv.add_child(p_hdr)

		var p_title: Label = Label.new()
		var cnt_tag: String = (" (×%d)" % comp_cnt) if comp_cnt > 0 else ""
		p_title.text = "%s%s" % [str(mp.get("name", mid)), cnt_tag]
		p_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		p_title.add_theme_font_size_override("font_size", 28)
		p_title.add_theme_color_override("font_color", pal["text_primary"] as Color)
		if disp_f != null:
			p_title.add_theme_font_override("font", disp_f)
		p_hdr.add_child(p_title)

		var p_dur: Label = Label.new()
		p_dur.text = "%d/%dT" % [saved_p, dur_t] if saved_p > 0 else "%d TURNOS" % dur_t
		p_dur.add_theme_font_size_override("font_size", 25)
		p_dur.add_theme_color_override("font_color", sec_accent)
		if mono_f != null:
			p_dur.add_theme_font_override("font", mono_f)
		p_hdr.add_child(p_dur)

		var p_eff: Label = Label.new()
		p_eff.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		p_eff.text = "%s\nCusto por turno: -%s/T · -%.0f MIN/T" % [
			str(mp.get("effects_summary", str(mp.get("description", "")))),
			CurrencyFormatterScript.fmt(float(mp.get("cost_per_turn_treasury", 10.0)), false),
			float(mp.get("cost_per_turn_ore", 2.0))
		]
		p_eff.add_theme_font_size_override("font_size", 25)
		p_eff.add_theme_color_override("font_color", pal["text_secondary"] as Color)
		mv.add_child(p_eff)

		var start_btn: Button = Button.new()
		start_btn.name = "StartMegaproject_%s" % mid
		var s_fee: float = float(mp.get("start_cost_treasury", 15.0))
		if saved_p > 0:
			start_btn.text = "RETOMAR OBRA (%d/%dT) · SEM CUSTO INICIAL" % [saved_p, dur_t]
		else:
			start_btn.text = "INICIAR OBRA · ENTRADA %s" % CurrencyFormatterScript.fmt(s_fee)
		start_btn.custom_minimum_size = Vector2(0, 104)
		start_btn.add_theme_font_size_override("font_size", 26)
		if disp_f != null:
			start_btn.add_theme_font_override("font", disp_f)
		UIFxScript.style_primary(start_btn, era, sec_accent, true, 18, 12, 14)
		IconRegistryScript.apply_button_icon(start_btn, "building", Color("#0D1014"))
		var captured_mid: String = mid
		start_btn.pressed.connect(func() -> void: megaproject_start_requested.emit(captured_mid))
		UIFxScript.bind_button(start_btn, _audio_mgr, "turn_advance")
		mv.add_child(start_btn)

	if _state_ref.is_endgame_infinite or typeof(_state_ref.achieved_victory_record) == TYPE_DICTIONARY:
		var exp_btn: Button = Button.new()
		exp_btn.name = "CountryExportEmpireBtn"
		exp_btn.text = "EXPORTAR RESUMO DO IMPÉRIO (JSON)"
		exp_btn.custom_minimum_size = Vector2(0, 104)
		exp_btn.add_theme_font_size_override("font_size", 25)
		if disp_f != null:
			exp_btn.add_theme_font_override("font", disp_f)
		UIFxScript.style_secondary(exp_btn, era, era_accent, pal["text_primary"] as Color, 16, 12, 14)
		IconRegistryScript.apply_button_icon(exp_btn, "document", era_accent)
		exp_btn.pressed.connect(func() -> void: export_empire_requested.emit())
		UIFxScript.bind_button(exp_btn, _audio_mgr, "click")
		mv.add_child(exp_btn)


func _build_oil_industry_card(era: int, pal: Dictionary, disp_f: Font, mono_f: Font, cur_oil: float, oil_delta: float) -> void:
	var warn_col: Color = pal["warn"] as Color
	var ok_col: Color = pal["ok"] as Color
	var dng_col: Color = pal["danger"] as Color
	var oil_critical: bool = (cur_oil < 10.0 or oil_delta < -0.5)
	var cur_lvl: int = clampi(int(_state_ref.oil_industry_level), 0, 3)
	var cur_bonus: float = EconomySystemScript.get_oil_industry_bonus(cur_lvl)
	var next_tier: Dictionary = EconomySystemScript.get_next_oil_industry_tier(_state_ref)

	var o_card: PanelContainer = PanelContainer.new()
	o_card.name = "OilIndustryCard"
	o_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 24, dng_col if oil_critical else warn_col, 18))
	_content.add_child(o_card)

	var ov: VBoxContainer = VBoxContainer.new()
	ov.add_theme_constant_override("separation", 12)
	o_card.add_child(ov)

	ov.add_child(TacticalDividerScript.new().setup("INDÚSTRIA PETROLÍFERA NACIONAL · NÍVEL %d/3" % cur_lvl, era, dng_col if oil_critical else warn_col))

	var alert_prefix: String = "ALERTA DE COMBUSTÍVEL: Estoque crítico (%.0f) — expanda refinarias próprias ou compre no Mercado Global!\n" % cur_oil if oil_critical else ""
	ov.add_child(IconRegistryScript.make_icon_label_row(
		"warning" if oil_critical else "refinery",
		"%sProdução estatal própria ativa: +%d Petróleo/turno permanente (Nível %d de 3)." % [
			alert_prefix,
			int(roundf(cur_bonus)),
			cur_lvl
		],
		dng_col if oil_critical else warn_col,
		dng_col if oil_critical else (pal["text_primary"] as Color),
		27,
		24
	))

	if next_tier.is_empty():
		ov.add_child(IconRegistryScript.make_icon_label_row(
			"check",
			"Autossuficiência Energética Plena alcançada (+10 Petróleo/T permanentes + combustíveis sintéticos).",
			ok_col,
			ok_col,
			27,
			24
		))
	else:
		var desc_lbl: Label = Label.new()
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var req_rd_val: float = float(next_tier.get("req_rd", 0.0))
		var rd_req_txt: String = (" · %.0f P&D" % req_rd_val) if req_rd_val > 0.0 else ""
		desc_lbl.text = "Próxima etapa: %s — %s\nRequisitos: %s · Indústria ≥ %.0f%s → Eleva para +%d Petróleo/T." % [
			str(next_tier.get("name", "")),
			str(next_tier.get("description", "")),
			CurrencyFormatterScript.fmt(float(next_tier.get("cost_treasury", 35.0))),
			float(next_tier.get("req_industry", 30.0)),
			rd_req_txt,
			int(roundf(float(next_tier.get("oil_bonus_total", 3.0))))
		]
		desc_lbl.add_theme_font_size_override("font_size", 26)
		desc_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
		if mono_f != null:
			desc_lbl.add_theme_font_override("font", mono_f)
		ov.add_child(desc_lbl)

		var up_btn: Button = Button.new()
		up_btn.name = "UpgradeOilIndustryButton"
		up_btn.text = "INVESTIR NA INDÚSTRIA PETROLÍFERA (NÍVEL %d/3) · %s" % [
			int(next_tier.get("level", cur_lvl + 1)),
			CurrencyFormatterScript.fmt(float(next_tier.get("cost_treasury", 35.0)))
		]
		up_btn.custom_minimum_size = Vector2(0, 120)
		up_btn.add_theme_font_size_override("font_size", 27)
		if disp_f != null:
			up_btn.add_theme_font_override("font", disp_f)
		UIFxScript.style_primary(up_btn, era, warn_col, true, 20, 14, 16)
		IconRegistryScript.apply_button_icon(up_btn, "refinery", Color("#0D1014"))
		up_btn.pressed.connect(func() -> void: oil_industry_upgrade_requested.emit())
		UIFxScript.bind_button(up_btn, _audio_mgr, "turn_advance")
		ov.add_child(up_btn)


func _build_global_market_card(cat: RefCounted, era: int, pal: Dictionary, disp_f: Font, mono_f: Font) -> void:
	var era_accent: Color = pal["accent"] as Color
	var ok_col: Color = pal["ok"] as Color
	var dng_col: Color = pal["danger"] as Color

	var m_card: PanelContainer = PanelContainer.new()
	m_card.name = "GlobalMarketCard"
	m_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 24, Color(0, 0, 0, 0), 18))
	_content.add_child(m_card)

	var mv: VBoxContainer = VBoxContainer.new()
	mv.add_theme_constant_override("separation", 14)
	m_card.add_child(mv)

	mv.add_child(TacticalDividerScript.new().setup("MERCADO GLOBAL DE RECURSOS (LOTE +12)", era, era_accent))

	var res_tabs: HBoxContainer = HBoxContainer.new()
	res_tabs.add_theme_constant_override("separation", 10)
	mv.add_child(res_tabs)

	for rk_meta_var: Variant in [
		{"key": "oil", "label": "PETRÓLEO"},
		{"key": "ore", "label": "MINÉRIO"},
		{"key": "food", "label": "ALIMENTOS"}
	]:
		var rm: Dictionary = rk_meta_var as Dictionary
		var r_key: String = str(rm["key"])
		var r_btn: Button = Button.new()
		r_btn.name = "MarketTab_%s" % r_key
		r_btn.text = str(rm["label"])
		r_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r_btn.custom_minimum_size = Vector2(0, 96)
		r_btn.add_theme_font_size_override("font_size", 27)
		if disp_f != null:
			r_btn.add_theme_font_override("font", disp_f)
		if r_key == _selected_market_resource:
			UIFxScript.style_primary(r_btn, era, era_accent, true, 12, 10, 14)
		else:
			UIFxScript.style_secondary(r_btn, era, Color(0, 0, 0, 0), pal["text_secondary"] as Color, 12, 10, 14)
		r_btn.pressed.connect(func() -> void:
			_selected_market_resource = r_key
			_rebuild_ui()
		)
		UIFxScript.bind_button(r_btn, _audio_mgr, "click")
		res_tabs.add_child(r_btn)

	var offers: Array = MarketSystemScript.list_offers(_state_ref, cat, _selected_market_resource)
	var shown: int = mini(5, offers.size())
	for idx: int in range(shown):
		var off: Dictionary = offers[idx] as Dictionary
		var cid: String = str(off.get("country_id", ""))
		var blocked: bool = bool(off.get("blocked", false))
		var bought: bool = bool(off.get("already_bought_this_turn", false))
		var price: float = float(off.get("price", 20.0))

		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		mv.add_child(row)

		var left_col: VBoxContainer = VBoxContainer.new()
		left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		left_col.add_theme_constant_override("separation", 4)
		row.add_child(left_col)

		var cname_lbl: Label = Label.new()
		cname_lbl.text = "%s (Prod. +%.0f)" % [str(off.get("country_name", "")), float(off.get("base_output", 0.0))]
		cname_lbl.add_theme_font_size_override("font_size", 28)
		cname_lbl.add_theme_color_override("font_color", dng_col if blocked else (pal["text_primary"] as Color))
		left_col.add_child(cname_lbl)

		var tier_lbl: Label = Label.new()
		tier_lbl.text = str(off.get("tier_label", ""))
		tier_lbl.add_theme_font_size_override("font_size", 25)
		var tier_col: Color = dng_col if blocked else (ok_col if price < 20.0 else (pal["text_secondary"] as Color))
		tier_lbl.add_theme_color_override("font_color", tier_col)
		if mono_f != null:
			tier_lbl.add_theme_font_override("font", mono_f)
		left_col.add_child(tier_lbl)

		var buy_btn: Button = Button.new()
		buy_btn.name = "BuyMarket_%s_%s" % [cid, _selected_market_resource]
		buy_btn.custom_minimum_size = Vector2(280, 96)
		buy_btn.add_theme_font_size_override("font_size", 26)
		if disp_f != null:
			buy_btn.add_theme_font_override("font", disp_f)

		if blocked:
			buy_btn.text = "BLOQUEADO"
			buy_btn.disabled = true
			UIFxScript.style_secondary(buy_btn, era, dng_col, dng_col, 14, 10, 14)
			IconRegistryScript.apply_button_icon(buy_btn, "close", dng_col)
		elif bought:
			buy_btn.text = "ADQUIRIDO"
			buy_btn.disabled = true
			UIFxScript.style_secondary(buy_btn, era, ok_col, ok_col, 14, 10, 14)
			IconRegistryScript.apply_button_icon(buy_btn, "check", ok_col)
		else:
			buy_btn.text = "COMPRAR · %s" % CurrencyFormatterScript.fmt(price)
			UIFxScript.style_secondary(buy_btn, era, era_accent, pal["text_primary"] as Color, 14, 10, 14)
			var res_k: String = _selected_market_resource
			buy_btn.pressed.connect(func() -> void: market_purchase_requested.emit(cid, res_k))
			UIFxScript.bind_button(buy_btn, _audio_mgr, "click")

		row.add_child(buy_btn)


func _build_occupied_territories_card(cat: RefCounted, era: int, pal: Dictionary, disp_f: Font, mono_f: Font) -> void:
	var warn_col: Color = pal["warn"] as Color
	var ok_col: Color = pal["ok"] as Color
	var dng_col: Color = pal["danger"] as Color

	var occ_card: PanelContainer = PanelContainer.new()
	occ_card.name = "OccupiedTerritoriesCard"
	occ_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 24, warn_col, 18))
	_content.add_child(occ_card)

	var ov: VBoxContainer = VBoxContainer.new()
	ov.add_theme_constant_override("separation", 12)
	occ_card.add_child(ov)
	ov.add_child(TacticalDividerScript.new().setup("TERRITÓRIOS OCUPADOS & DOUTRINA", era, warn_col))

	for occ_id: String in _state_ref.conquered_tributes.keys():
		var trib: Dictionary = _state_ref.conquered_tributes[occ_id] as Dictionary
		var doc: String = str(trib.get("doctrine", "cooperative"))
		var c_name: String = str(cat.get_country(occ_id).get("name", occ_id.to_upper()))

		var lbl: Label = Label.new()
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lbl.text = "%s — +%.1f Min, +%.1f Pet, +%.1f Ali, +%s" % [
			c_name,
			float(trib.get("ore", 0.0)),
			float(trib.get("oil", 0.0)),
			float(trib.get("food", 0.0)),
			CurrencyFormatterScript.fmt_rate(float(trib.get("treasury", 5.0)), false)
		]
		lbl.add_theme_font_size_override("font_size", 27)
		lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
		if mono_f != null:
			lbl.add_theme_font_override("font", mono_f)
		ov.add_child(lbl)

		var d_row: HBoxContainer = HBoxContainer.new()
		d_row.add_theme_constant_override("separation", 12)
		ov.add_child(d_row)

		var coop_btn: Button = Button.new()
		coop_btn.text = "COOPERATIVA (30%)"
		coop_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		coop_btn.custom_minimum_size = Vector2(0, 96)
		coop_btn.add_theme_font_size_override("font_size", 26)
		if disp_f != null:
			coop_btn.add_theme_font_override("font", disp_f)
		if doc == "cooperative":
			UIFxScript.style_primary(coop_btn, era, ok_col, true, 12, 10, 14)
		else:
			UIFxScript.style_secondary(coop_btn, era, Color(0, 0, 0, 0), pal["text_secondary"] as Color, 12, 10, 14)
		coop_btn.pressed.connect(func() -> void: occupation_doctrine_changed.emit(occ_id, "cooperative"))
		UIFxScript.bind_button(coop_btn, _audio_mgr, "click")
		d_row.add_child(coop_btn)

		var ext_btn: Button = Button.new()
		ext_btn.text = "EXTRAÇÃO MILITAR (70%)"
		ext_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ext_btn.custom_minimum_size = Vector2(0, 96)
		ext_btn.add_theme_font_size_override("font_size", 26)
		if disp_f != null:
			ext_btn.add_theme_font_override("font", disp_f)
		if doc == "extractive":
			UIFxScript.style_primary(ext_btn, era, dng_col, false, 12, 10, 14)
		else:
			UIFxScript.style_secondary(ext_btn, era, Color(0, 0, 0, 0), pal["text_secondary"] as Color, 12, 10, 14)
		ext_btn.pressed.connect(func() -> void: occupation_doctrine_changed.emit(occ_id, "extractive"))
		UIFxScript.bind_button(ext_btn, _audio_mgr, "click")
		d_row.add_child(ext_btn)

	UIFxScript.enable_touch_scroll_passthrough(_root_margin)


func _add_pillar_gradient(
	parent: VBoxContainer,
	label_text: String,
	val: float,
	delta_per_turn: float,
	warn_threshold: float,
	preset: String,
	pal: Dictionary,
	mono_f: Font
) -> void:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	parent.add_child(box)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)

	var lbl: Label = Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 30)
	lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
	row.add_child(lbl)

	var low: bool = (val < warn_threshold)
	var val_lbl: Label = Label.new()
	val_lbl.text = "%.1f" % val
	val_lbl.add_theme_font_size_override("font_size", 32)
	val_lbl.add_theme_color_override("font_color", (pal["danger"] if low else pal["text_primary"]) as Color)
	if mono_f != null:
		val_lbl.add_theme_font_override("font", mono_f)
	row.add_child(val_lbl)

	var d_col: Color = pal["text_secondary"] as Color
	if delta_per_turn > 0.04:
		d_col = pal["ok"] as Color
	elif delta_per_turn < -0.04:
		d_col = pal["danger"] as Color

	var dlbl: Label = Label.new()
	dlbl.text = "%+.1f/T" % delta_per_turn
	dlbl.custom_minimum_size = Vector2(118, 0)
	dlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	dlbl.add_theme_font_size_override("font_size", 27)
	dlbl.add_theme_color_override("font_color", d_col)
	if mono_f != null:
		dlbl.add_theme_font_override("font", mono_f)
	row.add_child(dlbl)

	var eff_preset: String = "coral" if low else preset
	var gbar: Control = GradientProgressBarScript.new().setup(val, 100.0, eff_preset, warn_threshold / 100.0, 22.0)
	box.add_child(gbar)


func _build_clean_stock_col(
	icon_path: String,
	current_val: float,
	delta_val: float,
	short_label: String,
	accent_col: Color,
	ok_col: Color,
	dng_col: Color,
	mono_f: Font
) -> VBoxContainer:
	var tv: VBoxContainer = VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 4)

	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	tv.add_child(top)

	var tex: Texture2D = ResourceCacheScript.get_texture(icon_path)
	if tex != null:
		var ir: TextureRect = TextureRect.new()
		ir.texture = tex
		ir.custom_minimum_size = Vector2(28, 28)
		ir.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ir.modulate = accent_col
		top.add_child(ir)

	var num_lbl: Label = Label.new()
	num_lbl.text = "%.0f" % current_val
	num_lbl.add_theme_font_size_override("font_size", 36)
	num_lbl.add_theme_color_override("font_color", HollowayThemeScript.TEXT_PRIMARY)
	if mono_f != null:
		num_lbl.add_theme_font_override("font", mono_f)
	top.add_child(num_lbl)

	var sub: Label = Label.new()
	sub.text = "%s %+.1f" % [short_label, delta_val]
	sub.add_theme_font_size_override("font_size", 25)
	sub.add_theme_color_override("font_color", ok_col if delta_val >= 0.0 else dng_col)
	if mono_f != null:
		sub.add_theme_font_override("font", mono_f)
	tv.add_child(sub)

	return tv


func _adjust_sector(sector_key: String, delta: int) -> void:
	var keys: Array[String] = ["defense", "industry", "health", "science"]
	var current_val: int = int(_draft_budget[sector_key])
	var target_val: int = clampi(current_val + delta, 5, 70)
	var actual_delta: int = target_val - current_val
	if actual_delta == 0:
		return

	var other_key: String = ""
	var best_metric: int = -1 if actual_delta > 0 else 999
	for k: String in keys:
		if k == sector_key:
			continue
		var v: int = int(_draft_budget[k])
		if actual_delta > 0 and v > best_metric and v - actual_delta >= 5:
			best_metric = v
			other_key = k
		elif actual_delta < 0 and v < best_metric and v - actual_delta <= 70:
			best_metric = v
			other_key = k

	if other_key.is_empty():
		return

	_draft_budget[sector_key] = target_val
	_draft_budget[other_key] = int(_draft_budget[other_key]) - actual_delta
	_commit_budget()


func _commit_budget() -> void:
	budget_updated.emit(
		int(_draft_budget["defense"]),
		int(_draft_budget["industry"]),
		int(_draft_budget["health"]),
		int(_draft_budget["science"]),
		float(_draft_budget["spending_rate"])
	)


func _open_country_help() -> void:
	help_requested.emit("COMO FUNCIONA A GESTÃO NACIONAL", [
		{
			"title": "Megaprojetos Nacionais, Petróleo & Freios Imperiais",
			"color": HollowayThemeScript.STATUS_OK,
			"body": "Construa Megaprojetos Nacionais (8–14 turnos com pausa sem perda de progresso), expanda a Indústria Petrolífera Nacional (até +10 Petróleo/T permanentes) e monitore Custo de Império e Fadiga de Guerra."
		}
	])
