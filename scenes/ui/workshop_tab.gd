class_name WorkshopTab
extends Control
## Oficina Modular de Armamentos v0.7 — 144 Peças (Eras I/II/III), Paginação 4 em 4,
## Nomenclatura Cultural, Custos Explícitos, Painel Global de Produção, Ciclo de Vida e Automação.

signal part_unlock_requested(part_id: String)
signal vehicle_blueprint_create_requested(vehicle_type: String, bp_name: String, slot_parts: Dictionary)
signal production_start_requested(blueprint_id: String)
signal production_pause_toggled(order_id: String)
signal production_cancel_requested(order_id: String)
signal blueprint_archive_toggled(blueprint_id: String, archived: bool)
signal units_retire_requested(blueprint_id: String, quantity: int)
signal units_export_requested(blueprint_id: String, quantity: int)
signal auto_production_changed(blueprint_id: String, enabled: bool, cadence: String, quantity: int)
signal help_requested(title: String, items: Array)

const HollowayThemeScript = preload("res://scenes/theme/holloway_theme.gd")
const IconRegistryScript = preload("res://scenes/theme/icon_registry.gd")
const ResourceCacheScript = preload("res://core/resource_cache.gd")
const WeaponDesignerScript = preload("res://core/weapon_designer.gd")
const VehicleNamerScript = preload("res://core/vehicle_namer.gd")
const ProductionPlannerScript = preload("res://core/production_planner.gd")
const CabinetSystemScript = preload("res://core/cabinet_system.gd")
const CurrencyFormatterScript = preload("res://core/currency_formatter.gd")
const VehicleHangar3DScript = preload("res://scenes/workshop/vehicle_hangar_3d.gd")
const GradientProgressBarScript = preload("res://scenes/ui/components/gradient_progress_bar.gd")
const TacticalDividerScript = preload("res://scenes/ui/components/tactical_divider.gd")
const UIFxScript = preload("res://scenes/ui/ui_fx.gd")

const ICON_HELP: String = "res://assets/icons/help.svg"
const PARTS_PER_PAGE: int = 4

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
var _scroll: ScrollContainer
var _root_margin: MarginContainer
var _content: VBoxContainer
var _hangar_card: PanelContainer
var _hangar_vpc: SubViewportContainer
var _hangar_vp: SubViewport
var _hangar_3d: Node3D
var _hangar_touch_origin: Vector2 = Vector2.ZERO
var _hangar_gesture_axis: int = 0 # 0 = indeciso, 1 = giro horizontal 3D, 2 = rolagem vertical da página
var _name_input: LineEdit
var _reroll_name_btn: Button
var _feedback_lbl: Label

var _active_vehicle: String = "tank"
var _active_slot: String = "chassis"
var _slot_pages: Dictionary = {}
var _show_archived: bool = false
var _user_edited_name: bool = false
var _name_variant_offset: int = 0
var _last_named_country: String = ""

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
	_bg_rect.color = Color(HollowayThemeScript.BG_OCEAN.r, HollowayThemeScript.BG_OCEAN.g, HollowayThemeScript.BG_OCEAN.b, 0.86)
	_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	HollowayThemeScript.apply_liquid_glass(_bg_rect, 1, "backdrop")
	add_child(_bg_rect)
	add_child(HollowayThemeScript.create_subtle_grain_overlay())

	_scroll = ScrollContainer.new()
	_scroll.name = "WorkshopScrollContainer"
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UIFxScript.configure_mobile_scroll(_scroll, 12)
	add_child(_scroll)

	_root_margin = MarginContainer.new()
	_root_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root_margin.mouse_filter = Control.MOUSE_FILTER_PASS
	_root_margin.add_theme_constant_override("margin_left", 24)
	_root_margin.add_theme_constant_override("margin_right", 24)
	_root_margin.add_theme_constant_override("margin_top", 20)
	_root_margin.add_theme_constant_override("margin_bottom", 28)
	_scroll.add_child(_root_margin)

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


func apply_graphics_specs(scale_val: float, msaa_val: int, hangar_segments: int = 32) -> void:
	if _hangar_3d != null:
		_hangar_3d.call("set_quality_segments", hangar_segments)
	if _hangar_vp == null or DisplayServer.get_name() == "headless":
		return
	_hangar_vp.scaling_3d_scale = scale_val
	_hangar_vp.msaa_3d = msaa_val as Viewport.MSAA


func set_hangar_active(active: bool) -> void:
	if _hangar_vp != null:
		_hangar_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if _hangar_3d != null:
		_hangar_3d.set_process(active)


func is_hangar_active() -> bool:
	return _hangar_vp != null and _hangar_vp.render_target_update_mode != SubViewport.UPDATE_DISABLED


func get_active_slot_page() -> int:
	return int(_slot_pages.get(_page_key(), 0))


func set_active_slot_page(page_idx: int) -> void:
	_slot_pages[_page_key()] = maxi(0, page_idx)
	_rebuild_ui()


func _page_key() -> String:
	return "%s:%s" % [_active_vehicle, _active_slot]


