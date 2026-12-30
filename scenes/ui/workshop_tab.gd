class_name WorkshopTab
extends "res://scenes/ui/kit/era_page.gd"
## Oficina: o hangar em cima, as quatro peças do projeto embaixo e a produção numa tela própria.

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

const WeaponDesignerScript = preload("res://core/weapon_designer.gd")
const HelicopterProgramScript = preload("res://core/helicopter_program.gd")
const VehicleNamerScript = preload("res://core/vehicle_namer.gd")
const ProductionPlannerScript = preload("res://core/production_planner.gd")
const CabinetSystemScript = preload("res://core/cabinet_system.gd")
const VehicleHangar3DScript = preload("res://scenes/workshop/vehicle_hangar_3d.gd")
const FleetListScript = preload("res://scenes/ui/kit/fleet_list.gd")

const HANGAR_H: float = 270.0
const VEHICLES: Array = [["tank", "Tanque"], ["aircraft", "Avião"], ["helicopter", "Helicóptero"], ["ship", "Navio"]]
const SLOTS: Dictionary = {
	"tank": [["chassis", "Chassi", "este chassi"], ["engine", "Motor", "este motor"], ["armor", "Blindagem", "esta blindagem"], ["armament", "Canhão", "este canhão"]],
	"aircraft": [["airframe", "Fuselagem", "esta fuselagem"], ["engine", "Motor", "este motor"], ["avionics", "Aviônica", "esta aviônica"], ["payload", "Armas", "estas armas"]],
	"helicopter": [["fuselage", "Fuselagem", "esta fuselagem"], ["rotor", "Rotor", "este rotor"], ["engine", "Motor", "este motor"], ["mission", "Missão", "esta missão"]],
	"ship": [["hull", "Casco", "este casco"], ["propulsion", "Propulsão", "esta propulsão"], ["armor", "Blindagem", "esta blindagem"], ["weapons", "Bateria", "esta bateria"]]
}

