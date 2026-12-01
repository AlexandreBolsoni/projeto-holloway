class_name ForceInspectorDrawer
extends ColorRect
## Painel Rápido de Inspeção de Forças & Arsenal no Mapa (Tanques, Aviões, Navios e Tropas):
## - Abre a partir dos 4 botões laterais do Mapa com 1 toque sem sair da visão estratégica.
## - Exibe modelos em serviço, poder de combate, eficiência da Era, consumo de petróleo,
##   fila de produção (Pausar/Cancelar), automação e atalhos rápidos (Produzir/Aposentar/Exportar/Recrutar).

signal produce_blueprint_requested(blueprint_id: String)
signal pause_order_requested(order_id: String)
signal cancel_order_requested(order_id: String)
signal retire_units_requested(blueprint_id: String, quantity: int)
signal export_units_requested(blueprint_id: String, quantity: int)
signal mobilize_division_requested()
signal auto_recruit_changed(enabled: bool, target_divisions: int)
signal open_workshop_requested(vehicle_type: String)
signal closed()

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const IconRegistryScript = preload("res://scenes/theme/icon_registry.gd")
const WeaponDesignerScript = preload("res://core/weapon_designer.gd")
const ProductionPlannerScript = preload("res://core/production_planner.gd")
const CabinetSystemScript = preload("res://core/cabinet_system.gd")
const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")
const GradientProgressBarScript = preload("res://scenes/ui/components/gradient_progress_bar.gd")
const TacticalDividerScript = preload("res://scenes/ui/components/tactical_divider.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

const CATEGORY_META: Dictionary = {
	"tank": {"title": "FORÇA BLINDADA · TANQUES", "icon": "tank", "vehicle_type": "tank"},
	"aircraft": {"title": "FORÇA AÉREA · AVIÕES", "icon": "aircraft", "vehicle_type": "aircraft"},
	"ship": {"title": "MARINHA DE GUERRA · NAVIOS", "icon": "ship", "vehicle_type": "ship"},
	"troops": {"title": "EXÉRCITO · DIVISÕES TERRESTRES", "icon": "infantry", "vehicle_type": ""}
}

var _active_category: String = "tank"
var _state_ref: RefCounted
var _catalog_ref: RefCounted
var _audio_mgr: RefCounted

var _margin: MarginContainer
var _card: PanelContainer
var _content: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	color = Color(0.03, 0.05, 0.08, 0.72)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false

	gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			close_drawer()
	)

	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_margin.add_theme_constant_override("margin_left", 24)
	_margin.add_theme_constant_override("margin_right", 24)
	_margin.add_theme_constant_override("margin_top", 120)
	_margin.add_theme_constant_override("margin_bottom", 120)
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_margin)

	var center_v: VBoxContainer = VBoxContainer.new()
	center_v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_v.alignment = BoxContainer.ALIGNMENT_CENTER
	center_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_margin.add_child(center_v)

	_card = PanelContainer.new()
	_card.name = "ForceInspectorCard"
	_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card.custom_minimum_size = Vector2(0, 620)
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	center_v.add_child(_card)

	var outer_v: VBoxContainer = VBoxContainer.new()
	outer_v.add_theme_constant_override("separation", 12)
	_card.add_child(outer_v)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 620)
	UIFxScript.configure_mobile_scroll(scroll, 14)
	outer_v.add_child(scroll)

	_content = VBoxContainer.new()
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 12)
	scroll.add_child(_content)


func open_for_category(category: String, state: RefCounted, catalog: RefCounted, audio_mgr: RefCounted = null) -> void:
	_active_category = category if CATEGORY_META.has(category) else "tank"
	_state_ref = state
	_catalog_ref = catalog
	if audio_mgr != null:
		_audio_mgr = audio_mgr
	visible = true
	_rebuild_ui()
	UIFxScript.enable_touch_scroll_passthrough(_content)