func _build_persistent_hangar_card() -> void:
	_hangar_card = PanelContainer.new()
	_hangar_card.name = "HangarCard"
	_hangar_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(1, false, 18, Color(0, 0, 0, 0), 18))

	var hv: VBoxContainer = VBoxContainer.new()
	hv.add_theme_constant_override("separation", 12)
	_hangar_card.add_child(hv)

	var vp_stack: Control = Control.new()
	vp_stack.custom_minimum_size = Vector2(0, 300)
	vp_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_child(vp_stack)

	_hangar_vpc = SubViewportContainer.new()
	_hangar_vpc.name = "HangarViewportContainer"
	_hangar_vpc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hangar_vpc.stretch = true
	# MOUSE_FILTER_PASS permite que arrastos VERTICAIS rolem a página da Oficina suavemente no celular,
	# enquanto arrastos HORIZONTAIS giram o veículo 3D em 360°!
	_hangar_vpc.mouse_filter = Control.MOUSE_FILTER_PASS
	_hangar_vpc.gui_input.connect(_on_hangar_gui_input)
	vp_stack.add_child(_hangar_vpc)

	_hangar_vp = SubViewport.new()
	_hangar_vp.own_world_3d = true
	_hangar_vp.handle_input_locally = false
	_hangar_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_hangar_vpc.add_child(_hangar_vp)

	_hangar_3d = VehicleHangar3DScript.new()
	_hangar_3d.name = "VehicleHangar3D"
	_hangar_vp.add_child(_hangar_3d)

	var hint_lbl: Label = Label.new()
	hint_lbl.text = "GIRE 360°"
	hint_lbl.position = Vector2(16, 14)
	hint_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_lbl.add_theme_font_size_override("font_size", 24)
	hint_lbl.add_theme_color_override("font_color", Color(0.92, 0.94, 0.96, 0.86))
	vp_stack.add_child(hint_lbl)

	var name_row: HBoxContainer = HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	hv.add_child(name_row)

	_name_input = LineEdit.new()
	_name_input.name = "BlueprintNameInput"
	_name_input.placeholder_text = "Designação do projeto (ex.: EE-9 Cascavel)"
	_name_input.text = "EE-9 Cascavel"
	_name_input.max_length = 32
	_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_input.custom_minimum_size = Vector2(0, 92)
	_name_input.add_theme_font_size_override("font_size", 28)
	_name_input.text_changed.connect(func(_new_t: String) -> void: _user_edited_name = true)
	name_row.add_child(_name_input)

	_reroll_name_btn = Button.new()
	_reroll_name_btn.name = "RegenerateNameButton"
	_reroll_name_btn.text = "NOME"
	_reroll_name_btn.custom_minimum_size = Vector2(158, 92)
	_reroll_name_btn.add_theme_font_size_override("font_size", 24)
	UIFxScript.style_secondary(_reroll_name_btn, 1, HollowayThemeScript.ACCENT_PRIMARY)
	IconRegistryScript.apply_button_icon(_reroll_name_btn, "refresh", HollowayThemeScript.ACCENT_PRIMARY)
	_reroll_name_btn.pressed.connect(_on_reroll_name_pressed)
	UIFxScript.bind_button(_reroll_name_btn, _audio_mgr, "click")
	name_row.add_child(_reroll_name_btn)


func _on_hangar_gui_input(ev: InputEvent) -> void:
	if _hangar_3d == null:
		return
	if ev is InputEventScreenTouch:
		var st: InputEventScreenTouch = ev as InputEventScreenTouch
		if st.pressed:
			_hangar_touch_origin = st.position
			_hangar_gesture_axis = 0
		else:
			_hangar_gesture_axis = 0
		_hangar_3d.call("handle_drag_input", ev)
	elif ev is InputEventScreenDrag:
		var sd: InputEventScreenDrag = ev as InputEventScreenDrag
		if _hangar_gesture_axis == 0:
			var total: Vector2 = sd.position - _hangar_touch_origin
			if total.length() >= 10.0:
				_hangar_gesture_axis = 1 if absf(total.x) >= absf(total.y) * 0.90 else 2
		if _hangar_gesture_axis == 1:
			_hangar_3d.call("handle_drag_input", ev)
			if _hangar_vpc != null:
				_hangar_vpc.accept_event()
		# Quando _hangar_gesture_axis == 2 (vertical), NÃO consome o evento -> ScrollContainer rola a Oficina!
	elif ev is InputEventMouseButton or ev is InputEventMouseMotion:
		_hangar_3d.call("handle_drag_input", ev)


func _on_reroll_name_pressed() -> void:
	_user_edited_name = false
	_name_variant_offset += 1
	_apply_auto_cultural_name(true)


func _apply_auto_cultural_name(force: bool = false) -> void:
	if _state_ref == null or _catalog_ref == null or _name_input == null:
		return
	if _user_edited_name and not force:
		return
	var selected_slots: Dictionary = _selected_by_vehicle[_active_vehicle] as Dictionary
	var suggested: String = VehicleNamerScript.suggest_name(
		_state_ref.player_country_id,
		_active_vehicle,
		_state_ref.era,
		selected_slots,
		_catalog_ref,
		_state_ref.blueprints,
		_name_variant_offset
	)
	_name_input.text = suggested
	_last_named_country = _state_ref.player_country_id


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
	if _state_ref != null and _last_named_country != _state_ref.player_country_id:
		_user_edited_name = false
		_apply_auto_cultural_name(true)
	_rebuild_ui()


