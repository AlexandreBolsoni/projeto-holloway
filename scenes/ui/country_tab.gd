class_name CountryTab
extends Control
## Gestão Nacional (País) — Pilares, Orçamento, Mercado Global de Recursos & Doutrina de Territórios Ocupados.

signal budget_updated(defense: int, industry: int, health: int, science: int, spending_rate: float)
signal market_purchase_requested(seller_id: String, resource_key: String)
signal occupation_doctrine_changed(country_id: String, doctrine: String)
signal help_requested(title: String, items: Array)

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const GameStateScript = preload("res://core/game_state.gd")
const CatalogLoaderScript = preload("res://core/catalog_loader.gd")
const CabinetSystemScript = preload("res://core/cabinet_system.gd")
const EconomySystemScript = preload("res://core/economy_system.gd")
const MarketSystemScript = preload("res://core/market_system.gd")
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
	_bg_rect.color = Color(HollowayThemeScript.BG_OCEAN.r, HollowayThemeScript.BG_OCEAN.g, HollowayThemeScript.BG_OCEAN.b, 0.96)
	_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_bg_rect)
	add_child(HollowayThemeScript.create_subtle_grain_overlay())

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	_root_margin = MarginContainer.new()
	_root_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root_margin.add_theme_constant_override("margin_left", 22)
	_root_margin.add_theme_constant_override("margin_right", 22)
	_root_margin.add_theme_constant_override("margin_top", 20)
	_root_margin.add_theme_constant_override("margin_bottom", 28)
	scroll.add_child(_root_margin)

	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 18)
	_root_margin.add_child(_content)

	resized.connect(_update_fill_height)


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