func refresh_if_open(state: RefCounted, catalog: RefCounted) -> void:
	_state_ref = state
	_catalog_ref = catalog
	if visible:
		_rebuild_ui()
		UIFxScript.enable_touch_scroll_passthrough(_content)


func close_drawer() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func get_active_category() -> String:
	return _active_category


func _rebuild_ui() -> void:
	if _content == null or _state_ref == null or _catalog_ref == null:
		return
	for ch: Node in _content.get_children():
		_content.remove_child(ch)
		ch.queue_free()

	var era: int = _state_ref.era
	var pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	var accent: Color = pal["accent"] as Color
	var sec_acc: Color = pal["accent_secondary"] as Color
	var ok_col: Color = pal["ok"] as Color
	var warn_col: Color = pal["warn"] as Color
	var dng_col: Color = pal["danger"] as Color
	var disp_f: Font = HollowayThemeScript.get_font_display(era)
	var mono_f: Font = HollowayThemeScript.get_font_mono()

	_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_floating_glass(era, 22, 22, 20, 0.96, accent))

	var meta: Dictionary = CATEGORY_META[_active_category] as Dictionary
	var hdr: HBoxContainer = HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	_content.add_child(hdr)

	hdr.add_child(IconRegistryScript.make_icon_rect(str(meta["icon"]), 38, accent))

	var title_lbl: Label = Label.new()
	title_lbl.name = "ForceInspectorTitle"
	title_lbl.text = str(meta["title"])
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_lbl.add_theme_font_size_override("font_size", 32)
	title_lbl.add_theme_color_override("font_color", accent)
	if disp_f != null:
		title_lbl.add_theme_font_override("font", disp_f)
	hdr.add_child(title_lbl)

	var close_btn: Button = Button.new()
	close_btn.name = "ForceInspectorCloseBtn"
	close_btn.text = "FECHAR"
	close_btn.custom_minimum_size = Vector2(150, 76)
	close_btn.add_theme_font_size_override("font_size", 24)
	UIFxScript.style_secondary(close_btn, era, pal["text_secondary"] as Color)
	IconRegistryScript.apply_button_icon(close_btn, "close", pal["text_secondary"] as Color)
	close_btn.pressed.connect(close_drawer)
	UIFxScript.bind_button(close_btn, _audio_mgr, "click")
	hdr.add_child(close_btn)

	# Quick category switcher pills inside drawer
	var tab_row: HBoxContainer = HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	_content.add_child(tab_row)
	for c_key: String in ["tank", "aircraft", "ship", "troops"]:
		var is_cur: bool = (c_key == _active_category)
		var c_lbl: String = "TANQUES" if c_key == "tank" else ("AVIÕES" if c_key == "aircraft" else ("NAVIOS" if c_key == "ship" else "TROPAS"))
		var c_btn: Button = Button.new()
		c_btn.text = c_lbl
		c_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c_btn.custom_minimum_size = Vector2(0, 74)
		c_btn.add_theme_font_size_override("font_size", 22)
		if is_cur:
			UIFxScript.style_primary(c_btn, era, accent, true, 10, 8, 12)
		else:
			UIFxScript.style_secondary(c_btn, era, HollowayThemeScript.BORDER_TECH, pal["text_secondary"] as Color)
		var cap_key: String = c_key
		c_btn.pressed.connect(func() -> void:
			_active_category = cap_key
			_rebuild_ui()
		)
		UIFxScript.bind_button(c_btn, _audio_mgr, "click")
		tab_row.add_child(c_btn)

	if _active_category == "troops":
		_build_troops_body(era, pal, disp_f, mono_f, accent, sec_acc, ok_col, warn_col)
	else:
		_build_vehicle_body(_active_category, era, pal, disp_f, mono_f, accent, sec_acc, ok_col, warn_col, dng_col)