func _select_vehicle(vtype: String) -> void:
	_active_vehicle = vtype
	var slots: Array = VEHICLE_SLOTS[vtype] as Array
	_active_slot = str((slots[0] as Dictionary)["id"])
	_user_edited_name = false
	_apply_auto_cultural_name(true)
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
	var ok_col: Color = pal["ok"] as Color
	var warn_col: Color = pal["warn"] as Color
	var dng_col: Color = pal["danger"] as Color
	var disp_f: Font = HollowayThemeScript.get_font_display(era)
	var mono_f: Font = HollowayThemeScript.get_font_mono()
	if _bg_rect != null:
		var base_c: Color = pal["base"] as Color
		_bg_rect.color = Color(base_c.r, base_c.g, base_c.b, 0.86)
		HollowayThemeScript.apply_liquid_glass(_bg_rect, era, "backdrop")
	_hangar_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 18, Color(0, 0, 0, 0), 18))
	if _reroll_name_btn != null:
		UIFxScript.style_secondary(_reroll_name_btn, era, era_accent)
		IconRegistryScript.apply_button_icon(_reroll_name_btn, "refresh", era_accent)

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
	var prod_cost_info: Dictionary = WeaponDesignerScript.get_production_cost_breakdown(stats)

	if _hangar_3d != null:
		_hangar_3d.call("update_vehicle", _active_vehicle, selected_slots, _catalog_ref, era, can_build, not warnings.is_empty(), _state_ref.player_country_id)

	# 1. Clean Editorial Header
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
	IconRegistryScript.apply_button_icon(help_btn, "help", era_accent, true, 38)
	help_btn.pressed.connect(_open_workshop_help)
	UIFxScript.bind_button(help_btn, _audio_mgr, "click")
	hdr_row.add_child(help_btn)

	# 2. Vehicle Selector Housing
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
		vbtn.name = "VehicleTab_%s" % vid
		vbtn.text = ("NAVIOS (SEM MAR)" if (vid == "ship" and not is_coastal) else str(vm["label"]))
		vbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vbtn.custom_minimum_size = Vector2(0, 114)
		vbtn.add_theme_font_size_override("font_size", 26)
		if disp_f != null:
			vbtn.add_theme_font_override("font", disp_f)
		if is_act_v:
			UIFxScript.style_primary(vbtn, era, era_accent, true, 14, 10, 14)
			IconRegistryScript.apply_button_icon(vbtn, vid, pal["base"] as Color, false, 30)
		else:
			UIFxScript.style_tertiary(vbtn, pal["text_secondary"] as Color, 10, 10, 14)
			IconRegistryScript.apply_button_icon(vbtn, vid, pal["text_secondary"] as Color, false, 30)
		vbtn.pressed.connect(func() -> void: _select_vehicle(vid))
		UIFxScript.bind_button(vbtn, _audio_mgr, "click")
		v_row.add_child(vbtn)

	# 3. Persistent 3D Hangar Card + Feedback
	_content.move_child(_hangar_card, 2)
	_content.move_child(_feedback_lbl, 3)

	# 4. Real-Time Comparative Telemetry Card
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

	# 5. Slot Selector Switch + Paginated Active Slot Parts Card (4 per page!)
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
	slot_card.name = "SlotPartsCard"
	slot_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 20, Color(0, 0, 0, 0), 18))
	_content.add_child(slot_card)

	var sv: VBoxContainer = VBoxContainer.new()
	sv.add_theme_constant_override("separation", 12)
	slot_card.add_child(sv)

	var active_parts: Array = _catalog_ref.get_parts_by_slot_for_era(_active_slot, _active_vehicle, era)
	var total_parts: int = active_parts.size()
	var total_pages: int = maxi(1, ceili(float(total_parts) / float(PARTS_PER_PAGE)))
	var cur_page: int = clampi(int(_slot_pages.get(_page_key(), 0)), 0, total_pages - 1)
	_slot_pages[_page_key()] = cur_page

	# Pagination bar (always clear & crisp when > 1 page, and compact status when 1 page)
	var pg_row: HBoxContainer = HBoxContainer.new()
	pg_row.name = "SlotPaginationRow"
	pg_row.add_theme_constant_override("separation", 10)
	sv.add_child(pg_row)

	var prev_btn: Button = Button.new()
	prev_btn.name = "SlotPagePrevButton"
	prev_btn.text = "ANT."
	prev_btn.disabled = (cur_page <= 0)
	prev_btn.custom_minimum_size = Vector2(150, 74)
	prev_btn.add_theme_font_size_override("font_size", 23)
	UIFxScript.style_secondary(prev_btn, era, era_accent if not prev_btn.disabled else HollowayThemeScript.BORDER_DIM)
	IconRegistryScript.apply_button_icon(prev_btn, "chevron_left", era_accent if not prev_btn.disabled else HollowayThemeScript.TEXT_DISABLED)
	prev_btn.pressed.connect(func() -> void: set_active_slot_page(cur_page - 1))
	UIFxScript.bind_button(prev_btn, _audio_mgr, "click")
	pg_row.add_child(prev_btn)

	var pg_lbl: Label = Label.new()
	pg_lbl.name = "SlotPageLabel"
	pg_lbl.text = "Pág %d/%d  ·  %d opções (Era 1–%d)" % [cur_page + 1, total_pages, total_parts, era]
	pg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pg_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pg_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pg_lbl.add_theme_font_size_override("font_size", 23)
	pg_lbl.add_theme_color_override("font_color", pal["text_secondary"] as Color)
	if mono_f != null:
		pg_lbl.add_theme_font_override("font", mono_f)
	pg_row.add_child(pg_lbl)

	var next_btn: Button = Button.new()
	next_btn.name = "SlotPageNextButton"
	next_btn.text = "PRÓX."
	next_btn.disabled = (cur_page >= total_pages - 1)
	next_btn.custom_minimum_size = Vector2(150, 74)
	next_btn.add_theme_font_size_override("font_size", 23)
	UIFxScript.style_secondary(next_btn, era, era_accent if not next_btn.disabled else HollowayThemeScript.BORDER_DIM)
	IconRegistryScript.apply_button_icon(next_btn, "chevron_right", era_accent if not next_btn.disabled else HollowayThemeScript.TEXT_DISABLED)
	next_btn.pressed.connect(func() -> void: set_active_slot_page(cur_page + 1))
	UIFxScript.bind_button(next_btn, _audio_mgr, "click")
	pg_row.add_child(next_btn)

	var start_idx: int = cur_page * PARTS_PER_PAGE
	var end_idx: int = mini(total_parts, start_idx + PARTS_PER_PAGE)
	for p_idx: int in range(start_idx, end_idx):
		var part: Dictionary = active_parts[p_idx] as Dictionary
		var pid: String = str(part.get("id", ""))
		var p_era: int = int(part.get("era_unlocked", 1))
		var unlocked: bool = _state_ref.unlocked_part_ids.has(pid)
		var is_selected: bool = (str(selected_slots.get(_active_slot, "")) == pid)
		var new_era_tag: String = (" [NOVO ERA %d]" % p_era) if (p_era == era and era >= 2) else ""

		var prow: HBoxContainer = HBoxContainer.new()
		prow.name = "PartRow_%s" % pid
		prow.add_theme_constant_override("separation", 12)
		sv.add_child(prow)

		var pbtn: Button = Button.new()
		pbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pbtn.custom_minimum_size = Vector2(0, 118)
		pbtn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pbtn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pbtn.add_theme_font_size_override("font_size", 25)
		pbtn.text = "%s%s\n%s" % [
			str(part.get("name", "")),
			new_era_tag,
			_part_brief(part)
		]
		if is_selected:
			IconRegistryScript.apply_button_icon(pbtn, "check", era_accent)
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
			_apply_auto_cultural_name(false)
			_rebuild_ui()
		)
		UIFxScript.bind_button(pbtn, _audio_mgr, "part_swap")
		prow.add_child(pbtn)

		if not unlocked:
			var rcost: int = int(part.get("research_cost", 30))
			var ubtn: Button = Button.new()
			ubtn.name = "UnlockPartBtn_%s" % pid
			ubtn.text = "PESQUISAR\n%d P&D" % rcost
			ubtn.custom_minimum_size = Vector2(204, 118)
			ubtn.add_theme_font_size_override("font_size", 24)
			if disp_f != null:
				ubtn.add_theme_font_override("font", disp_f)
			UIFxScript.style_secondary(ubtn, era, sec_accent, sec_accent)
			ubtn.pressed.connect(func() -> void: part_unlock_requested.emit(pid))
			UIFxScript.bind_button(ubtn, _audio_mgr, "part_swap")
			prow.add_child(ubtn)

	# 6. Official Engineering Opinion Card + Explicit-Cost Register Prototype Button
	var report_col: Color = ok_col
	if not can_build:
		report_col = dng_col
	elif not warnings.is_empty():
		report_col = warn_col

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
		ol.add_theme_font_size_override("font_size", 26)
		ol.add_theme_color_override("font_color", pal["text_primary"] as Color)
		rv.add_child(ol)

	var unit_total_tr: float = float(prod_cost_info.get("total_treasury_cost", 0.0))
	var unit_cpt: float = float(prod_cost_info.get("cost_per_turn", 0.0))
	var unit_turns: int = int(prod_cost_info.get("production_turns", 2))
	var unit_ore: float = float(prod_cost_info.get("total_ore_cost", 8.0))

	var cost_preview_lbl: Label = Label.new()
	cost_preview_lbl.name = "PrototypeCostPreviewLabel"
	cost_preview_lbl.text = "Custo unitário em série: %s (%s × %dT) + %.0f MIN  ·  Registro na Oficina: Gratuito" % [
		CurrencyFormatterScript.fmt(unit_total_tr),
		CurrencyFormatterScript.fmt_rate(unit_cpt, false),
		unit_turns,
		unit_ore
	]
	cost_preview_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cost_preview_lbl.add_theme_font_size_override("font_size", 23)
	cost_preview_lbl.add_theme_color_override("font_color", era_accent)
	if mono_f != null:
		cost_preview_lbl.add_theme_font_override("font", mono_f)
	rv.add_child(cost_preview_lbl)

	var build_btn: Button = Button.new()
	build_btn.name = "RegisterPrototypeButton"
	build_btn.text = ("REGISTRAR PROTÓTIPO · %s/UNID. (%dT)" % [CurrencyFormatterScript.fmt(unit_total_tr), unit_turns]) if can_build else "PROJETO BLOQUEADO PELA ENGENHARIA"
	build_btn.disabled = not can_build
	build_btn.custom_minimum_size = Vector2(0, 124)
	build_btn.add_theme_font_size_override("font_size", 27)
	if disp_f != null:
		build_btn.add_theme_font_override("font", disp_f)
	UIFxScript.style_primary(build_btn, era, era_accent, true, 24, 18, 16)
	IconRegistryScript.apply_button_icon(build_btn, "check" if can_build else "close", Color("#0D1014") if can_build else dng_col)
	build_btn.pressed.connect(func() -> void:
		var chosen_name: String = _name_input.text
		vehicle_blueprint_create_requested.emit(_active_vehicle, chosen_name, selected_slots.duplicate(true))
		_user_edited_name = false
		_name_variant_offset += 1
	)
	UIFxScript.bind_button(build_btn, _audio_mgr, "part_swap")
	rv.add_child(build_btn)

	# 7. Consolidated Global Production Panel (All Vehicles Together)
	var gsum: Dictionary = ProductionPlannerScript.compute_global_summary(_state_ref)
	var srv_t: Dictionary = gsum.get("service_by_type", {}) as Dictionary
	var q_t: Dictionary = gsum.get("queued_by_type", {}) as Dictionary
	if int(srv_t.get("total", 0)) > 0 or int(q_t.get("total", 0)) > 0 or not _state_ref.blueprints.is_empty():
		var glob_card: PanelContainer = PanelContainer.new()
		glob_card.name = "GlobalProductionPanel"
		glob_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 18, sec_accent, 14))
		_content.add_child(glob_card)

		var gv: VBoxContainer = VBoxContainer.new()
		gv.add_theme_constant_override("separation", 8)
		glob_card.add_child(gv)

		gv.add_child(IconRegistryScript.make_icon_label_row(
			"auto_cycle",
			"PAINEL GLOBAL DE PRODUÇÃO & FROTA",
			sec_accent,
			sec_accent,
			25,
			22
		))

		var g_line1: Label = Label.new()
		g_line1.text = "Em Serviço: %d Tanques · %d Aviões · %d Navios  |  Em Produção: %d (%d ativas, %d pausadas)" % [
			int(srv_t.get("tank", 0)),
			int(srv_t.get("aircraft", 0)),
			int(srv_t.get("ship", 0)),
			int(q_t.get("total", 0)),
			int(gsum.get("active_orders", 0)),
			int(gsum.get("paused_orders", 0))
		]
		g_line1.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		g_line1.add_theme_font_size_override("font_size", 23)
		g_line1.add_theme_color_override("font_color", pal["text_primary"] as Color)
		gv.add_child(g_line1)

		var g_line2: Label = Label.new()
		g_line2.text = "Custo Fila Ativa: %s + %.0f MIN/T (Total restante: %s)  ·  Auto-Produção: %d/%d projetos" % [
			CurrencyFormatterScript.fmt_rate(float(gsum.get("cost_per_turn", 0.0)), false),
			float(gsum.get("ore_per_turn", 0.0)),
			CurrencyFormatterScript.fmt(float(gsum.get("remaining_treasury_total", 0.0))),
			int(gsum.get("auto_rules_enabled", 0)),
			ProductionPlannerScript.MAX_AUTO_PROJECTS
		]
		g_line2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		g_line2.add_theme_font_size_override("font_size", 22)
		g_line2.add_theme_color_override("font_color", era_accent)
		if mono_f != null:
			g_line2.add_theme_font_override("font", mono_f)
		gv.add_child(g_line2)

	# 8. Stylized Production Queue Cards (with Pause / Resume & Cancel +60% Refund!)
	if not _state_ref.production_queue.is_empty():
		_content.add_child(TacticalDividerScript.new().setup("LINHA DE PRODUÇÃO EM ANDAMENTO (%d)" % _state_ref.production_queue.size(), era, ok_col))

		for ord_var: Variant in _state_ref.production_queue:
			var order: Dictionary = ord_var as Dictionary
			var ord_id: String = str(order.get("id", ""))
			var ord_vtype: String = str(order.get("vehicle_type", "tank"))
			var is_paused: bool = bool(order.get("paused", false))
			var tot_t: int = maxi(1, int(order.get("total_turns", 2)))
			var rem_t: int = clampi(int(order.get("turns_remaining", 1)), 1, tot_t)
			var done_t: int = maxi(0, tot_t - rem_t)
			var cpt: float = float(order.get("cost_per_turn", 0.0))

			var q_card: PanelContainer = PanelContainer.new()
			q_card.name = "ProductionOrderCard_%s" % ord_id
			q_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 16, warn_col if is_paused else ok_col, 14))
			_content.add_child(q_card)

			var qv: VBoxContainer = VBoxContainer.new()
			qv.add_theme_constant_override("separation", 10)
			q_card.add_child(qv)

			var q_top: HBoxContainer = HBoxContainer.new()
			q_top.add_theme_constant_override("separation", 10)
			qv.add_child(q_top)

			var v_ic: TextureRect = IconRegistryScript.make_icon_rect(ord_vtype, 28, warn_col if is_paused else ok_col)
			q_top.add_child(v_ic)

			var q_name: Label = Label.new()
			q_name.text = "%s%s" % [str(order.get("blueprint_name", "Armamento")), " [PAUSADA]" if is_paused else ""]
			q_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			q_name.add_theme_font_size_override("font_size", 26)
			q_name.add_theme_color_override("font_color", warn_col if is_paused else pal["text_primary"] as Color)
			if disp_f != null:
				q_name.add_theme_font_override("font", disp_f)
			q_top.add_child(q_name)

			var q_meta: Label = Label.new()
			q_meta.text = "Falta %d/%dT · %s" % [rem_t, tot_t, CurrencyFormatterScript.fmt_rate(cpt, false)]
			q_meta.add_theme_font_size_override("font_size", 23)
			q_meta.add_theme_color_override("font_color", warn_col if is_paused else ok_col)
			if mono_f != null:
				q_meta.add_theme_font_override("font", mono_f)
			q_top.add_child(q_meta)

			var prog_bar: Control = GradientProgressBarScript.new().setup(float(done_t) + 0.35, float(tot_t), "amber" if is_paused else "emerald", -1.0, 14.0)
			qv.add_child(prog_bar)

			var q_btns: HBoxContainer = HBoxContainer.new()
			q_btns.add_theme_constant_override("separation", 10)
			qv.add_child(q_btns)

			var pause_btn: Button = Button.new()
			pause_btn.name = "PauseOrderBtn_%s" % ord_id
			pause_btn.text = "RETOMAR" if is_paused else "PAUSAR"
			pause_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pause_btn.custom_minimum_size = Vector2(0, 78)
			pause_btn.add_theme_font_size_override("font_size", 23)
			UIFxScript.style_secondary(pause_btn, era, ok_col if is_paused else warn_col)
			IconRegistryScript.apply_button_icon(pause_btn, "play" if is_paused else "pause", ok_col if is_paused else warn_col)
			pause_btn.pressed.connect(func() -> void: production_pause_toggled.emit(ord_id))
			UIFxScript.bind_button(pause_btn, _audio_mgr, "click")
			q_btns.add_child(pause_btn)

			var cancel_btn: Button = Button.new()
			cancel_btn.name = "CancelOrderBtn_%s" % ord_id
			cancel_btn.text = "CANCELAR (+60%)"
			cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cancel_btn.custom_minimum_size = Vector2(0, 78)
			cancel_btn.add_theme_font_size_override("font_size", 23)
			UIFxScript.style_secondary(cancel_btn, era, dng_col)
			IconRegistryScript.apply_button_icon(cancel_btn, "trash", dng_col)
			cancel_btn.pressed.connect(func() -> void: production_cancel_requested.emit(ord_id))
			UIFxScript.bind_button(cancel_btn, _audio_mgr, "click")
			q_btns.add_child(cancel_btn)

	# 9. Active & Archived Blueprints (with Auto-Production, Archive, Retire & Export!)
	var active_bps: Array = []
	var archived_bps: Array = []
	for bp_v: Variant in _state_ref.blueprints:
		var bpd: Dictionary = bp_v as Dictionary
		if bool(bpd.get("archived", false)):
			archived_bps.append(bpd)
		else:
			active_bps.append(bpd)

	if not active_bps.is_empty():
		_content.add_child(TacticalDividerScript.new().setup("PROJETOS ATIVOS (%d)" % active_bps.size(), era, era_accent))
		for bp_v: Variant in active_bps:
			_content.add_child(_build_blueprint_card(bp_v as Dictionary, false, era, pal, disp_f, mono_f))

	if not archived_bps.is_empty():
		var arch_toggle: Button = Button.new()
		arch_toggle.name = "ToggleArchivedBlueprintsButton"
		arch_toggle.text = "%s PROJETOS ARQUIVADOS (%d)" % ["OCULTAR" if _show_archived else "MOSTRAR", archived_bps.size()]
		arch_toggle.custom_minimum_size = Vector2(0, 84)
		arch_toggle.add_theme_font_size_override("font_size", 24)
		UIFxScript.style_secondary(arch_toggle, era, pal["text_secondary"] as Color)
		IconRegistryScript.apply_button_icon(arch_toggle, "archive", pal["text_secondary"] as Color)
		arch_toggle.pressed.connect(func() -> void:
			_show_archived = not _show_archived
			_rebuild_ui()
		)
		UIFxScript.bind_button(arch_toggle, _audio_mgr, "click")
		_content.add_child(arch_toggle)

		if _show_archived:
			for abp_v: Variant in archived_bps:
				_content.add_child(_build_blueprint_card(abp_v as Dictionary, true, era, pal, disp_f, mono_f))

	UIFxScript.enable_touch_scroll_passthrough(_root_margin)
	_update_fill_height()