var _hangar_card: Control
var _hangar_vpc: SubViewportContainer
var _hangar_vp: SubViewport
var _hangar_3d: Node3D
var _hangar_fade: TextureRect
var _vehicle_tabs: MarginContainer
var _name_input: LineEdit
var _active_vehicle: String = "tank"
var _trial_part: String = ""
var _opened_model: String = ""
var _show_archived: bool = false
var _user_edited_name: bool = false
var _name_variant_offset: int = 0
var _last_named_country: String = ""
var _project_name: String = ""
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
	"helicopter": {
		"fuselage": "hf_e1_open_truss",
		"rotor": "hr_e1_two_blade_wood",
		"engine": "heng_e1_flat_six",
		"mission": "hm_e1_observer_radio"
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


func _ready() -> void:
	super._ready()
	_scroll.name = "WorkshopScrollContainer"
	_hangar_card = Control.new()
	_hangar_card.name = "HangarCard"
	_hangar_card.custom_minimum_size = Vector2(0.0, float(Kit.px(HANGAR_H)))
	_col.add_child(_hangar_card)
	_col.move_child(_hangar_card, 0)
	_hangar_vpc = SubViewportContainer.new()
	_hangar_vpc.name = "HangarViewportContainer"
	_hangar_vpc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hangar_vpc.stretch = true
	_hangar_vpc.mouse_filter = Control.MOUSE_FILTER_PASS
	_hangar_vpc.gui_input.connect(func(ev: InputEvent) -> void: _hangar_3d.call("handle_drag_input", ev))
	_hangar_card.add_child(_hangar_vpc)
	_hangar_vp = SubViewport.new()
	_hangar_vp.own_world_3d = true
	_hangar_vp.handle_input_locally = false
	_hangar_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_hangar_vpc.add_child(_hangar_vp)
	_hangar_3d = VehicleHangar3DScript.new()
	_hangar_3d.name = "VehicleHangar3D"
	_hangar_vp.add_child(_hangar_3d)
	# O pé da imagem se desfaz no fundo da tela.
	_hangar_fade = TextureRect.new()
	_hangar_fade.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hangar_fade.offset_top = -float(Kit.px(90.0))
	_hangar_fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hangar_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hangar_card.add_child(_hangar_fade)
	_vehicle_tabs = MarginContainer.new()
	_vehicle_tabs.add_theme_constant_override("margin_left", Kit.px(8.0))
	_vehicle_tabs.add_theme_constant_override("margin_right", Kit.px(8.0))
	_col.add_child(_vehicle_tabs)
	_col.move_child(_vehicle_tabs, 1)


func apply_graphics_specs(
	scale_val: float,
	msaa_val: int,
	hangar_segments: int = 32,
	hangar_key_shadow: bool = false,
	hangar_ssao: bool = false,
	hangar_glow: bool = false,
	hangar_water_pbr: bool = true
) -> void:
	if _hangar_3d != null:
		_hangar_3d.call("set_quality_segments", hangar_segments)
		if _hangar_3d.has_method("apply_graphics_gates"):
			_hangar_3d.call("apply_graphics_gates", hangar_key_shadow, hangar_ssao, hangar_glow, hangar_water_pbr)
	if _hangar_vp == null or DisplayServer.get_name() == "headless":
		return
	_hangar_vp.scaling_3d_scale = scale_val
	_hangar_vp.msaa_3d = msaa_val as Viewport.MSAA


func apply_pacote_b_specs(specs: Dictionary) -> void:
	if _hangar_3d != null and _hangar_3d.has_method("apply_pacote_b_specs"):
		_hangar_3d.call("apply_pacote_b_specs", specs)
	if _hangar_vp != null and DisplayServer.get_name() != "headless":
		_hangar_vp.mesh_lod_threshold = float(specs.get("mesh_lod_threshold", 1.5))


func set_dynamic_3d_scale(scale_val: float) -> void:
	if _hangar_vp != null and DisplayServer.get_name() != "headless":
		_hangar_vp.scaling_3d_scale = scale_val


func set_hangar_active(active: bool) -> void:
	if _hangar_vp != null:
		_hangar_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if _hangar_3d != null:
		if _hangar_3d.has_method("set_hangar_rendering_active"):
			_hangar_3d.call("set_hangar_rendering_active", active)
		else:
			_hangar_3d.set_process(active)


func is_hangar_active() -> bool:
	return _hangar_vp != null and _hangar_vp.render_target_update_mode != SubViewport.UPDATE_DISABLED



func show_feedback(msg: String) -> void:
	set_message(msg)
	_rebuild_ui()


func refresh(state: RefCounted, catalog: RefCounted, audio_mgr: RefCounted = null) -> void:
	_state_ref = state
	_catalog_ref = catalog
	if audio_mgr != null:
		_audio_mgr = audio_mgr
	if _last_named_country != _state_ref.player_country_id:
		_user_edited_name = false
		_suggest_name(true)
	_rebuild_ui()


func open_page(page_id: String) -> void:
	page = page_id
	_trial_part = ""
	_opened_model = ""
	_message = ""
	_rebuild_ui()


## Devolve true quando havia uma tela de dentro aberta para fechar.
func handle_back() -> bool:
	if page.is_empty():
		return false
	open_page("")
	return true


func _back() -> void:
	open_page("")


func _select_vehicle(vtype: String) -> void:
	_active_vehicle = vtype
	page = ""
	_message = ""
	_user_edited_name = false
	_suggest_name(true)
	_rebuild_ui()


func _parts() -> Dictionary:
	return _selected_by_vehicle[_active_vehicle] as Dictionary


func _suggest_name(force: bool = false) -> void:
	if _state_ref == null or _catalog_ref == null or (_user_edited_name and not force):
		return
	_project_name = VehicleNamerScript.suggest_name(_state_ref.player_country_id, _active_vehicle, _state_ref.era, _parts(), _catalog_ref, _state_ref.blueprints, _name_variant_offset)
	_last_named_country = _state_ref.player_country_id


func _is_coastal() -> bool:
	return bool(_catalog_ref.get_country(_state_ref.player_country_id).get("is_coastal", true))


func _evaluate(p: Dictionary) -> Dictionary:
	var ind: float = float(_state_ref.nation.get("industry", 40.0))
	var res: float = float(_state_ref.nation.get("research", 35.0))
	var red: int = int(CabinetSystemScript.compute_multipliers(_state_ref, _catalog_ref).get("modular_complexity_reduction", 0))
	match _active_vehicle:
		"aircraft":
			return WeaponDesignerScript.evaluate_aircraft_design(str(p["airframe"]), str(p["engine"]), str(p["avionics"]), str(p["payload"]), ind, res, _catalog_ref, red)
		"helicopter":
			return WeaponDesignerScript.evaluate_helicopter_design(str(p["fuselage"]), str(p["rotor"]), str(p["engine"]), str(p["mission"]), ind, res, _catalog_ref, red)
		"ship":
			return WeaponDesignerScript.evaluate_ship_design(str(p["hull"]), str(p["propulsion"]), str(p["armor"]), str(p["weapons"]), ind, res, _is_coastal(), _catalog_ref, red)
	return WeaponDesignerScript.evaluate_tank_design(str(p["chassis"]), str(p["engine"]), str(p["armor"]), str(p["armament"]), ind, res, _catalog_ref, red)


func _rebuild_ui() -> void:
	if _state_ref == null or _catalog_ref == null or body == null:
		return
	begin(int(_state_ref.era), _audio_mgr)
	var home: bool = page.is_empty()
	_hangar_card.visible = home
	_vehicle_tabs.visible = home
	if home:
		_build_home()
	elif page == "production":
		_build_production()
	else:
		_build_parts(page)
	finish()


# --- Projeto -----------------------------------------------------------------------------

func _build_home() -> void:
	var g: Gradient = Gradient.new()
	g.colors = PackedColorArray([Color(kit.base, 0.0), kit.base])
	var gt: GradientTexture2D = GradientTexture2D.new()
	gt.gradient = g
	gt.width = 4
	gt.height = 128
	gt.fill_to = Vector2(0.0, 1.0)
	_hangar_fade.texture = gt

	EraKitScript.clear(_vehicle_tabs)
	_vehicle_tabs.add_child(kit.text_tabs(VEHICLES, _active_vehicle, _select_vehicle, "VehicleTab_"))

	var ev: Dictionary = _evaluate(_parts())
	var can_build: bool = bool(ev.get("can_build", false))
	var warned: bool = not (ev.get("warning_codes", []) as Array).is_empty()
	_hangar_3d.call("update_vehicle", _active_vehicle, _parts(), _catalog_ref, int(_state_ref.era), can_build, warned, _state_ref.player_country_id)

	if _active_vehicle == "helicopter" and not HelicopterProgramScript.is_available(_state_ref):
		var lock: VBoxContainer = kit.vbox(6.0)
		lock.name = "HelicopterProgramLockedCard"
		body.add_child(lock)
		lock.add_child(kit.head("Helicópteros abrem em %d" % HelicopterProgramScript.FIRST_STORY_YEAR, 26.0))
		lock.add_child(kit.body("Isto é só uma prévia. Quando o ano chegar, as primeiras peças já vêm liberadas."))
		_production_row()
		return

	_name_input = LineEdit.new()
	_name_input.name = "BlueprintNameInput"
	_name_input.text = _project_name
	_name_input.placeholder_text = "Nome do projeto"
	_name_input.max_length = 32
	_name_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_input.add_theme_font_override("font", kit.font)
	_name_input.add_theme_font_size_override("font_size", Kit.px(29.0))
	_name_input.add_theme_color_override("font_color", kit.ink)
	for st: String in ["normal", "focus", "read_only"]:
		_name_input.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	_name_input.text_changed.connect(func(t: String) -> void:
		_project_name = t
		_user_edited_name = true
	)
	var top: HBoxContainer = kit.hbox(10.0)
	body.add_child(top)
	top.add_child(_name_input)
	top.add_child(kit.link("RegenerateNameButton", "Outro nome", func() -> void:
		_user_edited_name = false
		_name_variant_offset += 1
		_suggest_name(true)
		_rebuild_ui()
	, kit.muted))
	if not _message.is_empty():
		var l: Label = kit.body(_message, 14.0, kit.accent)
		l.name = "PageMessage"
		body.add_child(l)

	body.add_child(kit.stats(_stat_items(ev.get("stats", {}) as Dictionary), 24.0))
	body.add_child(kit.gap(12.0))
	body.add_child(kit.rule())
	for s_v: Variant in SLOTS[_active_vehicle] as Array:
		var s: Array = s_v as Array
		body.add_child(_slot_row(str(s[0]), str(s[1])))
	_production_row()
	_build_limits(ev)
	var keep: Button = kit.link("SaveBlueprintButton", "Só guardar o projeto", func() -> void: _register(false), kit.muted)
	keep.disabled = not can_build
	body.add_child(kit.gap(10.0))
	body.add_child(keep)
	help_link("WorkshopHelpButton", func() -> void: help_requested.emit("Como funciona a Oficina", []))
	_build_produce_bar(ev, can_build)


func _slot_row(slot: String, label: String) -> Button:
	var part: Dictionary = _find_part(slot, str(_parts().get(slot, "")))
	var b: Button = kit.row("SlotRow_%s" % slot, label, "", "", func() -> void: open_page(slot), kit.muted, 47.0)
	var h: HBoxContainer = b.get_node("RowBox").get_child(0) as HBoxContainer
	var cap: Control = h.get_child(0) as Control
	cap.size_flags_horizontal = Control.SIZE_FILL
	cap.custom_minimum_size.x = float(Kit.px(84.0))
	var n: Label = kit.body(str(part.get("name", "Escolher")).replace(" & ", " e "), 15.0)
	n.add_theme_font_override("font", kit.bold)
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(n)
	h.move_child(n, 1)
	return b


func _find_part(slot: String, part_id: String) -> Dictionary:
	for p_v: Variant in _catalog_ref.get_parts_by_slot_for_era(slot, _active_vehicle, 3):
		if str((p_v as Dictionary).get("id", "")) == part_id:
			return p_v as Dictionary
	return {}


## Os três números que mais importam em cada tipo de veículo.
func _stat_items(st: Dictionary) -> Array:
	var out: Array = [["%d" % int(st.get("firepower", 0)), "Ataque"], ["%d" % int(st.get("defense", 0)), "Defesa"]]
	match _active_vehicle:
		"aircraft", "helicopter":
			out.append(["%s km" % _dots(int(st.get("effective_range_km", 0))), "Alcance"])
		_:
			out.append(["%d" % int(st.get("mobility", 0)), "Mobilidade"])
	return out


static func _dots(v: int) -> String:
	var t: String = str(v)
	return t if t.length() <= 3 else t.substr(0, t.length() - 3) + "." + t.substr(t.length() - 3)


## Os quatro limites do projeto: [nome, usado, limite, trava o projeto, o que acontece].
func _limits(st: Dictionary) -> Array:
	var out: Array = []
	match _active_vehicle:
		"aircraft", "helicopter":
			out.append(["Peso e sustentação", int(st.get("total_weight", 0)), int(st.get("lift_capacity", 1)), true, ""])
			out.append(["Potência do motor", int(st.get("required_thrust", 0)), int(st.get("engine_thrust", 1)), true, ""])
		_:
			out.append(["Peso e motor", int(st.get("total_weight", 0)), int(st.get("engine_thrust", 1)), true, ""])
			out.append(["Recuo e estrutura", int(st.get("weapon_recoil", 0)), int(st.get("chassis_recoil_limit", 1)), true, ""])
	var turns: int = int(st.get("production_turns", 2))
	out.append(["Custo e indústria", int(st.get("parts_cost", 0)), floori(float(_state_ref.nation.get("industry", 40.0))), false, "leva %d turnos" % turns])
	var risk: int = int(st.get("failure_risk", 0))
	out.append(["Técnica e pesquisa", int(st.get("total_complexity", 0)), floori(float(_state_ref.nation.get("research", 35.0))), false, "%d%% de falha" % risk if risk > 0 else "sem falhas"])
	return out


## O parecer sem o carimbo em maiúsculas que o jogo guarda na frente.
static func _opinion(text: String) -> String:
	var i: int = text.find(": ")
	if i > 0 and i < 70 and text.substr(0, 6) == text.substr(0, 6).to_upper():
		text = text.substr(i + 2)
	return text.substr(0, 1).to_upper() + text.substr(1)


func _build_opinion(ev: Dictionary) -> void:
	body.add_child(kit.section("Parecer dos engenheiros", "", 20.0))
	body.add_child(kit.gap(6.0))
	for op: Variant in (ev.get("opinions", []) as Array):
		body.add_child(kit.body(_opinion(str(op)), 14.0, kit.ink if bool(ev.get("can_build", false)) else kit.danger))
		body.add_child(kit.gap(4.0))
	_build_limits(ev, false)


func _build_limits(ev: Dictionary, titled: bool = true) -> void:
	if titled:
		body.add_child(kit.section("Limites do projeto", "", 20.0))
	var box: VBoxContainer = kit.vbox()
	box.name = "ComparativeBarsCard"
	body.add_child(box)
	for l_v: Variant in _limits(ev.get("stats", {}) as Dictionary):
		var l: Array = l_v as Array
		var used: float = float(l[1])
		var cap: float = maxf(1.0, float(l[2]))
		var over: bool = used > cap
		var col: Color = (kit.danger if bool(l[3]) else kit.warn) if over else kit.ink
		var top: HBoxContainer = kit.hbox(8.0)
		box.add_child(kit.gap(8.0))
		box.add_child(top)
		top.add_child(kit.note(str(l[0]) + (", " + str(l[4]) if not str(l[4]).is_empty() else ""), 13.0))
		top.add_child(Kit.label("%d de %d" % [int(l[1]), int(l[2])], 13.0, col, kit.bold))
		var span: float = maxf(used, cap)
		box.add_child(kit.bar(used / span, col, 5.0, cap / span if over else -1.0))


## No pé: o que os engenheiros acham e o botão de produzir, com o preço.
func _build_produce_bar(ev: Dictionary, can_build: bool) -> void:
	var cost: Dictionary = WeaponDesignerScript.get_production_cost_breakdown(ev.get("stats", {}) as Dictionary)
	var ops: Array = ev.get("opinions", []) as Array
	var tight: bool = not can_build or not (ev.get("warning_codes", []) as Array).is_empty()
	var said: Label = kit.body(_opinion(str(ops[0])) if tight and not ops.is_empty() else "Projeto equilibrado. Leva %d turnos e gasta %s de minério." % [int(cost.get("production_turns", 2)), _dots(roundi(float(cost.get("total_ore_cost", 8.0))))], 13.0, kit.danger if not can_build else kit.ink)
	said.name = "PrototypeCostPreviewLabel"
	var b: Button = kit.price_btn("RegisterPrototypeButton", "Produzir" if can_build else "Não fecha", money(float(cost.get("total_treasury_cost", 0.0))) if can_build else "", func() -> void: _register(true))
	b.disabled = not can_build
	if said.text.length() > 110:
		footer.add_child(said)
		footer.add_child(kit.gap(4.0))
		footer.add_child(b)
		return
	var h: HBoxContainer = kit.hbox(14.0)
	said.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(said)
	h.add_child(b)
	footer.add_child(h)


## Guarda o projeto (de graça) e, se pedido, já manda para a fábrica. Projeto igual não é guardado duas vezes.
func _register(produce: bool) -> void:
	var chosen: Dictionary = _parts().duplicate(true)
	var bp_name: String = _project_name.strip_edges()
	var id: String = _find_blueprint(chosen)
	if id.is_empty():
		vehicle_blueprint_create_requested.emit(_active_vehicle, bp_name, chosen)
		id = _find_blueprint(chosen)
		_user_edited_name = false
	if produce and not id.is_empty():
		production_start_requested.emit(id)


func _find_blueprint(parts: Dictionary) -> String:
	for bp_v: Variant in _state_ref.blueprints:
		var bp: Dictionary = bp_v as Dictionary
		if str(bp.get("vehicle_type", "")) == _active_vehicle and not bool(bp.get("archived", false)) and (bp.get("parts", {}) as Dictionary) == parts:
			return str(bp.get("id", ""))
	return ""


func _production_row() -> void:
	var sum: Dictionary = ProductionPlannerScript.compute_global_summary(_state_ref)
	var queued: int = int((sum.get("queued_by_type", {}) as Dictionary).get("total", 0))
	var total: int = int((sum.get("service_by_type", {}) as Dictionary).get("total", 0))
	body.add_child(kit.gap(18.0))
	body.add_child(kit.rule())
	body.add_child(kit.row("OpenProductionButton", "Produção e frota", "%d na fábrica, %d em serviço" % [queued, total], "", func() -> void: open_page("production")))


# --- Escolha da peça ---------------------------------------------------------------------

func _build_parts(slot: String) -> void:
	var meta: Array = []
	for s_v: Variant in SLOTS[_active_vehicle] as Array:
		if str((s_v as Array)[0]) == slot:
			meta = s_v as Array
	if meta.is_empty():
		page = ""
		_rebuild_ui()
		return
	var current: String = str(_parts().get(slot, ""))
	if _trial_part.is_empty():
		_trial_part = current
	header(str(meta[1]), _project_name, _back)
	var trial: Dictionary = _parts().duplicate(true)
	trial[slot] = _trial_part
	var before: Dictionary = _evaluate(_parts())
	var after: Dictionary = _evaluate(trial)
	body.add_child(kit.gap(6.0))
	body.add_child(_compare(before, after))
	body.add_child(kit.gap(12.0))
	body.add_child(kit.rule())
	var era: int = int(_state_ref.era)
	var trial_def: Dictionary = {}
	for p_v: Variant in _catalog_ref.get_parts_by_slot_for_era(slot, _active_vehicle, era):
		var p: Dictionary = p_v as Dictionary
		var pid: String = str(p.get("id", ""))
		var open: bool = _state_ref.unlocked_part_ids.has(pid)
		if pid == _trial_part:
			trial_def = p
		var detail: String = ("Em uso. " if pid == current else "") + _part_brief(p)
		var value: String = "%d" % int(p.get("industrial_cost", 0)) if open else "%d P&D" % int(p.get("research_cost", 30))
		var b: Button = kit.pick_row("PartRow_%s" % pid, str(p.get("name", "")).replace(" & ", " e "), detail, value, pid == _trial_part, func() -> void:
			_trial_part = pid
			_rebuild_ui()
		)
		if not open:
			var mark: Control = b.find_child("PickMark", true, false) as Control
			if pid != _trial_part:
				var h: Node = mark.get_parent()
				h.remove_child(mark)
				mark.queue_free()
				var lock: TextureRect = Kit.icon("cadeado", 22.0, kit.muted)
				lock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				h.add_child(lock)
				h.move_child(lock, 0)
			(b.find_child("RowTitle", true, false) as Control).modulate.a = 0.65
			(b.find_child("RowValue", true, false) as Control).modulate.a = 0.65
		body.add_child(b)
	_build_opinion(after)
	if not _state_ref.unlocked_part_ids.has(_trial_part):
		var want: String = _trial_part
		var need: int = int(trial_def.get("research_cost", 30))
		var have: int = floori(float(_state_ref.nation.get("research_points", 0.0)))
		footer.add_child(kit.note("Você tem %d de pesquisa." % have, 13.0))
		var u: Button = kit.price_btn("UnlockPartBtn_%s" % want, "Pesquisar", "%d P&D" % need, func() -> void: part_unlock_requested.emit(want))
		u.disabled = have < need
		footer.add_child(u)
	elif _trial_part == current:
		footer.add_child(kit.main_btn("UsePartButton", "Voltar ao projeto", _back))
	else:
		footer.add_child(kit.main_btn("UsePartButton", "Usar %s" % str(meta[2]), func() -> void:
			_parts()[slot] = _trial_part
			_suggest_name(false)
			open_page("")
		))


func _compare(before: Dictionary, after: Dictionary) -> HBoxContainer:
	var a: Array = _stat_items(before.get("stats", {}) as Dictionary)
	var b: Array = _stat_items(after.get("stats", {}) as Dictionary)
	var pa: float = float(WeaponDesignerScript.get_production_cost_breakdown(before.get("stats", {}) as Dictionary).get("total_treasury_cost", 0.0))
	var pb: float = float(WeaponDesignerScript.get_production_cost_breakdown(after.get("stats", {}) as Dictionary).get("total_treasury_cost", 0.0))
	a.append([money(pa), "por unidade"])
	b.append([money(pb), "por unidade"])
	var items: Array = []
	for i: int in range(a.size()):
		var same: bool = str(a[i][0]) == str(b[i][0])
		items.append([str(b[i][0]), str(b[i][1]).to_lower() if same else "antes %s" % str(a[i][0]), kit.ink if same else kit.accent])
	return kit.stats(items, 23.0)


# --- Produção e frota --------------------------------------------------------------------

func _build_production() -> void:
	var sum: Dictionary = ProductionPlannerScript.compute_global_summary(_state_ref)
	header("Produção", "%s por turno" % money(float(sum.get("cost_per_turn", 0.0))), _back)
	var panel: VBoxContainer = kit.vbox()
	panel.name = "GlobalProductionPanel"
	body.add_child(panel)
	var act: Dictionary = {
		"pause": func(id: String) -> void: production_pause_toggled.emit(id),
		"cancel": func(id: String) -> void: production_cancel_requested.emit(id),
		"produce": func(id: String) -> void: production_start_requested.emit(id),
		"retire": func(id: String) -> void: units_retire_requested.emit(id, 1),
		"sell": func(id: String) -> void: units_export_requested.emit(id, 1),
		"archive": func(id: String, on: bool) -> void: blueprint_archive_toggled.emit(id, on),
		"auto": func(id: String, on: bool, cadence: String, qty: int) -> void: auto_production_changed.emit(id, on, cadence, qty),
		"open": func(id: String) -> void:
			_opened_model = id
			_rebuild_ui()
	}
	panel.add_child(kit.section("Na fábrica", "", 14.0))
	if _state_ref.production_queue.is_empty():
		panel.add_child(kit.gap(8.0))
		panel.add_child(kit.note("Nada em produção agora."))
	FleetListScript.add_orders(panel, kit, _state_ref, "", act)
	panel.add_child(kit.section("Em serviço"))
	var models: Array = FleetListScript.models_of(_state_ref)
	if models.is_empty():
		panel.add_child(kit.gap(8.0))
		panel.add_child(kit.note("Você ainda não guardou nenhum projeto."))
	FleetListScript.add_models(panel, kit, _state_ref, models, _opened_model, act, true)
	var old: Array = FleetListScript.models_of(_state_ref, "", true)
	if not old.is_empty():
		panel.add_child(kit.row("ToggleArchivedBlueprintsButton", "Projetos arquivados", "", str(old.size()), func() -> void:
			_show_archived = not _show_archived
			_rebuild_ui()
		))
		if _show_archived:
			FleetListScript.add_models(panel, kit, _state_ref, old, _opened_model, act, true)
	footer.add_child(kit.main_btn("NewProjectButton", "Novo projeto", _back))


static func _part_brief(p: Dictionary) -> String:
	var tags: Array[String] = []
	if int(p.get("weight", 0)) > 0:
		tags.append("Peso %d" % int(p["weight"]))
	if int(p.get("thrust", 0)) > 0:
		tags.append("%s %d" % ["Potência" if str(p.get("vehicle_type", "")) == "helicopter" else "Empuxo", int(p["thrust"])])
	if int(p.get("power_demand", 0)) > 0:
		tags.append("Exige %d" % int(p["power_demand"]))
	if int(p.get("lift_capacity", 0)) > 0:
		tags.append("Sustenta %d" % int(p["lift_capacity"]))
	if int(p.get("recoil_limit", 0)) > 0:
		tags.append("Aguenta recuo %d" % int(p["recoil_limit"]))
	if int(p.get("recoil", 0)) > 0:
		tags.append("Recuo %d" % int(p["recoil"]))
	if int(p.get("firepower", 0)) > 0:
		tags.append("Fogo %d" % int(p["firepower"]))
	if int(p.get("defense", 0)) > 0:
		tags.append("Defesa %d" % int(p["defense"]))
	tags.append("Técnica %d" % int(p.get("complexity", 0)))
	return ", ".join(PackedStringArray(tags))


