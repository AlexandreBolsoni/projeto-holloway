class_name WorkshopTab
extends Control
## Oficina Modular de Armamentos — GradientProgressBar Contínuas + Escala 1080w:
## - Telemetria em tempo real (ComparativeBarsCard) migrada 100% para GradientProgressBar contínua com marcador de limite.
## - Hangar 3D sincronizado com a superfície escura da Era ativa e botões amplos (>= 124 px para ação principal).

signal part_unlock_requested(part_id: String)
signal vehicle_blueprint_create_requested(vehicle_type: String, bp_name: String, slot_parts: Dictionary)
signal production_start_requested(blueprint_id: String)
signal help_requested(title: String, items: Array)

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const WeaponDesignerScript = preload("res://core/weapon_designer.gd")
const CabinetSystemScript = preload("res://core/cabinet_system.gd")
const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")
const VehicleHangar3DScript = preload("res://scenes/workshop/vehicle_hangar_3d.gd")
const GradientProgressBarScript = preload("res://scenes/ui/components/gradient_progress_bar.gd")
const TacticalDividerScript = preload("res://scenes/ui/components/tactical_divider.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

const ICON_HELP: String = "res://assets/icons/help.svg"

const VEHICLE_META: Array = [
	{"id": "tank", "label": "TANQUES", "icon": "res://assets/icons/tank.svg"},
	{"id": "aircraft", "label": "AVIÕES", "icon": "res://assets/icons/aircraft.svg"},
	{"id": "ship", "label": "NAVIOS", "icon": "res://assets/icons/ship.svg"}
]

const VEHICLE_SLOTS: Dictionary = {
	"tank": [
		{"id": "chassis", "label": "CHASSI"},
		{"id": "engine", "label": "MOTOR"},
		{"id": "armor", "label": "BLINDAGEM"},
		{"id": "armament", "label": "ARMAMENTO"}
	],
	"aircraft": [
		{"id": "airframe", "label": "FUSELAGEM"},
		{"id": "engine", "label": "PROPULSÃO"},
		{"id": "avionics", "label": "AVIÔNICA"},
		{"id": "payload", "label": "ARMAMENTO"}
	],
	"ship": [
		{"id": "hull", "label": "CASCO"},
		{"id": "propulsion", "label": "PROPULSÃO"},
		{"id": "armor", "label": "BLINDAGEM"},
		{"id": "weapons", "label": "BATERIA"}
	]
}

var _bg_rect: ColorRect
var _root_margin: MarginContainer
var _content: VBoxContainer
var _hangar_card: PanelContainer
var _hangar_vp: SubViewport
var _hangar_3d: Node3D
var _name_input: LineEdit
var _feedback_lbl: Label

var _active_vehicle: String = "tank"
var _active_slot: String = "chassis"

var _selected_by_vehicle: Dictionary = {
	"tank": {
		"chassis": "ch_light_riveted",
		"engine": "eng_gas_inline",
		"armor": "arm_thin_plate",
		"armament": "wpn_37mm_rapid"
	},
	"aircraft": {
		"airframe": "af_wooden_monocoque",
		"engine": "aeng_piston_prop",
		"avionics": "aav_optical_sight",
		"payload": "apay_autocannon_20mm"
	},
	"ship": {
		"hull": "sh_corvette_hull",
		"propulsion": "sprop_steam_boiler",
		"armor": "sarm_deck_steel",
		"weapons": "swpn_dual_120mm"
	}
}

var _state_ref: RefCounted
var _catalog_ref: RefCounted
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
	_content.add_theme_constant_override("separation", 16)
	_root_margin.add_child(_content)

	_build_persistent_hangar_card()
	_content.add_child(_hangar_card)

	_feedback_lbl = Label.new()
	_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_lbl.add_theme_font_size_override("font_size", 26)
	_feedback_lbl.add_theme_color_override("font_color", HollowayThemeScript.ACCENT_HOVER)
	_feedback_lbl.visible = false
	_content.add_child(_feedback_lbl)

	resized.connect(_update_fill_height)


func apply_graphics_specs(scale_val: float, msaa_val: int) -> void:
	if _hangar_vp == null or DisplayServer.get_name() == "headless":
		return
	_hangar_vp.scaling_3d_scale = scale_val
	_hangar_vp.msaa_3d = msaa_val as Viewport.MSAA


func _build_persistent_hangar_card() -> void:
	_hangar_card = PanelContainer.new()
	_hangar_card.name = "HangarCard"
	_hangar_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(1, false, 18, Color(0, 0, 0, 0), 18))

	var hv: VBoxContainer = VBoxContainer.new()
	hv.add_theme_constant_override("separation", 12)
	_hangar_card.add_child(hv)

	var vp_stack: Control = Control.new()
	vp_stack.custom_minimum_size = Vector2(0, 310)
	vp_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_child(vp_stack)

	var vpc: SubViewportContainer = SubViewportContainer.new()
	vpc.name = "HangarViewportContainer"
	vpc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vpc.stretch = true
	vpc.mouse_filter = Control.MOUSE_FILTER_STOP
	vpc.gui_input.connect(func(ev: InputEvent) -> void:
		if _hangar_3d != null:
			_hangar_3d.call("handle_drag_input", ev)
	)
	vp_stack.add_child(vpc)

	_hangar_vp = SubViewport.new()
	_hangar_vp.own_world_3d = true
	_hangar_vp.handle_input_locally = false
	_hangar_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vpc.add_child(_hangar_vp)

	_hangar_3d = VehicleHangar3DScript.new()
	_hangar_3d.name = "VehicleHangar3D"
	_hangar_vp.add_child(_hangar_3d)

	var hint_lbl: Label = Label.new()
	hint_lbl.text = "⟳ ARRASTE 360°"
	hint_lbl.position = Vector2(16, 14)
	hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_lbl.add_theme_font_size_override("font_size", 23)
	hint_lbl.add_theme_color_override("font_color", Color(0.92, 0.94, 0.96, 0.82))
	vp_stack.add_child(hint_lbl)

	_name_input = LineEdit.new()
	_name_input.placeholder_text = "Designação do projeto (ex.: Tupã Mk.I)"
	_name_input.text = "Blindado Mk.I"
	_name_input.custom_minimum_size = Vector2(0, 96)
	_name_input.add_theme_font_size_override("font_size", 28)
	hv.add_child(_name_input)