func _build_troops_body(era: int, pal: Dictionary, disp_f: Font, mono_f: Font, accent: Color, sec_acc: Color, ok_col: Color, warn_col: Color) -> void:
	var total_divs: int = int(_state_ref.nation.get("divisions", 0))
	var assigned: int = _state_ref.get_total_assigned_divisions()
	var free_divs: int = _state_ref.get_free_divisions()
	var mults: Dictionary = CabinetSystemScript.compute_multipliers(_state_ref, _catalog_ref)
	var def_pct: int = roundi((float(mults.get("defense", 1.0)) - 1.0) * 100.0)
	var oil_burn: float = roundf(float(total_divs) * 0.45 * 10.0) / 10.0
	var food_burn: float = roundf(float(total_divs) * 0.60 * 10.0) / 10.0
	var upkeep: float = roundf(float(total_divs) * 0.90 * 10.0) / 10.0

	var stat_panel: PanelContainer = PanelContainer.new()
	stat_panel.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 16, accent, 14))
	_content.add_child(stat_panel)

	var sv: VBoxContainer = VBoxContainer.new()
	sv.add_theme_constant_override("separation", 8)
	stat_panel.add_child(sv)

	var l1: Label = Label.new()
	l1.text = "Total em Serviço: %d Divisões  ·  Na Reserva: %d  ·  Em Frentes: %d" % [total_divs, free_divs, assigned]
	l1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l1.add_theme_font_size_override("font_size", 26)
	l1.add_theme_color_override("font_color", pal["text_primary"] as Color)
	sv.add_child(l1)

	var l2: Label = Label.new()
	l2.text = "Manutenção: %s  ·  Consumo: %.1f PET/T · %.1f ALI/T  ·  Gabinete Defesa: %+d%%" % [
		CurrencyFormatterScript.fmt_rate(upkeep, false), oil_burn, food_burn, def_pct
	]
	l2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l2.add_theme_font_size_override("font_size", 23)
	l2.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	if mono_f != null:
		l2.add_theme_font_override("font", mono_f)
	sv.add_child(l2)

	var mob_btn: Button = Button.new()
	mob_btn.name = "InspectorMobilizeBtn"
	mob_btn.text = "RECRUTAR +1 DIVISÃO AGORA · $ 20M (8 MIN · 8 ALI)"
	mob_btn.custom_minimum_size = Vector2(0, 108)
	mob_btn.add_theme_font_size_override("font_size", 25)
	if disp_f != null:
		mob_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_primary(mob_btn, era, accent, true, 16, 12, 14)
	IconRegistryScript.apply_button_icon(mob_btn, "infantry", Color("#0D1014"))
	mob_btn.pressed.connect(func() -> void: mobilize_division_requested.emit())
	UIFxScript.bind_button(mob_btn, _audio_mgr, "click")
	_content.add_child(mob_btn)

	# Auto-Recruit Divisions controls
	var ar_cfg: Dictionary = _state_ref.auto_recruit_config
	var ar_on: bool = bool(ar_cfg.get("enabled", false))
	var ar_tgt: int = clampi(int(ar_cfg.get("target_divisions", 12)), 2, 60)

	var ar_row: HBoxContainer = HBoxContainer.new()
	ar_row.add_theme_constant_override("separation", 10)
	_content.add_child(ar_row)

	var ar_toggle: Button = Button.new()
	ar_toggle.name = "InspectorAutoRecruitBtn"
	ar_toggle.text = ("AUTO-RECRUTAR: ATIVO (até %d Div.)" % ar_tgt) if ar_on else "ATIVAR AUTO-RECRUTAMENTO SEGURO"
	ar_toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ar_toggle.custom_minimum_size = Vector2(0, 88)
	ar_toggle.add_theme_font_size_override("font_size", 23)
	if ar_on:
		UIFxScript.style_primary(ar_toggle, era, ok_col, true, 12, 10, 12)
		IconRegistryScript.apply_button_icon(ar_toggle, "auto_cycle", Color("#0D1014"))
	else:
		UIFxScript.style_secondary(ar_toggle, era, sec_acc)
		IconRegistryScript.apply_button_icon(ar_toggle, "auto_cycle", sec_acc)
	ar_toggle.pressed.connect(func() -> void: auto_recruit_changed.emit(not ar_on, ar_tgt))
	UIFxScript.bind_button(ar_toggle, _audio_mgr, "click")
	ar_row.add_child(ar_toggle)

	var ar_meta: Button = Button.new()
	ar_meta.text = "META: %d" % ar_tgt
	ar_meta.custom_minimum_size = Vector2(160, 88)
	ar_meta.add_theme_font_size_override("font_size", 23)
	UIFxScript.style_secondary(ar_meta, era, accent)
	ar_meta.pressed.connect(func() -> void:
		var nxt: int = 8 if ar_tgt >= 24 else (ar_tgt + 4)
		auto_recruit_changed.emit(ar_on, nxt)
	)
	UIFxScript.bind_button(ar_meta, _audio_mgr, "click")
	ar_row.add_child(ar_meta)

	# Active fronts breakdown
	_content.add_child(TacticalDividerScript.new().setup("FRENTES ATIVAS (%d)" % _state_ref.get_active_fronts_count(), era, warn_col))
	var any_front: bool = false
	for f_v: Variant in _state_ref.fronts:
		var f: Dictionary = f_v as Dictionary
		if str(f.get("status", "")) != "active":
			continue
		any_front = true
		var fl: Label = Label.new()
		fl.text = "• %s — %d div. alocadas · Progresso %+.0f%%" % [
			str(f.get("name", "Frente")),
			int(f.get("player_divisions_assigned", 0)),
			float(f.get("progress", 0.0))
		]
		fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fl.add_theme_font_size_override("font_size", 24)
		fl.add_theme_color_override("font_color", pal["text_primary"] as Color)
		_content.add_child(fl)
	if not any_front:
		var nf: Label = Label.new()
		nf.text = "Nenhuma frente de combate aberta no momento. Todas as divisões estão prontas na reserva."
		nf.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nf.add_theme_font_size_override("font_size", 24)
		nf.add_theme_color_override("font_color", pal["text_secondary"] as Color)
		_content.add_child(nf)