func compute_live_forecast() -> Dictionary:
	if _state_ref == null:
		return {}
	var cat: RefCounted = _get_active_catalog()

	var sim_state: RefCounted = GameStateScript.from_dict(_state_ref.to_dict())
	sim_state.budget["defense"] = int(_draft_budget["defense"])
	sim_state.budget["industry"] = int(_draft_budget["industry"])
	sim_state.budget["health"] = int(_draft_budget["health"])
	sim_state.budget["science"] = int(_draft_budget["science"])
	sim_state.budget["spending_rate"] = float(_draft_budget["spending_rate"])

	var mults: Dictionary = CabinetSystemScript.compute_multipliers(sim_state, cat)
	return EconomySystemScript.process_turn(sim_state, cat, mults)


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
		_bg_rect.color = Color(base_c.r, base_c.g, base_c.b, 0.96)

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
	title_lbl.add_theme_font_size_override("font_size", 44)
	title_lbl.add_theme_color_override("font_color", era_accent)
	if disp_f != null:
		title_lbl.add_theme_font_override("font", disp_f)
	title_col.add_child(title_lbl)

	var subtitle_lbl: Label = Label.new()
	subtitle_lbl.text = "Telemetria econômica, mercado global e orçamento trimestral."
	subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle_lbl.add_theme_font_size_override("font_size", 26)
	subtitle_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	title_col.add_child(subtitle_lbl)

	var help_btn: Button = Button.new()
	help_btn.name = "CountryHelpButton"
	help_btn.text = "?"
	help_btn.custom_minimum_size = Vector2(100, 100)
	help_btn.add_theme_font_size_override("font_size", 34)
	UIFxScript.style_tertiary(help_btn, era_accent, 14, 12, 18)
	var help_tex: Texture2D = _load_icon(ICON_HELP)
	if help_tex != null:
		help_btn.text = ""
		help_btn.icon = help_tex
		help_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		help_btn.expand_icon = true
		help_btn.add_theme_color_override("icon_normal_color", era_accent)
	help_btn.pressed.connect(_open_country_help)
	UIFxScript.bind_button(help_btn, _audio_mgr, "click")
	hdr_row.add_child(help_btn)

	if not _market_feedback_msg.is_empty():
		var fb_lbl: Label = Label.new()
		fb_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fb_lbl.text = _market_feedback_msg
		fb_lbl.add_theme_font_size_override("font_size", 25)
		fb_lbl.add_theme_color_override("font_color", era_accent)
		_content.add_child(fb_lbl)

	# 1. Active Advance Warnings Card
	if not _state_ref.active_warnings.is_empty():
		var w_card: PanelContainer = PanelContainer.new()
		w_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 22, warn_col, 18))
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
			wt.add_theme_font_size_override("font_size", 29)
			wt.add_theme_color_override("font_color", pal["text_primary"] as Color)
			top_w.add_child(wt)

			var clbl: Label = Label.new()
			clbl.text = "1T · IMINENTE" if urgent else "%d TURNOS" % turns_left
			clbl.add_theme_font_size_override("font_size", 24)
			clbl.add_theme_color_override("font_color", w_col)
			if mono_f != null:
				clbl.add_theme_font_override("font", mono_f)
			top_w.add_child(clbl)

			var wm: Label = Label.new()
			wm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			wm.text = str(w.get("message", ""))
			wm.add_theme_font_size_override("font_size", 26)
			wm.add_theme_color_override("font_color", pal["text_secondary"] as Color)
			wv.add_child(wm)

	# 2. Fiscal Forecast Card
	var gross_rev: float = float(forecast.get("gross_revenue", 0.0))
	var net_tr: float = float(forecast.get("net_treasury", 0.0))
	var total_maint: float = roundf((gross_rev - net_tr) * 10.0) / 10.0
	var net_col: Color = ok_col if net_tr >= 0.0 else dng_col

	var fiscal_card: PanelContainer = PanelContainer.new()
	fiscal_card.name = "FiscalForecastCard"
	fiscal_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 22, dng_col if net_tr < 0.0 else Color(0, 0, 0, 0), 18))
	_content.add_child(fiscal_card)

	var fv: VBoxContainer = VBoxContainer.new()
	fv.add_theme_constant_override("separation", 8)
	fiscal_card.add_child(fv)

	var fh_row: HBoxContainer = HBoxContainer.new()
	fh_row.add_theme_constant_override("separation", 10)
	fv.add_child(fh_row)

	var f_icon: Texture2D = _load_icon(ICON_TREASURY)
	if f_icon != null:
		var fir: TextureRect = TextureRect.new()
		fir.texture = f_icon
		fir.custom_minimum_size = Vector2(28, 28)
		fir.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		fir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		fir.modulate = era_accent
		fh_row.add_child(fir)

	var fh_lbl: Label = Label.new()
	fh_lbl.text = "BALANÇO FISCAL PREVISTO"
	fh_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fh_lbl.add_theme_font_size_override("font_size", 28)
	fh_lbl.add_theme_color_override("font_color", era_accent)
	if disp_f != null:
		fh_lbl.add_theme_font_override("font", disp_f)
	fh_row.add_child(fh_lbl)

	var net_lbl: Label = Label.new()
	net_lbl.text = CurrencyFormatterScript.fmt_rate(net_tr, true)
	net_lbl.add_theme_font_size_override("font_size", 36)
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
	eq_lbl.add_theme_font_size_override("font_size", 26)
	eq_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	if mono_f != null:
		eq_lbl.add_theme_font_override("font", mono_f)
	fv.add_child(eq_lbl)

	# 3. Strategic Pillars Card + Stockpile Row
	var pillars_card: PanelContainer = PanelContainer.new()
	pillars_card.name = "PillarsForecastCard"
	pillars_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 22, Color(0, 0, 0, 0), 18))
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
	stock_row.add_theme_constant_override("separation", 16)
	pv.add_child(stock_row)

	stock_row.add_child(_build_clean_stock_col(ICON_ORE, float(stock.get("ore", 0.0)), float(forecast.get("ore_delta", 0.0)), "MINÉRIO", era_accent, ok_col, dng_col, mono_f))
	stock_row.add_child(_build_clean_stock_col(ICON_OIL, float(stock.get("oil", 0.0)), float(forecast.get("oil_delta", 0.0)), "PETRÓLEO", warn_col, ok_col, dng_col, mono_f))
	stock_row.add_child(_build_clean_stock_col(ICON_FOOD, float(stock.get("food", 0.0)), float(forecast.get("food_delta", 0.0)), "ALIMENTOS", ok_col, ok_col, dng_col, mono_f))
	stock_row.add_child(_build_clean_stock_col(ICON_SCIENCE, float(n.get("research_points", 0.0)), float(forecast.get("research_points_gain", 0.0)), "P&D ACUM.", sec_accent, ok_col, dng_col, mono_f))

	# 3B. Global Resource Market Card (Exporters + Blocked Enemies in Red!)
	_build_global_market_card(cat, era, pal, disp_f, mono_f)

	# 3C. Occupied Territories & Occupation Doctrine Switch (when conquered territories exist)
	if not _state_ref.conquered_tributes.is_empty():
		_build_occupied_territories_card(cat, era, pal, disp_f, mono_f)

	# Campaign Promises Card
	if not _state_ref.campaign_promises.is_empty():
		var p_card: PanelContainer = PanelContainer.new()
		p_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 22, sec_accent, 18))
		_content.add_child(p_card)

		var pr_box: VBoxContainer = VBoxContainer.new()
		pr_box.add_theme_constant_override("separation", 8)
		p_card.add_child(pr_box)
		pr_box.add_child(TacticalDividerScript.new().setup("COMPROMISSOS DE CAMPANHA (ATÉ T4)", era, sec_accent))

		for prom_var: Variant in _state_ref.campaign_promises:
			var prom: Dictionary = prom_var as Dictionary
			var st: String = str(prom.get("status", "active"))
			var tag: String = "⏳ EM CURSO"
			var col: Color = pal["text_secondary"] as Color
			if st == "fulfilled":
				tag = "✓ CUMPRIDA (+8% Aprov., +$ 20M)"
				col = ok_col
			elif st == "broken":
				tag = "✕ QUEBRADA (-10% Aprov.)"
				col = dng_col
			var pl: Label = Label.new()
			pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			pl.text = "• %s — %s" % [str(prom.get("title", "")), tag]
			pl.add_theme_font_size_override("font_size", 26)
			pl.add_theme_color_override("font_color", col)
			pr_box.add_child(pl)

	# 4. Budget Allocation Card
	var budget_card: PanelContainer = PanelContainer.new()
	budget_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 22, Color(0, 0, 0, 0), 18))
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
		slbl.add_theme_font_size_override("font_size", 28)
		slbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
		top_r.add_child(slbl)

		var plbl: Label = Label.new()
		plbl.text = "%d%%" % pct
		plbl.add_theme_font_size_override("font_size", 31)
		plbl.add_theme_color_override("font_color", rail_col)
		if mono_f != null:
			plbl.add_theme_font_override("font", mono_f)
		top_r.add_child(plbl)

		var s_bar: Control = GradientProgressBarScript.new().setup(float(pct), 70.0, str(s["preset"]), -1.0, 20.0)
		meter_col.add_child(s_bar)

		var stepper_shell: PanelContainer = PanelContainer.new()
		var step_sb: StyleBoxFlat = StyleBoxFlat.new()
		step_sb.bg_color = pal["elevated"] as Color
		step_sb.border_color = Color(rail_col.r, rail_col.g, rail_col.b, 0.35)
		step_sb.set_border_width_all(1)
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
		minus_btn.custom_minimum_size = Vector2(96, 116)
		minus_btn.add_theme_font_size_override("font_size", 36)
		UIFxScript.style_tertiary(minus_btn, pal["text_primary"] as Color, 0, 0, 12)
		minus_btn.pressed.connect(func() -> void: _adjust_sector(key, -5))
		UIFxScript.bind_button(minus_btn, _audio_mgr, "click")
		step_hbox.add_child(minus_btn)

		var mid_sep: ColorRect = ColorRect.new()
		mid_sep.custom_minimum_size = Vector2(1, 56)
		mid_sep.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mid_sep.color = Color(1.0, 1.0, 1.0, 0.14)
		step_hbox.add_child(mid_sep)

		var plus_btn: Button = Button.new()
		plus_btn.text = "+"
		plus_btn.tooltip_text = "+5%"
		plus_btn.custom_minimum_size = Vector2(96, 116)
		plus_btn.add_theme_font_size_override("font_size", 36)
		UIFxScript.style_tertiary(plus_btn, rail_col, 0, 0, 12)
		plus_btn.pressed.connect(func() -> void: _adjust_sector(key, 5))
		UIFxScript.bind_button(plus_btn, _audio_mgr, "click")
		step_hbox.add_child(plus_btn)

	bv.add_child(TacticalDividerScript.new().setup("POSTURA FISCAL DO ESTADO", era, pal["text_secondary"] as Color))

	var switch_housing: PanelContainer = PanelContainer.new()
	var sw_sb: StyleBoxFlat = StyleBoxFlat.new()
	sw_sb.bg_color = pal["base"] as Color
	sw_sb.border_color = Color(1.0, 1.0, 1.0, 0.10)
	sw_sb.set_border_width_all(1)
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
		rb.custom_minimum_size = Vector2(0, 118)
		rb.add_theme_font_size_override("font_size", 25)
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

	_update_fill_height()