func _update_fill_height() -> void:
	if _root_margin == null:
		return
	_root_margin.custom_minimum_size = Vector2(0.0, maxf(0.0, size.y - 4.0))


func show_feedback(msg: String) -> void:
	_feedback_lbl.text = msg
	_feedback_lbl.visible = not msg.is_empty()


func refresh(state: RefCounted, catalog: RefCounted, audio_mgr: RefCounted = null) -> void:
	_state_ref = state
	_catalog_ref = catalog
	if audio_mgr != null:
		_audio_mgr = audio_mgr
	_rebuild_ui()


func _select_vehicle(vtype: String) -> void:
	_active_vehicle = vtype
	var slots: Array = VEHICLE_SLOTS[vtype] as Array
	_active_slot = str((slots[0] as Dictionary)["id"])
	if _state_ref != null:
		if vtype == "tank":
			_name_input.text = "Blindado Era %d" % _state_ref.era
		elif vtype == "aircraft":
			_name_input.text = "Caça Era %d" % _state_ref.era
		else:
			_name_input.text = "Navio Era %d" % _state_ref.era
	_rebuild_ui()


func _rebuild_ui() -> void:
	if _state_ref == null or _catalog_ref == null:
		return

	for child: Node in _content.get_children():
		if child != _hangar_card and child != _feedback_lbl:
			_content.remove_child(child)
			child.queue_free()

	var era: int = _state_ref.era
	var pal: Dictionary = HollowayThemeScript.get_era_palette(era)
	var era_accent: Color = pal["accent"] as Color
	var sec_accent: Color = pal["accent_secondary"] as Color
	var disp_f: Font = HollowayThemeScript.get_font_display(era)
	var mono_f: Font = HollowayThemeScript.get_font_mono()
	if _bg_rect != null:
		var base_c: Color = pal["base"] as Color
		_bg_rect.color = Color(base_c.r, base_c.g, base_c.b, 0.96)
	_hangar_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 18, Color(0, 0, 0, 0), 18))

	var country: Dictionary = _catalog_ref.get_country(_state_ref.player_country_id)
	var is_coastal: bool = bool(country.get("is_coastal", true))

	var industry_lvl: float = float(_state_ref.nation.get("industry", 40.0))
	var research_lvl: float = float(_state_ref.nation.get("research", 35.0))
	var rd_points: float = float(_state_ref.nation.get("research_points", 0.0))
	var mults: Dictionary = CabinetSystemScript.compute_multipliers(_state_ref, _catalog_ref)
	var complexity_red: int = int(mults.get("modular_complexity_reduction", 0))
	var selected_slots: Dictionary = _selected_by_vehicle[_active_vehicle] as Dictionary

	var eval_res: Dictionary = {}
	if _active_vehicle == "aircraft":
		eval_res = WeaponDesignerScript.evaluate_aircraft_design(
			str(selected_slots["airframe"]),
			str(selected_slots["engine"]),
			str(selected_slots["avionics"]),
			str(selected_slots["payload"]),
			industry_lvl,
			research_lvl,
			_catalog_ref,
			complexity_red
		)
	elif _active_vehicle == "ship":
		eval_res = WeaponDesignerScript.evaluate_ship_design(
			str(selected_slots["hull"]),
			str(selected_slots["propulsion"]),
			str(selected_slots["armor"]),
			str(selected_slots["weapons"]),
			industry_lvl,
			research_lvl,
			is_coastal,
			_catalog_ref,
			complexity_red
		)
	else:
		eval_res = WeaponDesignerScript.evaluate_tank_design(
			str(selected_slots["chassis"]),
			str(selected_slots["engine"]),
			str(selected_slots["armor"]),
			str(selected_slots["armament"]),
			industry_lvl,
			research_lvl,
			_catalog_ref,
			complexity_red
		)

	var can_build: bool = bool(eval_res.get("can_build", false))
	var warnings: Array = eval_res.get("warning_codes", []) as Array
	var stats: Dictionary = eval_res.get("stats", {}) as Dictionary

	if _hangar_3d != null:
		_hangar_3d.call("update_vehicle", _active_vehicle, selected_slots, _catalog_ref, era, can_build, not warnings.is_empty())

	# 1. Clean Editorial Header (ZERO square box on '?')
	var hdr_row: HBoxContainer = HBoxContainer.new()
	hdr_row.add_theme_constant_override("separation", 14)
	_content.add_child(hdr_row)
	_content.move_child(hdr_row, 0)

	var title_col: VBoxContainer = VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 4)
	hdr_row.add_child(title_col)

	var title_lbl: Label = Label.new()
	title_lbl.text = "OFICINA MODULAR · %s" % str(pal["era_short"])
	title_lbl.add_theme_font_size_override("font_size", 42)
	title_lbl.add_theme_color_override("font_color", era_accent)
	if disp_f != null:
		title_lbl.add_theme_font_override("font", disp_f)
	title_col.add_child(title_lbl)

	var subtitle_lbl: Label = Label.new()
	subtitle_lbl.text = "P&D Acumulado: %.0f  ·  Indústria: %.0f  ·  Pesquisa: %.0f" % [rd_points, industry_lvl, research_lvl]
	subtitle_lbl.add_theme_font_size_override("font_size", 26)
	subtitle_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	if mono_f != null:
		subtitle_lbl.add_theme_font_override("font", mono_f)
	title_col.add_child(subtitle_lbl)

	var help_btn: Button = Button.new()
	help_btn.name = "WorkshopHelpButton"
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
	help_btn.pressed.connect(_open_workshop_help)
	UIFxScript.bind_button(help_btn, _audio_mgr, "click")
	hdr_row.add_child(help_btn)

	# 2. Vehicle Selector Housing (116px buttons)
	var v_housing: PanelContainer = _make_selector_housing(pal)
	_content.add_child(v_housing)
	_content.move_child(v_housing, 1)

	var v_row: HBoxContainer = HBoxContainer.new()
	v_row.add_theme_constant_override("separation", 6)
	v_housing.add_child(v_row)

	for vm_var: Variant in VEHICLE_META:
		var vm: Dictionary = vm_var as Dictionary
		var vid: String = str(vm["id"])
		var is_act_v: bool = (vid == _active_vehicle)
		var vbtn: Button = Button.new()
		vbtn.text = ("NAVIOS (SEM MAR)" if (vid == "ship" and not is_coastal) else str(vm["label"]))
		vbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vbtn.custom_minimum_size = Vector2(0, 114)
		vbtn.add_theme_font_size_override("font_size", 26)
		if disp_f != null:
			vbtn.add_theme_font_override("font", disp_f)
		var vtex: Texture2D = _load_icon(str(vm["icon"]))
		if vtex != null:
			vbtn.icon = vtex
			vbtn.expand_icon = true
		if is_act_v:
			UIFxScript.style_primary(vbtn, era, era_accent, true, 14, 10, 14)
			vbtn.add_theme_color_override("icon_normal_color", pal["base"] as Color)
		else:
			UIFxScript.style_tertiary(vbtn, pal["text_secondary"] as Color, 10, 10, 14)
			vbtn.add_theme_color_override("icon_normal_color", pal["text_secondary"] as Color)
		vbtn.pressed.connect(func() -> void: _select_vehicle(vid))
		UIFxScript.bind_button(vbtn, _audio_mgr, "click")
		v_row.add_child(vbtn)

	# 3. Persistent 3D Hangar Card + Feedback
	_content.move_child(_hangar_card, 2)
	_content.move_child(_feedback_lbl, 3)

	# 4. Real-Time Comparative Telemetry Card (100% Continuous GradientProgressBar + Limit Markers)
	var bars_card: PanelContainer = PanelContainer.new()
	bars_card.name = "ComparativeBarsCard"
	bars_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 22, Color(0, 0, 0, 0), 18))
	_content.add_child(bars_card)

	var bv: VBoxContainer = VBoxContainer.new()
	bv.add_theme_constant_override("separation", 14)
	bars_card.add_child(bv)

	var bh_row: HBoxContainer = HBoxContainer.new()
	bv.add_child(bh_row)

	var bh: Label = Label.new()
	bh.text = "TELEMETRIA EM TEMPO REAL"
	bh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bh.add_theme_font_size_override("font_size", 28)
	bh.add_theme_color_override("font_color", era_accent)
	if disp_f != null:
		bh.add_theme_font_override("font", disp_f)
	bh_row.add_child(bh)

	var score_lbl: Label = Label.new()
	score_lbl.text = "PODER %.1f" % float(stats.get("combat_score", 0.0))
	score_lbl.add_theme_font_size_override("font_size", 30)
	score_lbl.add_theme_color_override("font_color", era_accent)
	if mono_f != null:
		score_lbl.add_theme_font_override("font", mono_f)
	bh_row.add_child(score_lbl)

	if _active_vehicle == "aircraft":
		var tw_a: int = int(stats.get("total_weight", 0))
		var lift: int = int(stats.get("lift_capacity", 1))
		_add_comparative_bar(bv, "Peso Total × Sustentação", float(tw_a), float(lift), "%d/%dt" % [tw_a, lift], "BLOQUEADO" if tw_a > lift else "OK", true, pal, mono_f)

		var rng_km: int = int(stats.get("effective_range_km", 0))
		var min_km: int = int(stats.get("min_range_km", 300))
		var eng_th: int = int(stats.get("engine_thrust", 0))
		var req_th: int = int(stats.get("required_thrust", 1))
		var flight_bad: bool = (rng_km < min_km or eng_th < req_th)
		_add_comparative_bar(bv, "Alcance / Empuxo Operacional", float(req_th), maxf(1.0, float(eng_th)), "%dkm · %d/%d" % [rng_km, eng_th, req_th], "BLOQUEADO" if flight_bad else "OK", true, pal, mono_f)
	elif _active_vehicle == "ship":
		var tw_s: int = int(stats.get("total_weight", 0))
		var prop: int = int(stats.get("engine_thrust", 1))
		_add_comparative_bar(bv, "Deslocamento × Propulsão", float(tw_s), float(prop), "%d/%dkt" % [tw_s, prop], "BLOQUEADO" if tw_s > prop else "OK", true, pal, mono_f)

		var rec_s: int = int(stats.get("weapon_recoil", 0))
		var lim_s: int = int(stats.get("chassis_recoil_limit", 1))
		_add_comparative_bar(bv, "Recuo da Bateria × Casco", float(rec_s), float(lim_s), "%d/%d" % [rec_s, lim_s], "BLOQUEADO" if rec_s > lim_s else "OK", true, pal, mono_f)
	else:
		var total_w: int = int(stats.get("total_weight", 0))
		var thrust: int = int(stats.get("engine_thrust", 1))
		_add_comparative_bar(bv, "Peso Total × Empuxo Motor", float(total_w), float(thrust), "%d/%dt" % [total_w, thrust], "BLOQUEADO" if total_w > thrust else "OK", true, pal, mono_f)

		var recoil: int = int(stats.get("weapon_recoil", 0))
		var rec_lim: int = int(stats.get("chassis_recoil_limit", 1))
		_add_comparative_bar(bv, "Recuo da Arma × Chassi", float(recoil), float(rec_lim), "%d/%d" % [recoil, rec_lim], "BLOQUEADO" if recoil > rec_lim else "OK", true, pal, mono_f)

	var cost_p: int = int(stats.get("parts_cost", 0))
	var ind_i: int = int(floori(industry_lvl))
	var prod_t: int = int(stats.get("production_turns", 2))
	_add_comparative_bar(bv, "Custo Industrial × Indústria", float(cost_p), maxf(1.0, float(ind_i)), "%d/%d" % [cost_p, ind_i], "%dT (2×)" % prod_t if cost_p > ind_i else "%dT" % prod_t, false, pal, mono_f)

	var comp: int = int(stats.get("total_complexity", 0))
	var res_i: int = int(floori(research_lvl))
	var fail_r: int = int(stats.get("failure_risk", 0))
	_add_comparative_bar(bv, "Complexidade × Pesquisa", float(comp), maxf(1.0, float(res_i)), "%d/%d" % [comp, res_i], "FALHA %d%%" % fail_r if fail_r > 0 else "0%% FALHA", false, pal, mono_f)

	# 5. Slot Selector Switch + Active Slot Parts Card
	var slot_housing: PanelContainer = _make_selector_housing(pal)
	_content.add_child(slot_housing)

	var slot_tabs_row: HBoxContainer = HBoxContainer.new()
	slot_tabs_row.add_theme_constant_override("separation", 6)
	slot_housing.add_child(slot_tabs_row)

	var slots_def: Array = VEHICLE_SLOTS[_active_vehicle] as Array
	for s_var: Variant in slots_def:
		var sm: Dictionary = s_var as Dictionary
		var sid: String = str(sm["id"])
		var is_act_s: bool = (sid == _active_slot)
		var sbtn: Button = Button.new()
		sbtn.text = str(sm["label"])
		sbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sbtn.custom_minimum_size = Vector2(0, 108)
		sbtn.add_theme_font_size_override("font_size", 25)
		if disp_f != null:
			sbtn.add_theme_font_override("font", disp_f)
		if is_act_s:
			UIFxScript.style_secondary(sbtn, era, era_accent, era_accent, 12, 10, 14)
		else:
			UIFxScript.style_tertiary(sbtn, pal["text_secondary"] as Color, 10, 10, 14)
		sbtn.pressed.connect(func() -> void:
			_active_slot = sid
			_rebuild_ui()
		)
		UIFxScript.bind_button(sbtn, _audio_mgr, "click")
		slot_tabs_row.add_child(sbtn)

	var slot_card: PanelContainer = PanelContainer.new()
	slot_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 20, Color(0, 0, 0, 0), 18))
	_content.add_child(slot_card)

	var sv: VBoxContainer = VBoxContainer.new()
	sv.add_theme_constant_override("separation", 12)
	slot_card.add_child(sv)

	var active_parts: Array = _catalog_ref.get_parts_by_slot_for_era(_active_slot, _active_vehicle, era)
	for p_var: Variant in active_parts:
		var part: Dictionary = p_var as Dictionary
		var pid: String = str(part.get("id", ""))
		var unlocked: bool = _state_ref.unlocked_part_ids.has(pid)
		var is_selected: bool = (str(selected_slots.get(_active_slot, "")) == pid)

		var prow: HBoxContainer = HBoxContainer.new()
		prow.add_theme_constant_override("separation", 12)
		sv.add_child(prow)

		var pbtn: Button = Button.new()
		pbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pbtn.custom_minimum_size = Vector2(0, 120)
		pbtn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pbtn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pbtn.add_theme_font_size_override("font_size", 26)
		pbtn.text = "%s%s\n%s" % [
			"✓ " if is_selected else "",
			str(part.get("name", "")),
			_part_brief(part)
		]
		if not unlocked:
			pbtn.disabled = true
			UIFxScript.style_secondary(pbtn, era, HollowayThemeScript.BORDER_DIM, HollowayThemeScript.TEXT_DISABLED)
		elif is_selected:
			if era == 3:
				var ret_sb: StyleBox = HollowayThemeScript.make_era3_selected_reticle(era_accent, pal["elevated"] as Color, 18)
				pbtn.add_theme_stylebox_override("normal", ret_sb)
				pbtn.add_theme_stylebox_override("hover", ret_sb)
				pbtn.add_theme_stylebox_override("pressed", ret_sb)
				pbtn.add_theme_color_override("font_color", pal["text_primary"] as Color)
			else:
				UIFxScript.style_secondary(pbtn, era, era_accent, era_accent)
		else:
			UIFxScript.style_secondary(pbtn, era, HollowayThemeScript.BORDER_TECH, pal["text_primary"] as Color)

		pbtn.pressed.connect(func() -> void:
			selected_slots[_active_slot] = pid
			_selected_by_vehicle[_active_vehicle] = selected_slots
			_rebuild_ui()
		)
		UIFxScript.bind_button(pbtn, _audio_mgr, "part_swap")
		prow.add_child(pbtn)

		if not unlocked:
			var rcost: int = int(part.get("research_cost", 30))
			var ubtn: Button = Button.new()
			ubtn.text = "PESQUISAR\n%d P&D" % rcost
			ubtn.custom_minimum_size = Vector2(204, 120)
			ubtn.add_theme_font_size_override("font_size", 25)
			if disp_f != null:
				ubtn.add_theme_font_override("font", disp_f)
			UIFxScript.style_secondary(ubtn, era, sec_accent, sec_accent)
			ubtn.pressed.connect(func() -> void: part_unlock_requested.emit(pid))
			UIFxScript.bind_button(ubtn, _audio_mgr, "part_swap")
			prow.add_child(ubtn)

	# 6. Official Engineering Opinion Card + 128px Primary Register Button
	var report_col: Color = pal["ok"] as Color
	if not can_build:
		report_col = pal["danger"] as Color
	elif not warnings.is_empty():
		report_col = pal["warn"] as Color

	var rep_card: PanelContainer = PanelContainer.new()
	rep_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 22, report_col, 18))
	_content.add_child(rep_card)

	var rv: VBoxContainer = VBoxContainer.new()
	rv.add_theme_constant_override("separation", 14)
	rep_card.add_child(rv)

	rv.add_child(TacticalDividerScript.new().setup("PARECER TÉCNICO DOS ENGENHEIROS", era, report_col))

	var opinions: Array = eval_res.get("opinions", []) as Array
	for op_var: Variant in opinions:
		var ol: Label = Label.new()
		ol.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ol.text = "• " + str(op_var)
		ol.add_theme_font_size_override("font_size", 27)
		ol.add_theme_color_override("font_color", pal["text_primary"] as Color)
		rv.add_child(ol)

	var build_btn: Button = Button.new()
	build_btn.text = "✓ REGISTRAR PROTÓTIPO NA OFICINA" if can_build else "✕ PROJETO BLOQUEADO PELA ENGENHARIA"
	build_btn.disabled = not can_build
	build_btn.custom_minimum_size = Vector2(0, 128)
	build_btn.add_theme_font_size_override("font_size", 29)
	if disp_f != null:
		build_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_primary(build_btn, era, era_accent, true, 24, 18, 16)
	build_btn.pressed.connect(func() -> void:
		vehicle_blueprint_create_requested.emit(_active_vehicle, _name_input.text, selected_slots.duplicate(true))
	)
	UIFxScript.bind_button(build_btn, _audio_mgr, "part_swap")
	rv.add_child(build_btn)

	# 7. Registered Blueprints & Factory Queue
	if not _state_ref.blueprints.is_empty():
		_content.add_child(TacticalDividerScript.new().setup("PROJETOS REGISTRADOS & PRODUÇÃO", era, era_accent))

		for bp_var: Variant in _state_ref.blueprints:
			var bp: Dictionary = bp_var as Dictionary
			var bp_id: String = str(bp.get("id", ""))
			var bp_stats: Dictionary = bp.get("stats", {}) as Dictionary
			var bp_era: int = int(bp.get("era_designed", 1))
			var dep: float = _state_ref.get_era_deprecation_factor(bp_era)
			var dep_tag: String = "" if dep >= 1.0 else " · ⚠ Defasado (%.0f%%)" % (dep * 100.0)

			var bp_card: PanelContainer = PanelContainer.new()
			bp_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 18, (pal["warn"] as Color) if dep < 1.0 else Color(0, 0, 0, 0), 16))
			_content.add_child(bp_card)

			var b_row: HBoxContainer = HBoxContainer.new()
			b_row.add_theme_constant_override("separation", 14)
			bp_card.add_child(b_row)

			var bl: Label = Label.new()
			bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			bl.text = "[%s · E%d] %s\nScore %.1f · Em Serviço: %d%s" % [
				_vehicle_tag(str(bp.get("vehicle_type", "tank"))),
				bp_era,
				str(bp.get("name", "")),
				float(bp_stats.get("combat_score", 0.0)),
				int(bp.get("units_in_service", 0)),
				dep_tag
			]
			bl.add_theme_font_size_override("font_size", 26)
			b_row.add_child(bl)

			var prod_btn: Button = Button.new()
			prod_btn.text = "PRODUZIR ▸"
			prod_btn.custom_minimum_size = Vector2(204, 116)
			prod_btn.add_theme_font_size_override("font_size", 26)
			if disp_f != null:
				prod_btn.add_theme_font_override("font", disp_f)
			UIFxScript.style_secondary(prod_btn, era, era_accent)
			prod_btn.pressed.connect(func() -> void: production_start_requested.emit(bp_id))
			UIFxScript.bind_button(prod_btn, _audio_mgr, "part_swap")
			b_row.add_child(prod_btn)

	if not _state_ref.production_queue.is_empty():
		var q_card: PanelContainer = PanelContainer.new()
		q_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 18, pal["ok"] as Color, 16))
		_content.add_child(q_card)

		var q_lbl: Label = Label.new()
		var lines: Array[String] = ["FILA DE FÁBRICA ATIVA:"]
		for ord_var: Variant in _state_ref.production_queue:
			var order: Dictionary = ord_var as Dictionary
			lines.append("• %s — falta(m) %d/%d turno(s) (%s)" % [
				str(order.get("blueprint_name", "Armamento")),
				int(order.get("turns_remaining", 1)),
				int(order.get("total_turns", 2)),
				CurrencyFormatterScript.fmt_rate(float(order.get("cost_per_turn", 0.0)), false)
			])
		q_lbl.text = "\n".join(PackedStringArray(lines))
		q_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		q_lbl.add_theme_font_size_override("font_size", 26)
		q_lbl.add_theme_color_override("font_color", pal["ok"] as Color)
		q_card.add_child(q_lbl)

	_update_fill_height()