func _build_blueprint_card(bp: Dictionary, is_archived: bool, era: int, pal: Dictionary, disp_f: Font, mono_f: Font) -> PanelContainer:
	var bp_id: String = str(bp.get("id", ""))
	var vtype: String = str(bp.get("vehicle_type", "tank"))
	var bp_stats: Dictionary = bp.get("stats", {}) as Dictionary
	var bp_era: int = int(bp.get("era_designed", 1))
	var in_service: int = int(bp.get("units_in_service", 0))
	var dep: float = _state_ref.get_era_deprecation_factor(bp_era)
	var is_obsolete: bool = (dep < 1.0)
	var dep_tag: String = "" if not is_obsolete else " · Defasado (%.0f%%)" % (dep * 100.0)
	var cost_d: Dictionary = WeaponDesignerScript.get_production_cost_breakdown(bp_stats)
	var unit_total: float = float(cost_d.get("total_treasury_cost", 0.0))
	var unit_turns: int = int(cost_d.get("production_turns", 2))

	var era_accent: Color = pal["accent"] as Color
	var sec_accent: Color = pal["accent_secondary"] as Color
	var ok_col: Color = pal["ok"] as Color
	var warn_col: Color = pal["warn"] as Color

	var bp_card: PanelContainer = PanelContainer.new()
	bp_card.name = "BlueprintCard_%s" % bp_id
	bp_card.add_theme_stylebox_override("panel", HollowayThemeScript.make_tactical_plate(era, false, 18, warn_col if is_obsolete else Color(0, 0, 0, 0), 16))

	var cv: VBoxContainer = VBoxContainer.new()
	cv.add_theme_constant_override("separation", 10)
	bp_card.add_child(cv)

	var top_row: HBoxContainer = HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	cv.add_child(top_row)

	var v_ic: TextureRect = IconRegistryScript.make_icon_rect(vtype, 32, warn_col if is_obsolete else era_accent)
	top_row.add_child(v_ic)

	var bl: Label = Label.new()
	bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bl.text = "[%s · E%d] %s\nPoder %.1f · Em Serviço: %d%s" % [
		_vehicle_tag(vtype),
		bp_era,
		str(bp.get("name", "")),
		float(bp_stats.get("combat_score", 0.0)),
		in_service,
		dep_tag
	]
	bl.add_theme_font_size_override("font_size", 25)
	bl.add_theme_color_override("font_color", pal["text_primary"] as Color)
	top_row.add_child(bl)

	if not is_archived:
		var prod_btn: Button = Button.new()
		prod_btn.name = "ProduceBtn_%s" % bp_id
		prod_btn.text = "PRODUZIR\n%s (%dT)" % [CurrencyFormatterScript.fmt(unit_total), unit_turns]
		prod_btn.custom_minimum_size = Vector2(226, 108)
		prod_btn.add_theme_font_size_override("font_size", 23)
		if disp_f != null:
			prod_btn.add_theme_font_override("font", disp_f)
		UIFxScript.style_secondary(prod_btn, era, era_accent)
		IconRegistryScript.apply_button_icon(prod_btn, "play", era_accent)
		prod_btn.pressed.connect(func() -> void: production_start_requested.emit(bp_id))
		UIFxScript.bind_button(prod_btn, _audio_mgr, "part_swap")
		top_row.add_child(prod_btn)

	# Action bar: Auto-Production, Archive/Restore, Retire, Export
	var act_row: HBoxContainer = HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 8)
	cv.add_child(act_row)

	if not is_archived:
		var cur_rule: Dictionary = ProductionPlannerScript.get_auto_rule(_state_ref, bp_id)
		var auto_on: bool = bool(cur_rule.get("enabled", false))
		var auto_cad: String = str(cur_rule.get("cadence", "quarterly"))
		var auto_qty: int = clampi(int(cur_rule.get("quantity", 1)), 1, 4)

		var auto_btn: Button = Button.new()
		auto_btn.name = "AutoProdToggleBtn_%s" % bp_id
		auto_btn.text = ("AUTO ON (%dx/%s)" % [auto_qty, "SEM" if auto_cad == "weekly" else "TURNO"]) if auto_on else "AUTO OFF"
		auto_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		auto_btn.custom_minimum_size = Vector2(0, 76)
		auto_btn.add_theme_font_size_override("font_size", 22)
		if auto_on:
			UIFxScript.style_primary(auto_btn, era, ok_col, true, 12, 8, 12)
			IconRegistryScript.apply_button_icon(auto_btn, "auto_cycle", Color("#0D1014"))
		else:
			UIFxScript.style_secondary(auto_btn, era, sec_accent)
			IconRegistryScript.apply_button_icon(auto_btn, "auto_cycle", sec_accent)
		auto_btn.pressed.connect(func() -> void:
			auto_production_changed.emit(bp_id, not auto_on, auto_cad, auto_qty)
		)
		UIFxScript.bind_button(auto_btn, _audio_mgr, "click")
		act_row.add_child(auto_btn)

		if auto_on:
			var cad_btn: Button = Button.new()
			cad_btn.name = "AutoProdCadenceBtn_%s" % bp_id
			cad_btn.text = "RITMO: %s" % ("SEMANAL" if auto_cad == "weekly" else "TURNO")
			cad_btn.custom_minimum_size = Vector2(180, 76)
			cad_btn.add_theme_font_size_override("font_size", 22)
			UIFxScript.style_secondary(cad_btn, era, sec_accent)
			cad_btn.pressed.connect(func() -> void:
				var next_cad: String = "quarterly" if auto_cad == "weekly" else "weekly"
				auto_production_changed.emit(bp_id, true, next_cad, auto_qty)
			)
			UIFxScript.bind_button(cad_btn, _audio_mgr, "click")
			act_row.add_child(cad_btn)

			var qty_btn: Button = Button.new()
			qty_btn.name = "AutoProdQtyBtn_%s" % bp_id
			qty_btn.text = "QTD ×%d" % auto_qty
			qty_btn.custom_minimum_size = Vector2(126, 76)
			qty_btn.add_theme_font_size_override("font_size", 22)
			if mono_f != null:
				qty_btn.add_theme_font_override("font", mono_f)
			UIFxScript.style_secondary(qty_btn, era, era_accent)
			qty_btn.pressed.connect(func() -> void:
				var next_qty: int = (auto_qty % 4) + 1
				auto_production_changed.emit(bp_id, true, auto_cad, next_qty)
			)
			UIFxScript.bind_button(qty_btn, _audio_mgr, "click")
			act_row.add_child(qty_btn)

	var arch_btn: Button = Button.new()
	arch_btn.name = "ArchiveBlueprintBtn_%s" % bp_id
	arch_btn.text = "RESTAURAR" if is_archived else "ARQUIVAR"
	arch_btn.custom_minimum_size = Vector2(174, 76)
	arch_btn.add_theme_font_size_override("font_size", 22)
	UIFxScript.style_secondary(arch_btn, era, pal["text_secondary"] as Color)
	IconRegistryScript.apply_button_icon(arch_btn, "archive", pal["text_secondary"] as Color)
	arch_btn.pressed.connect(func() -> void: blueprint_archive_toggled.emit(bp_id, not is_archived))
	UIFxScript.bind_button(arch_btn, _audio_mgr, "click")
	act_row.add_child(arch_btn)

	if in_service > 0:
		var fleet_row: HBoxContainer = HBoxContainer.new()
		fleet_row.add_theme_constant_override("separation", 8)
		cv.add_child(fleet_row)

		var ret_btn: Button = Button.new()
		ret_btn.name = "RetireUnitBtn_%s" % bp_id
		ret_btn.text = "APOSENTAR -1 (+MIN)"
		ret_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ret_btn.custom_minimum_size = Vector2(0, 74)
		ret_btn.add_theme_font_size_override("font_size", 22)
		UIFxScript.style_secondary(ret_btn, era, warn_col)
		IconRegistryScript.apply_button_icon(ret_btn, "retire", warn_col)
		ret_btn.pressed.connect(func() -> void: units_retire_requested.emit(bp_id, 1))
		UIFxScript.bind_button(ret_btn, _audio_mgr, "click")
		fleet_row.add_child(ret_btn)

		var exp_btn: Button = Button.new()
		exp_btn.name = "ExportUnitBtn_%s" % bp_id
		exp_btn.text = "EXPORTAR -1 (+$M)"
		exp_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		exp_btn.custom_minimum_size = Vector2(0, 74)
		exp_btn.add_theme_font_size_override("font_size", 22)
		UIFxScript.style_secondary(exp_btn, era, ok_col)
		IconRegistryScript.apply_button_icon(exp_btn, "export_sell", ok_col)
		exp_btn.pressed.connect(func() -> void: units_export_requested.emit(bp_id, 1))
		UIFxScript.bind_button(exp_btn, _audio_mgr, "click")
		fleet_row.add_child(exp_btn)

	return bp_card


func _make_selector_housing(pal: Dictionary) -> PanelContainer:
	var h: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = pal["base"] as Color
	sb.set_border_width_all(0)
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
			"title": "Validação Matemática & 144 Peças (Eras I–III)",
			"color": HollowayThemeScript.ACCENT_PRIMARY,
			"body": "Equilibre Peso × Empuxo/Sustentação, Recuo × Chassi/Casco, Custo × Indústria e Complexidade × Pesquisa. Use a paginação (4 por página) para explorar novas peças liberadas a cada Era, automatize até 4 projetos principais e aposente ou exporte veículos defasados."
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
	tags.append("Custo %d · Comp %d" % [int(p.get("industrial_cost", 0)), int(p.get("complexity", 0))])
	return " · ".join(PackedStringArray(tags))


static func _load_icon(path: String) -> Texture2D:
	return ResourceCacheScript.get_texture(path)