func _build_global_market_card(cat: RefCounted, era: int, pal: Dictionary, disp_f: Font, mono_f: Font) -> void:
	var era_accent: Color = pal["accent"] as Color
	var ok_col: Color = pal["ok"] as Color
	var dng_col: Color = pal["danger"] as Color

	var m_card: PanelContainer = PanelContainer.new()
	m_card.name = "GlobalMarketCard"
	m_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 22, Color(0, 0, 0, 0), 18))
	_content.add_child(m_card)

	var mv: VBoxContainer = VBoxContainer.new()
	mv.add_theme_constant_override("separation", 12)
	m_card.add_child(mv)

	mv.add_child(TacticalDividerScript.new().setup("MERCADO GLOBAL DE RECURSOS (LOTE +12)", era, era_accent))

	var res_tabs: HBoxContainer = HBoxContainer.new()
	res_tabs.add_theme_constant_override("separation", 8)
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
		r_btn.custom_minimum_size = Vector2(0, 92)
		r_btn.add_theme_font_size_override("font_size", 25)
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
		left_col.add_theme_constant_override("separation", 2)
		row.add_child(left_col)

		var cname_lbl: Label = Label.new()
		cname_lbl.text = "%s (Prod. +%.0f)" % [str(off.get("country_name", "")), float(off.get("base_output", 0.0))]
		cname_lbl.add_theme_font_size_override("font_size", 26)
		cname_lbl.add_theme_color_override("font_color", dng_col if blocked else (pal["text_primary"] as Color))
		left_col.add_child(cname_lbl)

		var tier_lbl: Label = Label.new()
		tier_lbl.text = str(off.get("tier_label", ""))
		tier_lbl.add_theme_font_size_override("font_size", 22)
		var tier_col: Color = dng_col if blocked else (ok_col if price < 20.0 else (pal["text_secondary"] as Color))
		tier_lbl.add_theme_color_override("font_color", tier_col)
		if mono_f != null:
			tier_lbl.add_theme_font_override("font", mono_f)
		left_col.add_child(tier_lbl)

		var buy_btn: Button = Button.new()
		buy_btn.name = "BuyMarket_%s_%s" % [cid, _selected_market_resource]
		buy_btn.custom_minimum_size = Vector2(268, 94)
		buy_btn.add_theme_font_size_override("font_size", 23)
		if disp_f != null:
			buy_btn.add_theme_font_override("font", disp_f)

		if blocked:
			buy_btn.text = "✕ BLOQUEADO"
			buy_btn.disabled = true
			UIFxScript.style_secondary(buy_btn, era, dng_col, dng_col, 14, 10, 14)
		elif bought:
			buy_btn.text = "✓ ADQUIRIDO"
			buy_btn.disabled = true
			UIFxScript.style_secondary(buy_btn, era, ok_col, ok_col, 14, 10, 14)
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
	occ_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 22, warn_col, 18))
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
		lbl.add_theme_font_size_override("font_size", 25)
		lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
		if mono_f != null:
			lbl.add_theme_font_override("font", mono_f)
		ov.add_child(lbl)

		var d_row: HBoxContainer = HBoxContainer.new()
		d_row.add_theme_constant_override("separation", 10)
		ov.add_child(d_row)

		var coop_btn: Button = Button.new()
		coop_btn.text = "COOPERATIVA (30%)"
		coop_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		coop_btn.custom_minimum_size = Vector2(0, 92)
		coop_btn.add_theme_font_size_override("font_size", 23)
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
		ext_btn.custom_minimum_size = Vector2(0, 92)
		ext_btn.add_theme_font_size_override("font_size", 23)
		if disp_f != null:
			ext_btn.add_theme_font_override("font", disp_f)
		if doc == "extractive":
			UIFxScript.style_primary(ext_btn, era, dng_col, false, 12, 10, 14)
		else:
			UIFxScript.style_secondary(ext_btn, era, Color(0, 0, 0, 0), pal["text_secondary"] as Color, 12, 10, 14)
		ext_btn.pressed.connect(func() -> void: occupation_doctrine_changed.emit(occ_id, "extractive"))
		UIFxScript.bind_button(ext_btn, _audio_mgr, "click")
		d_row.add_child(ext_btn)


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
	lbl.add_theme_font_size_override("font_size", 28)
	lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
	row.add_child(lbl)

	var low: bool = (val < warn_threshold)
	var val_lbl: Label = Label.new()
	val_lbl.text = "%.1f" % val
	val_lbl.add_theme_font_size_override("font_size", 30)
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
	dlbl.custom_minimum_size = Vector2(108, 0)
	dlbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	dlbl.add_theme_font_size_override("font_size", 25)
	dlbl.add_theme_color_override("font_color", d_col)
	if mono_f != null:
		dlbl.add_theme_font_override("font", mono_f)
	row.add_child(dlbl)

	var eff_preset: String = "coral" if low else preset
	var gbar: Control = GradientProgressBarScript.new().setup(val, 100.0, eff_preset, warn_threshold / 100.0, 20.0)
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

	var tex: Texture2D = _load_icon(icon_path)
	if tex != null:
		var ir: TextureRect = TextureRect.new()
		ir.texture = tex
		ir.custom_minimum_size = Vector2(24, 24)
		ir.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ir.modulate = accent_col
		top.add_child(ir)

	var num_lbl: Label = Label.new()
	num_lbl.text = "%.0f" % current_val
	num_lbl.add_theme_font_size_override("font_size", 34)
	num_lbl.add_theme_color_override("font_color", HollowayThemeScript.TEXT_PRIMARY)
	if mono_f != null:
		num_lbl.add_theme_font_override("font", mono_f)
	top.add_child(num_lbl)

	var sub: Label = Label.new()
	sub.text = "%s %+.1f" % [short_label, delta_val]
	sub.clip_text = true
	sub.add_theme_font_size_override("font_size", 22)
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
			"title": "Previsão ao Vivo, Mercado Global & Ocupação",
			"color": HollowayThemeScript.STATUS_OK,
			"body": "Importe lotes no Mercado Global (aliados têm desconto; inimigos em guerra/embargo ficam bloqueados em vermelho) e ajuste a doutrina de territórios ocupados."
		}
	])


static func _load_icon(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null