func _make_selector_housing(pal: Dictionary) -> PanelContainer:
	var h: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = pal["base"] as Color
	sb.border_color = Color(1.0, 1.0, 1.0, 0.10)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	h.add_theme_stylebox_override("panel", sb)
	return h


func _add_comparative_bar(
	parent: VBoxContainer,
	label_text: String,
	current_val: float,
	limit_val: float,
	numbers_text: String,
	status_tag: String,
	is_hard_block: bool,
	pal: Dictionary,
	mono_f: Font
) -> void:
	var exceeded: bool = current_val > limit_val
	var ratio_to_limit: float = current_val / maxf(1.0, limit_val)

	var fill_col: Color = pal["ok"] as Color
	var preset: String = "emerald"
	if exceeded:
		fill_col = (pal["danger"] if is_hard_block else pal["warn"]) as Color
		preset = "coral" if is_hard_block else "amber"
	elif ratio_to_limit >= 0.85:
		fill_col = pal["warn"] as Color
		preset = "amber"

	var top_row: HBoxContainer = HBoxContainer.new()
	parent.add_child(top_row)

	var title_lbl: Label = Label.new()
	title_lbl.text = label_text
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 27)
	title_lbl.add_theme_color_override("font_color", pal["text_primary"] as Color)
	top_row.add_child(title_lbl)

	var val_lbl: Label = Label.new()
	val_lbl.text = "%s · %s" % [numbers_text, status_tag]
	val_lbl.add_theme_font_size_override("font_size", 25)
	val_lbl.add_theme_color_override("font_color", fill_col)
	if mono_f != null:
		val_lbl.add_theme_font_override("font", mono_f)
	top_row.add_child(val_lbl)

	var scale_max: float = maxf(maxf(current_val, limit_val), 1.0)
	var limit_frac: float = clampf(limit_val / scale_max, 0.0, 1.0)

	var gbar: Control = GradientProgressBarScript.new().setup(current_val, scale_max, preset, limit_frac, 20.0)
	parent.add_child(gbar)