func _build_vehicle_body(vtype: String, era: int, pal: Dictionary, disp_f: Font, mono_f: Font, accent: Color, sec_acc: Color, ok_col: Color, warn_col: Color, dng_col: Color) -> void:
	var total_units: int = 0
	var total_power: float = 0.0
	var total_oil: float = 0.0
	var matching_bps: Array = []

	for bp_v: Variant in _state_ref.blueprints:
		var bp: Dictionary = bp_v as Dictionary
		if str(bp.get("vehicle_type", "tank")) != vtype:
			continue
		var u_cnt: int = int(bp.get("units_in_service", 0))
		if bool(bp.get("archived", false)) and u_cnt <= 0:
			continue
		matching_bps.append(bp)
		var stats: Dictionary = bp.get("stats", {}) as Dictionary
		var dep: float = _state_ref.get_era_deprecation_factor(int(bp.get("era_designed", 1)))
		total_units += u_cnt
		total_power += float(u_cnt) * float(stats.get("combat_score", 0.0)) * dep
		total_oil += float(u_cnt) * float(stats.get("fuel_use", 2.0))

	var matching_orders: Array = []
	for ord_v: Variant in _state_ref.production_queue:
		var ord: Dictionary = ord_v as Dictionary
		if str(ord.get("vehicle_type", "tank")) == vtype:
			matching_orders.append(ord)

	# Top summary card
	var sum_card: PanelContainer = PanelContainer.new()
	sum_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 16, accent, 14))
	_content.add_child(sum_card)

	var sv: VBoxContainer = VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	sum_card.add_child(sv)

	var s1: Label = Label.new()
	s1.text = "Em Serviço: %d unid.  ·  Na Fila: %d  ·  Poder Efetivo: %.1f" % [total_units, matching_orders.size(), total_power]
	s1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s1.add_theme_font_size_override("font_size", 25)
	s1.add_theme_color_override("font_color", pal["text_primary"] as Color)
	sv.add_child(s1)

	var s2: Label = Label.new()
	s2.text = "Consumo da Frota: %.1f PET/T  ·  Manutenção: %s" % [
		total_oil, CurrencyFormatterScript.fmt_rate(float(total_units) * 1.8, false)
	]
	s2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s2.add_theme_font_size_override("font_size", 23)
	s2.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	if mono_f != null:
		s2.add_theme_font_override("font", mono_f)
	sv.add_child(s2)

	# Active production orders for this vehicle class
	if not matching_orders.is_empty():
		_content.add_child(TacticalDividerScript.new().setup("PRODUÇÃO EM ANDAMENTO (%d)" % matching_orders.size(), era, ok_col))
		for ord_v: Variant in matching_orders:
			var ord: Dictionary = ord_v as Dictionary
			var ord_id: String = str(ord.get("id", ""))
			var is_p: bool = bool(ord.get("paused", false))
			var tot_t: int = maxi(1, int(ord.get("total_turns", 2)))
			var rem_t: int = clampi(int(ord.get("turns_remaining", 1)), 1, tot_t)

			var o_card: PanelContainer = PanelContainer.new()
			o_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 14, warn_col if is_p else ok_col, 12))
			_content.add_child(o_card)

			var ov: VBoxContainer = VBoxContainer.new()
			ov.add_theme_constant_override("separation", 8)
			o_card.add_child(ov)

			var o_lbl: Label = Label.new()
			o_lbl.text = "%s%s — falta %d/%dT (%s)" % [
				str(ord.get("blueprint_name", "")),
				" [PAUSADA]" if is_p else "",
				rem_t, tot_t,
				CurrencyFormatterScript.fmt_rate(float(ord.get("cost_per_turn", 0.0)), false)
			]
			o_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			o_lbl.add_theme_font_size_override("font_size", 23)
			o_lbl.add_theme_color_override("font_color", warn_col if is_p else pal["text_primary"] as Color)
			ov.add_child(o_lbl)

			ov.add_child(GradientProgressBarScript.new().setup(float(tot_t - rem_t) + 0.35, float(tot_t), "amber" if is_p else "emerald", -1.0, 12.0))

			var ob: HBoxContainer = HBoxContainer.new()
			ob.add_theme_constant_override("separation", 8)
			ov.add_child(ob)

			var pb: Button = Button.new()
			pb.text = "RETOMAR" if is_p else "PAUSAR"
			pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pb.custom_minimum_size = Vector2(0, 72)
			pb.add_theme_font_size_override("font_size", 22)
			UIFxScript.style_secondary(pb, era, ok_col if is_p else warn_col)
			pb.pressed.connect(func() -> void: pause_order_requested.emit(ord_id))
			ob.add_child(pb)

			var cb: Button = Button.new()
			cb.text = "CANCELAR (+60%)"
			cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cb.custom_minimum_size = Vector2(0, 72)
			cb.add_theme_font_size_override("font_size", 22)
			UIFxScript.style_secondary(cb, era, dng_col)
			cb.pressed.connect(func() -> void: cancel_order_requested.emit(ord_id))
			ob.add_child(cb)

	# Registered models in service
	_content.add_child(TacticalDividerScript.new().setup("MODELOS REGISTRADOS (%d)" % matching_bps.size(), era, accent))
	if matching_bps.is_empty():
		var empty_l: Label = Label.new()
		empty_l.text = "Nenhum projeto registrado nesta categoria ainda. Abra a Oficina para projetar e produzir o primeiro modelo nacional!"
		empty_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_l.add_theme_font_size_override("font_size", 24)
		empty_l.add_theme_color_override("font_color", pal["text_secondary"] as Color)
		_content.add_child(empty_l)
	else:
		for bp_v: Variant in matching_bps:
			var bp: Dictionary = bp_v as Dictionary
			var bp_id: String = str(bp.get("id", ""))
			var bp_stats: Dictionary = bp.get("stats", {}) as Dictionary
			var u_cnt: int = int(bp.get("units_in_service", 0))
			var bp_era: int = int(bp.get("era_designed", 1))
			var dep: float = _state_ref.get_era_deprecation_factor(bp_era)
			var c_info: Dictionary = WeaponDesignerScript.get_production_cost_breakdown(bp_stats)
			var auto_r: Dictionary = ProductionPlannerScript.get_auto_rule(_state_ref, bp_id)
			var auto_tag: String = " · AUTO ON" if bool(auto_r.get("enabled", false)) else ""

			var m_card: PanelContainer = PanelContainer.new()
			m_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 14, warn_col if dep < 1.0 else Color(0, 0, 0, 0), 12))
			_content.add_child(m_card)

			var mv: VBoxContainer = VBoxContainer.new()
			mv.add_theme_constant_override("separation", 8)
			m_card.add_child(mv)

			var ml: Label = Label.new()
			ml.text = "%s (Era %d · %.0f%% efic.)%s\nEm Serviço: %d  ·  Poder %.1f  ·  Custo: %s" % [
				str(bp.get("name", "")), bp_era, dep * 100.0, auto_tag, u_cnt,
				float(bp_stats.get("combat_score", 0.0)),
				CurrencyFormatterScript.fmt(float(c_info.get("total_treasury_cost", 0.0)))
			]
			ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ml.add_theme_font_size_override("font_size", 23)
			ml.add_theme_color_override("font_color", pal["text_primary"] as Color)
			mv.add_child(ml)

			var m_btns: HBoxContainer = HBoxContainer.new()
			m_btns.add_theme_constant_override("separation", 8)
			mv.add_child(m_btns)

			if not bool(bp.get("archived", false)):
				var p_btn: Button = Button.new()
				p_btn.text = "+1 PRODUZIR"
				p_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				p_btn.custom_minimum_size = Vector2(0, 72)
				p_btn.add_theme_font_size_override("font_size", 22)
				UIFxScript.style_secondary(p_btn, era, accent)
				p_btn.pressed.connect(func() -> void: produce_blueprint_requested.emit(bp_id))
				m_btns.add_child(p_btn)

			if u_cnt > 0:
				var r_btn: Button = Button.new()
				r_btn.text = "APOSENTAR"
				r_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				r_btn.custom_minimum_size = Vector2(0, 72)
				r_btn.add_theme_font_size_override("font_size", 22)
				UIFxScript.style_secondary(r_btn, era, warn_col)
				r_btn.pressed.connect(func() -> void: retire_units_requested.emit(bp_id, 1))
				m_btns.add_child(r_btn)

				var e_btn: Button = Button.new()
				e_btn.text = "EXPORTAR"
				e_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				e_btn.custom_minimum_size = Vector2(0, 72)
				e_btn.add_theme_font_size_override("font_size", 22)
				UIFxScript.style_secondary(e_btn, era, ok_col)
				e_btn.pressed.connect(func() -> void: export_units_requested.emit(bp_id, 1))
				m_btns.add_child(e_btn)

	var ws_btn: Button = Button.new()
	ws_btn.name = "InspectorOpenWorkshopBtn"
	ws_btn.text = "ABRIR OFICINA MODULAR"
	ws_btn.custom_minimum_size = Vector2(0, 96)
	ws_btn.add_theme_font_size_override("font_size", 25)
	if disp_f != null:
		ws_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_primary(ws_btn, era, sec_acc, true, 16, 12, 14)
	IconRegistryScript.apply_button_icon(ws_btn, "nav_workshop", Color("#0D1014"))
	ws_btn.pressed.connect(func() -> void:
		close_drawer()
		open_workshop_requested.emit(vtype)
	)
	UIFxScript.bind_button(ws_btn, _audio_mgr, "click")
	_content.add_child(ws_btn)