func _open_workshop_help() -> void:
	help_requested.emit("COMO FUNCIONA A OFICINA MODULAR", [
		{
			"title": "Validação Matemática de Engenharia",
			"color": HollowayThemeScript.ACCENT_PRIMARY,
			"body": "Equilibre Peso × Empuxo/Sustentação, Recuo × Chassi/Casco, Custo × Indústria e Complexidade × Pesquisa."
		}
	])


static func _vehicle_tag(vtype: String) -> String:
	match vtype:
		"aircraft":
			return "AVIÃO"
		"ship":
			return "NAVIO"
		_:
			return "TANQUE"


static func _part_brief(p: Dictionary) -> String:
	var tags: Array[String] = []
	if int(p.get("weight", 0)) > 0:
		tags.append("Peso %d" % int(p["weight"]))
	if int(p.get("thrust", 0)) > 0:
		tags.append("Empuxo %d" % int(p["thrust"]))
	if int(p.get("lift_capacity", 0)) > 0:
		tags.append("Sust %d" % int(p["lift_capacity"]))
	if int(p.get("recoil_limit", 0)) > 0:
		tags.append("LimRecuo %d" % int(p["recoil_limit"]))
	if int(p.get("recoil", 0)) > 0:
		tags.append("Recuo %d" % int(p["recoil"]))
	if int(p.get("firepower", 0)) > 0:
		tags.append("Fogo %d" % int(p["firepower"]))
	if int(p.get("defense", 0)) > 0:
		tags.append("Def %d" % int(p["defense"]))
	tags.append("Custo %d · Comp %d" % [int(p.get("cost", 0)), int(p.get("complexity", 0))])
	return " · ".join(PackedStringArray(tags))


static func _load_icon(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null
